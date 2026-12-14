shader_type canvas_item;
// Eau du port : reflet de l'écran (ciel, feux, ville), vagues en pixels, reflets brisés.
// Couvre tout l'écran ; transparente au-dessus de la ligne d'eau et sur les quais.

uniform sampler2D ecran : hint_screen_texture, filter_nearest;
uniform sampler2D ville : filter_nearest;
uniform vec2 ville_pos;
uniform vec2 ville_taille;
uniform vec2 taille_jeu;
uniform float ligne_eau;
uniform float temps;

void fragment() {
	vec2 px = floor(UV * taille_jeu);
	if (px.y < ligne_eau) {
		COLOR = vec4(0.0);
	} else {
		vec2 tv = (px + 0.5 - ville_pos) / ville_taille;
		float masque = 0.0;
		if (tv.x >= 0.0 && tv.x <= 1.0 && tv.y >= 0.0 && tv.y <= 1.0) {
			masque = texture(ville, tv).a;
		}
		float d = px.y - ligne_eau;
		float loin = d / max(taille_jeu.y - ligne_eau, 1.0);
		float ondule = sin(px.y * 1.7 + temps * 2.1) * (0.4 + d * 0.10)
			+ sin(px.y * 0.6 - temps * 1.3 + px.x * 0.04) * (0.3 + d * 0.05);
		float rx = px.x + floor(ondule + 0.5);
		float ry = ligne_eau - 1.0 - d * 1.15 + floor(sin(px.x * 0.21 + temps * 1.7) * 0.8 + 0.5);
		vec3 reflet = texture(ecran, (vec2(rx, ry) + 0.5) / taille_jeu).rgb;
		float b = sin(px.x * 0.31 + sin(px.y * 1.1 + temps * 0.9) * 2.5 + temps * 0.7 + px.y * 3.7);
		float casse = mix(0.35, 1.0, step(-0.2, b));
		vec3 fond = mix(vec3(0.020, 0.028, 0.060), vec3(0.008, 0.010, 0.025), loin);
		vec3 c = fond + reflet * casse * mix(0.62, 0.38, loin);
		COLOR = vec4(c, 1.0 - masque);
	}
}
