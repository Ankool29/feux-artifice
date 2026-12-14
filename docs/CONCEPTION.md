# Conception

## Idée
Un port breton de nuit vu depuis la mer. Le joueur touche le ciel : une bombe part de derrière la ville et éclate à l'endroit touché.
Plus tard : composer et rejouer un spectacle complet, son.

## Lumière (le cœur)
- Étoiles en vrais pixels, couleurs HDR au-delà de 1 : le halo lumineux (glow) se fait à la résolution de l'écran, donc des pixels nets avec une lueur douce.
- Cycle d'une étoile : allumage blanc (70 ms), combustion dans la couleur de sa composition avec scintillement, puis braise orangée.
- Compositions réelles : rouge strontium, vert baryum, bleu cuivre (moins lumineux), jaune sodium, violet strontium + cuivre, blanc magnésium, or du charbon de bois.
- Escarbilles : charbon détaché des étoiles à traînée, qui refroidit (corps noir : jaune → orange → rouge sombre).
- Chaque éclat est une source de lumière : flash à l'éclatement puis la somme de la lumière de ses étoiles, centrée sur elles.
  Elle éclaire la ville en relief (carte de relief PixelLab), la fumée et l'air (diffusion dans le ciel).
- La fumée reste et dérive avec le vent ; elle s'éclaire de l'intérieur quand un éclat l'enveloppe, et masque le ciel éclairé sinon.
- L'eau reflète tout l'écran (ciel, feux, ville) avec des vagues et des reflets brisés.

## Physique
Unités : pixels du jeu, secondes. Traînée quadratique (les étoiles freinent fort puis tombent à leur vitesse limite), gravité, vent variable.
Éclatement sphérique : directions uniformes sur la sphère vues de face (bord plus dense, comme en vrai). Palmier : quelques grosses comètes dans le plan.
