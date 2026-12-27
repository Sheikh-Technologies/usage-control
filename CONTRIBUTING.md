# Contribuer à Usage-control

Merci de votre intérêt pour **Usage-control** (Sheikh Technologies). Ce projet privilégie la sobriété, la confidentialité **local-first** et l’absence de dépendance externe.

## Principes obligatoires

1. **100 % local, zéro télémétrie** : aucun appel réseau sortant, aucun stockage de texte de prompt, de réponse modèle ou de secret.
2. **Honnêteté des métriques** : n’ajoutez jamais de pourcentage codé en dur ou d’estimation inventée ; affichez uniquement des mesures réelles et vérifiables.
3. **Portabilité stricte** : aucun chemin personnel (`/Users/...`), aucune référence à des outils privés dans le code, les tests ou la documentation.
4. **Accessibilité & contraste** : toute évolution UI doit rester lisible en **Liquid Glass Clair et Sombre** (mode `Auto`, `Clair` et `Sombre`).

## Vérifications avant une Pull Request

```bash
python3 -B -m unittest -v test_usage.py
./install.sh
```

## Licence

En soumettant une contribution, vous acceptez qu’elle soit distribuée sous **Apache License 2.0** (voir [`LICENSE`](./LICENSE)).
