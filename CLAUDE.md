# Feux d'artifice — notes pour Claude

Simulateur de feux d'artifice sur mobile : on touche le ciel, une bombe monte et éclate au-dessus d'un port breton de nuit.
Cœur du projet : la lumière (étoiles en HDR, halo lumineux, ville éclairée en relief, fumée éclairée, reflets dans l'eau), le tout en pixel art.
Godot 4.5, GDScript, rendu Mobile, paysage, cible Galaxy S25 Ultra. Le joueur parle français : réponses, commentaires et docs en français.

## Façon de travailler
- Applique la skill `ponytail` sur toute tâche de code : plus petit changement qui règle le problème.
- Aucun code sans cahier d'étape validé par le joueur (`docs/ETAPEx.md`).
- Ne lis que les fichiers utiles à la tâche. Commence par ce plan, pas par une exploration du dépôt.
- Réponses courtes : ce qui a changé et comment le tester.
- Tiens à jour `docs/A_CORRIGER.md` et `docs/SPRITES.md` (compteur PixelLab). Ne jamais mettre la clé PixelLab dans le dépôt.

## Architecture
- Simulation séparée de l'affichage ; tous les réglages dans `data/bombes.json`.
- Monde en pixels du jeu (étirement canvas_items, échelle entière, aspect expand : base 576×324, 780×360 sur le S25 Ultra (×4)).

## Plan du code
- `scripts/sim_feux.gd` (`SimFeux`) : particules en tableaux parallèles (bombes, étoiles, escarbilles, éclairs du crépitant) ; motifs sphère, plan, anneau, pistil, comètes ; virage de couleur, éclats = sources de lumière (flash + somme des étoiles), fumée, vent.
- `scripts/main.gd` : construit la scène en code, interface (types de bombe, Auto), toucher, lumières `PointLight2D` sur la ville, paramètres des shaders, mode `--capture`.
- `scripts/spectacle.gd` (`Spectacle`) : tirs {t, bombe, fx, fy, graine}, bouquet final, sauvegarde JSON dans user://spectacles/. `scripts/frise.gd` : frise du temps (supprimer, déplacer). Lecture/enregistrement dans main.gd ; la graine fixe les couleurs (`SimFeux.choix`).
- `scripts/couche_etincelles.gd` : étincelles dessinées dans une `SubViewport` persistante (fondu multiplicatif = traînées), ajoutée à l'écran par `shaders/affichage_add.gdshader`.
- `scripts/sons.gd` : sons synthétisés au démarrage, joués avec le retard de la distance à partir de `SimFeux.evenements`, bus « Feux » avec écho.
- `scripts/couche_fumee.gd` : taches de fumée en pixel art éclairées par les éclats.
- `shaders/ciel.gdshader` (dégradé tramé, étoiles, diffusion des éclats), `shaders/eau.gdshader` (reflet de l'écran, vagues, quais masqués).
- `textures/ville.png` + `ville_n.png` (PixelLab, carte de relief).

## Vérification
`godot --headless --import --path .` puis `godot --headless --path . -s res://tools/verif.gd` (aussi lancé par GitHub Actions à chaque push).
Images : `tools/capture.sh` (xvfb + Vulkan logiciel) enregistre 4 captures d'une séquence de tirs fixe.
