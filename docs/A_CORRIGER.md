# À corriger

- Éclairage jugé trop fort sur téléphone : baissé (flash 1,6, ville 0,8, énergie max 1,6, halo 0,6). Réglages dans data/bombes.json et main.gd.
- Ville détourée par script : quelques pixels du quai coupés à gauche ; l'eau reflète par rapport à une seule ligne d'eau (léger décalage sous le mur de droite).
- Particules plafonnées à 5000 (saule + palmier en même temps s'en approchent) ; simulation ~1,6 ms par pas sur le serveur, à mesurer sur téléphone.
- Étape 2 : vert, jaune et violet saturaient en blanc au cœur des étoiles ; couleurs resserrées, à juger sur téléphone.
- Si le plafond de 5000 particules est atteint, une étoile qui vire peut donner sa seconde couleur à la particule précédente (sans gravité).
- Étape 3 : sons réglés à l'aveugle (niveaux vérifiés, pas l'écoute) ; volumes et timbres à ajuster après écoute sur téléphone.
- Vue élargie (base 576×324 au lieu de 384×216) pour laisser plus de ciel : vitesses des bombes ×1,25, lumières plus larges.
- Étape 4 : le mode Auto n'est pas enregistré dans le spectacle ; la forme exacte des éclats varie un peu à chaque relecture (seules bombe, position, moment et couleurs sont fixes).
