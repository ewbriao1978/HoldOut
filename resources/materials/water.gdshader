// Água do igarapé: rasa, transparente e cor de chá, com correnteza leve.
// A malha, gerada por tools/build_stream.gd, traz os dados de cada vértice:
// UV = metros através e ao longo do curso; UV2.x = profundidade em metros.
//
// A cor final soma duas imagens: o leito, visto através da água, e o reflexo
// das copas. De cima, vê-se mais o leito; de longe, mais o reflexo.
shader_type spatial;
// O céu inteiro não aparece aqui embaixo: o reflexo é calculado abaixo.
render_mode depth_draw_never, cull_back, ambient_light_disabled;

// Enviadas a cada quadro por camera_rig.gd e player_body.gd.
global uniform vec3 player_focus;
global uniform float player_ripple;
// Enviadas a cada quadro por atmosphere.gd.
global uniform vec3 daylight;
global uniform float rain;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D waves : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D streaks : repeat_enable, filter_linear_mipmap;
/** Luz absorvida por metro de água. O azul some primeiro: cor de chá. */
uniform vec3 absorption = vec3(0.9, 1.35, 2.3);
uniform vec3 body_color : source_color = vec3(0.20, 0.17, 0.09);
uniform vec3 canopy_color : source_color = vec3(0.17, 0.25, 0.15);
uniform vec3 sky_color : source_color = vec3(0.78, 0.85, 0.80);
/** Velocidade da correnteza, em metros por segundo. */
uniform float current = 0.4;
uniform float wave_height = 0.11;
uniform float refraction = 0.05;
uniform float foam = 0.3;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Anéis das gotas: cada quadrado da grade tem uma, em um momento diferente.
vec2 drop_rings(vec2 place, float time) {
	vec2 cell = floor(place);
	float chance = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
	float age = fract(time + chance);
	vec2 center = vec2(0.3) + 0.4 * vec2(chance, fract(chance * 57.0 + floor(time + chance) * 0.37));
	vec2 from = fract(place) - center;
	float radius = length(from);
	float ring = sin((radius - age * 0.3) * 60.0) * smoothstep(0.06, 0.0, abs(radius - age * 0.3));
	return from / max(radius, 0.02) * ring * (1.0 - age);
}

void fragment() {
	float depth = max(UV2.x, 0.0);
	// Duas camadas em ritmos diferentes: o olho não percebe a repetição.
	vec2 slow = UV * vec2(0.36, 0.22) - vec2(0.0, TIME * current * 0.22);
	vec2 fast = UV * vec2(0.85, 0.55) + vec2(0.37, -TIME * current * 0.80);
	vec2 bump = (texture(waves, slow).xy + texture(waves, fast).xy - 1.0) * wave_height * 2.0;
	// Na beira, a água quase para.
	bump *= mix(0.35, 1.0, smoothstep(0.0, 0.2, depth));

	// Ondas em anel em volta das pernas de quem atravessa.
	vec2 away = world_position.xz - player_focus.xz;
	float radius = length(away);
	bump += away / max(radius, 0.05) * cos(radius * 20.0 - TIME * 9.0) * exp(-radius * 1.5) * player_ripple * 0.30;

	if (rain > 0.01) {
		vec2 at = world_position.xz * 3.0;
		bump += (drop_rings(at, TIME * 1.6) + drop_rings(at * 1.37 + 5.3, TIME * 1.9)) * rain * 0.35;
	}

	vec3 normal = normalize(vec3(bump.x, 1.0, bump.y));
	vec3 view = normalize(CAMERA_POSITION_WORLD - world_position);
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);

	// O leito, deslocado pelas ondas e tingido pela água que a luz atravessa.
	vec2 shift = (VIEW_MATRIX * vec4(bump.x, 0.0, bump.y, 0.0)).xy * refraction * smoothstep(0.0, 0.25, depth);
	vec3 bed = texture(screen, SCREEN_UV + shift).rgb;
	float thickness = depth * (1.0 + 0.8 / max(view.y, 0.3));
	vec3 through = exp(-absorption * thickness);
	// Luz concentrada pelas ondas, que dança sobre a areia.
	float light = texture(streaks, UV * 0.55 + bump * 0.5 - vec2(0.0, TIME * 0.05)).r - texture(streaks, UV.yx * 0.5 + TIME * 0.04).r;
	bed *= 1.0 + smoothstep(0.16, 0.0, abs(light)) * 0.16 * smoothstep(0.03, 0.15, depth);
	// O leito já vem iluminado; o resto é inventado e segue a luz do dia.
	vec3 color = bed * through + body_color * daylight * 0.35 * (1.0 - through);

	// Reflexo inventado: copas escuras com frestas de céu, que as ondas quebram.
	vec3 mirror = reflect(-view, normal);
	vec2 above = world_position.xz * 0.035 + mirror.xz / (abs(mirror.y) + 0.35) * 0.32;
	float gap = texture(streaks, above).r * 0.65 + texture(streaks, above * 2.7).r * 0.35;
	vec3 reflected = mix(canopy_color * 0.5, sky_color * 0.62, smoothstep(0.42, 0.74, gap)) * daylight;
	float fresnel = 0.03 + 0.97 * pow(1.0 - clamp(dot(normal, view), 0.0, 1.0), 4.0);
	color = mix(color, reflected, clamp(fresnel, 0.0, 0.8) * smoothstep(0.0, 0.16, depth));

	// Espuma rala, só onde a correnteza passa rasa.
	float streak = texture(streaks, vec2(UV.x * 1.3, UV.y * 0.30 - TIME * current * 0.30)).r * texture(streaks, vec2(UV.x * 3.1 + 0.4, UV.y * 0.9 - TIME * current * 0.9)).r;
	float shallow = smoothstep(0.02, 0.06, depth) * (1.0 - smoothstep(0.08, 0.20, depth));
	color = mix(color, vec3(0.62, 0.64, 0.58) * daylight, smoothstep(0.27, 0.55, streak) * shallow * foam);

	ALBEDO = vec3(0.0);
	EMISSION = color;
	ALPHA = smoothstep(0.0, 0.02, depth);
	// Só o brilho direto do sol ainda vem da iluminação comum.
	ROUGHNESS = 0.12;
	SPECULAR = 0.5;
}
