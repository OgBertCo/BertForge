shader_type spatial;
render_mode unshaded, shadows_disabled;
// A lamp on something huge (BERT-FORGE §10.19, HullKit's "blink"): lights up, and dies down again.

uniform vec4 color : source_color = vec4(1.0, 0.2, 0.15, 1.0);
uniform float energy = 4.0;
uniform float every = 2.4;       // seconds
uniform float ahead = 0.0;       // 0..1, so that they don't all blink at once

void fragment() {
	float t = fract(TIME / every + ahead);
	float on = smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.1, 0.38, t));
	ALBEDO = color.rgb * (0.12 + on * energy);
}
