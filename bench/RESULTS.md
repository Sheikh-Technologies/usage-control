# Usage-control v4.2.0 — Master Prompt Benchmark Results

> Mesures reproductibles générées 100 % hors ligne par `python3 bench/run_bench.py` (30 prompts réalistes répartis en 4 groupes, 0 appel réseau, 0 coût LLM).

---

## Résultats mesurés (2026-12-27)

| Groupe | Cas | Tokens bruts | Compacté (bruit retiré) | Optimisé final | Réduction bruit pur | Réduction nette | Règles / prompt |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Bruités / anti-patterns 2023** | 10 | 435 | 160 | 231 | **-63,2 %** | **-46,9 %** | 2,70 |
| **Multi-lignes & doublons** | 8 | 284 | 229 | 326 | **-19,4 %** | +14,8 % *(délimiteurs + vérif)* | 2,62 |
| **MAJUSCULES agressives** | 6 | 114 | 114 | 182 | 0,0 % *(ton calibré)* | +59,6 % *(critère vérif ajouté)* | 1,83 |
| **Groupe témoin (déjà propres)** | 6 | 95 | 95 | 95 | **0,0 %** | **0,0 % (6/6 zéro gonflement)** | 1,00 |
| **Total global** | **30** | **928** | **598** | **834** | **-35,6 %** | **-10,1 %** | **2,17** |

### Performance & Sécurité
- **Latence locale médiane (P50) :** **`132,4 µs`** *(0,13 ms)*
- **Latence locale P95 :** **`242,9 µs`** *(0,24 ms)*
- **Zéro gonflement sur prompts déjà propres :** **`6 / 6`**
- **Appels réseau / coûts API :** **`0`** *(100 % déterministe en local)*

---

## Comment reproduire

```bash
python3 bench/run_bench.py
python3 -B -m unittest test_usage.py
```
