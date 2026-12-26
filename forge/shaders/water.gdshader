shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, specular_schlick_ggx;
// BERT-FORGE §10.9: a level's water. A gentle swell, ripples that run with the current, foam where it meets
// something, a sheen at a flat angle. Painted on the same 1/16 m texels as the walls (pixel_surface).
// UV.x: 0 at the edge .. 1 out in the open; UV.y: how deep, 0 .. 1; UV2: the current, m/s in x and z.

uniform vec3 deep : source_color = vec3(0.11, 0.36, 0.55);
uniform vec3 shallow : source_color = vec3(0.37, 0.71, 0.8);
uniform vec3 foam : source_color = vec3(0.92, 0.97, 1.0);
uniform float murk = 0.5;          // 0 clear .. 1 thick
uniform float glow = 0.0;
uniform float swell = 0.022;       // metres

varying vec3 wpos;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float height(vec2 p, float t) {
	return sin(p.x * 2.1 + t * 1.3) * 0.5 + sin(p.y * 1.7 - t * 1.1) * 0.5 + sin((p.x + p.y) * 3.3 + t * 2.1) * 0.25;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = swell * UV.x;                     // the edge holds still
	VERTEX.y += height(wpos.xz, TIME) * k;
}

// two layers of ripples, carried along for a while and swapped before they stretch
float ripples(vec2 p, vec2 flow, float t) {
	float a = fract(t * 0.4);
	float b = fract(t * 0.4 + 0.5);
	vec2 pa = p - flow * a * 2.5;
	vec2 pb = p - flow * b * 2.5 + 31.7;
	float na = noise(pa * 1.9 + t * vec2(0.25, 0.17)) * 0.6 + noise(pa * 4.3 - t * vec2(0.3, -0.36)) * 0.4;
	float nb = noise(pb * 1.9 + t * vec2(0.25, 0.17)) * 0.6 + noise(pb * 4.3 - t * vec2(0.3, -0.36)) * 0.4;
	return mix(na, nb, abs(a * 2.0 - 1.0));
}

void fragment() {
	vec2 p = (floor(wpos.xz * 16.0 + 0.001) + 0.5) / 16.0;
	float n = ripples(p, UV2, TIME);
	float e = 1.0 / 16.0;
	vec3 bend = vec3(n - ripples(p + vec2(e, 0.0), UV2, TIME), 0.0, n - ripples(p + vec2(0.0, e), UV2, TIME)) * 1.6;
	vec3 up = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(up + (VIEW_MATRIX * vec4(bend, 0.0)).xyz * (FRONT_FACING ? 1.0 : -1.0));
	float sheen = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float speed = length(UV2);
	vec3 col = mix(shallow, deep, clamp(UV.y * 1.15 - 0.1, 0.0, 1.0));
	col *= 0.86 + 0.28 * step(0.52, n);          // two tones, like everything else here
	// foam: a ragged line at the edge, flecks on a current
	float line = step(UV.x, 0.16 + 0.22 * n);
	float flecks = step(0.79 - min(speed, 4.0) * 0.045, n) * step(0.3, speed);
	float f = max(line, flecks * 0.8);
	col = mix(col, foam, f * 0.85);
	ALBEDO = col;
	EMISSION = col * glow;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
	ALPHA = clamp(mix(0.38, 0.62, murk) + UV.y * mix(0.2, 0.45, murk) + sheen * 0.3 + f * 0.4, 0.0, 0.97);
}
