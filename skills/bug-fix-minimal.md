---
name: bug-fix-minimal
description: Reproduire le bug, isoler la cause racine, appliquer le patch minimal et prouver par test.
---
Corrige le défaut avec la plus petite modification complète :
1. Reproduire le problème ou citer la preuve exacte de l'échec
2. Formuler et vérifier la cause racine (zéro supposition silencieuse)
3. Corriger uniquement le code nécessaire sans refactorisation hors sujet
4. Ajouter ou relancer un test ciblé prouvant le correctif et la non-régression
5. Rendre : avant/après, fichiers modifiés, test exécuté et limites restantes.
