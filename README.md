<p align="center">
  <img src="./assets/app-icon.svg" alt="Sheikh Technologies — Usage-control" width="96" height="96" />
</p>

<h1 align="center">Usage-control</h1>

<p align="center">
  <strong>by Sheikh Technologies</strong><br />
  Cockpit macOS natif (Liquid Glass adaptatif), 100 % local et open-source pour suivre vos quotas IA en temps réel, économiser des tokens et améliorer vos prompts.
</p>

<p align="center">
  <a href="./LICENSE"><img src="https://img.shields.io/badge/License-Apache_2.0-blue.svg" alt="License: Apache 2.0" /></a>
  <img src="https://img.shields.io/badge/Platform-macOS_14%2B-black.svg" alt="Platform: macOS 14+" />
  <img src="https://img.shields.io/badge/Privacy-100%25_Local_%C2%B7_0_Telemetry-2ea44f.svg" alt="100% Local" />
</p>

---

## Nouveautés v5.0.0

- **Anglais par défaut + sélecteur de langue** (`English | Français`) directement dans **Settings** (`config.language = "en"` par défaut).
- **Quotas OpenAI auto-actualisés** : tri par horodatage d’événement réel sur les 15 sessions récentes et **auto-reset automatique** des fenêtres expirées (`resets_at <= now` → `100 %` restant, alerte levée).
- **Onglet Savings lisible en 1 coup d’œil** : économie du jour (**`-X tok (-Y% saved)`** sans vs avec RTK), séparation claire **Mesuré (RTK)** vs **Estimé (`~`)**, courbe **7 jours en `%`** et rappel du quota hebdo fournisseur.
- **Onglet Skills modernisé + import Local & Git sécurisé** : recherche, filtres (`All / Active / Built-in / Custom / Local`), import natif macOS (`.md` ou dossier `SKILL.md`) et import Git HTTPS restreint (`github.com` / `gitlab.com` / `raw.githubusercontent.com`, `core.hooksPath=/dev/null`, `protocol.file.allow=never`, anti-secret, `0600`).
- **Context Compiler hors ligne** (12 intentions, métadonnées Git locales sûres avec exclusion stricte des secrets), **panneau Settings** (seuils, skills perso, fournisseurs perso déclaratifs sans shell ni clé API), **UI monochrome épurée**, comptage Gemini corrigé (sidecars SQLite ignorés) et **ancrage multi-écrans / Spaces macOS**.

---

## Pourquoi Usage-control est utile ?

Lorsque vous travaillez au quotidien avec des assistants IA (OpenAI Codex, Claude Code, Google Gemini, OpenCode, Cursor, OpenBot, Terminal…), trois problèmes reviennent constamment :

1. **Quotas opaques et coupures brutales** : vous découvrez que votre fenêtre `5h` ou `7j` est épuisée au milieu d’une tâche critique, sans avoir préparé de passation (*handoff*).
2. **Gaspillage de tokens et « context rot »** : les prompts bruts chargés de formules inutiles, de répétitions ou de vieux réflexes de 2023 (*« tu es un expert mondial, pense étape par étape… »*) consomment des tokens pour rien et dégradent la qualité des modèles récents.
3. **Visibilité fragmentée** : les économies réalisées par vos outils locaux (RTK, Master Prompt, etc.) ne sont pas visibles au moment où vous rédigez.

**Usage-control résout ces trois points dans une barre flottante discrète en Liquid Glass** qui s’adapte automatiquement au thème de votre Mac (**Auto**, **Clair** ou **Sombre**) et s’ancre au-dessus de l’application de votre choix.

---

## Ce qui fonctionne immédiatement (zéro prérequis)

Contrairement aux outils réservés aux configurations complexes, **Usage-control fonctionne dès la première minute sur n’importe quel Mac**, même sans RTK ni outil tiers :

| Module | Fonctionnement dès l’installation |
| :--- | :--- |
| **Interface Liquid Glass adaptative** | S’adapte automatiquement au mode Clair ou Sombre de macOS (avec bascule manuelle `Auto / Clair / Sombre`), lisible sur tous les fonds et thèmes. |
| **Fournisseur actif & quotas restants** | Détecte automatiquement le fournisseur IA utilisé en ce moment (Codex, Claude, Gemini, OpenCode) ou laisse choisir en 1 clic. Affiche l’alerte rouge `Handoff` **uniquement** si le fournisseur actif passe sous `10 %`, et `Compacter` dès `75 %` de contexte. |
| **Master Prompt (avant / après en %)** | Nettoie et structure vos prompts bruts en direct selon le socle permanent d’ingénierie de contexte (Anthropic, OpenAI, Karpathy), avec compteur réel **`Brut X tok → Optimisé Y tok (-Z % économisés)`**. |
| **Persistance locale sécurisée** | Enregistre vos préférences et compteurs agrégés dans `~/Library/Application Support/UsageControl/` (`config.json` + `metrics.sqlite`, permissions `0700`/`0600`). **Aucun texte de prompt, aucune réponse ni aucun secret n’est jamais écrit sur disque.** |
| **Accélérateurs optionnels** | Si vous utilisez **RTK**, **Code Mode**, **Repomix** ou **Graphify**, ils sont détectés automatiquement et leurs **économies réelles mesurées** s’ajoutent au compteur. S’ils ne sont pas installés, aucun message d’erreur : juste une commande d’installation optionnelle. |

---

## Installation instantanée (macOS & Windows — zéro compilation)

### macOS (Apple Silicon & Intel, macOS 14+)
1. Téléchargez **`UsageControl-v5.0.0-macos.dmg`** depuis les [GitHub Releases](https://github.com/Sheikh-Technologies/usage-control/releases/latest).
2. Ouvrez le `.dmg` et glissez **`Usage-control.app`** dans le dossier **Applications**.
3. Ouvrez **Usage-control** *(au premier lancement sans certificat Apple payant : clic droit → **Ouvrir** une seule fois)*.
4. **Vos abonnements IA sont détectés automatiquement** (OpenAI Codex, Claude Code, Google Gemini / Antigravity, OpenCode, Cursor, OpenBot, Copilot, Windsurf…) — zéro clé API, zéro mot de passe à saisir.
5. Depuis l'icône **S** dans la barre de menus, cochez **« Démarrer avec le Mac »** en 1 clic et autorisez **Accessibilité** pour greffer la barre au-dessus de la zone de texte.

### Windows 10 / 11
Prérequis : **Python 3** ([python.org](https://www.python.org/downloads/)).
1. Téléchargez **`UsageControl-v5.0.0-windows.zip`** depuis les [GitHub Releases](https://github.com/Sheikh-Technologies/usage-control/releases/latest) et décompressez-le.
2. Lancez **`Usage-control.cmd`** (double-clic → ouvre le cockpit en fenêtre dédiée Edge/Chrome), **ou** exécutez `powershell -ExecutionPolicy Bypass -File .\install-windows.ps1 -Autostart` pour créer le raccourci Bureau et le démarrage automatique.
3. Vos outils IA locaux (`%USERPROFILE%\.codex`, `.claude`, `.gemini`, `%APPDATA%\Cursor`, etc.) sont détectés automatiquement.

---

## Installation développeur (depuis les sources)

Prérequis : **macOS 14+** (recommandé macOS 15+), **Xcode Command Line Tools** (`swiftc`) et **Python 3** (inclus sur macOS).

```bash
git clone https://github.com/Sheikh-Technologies/usage-control.git
cd usage-control
./install.sh --autostart
```

Pour l’installer durablement dans `/Applications` :

```bash
cp -R bubble/UsageControlBubble.app /Applications/Usage-control.app
open /Applications/Usage-control.app
```

> **100 % autonome :** `install.sh` compile le binaire natif SwiftUI et embarque `usage_control.py` directement dans `UsageControlBubble.app/Contents/Resources/`. Aucune dépendance externe (`npm`, `pip` ou serveur distant) n’est requise.

---

## Comment l’utiliser au quotidien

1. **Choisissez votre app d’ancrage** : cliquez sur le sélecteur d’app à droite de la barre (ex. `OpenBot`, `Cursor`, `Claude`, `Codex`, `Terminal`, `Warp`, `App active`) ou activez **Épingler partout** pour garder la barre visible sur toutes vos fenêtres.
2. **Suivez votre fournisseur actif** : la pastille à gauche indique votre modèle en cours. Cliquez dessus pour basculer manuellement de fournisseur ou revenir en mode **Automatique**.
3. **Optimisez vos prompts avant envoi** : ouvrez le cockpit (`slider` à droite ou menu `UC` dans la barre des menus macOS), écrivez votre demande brute dans **Master Prompt**, observez le gain en tokens (`-X % économisés`), puis appuyez sur **`⌘↩` (Optimiser & Envoyer)** ou **Copier**.
4. **Adaptez l’apparence Liquid Glass** : cliquez sur le bouton **`Auto / Clair / Sombre`** en haut du cockpit (ou dans la barre de menus `UC`) pour suivre votre système ou forcer un contraste précis.
5. **Anticipez les coupures** : si le fournisseur actif passe sous `10 %` restant, cliquez sur **Handoff** pour générer un prompt de passation prêt à coller sur un autre modèle.

Pour le manuel détaillé (calibration, raccourcis, autorisation Accessibilité, dépannage), consultez le **[Guide complet (`docs/GUIDE.md`)](./docs/GUIDE.md)**.

---

## Comment optimiser encore plus vos tokens

Usage-control combine deux niveaux d’optimisation cumulatifs :

### 1. Optimisation immédiate par le Master Prompt
Le moteur local applique 5 règles issues de la littérature d’ingénierie de contexte moderne (détaillées dans [`docs/master-prompt-playbook.md`](./docs/master-prompt-playbook.md)) :
- **Retrait des anti-patterns hérités** (*« tu es un expert mondial… »*, *« pense étape par étape… »*) qui rallongent les prompts et gênent les modèles de raisonnement modernes.
- **Suppression du bruit conversationnel** et des doublons (*Attention Budget / Context Rot*).
- **Calibrage du ton** (retrait des MAJUSCULES agressives, conservation des acronymes techniques).
- **Structuration proportionnée** (*Goldilocks Zone*) sans jamais gonfler un prompt simple.
- **Critère de vérification concis** ajouté uniquement quand il manque sur une tâche technique, pour éviter les allers-retours coûteux.

### 2. Accélérateurs locaux optionnels (onglet Économies)
- **RTK** (*Rust Token Killer*) : filtre les sorties terminal verbeuses (`git`, `rg`, tests, logs) avant qu’elles n’entrent dans le contexte de l’agent. Mesuré en direct depuis `history.db`.
- **Code Mode** : regroupe plusieurs appels d’outils dans une seule exécution pour éviter les allers-retours inutiles.
- **Graphify (AST)** : cartographie la structure d’un dépôt localement sans consommer de tokens LLM.
- **Repomix (`--compress`)** : produit une vue condensée de l’architecture d’un projet.

> **Règle d’honnêteté :** aucun pourcentage fictif n’est affiché. Seules les économies réellement mesurées sur votre machine (RTK `history.db` + statistiques locales Master Prompt) sont comptabilisées.

---

## Architecture, Benchmarks & Distribution

### Benchmarks reproductibles (`bench/`)
Exécuté hors ligne sur 30 prompts réalistes (`python3 bench/run_bench.py`, 0 réseau, 0 coût) — rapport complet dans [`bench/RESULTS.md`](./bench/RESULTS.md) :
- **-63,2 % de bruit pur** (*-46,9 % net*) sur les prompts bruités / anti-patterns 2023.
- **-35,6 % de bruit global** (*-10,1 % net* après structuration et ajout des critères de vérification).
- **6/6 zéro gonflement** sur les prompts déjà propres.
- **Latence locale :** P50 **`0,13 ms`** · P95 **`0,24 ms`**.

### Détection multi-outils & extensions locales (`providers.d/`)
- **4 sources principales détaillées :** OpenAI Codex, Anthropic Claude Code, OpenCode Go, Google Gemini.
- **8 outils supplémentaires auto-détectés en local** *(0 secret lu)* : Cursor, Windsurf, GitHub Copilot, Antigravity (AGY), T3 Code, OpenBot, Aider, OpenRouter (présence variable d’environnement).
- **Extensions déclaratives JSON :** déposez un fichier `*.json` dans `<data_dir>/providers.d/` (`~/Library/Application Support/UsageControl/providers.d/` sur macOS, `%APPDATA%\UsageControl\providers.d\` sur Windows, `~/.local/share/usagecontrol/providers.d/` sur Linux) pour suivre n’importe quel fournisseur sans exécution de code arbitraire.

### Packaging `.dmg` & Homebrew Cask

```bash
# Construire le .dmg macOS + empreinte SHA-256
./scripts/package-release.sh 5.0.0
```

La formule Homebrew Cask prête à l’emploi se trouve dans [`Casks/usage-control.rb`](./Casks/usage-control.rb).

```text
usage-control/
├── bubble/
│   └── UsageControlBubble.swift   # Interface macOS SwiftUI Liquid Glass adaptative
├── usage_control.py               # Moteur multi-OS local-first (détection, quotas, SQLite, Master Prompt)
├── bench/
│   ├── run_bench.py               # Benchmark reproductible Master Prompt (30 cas, 0 réseau)
│   └── RESULTS.md                 # Résultats mesurés et reproductibles
├── Casks/
│   └── usage-control.rb           # Formule Homebrew Cask (macOS 14+)
├── scripts/
│   └── package-release.sh         # Générateur .dmg + SHA-256
├── test_usage.py                  # Suite de tests unitaires (25 tests, 0 réseau)
├── install.sh                     # Compilateur & packager autonome (.app)
├── docs/
│   ├── GUIDE.md                   # Guide d'utilisation et d'optimisation complet
│   └── master-prompt-playbook.md  # Socle permanent d'ingénierie de contexte
├── SECURITY.md                    # Politique sécurité & vie privée (local-first)
├── CONTRIBUTING.md                # Règles de contribution
└── LICENSE                        # Apache License 2.0 (Sheikh Technologies)
```

Exécuter les tests unitaires hors ligne :

```bash
python3 -B -m unittest -v test_usage.py
```

Tester le moteur en ligne de commande :

```bash
python3 usage_control.py --json
```

---

## Confidentialité & Sécurité

- **100 % local par défaut** : aucun appel réseau en arrière-plan, aucun compte requis, aucune télémétrie (l’import de skill via URL Git HTTPS est strictement déclenché à la demande de l’utilisateur).
- **Métadonnées uniquement** : seuls les noms de modèles, compteurs de tokens, fenêtres de quota et statistiques numériques anonymes sont lus ou enregistrés.
- **Zéro prompt stocké** : le texte de vos prompts n’est jamais écrit dans `metrics.sqlite` ni dans `config.json`.
- Voir [`SECURITY.md`](./SECURITY.md) pour la politique complète.

---

## Licence & Signature

Distribué sous **Apache License 2.0** — Copyright © 2026 **Sheikh Technologies**.
Voir [`LICENSE`](./LICENSE) pour le texte intégral.
