# Étape 3 — Le son (validée le 14/12/2026)

## Contenu
- Sons fabriqués par le jeu au démarrage (scripts/sons.gd), aucun fichier : boum du mortier, sifflement (certaines bombes), détonation (claire si proche, sourde si loin), pops du crépitant, grésillement (saule, palmier), souffle (comètes).
- Retard selon la distance (vitesse du son 343 m/s, ~1 s), volume selon la distance, hauteur légèrement variée à chaque tir.
- Écho du port : bus « Feux » avec réverbération.
- Correction : éclair de départ ~3× moins fort, orangé, plus bref ; comètes qui partent de points un peu différents.
- Réglages : `son` dans data/bombes.json, et `siffle` / `son_trainee` par bombe.

## Hors étape
Musique, éditeur de spectacle.

## Critères de réussite
- Chaque bombe a un son reconnaissable ; on entend la détonation après avoir vu l'éclat.
- Toujours fluide en mode Auto.
