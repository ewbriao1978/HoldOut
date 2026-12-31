// Troncos da floresta, com musgo perto do chão e a mesma troca gradual
// entre perto e longe usada em foliage.gdshader.
shader_type spatial;

// Enviada a cada quadro por atmosphere.gd.
global uniform float wetness;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap;
uniform vec3 moss_color : source_color = vec3(0.17, 0.22, 0.08);
/** Altura até onde o musgo sobe, em metros. */
uniform float moss_height = 2.5;
uniform float appear_at = 0.0;
uniform float vanish_at = 0.0;
uniform float band = 8.0;

varying flat float amount;
varying float height;

void vertex() {
	float away = distance(MODEL_MATRIX[3].xz, MAIN_CAM_INV_VIEW_MATRIX[3].xz);
	amount = 1.0;
	if (vanish_at > 0.0) {
		amount = clamp((vanish_at - away) / band, 0.0, 1.0);
	}
	if (appear_at > 0.0) {
		amount = -clamp((away - appear_at) / band, 0.0, 1.0);
	}
	height = VERTEX.y;
	if (amount == 0.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (amount > 0.0 ? grain >= amount : grain < 1.0 + amount) {
		discard;
	}
	vec3 bark = texture(albedo_texture, UV).rgb;
	float moss = smoothstep(moss_height, 0.0, height + bark.g * 4.0) * 0.8;
	ALBEDO = mix(bark * COLOR.rgb, moss_color, moss) * mix(1.0, 0.68, wetness);
	ROUGHNESS = mix(0.95, 0.6, wetness);
	SPECULAR = 0.3;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
}
