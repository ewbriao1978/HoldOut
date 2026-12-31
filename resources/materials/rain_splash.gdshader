// Respingo: uma coroa pequena que se abre e some. COLOR.a cai com o tempo.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Enviada a cada quadro por atmosphere.gd.
global uniform vec3 daylight;
uniform vec3 color : source_color = vec3(0.84, 0.90, 0.92);

varying flat float seed;

void vertex() {
	seed = dot(MODEL_MATRIX[3].xz, vec2(3.7, 9.1));
	// Fica de pé e virado para a câmera.
	vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side * size, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(cross(side, vec3(0.0, 1.0, 0.0)) * size, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	vec2 at = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float age = 1.0 - COLOR.a;
	// Gotinhas soltas, cada uma com altura e rumo próprios.
	float drops = 0.0;
	for (int i = 0; i < 6; i++) {
		float chance = fract(sin(float(i) * 12.9 + seed) * 43758.5);
		float way = (float(i) - 2.5) / 2.5 + (chance - 0.5) * 0.4;
		float height = age * (1.3 - age) * (1.2 + chance * 1.6);
		vec2 away = (at - vec2(way * age * 0.8, height)) * vec2(1.0, 0.7);
		drops += smoothstep(0.075, 0.02, length(away)) * (0.4 + chance * 0.6);
	}
	// O salto inicial, rente ao chão.
	drops += smoothstep(0.5, 0.0, length(at * vec2(1.0, 3.0))) * smoothstep(0.35, 0.0, age);
	ALBEDO = color * max(daylight, vec3(0.10, 0.12, 0.15));
	ALPHA = clamp(drops, 0.0, 1.0) * COLOR.a * 0.55;
}
