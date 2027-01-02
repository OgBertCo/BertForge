shader_type spatial;
// A beam of light on a cylinder along y, one metre long and wide before it's scaled (SpaceKeeper, BERT-FORGE §10.19).
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.3, 0.16, 1.0);
uniform float power = 1.0;
uniform float long = 60.0;          // metres

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float core = smoothstep(0.55, 1.0, facing);
	float waves = 0.82 + 0.18 * sin(UV.y * long * 2.2 + TIME * 60.0) * sin(UV.y * long * 0.7 + TIME * 23.0);
	ALBEDO = (color.rgb * 2.4 * smoothstep(0.0, 0.7, facing) + vec3(1.0, 0.86, 0.7) * core * 3.0) * waves * power;
	ALPHA = clamp(smoothstep(0.0, 0.6, facing) * power, 0.0, 1.0);
}
