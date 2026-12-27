#!/usr/bin/env python3
"""Reproducible offline benchmark for Usage-control Master Prompt Engine (30 realistic cases)."""
import json
import statistics
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from usage_control import optimize_prompt  # noqa: E402

CASES = [
    # 1. Noisy / legacy anti-pattern prompts (10 cases)
    ("noisy_01", "noisy", "Bonjour ! Tu es un expert mondial en Python et en performance, pense étape par étape et s'il te plaît j'aimerais vraiment que tu puisses corriger le bug dans auth.py qui renvoie 500 quand le token expire, merci d'avance !"),
    ("noisy_02", "noisy", "Salut, agis comme un architecte logiciel senior, sois extrêmement précis et rigoureux, en fait je voudrais que tu puisses proposer un plan de migration SQLite vers Postgres si possible merci beaucoup."),
    ("noisy_03", "noisy", "Hello! Act as an expert UX designer, think step by step, can you please FIX THE BUTTON CONTRAST in the dark mode navbar, thanks in advance!"),
    ("noisy_04", "noisy", "Bonsoir, tu es un expert en sécurité, ne fais aucune erreur, est-ce que tu pourrais vraiment auditer le fichier server.ts pour vérifier les injections SQL s'il te plaît ?"),
    ("noisy_05", "noisy", "Coucou, prends une grande inspiration et s'il vous plaît j'aimerais bien que tu crées un script de sauvegarde automatique en bash, tout simplement, merci d'avance."),
    ("noisy_06", "noisy", "Bonjour, tu es un expert mondial en SwiftUI, pense étape par étape et du coup pourrais-tu CORRIGER LA BARRE QUI REMONTE quand on clique ailleurs ? Merci beaucoup !"),
    ("noisy_07", "noisy", "Hi, take a deep breath, I would really like you to please refactor the cache module to avoid memory leaks, thank you very much."),
    ("noisy_08", "noisy", "Salut, agis comme un spécialiste DevOps, au final j'aimerais que tu puisses ajouter un workflow GitHub Actions pour lancer les tests unitaires, n'hésite pas à vérifier, stp."),
    ("noisy_09", "noisy", "Bonjour, tu es un expert en comptabilité suisse, réfléchis étape par étape, je voudrais que tu vérifies le taux TVA 2026 dans tva.ts, absolument sans erreur, svp."),
    ("noisy_10", "noisy", "Hey, act as a world-class TypeScript expert, could you please optimize the JSON parser in parser.ts, thanks in advance!"),

    # 2. Duplicated / messy multi-line prompts (8 cases)
    ("multi_01", "multiline", "Bonjour, j'aimerais vraiment que tu corriges le login\nLe bouton reste gris\nLe bouton reste gris\nAjoute un test unitaire\nMerci d'avance"),
    ("multi_02", "multiline", "URGENT CORRIGER L'EXPORT PDF\nLes montants sont tronqués\nLes montants sont tronqués\nVérifier le contraste en mode sombre\nS'il te plaît"),
    ("multi_03", "multiline", "Tu es un expert en UI\nAméliore la lisibilité de la carte quota\nRetire les icônes génériques\nRetire les icônes génériques\nGarde le Liquid Glass clair et sombre"),
    ("multi_04", "multiline", "Audit sécurité du dépôt usage-control\nVérifier qu'aucun secret n'est présent\nVérifier les permissions 0600 et 0700\nVérifier les permissions 0600 et 0700"),
    ("multi_05", "multiline", "Plan d'architecture multi-OS\nSéparer les chemins macOS Windows Linux\nAjouter un dossier d'extensions JSON\nGarder 0 appel réseau"),
    ("multi_06", "multiline", "Prépare le handoff de fin de session\nRésumé des commits poussés\nListe des tests exécutés\nProchaine action exacte"),
    ("multi_07", "multiline", "Crée un benchmark reproductible\nMesurer tokens avant et après\nMesurer la latence P50 et P95\nMesurer la latence P50 et P95"),
    ("multi_08", "multiline", "Corriger le crash au démarrage\nReproduire avec USAGE_CONTROL_DATA_DIR vide\nAjouter un test de non-régression\nDiff minimal uniquement"),

    # 3. ALL-CAPS / emotional shouting prompts (6 cases)
    ("caps_01", "caps", "CORRIGE IMMÉDIATEMENT LE BUG DANS API.TS QUI PLANTE EN PRODUCTION !"),
    ("caps_02", "caps", "JE VEUX UNE INTERFACE PROPRE ET LISIBLE EN MODE SOMBRE SANS ÉTOILES GÉNÉRIQUES"),
    ("caps_03", "caps", "VÉRIFIE LA SÉCURITÉ DU TOKEN JWT ET DES ROUTES API AVANT LE DÉPLOIEMENT"),
    ("caps_04", "caps", "AJOUTE LA DÉTECTION AUTOMATIQUE DE CURSOR ET COPILOT DANS USAGE_CONTROL.PY"),
    ("caps_05", "caps", "PREPARE LE HANDOFF COMPLET POUR REPRENDRE SUR UN AUTRE FOURNISSEUR"),
    ("caps_06", "caps", "NE TOUCHE PAS AUX AUTRES FICHIERS, CORRIGE SEULEMENT LE CALCUL TVA"),

    # 4. Already clean & concise prompts — zero-bloat control group (6 cases)
    ("clean_01", "clean", "Explique la différence entre Brier score et ECE."),
    ("clean_02", "clean", "Corrige le calcul de remise dans pricing.ts et lance les tests unitaires."),
    ("clean_03", "clean", "Liste les ports ouverts sur localhost."),
    ("clean_04", "clean", "Résume les changements du dernier commit en 3 points."),
    ("clean_05", "clean", "Vérifie le contraste WCAG AA du bouton primaire avec capture avant/après."),
    ("clean_06", "clean", "Audit statique de auth.ts : séparer faits vérifiés et hypothèses."),
]


def run_benchmark():
    results = []
    latencies_us = []
    for case_id, group, raw in CASES:
        t0 = time.perf_counter()
        res = optimize_prompt(raw)
        dt_us = (time.perf_counter() - t0) * 1_000_000.0
        latencies_us.append(dt_us)
        results.append({
            'id': case_id,
            'group': group,
            'intent': res['intent'],
            'tokens_before': res['tokens_before'],
            'compact_tokens': res['compact_tokens'],
            'tokens_after': res['tokens_after'],
            'compact_saved_pct': res['compact_saved_pct'],
            'net_saved_pct': res['saved_pct'],
            'rules': res['applied_rules'],
            'latency_us': round(dt_us, 1),
        })

    def summarize(subset):
        tb = sum(r['tokens_before'] for r in subset)
        tc = sum(r['compact_tokens'] for r in subset)
        ta = sum(r['tokens_after'] for r in subset)
        return {
            'cases': len(subset),
            'tokens_before': tb,
            'compact_tokens': tc,
            'tokens_after': ta,
            'compact_reduction_pct': round(((tb - tc) / tb) * 100.0, 1) if tb else 0.0,
            'net_reduction_pct': round(((tb - ta) / tb) * 100.0, 1) if tb else 0.0,
            'avg_rules': round(sum(len(r['rules']) for r in subset) / len(subset), 2) if subset else 0.0,
        }

    lat_sorted = sorted(latencies_us)
    p50 = round(statistics.median(lat_sorted), 1)
    p95 = round(lat_sorted[min(len(lat_sorted) - 1, int(len(lat_sorted) * 0.95))], 1)

    clean_group = [r for r in results if r['group'] == 'clean']
    zero_bloat_clean = sum(1 for r in clean_group if r['tokens_after'] <= r['tokens_before'])

    summary = {
        'benchmark': 'usage-control.master-prompt.v1',
        'total_cases': len(results),
        'overall': summarize(results),
        'by_group': {
            g: summarize([r for r in results if r['group'] == g])
            for g in ('noisy', 'multiline', 'caps', 'clean')
        },
        'clean_zero_bloat': f'{zero_bloat_clean}/{len(clean_group)}',
        'latency_us': {'p50': p50, 'p95': p95},
        'cases': results,
    }
    return summary


if __name__ == '__main__':
    report = run_benchmark()
    print(json.dumps(report, ensure_ascii=False, indent=2))
