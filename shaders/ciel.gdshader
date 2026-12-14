shader_type canvas_item;
// Ciel de nuit en pixel art : dégradé tramé, étoiles qui scintillent,
// lueur diffuse des éclats dans l'air (diffusion atmosphérique).

uniform vec2 taille_jeu;
uniform float ligne_eau;
uniform float temps;
uniform vec4 lum_pos[8];   // x, y, rayon, énergie
uniform vec3 lum_coul[8];

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float bayer4(vec2 p) {
	const float m[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };
	int i = int(mod(p.x, 4.0)) + int(mod(p.y, 4.0)) * 4;
	return m[i] / 16.0 - 0.5;
}

void fragment() {
	vec2 px = floor(UV * taille_jeu);
	float h = clamp(px.y / ligne_eau, 0.0, 1.0);
	vec3 c = mix(vec3(0.006, 0.008, 0.026), vec3(0.040, 0.050, 0.110), pow(h, 1.8));
	c += vec3(0.070, 0.040, 0.022) * pow(h, 8.0);   // lueur de la ville à l'horizon
	float s = hash(px);
	if (s > 0.996) {
		float tw = 0.55 + 0.45 * sin(temps * (1.5 + hash(px + 3.1) * 5.0) + s * 60.0);
		c += vec3(0.55, 0.6, 0.75) * tw * (0.3 + 0.7 * hash(px + 9.7)) * (1.0 - h * 0.85);
	}
	for (int i = 0; i < 8; i++) {
		float e = lum_pos[i].w;
		if (e > 0.001) {
			vec2 d = px - lum_pos[i].xy;
			float r = lum_pos[i].z;
			float q = dot(d, d) / (r * r);
			c += lum_coul[i] * e * (0.050 * exp(-q * 2.0) + 0.012 * exp(-q * 0.25));
		}
	}
	c = floor(c * 96.0 + bayer4(px) + 0.5) / 96.0;
	COLOR = vec4(max(c, vec3(0.0)), 1.0);
}
