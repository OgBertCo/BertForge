shader_type spatial;
render_mode unshaded, depth_test_disabled, shadows_disabled, cull_back;
// The shape of someone behind a wall (forge/actor/sensed.gd): drawn only where something solid is in
// the way, never on top of a body in plain view.

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 color : source_color = vec4(1.0, 0.30, 0.20, 1.0);
uniform float strength = 0.0;
uniform vec3 middle;                 // of the body, in the world: nobody hides behind their own hat

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float wall = -v.z / v.w;
	float hidden = step(wall + 0.5, -(VIEW_MATRIX * vec4(middle, 1.0)).z);
	// brighter towards the edges, so it reads as a figure and not a stain
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = color.rgb;
	ALPHA = hidden * strength * mix(0.30, 0.95, smoothstep(0.25, 0.85, rim));
}
