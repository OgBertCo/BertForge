shader_type canvas_item;
// What the weather does to the edges of the screen (BERT-FORGE §7.15): ice from the corners in when it's cold, a glow when it's hot.

uniform float cold = 0.0;               // 0..1
uniform float heat = 0.0;
uniform vec2 size = vec2(1280.0, 720.0);

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 g = floor(UV * size / (size.y / 180.0));          // big square pixels, like everything else
	vec2 p = g / vec2(180.0 * size.x / size.y, 180.0);
	vec2 e = abs(p - 0.5) * 2.0;
	float edge = max(pow(e.x, 3.0), pow(e.y, 3.0)) * 0.75 + e.x * e.y * 0.55;
	float n = vnoise(g * 0.11) * 0.6 + vnoise(g * 0.31) * 0.25 + h21(g) * 0.15;
	float ice = smoothstep(0.0, 0.35, edge + n * 0.45 - (1.45 - cold * 0.52)) * step(0.001, cold);
	float glow = smoothstep(0.35, 1.3, edge) * heat * (0.8 + 0.2 * sin(TIME * 1.7));
	vec3 c = mix(vec3(1.0, 0.42, 0.10), vec3(0.80, 0.91, 1.0), step(0.001, ice));
	COLOR = vec4(c, max(ice * 0.75, glow * 0.4));
}
