// Pele e roupa do personagem. A sujeira é uma camada à parte: a máscara diz
// onde ela se deposita, e dirt_amount, quanto aparece. As texturas são
// geradas por tools/human_textures.py.
shader_type spatial;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic;
// Vermelho = lugar da sujeira; verde = aspereza; azul = pele.
uniform sampler2D mask_texture : hint_default_white, filter_linear_mipmap;
// Poros e linhas finas, menores do que a textura principal alcança.
uniform sampler2D skin_detail : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
/** Repetições do detalhe em toda a textura. */
uniform float detail_scale = 42.0;
uniform float detail_depth = 0.9;
/** 0 = limpo; 1 = coberto de terra. */
uniform float dirt_amount : hint_range(0.0, 1.0) = 0.6;
uniform vec3 dirt_color : source_color = vec3(0.34, 0.27, 0.19);

/** Ferimentos: lugar na textura (xy), raio (z) e intensidade (w). */
instance uniform vec4 wound_a = vec4(0.0);
instance uniform vec4 wound_b = vec4(0.0);
instance uniform vec4 wound_c = vec4(0.0);
/** 0 = seco; 1 = encharcado. */
instance uniform float wet = 0.0;

// Sangue em volta do ferimento: x = mancha, y = furos, z = pele inchada.
vec3 wound_marks(vec4 wound, vec2 uv, float rough) {
	if (wound.w <= 0.0) {
		return vec3(0.0);
	}
	vec2 from = (uv - wound.xy) / wound.z;
	float distance_to = length(from);
	float stain = smoothstep(1.0, 0.45, distance_to + (rough - 0.5) * 1.1);
	float holes = smoothstep(0.17, 0.08, length(vec2(abs(from.x) - 0.26, from.y)));
	return vec3(stain, holes, smoothstep(2.0, 0.6, distance_to)) * wound.w;
}

void fragment() {
	vec3 color = texture(albedo_texture, UV).rgb;
	vec4 mask = texture(mask_texture, UV);
	float dirt = mask.r * dirt_amount;
	ALBEDO = mix(color, dirt_color * (0.7 + color.g), dirt);
	vec2 pores = (texture(skin_detail, UV * detail_scale).xy * 2.0 - 1.0) * mask.b;
	// O fundo dos poros é mais escuro e menos oleoso.
	float grain = clamp((pores.x + pores.y) * 0.9, -1.0, 1.0);
	ALBEDO *= 1.0 + grain * 0.16;
	float rough = texture(skin_detail, UV * 9.0).x * 0.6 + texture(skin_detail, UV * 31.0).y * 0.4;
	vec3 wounds = max(wound_marks(wound_a, UV, rough), max(wound_marks(wound_b, UV, rough), wound_marks(wound_c, UV, rough)));
	ALBEDO = mix(ALBEDO, ALBEDO * vec3(1.15, 0.55, 0.50), wounds.z * mask.b);
	ALBEDO = mix(ALBEDO, vec3(0.075, 0.006, 0.004), wounds.x * 0.88);
	ALBEDO = mix(ALBEDO, vec3(0.03, 0.002, 0.002), wounds.y);
	ROUGHNESS = mix(mask.g + abs(grain) * 0.15, 0.97, dirt);
	ROUGHNESS = mix(ROUGHNESS, 0.38, wounds.x);
	// O tecido molhado escurece; a pele só brilha mais.
	ALBEDO *= 1.0 - wet * mix(0.42, 0.08, mask.b);
	ROUGHNESS = mix(ROUGHNESS, 0.3, wet * 0.65);
	SPECULAR = 0.35;
	vec2 relief = texture(normal_texture, UV).xy * 2.0 - 1.0 + pores * detail_depth;
	NORMAL_MAP = vec3(relief * 0.5 + 0.5, 1.0);
}
