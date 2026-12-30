# Guide complet — Usage-control (Sheikh Technologies)

Ce guide explique pas à pas comment installer **Usage-control**, comprendre chaque élément de son interface **Liquid Glass**, et tirer le maximum d’économies de tokens au quotidien.

---

## 1. Installation et premier lancement

### Compilation locale autonome
```bash
git clone https://github.com/Sheikh-Technologies/usage-control.git
cd usage-control
./install.sh
open bubble/UsageControlBubble.app
```

### Ce qui se passe au premier lancement
- Une icône discrète **`UC`** apparaît dans la barre de menus macOS (en haut à droite).
- Une barre flottante compacte en **Liquid Glass** apparaît au-dessus de votre application cible (par défaut `OpenBot`, modifiable en 1 clic).
- Un dossier local sécurisé est créé automatiquement : `~/Library/Application Support/UsageControl/` (permissions `0700`, fichiers `config.json` et `metrics.sqlite` en `0600`).

### Autorisation Accessibilité (optionnelle)
- **Sans autorisation** : toutes les fonctions marchent (quotas, Master Prompt, compteur d’économies, copie en 1 clic `⌘V`).
- **Avec autorisation** (*Réglages Système → Confidentialité et sécurité → Accessibilité → Usage-control*) : la barre suit automatiquement le champ de texte actif et **`Optimiser & Envoyer (⌘↩)`** colle le prompt dans un champ vide et tente l’envoi après vérification du texte. En cas de doute, le brouillon est conservé. Les tokens sont estimés localement.

---

## 2. Comprendre la barre flottante (mode compact)

```text
[ ● Gemini · Actif ▾ ]  [ 1 bas ]  |  3.80M tok économisés (-35 %)  |  [ OpenBot ▾ ]  [ ≡ ]
```

| Zone | Rôle | Action au clic |
| :--- | :--- | :--- |
| **Fournisseur actif** (`● Gemini · Actif ▾`) | Affiche le fournisseur IA en cours d’utilisation. Pastille verte (OK), ambre (`≤ 25 %` ou contexte `≥ 75 %`), rouge (`≤ 10 %`). | Choisir manuellement un fournisseur ou revenir en **Automatique**. |
| **Actions rapides** | Codex, T3 Code et OpenBot proposent « Compacter » à tout moment. Une alerte signale un contexte chargé. « Handoff » apparaît si le quota actif descend à 10 % ou moins. |
| **Compteur d’économies** (`X tok économisés`) | Cumule uniquement les économies **réellement mesurées** (Master Prompt + RTK si installé). | Ouvre l’onglet **Économies**. |
| **App d’ancrage** (`OpenBot ▾`) | Indique sur quelle fenêtre la barre se positionne. | Changer d’app (`Cursor`, `Claude`, `Codex`, `Terminal`, `App active`…) ou **Épingler partout**. |
| **Ouverture cockpit** (`≡`) | Déplie ou replie les 3 (ou 4) onglets du cockpit. | Ouvre / ferme le tiroir. |

> **Déplacement libre :** faites glisser la barre où vous voulez sur l’écran ; la position est mémorisée par application. Vous pouvez la recentrer à tout moment depuis le menu `UC` → *Recentrer la position*.

---

## 3. Apparence Liquid Glass (Auto / Clair / Sombre)

Usage-control est conçu pour rester parfaitement lisible sur **tous les thèmes** (fenêtres blanches, grises, sombres ou colorées) :
- **`Auto` (par défaut)** : suit instantanément le mode Clair ou Sombre de macOS avec flou optique translucide (`NSVisualEffectView`), reflet spéculaire supérieur et contraste élevé adaptatif.
- **`Clair`** : verre givré clair avec typographie foncée haute lisibilité.
- **`Sombre`** : verre fumé sombre avec typographie claire.

Vous pouvez basculer en 1 clic via le bouton **`Auto / Clair / Sombre`** dans l’en-tête du cockpit ou depuis le menu `UC`.

---

## 4. Guide d’optimisation des tokens (v4.5.0)

> **Prompt Master :** le dépôt externe `prompt-master` est retiré. Le **Master Prompt intégré** de Usage-control le remplace avec 3 modes locaux (0 coût IA) et un compacteur de session.

### Réflexe 1 — 3 modes dans **Master Prompt**
1. Tapez votre demande naturellement (même courte ou brouillonne).
2. Choisissez :
   - **`Compact`** : retire bruit, doublons et anti-patterns sans jamais gonfler la taille du prompt.
   - **`Structuré`** : transforme même une demande courte en brief prêt à l’emploi (**Objectif / Contraintes / Preuve**).
   - **`Caveman`** : compression maximale pour les quotas serrés.
3. Bouton **`Compacter`** : extrait un résumé compact de notes/conversation collées (préserve code, chemins, chiffres et erreurs).

### Réflexe 2 — GPU, vitesse par token (`tok/s`) & skills portables
- **GPU** : utilisation et VRAM lues localement sans droits root (`macOS IOAccelerator`, `nvidia-smi` si présent, `N/D` sinon).
- **Vitesse (`tok/s`)** : calculée depuis les horodatages locaux réels de Codex, Claude Code et OpenCode (`N/D` si non exposé).
- **Skills intégrés (6)** : livrés avec Usage-control (`compact-handoff`, `prompt-structurer`, `bug-fix-minimal`, `code-review-strict`, `ui-polish-clean`, `token-budget-mode`) — utilisables en 1 clic (**Insérer / Copier**) même si vous n’avez aucun skill personnel installé.

### Réflexe 3 — Compacter avant la saturation du contexte
Dès qu’une session dépasse **75 %**, le bouton **`Compacter`** prépare `/compact`. Si le champ Electron ne révèle pas son texte via Accessibilité, Usage-control colle `/compact` sans valider automatiquement pour ne jamais écraser un brouillon.

### Réflexe 4 — Préparer le Handoff sous 10 % et vérifier les 4 outils par client
L’onglet **Économies** vérifie **RTK, Code Mode, Graphify et Repomix** sur chaque client (**Codex**, **T3 / OpenCode**, **Claude Code**, **OpenBot / Gemini**) avec test réel de réécriture des hooks RTK.

---

## 5. Données locales et désinstallation propre

- **Emplacement des données :** `~/Library/Application Support/UsageControl/`
  - `config.json` : fournisseur épinglé, seuils et préférences.
  - `metrics.sqlite` : relevés agrégés et compteurs anonymes Master Prompt (`tokens_before`, `tokens_after`, `saved_tokens`, `intent`).
- **Désinstallation complète :**
  ```bash
  pkill -f UsageControlBubble || true
  rm -rf /Applications/Usage-control.app
  rm -rf "$HOME/Library/Application Support/UsageControl"
  ```

---

**Sheikh Technologies** · Licence **Apache 2.0**
