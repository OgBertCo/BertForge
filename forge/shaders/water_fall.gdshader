shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, unshaded;
// Water pouring down (WaterFX.Pour). UV.x across, UV.y seconds since it left the spout.

uniform vec3 water : source_color = vec3(0.37, 0.71, 0.8);
uniform vec3 foam : source_color = vec3(0.92, 0.97, 1.0);
uniform bool drawn = false;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }

void fragment() {
	float lanes = drawn ? 7.0 : 16.0;
	float lane = floor(UV.x * lanes);
	float run = UV.y * 7.0 - TIME * 7.0 + hash(vec2(lane, 3.0)) * 9.0;
	float cut = drawn ? 0.62 : 0.45;
	float streak = step(cut, hash(vec2(lane, floor(run))));
	float side = step(abs(UV.x - 0.5), 0.5 - 0.1 * hash(vec2(floor(run * 2.0), step(0.5, UV.x))));
	ALBEDO = mix(water, foam, streak);
	ALPHA = side * mix(0.6, 0.92, streak);
}
