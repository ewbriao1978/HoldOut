// Chão da floresta: folhas secas, terra e pedra.
// A cor de cada vértice, gravada por tools/build_terrain.gd, diz quanto usar:
// R = terra, G = pedra, B = variação de tom, A = umidade.
shader_type spatial;

// Chão molhado, de 0 a 1. Enviado a cada quadro por atmosphere.gd.
global uniform float wetness;

uniform sampler2D litter_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D litter_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D soil_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D rock_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D rock_normal : hint_normal, repeat_enable, filter_linear_mipmap;
// Repetições por metro.
uniform float ground_scale = 0.42;
uniform float rock_scale = 0.22;
uniform float brightness = 1.7;
uniform vec3 sand_color : source_color = vec3(0.74, 0.64, 0.47);

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 unpack(vec3 sampled) {
	vec2 xy = sampled.xy * 2.0 - 1.0;
	return vec3(xy, sqrt(max(1.0 - dot(xy, xy), 0.0)));
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec2 uv = world_position.xz * ground_scale;
	// A segunda leitura, maior e girada, disfarça a repetição da textura.
	vec2 wide = mat2(vec2(0.83, 0.56), vec2(-0.56, 0.83)) * uv * 0.37;

	vec3 litter = texture(litter_albedo, uv).rgb;
	litter *= mix(0.75, 1.3, smoothstep(0.02, 0.14, texture(litter_albedo, wide).g));
	vec3 soil = mix(texture(soil_albedo, uv).rgb, texture(soil_albedo, wide).rgb, 0.4);
	// O brilho da própria folha define a borda: a terra aparece entre elas.
	float edge = dot(litter, vec3(1.2));
	float soil_amount = smoothstep(0.35, 0.65, COLOR.r * 1.25 - edge * 0.5 + 0.1);
	vec3 color = mix(litter, soil, soil_amount) * brightness;
	color = mix(vec3(dot(color, vec3(0.3, 0.6, 0.1))), color, 0.78);
	vec3 bump = mix(unpack(texture(litter_normal, uv).rgb), unpack(texture(soil_normal, uv).rgb), soil_amount);
	// No leito do igarapé, a correnteza lava a terra e deixa areia clara.
	float sand = smoothstep(0.50, 0.85, COLOR.a + (soil.r - 0.2) * 0.5) * smoothstep(0.3, 0.6, COLOR.r);
	color = mix(color, sand_color * (0.55 + dot(soil, vec3(1.1))), sand);
	bump = mix(bump, vec3(0.0, 0.0, 1.0), sand * 0.5);
	vec3 normal = normalize(vec3(n.x + bump.x, n.y * bump.z, n.z - bump.y));

	float rock_amount = smoothstep(0.35, 0.65, COLOR.g + (edge - 0.25) * 0.4);
	if (rock_amount > 0.01) {
		vec3 w = pow(abs(n), vec3(4.0));
		w /= w.x + w.y + w.z;
		vec3 p = world_position * rock_scale;
		vec3 rock = texture(rock_albedo, p.zy).rgb * w.x + texture(rock_albedo, p.xz).rgb * w.y + texture(rock_albedo, p.xy).rgb * w.z;
		vec3 bx = unpack(texture(rock_normal, p.zy).rgb);
		vec3 by = unpack(texture(rock_normal, p.xz).rgb);
		vec3 bz = unpack(texture(rock_normal, p.xy).rgb);
		vec3 rock_bump = vec3(0.0, -bx.y, bx.x) * w.x + vec3(by.x, 0.0, -by.y) * w.y + vec3(bz.x, -bz.y, 0.0) * w.z;
		// Manchas escuras que escorrem pela pedra, comuns em inselbergs.
		float streak = texture(rock_albedo, vec2(p.x + p.z, p.y * 0.12) * 0.9).g;
		rock *= mix(0.55, 1.15, smoothstep(0.25, 0.55, streak));
		color = mix(color, rock, rock_amount);
		normal = normalize(mix(normal, normalize(n + rock_bump * 0.9), rock_amount));
	}

	// Molhado, o chão escurece e brilha, mais nas partes baixas da textura.
	float wet = max(COLOR.a, wetness * mix(0.85, 0.55, clamp(edge, 0.0, 1.0)));
	ALBEDO = color * mix(0.72, 1.18, COLOR.b) * mix(1.0, 0.6, wet);
	ROUGHNESS = mix(0.95, 0.5, wet);
	SPECULAR = 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
}
