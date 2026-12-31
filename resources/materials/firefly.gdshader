// Vaga-lume: um ponto de luz que acende e apaga, cada um no seu ritmo.
shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add;

uniform vec3 glow : source_color = vec3(0.62, 1.0, 0.22);

varying float light;

void vertex() {
	float beat = fract(TIME * mix(0.28, 0.5, INSTANCE_CUSTOM.y) + INSTANCE_CUSTOM.x);
	light = smoothstep(0.0, 0.12, beat) * (1.0 - smoothstep(0.3, 0.6, beat));
	// Um quadrado sempre de frente para a câmera.
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	float away = length(UV - 0.5) * 2.0;
	float body = smoothstep(0.30, 0.10, away) * 3.0 + pow(max(1.0 - away, 0.0), 2.5) * 0.5;
	ALBEDO = glow * body * light;
}
