import json
import os
import sqlite3
import tempfile
import unittest
from pathlib import Path

from usage_control import (
    _with_usage_metrics,
    build_accelerators,
    build_providers,
    builtin_skills,
    claude_latest_usage,
    clients_health,
    codex_latest_usage,
    compact_text,
    compare,
    detect_extra_providers,
    gpu_metrics,
    list_skills,
    load_config,
    load_custom_provider_extensions,
    opencode_latest_usage,
    optimize_prompt,
    prompt_savings_summary,
    recommend_route,
    record_prompt_stat,
    rtk_sqlite_breakdown,
    save_config,
    storage_info,
    team_status,
    toggle_skill,
)


class TestUsage(unittest.TestCase):
    def test_reduction(self):
        self.assertEqual(compare(b'aa bb info', b'aa bb', [b'aa', b'bb'])['reduction_percent'], 50)

    def test_lost(self):
        with self.assertRaises(ValueError):
            compare(b'aa bb', b'aa', [b'aa', b'bb'])

    def test_empty(self):
        with self.assertRaises(ValueError):
            compare(b'', b'', [])

    def test_growth(self):
        self.assertEqual(compare(b'a', b'ab', [b'a'])['reduction_percent'], -100)

    def test_rtk_sqlite_breakdown_separates_filtered_and_bypass(self):
        with tempfile.TemporaryDirectory() as tmp:
            db = Path(tmp) / 'history.db'
            con = sqlite3.connect(db)
            con.execute(
                'CREATE TABLE commands (timestamp TEXT, rtk_cmd TEXT, input_tokens INT, output_tokens INT, saved_tokens INT)'
            )
            con.executemany(
                'INSERT INTO commands VALUES (?, ?, ?, ?, ?)',
                [
                    ('2026-12-27T10:00:00Z', 'rtk rg foo', 1000, 300, 700),
                    ('2026-12-27T10:05:00Z', 'rtk bypass git show', 1000, 1000, 0),
                    ('2026-12-27T10:10:00Z', 'rtk proxy git diff', 1000, 1000, 0),
                ],
            )
            con.commit()
            con.close()

            bd = rtk_sqlite_breakdown(db)
            self.assertEqual(bd['total_commands'], 3)
            self.assertEqual(bd['filtered_commands'], 1)
            self.assertEqual(bd['filtered_pct'], 70.0)
            self.assertEqual(bd['bypass_proxy_commands'], 2)
            self.assertAlmostEqual(bd['bypass_proxy_pct'], 66.67, places=2)
            self.assertIn('today_bypass_pct', bd)
            self.assertTrue(bd['bypass_alert'])

    def test_codex_latest_usage_excludes_prompts(self):
        with tempfile.TemporaryDirectory() as tmp:
            log = Path(tmp) / 'rollout-1.jsonl'
            rows = [
                {'type': 'turn_context', 'payload': {'model': 'gpt-test-1', 'prompt': 'SECRET PROMPT'}},
                {
                    'type': 'event_msg',
                    'timestamp': '2026-12-27T12:00:00Z',
                    'payload': {
                        'type': 'token_count',
                        'info': {
                            'model_context_window': 200000,
                            'last_token_usage': {'input_tokens': 50000, 'cached_input_tokens': 40000, 'output_tokens': 300},
                        },
                    },
                },
            ]
            log.write_text('\n'.join(json.dumps(r) for r in rows), encoding='utf-8')
            res = codex_latest_usage(tmp)
            self.assertEqual(res['model'], 'gpt-test-1')
            self.assertEqual(res['input_tokens'], 50000)
            self.assertNotIn('SECRET PROMPT', json.dumps(res))

    def test_claude_latest_usage_ignores_synthetic_and_excludes_prompts(self):
        with tempfile.TemporaryDirectory() as tmp:
            log = Path(tmp) / 'session.jsonl'
            rows = [
                {'timestamp': '2026-12-27T11:00:00Z', 'message': {'model': '<synthetic>', 'usage': {'input_tokens': 0}}},
                {
                    'timestamp': '2026-12-27T11:05:00Z',
                    'message': {
                        'model': 'claude-sonnet-4-6',
                        'content': 'PRIVATE CONTENT',
                        'usage': {'input_tokens': 1200, 'cache_read_input_tokens': 8000, 'output_tokens': 450},
                    },
                },
            ]
            log.write_text('\n'.join(json.dumps(r) for r in rows), encoding='utf-8')
            res = claude_latest_usage(tmp)
            self.assertEqual(res['model'], 'claude-sonnet-4-6')
            self.assertEqual(res['input_tokens'], 9200)
            self.assertEqual(res['cached_input_tokens'], 8000)
            self.assertNotIn('PRIVATE CONTENT', json.dumps(res))

    def test_team_status_returns_all_four_tools(self):
        st = team_status()
        self.assertEqual(set(st.keys()), {'rtk', 'code_mode', 'graphify', 'repomix'})

    def test_low_remaining_alert_under_10_percent(self):
        low = _with_usage_metrics({'input_tokens': 182000, 'context_window': 200000}, 'OpenAI · Codex')
        self.assertEqual(low['remaining_pct'], 9.0)
        self.assertTrue(low['low_remaining_alert'])
        ok = _with_usage_metrics({'input_tokens': 100000, 'context_window': 200000}, 'OpenAI · Codex')
        self.assertEqual(ok['remaining_pct'], 50.0)
        self.assertFalse(ok['low_remaining_alert'])

    def test_toggle_skill_reversible_in_isolated_home(self):
        with tempfile.TemporaryDirectory() as td:
            (Path(td) / '.agents/skills/demo-skill').mkdir(parents=True)
            orig_home = Path.home
            Path.home = classmethod(lambda cls: Path(td))
            try:
                def _demo():
                    return next(s for s in list_skills() if s['name'] == 'demo-skill')
                self.assertTrue(_demo()['enabled'])
                self.assertFalse(toggle_skill('demo-skill')['enabled'])
                self.assertFalse(_demo()['enabled'])
                self.assertTrue(_demo()['enabled'] is False)
                self.assertTrue(toggle_skill('demo-skill')['enabled'])
                self.assertTrue(_demo()['enabled'])
            finally:
                Path.home = orig_home

    def test_v4_active_provider_auto_and_manual_pin(self):
        old_codex = _with_usage_metrics(
            {'input_tokens': 160000, 'context_window': 200000, 'model': 'gpt-6-luna', 'last_activity_ts': 1000.0},
            'OpenAI',
        )
        old_codex['quota_windows'] = [
            {'label': '5h', 'used_pct': 97.0, 'remaining_pct': 3.0, 'reset_in': 'reset 1h', 'is_quota': True, 'low_alert': True},
        ]
        recent_gemini = {
            'id': 'gemini',
            'name': 'Google · Gemini',
            'plan': 'OAuth actif',
            'model': 'Gemini',
            'status': 'active',
            'last_activity_ts': 2000.0,
            'windows': [{'label': '5h', 'sessions': 3, 'is_quota': False, 'low_alert': False}],
            'context_pct': None,
            'needs_compact': False,
            'low_remaining_alert': False,
            'min_remaining_pct': None,
        }
        provs, active_id, mode = build_providers(old_codex, None, None, gemini=recent_gemini, pinned_provider='auto')
        self.assertEqual(active_id, 'gemini')
        self.assertEqual(mode, 'auto')
        self.assertEqual(provs[0]['id'], 'gemini')
        self.assertTrue(provs[0]['is_active'])

        # Manual override pins openai even when gemini is newer
        provs2, active_id2, mode2 = build_providers(old_codex, None, None, gemini=recent_gemini, pinned_provider='openai')
        self.assertEqual(active_id2, 'openai')
        self.assertEqual(mode2, 'manual')
        self.assertEqual(provs2[0]['id'], 'openai')

    def test_v4_persistence_records_only_counts_zero_prompt_text(self):
        with tempfile.TemporaryDirectory() as td:
            old_env = os.environ.get('USAGE_CONTROL_DATA_DIR')
            os.environ['USAGE_CONTROL_DATA_DIR'] = td
            try:
                cfg = save_config({'pinned_provider': 'gemini'})
                self.assertEqual(load_config()['pinned_provider'], 'gemini')
                summary = record_prompt_stat(100, 62, 'UI')
                self.assertEqual(summary['count'], 1)
                self.assertEqual(summary['saved_tokens'], 38)
                self.assertEqual(summary['saved_pct'], 38.0)
                st = storage_info()
                self.assertTrue(st['config_exists'])
                self.assertTrue(st['db_exists'])
                self.assertEqual(st['prompts_count'], 1)
                self.assertEqual(prompt_savings_summary()['saved_tokens'], 38)
                bloated = record_prompt_stat(20, 50, 'Correctif')
                self.assertEqual(bloated['bloat_count'], 1)
                self.assertEqual(bloated['net_saved_tokens'], 8)
                self.assertLess(bloated['saved_tokens'], 38)
            finally:
                if old_env is None:
                    os.environ.pop('USAGE_CONTROL_DATA_DIR', None)
                else:
                    os.environ['USAGE_CONTROL_DATA_DIR'] = old_env

    def test_v4_accelerators_never_contain_hardcoded_fake_percentages(self):
        st = team_status()
        acc = build_accelerators(st, None, None)
        serialized = json.dumps(acc)
        self.assertNotIn('97,3', serialized)
        self.assertNotIn('95,2', serialized)
        self.assertNotIn('29,3', serialized)

    def test_v42_extra_providers_and_json_extensions_isolated(self):
        with tempfile.TemporaryDirectory() as td:
            home = Path(td)
            (home / '.cursor').mkdir()
            (home / '.gemini/antigravity-acp').mkdir(parents=True)
            extras = detect_extra_providers(home=home)
            ids = {p['id'] for p in extras}
            self.assertIn('cursor', ids)
            self.assertIn('antigravity', ids)

            ext_dir = home / 'providers.d'
            ext_dir.mkdir()
            (ext_dir / 'deepseek.json').write_text(
                json.dumps({'id': 'deepseek', 'name': 'DeepSeek', 'plan': 'API', 'remaining_pct': 8.5, 'window_label': '24h'}),
                encoding='utf-8',
            )
            customs = load_custom_provider_extensions(extensions_dir=ext_dir)
            self.assertEqual(len(customs), 1)
            self.assertEqual(customs[0]['id'], 'deepseek')
            self.assertEqual(customs[0]['min_remaining_pct'], 8.5)
            self.assertTrue(customs[0]['low_remaining_alert'])

    def test_v42_optimize_prompt_reduces_noise_and_keeps_clean_zero_bloat(self):
        noisy = "Bonjour ! Tu es un expert mondial en Python, pense étape par étape et s'il te plaît corrige le bug dans auth.py, merci d'avance !"
        res = optimize_prompt(noisy)
        self.assertLess(res['compact_tokens'], res['tokens_before'])
        self.assertIn('Anti-patterns retirés', res['applied_rules'])
        self.assertIn('Bruit retiré', res['applied_rules'])

        clean = "Explique Brier vs ECE."
        res_clean = optimize_prompt(clean)
        self.assertLessEqual(res_clean['tokens_after'], res_clean['tokens_before'])
        self.assertEqual(res_clean['applied_rules'], ['Déjà optimal'])

        natural = "je souhaiterai pouvoir travailler sur sismdoni afin de finir enfin le logiciel et le commercialiser"
        res_nat = optimize_prompt(natural)
        self.assertEqual(res_nat['intent'], 'Produit / Lancement')
        self.assertLess(res_nat['compact_tokens'], res_nat['tokens_before'])
        self.assertLessEqual(res_nat['tokens_after'], res_nat['tokens_before'])
        self.assertIn('Bruit retiré', res_nat['applied_rules'])
        self.assertNotIn('Règles :', res_nat['rewritten'])
        self.assertNotIn('je souhaiterai', res_nat['compact_only'].lower())

        res_rules = optimize_prompt(natural, include_rules=True)
        self.assertIn('Karpathy', res_rules['rewritten'])
        self.assertIn('OF', res_rules['rewritten'])

        res_cave = optimize_prompt(natural, caveman=True, include_rules=True)
        self.assertIn('Caveman', res_cave['applied_rules'])
        self.assertLess(res_cave['compact_tokens'], res_nat['compact_tokens'])
        self.assertIn('Sortie caveman', res_cave['rewritten'])

        multi = "Reprise du travail, Objectif :\n- Usage control\n- CLI anything\n- Control-center"
        res_multi = optimize_prompt(multi)
        self.assertNotEqual(res_multi['intent'], 'Handoff')

    def test_v42_sde_route_bridge_and_quota_failover(self):
        providers = [
            {'id': 'openai', 'name': 'OpenAI', 'is_active': True, 'low_remaining_alert': True},
            {'id': 'gemini', 'name': 'Google · Gemini', 'is_active': False, 'low_remaining_alert': False},
        ]
        fast = recommend_route("Liste les ports ouverts sur localhost.", providers)
        self.assertEqual(fast['tier'], 'fast_single')
        self.assertEqual(fast['switch_suggestion']['to'], 'gemini')

        audit = recommend_route("Audit sécurité complet et plan d'architecture de migration SQLite vers Postgres.", providers)
        self.assertEqual(audit['tier'], 'multi_expert')

    def test_v45_gpu_metrics_shape_honest(self):
        g = gpu_metrics()
        for key in ('available', 'name', 'utilization_pct', 'vram_used_mb', 'vram_total_mb', 'source'):
            self.assertIn(key, g)
        if g['available']:
            if g['utilization_pct'] is not None:
                self.assertGreaterEqual(g['utilization_pct'], 0.0)
                self.assertLessEqual(g['utilization_pct'], 100.0)

    def test_v45_codex_and_opencode_token_speed(self):
        with tempfile.TemporaryDirectory() as td:
            d = Path(td)
            rollout = d / 'rollout-1.jsonl'
            rollout.write_text('\n'.join([
                json.dumps({'timestamp': '2026-12-30T10:00:00Z', 'type': 'turn_context', 'payload': {'model': 'gpt-test'}}),
                json.dumps({'timestamp': '2026-12-30T10:00:00Z', 'type': 'event_msg', 'payload': {'type': 'task_started'}}),
                json.dumps({'timestamp': '2026-12-30T10:00:10Z', 'type': 'event_msg', 'payload': {'type': 'token_count', 'info': {'model_context_window': 200000, 'last_token_usage': {'input_tokens': 1000, 'output_tokens': 300}}}}),
            ]), encoding='utf-8')
            codex = codex_latest_usage(sessions_root=d)
            self.assertEqual(codex['tok_per_sec'], 30.0)
            self.assertEqual(codex['avg_tok_per_sec'], 30.0)

            db = d / 'opencode.db'
            con = sqlite3.connect(str(db))
            con.execute('CREATE TABLE codemode_repl_session (id TEXT)')
            con.execute('''CREATE TABLE session_v2 (
                model TEXT, tokens_input INT, tokens_output INT, tokens_reasoning INT,
                tokens_cache_read INT, cost REAL, time_updated INT, time_created INT,
                time_busy INT, time_idle INT
            )''')
            con.execute('INSERT INTO session_v2 VALUES (?,?,?,?,?,?,?,?,?,?)',
                        ('glm-test', 500, 400, 100, 0, 0.01, 20000, 10000, 10000, 20000))
            con.commit()
            con.close()
            oc = opencode_latest_usage(db_path=db)
            self.assertEqual(oc['tok_per_sec'], 50.0)

    def test_v45_compact_text_and_structured_master_prompt(self):
        raw = "Bonjour\n\nMerci beaucoup\nErreur 503 sur /api/admin/session\nErreur 503 sur /api/admin/session\nFix: check Neon branch ready\nD'accord"
        c = compact_text(raw)
        self.assertLess(c['tokens_after'], c['tokens_before'])
        self.assertIn('/api/admin/session', c['compacted'])
        self.assertNotIn('Bonjour', c['compacted'])
        self.assertEqual(c['compacted'].count('Erreur 503'), 1)

        st = optimize_prompt("corrige le bug de login", mode='structured')
        self.assertEqual(st['mode'], 'structured')
        self.assertEqual(st['prompt_master_status'], 'built-in')
        self.assertIn('Objectif (Correctif)', st['rewritten'])
        self.assertIn('Contraintes :', st['rewritten'])
        self.assertIn('Preuve :', st['rewritten'])

    def test_v45_builtin_portable_skills_and_clients_health(self):
        bi = builtin_skills()
        self.assertGreaterEqual(len(bi), 6)
        names = {s['name'] for s in bi}
        self.assertIn('compact-handoff', names)
        self.assertIn('prompt-structurer', names)
        all_sk = list_skills()
        self.assertGreaterEqual(len(all_sk), 6)
        ch = clients_health()
        c_ids = {c['id'] for c in ch}
        self.assertEqual(c_ids, {'codex', 't3_opencode', 'claude', 'openbot_gemini'})


if __name__ == '__main__':
    unittest.main()
