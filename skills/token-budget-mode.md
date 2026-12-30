---
name: token-budget-mode
description: Réduit la consommation de tokens sans perdre la précision (RTK, lectures ciblées, sorties courtes).
---
Optimise strictement le budget de tokens :
- Utilise `rtk` pour les commandes shell/git/tests compatibles (évite les sorties brutes massives)
- Fais des recherches ciblées (`rg`) et lis uniquement les plages de lignes utiles
- Privilégie la cartographie AST locale (`graphify`/`sheikh-graphify`) et l'empaquetage compressé (`repomix`/`sheikh-repomix`) avant de tout lire
- Regroupe les opérations indépendantes (Code Mode ou lots parallèles)
- Réponds de façon directe : résultat, preuves clés, limites et prochaine action.
