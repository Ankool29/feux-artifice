# À corriger

- Éclairage jugé trop fort sur téléphone : baissé (flash 1,6, ville 0,8, énergie max 1,6, halo 0,6). Réglages dans data/bombes.json et main.gd.
- Ville détourée par script : quelques pixels du quai coupés à gauche ; l'eau reflète par rapport à une seule ligne d'eau (léger décalage sous le mur de droite).
- Particules plafonnées à 5000 (saule + palmier en même temps s'en approchent) ; simulation ~1,6 ms par pas sur le serveur, à mesurer sur téléphone.
