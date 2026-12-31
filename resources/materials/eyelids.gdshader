shader_type canvas_item;
/** Pálpebras: escurece por cima e por baixo e embaça o que se vê. */

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
/** 0 = olhos fechados; 1 = abertos. */
uniform float open : hint_range(0.0, 1.0) = 0.0;
/** Nível de embaçado: 0 = nítido. */
uniform float blur : hint_range(0.0, 5.0) = 0.0;

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	// A fenda é mais estreita nos cantos, como a de um olho.
	float gap = open * 1.7 * (1.0 - 0.35 * at.x * at.x);
	float light = smoothstep(gap, gap - 0.35 * min(open * 4.0, 1.0) - 0.001, abs(at.y));
	COLOR = vec4(textureLod(screen, SCREEN_UV, blur).rgb * light * step(0.001, open), 1.0);
}
