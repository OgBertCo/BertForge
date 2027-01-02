shader_type spatial;
// An asteroid (SpaceRocks): every block a little different, with grains on it and veins of something else here and there. It's
// painted in its own space, so that it can tumble.

uniform float block = 0.5;
uniform vec4 stone : source_color = vec4(0.46, 0.43, 0.42, 1.0);
uniform vec4 stone_b : source_color = vec4(0.33, 0.30, 0.31, 1.0);
uniform vec4 vein : source_color = vec4(0.50, 0.36, 0.28, 1.0);
varying vec3 o;
varying vec3 on;

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	o = VERTEX;
	on = NORMAL;
}

void fragment() {
	vec3 inside = o - on * block * 0.25;
	vec3 cell = floor(inside / block + 200.0);
	float h = h31(cell);
	vec3 c = mix(stone.rgb, stone_b.rgb, h * 0.75);
	float big = noise3(cell * 0.21 + 3.0);
	c = mix(c, vein.rgb, smoothstep(0.66, 0.74, big) * (0.5 + 0.5 * h));
	c *= mix(0.82, 1.12, noise3(cell * 0.13 + 40.0));
	float near = 1.0 - smoothstep(18.0, 70.0, -VERTEX.z);
	if (near > 0.0) {
		float g = h31(floor(inside * 8.0 + 900.0) + floor(on + 2.0) * 31.0);
		float g4 = h31(floor(inside * 2.0 + 700.0));
		c *= 1.0 + ((g - 0.5) * 0.16 + (g4 - 0.5) * 0.12) * near;
	}
	ALBEDO = c * COLOR.rgb * COLOR.rgb;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
