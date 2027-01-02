shader_type spatial;
// The shell of light round something that is about to throw everybody off (SpaceKeeper, BERT-FORGE §10.19).
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 color : source_color = vec4(0.45, 0.8, 1.0, 1.0);
uniform float power = 0.5;

void fragment() {
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float lines = step(0.94, fract(UV.y * 18.0)) + step(0.94, fract(UV.x * 24.0));
	ALBEDO = color.rgb * (pow(edge, 3.0) * 2.0 + lines * 0.7) * power;
	ALPHA = clamp((pow(edge, 2.0) + lines * 0.5) * power, 0.0, 1.0);
}
