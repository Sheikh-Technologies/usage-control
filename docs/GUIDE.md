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

## 4. Guide d’optimisation des tokens (méthode en 4 réflexes)

### Réflexe 1 — Passez vos prompts longs dans **Master Prompt**
1. Tapez votre demande naturellement (même longue ou brouillonne).
2. Observez instantanément le gain : **`Brut X tok → Optimisé Y tok (-Z % économisés)`**.
3. Choisissez :
   - **`Optimiser & Envoyer (⌘↩)`** : retire bruit + anti-patterns, structure proprement et ajoute un critère de vérification concis si utile.
   - **`Compacter max`** : réduction maximale en tokens sans rien ajouter (idéal en fin de session ou sur un quota serré).
   - **`Copier`** : copie le résultat sans l’envoyer.

Voir [`docs/master-prompt-playbook.md`](./master-prompt-playbook.md) pour les 5 principes détaillés (Anthropic, OpenAI, Karpathy).

### Réflexe 2 — Compactez avant la saturation du contexte
Dès qu’une session dépasse **75 % de sa fenêtre de contexte**, la qualité des réponses baisse (*context rot*) et chaque nouveau tour coûte plus cher. Le bouton **`Compacter`** prépare `/compact` dans un champ vide. Codex et OpenBot peuvent recevoir la commande directement. Dans T3 Code, vérifiez que le fournisseur la prend en charge avant de valider. Si le champ est occupé ou inaccessible, la commande reste dans le presse-papiers. Le compactage de la conversation dépend de l’application cible.

### Réflexe 3 — Préparez le Handoff sous 10 %
Quand votre fournisseur actif descend sous **10 %**, cliquez sur **`Handoff`** : Usage-control prépare un prompt structuré en 3 points (état vérifié, changements/preuves, prochaine action exacte) pour basculer sans perte vers un autre modèle.

### Réflexe 4 — Activez les accélérateurs optionnels selon votre profil
Dans l’onglet **Économies**, si vous utilisez des agents en ligne de commande (Claude Code, Codex, OpenCode) :
- **RTK** réduit généralement de 30 % à 80 % le volume des sorties shell (`git`, `rg`, tests) envoyées au modèle.
- **Graphify** et **Repomix** évitent de faire lire des dizaines de fichiers entiers au modèle.
- Chaque accélérateur non installé propose un bouton **`Installer`** qui copie sa commande officielle dans le presse-papiers.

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
