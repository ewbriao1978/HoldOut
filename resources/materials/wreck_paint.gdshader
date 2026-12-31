// Chapa pintada do avião: emendas, rebites, amassados, arranhões, barro e fuligem.
// A cor vem do vértice. UV está em metros, para as emendas terem o tamanho certo.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D scratches : repeat_enable, filter_linear_mipmap;
uniform sampler2D surface : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D surface_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
/** Quanto da pintura se perdeu, de 0 a 1. */
uniform float wear : hint_range(0.0, 1.0) = 0.15;
uniform float mud : hint_range(0.0, 1.0) = 0.5;
/** Centro (xyz) e alcance (w) do fogo, em metros, no espaço da peça. */
instance uniform vec4 burn = vec4(0.0);

varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	float fine = texture(scratches, local.zy * vec2(0.35, 2.2) + local.x * 0.3).r;
	float broad = texture(scratches, local.xz * 0.45 + local.y * 0.4).r;
	vec3 worn = texture(surface, UV * 0.9).rgb;
	vec3 color = COLOR.rgb * mix(0.82, 1.08, broad) * mix(vec3(1.0), worn, 0.75);

	// Emendas a cada 62 cm, com uma linha de rebites ao lado.
	vec2 size = vec2(0.62, 0.70);
	vec2 cell = (fract(UV / size) - 0.5) * size;
	vec2 panel = abs(cell);
	float gap = min(size.x * 0.5 - panel.x, size.y * 0.5 - panel.y);
	float seam = smoothstep(0.004, 0.001, gap);
	vec2 stud = vec2(size.x * 0.5 - panel.x - 0.022, (fract(UV.y / 0.045) - 0.5) * 0.045);
	float rivet = smoothstep(0.007, 0.003, length(stud));
	// A sujeira escorre e se acumula junto das emendas.
	float grime = smoothstep(0.09, 0.0, gap) * smoothstep(0.35, 0.75, fine);
	color *= 1.0 - 0.65 * seam - 0.25 * rivet - 0.35 * grime;

	float bare = smoothstep(0.80, 0.86, fine + broad * 0.35 + (wear - 0.5) * 0.35);
	color = mix(color, vec3(0.36, 0.37, 0.38), bare);
	float dirt = smoothstep(0.62, 0.30, broad + local.y * 0.22 - (mud - 0.5) * 0.5);
	color = mix(color, vec3(0.16, 0.105, 0.06), dirt * 0.8);

	// Fogo: carvão no centro, tinta tostada na borda e fuligem para cima e para trás.
	float heat = 0.0;
	if (burn.w > 0.0) {
		vec3 from = local - burn.xyz;
		from.y *= from.y > 0.0 ? 0.6 : 1.3;
		heat = 1.0 - length(from) / burn.w + (fine - 0.5) * 0.5 + (broad - 0.5) * 0.5;
		color = mix(color, color * vec3(0.42, 0.25, 0.14), smoothstep(0.0, 0.22, heat));
		color = mix(color, vec3(0.012, 0.011, 0.010) + 0.10 * smoothstep(0.62, 0.8, fine), smoothstep(0.15, 0.42, heat));
	}
	float burnt = smoothstep(0.15, 0.42, heat);

	ALBEDO = FRONT_FACING ? color : mix(vec3(0.10, 0.097, 0.085) * worn, vec3(0.01), burnt);
	METALLIC = bare * 0.7 * (1.0 - dirt) * (1.0 - burnt);
	ROUGHNESS = mix(mix(mix(0.38, 0.45, bare), 0.95, dirt), 1.0, burnt);
	SPECULAR = mix(0.4, 0.15, burnt);
	vec3 bump = texture(surface_normal, UV * 0.9).xyz;
	bump.xy += (cell / size) * seam * 0.5 + vec2(-stud.x, -stud.y) * rivet * 45.0;
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = 0.8;
}
