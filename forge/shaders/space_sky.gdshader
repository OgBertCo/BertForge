shader_type sky;
// Out in space (BERT-FORGE §10.19): stars, a band of glowing gas, the sun, and a planet with rings if the level has one.

uniform float stars = 1.0;
uniform vec4 glow_a : source_color = vec4(0.23, 0.12, 0.42, 1.0);
uniform vec4 glow_b : source_color = vec4(0.06, 0.29, 0.42, 1.0);
uniform float glow = 1.0;
uniform vec4 sun_color : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform vec3 planet_at = vec3(0.0, 0.0, -1.0);
uniform float planet_size = 0.0;
uniform vec4 planet_color : source_color = vec4(0.79, 0.54, 0.32, 1.0);
uniform vec4 planet_color_b : source_color = vec4(0.48, 0.29, 0.23, 1.0);
uniform float rings = 1.0;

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

float clouds(vec3 p) {
	return noise3(p) * 0.55 + noise3(p * 2.1 + 7.0) * 0.28 + noise3(p * 4.3 + 3.0) * 0.17;
}

// one layer: a star in some of the cells, smaller than its cell so that it's never cut off
float star_layer(vec3 d, float cells, float share) {
	vec3 p = d * cells;
	vec3 c = floor(p);
	float h = h31(c + 11.0);
	if (h > share) return 0.0;
	vec3 at = c + 0.3 + 0.4 * vec3(h31(c + 1.0), h31(c + 2.0), h31(c + 3.0));
	float off = length(cross(d, normalize(at))) * cells;
	float big = 0.05 + 0.11 * pow(h31(c + 5.0), 6.0);
	return smoothstep(big, big * 0.35, off) * (0.35 + 0.65 * h31(c + 6.0));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 c = vec3(0.004, 0.005, 0.011);
	vec3 axis = normalize(vec3(0.35, 0.86, 0.38));
	float band = exp(-pow(dot(d, axis) * 2.3, 2.0));
	float g = clouds(d * 2.6 + 4.0);
	float g2 = clouds(d * 5.2 + 19.0);
	float lit = smoothstep(0.36, 0.85, g) * (0.35 + 0.65 * band);
	lit = floor(lit * 14.0 + h31(floor(d * 260.0)) * 0.9) / 14.0;
	c += mix(glow_a.rgb, glow_b.rgb, smoothstep(0.3, 0.7, g2)) * lit * 0.42 * glow;
	float dark = smoothstep(0.5, 0.8, g2) * band;
	float s = star_layer(d, 62.0, 0.13) + star_layer(d, 118.0, 0.10) * 0.7 + star_layer(d, 200.0, 0.14 + 0.2 * band) * 0.45;
	vec3 tone = mix(vec3(1.0, 0.86, 0.72), vec3(0.74, 0.86, 1.0), h31(floor(d * 62.0) + 9.0));
	c += tone * s * stars * (1.0 - dark * 0.6) * 1.5;

	if (planet_size > 0.0) {
		float a = acos(clamp(dot(d, planet_at), -1.0, 1.0)) / planet_size;
		vec3 up = normalize(vec3(0.25, 1.0, 0.1));
		vec3 px = normalize(cross(up, planet_at));
		vec3 py = cross(planet_at, px);
		vec2 q = vec2(dot(d, px), dot(d, py)) / sin(planet_size);
		if (a < 1.0) {
			float z = sqrt(max(1.0 - dot(q, q), 0.0));
			vec3 n = normalize(px * q.x + py * q.y - planet_at * z);
			float light = LIGHT0_ENABLED ? dot(n, LIGHT0_DIRECTION) : 0.5;
			float bands = noise3(vec3(q.y * 9.0 + noise3(vec3(q * 4.0, 2.0)) * 0.9, 3.0, 1.0));
			vec3 body = mix(planet_color.rgb, planet_color_b.rgb, floor(bands * 6.0) / 6.0);
			float steps = floor(clamp(light * 1.25 + 0.08, 0.0, 1.0) * 9.0 + h31(floor(d * 420.0)) * 0.8) / 9.0;
			c = body * (0.012 + steps * 0.72);
			c += planet_color.rgb * pow(1.0 - z, 3.0) * clamp(light + 0.3, 0.0, 1.0) * 0.5;
		}
		if (rings > 0.5) {
			vec2 r = vec2(q.x, q.y * 4.2 + q.x * 0.35);
			float far = length(r);
			bool front = q.y * 4.2 + q.x * 0.35 < 0.0;
			if (far > 1.35 && far < 2.3 && (front || a >= 1.0) && dot(d, planet_at) > 0.0) {
				float gap = noise3(vec3(far * 22.0, 5.0, 8.0));
				float k = smoothstep(0.25, 0.6, gap) * smoothstep(1.35, 1.42, far) * smoothstep(2.3, 2.2, far) * 0.55;
				c = mix(c, mix(planet_color.rgb, vec3(0.8), 0.4) * 0.5, k);
			}
		}
	}
	if (LIGHT0_ENABLED) {
		float to = dot(d, LIGHT0_DIRECTION);
		float off = acos(clamp(to, -1.0, 1.0));
		c += sun_color.rgb * (smoothstep(0.030, 0.026, off) * 6.0 + pow(max(to, 0.0), 900.0) * 1.2 + pow(max(to, 0.0), 40.0) * 0.06);
	}
	COLOR = c;
}
