shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// The wall of a ClosingRing (BERT-FORGE §16.5): thin bands that rise, brightest at the ground, seen from both sides.

uniform vec4 color : source_color = vec4(0.7, 0.36, 1.0, 1.0);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float up = clamp(world.y / 110.0, 0.0, 1.0);
	float band = fract(world.y / 7.0 - TIME * 0.22);
	float line = smoothstep(0.86, 0.95, band) * (1.0 - smoothstep(0.95, 1.0, band));
	float foot = exp(-max(world.y, 0.0) * 0.28);
	float near = 1.0 - smoothstep(4.0, 40.0, length(world - CAMERA_POSITION_WORLD));
	ALBEDO = color.rgb * (0.85 + line * 0.9 + foot * 0.7);
	ALPHA = clamp((0.2 + line * 0.38 + foot * 0.4 + near * 0.08) * (1.0 - up * up), 0.0, 0.85);
}
