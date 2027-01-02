// A escuridão da fenda: um véu sobre a pedra, que engrossa aos poucos das duas
// bocas para dentro, até o breu. Cobre também a névoa, que clarearia o escuro.
// Só a tocha o abre, em volta de quem a leva.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled;

// Posição do personagem e luz da tocha, de 0 a 1. Enviadas a cada quadro por
// camera_rig.gd e passage.gd.
global uniform vec3 player_focus;
global uniform float torchlight;

uniform vec3 color : source_color = vec3(0.13, 0.15, 0.14);
uniform vec3 pitch_color : source_color = vec3(0.035, 0.042, 0.045);
/** Comprimento da passagem e até onde a luz do dia entra, em metros. */
uniform float length_total = 80.0;
uniform float depth = 8.0;
/** O quanto escurece perto das bocas, visto de longe e de perto. */
uniform float far_strength = 0.8;
uniform float near_strength = 0.3;
/** No breu, sem tocha. */
uniform float pitch_strength = 0.985;
/** Alcance da tocha: até onde se vê bem e onde tudo some, em metros. */
uniform float torch_near = 2.5;
uniform float torch_far = 11.0;

varying vec3 place;
varying vec3 world;
/** 1 com a câmera lá fora, 0 já dentro do túnel. */
varying float outside;

void vertex() {
	place = VERTEX;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float eye = -(inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).z;
	outside = 1.0 - smoothstep(-1.0, 5.0, min(eye, length_total - eye));
}

void fragment() {
	// Uma borda torta: a luz entra mais longe em uns pontos do que em outros.
	float uneven = sin(place.x * 2.3 + place.y * 1.7) * 0.05 + sin(place.y * 4.1 - place.z * 1.3) * 0.03;
	// O alto escurece antes do chão, que recebe a luz do céu.
	float from_mouth = min(-place.z, length_total + place.z);
	float inside = from_mouth / depth + uneven + place.y * 0.035;
	float dark = smoothstep(-0.1, 1.15, inside);
	// Perto da câmera o véu se abre: os olhos se acostumam.
	float away = smoothstep(2.0, 9.0, -VERTEX.z);
	// De fora, à luz do dia, o breu chega aos poucos: de uma vez, a boca
	// pareceria um recorte preto na pedra.
	float pitch = mix(smoothstep(0.55, 1.5, inside), smoothstep(0.5, 3.2, inside) * 0.85, outside);
	float lit = torchlight * (1.0 - smoothstep(torch_near, torch_far, distance(world, player_focus)));
	ALBEDO = mix(color, pitch_color, pitch);
	ALPHA = mix(dark * mix(near_strength, far_strength, away), pitch_strength, pitch) * (1.0 - lit * 0.95);
}
