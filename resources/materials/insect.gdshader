// Insetos em MultiMesh: bate as asas no próprio desenho, sem esqueleto.
// UV.x vale 1 nas asas e 0 no corpo. A cor do inseto tinge as partes claras.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

/** Batidas por segundo. */
uniform float beats = 9.0;
/** Meio da batida e abertura, em radianos. */
uniform float middle = 0.1;
uniform float swing = 0.5;
uniform float wing_alpha : hint_range(0.0, 1.0) = 1.0;
/** Tinge também as asas com a cor do inseto? */
uniform bool tints_wings = false;
/** Cor da asa por baixo. */
uniform vec3 underside : source_color = vec3(0.2, 0.13, 0.08);
uniform bool has_underside = false;
uniform float shine = 0.4;

varying float on_wing;
varying vec3 tint;

void vertex() {
	on_wing = UV.x;
	// COLOR já vem multiplicada pela cor do inseto.
	tint = COLOR.rgb;
	float angle = (middle + swing * sin(TIME * beats * TAU + INSTANCE_CUSTOM.x * TAU)) * step(0.5, on_wing) * sign(VERTEX.x);
	mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	VERTEX.xy = turn * VERTEX.xy;
	NORMAL.xy = turn * NORMAL.xy;
}

void fragment() {
	bool is_wing = on_wing > 0.5;
	ALBEDO = tint;
	if (is_wing && !tints_wings) {
		ALBEDO = vec3(dot(tint, vec3(0.333))) * 1.2;
	}
	if (is_wing && has_underside && !FRONT_FACING) {
		ALBEDO = underside * (0.4 + 0.6 * step(0.05, tint.b));
	}
	ALPHA = is_wing ? wing_alpha : 1.0;
	ROUGHNESS = 1.0 - shine;
	SPECULAR = 0.5;
	if (is_wing) {
		BACKLIGHT = ALBEDO * 0.35;
	}
}
