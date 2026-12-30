"""Usage-control (open-source, local-first). Privacy-safe AI quota, context, and token savings engine."""
import argparse
import datetime
import http.server
import json
import math
import os
import re
import shutil
import sqlite3
import subprocess
import sys
import time
from pathlib import Path


def _platform_app_dir(app_name):
    """Return OS-native user data directory (macOS, Windows, Linux)."""
    if sys.platform == 'darwin':
        return Path.home() / 'Library/Application Support' / app_name
    if sys.platform == 'win32':
        base = os.environ.get('APPDATA') or os.environ.get('LOCALAPPDATA')
        return (Path(base) if base else Path.home() / 'AppData/Roaming') / app_name
    xdg = os.environ.get('XDG_DATA_HOME')
    return (Path(xdg).expanduser() if xdg else Path.home() / '.local/share') / app_name.lower()


DEFAULT_RTK_DB = _platform_app_dir('rtk') / 'history.db'


def data_dir():
    """Return local-first storage directory (0700) across macOS, Windows, and Linux."""
    override = os.environ.get('USAGE_CONTROL_DATA_DIR')
    base = Path(override).expanduser() if override else _platform_app_dir('UsageControl')
    base.mkdir(parents=True, exist_ok=True)
    try:
        os.chmod(base, 0o700)
    except OSError:
        pass
    return base


def config_path():
    return data_dir() / 'config.json'


def metrics_db_path():
    return data_dir() / 'metrics.sqlite'


DEFAULT_CONFIG = {
    'pinned_provider': 'auto',
    'alert_threshold_pct': 10.0,
    'compact_threshold_pct': 75.0,
    'provider_limits': {},
}


def load_config():
    p = config_path()
    cfg = dict(DEFAULT_CONFIG)
    if p.is_file():
        try:
            loaded = json.loads(p.read_text(encoding='utf-8'))
            if isinstance(loaded, dict):
                cfg.update(loaded)
        except Exception:
            pass
    return cfg


def save_config(updates):
    cfg = load_config()
    cfg.update(updates)
    p = config_path()
    p.write_text(json.dumps(cfg, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    try:
        os.chmod(p, 0o600)
    except OSError:
        pass
    return cfg


def _init_metrics_db():
    db = metrics_db_path()
    con = sqlite3.connect(str(db), timeout=5.0)
    con.execute(
        """CREATE TABLE IF NOT EXISTS snapshots (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            ts TEXT NOT NULL,
            active_provider TEXT,
            provider_id TEXT NOT NULL,
            window_label TEXT,
            remaining_pct REAL,
            used_value REAL,
            source TEXT
        )"""
    )
    con.execute(
        """CREATE TABLE IF NOT EXISTS prompt_stats (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            ts TEXT NOT NULL,
            tokens_before INTEGER NOT NULL,
            tokens_after INTEGER NOT NULL,
            saved_tokens INTEGER NOT NULL,
            saved_pct REAL NOT NULL,
            intent TEXT
        )"""
    )
    con.commit()
    try:
        os.chmod(db, 0o600)
    except OSError:
        pass
    return con


def record_prompt_stat(tokens_before, tokens_after, intent='Général'):
    """Persist anonymous token counts only (never prompt text, never responses)."""
    before = max(0, int(tokens_before))
    after = max(0, int(tokens_after))
    saved = before - after
    pct = round(100.0 * saved / before, 1) if before > 0 else 0.0
    ts = datetime.datetime.now(datetime.timezone.utc).isoformat()
    con = _init_metrics_db()
    try:
        con.execute(
            'INSERT INTO prompt_stats (ts, tokens_before, tokens_after, saved_tokens, saved_pct, intent) VALUES (?, ?, ?, ?, ?, ?)',
            (ts, before, after, saved, pct, str(intent or 'Général')[:40]),
        )
        con.commit()
    finally:
        con.close()
    return prompt_savings_summary()


def prompt_savings_summary():
    """Aggregate persisted Master Prompt token savings from metrics.sqlite."""
    try:
        con = _init_metrics_db()
        try:
            today = datetime.date.today().isoformat()
            cnt, tot_b, tot_a, tot_s, bloat_cnt = con.execute(
                'SELECT COUNT(*), COALESCE(SUM(tokens_before),0), COALESCE(SUM(tokens_after),0), COALESCE(SUM(saved_tokens),0), COALESCE(SUM(CASE WHEN tokens_after > tokens_before THEN 1 ELSE 0 END),0) FROM prompt_stats'
            ).fetchone()
            day_cnt, day_b, day_a, day_s = con.execute(
                'SELECT COUNT(*), COALESCE(SUM(tokens_before),0), COALESCE(SUM(tokens_after),0), COALESCE(SUM(saved_tokens),0) FROM prompt_stats WHERE ts LIKE ?',
                (today + '%',),
            ).fetchone()
            tot_b = int(tot_b or 0)
            tot_a = int(tot_a or 0)
            net_s = tot_b - tot_a
            day_b = int(day_b or 0)
            day_a = int(day_a or 0)
            day_net_s = day_b - day_a
            return {
                'count': int(cnt or 0),
                'total_before': tot_b,
                'total_after': tot_a,
                'saved_tokens': int(tot_s or 0),
                'saved_pct': round(100.0 * int(tot_s or 0) / tot_b, 1) if tot_b else 0.0,
                'net_saved_tokens': net_s,
                'net_saved_pct': round(100.0 * net_s / tot_b, 1) if tot_b else 0.0,
                'bloat_count': int(bloat_cnt or 0),
                'today_count': int(day_cnt or 0),
                'today_before': day_b,
                'today_after': day_a,
                'today_saved': int(day_s or 0),
                'today_pct': round(100.0 * int(day_s or 0) / day_b, 1) if day_b else 0.0,
                'today_net_saved': day_net_s,
                'today_net_pct': round(100.0 * day_net_s / day_b, 1) if day_b else 0.0,
                'source': 'Mesuré (Master Prompt local)',
            }
        finally:
            con.close()
    except Exception:
        return {
            'count': 0, 'total_before': 0, 'total_after': 0, 'saved_tokens': 0, 'saved_pct': 0.0,
            'today_count': 0, 'today_before': 0, 'today_saved': 0, 'today_pct': 0.0,
            'source': 'Mesuré (Master Prompt local)',
        }


def record_snapshot_if_due(active_provider_id, providers):
    """Persist a lightweight snapshot at most once every 5 minutes (prunes >90d)."""
    try:
        con = _init_metrics_db()
        try:
            row = con.execute('SELECT ts FROM snapshots ORDER BY id DESC LIMIT 1').fetchone()
            now = datetime.datetime.now(datetime.timezone.utc)
            if row and row[0]:
                try:
                    last = datetime.datetime.fromisoformat(row[0])
                    if (now - last).total_seconds() < 300:
                        return False
                except ValueError:
                    pass
            ts = now.isoformat()
            for p in providers:
                wins = p.get('windows') or []
                if wins:
                    w = wins[0]
                    con.execute(
                        'INSERT INTO snapshots (ts, active_provider, provider_id, window_label, remaining_pct, used_value, source) VALUES (?, ?, ?, ?, ?, ?, ?)',
                        (ts, active_provider_id, p['id'], w.get('label'), w.get('remaining_pct'), w.get('used_pct') or w.get('sessions') or 0, w.get('source') or 'local'),
                    )
                else:
                    con.execute(
                        'INSERT INTO snapshots (ts, active_provider, provider_id, window_label, remaining_pct, used_value, source) VALUES (?, ?, ?, ?, ?, ?, ?)',
                        (ts, active_provider_id, p['id'], 'ctx', p.get('min_remaining_pct'), p.get('context_pct') or 0, 'local'),
                    )
            cutoff = (now - datetime.timedelta(days=90)).isoformat()
            con.execute('DELETE FROM snapshots WHERE ts < ?', (cutoff,))
            con.commit()
            return True
        finally:
            con.close()
    except Exception:
        return False


def storage_info():
    """Return honest persistence status for UI display."""
    db = metrics_db_path()
    cfg = config_path()
    snaps = 0
    prompts = 0
    if db.is_file():
        try:
            con = sqlite3.connect(str(db), timeout=2.0)
            con.execute('PRAGMA query_only = ON')
            snaps = int(con.execute('SELECT COUNT(*) FROM snapshots').fetchone()[0] or 0)
            prompts = int(con.execute('SELECT COUNT(*) FROM prompt_stats').fetchone()[0] or 0)
            con.close()
        except Exception:
            pass
    return {
        'dir': str(data_dir()),
        'config_exists': cfg.is_file(),
        'db_exists': db.is_file(),
        'snapshots_count': snaps,
        'prompts_count': prompts,
        'privacy': 'Local uniquement (0700/0600) · zéro prompt ni secret enregistré',
    }


def run(*args, timeout=20):
    return subprocess.run(args, stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True, timeout=timeout).stdout


def paths():
    return sorted({str(Path(d, 'rtk').resolve()) for d in os.get_exec_path()
                   if d and shutil.which('rtk', path=d)})


def compare(raw, compact, expected):
    if not raw or not expected or any(not h or h not in raw or h not in compact for h in expected):
        raise ValueError('Identifiants absents, comparaison refusée')
    return dict(raw_bytes=len(raw), filtered_bytes=len(compact),
                reduction_percent=round(100 * (1 - len(compact) / len(raw)), 2),
                checked_ids=len(expected))


def rtk_sqlite_breakdown(db_path=None):
    """Read-only breakdown of RTK history.db separating filtered commands from bypass/proxy."""
    target = Path(db_path).expanduser() if db_path else DEFAULT_RTK_DB
    if not target.is_file():
        return None
    con = sqlite3.connect(str(target), timeout=5.0)
    con.execute('PRAGMA query_only = ON')
    try:
        cur = con.cursor()
        tot_cnt = tot_in = tot_out = tot_sav = 0
        flt_cnt = flt_in = flt_sav = 0
        byp_cnt = byp_in = 0
        today = datetime.date.today().isoformat()
        day_cnt = day_in = day_sav = 0
        day_byp_cnt = day_byp_in = 0

        for ts, rtk_cmd, inp, outp, sav in cur.execute(
            'SELECT timestamp, rtk_cmd, input_tokens, output_tokens, saved_tokens FROM commands'
        ):
            inp = int(inp or 0)
            outp = int(outp or 0)
            sav = int(sav or 0)
            cmd = rtk_cmd or ''
            tot_cnt += 1
            tot_in += inp
            tot_out += outp
            tot_sav += sav

            is_bypass = cmd.startswith('rtk bypass') or cmd.startswith('rtk proxy') or cmd.startswith('rtk:passthrough')
            if is_bypass:
                byp_cnt += 1
                byp_in += inp
            else:
                flt_cnt += 1
                flt_in += inp
                flt_sav += sav

            if isinstance(ts, str) and ts.startswith(today):
                day_cnt += 1
                day_in += inp
                day_sav += sav
                if is_bypass:
                    day_byp_cnt += 1
                    day_byp_in += inp

        bypass_pct = round(100.0 * byp_in / tot_in, 2) if tot_in else 0.0
        today_bypass_pct = round(100.0 * day_byp_in / day_in, 2) if day_in else 0.0

        return {
            'total_commands': tot_cnt,
            'total_input': tot_in,
            'total_output': tot_out,
            'total_saved': tot_sav,
            'global_pct': round(100.0 * tot_sav / tot_in, 2) if tot_in else 0.0,
            'filtered_commands': flt_cnt,
            'filtered_input': flt_in,
            'filtered_saved': flt_sav,
            'filtered_pct': round(100.0 * flt_sav / flt_in, 2) if flt_in else 0.0,
            'bypass_proxy_commands': byp_cnt,
            'bypass_proxy_input': byp_in,
            'bypass_proxy_pct': bypass_pct,
            'today_date': today,
            'today_commands': day_cnt,
            'today_input': day_in,
            'today_saved': day_sav,
            'today_pct': round(100.0 * day_sav / day_in, 2) if day_in else 0.0,
            'today_bypass_commands': day_byp_cnt,
            'today_bypass_input': day_byp_in,
            'today_bypass_pct': today_bypass_pct,
            'bypass_alert': (today_bypass_pct > 20.0) if day_in else (bypass_pct > 20.0),
        }
    finally:
        con.close()


def report(repo=None):
    result = {'product': 'Usage-control', 'active_rtk_count': len(paths())}
    if result['active_rtk_count'] != 1:
        raise SystemExit('Vérifier les chemins RTK')
    result['version'] = run('rtk', '--version').decode().strip()
    summary = json.loads(run('rtk', 'gain', '-f', 'json'))['summary']
    result['shell_estimates'] = {k: summary.get(k) for k in
                                 ['total_commands', 'total_input', 'total_saved', 'oversized_excluded', 'avg_savings_pct']}
    breakdown = rtk_sqlite_breakdown()
    if breakdown:
        result['rtk_breakdown'] = breakdown
    if repo:
        orig_cwd = os.getcwd()
        try:
            os.chdir(repo)
            head = run('rtk', 'proxy', 'git', 'rev-parse', 'HEAD').decode().strip()
            args = ['git', 'log', '-20', head]
            ids = run('rtk', 'proxy', *args, '--format=%h').splitlines()
            result['last_commit_ids'] = compare(run('rtk', 'proxy', *args), run('rtk', *args), ids)
        finally:
            os.chdir(orig_cwd)
    return result


def _parse_iso_ts(ts):
    """Parse ISO-8601 UTC timestamp string to epoch float, or None."""
    if not ts or not isinstance(ts, str):
        return None
    try:
        norm = ts.strip()
        if norm.endswith('Z'):
            norm = norm[:-1] + '+00:00'
        return datetime.datetime.fromisoformat(norm).timestamp()
    except Exception:
        return None


def _find_opencode_bin():
    """Find opencode across PATH, Homebrew, ~/.local/bin, and any ~/.nvm Node version."""
    found = shutil.which('opencode')
    if found:
        return found
    home = Path.home()
    for fixed in (home / '.local/bin/opencode', Path('/opt/homebrew/bin/opencode'), Path('/usr/local/bin/opencode')):
        if fixed.is_file() and os.access(fixed, os.X_OK):
            return str(fixed)
    nvm_root = home / '.nvm/versions/node'
    if nvm_root.is_dir():
        def _ver_key(p):
            parts = []
            for tok in p.name.lstrip('v').split('.'):
                try:
                    parts.append(int(tok))
                except ValueError:
                    parts.append(0)
            return tuple(parts)
        for ver_dir in sorted(nvm_root.iterdir(), key=_ver_key, reverse=True):
            cand = ver_dir / 'bin/opencode'
            if cand.is_file() and os.access(cand, os.X_OK):
                return str(cand)
    return None


_GPU_NAME_CACHE = {'name': None, 'ts': 0.0}


def gpu_metrics():
    """Cross-platform, root-free GPU utilization & memory probe (honest N/D when unavailable)."""
    now = time.time()
    result = {
        'available': False,
        'name': None,
        'utilization_pct': None,
        'vram_used_mb': None,
        'vram_total_mb': None,
        'source': 'Indisponible',
    }
    if sys.platform == 'darwin':
        try:
            raw = subprocess.run(
                ['ioreg', '-r', '-d', '1', '-w', '0', '-c', 'IOAccelerator'],
                stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=4,
            ).stdout
            util = None
            for pat in (
                r'"Device Utilization %"\s*=\s*(\d+)',
                r'"Renderer Utilization %"\s*=\s*(\d+)',
                r'"Tiler Utilization %"\s*=\s*(\d+)',
                r'"GPU Activity\(%\)"\s*=\s*(\d+)',
            ):
                m = re.search(pat, raw)
                if m:
                    val = int(m.group(1))
                    if 0 <= val <= 100:
                        util = float(val)
                        break
            vram_total_mb = None
            m_tot = re.search(r'"VRAM,totalMB"\s*=\s*(\d+)', raw)
            if m_tot:
                vram_total_mb = int(m_tot.group(1))
            else:
                m_gart = re.search(r'"gartSizeBytes"\s*=\s*(\d+)', raw)
                if m_gart:
                    gbytes = int(m_gart.group(1))
                    if 0 < gbytes < (1 << 50):
                        vram_total_mb = round(gbytes / (1024 * 1024))
            vram_used_mb = None
            for pat in (
                r'"In use system memory"\s*=\s*(\d+)',
                r'"inUseVidMemoryBytes"\s*=\s*(\d+)',
                r'"gartUsedBytes"\s*=\s*(\d+)',
            ):
                m_used = re.search(pat, raw)
                if m_used:
                    bval = int(m_used.group(1))
                    # Ignore uint64 underflow values reported by some Intel drivers
                    if 0 < bval < (1 << 46):
                        vram_used_mb = round(bval / (1024 * 1024))
                        break
            # Cache GPU model name for 1 hour (system_profiler is slow on Intel Macs)
            gpu_name = _GPU_NAME_CACHE['name']
            if not gpu_name or (now - _GPU_NAME_CACHE['ts']) > 3600:
                m_mod = re.search(r'"model"\s*=\s*"([^"]+)"', raw)
                if m_mod:
                    gpu_name = m_mod.group(1).strip()
                else:
                    try:
                        sp = subprocess.run(
                            ['system_profiler', 'SPDisplaysDataType'],
                            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=6,
                        ).stdout
                        m_sp = re.search(r'Chipset Model:\s*(.+)', sp)
                        if m_sp:
                            gpu_name = m_sp.group(1).strip()
                    except Exception:
                        pass
                if gpu_name:
                    _GPU_NAME_CACHE['name'] = gpu_name
                    _GPU_NAME_CACHE['ts'] = now
            if util is not None or vram_total_mb is not None:
                result.update({
                    'available': True,
                    'name': gpu_name or 'GPU macOS',
                    'utilization_pct': util,
                    'vram_used_mb': vram_used_mb,
                    'vram_total_mb': vram_total_mb,
                    'source': 'macOS IOAccelerator',
                })
                return result
        except Exception:
            pass

    nvidia_bin = shutil.which('nvidia-smi')
    if nvidia_bin:
        try:
            out = subprocess.run(
                [nvidia_bin, '--query-gpu=name,utilization.gpu,memory.used,memory.total', '--format=csv,noheader,nounits'],
                stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=4,
            ).stdout.strip().splitlines()
            if out:
                parts = [p.strip() for p in out[0].split(',')]
                if len(parts) >= 4:
                    result.update({
                        'available': True,
                        'name': parts[0],
                        'utilization_pct': float(parts[1]),
                        'vram_used_mb': int(float(parts[2])),
                        'vram_total_mb': int(float(parts[3])),
                        'source': 'nvidia-smi',
                    })
                    return result
        except Exception:
            pass
    return result


def _fmt_reset(ts):
    if not ts:
        return None
    try:
        delta = int(ts) - int(datetime.datetime.now(datetime.timezone.utc).timestamp())
        if delta <= 0:
            return 'reset imminent'
        hrs = delta // 3600
        mins = (delta % 3600) // 60
        if hrs >= 24:
            days = hrs // 24
            rem_h = hrs % 24
            return f'reset {days}j {rem_h}h'
        return f'reset {hrs}h {mins:02d}m' if hrs > 0 else f'reset {mins}m'
    except Exception:
        return None


def _with_usage_metrics(entry, provider, alert_threshold=10.0, compact_threshold=75.0):
    """Attach normalized context_pct, remaining_pct, needs_compact and low-quota alert."""
    total = int(entry.get('input_tokens') or 0)
    win = int(entry.get('context_window') or 200000)
    if win <= 0:
        win = 200000
    if provider.startswith('Anthropic') and total > win:
        win = 1000000
    pct = round(min(100.0, 100.0 * total / win), 1)
    rem = round(max(0.0, 100.0 - pct), 1)
    entry['provider'] = provider
    entry['total_tokens'] = total
    entry['context_window'] = win
    entry['context_pct'] = pct
    entry['remaining_pct'] = rem
    entry['needs_compact'] = pct >= compact_threshold
    entry['low_remaining_alert'] = rem <= alert_threshold
    return entry


def codex_latest_usage(sessions_root=None):
    """Return only model, token metadata and 5h/7d rate_limits from the newest usable Codex session."""
    root = Path(sessions_root).expanduser() if sessions_root else Path.home() / '.codex/sessions'
    if not root.is_dir():
        raise FileNotFoundError('Dossier local des sessions Codex introuvable')
    candidates = sorted(root.rglob('rollout-*.jsonl'), key=lambda path: path.stat().st_mtime, reverse=True)
    for path in candidates:
        model = None
        latest = None
        latest_rl = None
        prev_ts = None
        speed_samples = []
        last_tok_per_sec = None
        mtime = path.stat().st_mtime
        try:
            with path.open(encoding='utf-8') as stream:
                for line in stream:
                    try:
                        event = json.loads(line)
                    except (ValueError, TypeError):
                        continue
                    payload = event.get('payload') or {}
                    ev_ts = _parse_iso_ts(event.get('timestamp'))
                    if event.get('type') == 'turn_context' and isinstance(payload.get('model'), str):
                        model = payload['model']
                    if event.get('type') == 'event_msg' and payload.get('type') == 'task_started' and ev_ts:
                        prev_ts = ev_ts
                        continue
                    if event.get('type') != 'event_msg' or payload.get('type') != 'token_count':
                        continue
                    if isinstance(payload.get('rate_limits'), dict):
                        latest_rl = payload['rate_limits']
                    info = payload.get('info') or {}
                    usage = info.get('last_token_usage') or {}
                    input_tokens = usage.get('input_tokens')
                    out_tokens = usage.get('output_tokens')
                    if isinstance(out_tokens, int) and out_tokens >= 10 and ev_ts and prev_ts:
                        dt = ev_ts - prev_ts
                        if 0.2 <= dt <= 600.0:
                            tps = round(out_tokens / dt, 1)
                            if 0.5 <= tps <= 500.0:
                                speed_samples.append(tps)
                                last_tok_per_sec = tps
                    if ev_ts:
                        prev_ts = ev_ts
                    context_window = info.get('model_context_window')
                    if model and isinstance(input_tokens, int) and isinstance(context_window, int) and context_window > 0:
                        latest = {
                            'schema_version': 'usage-control.codex.v1',
                            'host': 'Codex',
                            'source': 'Codex local session usage journal',
                            'observed_at': event.get('timestamp'),
                            'last_activity_ts': mtime,
                            'model': model,
                            'input_tokens': input_tokens,
                            'cached_input_tokens': usage.get('cached_input_tokens'),
                            'output_tokens': out_tokens,
                            'context_window': context_window,
                        }
        except (OSError, UnicodeError):
            continue
        if latest:
            if speed_samples:
                recent = speed_samples[-10:]
                latest['tok_per_sec'] = last_tok_per_sec
                latest['avg_tok_per_sec'] = round(sum(recent) / len(recent), 1)
                latest['speed_source'] = f'Mesuré ({len(recent)} tours)'
            if latest_rl:
                latest['plan_type'] = latest_rl.get('plan_type') or 'plus'
                windows = []
                for key, default_label in (('primary', '5h'), ('secondary', '7j')):
                    w = latest_rl.get(key)
                    if isinstance(w, dict) and isinstance(w.get('used_percent'), (int, float)):
                        used = round(float(w['used_percent']), 1)
                        rem = round(max(0.0, 100.0 - used), 1)
                        mins = int(w.get('window_minutes') or 0)
                        lbl = '5h' if mins == 300 else ('7j' if mins == 10080 else default_label)
                        windows.append({
                            'label': lbl,
                            'used_pct': used,
                            'remaining_pct': rem,
                            'reset_in': _fmt_reset(w.get('resets_at')),
                            'is_quota': True,
                            'source': 'Quota serveur',
                            'low_alert': rem <= 10.0,
                        })
                latest['quota_windows'] = windows
            return _with_usage_metrics(latest, 'OpenAI')
    raise ValueError('Aucun relevé local récent avec modèle et fenêtre de contexte n’a été trouvé')


def claude_latest_usage(projects_root=None):
    """Return only model and token metadata from the newest usable Claude Code session."""
    root = Path(projects_root).expanduser() if projects_root else Path.home() / '.claude/projects'
    if not root.is_dir():
        return None
    candidates = sorted(root.rglob('*.jsonl'), key=lambda path: path.stat().st_mtime, reverse=True)[:40]
    for path in candidates:
        latest = None
        prev_ts = None
        speed_samples = []
        last_tok_per_sec = None
        mtime = path.stat().st_mtime
        try:
            with path.open(encoding='utf-8', errors='ignore') as stream:
                for line in stream:
                    if '"usage"' not in line or '"model"' not in line:
                        try:
                            ev_t = json.loads(line)
                            ts_t = _parse_iso_ts(ev_t.get('timestamp'))
                            if ts_t:
                                prev_ts = ts_t
                        except Exception:
                            pass
                        continue
                    try:
                        event = json.loads(line)
                    except (ValueError, TypeError):
                        continue
                    ev_ts = _parse_iso_ts(event.get('timestamp'))
                    msg = event.get('message') or {}
                    model = msg.get('model')
                    usage = msg.get('usage')
                    if not isinstance(model, str) or model.startswith('<') or not isinstance(usage, dict):
                        if ev_ts:
                            prev_ts = ev_ts
                        continue
                    inp = usage.get('input_tokens')
                    cache_read = usage.get('cache_read_input_tokens') or 0
                    cache_create = usage.get('cache_creation_input_tokens') or 0
                    outp = usage.get('output_tokens')
                    if isinstance(outp, int) and outp >= 10 and ev_ts and prev_ts:
                        dt = ev_ts - prev_ts
                        if 0.2 <= dt <= 600.0:
                            tps = round(outp / dt, 1)
                            if 0.5 <= tps <= 500.0:
                                speed_samples.append(tps)
                                last_tok_per_sec = tps
                    if ev_ts:
                        prev_ts = ev_ts
                    if isinstance(inp, int) and (inp > 0 or cache_read > 0):
                        total_in = inp + (cache_read if isinstance(cache_read, int) else 0) + (cache_create if isinstance(cache_create, int) else 0)
                        latest = {
                            'schema_version': 'usage-control.claude.v1',
                            'host': 'Claude Code',
                            'source': 'Claude Code local usage journal',
                            'observed_at': event.get('timestamp'),
                            'last_activity_ts': mtime,
                            'model': model,
                            'input_tokens': total_in,
                            'cached_input_tokens': cache_read if isinstance(cache_read, int) else 0,
                            'output_tokens': outp if isinstance(outp, int) else 0,
                            'context_window': 200000,
                        }
        except (OSError, UnicodeError):
            continue
        if latest:
            if speed_samples:
                recent = speed_samples[-10:]
                latest['tok_per_sec'] = last_tok_per_sec
                latest['avg_tok_per_sec'] = round(sum(recent) / len(recent), 1)
                latest['speed_source'] = f'Mesuré ({len(recent)} tours)'
            return _with_usage_metrics(latest, 'Anthropic · Claude')
    return None


def opencode_latest_usage(db_path=None):
    """Read-only latest OpenCode session metadata (tokens + Code Mode sessions, zero prompts)."""
    target = Path(db_path).expanduser() if db_path else Path.home() / '.local/share/opencode/opencode.db'
    if not target.is_file():
        return None
    try:
        con = sqlite3.connect(str(target), timeout=3.0)
        con.execute('PRAGMA query_only = ON')
        cur = con.cursor()
        row = cur.execute(
            """SELECT model, tokens_input, tokens_output, tokens_reasoning, tokens_cache_read, cost, time_updated, time_created, time_busy, time_idle
               FROM session_v2
               WHERE (tokens_input > 0 OR tokens_cache_read > 0)
               ORDER BY time_updated DESC LIMIT 1"""
        ).fetchone()
        cm_count = cur.execute('SELECT COUNT(*) FROM codemode_repl_session').fetchone()[0]
        con.close()
        if not row:
            return None
        model, t_in, t_out, t_reas, t_cache, cost, t_upd, t_crt, t_busy, t_idle = row
        model_label = str(model or 'opencode')
        if model_label.startswith('{'):
            try:
                m_obj = json.loads(model_label)
                model_label = str(m_obj.get('id') or m_obj.get('model') or 'opencode')
            except Exception:
                pass
        total_in = int(t_in or 0) + int(t_cache or 0)
        total_out = int(t_out or 0) + int(t_reas or 0)
        last_ts = float(t_upd or 0) / 1000.0 if (t_upd and float(t_upd) > 1e11) else float(t_upd or 0)
        tok_per_sec = None
        speed_source = None
        if total_out >= 10:
            if t_busy and t_idle and float(t_idle) > float(t_busy):
                dt = (float(t_idle) - float(t_busy)) / 1000.0
                if 0.5 <= dt <= 3600.0:
                    tps = round(total_out / dt, 1)
                    if 0.5 <= tps <= 500.0:
                        tok_per_sec = tps
                        speed_source = 'Moy. session (busy→idle)'
            elif t_crt and t_upd and float(t_upd) > float(t_crt):
                dt = (float(t_upd) - float(t_crt)) / 1000.0
                if 1.0 <= dt <= 3600.0:
                    tps = round(total_out / dt, 1)
                    if 0.5 <= tps <= 500.0:
                        tok_per_sec = tps
                        speed_source = 'Moy. session'
        entry = {
            'schema_version': 'usage-control.opencode.v1',
            'host': 'OpenCode',
            'source': 'OpenCode local SQLite (read-only)',
            'observed_at': str(t_upd or ''),
            'last_activity_ts': last_ts,
            'model': model_label,
            'input_tokens': total_in,
            'cached_input_tokens': int(t_cache or 0),
            'output_tokens': total_out,
            'cost_usd': round(float(cost or 0.0), 4),
            'codemode_sessions': int(cm_count or 0),
            'context_window': 200000,
            'tok_per_sec': tok_per_sec,
            'avg_tok_per_sec': tok_per_sec,
            'speed_source': speed_source,
        }
        return _with_usage_metrics(entry, 'OpenCode · Multi')
    except Exception:
        return None


def opencode_windows_usage(db_path=None):
    """Read-only 5h / 7d / 30d OpenCode Go usage metrics from opencode.db."""
    target = Path(db_path).expanduser() if db_path else Path.home() / '.local/share/opencode/opencode.db'
    if not target.is_file():
        return []
    try:
        con = sqlite3.connect(str(target), timeout=3.0)
        con.execute('PRAGMA query_only = ON')
        cur = con.cursor()
        now_ms = int(time.time() * 1000)
        out = []
        for label, hrs in (('5h', 5), ('7j', 168), ('30j', 720)):
            since = now_ms - hrs * 3600 * 1000
            cnt, toks, cost = cur.execute(
                'SELECT COUNT(*), COALESCE(SUM(tokens_input+tokens_output+tokens_reasoning),0), COALESCE(SUM(cost),0) FROM session_v2 WHERE time_updated >= ?',
                (since,),
            ).fetchone()
            out.append({
                'label': label,
                'sessions': int(cnt or 0),
                'tokens': int(toks or 0),
                'cost_usd': round(float(cost or 0.0), 2),
                'is_quota': False,
                'source': 'Usage local',
                'low_alert': False,
            })
        con.close()
        return out
    except Exception:
        return []


def gemini_local_usage(gemini_root=None):
    """Read-only local Gemini / Antigravity activity over 5h / 7j / 30j across standard local dirs (zero prompts)."""
    home_gemini = Path(gemini_root).expanduser() if gemini_root else Path.home() / '.gemini'
    acp_root = home_gemini if (home_gemini / 'conversations').is_dir() else (home_gemini / 'antigravity-acp')
    cli_root = home_gemini / 'antigravity-cli'
    ide_root = home_gemini / 'antigravity-ide'
    gemini_cli_tmp = home_gemini / 'tmp'
    t3_acp_dirs = []
    if gemini_root is None:
        t3_base = Path.home() / '.t3/userdata/providers/antigravity'
        if t3_base.is_dir():
            for cand in sorted(t3_base.glob('*/antigravity-acp')):
                if cand.is_dir():
                    t3_acp_dirs.append(cand)
    oauth_candidates = [
        acp_root / 'antigravity-oauth-token',
        home_gemini / 'oauth_creds.json',
        home_gemini / 'settings.json',
    ] + [d / 'antigravity-oauth-token' for d in t3_acp_dirs]
    has_oauth = any(p.is_file() for p in oauth_candidates)
    has_antigravity = any(p.is_dir() for p in (acp_root, cli_root, ide_root)) or bool(t3_acp_dirs)
    if not (has_oauth or has_antigravity or gemini_cli_tmp.is_dir()):
        return None
    now = time.time()
    counts = {'5h': 0, '7j': 0, '30j': 0}
    last_ts = 0.0
    scan_targets = [
        (acp_root / 'conversations', True),
        (acp_root / 'brain', False),
        (cli_root / 'conversations', True),
        (gemini_cli_tmp, True),
    ]
    for d in t3_acp_dirs:
        scan_targets.append((d / 'conversations', True))
        scan_targets.append((d / 'brain', False))
    for scan_dir, count_sessions in scan_targets:
        if not scan_dir.is_dir():
            continue
        for p in scan_dir.iterdir():
            try:
                mt = p.stat().st_mtime
                if p.is_dir():
                    for sub in p.iterdir():
                        try:
                            smt = sub.stat().st_mtime
                            if smt > mt:
                                mt = smt
                        except OSError:
                            pass
            except OSError:
                continue
            if mt > last_ts:
                last_ts = mt
            if count_sessions:
                age_h = (now - mt) / 3600.0
                if age_h <= 5:
                    counts['5h'] += 1
                if age_h <= 168:
                    counts['7j'] += 1
                if age_h <= 720:
                    counts['30j'] += 1
    plan_label = 'Antigravity · OAuth actif' if (has_antigravity and has_oauth) else (
        'Gemini CLI · OAuth actif' if has_oauth else 'Antigravity · Local'
    )
    return {
        'id': 'gemini',
        'name': 'Google · Gemini',
        'plan': plan_label,
        'model': 'Gemini · Antigravity' if has_antigravity else 'Gemini CLI',
        'status': 'active' if (has_oauth or last_ts > 0) else 'idle',
        'last_activity_ts': last_ts,
        'windows': [
            {'label': k, 'sessions': counts[k], 'is_quota': False, 'source': 'Activité locale', 'low_alert': False}
            for k in ('5h', '7j', '30j')
        ],
        'context_pct': None,
        'needs_compact': False,
        'low_remaining_alert': False,
        'min_remaining_pct': None,
        'quota_source': 'Activité locale 5h/7j/30j · quota serveur Google non exposé sur disque',
    }


def _latest_mtime(paths_to_check):
    latest = 0.0
    found = False
    for p in paths_to_check:
        try:
            if p.exists():
                found = True
                latest = max(latest, p.stat().st_mtime)
        except OSError:
            continue
    return found, latest


def detect_extra_providers(home=None):
    """Detect additional local AI coding tools without reading any prompt text or secret."""
    h = Path(home) if home else Path.home()
    specs = [
        (
            'cursor',
            'Cursor',
            'IDE IA',
            [
                h / 'Library/Application Support/Cursor/User/globalStorage',
                h / '.cursor',
                h / '.config/Cursor',
                h / 'AppData/Roaming/Cursor',
            ],
        ),
        (
            'windsurf',
            'Windsurf',
            'IDE IA',
            [
                h / 'Library/Application Support/Windsurf',
                h / '.codeium/windsurf',
                h / '.config/Windsurf',
                h / 'AppData/Roaming/Windsurf',
            ],
        ),
        (
            'copilot',
            'GitHub Copilot',
            'Extension IDE / CLI',
            [
                h / '.config/github-copilot',
                h / 'Library/Application Support/GitHub Copilot',
                h / 'AppData/Local/github-copilot',
            ],
        ),
        (
            'antigravity',
            'Antigravity (AGY)',
            'Agent CLI / IDE',
            [
                h / '.gemini/antigravity-acp',
                h / '.gemini/antigravity',
            ],
        ),
        (
            't3code',
            'T3 Code',
            'Client multi-agents',
            [
                h / 'Library/Application Support/T3 Code',
                h / '.t3code',
                Path('/Applications/T3 Code.app'),
            ],
        ),
        (
            'openbot',
            'OpenBot',
            'Orchestrateur local',
            [
                h / 'OpenBot',
                h / 'Library/Application Support/OpenBot',
            ],
        ),
        (
            'aider',
            'Aider',
            'CLI Pair Programming',
            [
                h / '.aider.conf.yml',
                h / '.aider.model.metadata.json',
            ],
        ),
    ]
    detected = []
    for pid, name, plan, candidates in specs:
        found, mtime = _latest_mtime(candidates)
        if not found:
            continue
        detected.append({
            'id': pid,
            'name': name,
            'plan': plan,
            'model': 'Détecté en local',
            'status': 'detected',
            'last_activity_ts': float(mtime),
            'windows': [{
                'label': 'Local',
                'detail': 'Présence locale détectée (quota cloud non exposé)',
                'is_quota': False,
                'source': 'Détection locale',
                'low_alert': False,
            }],
            'context_used': None,
            'context_window': None,
            'context_pct': None,
            'needs_compact': False,
            'low_remaining_alert': False,
            'min_remaining_pct': None,
            'quota_source': 'Détecté en local (quota cloud non exposé)',
        })

    # Presence-only check for OpenRouter (never reads or stores the key value)
    if os.environ.get('OPENROUTER_API_KEY'):
        detected.append({
            'id': 'openrouter',
            'name': 'OpenRouter',
            'plan': 'API Multi-modèles',
            'model': 'BYOK configuré',
            'status': 'detected',
            'last_activity_ts': 0.0,
            'windows': [{
                'label': 'API',
                'detail': 'Variable OPENROUTER_API_KEY détectée (solde non interrogé hors ligne)',
                'is_quota': False,
                'source': 'Environnement local',
                'low_alert': False,
            }],
            'context_used': None,
            'context_window': None,
            'context_pct': None,
            'needs_compact': False,
            'low_remaining_alert': False,
            'min_remaining_pct': None,
            'quota_source': 'Environnement local (0 appel réseau)',
        })
    return detected


def load_custom_provider_extensions(extensions_dir=None):
    """Load declarative JSON provider extensions from <data_dir>/providers.d/*.json (no code execution)."""
    ext_dir = Path(extensions_dir) if extensions_dir else (data_dir() / 'providers.d')
    if not ext_dir.is_dir():
        return []
    custom = []
    for fp in sorted(ext_dir.glob('*.json')):
        try:
            raw = json.loads(fp.read_text(encoding='utf-8'))
            if not isinstance(raw, dict):
                continue
            pid = str(raw.get('id') or fp.stem).strip()[:40]
            name = str(raw.get('name') or pid).strip()[:60]
            rem = raw.get('remaining_pct')
            rem_f = max(0.0, min(100.0, float(rem))) if isinstance(rem, (int, float)) else None
            win_label = str(raw.get('window_label') or '5h')[:16]
            reset_in = str(raw.get('reset_in') or '')[:32]
            low = (rem_f is not None and rem_f < 10.0)
            windows = [{
                'label': win_label,
                'used_pct': round(100.0 - rem_f, 1) if rem_f is not None else None,
                'remaining_pct': round(rem_f, 1) if rem_f is not None else None,
                'reset_in': reset_in,
                'is_quota': rem_f is not None,
                'low_alert': low,
                'source': 'Extension locale',
            }]
            custom.append({
                'id': pid,
                'name': name,
                'plan': str(raw.get('plan') or 'Extension locale')[:40],
                'model': str(raw.get('model') or '—')[:40],
                'status': 'active',
                'last_activity_ts': float(fp.stat().st_mtime),
                'windows': windows,
                'context_used': None,
                'context_window': None,
                'context_pct': None,
                'needs_compact': False,
                'low_remaining_alert': low,
                'min_remaining_pct': round(rem_f, 1) if rem_f is not None else None,
                'quota_source': str(raw.get('quota_source') or 'Extension locale (providers.d)')[:60],
            })
        except Exception:
            continue
    return custom


# --- Master Prompt Engine (Python cross-platform mirror of Swift MasterPromptEngine) ---
_MP_LEGACY_ANTI_PATTERNS = [
    re.compile(r'\b(tu es un expert mondial(?: en [^,.;:\n]+)?)[,.;:\s]*', re.IGNORECASE),
    re.compile(r'\b(tu es un expert(?: en [^,.;:\n]+)?)[,.;:\s]*', re.IGNORECASE),
    re.compile(r'\b(agis comme un [^,.;:\n]+)[,.;:\s]*', re.IGNORECASE),
    re.compile(r'\b(act as an? [^,.;:\n]+expert[^,.;:\n]*)[,.;:\s]*', re.IGNORECASE),
    re.compile(r'\b(pense étape par étape|réfléchis étape par étape|think step by step|prends une grande inspiration|take a deep breath)(?:\s+et\b)?[,.;:!?\s]*', re.IGNORECASE),
    re.compile(r'\b(sois extrêmement précis et rigoureux|ne fais aucune erreur)[,.;:\s]*', re.IGNORECASE),
]

_MP_FILLER_PATTERNS = [
    re.compile(r'^(bonjour|bonsoir|salut|coucou|hello|hi|hey|ok|bon|alors)[,!.\s]+', re.IGNORECASE),
    re.compile(r"\b(s['’]il te pla[îi]t|s['’]il vous pla[îi]t|stp|svp|please)\b[,.;:!?\s]*", re.IGNORECASE),
    re.compile(r"\b(j['’]aimerais vraiment que tu puisses|j['’]aimerais que tu puisses|j['’]aimerais bien que tu|j['’]aimerais bien pouvoir|j['’]aimerais pouvoir|j['’]aimerais bien|j['’]aimerais|je souhaiterais? bien pouvoir|je souhaiterais? pouvoir|je souhaiterais? que tu|je souhaiterais? bien|je souhaiterais?|je souhaite pouvoir|je souhaite que tu|je souhaite|je voudrais bien pouvoir|je voudrais pouvoir|je voudrais que tu puisses|je voudrais que tu|je voudrais|je veux pouvoir|je veux que tu|je veux|j['’]ai envie de|on aimerait pouvoir|on voudrait pouvoir|est-ce que tu pourrais|est-ce que tu peux|peux-tu s['’]il te pla[îi]t|peux-tu|pourrais-tu|il faudrait que tu|il faudrait pouvoir|fais en sorte que|fais en sorte de)\b\s*", re.IGNORECASE),
    re.compile(r"\b(can you please|could you please|i would really like (?:you )?to(?: be able to)?|i would like (?:you )?to(?: be able to)?|i['’]d like (?:you )?to(?: be able to)?|i want (?:you )?to(?: be able to)?(?: please)?|please make sure to)\b\s*", re.IGNORECASE),
    re.compile(r"\b(n['’]h[ée]site pas [àa]|si possible|quand tu as le temps|merci d['’]avance|merci beaucoup|thanks in advance|thank you very much)\b[,.;:!?\s]*", re.IGNORECASE),
    re.compile(r'\b([àa] pr[ée]sent|en fait|du coup|au final|vraiment|absolument|tout simplement|franchement|honn[êe]tement|enfin|de plus|[ée]galement|aussi)\b[,;\s]*', re.IGNORECASE),
]

_MP_COMPRESS_PATTERNS = [
    (re.compile(r'\bqui doit [êe]tre utilisable sur\b', re.IGNORECASE), 'compatible'),
    (re.compile(r"\b(afin de pouvoir|afin de|dans le but de|dans l['’]optique de|pour pouvoir)\b", re.IGNORECASE), 'pour'),
    (re.compile(r"\bafin d['’]", re.IGNORECASE), 'pour '),
    (re.compile(r'\bmettre [àa] jour\b', re.IGNORECASE), 'MAJ'),
    (re.compile(r'\b(par rapport [àa]|au niveau de|en ce qui concerne|pour ce qui est de)\b', re.IGNORECASE), 'sur'),
    (re.compile(r'\.{2,}'), '.'),
    (re.compile(r'!{2,}'), '!'),
    (re.compile(r'\?{2,}'), '?'),
]

_MP_ALLOWED_ACRONYMS = {
    'API', 'SQL', 'UI', 'UX', 'RTK', 'SDE', 'JSON', 'CSS', 'HTML', 'CLI',
    'MCP', 'AST', 'PDF', 'URL', 'HTTP', 'HTTPS', 'SSH', 'GO', 'CI', 'CD',
    'PR', 'LLM', 'RAM', 'CPU', 'OK', 'TVA', 'AVS', 'LPP', 'USAM', 'DMG',
    'OS', 'RGB', 'SVG', 'PNG', 'CSV', 'JWT', 'OAuth', 'SQLITE', 'TS', 'JS',
    'EXE', 'ZIP', 'MAJ', 'WIN', 'MAC',
}


def est_tokens(text):
    trimmed = (text or '').strip()
    if not trimmed:
        return 0
    return max(1, math.ceil(len(trimmed) / 3.8))


_MP_CAVEMAN_PATTERNS = [
    (re.compile(r"\b(qui est|qui sont|c['’]est|il y a|est-ce que|ce que|cela va|ça va|that is|there is|in order to)\b\s*", re.IGNORECASE), ''),
    (re.compile(r"\b(de la|de l['’]|des|du|au|aux|le|la|les|un|une|the|a|an)\b\s+", re.IGNORECASE), ''),
    (re.compile(r"\bl['’]", re.IGNORECASE), ''),
]


def _apply_caveman_line(line):
    tokens = line.split('`')
    out = []
    for idx, chunk in enumerate(tokens):
        if idx % 2 == 1:
            out.append(f'`{chunk}`')
            continue
        seg = chunk
        for pat, repl in _MP_CAVEMAN_PATTERNS:
            seg = pat.sub(repl, seg)
        out.append(seg)
    return ' '.join(''.join(out).split())


def detect_prompt_intent(text):
    l = (text or '').lower()
    has_list = '\n-' in l or '\n•' in l or '\n1.' in l
    if re.search(r'\b(handoff|passation)\b', l):
        return 'Handoff'
    if not has_list and re.search(r'\breprise\b', l) and not re.search(r'\b(bug|ui|ux|plan|cr[ée]e\w*|logiciel|commercialis\w*)\b', l):
        return 'Handoff'
    if re.search(r'\b(bug|erreur|fix|corrig\w*|cass[ée]\w*|crash|plant\w*|r[ée]par\w*|marche\s+pas|fonctionn\w*\s+pas)\b', l):
        return 'Correctif'
    if re.search(r'\b(ui|ux|design|bouton|unslop|lisib\w*|contraste|logo|ic[ôo]ne|[ée]cran|interface|visuel\w*|mise en page)\b', l):
        return 'UI / UX'
    if re.search(r'\b(audit|s[ée]curit\w*|revue|v[ée]rifi\w*|analys\w*)\b', l):
        return 'Audit'
    if re.search(r'\b(commercialis\w*|vendre|vente|lancer|lancement|march[ée]|prix|tarif|mon[ée]tis\w*|client\w*|go[- ]to[- ]market|gtm|publi\w*|app store|mvp|produit)\b', l):
        return 'Produit / Lancement'
    if re.search(r'\b(plan|architect\w*|structure|roadmap|feuille de route|strat[ée]gi\w*|priorit\w*)\b', l):
        return 'Architecture'
    if re.search(r'\b(cr[ée]e\w*|ajoute\w*|impl[ée]ment\w*|build|pr[ée]par\w*|install\w*|finir|finalis\w*|terminer|achev\w*|avancer|travailler sur|logiciel|application|app|site|code|refactor\w*|d[ée]ploy\w*|migr\w*)\b', l):
        return 'Développement'
    if has_list:
        return 'Multi-chantiers'
    return 'Général'


def compact_text(raw, max_lines=14):
    """Deterministic local session/prompt compactor (0 LLM cost). Preserves code, paths, numbers & constraints."""
    trimmed = (raw or '').strip()
    if not trimmed:
        return {
            'tokens_before': 0,
            'tokens_after': 0,
            'saved_tokens': 0,
            'saved_pct': 0.0,
            'lines_before': 0,
            'lines_after': 0,
            'compacted': '',
        }
    tokens_before = est_tokens(trimmed)
    raw_lines = [l.rstrip() for l in trimmed.splitlines() if l.strip()]
    lines_before = len(raw_lines)

    seen = set()
    kept_code = []
    priority_lines = []
    other_lines = []
    in_code = False

    key_pat = re.compile(
        r'(/[\w./-]+|`[^`]+`|\b\d{1,4}(?:[.,]\d+)?\s*(?:%|€|\$|CHF|tok|ms|s|Go|MB|GB)\b|'
        r'\b(?:erreur|bug|fail|pass|ok|bloqu\w*|todo|reste|objectif|contrainte|preuve|sha|commit|branche|pr\s*#?\d+|décision|action)\b)',
        re.IGNORECASE,
    )
    noise_pat = re.compile(
        r'^(?:bonjour|bonsoir|salut|coucou|merci|hello|hi|hey|ok|parfait|super|d[\'’]accord|compris|entendu|bien sûr|voici)[\s,!.:]*$',
        re.IGNORECASE,
    )

    for line in raw_lines:
        stripped = line.strip()
        if stripped.startswith('```'):
            in_code = not in_code
            kept_code.append(stripped)
            continue
        if in_code:
            if len(kept_code) < 12:
                kept_code.append(line[:140])
            continue
        if noise_pat.match(stripped):
            continue
        norm = stripped
        for pat in _MP_FILLER_PATTERNS:
            norm = pat.sub('', norm)
        for pat, repl in _MP_COMPRESS_PATTERNS:
            norm = pat.sub(repl, norm)
        norm = ' '.join(norm.split()).strip(' ,;')
        if not norm or len(norm) < 3:
            continue
        dedup = norm.lower()
        if dedup in seen:
            continue
        seen.add(dedup)
        if key_pat.search(norm):
            priority_lines.append(norm)
        else:
            other_lines.append(norm)

    selected = []
    for item in priority_lines:
        if len(selected) >= max_lines:
            break
        selected.append(item if item.startswith('-') else f'- {item}')
    for item in other_lines:
        if len(selected) >= max_lines:
            break
        selected.append(item if item.startswith('-') else f'- {item}')
    if kept_code:
        selected.extend(kept_code[:12])

    compacted = 'Contexte compacté :\n' + '\n'.join(selected) if selected else trimmed
    if est_tokens(compacted) > tokens_before and len(selected) > 0:
        # Strip header when it would inflate a very short input
        plain = '\n'.join(s[2:] if s.startswith('- ') else s for s in selected)
        compacted = plain if est_tokens(plain) <= tokens_before else trimmed

    tokens_after = est_tokens(compacted)
    saved = max(0, tokens_before - tokens_after)
    return {
        'tokens_before': tokens_before,
        'tokens_after': tokens_after,
        'saved_tokens': saved,
        'saved_pct': round((saved / tokens_before) * 100.0, 1) if tokens_before > 0 else 0.0,
        'lines_before': lines_before,
        'lines_after': len(compacted.splitlines()),
        'compacted': compacted,
    }


def _structured_brief(compact_only, intent, rules_cfg=None):
    """Build a crisp, immediately usable structured brief (replaces retired prompt-master)."""
    goal = compact_only.strip()
    if goal:
        goal = goal[0].upper() + goal[1:]
    intent_proof = {
        'Correctif': 'Reproduire le bug → patch minimal → test ciblé PASS + avant/après.',
        'UI / UX': 'Contraste lisible, zéro surcharge, responsive et capture avant/après si possible.',
        'Audit': 'Constats prouvés (fichier:ligne), risques classés, verdict PASS/RÉSERVES/FAIL (lecture seule).',
        'Architecture': 'Options courtes comparées, risques, choix recommandé et étapes bornées.',
        'Handoff': 'Dépôt, branche, SHA, changements, preuves, limites et prochaine action exacte.',
        'Produit / Lancement': 'Cible, offre, canal prioritaire, métrique de succès et risques.',
        'Développement': 'Implémentation minimale complète, tests ciblés PASS et diff propre.',
        'Multi-chantiers': 'Traiter dans l’ordre de priorité avec preuve courte par point.',
    }.get(intent, 'Résultat vérifiable, hypothèses explicites et limites restantes.')
    constraints = 'Préserver l’existant · zéro push/install/coût sans GO'
    if isinstance(rules_cfg, dict):
        extras = []
        if rules_cfg.get('karpathy'):
            extras.append('Karpathy')
        if rules_cfg.get('pocock'):
            extras.append('Pocock')
        if rules_cfg.get('ponytail'):
            extras.append('Ponytail')
        if rules_cfg.get('kowalski') or intent == 'UI / UX':
            extras.append('Kowalski')
        if extras:
            constraints += ' · ' + '/'.join(extras)
    return (
        f'Objectif ({intent}) : {goal}\n'
        f'Contraintes : {constraints}.\n'
        f'Preuve : {intent_proof}'
    )


def optimize_prompt(raw, caveman=False, rules_cfg=None, include_rules=False, mode='compact'):
    """Local, deterministic Master Prompt optimizer (0 AI cost). Replaces retired external prompt-master."""
    cfg = {
        'optimum_frontier': True,
        'karpathy': True,
        'pocock': True,
        'ponytail': True,
        'kowalski': False,
    }
    if isinstance(rules_cfg, dict):
        cfg.update(rules_cfg)
    trimmed = (raw or '').strip()
    if not trimmed:
        return {
            'intent': 'Général',
            'mode': mode,
            'prompt_master_status': 'built-in',
            'tokens_before': 0,
            'tokens_after': 0,
            'saved_tokens': 0,
            'saved_pct': 0.0,
            'compact_tokens': 0,
            'compact_saved_pct': 0.0,
            'applied_rules': [],
            'rewritten': '',
            'compact_only': '',
        }

    tokens_before = est_tokens(trimmed)
    intent = detect_prompt_intent(trimmed)
    rules = []
    working = trimmed

    removed_anti = False
    for pat in _MP_LEGACY_ANTI_PATTERNS:
        nxt = pat.sub('', working)
        if nxt != working:
            removed_anti = True
            working = nxt
    if removed_anti:
        rules.append('Anti-patterns retirés')

    removed_filler = False
    for pat in _MP_FILLER_PATTERNS:
        nxt = pat.sub('', working)
        if nxt != working:
            removed_filler = True
            working = nxt
    for pat, repl in _MP_COMPRESS_PATTERNS:
        nxt = pat.sub(repl, working)
        if nxt != working:
            removed_filler = True
            working = nxt
    if removed_filler:
        rules.append('Bruit retiré')

    calmed_caps = False
    out_lines = []
    for raw_line in working.splitlines():
        words = raw_line.split(' ')
        norm_words = []
        for w in words:
            letters = ''.join(ch for ch in w if ch.isalpha())
            if len(letters) >= 4 and letters == letters.upper() and letters not in _MP_ALLOWED_ACRONYMS:
                calmed_caps = True
                norm_words.append(w.lower())
            else:
                norm_words.append(w)
        out_lines.append(' '.join(norm_words))
    if calmed_caps:
        working = '\n'.join(out_lines)
        rules.append('Ton calibré')

    seen = set()
    clean_lines = []
    removed_dup = False
    for raw_line in working.splitlines():
        line = ' '.join(raw_line.split()).strip(' ,;')
        if not line:
            continue
        key = line.lower()
        if key in seen:
            removed_dup = True
        else:
            seen.add(key)
            clean_lines.append(line)
    if removed_dup:
        rules.append('Doublons supprimés')

    processed_lines = [x for x in (_apply_caveman_line(l) for l in clean_lines) if x] if caveman else clean_lines
    if caveman and processed_lines != clean_lines:
        rules.append('Caveman')

    raw_compact = '\n'.join(processed_lines)
    compact_only = (raw_compact[0].upper() + raw_compact[1:]) if raw_compact else ''
    if not compact_only or est_tokens(compact_only) > tokens_before:
        compact_only = trimmed

    lower = compact_only.lower()
    has_explicit_discipline = any(k in lower for k in ('karpathy', 'pocock', 'ponytail', 'kowalski', 'optimum-frontier'))

    if mode == 'structured':
        rewritten = _structured_brief(compact_only, intent, rules_cfg if isinstance(rules_cfg, dict) else None)
        rules.append('Brief structuré')
    elif len(processed_lines) >= 3:
        head = processed_lines[0]
        capped = head[0].upper() + head[1:] if len(head) > 1 else head.upper()
        rest = '\n'.join(l if l.startswith('-') else f'- {l}' for l in processed_lines[1:])
        rewritten = f'{capped}\n{rest}'
        rules.append('Structure concise')
    elif processed_lines:
        first = processed_lines[0]
        capped = first[0].upper() + first[1:] if len(first) > 1 else first.upper()
        rewritten = f'{capped}\n{processed_lines[1]}' if len(processed_lines) == 2 else capped
    else:
        rewritten = compact_only

    is_actionable = intent != 'Général' or tokens_before >= 12 or caveman
    should_inject_rules = mode != 'structured' and (bool(include_rules) or isinstance(rules_cfg, dict))
    if should_inject_rules and not has_explicit_discipline and is_actionable:
        parts = []
        if cfg.get('optimum_frontier'):
            parts.append('OF (faits≠hypothèses, 0 push/install/coût sans GO)')
        if cfg.get('karpathy'):
            parts.append('Karpathy (hypothèses, patch minimal)')
        if cfg.get('pocock'):
            parts.append('Pocock (reproduire→test→preuve)')
        if cfg.get('ponytail'):
            parts.append('Ponytail (minimum complet)')
        if cfg.get('kowalski') or intent == 'UI / UX':
            parts.append('Kowalski (UI sobre, contraste, capture)')
        if caveman:
            parts.append('Sortie caveman (0 blabla, faits+code)')
        if parts:
            rewritten += '\nRègles : ' + ' · '.join(parts) + '.'
            rules.append(f'Règles dures ({len(parts)})')

    if mode == 'compact' and (not rewritten or est_tokens(rewritten) > tokens_before) and not should_inject_rules:
        rewritten = trimmed
        rules = ['Déjà optimal']

    if not rules:
        rules.append('Déjà optimal')

    tokens_after = est_tokens(rewritten)
    saved_tokens = tokens_before - tokens_after
    saved_pct = round((saved_tokens / tokens_before) * 100.0, 1) if tokens_before > 0 else 0.0
    compact_tokens = est_tokens(compact_only)
    compact_saved_pct = round(((tokens_before - compact_tokens) / tokens_before) * 100.0, 1) if tokens_before > 0 else 0.0

    return {
        'intent': intent,
        'mode': mode,
        'prompt_master_status': 'built-in',
        'tokens_before': tokens_before,
        'tokens_after': tokens_after,
        'saved_tokens': saved_tokens,
        'saved_pct': saved_pct,
        'compact_tokens': compact_tokens,
        'compact_saved_pct': compact_saved_pct,
        'applied_rules': rules,
        'rewritten': rewritten,
        'compact_only': compact_only,
    }


def recommend_route(raw_prompt, providers=None):
    """Local SDE-compatible tier router (0 network) combining prompt complexity & remaining quota."""
    opt = optimize_prompt(raw_prompt)
    intent = opt['intent']
    tokens = opt['tokens_after']
    lower = (raw_prompt or '').lower()

    if intent in ('Audit', 'Architecture') or any(k in lower for k in ('contre-audit', 'migration', 'multi-agent', 'protocole')):
        tier = 'multi_expert'
        tier_label = 'Multi-agent / Approfondi'
        reason = 'Tâche architecture, sécurité ou audit complexe'
    elif intent in ('Correctif', 'Développement', 'UI / UX') and tokens >= 22:
        tier = 'deep_single'
        tier_label = 'Approfondi (1 modèle)'
        reason = 'Tâche technique substantielle nécessitant raisonnement ciblé'
    else:
        tier = 'fast_single'
        tier_label = 'Rapide / Économique'
        reason = 'Demande courte ou ciblée : modèle rapide suffisant'

    switch_suggestion = None
    active_provider = None
    if providers:
        active_provider = next((p for p in providers if p.get('is_active')), providers[0])
        if active_provider and active_provider.get('low_remaining_alert'):
            alternatives = [
                p for p in providers
                if p.get('id') != active_provider.get('id') and not p.get('low_remaining_alert')
            ]
            if alternatives:
                switch_suggestion = {
                    'from': active_provider.get('id'),
                    'to': alternatives[0].get('id'),
                    'to_name': alternatives[0].get('name'),
                    'reason': 'Quota actif < 10 % : bascule recommandée avant coupure',
                }

    return {
        'schema': 'usage-control.sde-route.v1',
        'tier': tier,
        'tier_label': tier_label,
        'reason': reason,
        'intent': intent,
        'tokens_after': tokens,
        'active_provider': active_provider.get('id') if active_provider else None,
        'switch_suggestion': switch_suggestion,
    }


def build_providers(codex, claude, opencode, gemini=None, pinned_provider='auto', include_extras=True, extra_providers=None, custom_extensions=None):
    """Build clean list of real AI providers and resolve which one is currently active."""
    providers = []

    if codex:
        q_wins = codex.get('quota_windows') or []
        min_rem = min([w['remaining_pct'] for w in q_wins if w.get('is_quota')], default=codex.get('remaining_pct'))
        low_alert = any(w.get('low_alert') for w in q_wins)
        providers.append({
            'id': 'openai',
            'name': 'OpenAI',
            'plan': f"Codex · {codex.get('plan_type', 'Plus')}",
            'model': codex.get('model'),
            'status': 'active',
            'last_activity_ts': float(codex.get('last_activity_ts') or 0.0),
            'windows': q_wins,
            'context_used': codex.get('total_tokens'),
            'context_window': codex.get('context_window'),
            'context_pct': codex.get('context_pct'),
            'tok_per_sec': codex.get('tok_per_sec'),
            'avg_tok_per_sec': codex.get('avg_tok_per_sec'),
            'speed_source': codex.get('speed_source'),
            'needs_compact': bool(codex.get('needs_compact')),
            'low_remaining_alert': low_alert,
            'min_remaining_pct': min_rem,
            'quota_source': 'Quota serveur (5h / 7j)',
        })

    if claude:
        providers.append({
            'id': 'claude',
            'name': 'Anthropic · Claude',
            'plan': 'Claude Code',
            'model': claude.get('model'),
            'status': 'active',
            'last_activity_ts': float(claude.get('last_activity_ts') or 0.0),
            'windows': [{'label': '5h', 'detail': 'Quota serveur non exposé en local', 'is_quota': False, 'source': 'Contexte local', 'low_alert': False}],
            'context_used': claude.get('total_tokens'),
            'context_window': claude.get('context_window'),
            'context_pct': claude.get('context_pct'),
            'tok_per_sec': claude.get('tok_per_sec'),
            'avg_tok_per_sec': claude.get('avg_tok_per_sec'),
            'speed_source': claude.get('speed_source'),
            'needs_compact': bool(claude.get('needs_compact')),
            'low_remaining_alert': False,
            'min_remaining_pct': claude.get('remaining_pct'),
            'quota_source': 'Contexte local (quota cloud non exposé)',
        })

    oc_wins = opencode_windows_usage() if opencode is not None else []
    if opencode or oc_wins:
        providers.append({
            'id': 'opencode',
            'name': 'OpenCode Go',
            'plan': 'Multi-modèles',
            'model': opencode.get('model') if opencode else '—',
            'status': 'active',
            'last_activity_ts': float((opencode or {}).get('last_activity_ts') or 0.0),
            'windows': oc_wins,
            'context_used': opencode.get('total_tokens') if opencode else None,
            'context_window': opencode.get('context_window') if opencode else None,
            'context_pct': None,
            'tok_per_sec': opencode.get('tok_per_sec') if opencode else None,
            'avg_tok_per_sec': opencode.get('avg_tok_per_sec') if opencode else None,
            'speed_source': opencode.get('speed_source') if opencode else None,
            'needs_compact': False,
            'low_remaining_alert': False,
            'min_remaining_pct': None,
            'quota_source': 'Usage local (5h / 7j / 30j)',
        })

    gem = gemini if gemini is not None else gemini_local_usage()
    if gem:
        providers.append(gem)

    existing_ids = {p['id'] for p in providers}
    gemini_covers_agy = any(p['id'] == 'gemini' and 'antigravity' in (p.get('plan') or '').lower() for p in providers)
    if include_extras:
        extras = extra_providers if extra_providers is not None else detect_extra_providers()
        for ep in extras:
            if ep['id'] == 'antigravity' and gemini_covers_agy:
                continue
            if ep['id'] not in existing_ids:
                providers.append(ep)
                existing_ids.add(ep['id'])

    customs = custom_extensions if custom_extensions is not None else load_custom_provider_extensions()
    for cp in customs:
        if cp['id'] not in existing_ids:
            providers.append(cp)
            existing_ids.add(cp['id'])

    # Resolve currently active provider: manual pin > most recent active primary session
    active_id = None
    active_mode = 'auto'
    if pinned_provider and pinned_provider != 'auto':
        if any(p['id'] == pinned_provider for p in providers):
            active_id = pinned_provider
            active_mode = 'manual'
    if not active_id and providers:
        primary_active = [p for p in providers if p.get('status') == 'active']
        pool = primary_active if primary_active else providers
        best = max(pool, key=lambda p: float(p.get('last_activity_ts') or 0.0))
        active_id = best['id']
        active_mode = 'auto'

    for p in providers:
        p['is_active'] = (p['id'] == active_id)

    # Sort: active first, then primary 'active' status, then most recent activity
    providers.sort(key=lambda p: (not p['is_active'], p.get('status') != 'active', -float(p.get('last_activity_ts') or 0.0)))
    return providers, active_id, active_mode


def last_team_run():
    p = Path.home() / '.local/state/sheikh-opt/last-run.json'
    if not p.is_file():
        return None
    try:
        return json.loads(p.read_text(encoding='utf-8'))
    except Exception:
        return None


def _parse_skill_md(md_path):
    """Extract name, description, and body from a SKILL.md or portable skill markdown file."""
    try:
        text = md_path.read_text(encoding='utf-8', errors='ignore')
    except OSError:
        return '', '', ''
    name = md_path.parent.name if md_path.name.upper() == 'SKILL.MD' else md_path.stem
    desc = ''
    body = text.strip()
    if body.startswith('---'):
        parts = body.split('---', 2)
        if len(parts) == 3:
            fm, rest = parts[1], parts[2].strip()
            for line in fm.splitlines():
                if ':' not in line:
                    continue
                k, v = line.split(':', 1)
                k = k.strip().lower()
                v = v.strip().strip('"').strip("'")
                if k == 'name' and v:
                    name = v
                elif k == 'description' and v:
                    desc = v
            body = rest
    if not desc and body:
        first_line = next((l.strip().lstrip('#').strip() for l in body.splitlines() if l.strip()), '')
        desc = first_line[:110]
    return name, desc[:140], body[:2000]


def builtin_skills():
    """Return Usage Control's portable built-in skills (works with zero personal skills installed)."""
    skills_dir = Path(__file__).resolve().parent / 'skills'
    items = []
    if not skills_dir.is_dir():
        return items
    for md in sorted(skills_dir.glob('*.md'), key=lambda p: p.name.lower()):
        name, desc, body = _parse_skill_md(md)
        if not name or not body:
            continue
        items.append({
            'name': name,
            'source': 'builtin',
            'enabled': True,
            'builtin': True,
            'is_symlink': False,
            'description': desc,
            'body': body,
            'path': str(md),
        })
    return items


def list_skills():
    """List bundled portable skills + local user skills across standard directories."""
    bundled = builtin_skills()
    roots = [
        ('agents', Path.home() / '.agents/skills'),
        ('claude', Path.home() / '.claude/skills'),
        ('codex', Path.home() / '.codex/skills'),
        ('opencode', Path.home() / '.config/opencode/skills'),
    ]
    seen = {}
    for source, root in roots:
        if not root.is_dir():
            continue
        disabled_dir = root / '.disabled'
        for entry in sorted(root.iterdir(), key=lambda x: x.name.lower()):
            if entry.name.startswith('.'):
                continue
            if entry.is_dir() or entry.is_symlink():
                if entry.name not in seen:
                    md = entry / 'SKILL.md'
                    _, desc, _ = _parse_skill_md(md) if md.is_file() else ('', '', '')
                    seen[entry.name] = {
                        'name': entry.name,
                        'source': source,
                        'enabled': True,
                        'builtin': False,
                        'is_symlink': entry.is_symlink(),
                        'description': desc or 'Skill local détecté',
                        'body': None,
                        'path': str(entry),
                    }
        if disabled_dir.is_dir():
            for entry in sorted(disabled_dir.iterdir(), key=lambda x: x.name.lower()):
                if entry.name.startswith('.'):
                    continue
                if entry.is_dir() or entry.is_symlink():
                    if entry.name not in seen:
                        md = entry / 'SKILL.md'
                        _, desc, _ = _parse_skill_md(md) if md.is_file() else ('', '', '')
                        seen[entry.name] = {
                            'name': entry.name,
                            'source': source,
                            'enabled': False,
                            'builtin': False,
                            'is_symlink': entry.is_symlink(),
                            'description': desc or 'Skill local désactivé',
                            'body': None,
                            'path': str(entry),
                        }
    local_sorted = sorted(seen.values(), key=lambda s: (not s['enabled'], s['name'].lower()))
    return bundled + local_sorted


def toggle_skill(name):
    """Reversibly enable/disable a local user skill across standard dirs using .disabled/."""
    if not name or '/' in name or '..' in name or name.startswith('.'):
        raise ValueError('Nom de skill invalide')
    roots = [
        Path.home() / '.agents/skills',
        Path.home() / '.claude/skills',
        Path.home() / '.codex/skills',
        Path.home() / '.config/opencode/skills',
    ]
    new_state = None
    touched = []
    for root in roots:
        if not root.is_dir():
            continue
        active_p = root / name
        disabled_dir = root / '.disabled'
        disabled_p = disabled_dir / name
        if active_p.exists() or active_p.is_symlink():
            disabled_dir.mkdir(exist_ok=True)
            active_p.rename(disabled_p)
            new_state = False
            touched.append(str(disabled_p))
        elif disabled_p.exists() or disabled_p.is_symlink():
            disabled_p.rename(active_p)
            new_state = True
            touched.append(str(active_p))
    if new_state is None:
        raise FileNotFoundError(f'Skill introuvable: {name}')
    return {'name': name, 'enabled': new_state, 'touched': touched}


def _rtk_hook_smoke(rtk_bin, subcmd, payload=None, extra_args=None):
    """Run a tiny real dry-run against `rtk hook` to verify actual rewriting works."""
    if not rtk_bin:
        return False
    try:
        cmd = [rtk_bin, 'hook', subcmd] + (extra_args or [])
        res = subprocess.run(
            cmd,
            input=payload,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
            timeout=3,
        )
        return res.returncode == 0 and 'rtk git status' in (res.stdout or '')
    except Exception:
        return False


def clients_health(team=None):
    """Real cross-client check for RTK, Code Mode, Graphify & Repomix on Codex, T3/OpenCode, Claude & OpenBot."""
    home = Path.home()
    tm = team if team is not None else team_status()
    rtk_bin = tm['rtk']['path']
    opencode_bin = tm['code_mode']['path']
    has_graphify = tm['graphify']['status'] == 'active'
    has_repomix = tm['repomix']['status'] == 'active'

    codex_cfg = home / '.codex/config.toml'
    codex_text = codex_cfg.read_text(encoding='utf-8', errors='ignore') if codex_cfg.is_file() else ''
    codex_rtk_cfg = 'rtk hook codex' in codex_text
    codex_cm = bool(re.search(r'^\s*code_mode\s*=\s*true', codex_text, re.MULTILINE))
    codex_smoke = _rtk_hook_smoke(
        rtk_bin, 'codex',
        payload=json.dumps({
            'hook_event_name': 'PreToolUse',
            'tool_name': 'Bash',
            'permission_mode': 'default',
            'tool_input': {'command': 'git status'},
        }),
    )

    oc_plugin = home / '.config/opencode/plugins/rtk.ts'
    oc_smoke = _rtk_hook_smoke(rtk_bin, 'opencode', extra_args=['git status'])

    claude_cfg = home / '.claude/settings.json'
    claude_text = claude_cfg.read_text(encoding='utf-8', errors='ignore') if claude_cfg.is_file() else ''
    claude_rtk = 'rtk hook claude' in claude_text

    gemini_cfg = home / '.gemini/settings.json'
    gemini_text = gemini_cfg.read_text(encoding='utf-8', errors='ignore') if gemini_cfg.is_file() else ''
    gemini_rtk = 'rtk-hook-gemini' in gemini_text or 'rtk hook gemini' in gemini_text
    agy_smoke = _rtk_hook_smoke(
        rtk_bin, 'antigravity',
        payload=json.dumps({'toolCall': {'name': 'run_command', 'args': {'CommandLine': 'git status'}}}),
    )
    cf_mcp = (home / '.gemini/antigravity-acp/mcp/openbot_cloudflare').is_dir() or 'cloudflare' in codex_text.lower()

    def _entry(cid, label, rtk_ok, cm_ok, note):
        score = sum(1 for x in (rtk_ok, cm_ok, has_graphify, has_repomix) if x)
        return {
            'id': cid,
            'name': label,
            'rtk': rtk_ok,
            'code_mode': cm_ok,
            'graphify': has_graphify,
            'repomix': has_repomix,
            'score': score,
            'status': 'OK' if score == 4 else ('Partiel' if score >= 2 else 'À configurer'),
            'note': note,
        }

    return [
        _entry(
            'codex', 'Codex',
            codex_rtk_cfg and codex_smoke,
            codex_cm,
            'Hook RTK vérifié' if (codex_rtk_cfg and codex_smoke) else ('Hook présent, rewrite non confirmé' if codex_rtk_cfg else 'Ajouter rtk hook codex dans config.toml'),
        ),
        _entry(
            't3_opencode', 'T3 / OpenCode',
            oc_plugin.is_file() and oc_smoke,
            bool(opencode_bin),
            'Plugin RTK + CLI OK' if (oc_plugin.is_file() and opencode_bin and oc_smoke) else ('OpenCode absent du PATH' if not opencode_bin else 'Plugin rtk.ts manquant'),
        ),
        _entry(
            'claude', 'Claude Code',
            claude_rtk and bool(rtk_bin),
            bool(opencode_bin) or cf_mcp,
            'Hook Claude OK' if claude_rtk else 'Ajouter rtk hook claude dans settings.json',
        ),
        _entry(
            'openbot_gemini', 'OpenBot / Gemini',
            gemini_rtk and agy_smoke,
            cf_mcp,
            'Gemini hook + Cloudflare MCP' if (gemini_rtk and cf_mcp) else 'RTK via règles/hook Antigravity',
        ),
    ]


def team_status():
    """Detect real local status of optional token-saving accelerators (generic, zero hardcoded claims)."""
    home = Path.home()
    rtk_bin = shutil.which('rtk') or (str(home / '.local/bin/rtk') if (home / '.local/bin/rtk').is_file() else None)
    rtk_ver = None
    if rtk_bin:
        try:
            rtk_ver = run(rtk_bin, '--version', timeout=5).decode().strip()
        except Exception:
            rtk_ver = 'installé'

    graphify_bin = (
        shutil.which('sheikh-graphify')
        or shutil.which('graphify')
        or (str(home / '.local/bin/sheikh-graphify') if (home / '.local/bin/sheikh-graphify').is_file() else None)
    )
    repomix_bin = (
        shutil.which('sheikh-repomix')
        or shutil.which('repomix')
        or (str(home / '.local/bin/sheikh-repomix') if (home / '.local/bin/sheikh-repomix').is_file() else None)
    )
    repomix_ver = None
    if repomix_bin:
        try:
            repomix_ver = run(repomix_bin, '--version', timeout=10).decode().strip()
        except Exception:
            repomix_ver = 'installé'

    opencode_bin = _find_opencode_bin()
    cf_configured = (home / '.gemini/antigravity-acp/mcp/openbot_cloudflare').is_dir()
    if not cf_configured:
        for cfg in (home / '.codex/config.toml', home / '.gemini/settings.json'):
            if cfg.is_file():
                try:
                    if 'cloudflare' in cfg.read_text(encoding='utf-8', errors='ignore').lower():
                        cf_configured = True
                        break
                except OSError:
                    pass

    return {
        'rtk': {
            'status': 'active' if rtk_bin else 'optional',
            'version': rtk_ver or 'non installé',
            'path': rtk_bin,
            'benefit': 'Compresse les sorties shell/git/tests avant qu’elles n’entrent dans le contexte.',
            'install_cmd': 'brew install rtk-ai/tap/rtk',
        },
        'code_mode': {
            'status': 'active' if (cf_configured or opencode_bin) else 'optional',
            'version': 'OpenCode + Cloudflare MCP' if (cf_configured and opencode_bin) else ('Cloudflare MCP' if cf_configured else ('OpenCode' if opencode_bin else 'non installé')),
            'path': opencode_bin,
            'benefit': 'Exécute les lots d’appels API dans un bac à sable et ne renvoie que le résultat filtré.',
            'install_cmd': 'brew install opencode',
        },
        'graphify': {
            'status': 'active' if graphify_bin else 'optional',
            'version': 'AST local (0 LLM)' if graphify_bin else 'non installé',
            'path': graphify_bin,
            'benefit': 'Cartographie l’architecture d’un dépôt localement sans lire tous les fichiers.',
            'install_cmd': 'uv tool install graphifyy',
        },
        'repomix': {
            'status': 'active' if repomix_bin else 'optional',
            'version': f'{repomix_ver}' if repomix_ver else 'non installé',
            'path': repomix_bin,
            'benefit': 'Empaquette un dépôt proprement avec contrôle Secretlint avant analyse.',
            'install_cmd': 'npm i -g repomix',
        },
    }


def build_accelerators(team, rtk_bd, oc_latest):
    """Build honest, user-friendly optional accelerators list (0 hardcoded fake percentages)."""
    rtk_installed = team['rtk']['status'] == 'active'
    rtk_saved = int((rtk_bd or {}).get('total_saved') or 0)
    rtk_pct = float((rtk_bd or {}).get('filtered_pct') or 0.0)
    cm_sessions = int((oc_latest or {}).get('codemode_sessions') or 0)

    return [
        {
            'id': 'rtk',
            'name': 'RTK (Filtre terminal)',
            'installed': rtk_installed,
            'status': 'Actif' if rtk_installed else 'Optionnel',
            'measured': f"{rtk_saved:,} tok économisés (-{rtk_pct:.1f} % sur cmds filtrées)".replace(',', ' ') if (rtk_installed and rtk_saved > 0) else ('Installé · en attente de commandes' if rtk_installed else 'Non installé'),
            'benefit': team['rtk']['benefit'],
            'install_cmd': team['rtk']['install_cmd'],
        },
        {
            'id': 'code_mode',
            'name': 'Code Mode (Lots API)',
            'installed': team['code_mode']['status'] == 'active',
            'status': 'Actif' if team['code_mode']['status'] == 'active' else 'Optionnel',
            'measured': f"{cm_sessions} sessions Code Mode enregistrées" if (team['code_mode']['status'] == 'active' and cm_sessions > 0) else ('Actif · gain variable selon les lots' if team['code_mode']['status'] == 'active' else 'Non installé'),
            'benefit': team['code_mode']['benefit'],
            'install_cmd': team['code_mode']['install_cmd'],
        },
        {
            'id': 'graphify',
            'name': 'Graphify (Carte AST locale)',
            'installed': team['graphify']['status'] == 'active',
            'status': 'Actif' if team['graphify']['status'] == 'active' else 'Optionnel',
            'measured': 'Actif · AST local 0 LLM (mesuré par dépôt)' if team['graphify']['status'] == 'active' else 'Non installé',
            'benefit': team['graphify']['benefit'],
            'install_cmd': team['graphify']['install_cmd'],
        },
        {
            'id': 'repomix',
            'name': 'Repomix (Empaquetage sûr)',
            'installed': team['repomix']['status'] == 'active',
            'status': 'Actif' if team['repomix']['status'] == 'active' else 'Optionnel',
            'measured': 'Actif · Secretlint ON (mesuré par export)' if team['repomix']['status'] == 'active' else 'Non installé',
            'benefit': team['repomix']['benefit'],
            'install_cmd': team['repomix']['install_cmd'],
        },
    ]


def build_snapshot(repo=None):
    """Build a complete privacy-safe local snapshot (zero prompt or secret text)."""
    cfg = load_config()
    rtk_data = None
    try:
        rtk_data = report(repo)
    except (SystemExit, Exception):
        bd = rtk_sqlite_breakdown()
        if bd:
            rtk_data = {'rtk_breakdown': bd}

    codex = None
    sessions = []
    try:
        codex = codex_latest_usage()
        sessions.append(codex)
    except Exception:
        pass
    claude = claude_latest_usage()
    if claude:
        sessions.append(claude)
    oc = opencode_latest_usage()
    if oc:
        sessions.append(oc)

    providers, active_id, active_mode = build_providers(
        codex, claude, oc, pinned_provider=cfg.get('pinned_provider', 'auto')
    )
    record_snapshot_if_due(active_id, providers)

    alerts = []
    for p in providers:
        for w in p.get('windows') or []:
            if w.get('is_quota') and w.get('low_alert'):
                alerts.append({
                    'provider_id': p['id'],
                    'provider': p['name'],
                    'model': p.get('model') or '',
                    'window': w['label'],
                    'remaining_pct': w['remaining_pct'],
                    'reset_in': w.get('reset_in'),
                    'is_active_provider': p['id'] == active_id,
                    'message': f"{p['name']} ({w['label']}) : {w['remaining_pct']}% restant ({w.get('reset_in') or 'reset bientôt'}). Prépare le handoff.",
                })

    compact_alerts = [
        {
            'provider_id': p['id'],
            'provider': p['name'],
            'model': p.get('model') or '',
            'context_pct': p['context_pct'],
            'is_active_provider': p['id'] == active_id,
            'message': f"Contexte {p['name']} à {p['context_pct']}% : pense à compacter la conversation.",
        }
        for p in providers if p.get('needs_compact')
    ]

    bd = (rtk_data or {}).get('rtk_breakdown') or {}
    mp = prompt_savings_summary()
    rtk_saved = int(bd.get('total_saved') or 0)
    rtk_in = int(bd.get('filtered_input') or 0)
    rtk_today_saved = int(bd.get('today_saved') or 0)
    rtk_today_in = int(bd.get('today_input') or 0)

    tot_saved = rtk_saved + mp['saved_tokens']
    tot_in = rtk_in + mp['total_before']
    tot_pct = round(100.0 * tot_saved / tot_in, 1) if tot_in > 0 else 0.0

    day_saved = rtk_today_saved + mp['today_saved']
    day_in = rtk_today_in + mp['today_before']
    day_pct = round(100.0 * day_saved / day_in, 1) if day_in > 0 else 0.0

    team = team_status()
    accelerators = build_accelerators(team, bd, oc)
    clients = clients_health(team)
    gpu = gpu_metrics()
    skills = list_skills()
    active_p = next((p for p in providers if p.get('is_active')), None)
    speed = {
        'tok_per_sec': active_p.get('tok_per_sec') if active_p else None,
        'avg_tok_per_sec': active_p.get('avg_tok_per_sec') if active_p else None,
        'source': active_p.get('speed_source') if active_p else None,
        'provider_id': active_p.get('id') if active_p else None,
    }

    savings = {
        'total_saved_tokens': tot_saved,
        'total_saved_pct': tot_pct,
        'today_saved_tokens': day_saved,
        'today_saved_pct': day_pct,
        'rtk_saved_tokens': rtk_saved,
        'rtk_filtered_pct': float(bd.get('filtered_pct') or 0.0),
        'rtk_global_pct': float(bd.get('global_pct') or 0.0),
        'rtk_bypass_proxy_pct': float(bd.get('bypass_proxy_pct') or 0.0),
        'rtk_today_saved': rtk_today_saved,
        'rtk_today_pct': float(bd.get('today_pct') or 0.0),
        'rtk_today_bypass_pct': float(bd.get('today_bypass_pct') or 0.0),
        'rtk_bypass_alert': bool(bd.get('bypass_alert')),
        'master_prompt': mp,
        'installed_accelerators': sum(1 for a in accelerators if a['installed']),
        'total_accelerators': len(accelerators),
    }

    return {
        'schema_version': 'usage-control.snapshot.v4',
        'generated_at': datetime.datetime.now(datetime.timezone.utc).isoformat(),
        'privacy': 'Métadonnées locales uniquement : aucun texte de prompt, aucune réponse, aucun secret.',
        'active_provider_id': active_id,
        'active_provider_mode': active_mode,
        'pinned_provider': cfg.get('pinned_provider', 'auto'),
        'storage': storage_info(),
        'gpu': gpu,
        'speed': speed,
        'team': team,
        'clients': clients,
        'accelerators': accelerators,
        'savings': savings,
        'last_team_run': last_team_run(),
        'rtk': rtk_data,
        'providers': providers,
        'sessions': sessions,
        'alerts': alerts,
        'compact_alerts': compact_alerts,
        'skills': skills,
        'builtin_skills_count': sum(1 for s in skills if s.get('builtin')),
        'latestSession': sessions[0] if sessions else None,
    }


def write_snapshot_js(output_path, repo=None):
    snap = build_snapshot(repo)
    out = Path(output_path)
    out.write_text(
        '// Généré localement par usage_control.py — métadonnées uniquement, zéro prompt.\n'
        'window.USAGE_CONTROL_SNAPSHOT = ' + json.dumps(snap, ensure_ascii=False, indent=2) + ';\n',
        encoding='utf-8',
    )
    return snap


def serve(directory, port=8765):
    class Handler(http.server.SimpleHTTPRequestHandler):
        def __init__(self, *args, **kwargs):
            super().__init__(*args, directory=str(directory), **kwargs)

        def do_GET(self):
            if self.path == '/api/snapshot':
                data = json.dumps(build_snapshot(), ensure_ascii=False).encode('utf-8')
                self.send_response(200)
                self.send_header('Content-Type', 'application/json; charset=utf-8')
                self.send_header('Cache-Control', 'no-store')
                self.send_header('Content-Length', str(len(data)))
                self.end_headers()
                self.wfile.write(data)
                return
            if self.path.startswith('/api/optimize?'):
                from urllib.parse import parse_qs, urlparse
                qs = parse_qs(urlparse(self.path).query)
                raw = (qs.get('prompt') or [''])[0]
                data = json.dumps(optimize_prompt(raw), ensure_ascii=False).encode('utf-8')
                self.send_response(200)
                self.send_header('Content-Type', 'application/json; charset=utf-8')
                self.send_header('Cache-Control', 'no-store')
                self.send_header('Content-Length', str(len(data)))
                self.end_headers()
                self.wfile.write(data)
                return
            super().do_GET()

    server = http.server.ThreadingHTTPServer(('127.0.0.1', port), Handler)
    print(f'Usage-control disponible sur http://127.0.0.1:{port} (Ctrl+C pour arrêter)')
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repo', help='Trusted local Git repository')
    parser.add_argument('--codex-latest', action='store_true', help='Export Codex model/token metadata only')
    parser.add_argument('--codex-sessions', help='Optional local Codex sessions directory')
    parser.add_argument('--snapshot', action='store_true', help='Write snapshot.js next to index.html and print JSON summary')
    parser.add_argument('--json', action='store_true', help='Print privacy-safe JSON snapshot to stdout without writing files')
    parser.add_argument('--list-skills', action='store_true', help='List local skills and their enabled/disabled state')
    parser.add_argument('--toggle-skill', metavar='NAME', help='Reversibly toggle a local skill on/off')
    parser.add_argument('--set-provider', metavar='ID', help='Pin active provider (auto, openai, claude, opencode, gemini)')
    parser.add_argument('--record-prompt', nargs=3, metavar=('BEFORE', 'AFTER', 'INTENT'), help='Record anonymous Master Prompt token stats')
    parser.add_argument('--optimize', metavar='PROMPT', help='Optimize a prompt locally using Master Prompt rules (0 network)')
    parser.add_argument('--mode', choices=('compact', 'structured'), default='compact', help='Master Prompt mode: compact or structured')
    parser.add_argument('--compact', metavar='TEXT', help='Compact pasted session notes/prompt locally (0 network)')
    parser.add_argument('--route', metavar='PROMPT', help='Recommend an SDE-compatible model tier and quota failover locally')
    parser.add_argument('--serve', action='store_true', help='Serve Usage-control locally on 127.0.0.1 with live /api/snapshot')
    parser.add_argument('--port', type=int, default=8765, help='Local HTTP port for --serve (default: 8765)')
    args = parser.parse_args()

    if args.codex_latest:
        print(json.dumps(codex_latest_usage(args.codex_sessions), indent=2))
    elif args.list_skills:
        print(json.dumps(list_skills(), ensure_ascii=False, indent=2))
    elif args.toggle_skill:
        print(json.dumps(toggle_skill(args.toggle_skill), ensure_ascii=False, indent=2))
    elif args.set_provider:
        cfg = save_config({'pinned_provider': args.set_provider.strip().lower()})
        print(json.dumps(cfg, ensure_ascii=False, indent=2))
    elif args.record_prompt:
        b, a, intent = args.record_prompt
        print(json.dumps(record_prompt_stat(int(b), int(a), intent), ensure_ascii=False, indent=2))
    elif args.compact:
        print(json.dumps(compact_text(args.compact), ensure_ascii=False, indent=2))
    elif args.optimize:
        print(json.dumps(optimize_prompt(args.optimize, mode=args.mode), ensure_ascii=False, indent=2))
    elif args.route:
        snap = build_snapshot(repo=args.repo)
        print(json.dumps(recommend_route(args.route, snap.get('providers')), ensure_ascii=False, indent=2))
    elif args.json:
        print(json.dumps(build_snapshot(repo=args.repo), ensure_ascii=False))
    elif args.snapshot:
        here = Path(__file__).resolve().parent
        snap = write_snapshot_js(here / 'snapshot.js', repo=args.repo)
        print(json.dumps(snap, ensure_ascii=False, indent=2))
    elif args.serve:
        serve(Path(__file__).resolve().parent, port=args.port)
    else:
        print(json.dumps(report(args.repo), indent=2))
