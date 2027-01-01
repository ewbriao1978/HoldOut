shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Uma placa de vidro, redonda ou retangular, pousada no chão: quase invisível no meio, claro na borda.
// Aparece e some devagar, sem parar, enquanto o lugar é oferecido.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 tint : source_color = vec3(0.86, 0.95, 1.0);
/** Duração de um ciclo, em segundos. */
uniform float period = 3.2;
/** O mínimo e o máximo da transparência ao longo do ciclo. */
uniform vec2 pulse = vec2(0.12, 1.0);
/** Metade da largura e do comprimento, em metros. */
instance uniform vec2 radii = vec2(0.5, 0.5);
instance uniform float strength = 1.0;
/** Raio dos cantos, em metros. Abaixo de zero, a placa é redonda. */
instance uniform float corner = -1.0;

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * radii;
	// Distância até a borda da elipse, em metros: negativa do lado de dentro.
	float near = length(p / radii);
	float edge = near * (near - 1.0) / max(length(p / (radii * radii)), 0.001);
	edge = near < 0.05 ? -min(radii.x, radii.y) : edge;
	if (corner >= 0.0) {
		vec2 q = abs(p) - radii + corner;
		edge = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
	}
	float shape = smoothstep(0.0, -0.012, edge);
	float rim = shape * smoothstep(-0.075, -0.008, edge);
	float line = shape * smoothstep(-0.03, -0.014, edge);
	// O brilho atravessado, como luz em uma vidraça.
	float across = (p.x + p.y * 0.6) / min(radii.x, radii.y);
	float streak = shape * (smoothstep(0.16, 0.24, across) * smoothstep(0.52, 0.44, across) + 0.6 * smoothstep(0.6, 0.64, across) * smoothstep(0.74, 0.7, across));
	// A borda desvia um pouco o que se vê através dela.
	vec2 bend = normalize(p + vec2(0.0001)) * rim * 0.012;
	vec3 behind = textureLod(screen, SCREEN_UV - bend, 0.0).rgb;
	float light = 0.10 + 0.20 * rim + 0.45 * line + 0.13 * streak;
	ALBEDO = mix(behind, tint, light);
	float wave = 0.5 - 0.5 * cos(TIME * TAU / period);
	ALPHA = shape * strength * mix(pulse.x, pulse.y, wave);
}
