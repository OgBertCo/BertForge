shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Fire out of a big engine (EngineCough): it shoots out of it, and tears off at the end.

uniform float grown = 1.0;
uniform float dying = 0.0;
uniform float sway = 0.12;
varying float along;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	along = 1.0 - UV.y * 2.0;
	along = clamp(1.0 - UV.y / 0.5, 0.0, 1.0);
	VERTEX.xz *= 1.0 + sway * sin(along * 14.0 - TIME * 30.0) * along;
}

void fragment() {
	float a = along;
	float n = noise2(vec2(UV.x * 18.0, a * 9.0 - TIME * 16.0)) * 0.65 + noise2(vec2(UV.x * 40.0, a * 20.0 - TIME * 26.0)) * 0.35;
	n = floor(n * 7.0) / 7.0;
	float end = mix(0.0, 1.0, grown);
	float k = smoothstep(end, end - 0.35, a) * smoothstep(dying * 1.1 - 0.1, dying * 1.1, a + 0.001);
	float body = clamp(n * 1.5 - a * 0.75 + 0.1, 0.0, 1.0) * k;
	ALBEDO = mix(vec3(0.25, 0.55, 1.0), vec3(1.0, 0.95, 0.85), smoothstep(0.45, 0.9, body)) * 1.6;
	ALPHA = body * 0.85;
}
