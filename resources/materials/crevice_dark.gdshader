// A escuridão da fenda: um véu sobre a pedra, que engrossa aos poucos da boca
// para o fundo. Cobre também a névoa, que clarearia o escuro.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 color : source_color = vec3(0.13, 0.15, 0.14);
/** Comprimento da passagem, em metros. */
uniform float depth = 8.0;
/** O quanto o fundo escurece, visto de longe e de perto. */
uniform float far_strength = 0.8;
uniform float near_strength = 0.3;

varying vec3 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	// Uma borda torta: a luz entra mais longe em uns pontos do que em outros.
	float uneven = sin(place.x * 2.3 + place.y * 1.7) * 0.05 + sin(place.y * 4.1 - place.z * 1.3) * 0.03;
	// O alto escurece antes do chão, que recebe a luz do céu.
	float inside = -place.z / depth + uneven + place.y * 0.035;
	float dark = smoothstep(-0.1, 1.15, inside);
	// Perto da câmera o véu se abre: os olhos se acostumam, e a tocha ilumina.
	float away = smoothstep(2.0, 9.0, -VERTEX.z);
	ALBEDO = color;
	ALPHA = dark * mix(near_strength, far_strength, away);
}
