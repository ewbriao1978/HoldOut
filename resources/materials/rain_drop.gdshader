// Gota em queda: um risco fino, mais claro no meio e apagado nas pontas.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Enviada a cada quadro por atmosphere.gd.
global uniform vec3 daylight;
uniform vec3 color : source_color = vec3(0.80, 0.86, 0.88);
uniform float opacity = 0.42;

void fragment() {
	// À noite, sobra um pouco do brilho, ou a chuva sumiria.
	ALBEDO = color * max(daylight, vec3(0.10, 0.12, 0.15));
	float near = smoothstep(0.5, 1.8, -VERTEX.z);
	ALPHA = opacity * near * smoothstep(0.5, 0.1, abs(UV.x - 0.5)) * sin(UV.y * PI);
}
