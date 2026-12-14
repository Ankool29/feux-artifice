#!/bin/sh
# Images de vérification (hors téléphone) : xvfb + pilote Vulkan logiciel.
# Résultat : ~/.local/share/godot/app_userdata/Feux d'artifice/captures/
xvfb-run -a -s "-screen 0 1600x800x24" godot --path . --rendering-method mobile --resolution 1560x720 -- --capture
