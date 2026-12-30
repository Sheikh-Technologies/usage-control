import json
import os
import sqlite3
import tempfile
import unittest
from pathlib import Path

from usage_control import (
    _with_usage_metrics,
    assess_prompt_quality,
    build_accelerators,
    build_handoff_prompt,
    build_providers,
    builtin_skills,
    claude_latest_usage,
    clients_health,
    codex_latest_usage,
    compact_text,
    compare,
    custom_skills,
    delete_custom_provider,
    delete_custom_skill,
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
    safe_git_context,
    save_config,
    save_custom_provider,
    save_custom_skill,
    storage_info,
    system_activity,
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
        self.assertIn('Contrat :', st['rewritten'])
        self.assertIn('Contraintes :', st['rewritten'])
        self.assertIn('Sortie attendue :', st['rewritten'])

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

    def test_v46_rtk_sql_handles_nulls_and_fast_snapshot_skips_skills(self):
        with tempfile.TemporaryDirectory() as tmp:
            db = Path(tmp) / 'history.db'
            con = sqlite3.connect(db)
            con.execute(
                'CREATE TABLE commands (timestamp TEXT, rtk_cmd TEXT, input_tokens INT, output_tokens INT, saved_tokens INT)'
            )
            con.executemany(
                'INSERT INTO commands VALUES (?, ?, ?, ?, ?)',
                [
                    (None, None, 200, 100, 100),
                    ('2026-12-30T10:00:00Z', 'RTK PROXY git diff', 100, 100, 0),
                    ('2026-12-30T10:05:00Z', 'rtk:passthrough foo', 300, 300, 0),
                    ('2026-12-30T10:10:00Z', 'rtk git status', None, None, None),
                ],
            )
            con.commit()
            con.close()
            bd = rtk_sqlite_breakdown(db)
            self.assertEqual(bd['total_commands'], 4)
            self.assertEqual(bd['bypass_proxy_commands'], 1)
            self.assertEqual(bd['filtered_commands'], 3)
            self.assertEqual(bd['total_saved'], 100)

        from usage_control import build_snapshot
        with tempfile.TemporaryDirectory() as td:
            old_env = os.environ.get('USAGE_CONTROL_DATA_DIR')
            os.environ['USAGE_CONTROL_DATA_DIR'] = td
            try:
                fast = build_snapshot(include_skills=False)
                self.assertIsNone(fast['skills'])
                self.assertIsNone(fast['builtin_skills_count'])
                self.assertTrue((Path(td) / 'perf_cache.json').is_file())
            finally:
                if old_env is None:
                    os.environ.pop('USAGE_CONTROL_DATA_DIR', None)
                else:
                    os.environ['USAGE_CONTROL_DATA_DIR'] = old_env

    def test_v47_activity_handoff_model_suggestion_and_prompt_quality(self):
        act = system_activity(providers=[
            {'id': 'openai', 'name': 'OpenAI', 'status': 'active', 'last_activity_ts': 1000.0, 'windows': [{'label': '5h', 'sessions': 2}]},
        ])
        self.assertIn('load_1m', act)
        self.assertIn('ram_used_pct', act)
        self.assertEqual(act['active_sessions_5h'], 2)

        hp = build_handoff_prompt(provider='OpenAI', window='5h', remaining_pct=4.0, model='gpt-6', switch_to='Gemini')
        self.assertIn('OpenAI (gpt-6)', hp)
        self.assertIn('4% restant', hp)
        self.assertIn('avant bascule vers Gemini', hp)

        # Code spans must never be rewritten by filler/compression patterns
        code_prompt = "Bonjour, s'il te plaît vérifie `par rapport à` et ```\nmettre à jour OK\n``` dans auth.py sans rien casser, avec test pass."
        opt = optimize_prompt(code_prompt)
        self.assertIn('`par rapport à`', opt['compact_only'])
        self.assertIn('mettre à jour OK', opt['compact_only'])
        self.assertEqual(opt['quality']['score'], 4)
        self.assertEqual(opt['quality']['missing'], [])

        # Missing criteria hint + new domain intents
        short_q = assess_prompt_quality("fais un truc")
        self.assertLess(short_q['score'], 4)
        self.assertIn('cible', short_q['missing'])
        self.assertEqual(optimize_prompt("Vérifie la TVA et le compte de résultat USAM")['intent'], 'Comptabilité')
        self.assertEqual(optimize_prompt("Écris les tests unitaires vitest")['intent'], 'Test / QA')

        # Model suggestion only when relevant
        provs = [
            {'id': 'gemini', 'name': 'Google · Gemini', 'status': 'active', 'is_active': True, 'low_remaining_alert': False, 'tok_per_sec': None, 'min_remaining_pct': None, 'model': 'Gemini'},
            {'id': 'opencode', 'name': 'OpenCode Go', 'status': 'active', 'is_active': False, 'low_remaining_alert': False, 'tok_per_sec': 76.0, 'min_remaining_pct': None, 'model': 'glm-5.4'},
            {'id': 'claude', 'name': 'Anthropic · Claude', 'status': 'active', 'is_active': False, 'low_remaining_alert': False, 'tok_per_sec': 14.0, 'min_remaining_pct': None, 'model': 'claude-fable-5'},
        ]
        fast_route = recommend_route("Quelle est la différence entre Brier et ECE ?", provs)
        self.assertTrue(fast_route['model_suggestion']['relevant'])
        self.assertEqual(fast_route['model_suggestion']['provider_id'], 'opencode')
        self.assertEqual(fast_route['model_suggestion']['kind'], 'save_quota')

        crit_route = recommend_route("Audit sécurité complet de auth.py et migration SQL", provs)
        self.assertTrue(crit_route['model_suggestion']['relevant'])
        self.assertEqual(crit_route['model_suggestion']['provider_id'], 'claude')
        self.assertEqual(crit_route['model_suggestion']['kind'], 'upgrade_model')

    def test_v48_custom_providers_skills_security_and_context_compiler(self):
        with tempfile.TemporaryDirectory() as td:
            base = Path(td)
            ext_dir = base / 'providers.d'
            sk_dir = base / 'skills'

            # Custom provider CRUD + strict 0600 + secret/reserved/symlink rejection
            saved = save_custom_provider(
                {'id': 'mistral', 'name': 'Mistral', 'model': 'mistral-large', 'remaining_pct': 8.0, 'window_label': '24h'},
                extensions_dir=ext_dir,
            )
            self.assertEqual(saved['id'], 'mistral')
            fp = ext_dir / 'mistral.json'
            self.assertTrue(fp.is_file())
            self.assertEqual(oct(fp.stat().st_mode & 0o777), '0o600')
            loaded = load_custom_provider_extensions(extensions_dir=ext_dir, alert_threshold=10.0)
            self.assertEqual(len(loaded), 1)
            self.assertTrue(loaded[0]['is_custom'])
            self.assertTrue(loaded[0]['low_remaining_alert'])

            # Custom threshold disables alert at 5%
            loaded_5 = load_custom_provider_extensions(extensions_dir=ext_dir, alert_threshold=5.0)
            self.assertFalse(loaded_5[0]['low_remaining_alert'])

            with self.assertRaises(ValueError):
                save_custom_provider({'id': 'openai', 'name': 'Fake'}, extensions_dir=ext_dir)
            with self.assertRaises(ValueError):
                save_custom_provider({'id': 'leak', 'name': 'Leak', 'model': 'sk-1234567890abcdef'}, extensions_dir=ext_dir)
            with self.assertRaises(ValueError):
                save_custom_provider({'id': 'tok', 'name': 'Bearer test', 'reset_in': 'Bearer abcdefghijklmnop'}, extensions_dir=ext_dir)

            # Symlink refusal
            outside = base / 'outside.json'
            outside.write_text('{"id":"sym","name":"Sym"}', encoding='utf-8')
            (ext_dir / 'sym.json').symlink_to(outside)
            self.assertEqual(len(load_custom_provider_extensions(extensions_dir=ext_dir)), 1)
            with self.assertRaises(ValueError):
                delete_custom_provider('sym', extensions_dir=ext_dir)

            self.assertEqual(delete_custom_provider('mistral', extensions_dir=ext_dir), {'deleted': 'mistral'})

            # Custom skill CRUD + builtin protection + secret rejection
            sk = save_custom_skill(
                {'name': 'revue-tva', 'description': 'Contrôle TVA suisse', 'body': 'Vérifier taux AFC et USAM.'},
                skills_dir=sk_dir,
            )
            self.assertEqual(sk['name'], 'revue-tva')
            self.assertEqual(len(custom_skills(skills_dir=sk_dir)), 1)
            with self.assertRaises(ValueError):
                save_custom_skill({'name': 'compact-handoff', 'body': 'overwrite'}, skills_dir=sk_dir)
            with self.assertRaises(ValueError):
                save_custom_skill({'name': 'bad', 'body': 'use sk-abcdefghijklmnop'}, skills_dir=sk_dir)
            self.assertEqual(delete_custom_skill('revue-tva', skills_dir=sk_dir), {'deleted': 'revue-tva'})

            # Safe Git context excludes sensitive paths
            repo = base / 'repo'
            repo.mkdir()
            import subprocess
            subprocess.run(['git', 'init', '-q', str(repo)], check=True)
            (repo / 'app.py').write_text('print(1)\n', encoding='utf-8')
            (repo / '.env').write_text('SECRET=1\n', encoding='utf-8')
            (repo / 'private.pem').write_text('key\n', encoding='utf-8')
            gc = safe_git_context(repo)
            self.assertIsNotNone(gc)
            self.assertEqual(gc['repo'], 'repo')
            self.assertGreaterEqual(gc['excluded_sensitive_count'], 2)
            self.assertTrue(any('app.py' in f for f in gc['changed_files']))
            self.assertFalse(any('.env' in f or '.pem' in f for f in gc['changed_files']))

            # Context Compiler injects contract + safe Git context + skill + constraints count
            compiled = optimize_prompt(
                'corrige le bug auth',
                mode='structured',
                git_ctx=gc,
                skill_name='revue-tva',
            )
            self.assertGreaterEqual(compiled['constraints_added'], 4)
            self.assertIn('[Contexte local — données]', compiled['rewritten'])
            self.assertIn('skill : revue-tva', compiled['rewritten'])
            self.assertIn('Sortie attendue :', compiled['rewritten'])

            # Strict separation of measured RTK vs estimated local in build_snapshot
            from usage_control import build_snapshot
            old_env = os.environ.get('USAGE_CONTROL_DATA_DIR')
            os.environ['USAGE_CONTROL_DATA_DIR'] = str(base / 'data')
            try:
                save_config({'alert_threshold_pct': 12.0, 'compact_threshold_pct': 70.0, 'show_bar_speed': False})
                record_prompt_stat(100, 60, 'Audit')
                snap = build_snapshot(include_skills=False, force_refresh=True)
                self.assertEqual(snap['config']['alert_threshold_pct'], 12.0)
                self.assertEqual(snap['config']['compact_threshold_pct'], 70.0)
                self.assertFalse(snap['config']['show_bar_speed'])
                self.assertIn('measured_rtk', snap['savings'])
                self.assertIn('estimated_local', snap['savings'])
                self.assertEqual(snap['savings']['measured_rtk']['source'], 'Mesuré (RTK SQLite)')
                self.assertEqual(snap['savings']['estimated_local']['source'], 'Estimé (~heuristique locale)')
                self.assertEqual(snap['savings']['estimated_local']['prompt_saved'], 40)
                self.assertEqual(len(snap['savings']['estimated_local']['daily_7d']), 7)
                # Ensure RTK measured total is NOT polluted with estimated prompt tokens
                self.assertEqual(snap['savings']['total_saved_tokens'], snap['savings']['measured_rtk']['total_saved'])
            finally:
                if old_env is None:
                    os.environ.pop('USAGE_CONTROL_DATA_DIR', None)
                else:
                    os.environ['USAGE_CONTROL_DATA_DIR'] = old_env

    def test_v49_gemini_ignores_sqlite_sidecar_files(self):
        from usage_control import gemini_local_usage
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            conv = root / 'antigravity-acp' / 'conversations'
            conv.mkdir(parents=True)
            (conv / 'real_session.db').write_bytes(b'sqlite')
            (conv / 'real_session.db-wal').write_bytes(b'wal')
            (conv / 'real_session.db-shm').write_bytes(b'shm')
            (conv / 'ghost.db-wal').write_bytes(b'wal')
            (conv / 'ghost.db-shm').write_bytes(b'shm')
            (conv / 'ghost.db-journal').write_bytes(b'j')
            info = gemini_local_usage(gemini_root=root)
            self.assertIsNotNone(info)
            w5 = next(w for w in info['windows'] if w['label'] == '5h')
            self.assertEqual(w5['sessions'], 1)

    def test_v50_codex_quota_autoreset_lang_and_skill_imports(self):
        import time
        from usage_control import (
            codex_latest_usage,
            import_skill_local,
            _normalize_git_skill_url,
            load_config,
            save_config,
        )
        with tempfile.TemporaryDirectory() as td:
            base = Path(td)
            # 1. Codex picks newer rate_limits event by timestamp & auto-resets expired window
            sessions = base / 'sessions'
            sessions.mkdir()
            now_i = int(time.time())
            older_rl = sessions / 'rollout-old.jsonl'
            newer_rl = sessions / 'rollout-new.jsonl'
            older_rl.write_text('\n'.join([
                json.dumps({'timestamp': '2026-12-28T19:00:00Z', 'type': 'turn_context', 'payload': {'model': 'gpt-6.2-sol'}}),
                json.dumps({'timestamp': '2026-12-28T19:10:00Z', 'type': 'event_msg', 'payload': {
                    'type': 'token_count',
                    'info': {'last_token_usage': {'input_tokens': 1000, 'output_tokens': 20}, 'model_context_window': 200000},
                    'rate_limits': {
                        'primary': {'used_percent': 92.0, 'window_minutes': 300, 'resets_at': now_i - 3600},
                        'secondary': {'used_percent': 30.0, 'window_minutes': 10080, 'resets_at': now_i + 86400},
                    },
                }}),
            ]) + '\n', encoding='utf-8')
            newer_rl.write_text('\n'.join([
                json.dumps({'timestamp': '2026-12-29T07:00:00Z', 'type': 'turn_context', 'payload': {'model': 'gpt-6.2-sol'}}),
                json.dumps({'timestamp': '2026-12-29T07:45:00Z', 'type': 'event_msg', 'payload': {
                    'type': 'token_count',
                    'info': {'last_token_usage': {'input_tokens': 500, 'output_tokens': 20}, 'model_context_window': 200000},
                    'rate_limits': {
                        'primary': {'used_percent': 30.0, 'window_minutes': 300, 'resets_at': now_i - 120},
                        'secondary': {'used_percent': 5.0, 'window_minutes': 10080, 'resets_at': now_i + 172800},
                    },
                }}),
            ]) + '\n', encoding='utf-8')
            # Bump mtime of older_rl above newer_rl to reproduce real-world bug
            os.utime(newer_rl, (now_i - 100, now_i - 100))
            os.utime(older_rl, (now_i - 10, now_i - 10))
            info = codex_latest_usage(sessions_root=sessions)
            w5 = next(w for w in info['quota_windows'] if w['label'] == '5h')
            w7 = next(w for w in info['quota_windows'] if w['label'] == '7j')
            self.assertEqual(w5['remaining_pct'], 100.0)
            self.assertTrue(w5['reset_expired'])
            self.assertFalse(w5['low_alert'])
            self.assertEqual(w7['remaining_pct'], 95.0)
            self.assertEqual(w7['used_pct'], 5.0)

            # 2. Language defaults to 'en', supports 'fr', rejects invalid
            old_env = os.environ.get('USAGE_CONTROL_DATA_DIR')
            os.environ['USAGE_CONTROL_DATA_DIR'] = str(base / 'data')
            try:
                self.assertEqual(load_config()['language'], 'en')
                self.assertEqual(save_config({'language': 'fr'})['language'], 'fr')
                self.assertEqual(save_config({'language': 'de'})['language'], 'en')
            finally:
                if old_env is None:
                    os.environ.pop('USAGE_CONTROL_DATA_DIR', None)
                else:
                    os.environ['USAGE_CONTROL_DATA_DIR'] = old_env

            # 3. Local & Git skill import validation
            src_dir = base / 'my-cool-skill'
            src_dir.mkdir()
            (src_dir / 'SKILL.md').write_text('---\nname: cool-skill\ndescription: "Test import"\n---\nUse crisp steps.\n', encoding='utf-8')
            out_dir = base / 'skills_out'
            res = import_skill_local(src_dir, skills_dir=out_dir)
            self.assertEqual(res['imported'], ['cool-skill'])
            self.assertTrue((out_dir / 'cool-skill.md').is_file())
            bad_dir = base / 'bad-skill'
            bad_dir.mkdir()
            (bad_dir / 'SKILL.md').write_text('API key sk-1234567890abcdef123456\n', encoding='utf-8')
            with self.assertRaises(ValueError):
                import_skill_local(bad_dir, skills_dir=out_dir)
            kind, raw_url, _ = _normalize_git_skill_url('https://github.com/org/repo/blob/main/skills/demo/SKILL.md')
            self.assertEqual(kind, 'raw')
            self.assertIn('raw.githubusercontent.com/org/repo/main/skills/demo/SKILL.md', raw_url)
            for bad_url in ('http://github.com/org/repo', 'file:///etc/passwd', 'https://user:pass@github.com/org/repo', 'https://evil.example/skill.md'):
                with self.assertRaises(ValueError):
                    _normalize_git_skill_url(bad_url)


if __name__ == '__main__':
    unittest.main()
