shader_type sky;
// A drawn sky for Chibi no Americano levels (BERT-FORGE §9.7): a few flat bands of colour, a flat sun
// where the level's sun is, and long clouds that hardly move.

uniform vec3 top : source_color = vec3(0.44, 0.50, 0.75);
uniform vec3 horizon : source_color = vec3(1.0, 0.75, 0.51);
uniform vec3 ground : source_color = vec3(0.85, 0.60, 0.44);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.80);
uniform float sun_size = 0.055;
uniform float clouds = 0.5;             // 0 = a clear sky
uniform float overcast = 0.0;           // weather (§10.14): no sun to be seen, and clouds of the sky's own colour
uniform float bands = 7.0;
uniform float stars = 0.0;              // a night sky: how many, 0 to 1
uniform vec4 cloud_color : source_color = vec4(1.0, 1.0, 1.0, 0.0);     // see-through: made up from the sun and the horizon

float h11(float p) {
	return fract(sin(p * 127.1) * 43758.5453);
}

// one long flat cloud: rounded lumps along a straight base
float cloud(vec2 p, float seed) {
	float w = 0.16 + 0.20 * h11(seed);
	if (abs(p.x) > w || p.y < 0.0) return 0.0;
	float edge = 1.0 - (p.x / w) * (p.x / w);
	float lumps = 0.55 + 0.45 * abs(sin(p.x * (24.0 + 12.0 * h11(seed + 1.0)) + seed * 7.0));
	return step(p.y, 0.030 * sqrt(edge) * lumps * (0.6 + h11(seed + 2.0)));
}

void sky() {
	float y = EYEDIR.y;
	float k = pow(clamp(y / 0.75, 0.0, 1.0), 0.7);
	k = floor(k * bands + 0.5) / bands;
	vec3 col = mix(horizon, top, k);
	if (LIGHT0_ENABLED) {
		float a = acos(clamp(dot(EYEDIR, LIGHT0_DIRECTION), -1.0, 1.0));
		col = mix(col, mix(col, sun_color, 0.30), step(a, sun_size * 3.2) * (1.0 - overcast));
		col = mix(col, mix(col, sun_color, 0.45), step(a, sun_size * 1.9) * (1.0 - overcast));
		col = mix(col, sun_color, step(a, sun_size) * (1.0 - overcast));
	}
	if (stars > 0.0 && y > 0.05) {
		// a sheet overhead, cut into squares with one dot in some of them
		vec2 p = EYEDIR.xz / (y + 0.45) * 26.0;
		vec2 c = floor(p);
		float s = h11(c.x * 0.37 + c.y * 5.13);
		vec2 at = vec2(0.25 + 0.5 * h11(s + 1.0), 0.25 + 0.5 * h11(s + 2.0));
		float big = 0.035 + 0.05 * h11(s + 3.0);
		float lit_ = step(s, 0.30 * stars) * step(length(p - c - at), big) * smoothstep(0.05, 0.25, y) * (1.0 - overcast);
		col = mix(col, vec3(1.0, 0.95, 0.85), lit_ * (0.65 + 0.35 * sin(TIME * (0.6 + s * 6.0) + s * 40.0)));
	}
	if (clouds > 0.0 && y > 0.0) {
		vec3 lit = mix(mix(mix(sun_color, horizon, 0.35), cloud_color.rgb, cloud_color.a), mix(horizon, top, 0.5) * 0.93, min(overcast * 1.4, 1.0));
		float az = atan(EYEDIR.x, EYEDIR.z);
		for (int i = 0; i < 14; i++) {
			float s = float(i) + 3.0;
			if (h11(s + 9.0) > 0.35 + clouds) continue;
			float at = h11(s) * TAU - PI + TIME * 0.0012 * (0.5 + h11(s + 4.0));
			float dx = mod(az - at + PI, TAU) - PI;
			float h = 0.07 + 0.32 * h11(s + 5.0);
			col = mix(col, lit, cloud(vec2(dx, y - h), s) * 0.85);
		}
	}
	COLOR = y < 0.0 ? mix(horizon, ground, clamp(-y * 12.0, 0.0, 1.0)) : col;
}
