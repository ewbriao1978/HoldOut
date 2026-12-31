// Folhagem da floresta, desenhada em blocos MultiMesh.
// Cada planta calcula a própria distância até a câmera. As árvores trocam a
// versão detalhada pela simplificada aos poucos, em pontos alternados; as
// plantas baixas encolhem até sumir. Assim, nada aparece de repente.
shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;

// Posição do personagem, enviada a cada quadro por camera_rig.gd.
global uniform vec3 player_focus;
// Enviadas a cada quadro por atmosphere.gd.
global uniform float wetness;
global uniform float wind;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 backlight : source_color = vec3(0.30, 0.42, 0.14);
/** A planta surge a partir desta distância, em metros. */
uniform float appear_at = 0.0;
/** A planta termina nesta distância; 0 = nunca. */
uniform float vanish_at = 0.0;
/** Largura da faixa de troca, em metros. */
uniform float band = 8.0;
uniform bool shrinks = false;
/** Balanço das folhas ao vento, em metros. */
uniform float sway = 0.04;

varying flat float amount;
varying flat vec3 focus;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	// Na passada de sombra, CAMERA_POSITION_WORLD seria a da luz.
	float away = distance(origin.xz, MAIN_CAM_INV_VIEW_MATRIX[3].xz);
	focus = (VIEW_MATRIX * vec4(player_focus, 1.0)).xyz;
	amount = 1.0;
	if (vanish_at > 0.0) {
		amount = clamp((vanish_at - away) / band, 0.0, 1.0);
	}
	if (appear_at > 0.0) {
		// Negativo: usa os pontos que a versão detalhada deixa livres.
		amount = -clamp((away - appear_at) / band, 0.0, 1.0);
	}
	if (shrinks) {
		VERTEX *= smoothstep(0.0, 1.0, amount);
	} else if (amount == 0.0) {
		VERTEX = vec3(0.0);
	}
	float phase = dot(origin.xz, vec2(0.31, 0.47)) + dot(VERTEX, vec3(0.9, 0.5, 0.7));
	VERTEX.xz += vec2(sin(TIME * 1.1 + phase), cos(TIME * 0.8 + phase * 1.3)) * sway * wind * min(VERTEX.y, 1.0);
}

void fragment() {
	vec4 leaf = texture(albedo_texture, UV);
	float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (!shrinks && (amount > 0.0 ? grain >= amount : grain < 1.0 + amount)) {
		discard;
	}
	if (!IN_SHADOW_PASS) {
		// Folhas coladas na câmera ficam vazadas.
		float solid = smoothstep(0.4, 1.4, -VERTEX.z);
		// As que ficam entre a câmera e o personagem também, em volta dele.
		if (VERTEX.z > focus.z + 0.1) {
			float aside = distance(VERTEX.xy / VERTEX.z, focus.xy / focus.z) * -focus.z;
			solid = min(solid, mix(0.18, 1.0, smoothstep(0.55, 1.2, aside)));
		}
		if (grain > solid) {
			discard;
		}
	}
	ALBEDO = leaf.rgb * COLOR.rgb * mix(1.0, 0.82, wetness);
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(albedo_texture, 0));
	ROUGHNESS = mix(0.8, 0.45, wetness);
	SPECULAR = 0.25;
	BACKLIGHT = backlight;
	// A normal aponta para fora da copa nos dois lados do plano.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
