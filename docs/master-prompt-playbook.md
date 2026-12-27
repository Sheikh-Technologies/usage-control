# Master Prompt Playbook — Socle permanent d’ingénierie de contexte

Ce document fixe le socle permanent appliqué par le moteur **Master Prompt** de **Usage-control**. Il synthétise les principes publiés et vérifiés de l’ingénierie de contexte moderne (Anthropic *Effective Context Engineering for AI Agents* & *Prompt Caching*, OpenAI *Reasoning Models Prompting Guide*, Andrej Karpathy & Tobi Lütke *Context Engineering : LLM = CPU, Contexte = RAM*).

---

## Les 5 piliers permanents

### 1. Budget d’attention et anti-bruit (*Attention Budget & Context Rot*)
- **Source :** Anthropic (*Effective Context Engineering*), Andrej Karpathy.
- **Principe :** la fenêtre de contexte n’est pas un espace illimité mais de la RAM coûteuse. Chaque mot inutile, répétition ou formule de politesse dilue l’attention du modèle (*context rot*).
- **Règle appliquée par le Master Prompt :**
  - Supprimer systématiquement le remplissage conversationnel (*« bonjour », « s’il te plaît », « j’aimerais vraiment que tu puisses », « n’hésite pas à », « merci d’avance »*).
  - Dédupliquer les phrases/lignes répétées et compacter les espaces.
  - Mesurer et afficher honnêtement le delta réel **Avant (brut) → Après (optimisé)** en tokens et en **% économisé**.

### 2. La « bonne altitude » (*Goldilocks Zone*)
- **Source :** Anthropic (*System Prompt Altitude*), OpenAI (*Prompting Guide*).
- **Principe :** trop vague = le modèle devine mal ; trop verbeux ou micro-géré = le modèle perd en raisonnement et gaspille des tokens. La zone optimale pour une tâche ciblée tient en instructions courtes, directes et sans MAJUSCULES agressives.
- **Règle appliquée par le Master Prompt :**
  - Ne jamais gonfler un prompt court avec des pavés de règles génériques.
  - Conserver un ton direct, impératif et mesuré.
  - Adapter la structure à la complexité réelle du texte brut (compact sur 1 phrase, structuré uniquement si multi-exigences).

### 3. Adapté aux modèles de raisonnement modernes (zéro anti-pattern hérité)
- **Source :** OpenAI (*Reasoning Models Prompting Guide*).
- **Principe :** les modèles récents intègrent leur propre raisonnement interne. Les anciens tics de 2023 (*« Tu es un expert mondial… », « Pense étape par étape… », « Prends une grande inspiration… »*) consomment des tokens pour rien et dégradent souvent la qualité.
- **Règle appliquée par le Master Prompt :**
  - Détecter et retirer automatiquement les formules héritées contre-productives (`pense étape par étape`, `think step by step`, `tu es un expert`, `agis comme un`, `sois extrêmement précis`).

### 4. Délimiteurs propres et pointeurs (*Pointers over Payloads*)
- **Source :** Anthropic (*Token-Efficient Tools & Structured Sections*), OpenAI (*Clear Delimiters*).
- **Principe :** séparer clairement l’objectif, le contexte et les contraintes évite les confusions ; privilégier des chemins de fichiers ou extraits ciblés évite de saturer la mémoire.
- **Règle appliquée par le Master Prompt :**
  - Sur les demandes structurées, organiser proprement (`Objectif`, `Contraintes`, `Vérification`) sans balisage lourd inutile.
  - Signaler si un texte brut dépasse le seuil de bruit élevé et proposer le mode **Compacter max** pour un gain maximal de tokens.

### 5. Structure stable et preuve vérifiable (*Cache-Friendly & Verifiable*)
- **Source :** Anthropic (*Prompt Caching*), Karpathy (*Verifiable Success Criteria*).
- **Principe :** garder les éléments stables en début de consigne préserve le cache serveur (jusqu’à -90 % de latence/coût), et finir par un critère de validation concret élimine les allers-retours inutiles.
- **Règle appliquée par le Master Prompt :**
  - Ajouter un critère de vérification ultra-concis uniquement quand la demande n’en comporte aucun (ex. tests, diff, capture ou réponse sourcée selon l’intention).
  - Enregistrer uniquement les compteurs anonymes (`tokens_before`, `tokens_after`, `saved_tokens`, `saved_pct`, `intent`) dans `metrics.sqlite` — **jamais le texte du prompt**.
