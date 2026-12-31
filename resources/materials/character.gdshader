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

void fragment() {
	vec3 color = texture(albedo_texture, UV).rgb;
	vec4 mask = texture(mask_texture, UV);
	float dirt = mask.r * dirt_amount;
	ALBEDO = mix(color, dirt_color * (0.7 + color.g), dirt);
	vec2 pores = (texture(skin_detail, UV * detail_scale).xy * 2.0 - 1.0) * mask.b;
	// O fundo dos poros é mais escuro e menos oleoso.
	float grain = clamp((pores.x + pores.y) * 0.9, -1.0, 1.0);
	ALBEDO *= 1.0 + grain * 0.16;
	ROUGHNESS = mix(mask.g + abs(grain) * 0.15, 0.97, dirt);
	SPECULAR = 0.35;
	vec2 relief = texture(normal_texture, UV).xy * 2.0 - 1.0 + pores * detail_depth;
	NORMAL_MAP = vec3(relief * 0.5 + 0.5, 1.0);
}
