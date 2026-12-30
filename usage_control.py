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
    'show_bar_speed': True,
    'show_bar_savings': True,
    'show_bar_host': True,
    'default_repo_path': '',
    'language': 'en',
    'provider_limits': {},
}

_RESERVED_PROVIDER_IDS = {
    'auto', 'openai', 'claude', 'opencode', 'gemini', 'cursor', 'windsurf',
    'copilot', 'antigravity', 't3code', 'openbot', 'aider', 'openrouter',
}

_SECRET_PATTERNS = [
    re.compile(r'\bsk-[A-Za-z0-9_-]{12,}'),
    re.compile(r'\bBearer\s+[A-Za-z0-9._\-]{12,}', re.IGNORECASE),
    re.compile(r'\bgh[pousr]_[A-Za-z0-9]{16,}'),
    re.compile(r'\bxox[baprs]-[A-Za-z0-9-]{12,}'),
    re.compile(r'\bAIza[0-9A-Za-z_\-]{20,}'),
    re.compile(r'-----BEGIN\s+(?:[A-Z ]+\s+)?PRIVATE KEY-----'),
]

_SENSITIVE_PATH_PATTERNS = [
    re.compile(r'(?:^|/)\.env(?:\.[^/]+)?$', re.IGNORECASE),
    re.compile(r'(?:secret|token|credential|password|id_rsa|id_ed25519)', re.IGNORECASE),
    re.compile(r'\.(?:pem|key|p12|pfx|jks|sqlite3?|db)$', re.IGNORECASE),
]

_SLUG_RE = re.compile(r'^[a-z0-9][a-z0-9_-]{0,38}$')


def _validate_slug(raw, label='identifiant'):
    slug = re.sub(r'[^a-z0-9_-]+', '-', str(raw or '').strip().lower()).strip('-_')
    if not slug or not _SLUG_RE.match(slug) or '..' in slug or '/' in slug:
        raise ValueError(f'{label.capitalize()} invalide (lettres minuscules, chiffres, - ou _)')
    return slug


def _assert_no_secrets(value, label='champ'):
    text = json.dumps(value, ensure_ascii=False) if not isinstance(value, str) else value
    for pat in _SECRET_PATTERNS:
        if pat.search(text):
            raise ValueError(f'Secret détecté dans {label} : stockage refusé (utilise Keychain ou variable d’environnement).')


def _is_sensitive_path(rel_path):
    p = str(rel_path or '').strip().strip('"')
    return any(pat.search(p) for pat in _SENSITIVE_PATH_PATTERNS)


def _alert_threshold(cfg=None):
    c = cfg if isinstance(cfg, dict) else load_config()
    try:
        return max(1.0, min(50.0, float(c.get('alert_threshold_pct', 10.0))))
    except (TypeError, ValueError):
        return 10.0


def _compact_threshold(cfg=None):
    c = cfg if isinstance(cfg, dict) else load_config()
    try:
        return max(20.0, min(99.0, float(c.get('compact_threshold_pct', 75.0))))
    except (TypeError, ValueError):
        return 75.0


def _safe_write_file(target_path, content):
    """Write a file atomically with strict 0600 permissions."""
    target_path.parent.mkdir(parents=True, exist_ok=True)
    try:
        os.chmod(target_path.parent, 0o700)
    except OSError:
        pass
    tmp = target_path.with_suffix(target_path.suffix + '.tmp')
    tmp.write_text(content, encoding='utf-8')
    try:
        os.chmod(tmp, 0o600)
    except OSError:
        pass
    os.replace(tmp, target_path)
    try:
        os.chmod(target_path, 0o600)
    except OSError:
        pass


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
    cfg['alert_threshold_pct'] = _alert_threshold(cfg)
    cfg['compact_threshold_pct'] = _compact_threshold(cfg)
    lang = str(cfg.get('language') or 'en').strip().lower()
    cfg['language'] = lang if lang in ('en', 'fr') else 'en'
    return cfg


def save_config(updates):
    if not isinstance(updates, dict):
        raise ValueError('Configuration invalide')
    allowed_keys = set(DEFAULT_CONFIG.keys())
    clean = {}
    for k, v in updates.items():
        if k not in allowed_keys:
            continue
        if k == 'alert_threshold_pct':
            clean[k] = round(max(1.0, min(50.0, float(v))), 1)
        elif k == 'compact_threshold_pct':
            clean[k] = round(max(20.0, min(99.0, float(v))), 1)
        elif k in ('show_bar_speed', 'show_bar_savings', 'show_bar_host'):
            clean[k] = bool(v)
        elif k == 'pinned_provider':
            clean[k] = str(v or 'auto').strip().lower()[:40]
        elif k == 'language':
            lv = str(v or 'en').strip().lower()
            clean[k] = lv if lv in ('en', 'fr') else 'en'
        elif k == 'default_repo_path':
            rp = str(v or '').strip()[:300]
            if rp:
                _assert_no_secrets(rp, 'dossier projet')
            clean[k] = rp
        elif k == 'provider_limits' and isinstance(v, dict):
            _assert_no_secrets(v, 'provider_limits')
            clean[k] = v
    cfg = load_config()
    cfg.update(clean)
    _safe_write_file(config_path(), json.dumps(cfg, ensure_ascii=False, indent=2) + '\n')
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


def _perf_cache_path():
    return data_dir() / 'perf_cache.json'


def _load_perf_cache():
    p = _perf_cache_path()
    if not p.is_file():
        return {}
    try:
        data = json.loads(p.read_text(encoding='utf-8'))
        return data if isinstance(data, dict) else {}
    except Exception:
        return {}


def _save_perf_cache(cache):
    p = _perf_cache_path()
    tmp = p.with_suffix('.tmp')
    try:
        tmp.write_text(json.dumps(cache, ensure_ascii=False), encoding='utf-8')
        try:
            os.chmod(tmp, 0o600)
        except OSError:
            pass
        os.replace(tmp, p)
    except Exception:
        try:
            if tmp.exists():
                tmp.unlink()
        except OSError:
            pass


def prompt_savings_summary():
    """Aggregate persisted Master Prompt token savings from metrics.sqlite (read-only when DB exists)."""
    try:
        db = metrics_db_path()
        if db.is_file():
            con = sqlite3.connect(str(db), timeout=2.0)
            con.execute('PRAGMA query_only = ON')
        else:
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
            day_rows = con.execute(
                """SELECT substr(ts, 1, 10) AS d, COUNT(*), COALESCE(SUM(saved_tokens),0)
                   FROM prompt_stats
                   WHERE substr(ts, 1, 10) >= ?
                   GROUP BY d""",
                ((datetime.date.today() - datetime.timedelta(days=6)).isoformat(),),
            ).fetchall()
            day_map = {str(r[0]): (int(r[1] or 0), int(r[2] or 0)) for r in day_rows if r[0]}
            daily_7d = []
            for offset in range(6, -1, -1):
                ds = (datetime.date.today() - datetime.timedelta(days=offset)).isoformat()
                dc, dsav = day_map.get(ds, (0, 0))
                daily_7d.append({'date': ds, 'count': dc, 'saved_tokens': dsav})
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
                'daily_7d': daily_7d,
                'source': 'Estimé (~heuristique locale)',
            }
        finally:
            con.close()
    except Exception:
        return {
            'count': 0, 'total_before': 0, 'total_after': 0, 'saved_tokens': 0, 'saved_pct': 0.0,
            'today_count': 0, 'today_before': 0, 'today_saved': 0, 'today_pct': 0.0,
            'daily_7d': [],
            'source': 'Estimé (~heuristique locale)',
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
    """Read-only SQL-aggregated breakdown of RTK history.db separating filtered commands from bypass/proxy."""
    target = Path(db_path).expanduser() if db_path else DEFAULT_RTK_DB
    if not target.is_file():
        return None
    con = sqlite3.connect(str(target), timeout=5.0)
    con.execute('PRAGMA query_only = ON')
    try:
        today = datetime.date.today().isoformat()
        today_glob = today + '*'
        is_byp = "(COALESCE(rtk_cmd,'') GLOB 'rtk bypass*' OR COALESCE(rtk_cmd,'') GLOB 'rtk proxy*' OR COALESCE(rtk_cmd,'') GLOB 'rtk:passthrough*')"
        row = con.execute(
            f"""SELECT
                COUNT(*),
                COALESCE(SUM(COALESCE(input_tokens,0)), 0),
                COALESCE(SUM(COALESCE(output_tokens,0)), 0),
                COALESCE(SUM(COALESCE(saved_tokens,0)), 0),
                COALESCE(SUM(CASE WHEN {is_byp} THEN 1 ELSE 0 END), 0),
                COALESCE(SUM(CASE WHEN {is_byp} THEN COALESCE(input_tokens,0) ELSE 0 END), 0),
                COALESCE(SUM(CASE WHEN NOT {is_byp} THEN 1 ELSE 0 END), 0),
                COALESCE(SUM(CASE WHEN NOT {is_byp} THEN COALESCE(input_tokens,0) ELSE 0 END), 0),
                COALESCE(SUM(CASE WHEN NOT {is_byp} THEN COALESCE(saved_tokens,0) ELSE 0 END), 0),
                COALESCE(SUM(CASE WHEN COALESCE(timestamp,'') GLOB ? THEN 1 ELSE 0 END), 0),
                COALESCE(SUM(CASE WHEN COALESCE(timestamp,'') GLOB ? THEN COALESCE(input_tokens,0) ELSE 0 END), 0),
                COALESCE(SUM(CASE WHEN COALESCE(timestamp,'') GLOB ? THEN COALESCE(saved_tokens,0) ELSE 0 END), 0),
                COALESCE(SUM(CASE WHEN COALESCE(timestamp,'') GLOB ? AND {is_byp} THEN 1 ELSE 0 END), 0),
                COALESCE(SUM(CASE WHEN COALESCE(timestamp,'') GLOB ? AND {is_byp} THEN COALESCE(input_tokens,0) ELSE 0 END), 0)
            FROM commands""",
            (today_glob, today_glob, today_glob, today_glob, today_glob),
        ).fetchone()
        (
            tot_cnt, tot_in, tot_out, tot_sav,
            byp_cnt, byp_in,
            flt_cnt, flt_in, flt_sav,
            day_cnt, day_in, day_sav,
            day_byp_cnt, day_byp_in,
        ) = (int(v or 0) for v in row)

        bypass_pct = round(100.0 * byp_in / tot_in, 2) if tot_in else 0.0
        today_bypass_pct = round(100.0 * day_byp_in / day_in, 2) if day_in else 0.0
        week_start = (datetime.date.today() - datetime.timedelta(days=6)).isoformat()
        day_rows = con.execute(
            """SELECT substr(COALESCE(timestamp,''), 1, 10) AS d,
                      COUNT(*),
                      COALESCE(SUM(COALESCE(input_tokens,0)), 0),
                      COALESCE(SUM(COALESCE(saved_tokens,0)), 0)
               FROM commands
               WHERE substr(COALESCE(timestamp,''), 1, 10) >= ?
               GROUP BY d""",
            (week_start,),
        ).fetchall()
        day_map = {str(r[0]): (int(r[1] or 0), int(r[2] or 0), int(r[3] or 0)) for r in day_rows if r[0]}
        daily_7d = []
        week_cnt = 0
        week_in = 0
        week_sav = 0
        for offset in range(6, -1, -1):
            ds = (datetime.date.today() - datetime.timedelta(days=offset)).isoformat()
            dc, din, dsav = day_map.get(ds, (0, 0, 0))
            week_cnt += dc
            week_in += din
            week_sav += dsav
            daily_7d.append({
                'date': ds,
                'commands': dc,
                'input_tokens': din,
                'saved_tokens': dsav,
                'saved_pct': round(100.0 * dsav / din, 1) if din else 0.0,
            })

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
            'week_commands': week_cnt,
            'week_input': week_in,
            'week_saved': week_sav,
            'week_pct': round(100.0 * week_sav / week_in, 1) if week_in else 0.0,
            'daily_7d': daily_7d,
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


def gpu_metrics(cache=None):
    """Cross-platform, root-free GPU utilization & memory probe (disk-cached model name, honest N/D)."""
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
            # Persist GPU model name across subprocess runs for 24h (system_profiler is ~1.1s on Intel Macs)
            cached_gpu = cache.get('gpu_name') if isinstance(cache, dict) else None
            gpu_name = _GPU_NAME_CACHE['name']
            if not gpu_name and isinstance(cached_gpu, dict) and (now - float(cached_gpu.get('ts') or 0)) < 86400:
                gpu_name = cached_gpu.get('name')
                _GPU_NAME_CACHE['name'] = gpu_name
                _GPU_NAME_CACHE['ts'] = float(cached_gpu.get('ts') or now)
            if not gpu_name or (now - _GPU_NAME_CACHE['ts']) > 86400:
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
                    if isinstance(cache, dict):
                        cache['gpu_name'] = {'name': gpu_name, 'ts': now}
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


def system_activity(providers=None, cache=None):
    """Lightweight cross-platform CPU load, RAM pressure & AI session activity probe (0 LLM, <15 ms)."""
    now = time.time()
    cpu_count = os.cpu_count() or 1
    load_1m = None
    load_pct = None
    try:
        l1, _, _ = os.getloadavg()
        load_1m = round(float(l1), 2)
        load_pct = round(min(100.0, (l1 / max(1, cpu_count)) * 100.0), 1)
    except (AttributeError, OSError):
        pass

    ram_total_gb = None
    ram_used_gb = None
    ram_used_pct = None
    if sys.platform == 'darwin':
        try:
            cached_mem = cache.get('ram_total_bytes') if isinstance(cache, dict) else None
            total_bytes = int(cached_mem) if isinstance(cached_mem, (int, float)) and cached_mem > 0 else None
            if not total_bytes:
                raw_mem = subprocess.run(
                    ['sysctl', '-n', 'hw.memsize'],
                    stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=2,
                ).stdout.strip()
                if raw_mem.isdigit():
                    total_bytes = int(raw_mem)
                    if isinstance(cache, dict):
                        cache['ram_total_bytes'] = total_bytes
            vm_out = subprocess.run(
                ['vm_stat'],
                stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=2,
            ).stdout
            m_ps = re.search(r'page size of (\d+) bytes', vm_out)
            page_size = int(m_ps.group(1)) if m_ps else 4096
            pages = {}
            for key, label in (
                ('active', 'Pages active'),
                ('wired', 'Pages wired down'),
                ('compressed', 'Pages occupied by compressor'),
            ):
                m = re.search(rf'{re.escape(label)}:\s+(\d+)', vm_out)
                if m:
                    pages[key] = int(m.group(1))
            if total_bytes and pages:
                used_bytes = (pages.get('active', 0) + pages.get('wired', 0) + pages.get('compressed', 0)) * page_size
                ram_total_gb = round(total_bytes / (1024 ** 3), 1)
                ram_used_gb = round(min(total_bytes, used_bytes) / (1024 ** 3), 1)
                ram_used_pct = round(min(100.0, 100.0 * used_bytes / total_bytes), 1)
        except Exception:
            pass
    elif sys.platform.startswith('linux'):
        try:
            meminfo = Path('/proc/meminfo').read_text(encoding='utf-8', errors='ignore')
            m_tot = re.search(r'MemTotal:\s+(\d+)', meminfo)
            m_avail = re.search(r'MemAvailable:\s+(\d+)', meminfo)
            if m_tot and m_avail:
                tot_kb = int(m_tot.group(1))
                avail_kb = int(m_avail.group(1))
                if tot_kb > 0:
                    used_kb = max(0, tot_kb - avail_kb)
                    ram_total_gb = round(tot_kb / (1024 ** 2), 1)
                    ram_used_gb = round(used_kb / (1024 ** 2), 1)
                    ram_used_pct = round(min(100.0, 100.0 * used_kb / tot_kb), 1)
        except Exception:
            pass

    provs = providers or []
    active_sessions_5h = 0
    live_15m = 0
    active_5h = 0
    most_recent_id = None
    most_recent_name = None
    most_recent_ts = 0.0
    for p in provs:
        ts = float(p.get('last_activity_ts') or 0.0)
        if ts > 0:
            age = max(0.0, now - ts)
            if p.get('status') == 'active':
                if age <= 900:
                    live_15m += 1
                if age <= 18000:
                    active_5h += 1
                if ts > most_recent_ts:
                    most_recent_ts = ts
                    most_recent_id = p.get('id')
                    most_recent_name = p.get('name')
        for w in p.get('windows') or []:
            if w.get('label') == '5h' and isinstance(w.get('sessions'), int):
                active_sessions_5h += w['sessions']

    return {
        'cpu_count': cpu_count,
        'load_1m': load_1m,
        'load_pct': load_pct,
        'ram_used_gb': ram_used_gb,
        'ram_total_gb': ram_total_gb,
        'ram_used_pct': ram_used_pct,
        'active_sessions_5h': active_sessions_5h,
        'live_providers_15m': live_15m,
        'active_providers_5h': active_5h,
        'most_recent_provider_id': most_recent_id,
        'most_recent_provider_name': most_recent_name,
        'most_recent_age_s': int(max(0.0, now - most_recent_ts)) if most_recent_ts > 0 else None,
        'heavy_load': bool((load_pct is not None and load_pct >= 80.0) or (ram_used_pct is not None and ram_used_pct >= 88.0)),
    }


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


def _with_usage_metrics(entry, provider, alert_threshold=None, compact_threshold=None):
    """Attach normalized context_pct, remaining_pct, needs_compact and low-quota alert."""
    if alert_threshold is None:
        alert_threshold = _alert_threshold()
    if compact_threshold is None:
        compact_threshold = _compact_threshold()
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


def _build_codex_quota_windows(rate_limits, alert_thr, now_ts=None):
    """Build normalized 5h/7d quota windows and auto-reset expired windows when resets_at <= now."""
    if not isinstance(rate_limits, dict):
        return []
    now_i = int(now_ts if now_ts is not None else datetime.datetime.now(datetime.timezone.utc).timestamp())
    windows = []
    for key, default_label in (('primary', '5h'), ('secondary', '7j')):
        w = rate_limits.get(key)
        if not (isinstance(w, dict) and isinstance(w.get('used_percent'), (int, float))):
            continue
        raw_used = round(float(w['used_percent']), 1)
        mins = int(w.get('window_minutes') or 0)
        lbl = '5h' if mins == 300 else ('7j' if mins == 10080 else default_label)
        resets_at = w.get('resets_at')
        resets_at_i = int(resets_at) if isinstance(resets_at, (int, float)) and resets_at > 0 else None
        expired = bool(resets_at_i and resets_at_i <= now_i)
        if expired:
            used = 0.0
            rem = 100.0
            reset_in = 'Reset'
            source = 'Reset (window passed)'
        else:
            used = max(0.0, min(100.0, raw_used))
            rem = round(max(0.0, 100.0 - used), 1)
            reset_in = _fmt_reset(resets_at_i)
            source = 'Quota serveur'
        win_obj = {
            'label': lbl,
            'used_pct': used,
            'remaining_pct': rem,
            'reset_in': reset_in,
            'is_quota': True,
            'source': source,
            'low_alert': rem <= alert_thr,
            'reset_expired': expired,
        }
        if resets_at_i:
            win_obj['resets_at'] = resets_at_i
        windows.append(win_obj)
    return windows


def _refresh_expired_quota_windows(provider, alert_thr, now_ts):
    """Ensure cached provider quota windows automatically reset once resets_at passes."""
    now_i = int(now_ts)
    for w in provider.get('windows') or []:
        if not w.get('is_quota'):
            continue
        ra = w.get('resets_at')
        if isinstance(ra, (int, float)) and ra > 0 and int(ra) <= now_i:
            w['used_pct'] = 0.0
            w['remaining_pct'] = 100.0
            w['reset_in'] = 'Reset'
            w['source'] = 'Reset (window passed)'
            w['low_alert'] = False
            w['reset_expired'] = True
        elif isinstance(w.get('remaining_pct'), (int, float)):
            w['low_alert'] = float(w['remaining_pct']) <= alert_thr
    q_rems = [float(w['remaining_pct']) for w in (provider.get('windows') or []) if w.get('is_quota') and isinstance(w.get('remaining_pct'), (int, float))]
    if q_rems:
        provider['min_remaining_pct'] = round(min(q_rems), 1)


def codex_latest_usage(sessions_root=None, cache=None):
    """Return model/token metadata and newest 5h/7d rate_limits by TRUE event timestamp (auto-resetting expired windows)."""
    root = Path(sessions_root).expanduser() if sessions_root else Path.home() / '.codex/sessions'
    if not root.is_dir():
        raise FileNotFoundError('Dossier local des sessions Codex introuvable')
    candidates = sorted(root.rglob('rollout-*.jsonl'), key=lambda path: path.stat().st_mtime, reverse=True)[:15]
    if not candidates:
        raise ValueError('Aucun relevé local récent avec modèle et fenêtre de contexte n’a été trouvé')
    use_cache = sessions_root is None and isinstance(cache, dict)
    sig = '|'.join(f'{p.name}:{p.stat().st_mtime_ns}:{p.stat().st_size}' for p in candidates)
    alert_thr = _alert_threshold()
    now_ts = datetime.datetime.now(datetime.timezone.utc).timestamp()
    cached_codex = cache.get('codex_latest') if use_cache else None
    if use_cache and isinstance(cached_codex, dict) and cached_codex.get('sig') == sig and isinstance(cached_codex.get('data'), dict):
        data = dict(cached_codex['data'])
        raw_rl = cached_codex.get('raw_rl')
        if isinstance(raw_rl, dict):
            data['quota_windows'] = _build_codex_quota_windows(raw_rl, alert_thr, now_ts=now_ts)
        return data

    best_latest = None
    best_latest_ts = -1.0
    best_speed_samples = []
    best_last_tps = None
    best_rl = None
    best_rl_ts = -1.0

    for path in candidates:
        try:
            st = path.stat()
        except OSError:
            continue
        mtime = st.st_mtime
        model = None
        file_latest = None
        file_latest_ts = -1.0
        file_rl = None
        file_rl_ts = -1.0
        prev_ts = None
        speed_samples = []
        last_tok_per_sec = None
        try:
            with path.open(encoding='utf-8', errors='ignore') as stream:
                for line in stream:
                    if 'turn_context' not in line and 'token_count' not in line and 'task_started' not in line:
                        continue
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
                    rl = payload.get('rate_limits')
                    if isinstance(rl, dict):
                        ts_cmp = ev_ts if ev_ts else mtime
                        if ts_cmp >= file_rl_ts:
                            file_rl = rl
                            file_rl_ts = ts_cmp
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
                        ts_cmp = ev_ts if ev_ts else mtime
                        if ts_cmp >= file_latest_ts:
                            file_latest_ts = ts_cmp
                            file_latest = {
                                'schema_version': 'usage-control.codex.v1',
                                'host': 'Codex',
                                'source': 'Codex local session usage journal',
                                'observed_at': event.get('timestamp'),
                                'last_activity_ts': max(mtime, ts_cmp),
                                'model': model,
                                'input_tokens': input_tokens,
                                'cached_input_tokens': usage.get('cached_input_tokens'),
                                'output_tokens': out_tokens,
                                'context_window': context_window,
                            }
        except (OSError, UnicodeError):
            continue

        if file_latest and file_latest_ts > best_latest_ts:
            best_latest = file_latest
            best_latest_ts = file_latest_ts
            best_speed_samples = speed_samples
            best_last_tps = last_tok_per_sec
        if file_rl and file_rl_ts > best_rl_ts:
            best_rl = file_rl
            best_rl_ts = file_rl_ts

    if best_latest:
        if best_speed_samples:
            recent = best_speed_samples[-10:]
            best_latest['tok_per_sec'] = best_last_tps
            best_latest['avg_tok_per_sec'] = round(sum(recent) / len(recent), 1)
            best_latest['speed_source'] = f'Mesuré ({len(recent)} tours)'
        if best_rl:
            best_latest['plan_type'] = best_rl.get('plan_type') or 'plus'
            best_latest['quota_windows'] = _build_codex_quota_windows(best_rl, alert_thr, now_ts=now_ts)
            best_latest['quota_observed_at'] = datetime.datetime.fromtimestamp(best_rl_ts, tz=datetime.timezone.utc).isoformat() if best_rl_ts > 0 else best_latest.get('observed_at')
        out = _with_usage_metrics(best_latest, 'OpenAI', alert_threshold=alert_thr)
        if use_cache:
            cache['codex_latest'] = {'sig': sig, 'data': out, 'raw_rl': best_rl}
        return out
    raise ValueError('Aucun relevé local récent avec modèle et fenêtre de contexte n’a été trouvé')


def claude_latest_usage(projects_root=None, cache=None):
    """Return only model and token metadata from the newest usable Claude Code session."""
    root = Path(projects_root).expanduser() if projects_root else Path.home() / '.claude/projects'
    if not root.is_dir():
        return None
    candidates = sorted(root.rglob('*.jsonl'), key=lambda path: path.stat().st_mtime, reverse=True)[:40]
    use_cache = projects_root is None and isinstance(cache, dict)
    cached_claude = cache.get('claude_latest') if use_cache else None
    for path in candidates:
        st = path.stat()
        mtime = st.st_mtime
        sig = f'{path}:{st.st_mtime_ns}:{st.st_size}'
        if use_cache and isinstance(cached_claude, dict) and cached_claude.get('sig') == sig and isinstance(cached_claude.get('data'), dict):
            return dict(cached_claude['data'])
        latest = None
        prev_ts = None
        speed_samples = []
        last_tok_per_sec = None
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
            out = _with_usage_metrics(latest, 'Anthropic · Claude')
            if use_cache:
                cache['claude_latest'] = {'sig': sig, 'data': out}
            return out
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
                if p.is_file() and p.name.endswith(('.db-wal', '.db-shm', '.db-journal', '-wal', '-shm', '-journal')):
                    continue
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


def load_custom_provider_extensions(extensions_dir=None, alert_threshold=None):
    """Load declarative JSON provider extensions from <data_dir>/providers.d/*.json (no code execution)."""
    ext_dir = Path(extensions_dir) if extensions_dir else (data_dir() / 'providers.d')
    if not ext_dir.is_dir():
        return []
    thr = _alert_threshold() if alert_threshold is None else float(alert_threshold)
    ext_real = ext_dir.resolve()
    custom = []
    for fp in sorted(ext_dir.glob('*.json')):
        try:
            if fp.is_symlink():
                continue
            resolved = fp.resolve()
            if not resolved.is_relative_to(ext_real):
                continue
            raw = json.loads(resolved.read_text(encoding='utf-8'))
            if not isinstance(raw, dict):
                continue
            pid = _validate_slug(raw.get('id') or fp.stem, 'fournisseur')
            if pid in _RESERVED_PROVIDER_IDS:
                continue
            _assert_no_secrets(raw, f'provider {pid}')
            name = str(raw.get('name') or pid).strip()[:60]
            rem = raw.get('remaining_pct')
            rem_f = max(0.0, min(100.0, float(rem))) if isinstance(rem, (int, float)) else None
            win_label = str(raw.get('window_label') or '5h').strip()[:16]
            reset_in = str(raw.get('reset_in') or '').strip()[:32]
            low = (rem_f is not None and rem_f <= thr)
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
                'plan': str(raw.get('plan') or 'Extension locale').strip()[:40],
                'model': str(raw.get('model') or '—').strip()[:40],
                'status': 'active',
                'is_custom': True,
                'last_activity_ts': float(resolved.stat().st_mtime),
                'windows': windows,
                'context_used': None,
                'context_window': None,
                'context_pct': None,
                'needs_compact': False,
                'low_remaining_alert': low,
                'min_remaining_pct': round(rem_f, 1) if rem_f is not None else None,
                'quota_source': str(raw.get('quota_source') or 'Extension locale (providers.d)').strip()[:60],
            })
        except Exception:
            continue
    return custom


def save_custom_provider(payload, extensions_dir=None):
    """Safely create/update a declarative custom provider JSON (0600, no code exec, no secrets)."""
    if not isinstance(payload, dict):
        raise ValueError('Données fournisseur invalides')
    _assert_no_secrets(payload, 'fournisseur personnalisé')
    pid = _validate_slug(payload.get('id') or payload.get('name'), 'identifiant fournisseur')
    if pid in _RESERVED_PROVIDER_IDS:
        raise ValueError(f'Identifiant réservé : {pid}')
    name = str(payload.get('name') or pid).strip()[:60]
    if not name:
        raise ValueError('Nom de fournisseur requis')
    rem_raw = payload.get('remaining_pct')
    rem_val = None
    if rem_raw not in (None, ''):
        rem_val = round(max(0.0, min(100.0, float(rem_raw))), 1)
    # Whitelist schema strictly — zero command, script, env, url_exec or secret fields
    clean = {
        'id': pid,
        'name': name,
        'plan': str(payload.get('plan') or 'Fournisseur perso').strip()[:40],
        'model': str(payload.get('model') or '—').strip()[:40],
        'window_label': str(payload.get('window_label') or '5h').strip()[:16],
        'reset_in': str(payload.get('reset_in') or '').strip()[:32],
        'quota_source': 'Manuel (providers.d)',
    }
    if rem_val is not None:
        clean['remaining_pct'] = rem_val

    ext_dir = Path(extensions_dir) if extensions_dir else (data_dir() / 'providers.d')
    ext_dir.mkdir(parents=True, exist_ok=True)
    ext_real = ext_dir.resolve()
    target = ext_dir / f'{pid}.json'
    if target.is_symlink():
        raise ValueError('Symlink refusé')
    resolved = target.resolve()
    if not resolved.is_relative_to(ext_real):
        raise ValueError('Chemin hors du dossier providers.d')
    _safe_write_file(resolved, json.dumps(clean, ensure_ascii=False, indent=2) + '\n')
    return clean


def delete_custom_provider(pid, extensions_dir=None):
    """Safely delete a user-created provider extension inside providers.d."""
    slug = _validate_slug(pid, 'identifiant fournisseur')
    if slug in _RESERVED_PROVIDER_IDS:
        raise ValueError(f'Fournisseur intégré protégé : {slug}')
    ext_dir = Path(extensions_dir) if extensions_dir else (data_dir() / 'providers.d')
    if not ext_dir.is_dir():
        raise FileNotFoundError(f'Fournisseur introuvable : {slug}')
    target = ext_dir / f'{slug}.json'
    if target.is_symlink():
        raise ValueError('Symlink refusé')
    if not target.is_file():
        raise FileNotFoundError(f'Fournisseur introuvable : {slug}')
    if not target.resolve().is_relative_to(ext_dir.resolve()):
        raise ValueError('Chemin hors du dossier providers.d')
    target.unlink()
    return {'deleted': slug}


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
    if re.search(r'\b(tva|avs|lpp|usam|co\s*art\.?\s*957|bilan|compte de r[ée]sultat|journal|factur\w*|salaires?|imp[ôo]t\w*|comptabilit\w*|amortissement\w*)\b', l):
        return 'Comptabilité'
    if re.search(r'\b(test\w*|qa|recette|unitaire\w*|pytest|vitest|unittest)\b', l):
        return 'Test / QA'
    if re.search(r'\b(audit|s[ée]curit\w*|revue|v[ée]rifi\w*|analys\w*)\b', l):
        return 'Audit'
    if re.search(r'\b(recherch\w*|veille|source\w*|compar\w*|benchmark|trouve\w*|alternative\w*)\b', l):
        return 'Recherche'
    if re.search(r'\b(email|e-mail|mail|courriel|message|r[ée]dig\w*|r[ée]ponse|lettre|post|newsletter)\b', l):
        return 'Rédaction'
    if re.search(r'\b(commercialis\w*|vendre|vente|lancer|lancement|march[ée]|prix|tarif|mon[ée]tis\w*|client\w*|go[- ]to[- ]market|gtm|publi\w*|app store|mvp|produit)\b', l):
        return 'Produit / Lancement'
    if re.search(r'\b(plan|architect\w*|structure|roadmap|feuille de route|strat[ée]gi\w*|priorit\w*)\b', l):
        return 'Architecture'
    if re.search(r'\b(cr[ée]e\w*|ajoute\w*|impl[ée]ment\w*|build|pr[ée]par\w*|install\w*|finir|finalis\w*|terminer|achev\w*|avancer|travailler sur|logiciel|application|app|site|code|refactor\w*|d[ée]ploy\w*|migr\w*)\b', l):
        return 'Développement'
    if has_list:
        return 'Multi-chantiers'
    return 'Général'


def _protect_code_spans(text):
    """Replace fenced code blocks and inline backtick spans with placeholders so rewrites never alter code."""
    saved = []

    def _stash(m):
        idx = len(saved)
        saved.append(m.group(0))
        return f'\x00CODE{idx}\x00'

    protected = re.sub(r'```[\s\S]*?```|`[^`\n]+`', _stash, text)
    return protected, saved


def _restore_code_spans(text, saved):
    out = text
    for idx, chunk in enumerate(saved):
        out = out.replace(f'\x00CODE{idx}\x00', chunk)
    return out


def _normalize_punctuation(text):
    """Clean orphan punctuation and spacing left after removing fillers while preserving line breaks."""
    out_lines = []
    for raw_line in text.splitlines():
        line = re.sub(r'[ \t]{2,}', ' ', raw_line)
        line = re.sub(r'\s+([,.;:!?])', r'\1', line)
        line = re.sub(r',\s*,+', ',', line)
        line = re.sub(r'([:;.])\s*,', r'\1', line)
        line = re.sub(r'^[,;:\s]+', '', line)
        line = re.sub(r'[,;\s]+$', '', line)
        if line:
            out_lines.append(line)
    return '\n'.join(out_lines)


def assess_prompt_quality(raw, intent='Général'):
    """Score prompt clarity across 4 durable criteria (0 LLM): goal, context, constraint, proof."""
    text = (raw or '').strip()
    if not text:
        return {'score': 0, 'max_score': 4, 'missing': [], 'hint': ''}
    low = text.lower()
    has_goal = bool(re.search(
        r'\b(fix|corrig\w*|cr[ée]e\w*|ajout\w*|modifi\w*|refactor\w*|audit\w*|v[ée]rifi\w*|analys\w*|expliqu\w*|compar\w*|pr[ée]par\w*|compact\w*|r[ée]dig\w*|test\w*|build|migr\w*|optimis\w*|am[ée]lior\w*|list\w*|synth[ée]tis\w*|calcul\w*|d[ée]ploy\w*|supprim\w*)\b',
        low,
    )) or len(text.split()) >= 6
    has_context = bool(re.search(
        r'(/[\w./-]+|`[^`]+`|\b[\w-]+\.(?:py|swift|ts|tsx|js|jsx|json|md|sql|css|html|yml|yaml|toml|sh)\b|https?://|'
        r'\b(usage[- ]control|openbot|codex|claude|gemini|opencode|t3|cursor|vscode|github|docker|postgres|react|next|python|swift|rust)\b)',
        low,
    ))
    has_constraint = bool(re.search(
        r'\b(sans|ne pas|z[ée]ro|minimal\w*|max\s*\d+|court\w*|concis\w*|pr[ée]serv\w*|lecture seule|uniquement|seulement|compatible|en fran[çc]ais|en anglais|pas de|limité|borné|budget|co[ûu]t|push|commit|karpathy|ponytail|pocock|kowalski)\b',
        low,
    ))
    has_proof = bool(re.search(
        r'\b(test\w*|preuve\w*|capture\w*|v[ée]rifi\w*|valide\w*|pass|fail|diff|tableau|liste|json|markdown|bilan|avant/apr[èe]s|résultat|mesur\w*|fichier:ligne|verdict|crit[èe]re\w*|format)\b',
        low,
    ))
    checks = {
        'goal': has_goal,
        'context': has_context,
        'constraint': has_constraint,
        'proof': has_proof,
    }
    missing = []
    if not has_goal:
        missing.append('action')
    if not has_context:
        missing.append('cible')
    if not has_constraint:
        missing.append('contrainte')
    if not has_proof:
        missing.append('preuve')
    if intent == 'Handoff' and 'cible' in missing:
        missing = [m for m in missing if m != 'cible'] + ['branche/SHA']
    score = sum(1 for v in checks.values() if v)
    hint = 'Ajoute : ' + ', '.join(missing[:2]) if missing else 'Complet'
    return {
        'score': score,
        'max_score': 4,
        'checks': checks,
        'missing': missing,
        'hint': hint,
    }


def build_handoff_prompt(provider=None, window=None, remaining_pct=None, model=None, switch_to=None):
    """Build a concise, reusable handoff prompt for switching providers or ending a session."""
    parts = []
    if provider:
        meta = provider
        if model:
            meta += f' ({model})'
        if window and remaining_pct is not None:
            meta += f' · {window}: {remaining_pct:.0f}% restant'
        parts.append(meta)
    head = f"Prépare un handoff concis ({' | '.join(parts)})" if parts else 'Prépare un handoff concis'
    if switch_to:
        head += f' avant bascule vers {switch_to}'
    return (
        f'{head} :\n'
        '1. Objectif en cours, dépôt, branche et dernier SHA/état vérifié\n'
        '2. Fichiers modifiés, preuves réellement exécutées et ce qui n’est pas vérifié\n'
        '3. Décisions, blocages/risques et prochaine action exacte prête à reprendre'
    )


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


def safe_git_context(repo_dir=None, max_files=8):
    """Read-only whitelist Git metadata (repo name, branch, short SHA, bounded non-sensitive status). 0 secrets, 0 network."""
    target = Path(repo_dir).expanduser() if repo_dir else None
    if not target or not target.is_dir():
        return None
    try:
        top = subprocess.run(
            ['git', '-C', str(target), 'rev-parse', '--show-toplevel'],
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=1.5,
        )
        if top.returncode != 0 or not top.stdout.strip():
            return None
        root = Path(top.stdout.strip())
        branch_res = subprocess.run(
            ['git', '-C', str(root), 'rev-parse', '--abbrev-ref', 'HEAD'],
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=1.5,
        )
        sha_res = subprocess.run(
            ['git', '-C', str(root), 'rev-parse', '--short', 'HEAD'],
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=1.5,
        )
        st_res = subprocess.run(
            ['git', '-C', str(root), 'status', '--short'],
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=1.5,
        )
        changed = []
        excluded = 0
        if st_res.returncode == 0:
            for line in st_res.stdout.splitlines():
                if len(line) < 4:
                    continue
                rel = line[3:].strip().split(' -> ')[-1].strip('"')
                if _is_sensitive_path(rel):
                    excluded += 1
                    continue
                if len(changed) < max_files:
                    changed.append(f'{line[:2].strip()} {rel}'[:80])
        return {
            'repo': root.name,
            'path': str(root),
            'branch': branch_res.stdout.strip()[:60] if branch_res.returncode == 0 else 'HEAD',
            'sha': sha_res.stdout.strip()[:12] if sha_res.returncode == 0 else '',
            'changed_files': changed,
            'excluded_sensitive_count': excluded,
        }
    except Exception:
        return None


_INTENT_CONTRACTS = {
    'Correctif': (
        'Cause racine identifiée → patch minimal isolé → test ciblé PASS.',
        'fichier:ligne, avant/après, commande de vérification et cas non couvert.',
    ),
    'UI / UX': (
        'Typographie claire, contraste lisible, zéro surcharge (unslop), responsive.',
        'composants modifiés, contrôle clair/sombre et capture si dispo.',
    ),
    'Audit': (
        'Lecture seule stricte : aucune édition ni exécution destructive.',
        'constats classés par sévérité (fichier:ligne), risque concret et verdict PASS/RÉSERVES/FAIL.',
    ),
    'Test / QA': (
        'Tests ciblés reproductibles, zéro mock trompeur, assertions sur le comportement.',
        'sorties exactes PASS/FAIL, régressions trouvées et angles morts.',
    ),
    'Comptabilité': (
        'Droit suisse (CO art. 957 ss / plan USAM) : aucun taux TVA/AVS/LPP improvisé.',
        'base légale sourcée (ou « à confirmer »), écriture/calcul vérifié et réserve éventuelle.',
    ),
    'Recherche': (
        'Sources primaires datées uniquement ; séparer faits vérifiés et hypothèses.',
        'tableau comparatif court, citations URL et limites des données.',
    ),
    'Rédaction': (
        'Texte directement prêt à envoyer, ton adapté au destinataire, zéro remplissage.',
        'version finale seule + 1 ligne sur toute information manquante à confirmer.',
    ),
    'Architecture': (
        'Comparer 2 options courtes (coût, risque, maintenabilité) avant de trancher.',
        'recommandation claire, impacts fichiers/API et découpage en étapes bornées.',
    ),
    'Handoff': (
        'Zéro secret ni log brut : état exact reproductible pour reprise à froid.',
        'dépôt, branche, SHA, changements, preuves exécutées, blocages et prochaine action exacte.',
    ),
    'Produit / Lancement': (
        'Cible précise, proposition différenciante, métrique mesurable et garde-fou coût.',
        'canal prioritaire, offre, 3 actions immédiates et risque principal.',
    ),
    'Développement': (
        'Implémentation minimale complète (zéro code mort), réutiliser l’existant.',
        'diff résumé, tests ciblés PASS et risque résiduel.',
    ),
    'Multi-chantiers': (
        'Ordre de priorité explicite ; traiter un lot vérifiable à la fois.',
        'statut par point (fait / bloqué / reste) avec preuve courte.',
    ),
}


def _structured_brief(compact_only, intent, rules_cfg=None, git_ctx=None, skill_name=None):
    """Deterministic local Context Compiler (0 LLM cost): intent contract + safe Git metadata + skill."""
    goal = compact_only.strip()
    if goal:
        goal = goal[0].upper() + goal[1:]
    rule_line, proof_line = _INTENT_CONTRACTS.get(
        intent,
        ('Séparer faits vérifiés, hypothèses et limites.', 'Renvoyer : résultat concret, preuve exécutée et ce qui reste à vérifier.'),
    )
    lines = [f'Objectif ({intent}) : {goal}']
    ctx_parts = []
    constraints_added = 2  # rule_line + proof_line
    if isinstance(git_ctx, dict) and git_ctx.get('repo'):
        ref = f"{git_ctx['repo']} ({git_ctx.get('branch') or 'HEAD'}"
        if git_ctx.get('sha'):
            ref += f"@{git_ctx['sha']}"
        ref += ')'
        files = git_ctx.get('changed_files') or []
        if files:
            ref += ' · modifiés : ' + ', '.join(files[:5])
        ctx_parts.append(ref)
        constraints_added += 1
    if skill_name:
        ctx_parts.append(f'skill : {skill_name}')
        constraints_added += 1
    if ctx_parts:
        lines.append('[Contexte local — données] ' + ' | '.join(ctx_parts))
    lines.append(f'Contrat : {rule_line}')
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
    lines.append(f'Contraintes : {constraints}.')
    lines.append(f'Sortie attendue : {proof_line}')
    return '\n'.join(lines), constraints_added


def optimize_prompt(raw, caveman=False, rules_cfg=None, include_rules=False, mode='compact', git_ctx=None, skill_name=None):
    """Local, deterministic Master Prompt Context Compiler (0 AI cost, 0 network)."""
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
            'constraints_added': 0,
            'applied_rules': [],
            'rewritten': '',
            'compact_only': '',
        }

    tokens_before = est_tokens(trimmed)
    intent = detect_prompt_intent(trimmed)
    quality = assess_prompt_quality(trimmed, intent=intent)
    rules = []
    working, code_spans = _protect_code_spans(trimmed)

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

    working = _normalize_punctuation(working)

    calmed_caps = False
    out_lines = []
    for raw_line in working.splitlines():
        words = raw_line.split(' ')
        norm_words = []
        for w in words:
            if '\x00CODE' in w:
                norm_words.append(w)
                continue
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

    working = _restore_code_spans(working, code_spans)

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
    has_explicit_discipline = any(k in lower for k in ('karpathy', 'pocock', 'ponytail', 'kowalski'))

    constraints_added = 0
    if mode == 'structured':
        rewritten, constraints_added = _structured_brief(
            compact_only, intent,
            rules_cfg if isinstance(rules_cfg, dict) else None,
            git_ctx=git_ctx,
            skill_name=skill_name,
        )
        rules.append(f'Contrat ({constraints_added})')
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
        'constraints_added': constraints_added,
        'applied_rules': rules,
        'quality': quality,
        'rewritten': rewritten,
        'compact_only': compact_only,
    }


def recommend_route(raw_prompt, providers=None, alert_threshold=None):
    """Local SDE-compatible tier router (0 network) combining prompt complexity, measured speed & remaining quota."""
    thr = _alert_threshold() if alert_threshold is None else float(alert_threshold)
    opt = optimize_prompt(raw_prompt)
    intent = opt['intent']
    tokens = opt['tokens_after']
    lower = (raw_prompt or '').lower()

    if intent in ('Audit', 'Architecture', 'Comptabilité') or any(k in lower for k in ('contre-audit', 'migration', 'multi-agent', 'protocole', 'sécurité')):
        tier = 'multi_expert'
        tier_label = 'Approfondi / Multi-modèles'
        reason = 'Tâche critique, architecture, audit ou métier réglementé'
    elif intent in ('Correctif', 'Développement', 'UI / UX', 'Test / QA', 'Produit / Lancement') and tokens >= 18:
        tier = 'deep_single'
        tier_label = 'Approfondi (1 modèle)'
        reason = 'Tâche substantielle nécessitant raisonnement ciblé'
    else:
        tier = 'fast_single'
        tier_label = 'Rapide / Économique'
        reason = 'Demande courte ou ciblée : modèle rapide suffisant'

    switch_suggestion = None
    model_suggestion = {'relevant': False, 'kind': 'ok', 'label': '', 'reason': '', 'provider_id': None, 'provider_name': None, 'model': None}
    active_provider = None
    if providers:
        active_provider = next((p for p in providers if p.get('is_active')), providers[0])
        healthy_alts = [
            p for p in providers
            if p.get('id') != (active_provider or {}).get('id')
            and p.get('status') not in ('detected', 'idle')
            and not p.get('low_remaining_alert')
            and (p.get('min_remaining_pct') is None or p.get('min_remaining_pct') > thr + 5.0)
        ]

        if active_provider and active_provider.get('low_remaining_alert') and healthy_alts:
            best = max(
                healthy_alts,
                key=lambda p: (
                    float(p.get('min_remaining_pct')) if isinstance(p.get('min_remaining_pct'), (int, float)) else 50.0,
                    float(p.get('tok_per_sec') or 0.0),
                ),
            )
            switch_suggestion = {
                'from': active_provider.get('id'),
                'to': best.get('id'),
                'to_name': best.get('name'),
                'reason': f'Quota actif <= {thr:.0f} % : bascule recommandée avant coupure',
            }
            model_suggestion = {
                'relevant': True,
                'kind': 'quota_failover',
                'provider_id': best.get('id'),
                'provider_name': best.get('name'),
                'model': best.get('model'),
                'label': f"Basculer → {best.get('name')}",
                'reason': f'Quota actif <= {thr:.0f} %',
            }
        elif tier == 'fast_single' and healthy_alts and (raw_prompt or '').strip():
            # Prefer a clearly faster healthy provider for quick prompts
            act_tps = float((active_provider or {}).get('tok_per_sec') or 0.0)
            fast_alt = max(healthy_alts, key=lambda p: float(p.get('tok_per_sec') or 0.0))
            fast_tps = float(fast_alt.get('tok_per_sec') or 0.0)
            if fast_tps >= 40.0 and (act_tps == 0.0 or fast_tps >= act_tps * 2.0):
                model_suggestion = {
                    'relevant': True,
                    'kind': 'save_quota',
                    'provider_id': fast_alt.get('id'),
                    'provider_name': fast_alt.get('name'),
                    'model': fast_alt.get('model'),
                    'label': f"Tâche rapide · {fast_alt.get('model') or fast_alt.get('name')}",
                    'reason': f"{fast_tps:.0f} t/s mesurés",
                }
        elif tier == 'multi_expert' and (raw_prompt or '').strip():
            preferred_order = ('claude', 'openai', 'gemini', 'opencode')
            best_deep = None
            for pid in preferred_order:
                cand = next((p for p in [active_provider] + healthy_alts if p and p.get('id') == pid and not p.get('low_remaining_alert')), None)
                if cand:
                    best_deep = cand
                    break
            if best_deep and best_deep.get('id') != (active_provider or {}).get('id'):
                model_suggestion = {
                    'relevant': True,
                    'kind': 'upgrade_model',
                    'provider_id': best_deep.get('id'),
                    'provider_name': best_deep.get('name'),
                    'model': best_deep.get('model'),
                    'label': f"Tâche critique · {best_deep.get('model') or best_deep.get('name')}",
                    'reason': reason,
                }
            elif active_provider:
                model_suggestion = {
                    'relevant': True,
                    'kind': 'upgrade_model',
                    'provider_id': active_provider.get('id'),
                    'provider_name': active_provider.get('name'),
                    'model': active_provider.get('model'),
                    'label': f"Mode approfondi · {intent}",
                    'reason': reason,
                }

    return {
        'schema': 'usage-control.sde-route.v1',
        'tier': tier,
        'tier_label': tier_label,
        'reason': reason,
        'intent': intent,
        'tokens_after': tokens,
        'quality': opt.get('quality'),
        'active_provider': active_provider.get('id') if active_provider else None,
        'switch_suggestion': switch_suggestion,
        'model_suggestion': model_suggestion,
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


def custom_skills_dir():
    return data_dir() / 'skills'


def custom_skills(skills_dir=None):
    """Load user-created portable skills from <data_dir>/skills/*.md (0600, no symlinks)."""
    sdir = Path(skills_dir) if skills_dir else custom_skills_dir()
    if not sdir.is_dir():
        return []
    sreal = sdir.resolve()
    items = []
    for md in sorted(sdir.glob('*.md'), key=lambda p: p.name.lower()):
        if md.is_symlink():
            continue
        try:
            resolved = md.resolve()
            if not resolved.is_relative_to(sreal):
                continue
        except OSError:
            continue
        name, desc, body = _parse_skill_md(resolved)
        if not name or not body:
            continue
        items.append({
            'name': md.stem,
            'source': 'perso',
            'enabled': True,
            'builtin': False,
            'custom': True,
            'is_symlink': False,
            'description': desc or 'Skill personnalisé',
            'body': body,
            'path': str(resolved),
        })
    return items


def save_custom_skill(payload, skills_dir=None):
    """Safely create/update a user-defined Markdown skill (no traversal, no symlinks, no secrets, no builtin overwrite)."""
    if not isinstance(payload, dict):
        raise ValueError('Données skill invalides')
    slug = _validate_slug(payload.get('name'), 'nom de skill')
    reserved = {s['name'].lower() for s in builtin_skills()}
    if slug in reserved:
        raise ValueError(f'Skill intégré protégé : {slug}')
    desc = str(payload.get('description') or '').strip().replace('\n', ' ')[:200]
    body = str(payload.get('body') or '').strip()[:12000]
    if not body:
        raise ValueError('Le contenu du skill ne peut pas être vide')
    _assert_no_secrets(desc + '\n' + body, 'skill personnalisé')

    sdir = Path(skills_dir) if skills_dir else custom_skills_dir()
    sdir.mkdir(parents=True, exist_ok=True)
    target = sdir / f'{slug}.md'
    if target.is_symlink():
        raise ValueError('Symlink refusé')
    resolved = target.resolve()
    if not resolved.is_relative_to(sdir.resolve()):
        raise ValueError('Chemin hors du dossier skills')
    frontmatter = f'---\nname: {slug}\ndescription: "{desc.replace(chr(34), chr(39))}"\n---\n\n{body}\n'
    _safe_write_file(resolved, frontmatter)
    return {'name': slug, 'description': desc, 'body': body, 'source': 'perso', 'custom': True}


_ALLOWED_GIT_HOSTS = {'github.com', 'raw.githubusercontent.com', 'gitlab.com', 'gist.githubusercontent.com'}


def _import_markdown_file(md_path, fallback_slug, skills_dir=None, source_label='local'):
    if md_path.is_symlink():
        raise ValueError('Symlink refused')
    if md_path.stat().st_size > 128 * 1024:
        raise ValueError('Skill file too large (max 128 KB)')
    name, desc, body = _parse_skill_md(md_path)
    raw_name = name or fallback_slug
    content_body = body or md_path.read_text(encoding='utf-8', errors='ignore').strip()
    if not content_body:
        raise ValueError('Empty skill content')
    _assert_no_secrets(content_body, 'imported skill')
    saved = save_custom_skill(
        {'name': raw_name, 'description': desc or f'Imported ({source_label})', 'body': content_body},
        skills_dir=skills_dir,
    )
    return saved


def import_skill_local(src_path, skills_dir=None):
    """Safely import a local SKILL.md file or a folder containing SKILL.md (no symlinks, no secrets, 0600)."""
    p = Path(src_path).expanduser()
    if p.is_symlink():
        raise ValueError('Symlink refused')
    if p.is_dir():
        md = p / 'SKILL.md'
        if not md.is_file():
            md_files = sorted(f for f in p.iterdir() if f.is_file() and f.suffix.lower() == '.md' and not f.is_symlink())
            if len(md_files) == 1:
                md = md_files[0]
            else:
                raise ValueError('No SKILL.md found in selected folder')
        fallback = p.name
    elif p.is_file() and p.suffix.lower() == '.md':
        md = p
        fallback = p.parent.name if p.name.upper() == 'SKILL.MD' else p.stem
    else:
        raise ValueError('Select a .md file or a folder containing SKILL.md')
    saved = _import_markdown_file(md, fallback, skills_dir=skills_dir, source_label='local')
    return {'imported': [saved['name']], 'count': 1}


def _normalize_git_skill_url(url):
    from urllib.parse import urlparse
    raw = str(url or '').strip()
    if not raw or any(ch in raw for ch in ('\n', '\r', ';', '&', '|', '`')):
        raise ValueError('Invalid Git URL')
    parsed = urlparse(raw)
    if parsed.scheme != 'https':
        raise ValueError('HTTPS URL required')
    if parsed.username or parsed.password:
        raise ValueError('Credentials in URL are not allowed')
    host = (parsed.hostname or '').lower()
    if host not in _ALLOWED_GIT_HOSTS:
        raise ValueError(f'Host not allowed: {host} (allowed: github.com, gitlab.com, raw.githubusercontent.com)')
    parts = [seg for seg in parsed.path.split('/') if seg]
    if host == 'github.com' and 'blob' in parts:
        idx = parts.index('blob')
        raw_url = 'https://raw.githubusercontent.com/' + '/'.join(parts[:idx] + parts[idx + 1:])
        return ('raw', raw_url, parts[-1])
    if host in ('raw.githubusercontent.com', 'gist.githubusercontent.com'):
        return ('raw', raw, parts[-1] if parts else 'skill.md')
    if len(parts) < 2:
        raise ValueError('Expected repository URL: https://github.com/owner/repo')
    owner, repo = parts[0], parts[1]
    if repo.endswith('.git'):
        repo = repo[:-4]
    subpath = ''
    branch = None
    if len(parts) >= 4 and parts[2] == 'tree':
        branch = parts[3]
        subpath = '/'.join(parts[4:])
    clone_url = f'https://{host}/{owner}/{repo}.git'
    return ('repo', clone_url, (branch, subpath, repo))


def import_skill_git(url, skills_dir=None):
    """Safely import SKILL.md files from an allowed HTTPS Git URL (no hooks, no scripts run, no secrets)."""
    import urllib.request
    kind, target, meta = _normalize_git_skill_url(url)
    imported = []
    skipped = []
    if kind == 'raw':
        req = urllib.request.Request(target, headers={'User-Agent': 'Usage-control/4.9'})
        with urllib.request.urlopen(req, timeout=15) as resp:
            data = resp.read(128 * 1024 + 1)
        if len(data) > 128 * 1024:
            raise ValueError('Remote skill file too large (max 128 KB)')
        text = data.decode('utf-8', errors='replace')
        with tempfile.TemporaryDirectory() as td:
            fp = Path(td) / 'SKILL.md'
            fp.write_text(text, encoding='utf-8')
            fb = Path(meta).stem if str(meta).upper() != 'SKILL.MD' else 'git-skill'
            saved = _import_markdown_file(fp, fb, skills_dir=skills_dir, source_label='git')
            imported.append(saved['name'])
        return {'imported': imported, 'skipped': skipped, 'count': len(imported)}

    branch, subpath, repo_name = meta
    with tempfile.TemporaryDirectory() as td:
        dest = Path(td) / 'repo'
        cmd = ['git', '-c', 'core.hooksPath=/dev/null', '-c', 'protocol.file.allow=never', 'clone', '--depth', '1', '--single-branch']
        if branch:
            cmd.extend(['--branch', branch])
        cmd.extend([target, str(dest)])
        env = dict(os.environ)
        env['GIT_TERMINAL_PROMPT'] = '0'
        res = subprocess.run(cmd, capture_output=True, text=True, timeout=25, env=env)
        if res.returncode != 0:
            raise ValueError((res.stderr or 'git clone failed').strip()[:180])
        search_root = (dest / subpath).resolve() if subpath else dest.resolve()
        if not search_root.is_relative_to(dest.resolve()) or not search_root.is_dir():
            raise ValueError('Invalid subpath inside repository')
        candidates = []
        for root_dir, dirs, files in os.walk(search_root, followlinks=False):
            dirs[:] = [d for d in dirs if d not in ('.git', 'node_modules', '.venv', 'dist')]
            for fn in files:
                if fn.upper() == 'SKILL.MD':
                    candidates.append(Path(root_dir) / fn)
            if len(candidates) >= 12:
                break
        if not candidates:
            md_files = sorted(f for f in search_root.iterdir() if f.is_file() and f.suffix.lower() == '.md' and f.name.upper() != 'README.MD' and not f.is_symlink())
            candidates = md_files[:5]
        if not candidates:
            raise ValueError('No SKILL.md found in repository')
        for md in candidates[:10]:
            try:
                fb = md.parent.name if md.name.upper() == 'SKILL.MD' else md.stem
                if fb in ('repo', '') and repo_name:
                    fb = repo_name
                saved = _import_markdown_file(md, fb, skills_dir=skills_dir, source_label='git')
                imported.append(saved['name'])
            except Exception as exc:
                skipped.append(f'{md.name}: {exc}')
    if not imported:
        raise ValueError(skipped[0] if skipped else 'No valid skills imported')
    return {'imported': imported, 'skipped': skipped, 'count': len(imported)}


def delete_custom_skill(name, skills_dir=None):
    """Safely delete a user-created custom skill from <data_dir>/skills."""
    slug = _validate_slug(name, 'nom de skill')
    reserved = {s['name'].lower() for s in builtin_skills()}
    if slug in reserved:
        raise ValueError(f'Skill intégré protégé : {slug}')
    sdir = Path(skills_dir) if skills_dir else custom_skills_dir()
    if not sdir.is_dir():
        raise FileNotFoundError(f'Skill perso introuvable : {slug}')
    target = sdir / f'{slug}.md'
    if target.is_symlink():
        raise ValueError('Symlink refusé')
    if not target.is_file():
        raise FileNotFoundError(f'Skill perso introuvable : {slug}')
    if not target.resolve().is_relative_to(sdir.resolve()):
        raise ValueError('Chemin hors du dossier skills')
    target.unlink()
    return {'deleted': slug}


def list_skills():
    """List bundled portable skills + user-created custom skills + local user skills across standard directories."""
    bundled = builtin_skills()
    user_custom = custom_skills()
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
                        'custom': False,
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
                            'custom': False,
                            'is_symlink': entry.is_symlink(),
                            'description': desc or 'Skill local désactivé',
                            'body': None,
                            'path': str(entry),
                        }
    local_sorted = sorted(seen.values(), key=lambda s: (not s['enabled'], s['name'].lower()))
    return bundled + user_custom + local_sorted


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
            'measured': f"{cm_sessions} sessions Code Mode enregistrées" if (team['code_mode']['status'] == 'active' and cm_sessions > 0) else ('Actif · non mesuré en local (lots API)' if team['code_mode']['status'] == 'active' else 'Non installé'),
            'benefit': team['code_mode']['benefit'],
            'install_cmd': team['code_mode']['install_cmd'],
        },
        {
            'id': 'graphify',
            'name': 'Graphify (Carte AST locale)',
            'installed': team['graphify']['status'] == 'active',
            'status': 'Actif' if team['graphify']['status'] == 'active' else 'Optionnel',
            'measured': 'Actif · non compté en local (AST 0 LLM)' if team['graphify']['status'] == 'active' else 'Non installé',
            'benefit': team['graphify']['benefit'],
            'install_cmd': team['graphify']['install_cmd'],
        },
        {
            'id': 'repomix',
            'name': 'Repomix (Empaquetage sûr)',
            'installed': team['repomix']['status'] == 'active',
            'status': 'Actif' if team['repomix']['status'] == 'active' else 'Optionnel',
            'measured': 'Actif · non compté en local (Secretlint ON)' if team['repomix']['status'] == 'active' else 'Non installé',
            'benefit': team['repomix']['benefit'],
            'install_cmd': team['repomix']['install_cmd'],
        },
    ]


def build_snapshot(repo=None, include_skills=True, force_refresh=False):
    """Build a complete privacy-safe local snapshot (disk-cached slow probes, zero prompt or secret text)."""
    cfg = load_config()
    now = time.time()
    cache = {} if force_refresh else _load_perf_cache()
    cache_before = json.dumps(cache, sort_keys=True) if not force_refresh else ''

    rtk_data = None
    if repo:
        try:
            rtk_data = report(repo)
        except (SystemExit, Exception):
            bd = rtk_sqlite_breakdown()
            if bd:
                rtk_data = {'rtk_breakdown': bd}
    else:
        db_sig = ''
        try:
            if DEFAULT_RTK_DB.is_file():
                st_db = DEFAULT_RTK_DB.stat()
                db_sig = f'{st_db.st_mtime_ns}:{st_db.st_size}'
                wal = Path(str(DEFAULT_RTK_DB) + '-wal')
                if wal.is_file():
                    st_wal = wal.stat()
                    db_sig += f':{st_wal.st_mtime_ns}:{st_wal.st_size}'
        except OSError:
            db_sig = ''
        cached_rtk = cache.get('rtk_breakdown')
        if not force_refresh and db_sig and isinstance(cached_rtk, dict) and cached_rtk.get('sig') == db_sig and isinstance(cached_rtk.get('data'), dict) and 'daily_7d' in cached_rtk['data']:
            rtk_data = {'rtk_breakdown': cached_rtk['data']}
        else:
            bd_direct = rtk_sqlite_breakdown()
            if bd_direct:
                rtk_data = {'rtk_breakdown': bd_direct}
                if db_sig:
                    cache['rtk_breakdown'] = {'sig': db_sig, 'data': bd_direct}

    codex = None
    sessions = []
    try:
        codex = codex_latest_usage(cache=cache)
        sessions.append(codex)
    except Exception:
        pass
    claude = claude_latest_usage(cache=cache)
    if claude:
        sessions.append(claude)
    oc = opencode_latest_usage()
    if oc:
        sessions.append(oc)

    cached_gem = cache.get('gemini_local')
    if not force_refresh and isinstance(cached_gem, dict) and (now - float(cached_gem.get('ts') or 0)) < 60 and isinstance(cached_gem.get('data'), dict):
        gem = dict(cached_gem['data'])
    else:
        gem = gemini_local_usage()
        if gem:
            cache['gemini_local'] = {'ts': now, 'data': gem}

    alert_thr = _alert_threshold(cfg)
    compact_thr = _compact_threshold(cfg)
    providers, active_id, active_mode = build_providers(
        codex, claude, oc, gemini=gem, pinned_provider=cfg.get('pinned_provider', 'auto')
    )
    record_snapshot_if_due(active_id, providers)

    for p in providers:
        ts = float(p.get('last_activity_ts') or 0.0)
        p['last_activity_age_s'] = int(max(0.0, now - ts)) if ts > 0 else None
        # Auto-reset expired quota windows & normalize alerts from central config threshold
        _refresh_expired_quota_windows(p, alert_thr, now)
        if p.get('context_pct') is not None:
            p['needs_compact'] = float(p['context_pct']) >= compact_thr
        q_low = any(w.get('is_quota') and w.get('low_alert') for w in (p.get('windows') or []))
        if q_low or (p.get('min_remaining_pct') is not None and float(p['min_remaining_pct']) <= alert_thr and any(w.get('is_quota') for w in (p.get('windows') or []))):
            p['low_remaining_alert'] = True
        elif p.get('status') == 'active' and any(w.get('is_quota') for w in (p.get('windows') or [])):
            p['low_remaining_alert'] = False

    healthy_alts = [
        p for p in providers
        if p.get('id') != active_id
        and p.get('status') == 'active'
        and not p.get('low_remaining_alert')
        and (p.get('min_remaining_pct') is None or float(p['min_remaining_pct']) > alert_thr + 5.0)
    ]
    best_alt = max(
        healthy_alts,
        key=lambda p: (
            float(p.get('min_remaining_pct')) if isinstance(p.get('min_remaining_pct'), (int, float)) else 50.0,
            float(p.get('tok_per_sec') or 0.0),
        ),
    ) if healthy_alts else None

    alerts = []
    for p in providers:
        age_s = p.get('last_activity_age_s')
        is_fresh = (age_s is not None and age_s <= 21600) or bool(p.get('is_custom'))
        for w in p.get('windows') or []:
            if w.get('is_quota') and w.get('low_alert'):
                alt_for_p = best_alt if p['id'] == active_id else None
                alerts.append({
                    'provider_id': p['id'],
                    'provider': p['name'],
                    'model': p.get('model') or '',
                    'window': w['label'],
                    'remaining_pct': w['remaining_pct'],
                    'reset_in': w.get('reset_in'),
                    'is_active_provider': p['id'] == active_id,
                    'is_fresh': is_fresh,
                    'switch_to_id': alt_for_p.get('id') if alt_for_p else None,
                    'switch_to_name': alt_for_p.get('name') if alt_for_p else None,
                    'message': f"{p['name']} ({w['label']}) : {w['remaining_pct']}% restant ({w.get('reset_in') or 'reset bientôt'}). Prépare le handoff.",
                })

    prepared_handoff = None
    active_fresh_alert = next((a for a in alerts if a.get('is_active_provider') and a.get('is_fresh')), None)
    if active_fresh_alert:
        prepared_handoff = {
            'provider_id': active_fresh_alert['provider_id'],
            'provider_name': active_fresh_alert['provider'],
            'window': active_fresh_alert['window'],
            'remaining_pct': active_fresh_alert['remaining_pct'],
            'switch_to_id': active_fresh_alert.get('switch_to_id'),
            'switch_to_name': active_fresh_alert.get('switch_to_name'),
            'prompt': build_handoff_prompt(
                provider=active_fresh_alert['provider'],
                window=active_fresh_alert['window'],
                remaining_pct=active_fresh_alert['remaining_pct'],
                model=active_fresh_alert.get('model'),
                switch_to=active_fresh_alert.get('switch_to_name'),
            ),
            'reason': f"Quota <= {alert_thr:.0f} %",
        }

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

    # Keep RTK measured metrics STRICTLY separated from heuristic Prompt/Compact estimates
    rtk_pct_display = float(bd.get('filtered_pct') or 0.0)
    rtk_today_pct_display = float(bd.get('today_pct') or 0.0)

    cached_env = cache.get('env_health')
    if not force_refresh and isinstance(cached_env, dict) and (now - float(cached_env.get('ts') or 0)) < 300 and isinstance(cached_env.get('team'), dict) and isinstance(cached_env.get('clients'), list):
        team = cached_env['team']
        clients = cached_env['clients']
    else:
        team = team_status()
        clients = clients_health(team)
        cache['env_health'] = {'ts': now, 'team': team, 'clients': clients}

    accelerators = build_accelerators(team, bd, oc)
    gpu = gpu_metrics(cache=cache)
    activity = system_activity(providers=providers, cache=cache)
    skills = list_skills() if include_skills else None
    active_p = next((p for p in providers if p.get('is_active')), None)
    speed = {
        'tok_per_sec': active_p.get('tok_per_sec') if active_p else None,
        'avg_tok_per_sec': active_p.get('avg_tok_per_sec') if active_p else None,
        'source': active_p.get('speed_source') if active_p else None,
        'provider_id': active_p.get('id') if active_p else None,
    }

    git_ctx = safe_git_context(repo or cfg.get('default_repo_path') or None)

    savings = {
        'total_saved_tokens': rtk_saved,
        'total_saved_pct': rtk_pct_display,
        'today_saved_tokens': rtk_today_saved,
        'today_saved_pct': rtk_today_pct_display,
        'rtk_saved_tokens': rtk_saved,
        'rtk_filtered_pct': rtk_pct_display,
        'rtk_global_pct': float(bd.get('global_pct') or 0.0),
        'rtk_bypass_proxy_pct': float(bd.get('bypass_proxy_pct') or 0.0),
        'rtk_today_saved': rtk_today_saved,
        'rtk_today_pct': rtk_today_pct_display,
        'rtk_today_bypass_pct': float(bd.get('today_bypass_pct') or 0.0),
        'rtk_bypass_alert': bool(bd.get('bypass_alert')),
        'measured_rtk': {
            'total_saved': rtk_saved,
            'filtered_input': rtk_in,
            'filtered_pct': rtk_pct_display,
            'global_pct': float(bd.get('global_pct') or 0.0),
            'bypass_proxy_pct': float(bd.get('bypass_proxy_pct') or 0.0),
            'today_saved': rtk_today_saved,
            'today_input': rtk_today_in,
            'today_pct': rtk_today_pct_display,
            'today_bypass_pct': float(bd.get('today_bypass_pct') or 0.0),
            'bypass_alert': bool(bd.get('bypass_alert')),
            'daily_7d': bd.get('daily_7d') or [],
            'week_commands': int(bd.get('week_commands') or 0),
            'week_input': int(bd.get('week_input') or 0),
            'week_saved': int(bd.get('week_saved') or 0),
            'week_pct': float(bd.get('week_pct') or 0.0),
            'source': 'Mesuré (RTK SQLite)',
        },
        'estimated_local': {
            'prompt_count': int(mp.get('count') or 0),
            'prompt_saved': int(mp.get('saved_tokens') or 0),
            'prompt_net_saved': int(mp.get('net_saved_tokens') or mp.get('saved_tokens') or 0),
            'prompt_pct': float(mp.get('saved_pct') or 0.0),
            'today_count': int(mp.get('today_count') or 0),
            'today_saved': int(mp.get('today_saved') or 0),
            'today_pct': float(mp.get('today_pct') or 0.0),
            'bloat_count': int(mp.get('bloat_count') or 0),
            'daily_7d': mp.get('daily_7d') or [],
            'source': 'Estimé (~heuristique locale)',
        },
        'master_prompt': mp,
        'installed_accelerators': sum(1 for a in accelerators if a['installed']),
        'total_accelerators': len(accelerators),
    }

    cache_after = json.dumps(cache, sort_keys=True)
    if force_refresh or cache_after != cache_before:
        _save_perf_cache(cache)

    return {
        'schema_version': 'usage-control.snapshot.v4',
        'generated_at': datetime.datetime.now(datetime.timezone.utc).isoformat(),
        'privacy': 'Métadonnées locales uniquement : aucun texte de prompt, aucune réponse, aucun secret.',
        'active_provider_id': active_id,
        'active_provider_mode': active_mode,
        'pinned_provider': cfg.get('pinned_provider', 'auto'),
        'config': {
            'alert_threshold_pct': alert_thr,
            'compact_threshold_pct': compact_thr,
            'show_bar_speed': bool(cfg.get('show_bar_speed', True)),
            'show_bar_savings': bool(cfg.get('show_bar_savings', True)),
            'show_bar_host': bool(cfg.get('show_bar_host', True)),
            'default_repo_path': str(cfg.get('default_repo_path') or ''),
            'language': str(cfg.get('language') or 'en'),
        },
        'git_context': git_ctx,
        'prepared_handoff': prepared_handoff,
        'storage': storage_info(),
        'gpu': gpu,
        'activity': activity,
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
        'builtin_skills_count': sum(1 for s in skills if s.get('builtin')) if skills is not None else None,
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
    parser.add_argument('--fast', action='store_true', help='Skip reading SKILL.md files during --json polling (smaller & faster)')
    parser.add_argument('--refresh', action='store_true', help='Bypass local perf cache for --json snapshot')
    parser.add_argument('--list-skills', action='store_true', help='List local skills and their enabled/disabled state')
    parser.add_argument('--toggle-skill', metavar='NAME', help='Reversibly toggle a local skill on/off')
    parser.add_argument('--set-provider', metavar='ID', help='Pin active provider (auto, openai, claude, opencode, gemini)')
    parser.add_argument('--set-config', metavar='JSON', help='Update whitelisted config settings safely')
    parser.add_argument('--save-provider', metavar='JSON', help='Create/update declarative custom provider JSON (no code, no secrets)')
    parser.add_argument('--delete-provider', metavar='ID', help='Delete a custom provider JSON from providers.d')
    parser.add_argument('--save-skill', metavar='JSON', help='Create/update a custom local Markdown skill')
    parser.add_argument('--delete-skill', metavar='NAME', help='Delete a custom local Markdown skill')
    parser.add_argument('--import-skill-local', metavar='PATH', help='Safely import a local SKILL.md or skill folder')
    parser.add_argument('--import-skill-git', metavar='URL', help='Safely import SKILL.md from an allowed HTTPS Git URL')
    parser.add_argument('--git-context', metavar='DIR', help='Return safe read-only Git metadata for a local directory')
    parser.add_argument('--record-prompt', nargs=3, metavar=('BEFORE', 'AFTER', 'INTENT'), help='Record anonymous Master Prompt token stats')
    parser.add_argument('--optimize', metavar='PROMPT', help='Optimize a prompt locally using Master Prompt rules (0 network)')
    parser.add_argument('--mode', choices=('compact', 'structured'), default='compact', help='Master Prompt mode: compact or structured')
    parser.add_argument('--compact', metavar='TEXT', help='Compact pasted session notes/prompt locally (0 network)')
    parser.add_argument('--route', metavar='PROMPT', help='Recommend an SDE-compatible model tier and quota failover locally')
    parser.add_argument('--handoff', action='store_true', help='Print a concise handoff prompt for the active provider')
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
    elif args.set_config:
        try:
            payload = json.loads(args.set_config)
            print(json.dumps(save_config(payload), ensure_ascii=False, indent=2))
        except Exception as exc:
            print(json.dumps({'error': str(exc)}, ensure_ascii=False), file=sys.stderr)
            raise SystemExit(1)
    elif args.save_provider:
        try:
            payload = json.loads(args.save_provider)
            print(json.dumps(save_custom_provider(payload), ensure_ascii=False, indent=2))
        except Exception as exc:
            print(json.dumps({'error': str(exc)}, ensure_ascii=False), file=sys.stderr)
            raise SystemExit(1)
    elif args.delete_provider:
        try:
            print(json.dumps(delete_custom_provider(args.delete_provider), ensure_ascii=False, indent=2))
        except Exception as exc:
            print(json.dumps({'error': str(exc)}, ensure_ascii=False), file=sys.stderr)
            raise SystemExit(1)
    elif args.save_skill:
        try:
            payload = json.loads(args.save_skill)
            print(json.dumps(save_custom_skill(payload), ensure_ascii=False, indent=2))
        except Exception as exc:
            print(json.dumps({'error': str(exc)}, ensure_ascii=False), file=sys.stderr)
            raise SystemExit(1)
    elif args.delete_skill:
        try:
            print(json.dumps(delete_custom_skill(args.delete_skill), ensure_ascii=False, indent=2))
        except Exception as exc:
            print(json.dumps({'error': str(exc)}, ensure_ascii=False), file=sys.stderr)
            raise SystemExit(1)
    elif args.import_skill_local:
        try:
            print(json.dumps(import_skill_local(args.import_skill_local), ensure_ascii=False, indent=2))
        except Exception as exc:
            print(json.dumps({'error': str(exc)}, ensure_ascii=False), file=sys.stderr)
            raise SystemExit(1)
    elif args.import_skill_git:
        try:
            print(json.dumps(import_skill_git(args.import_skill_git), ensure_ascii=False, indent=2))
        except Exception as exc:
            print(json.dumps({'error': str(exc)}, ensure_ascii=False), file=sys.stderr)
            raise SystemExit(1)
    elif args.git_context:
        print(json.dumps(safe_git_context(args.git_context), ensure_ascii=False, indent=2))
    elif args.record_prompt:
        b, a, intent = args.record_prompt
        print(json.dumps(record_prompt_stat(int(b), int(a), intent), ensure_ascii=False, indent=2))
    elif args.compact:
        print(json.dumps(compact_text(args.compact), ensure_ascii=False, indent=2))
    elif args.optimize:
        print(json.dumps(optimize_prompt(args.optimize, mode=args.mode), ensure_ascii=False, indent=2))
    elif args.route:
        snap = build_snapshot(repo=args.repo, include_skills=False)
        print(json.dumps(recommend_route(args.route, snap.get('providers')), ensure_ascii=False, indent=2))
    elif args.handoff:
        snap = build_snapshot(repo=args.repo, include_skills=False)
        provs = snap.get('providers') or []
        act = next((p for p in provs if p.get('is_active')), provs[0] if provs else None)
        alt = next((p for p in provs if act and p.get('id') != act.get('id') and p.get('status') == 'active' and not p.get('low_remaining_alert')), None)
        qwin = next((w for w in (act or {}).get('windows') or [] if w.get('is_quota')), None)
        print(build_handoff_prompt(
            provider=(act or {}).get('name'),
            window=(qwin or {}).get('label'),
            remaining_pct=(qwin or {}).get('remaining_pct'),
            model=(act or {}).get('model'),
            switch_to=(alt or {}).get('name'),
        ))
    elif args.json:
        print(json.dumps(build_snapshot(repo=args.repo, include_skills=not args.fast, force_refresh=args.refresh), ensure_ascii=False))
    elif args.snapshot:
        here = Path(__file__).resolve().parent
        snap = write_snapshot_js(here / 'snapshot.js', repo=args.repo)
        print(json.dumps(snap, ensure_ascii=False, indent=2))
    elif args.serve:
        serve(Path(__file__).resolve().parent, port=args.port)
    else:
        print(json.dumps(report(args.repo), indent=2))
