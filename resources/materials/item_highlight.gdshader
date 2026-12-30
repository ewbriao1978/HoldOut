// Contorno claro que pulsa devagar sobre o item destacado.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;

uniform vec3 color : source_color = vec3(1.0, 0.86, 0.55);
uniform float strength : hint_range(0.0, 2.0) = 0.8;

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float pulse = 0.75 + 0.25 * sin(TIME * 4.0);
	ALBEDO = color * (0.12 + edge) * strength * pulse;
}
