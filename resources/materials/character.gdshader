// Pele e roupa do personagem. A sujeira é uma camada à parte: a máscara diz
// onde ela se deposita, e dirt_amount, quanto aparece. As texturas são
// geradas por tools/human_textures.py.
shader_type spatial;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic;
// Vermelho = lugar da sujeira; verde = aspereza.
uniform sampler2D mask_texture : hint_default_white, filter_linear_mipmap;
/** 0 = limpo; 1 = coberto de terra. */
uniform float dirt_amount : hint_range(0.0, 1.0) = 0.6;
uniform vec3 dirt_color : source_color = vec3(0.34, 0.27, 0.19);

void fragment() {
	vec3 color = texture(albedo_texture, UV).rgb;
	vec4 mask = texture(mask_texture, UV);
	float dirt = mask.r * dirt_amount;
	ALBEDO = mix(color, dirt_color * (0.7 + color.g), dirt);
	ROUGHNESS = mix(mask.g, 0.97, dirt);
	SPECULAR = 0.35;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
}
