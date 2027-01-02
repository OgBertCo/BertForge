shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, specular_schlick_ggx;
// The glass of an Exoframe (BERT-FORGE §4.16): next to nothing from the front, more of it round the edge, and a streak of light.

uniform vec4 tint : source_color = vec4(0.62, 0.89, 1.0, 1.0);

void fragment() {
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.6);
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 o = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	float streak = step(0.93, fract((o.x + o.y * 0.6) * 0.9 + 0.3)) * step(0.0, o.y);
	ALBEDO = tint.rgb;
	ROUGHNESS = 0.05;
	METALLIC = 0.0;
	SPECULAR = 0.9;
	EMISSION = tint.rgb * (edge * 0.10 + streak * 0.06);
	ALPHA = 0.05 + edge * 0.20 + streak * 0.10;
}
