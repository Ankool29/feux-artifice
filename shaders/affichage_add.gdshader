shader_type canvas_item;
render_mode blend_add;
// Ajoute la vue des étincelles à l'écran (couleurs HDR, alpha ignoré).

void fragment() {
	COLOR = vec4(texture(TEXTURE, UV).rgb, 1.0);
}
