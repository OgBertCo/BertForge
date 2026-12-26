shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, unshaded, fog_disabled;
// BERT-FORGE §9.7, §10.9: water in the drawn look. Flat colour in steps, a white line where it meets
// something, a second thin one further out, and short strokes that drift with the current.
// UV and UV2 as in water.gdshader.

uniform vec3 deep : source_color = vec3(0.11, 0.36, 0.55);
uniform vec3 shallow : source_color = vec3(0.37, 0.71, 0.8);
uniform vec3 foam : source_color = vec3(0.92, 0.97, 1.0);
uniform float murk = 0.5;
uniform float glow = 0.0;

varying vec3 wpos;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// short level strokes: one per cell of a stretched grid, some of them missing
float strokes(vec2 p, float a) {
	float grown = smoothstep(0.0, 0.14, a) * (1.0 - smoothstep(0.46, 0.6, a));      // drawn, and rubbed out again
	vec2 g = p * vec2(0.9, 3.2);
	vec2 id = floor(g);
	vec2 f = fract(g);
	float r = hash(id + 3.0);
	float from = 0.1 + 0.3 * hash(id + 9.0);
	return step(0.72, r) * step(from, f.x) * step(f.x, from + (0.25 + 0.3 * r) * grown) * step(abs(f.y - 0.5), 0.09) * step(0.02, grown);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float t = TIME;
	float wob = noise(p * 2.2 + t * 0.35) * 0.22;
	float d = UV.y + (noise(p * 0.7 - t * 0.1) - 0.5) * 0.12;
	vec3 mid = mix(shallow, deep, 0.5);
	vec3 col = d < 0.16 ? shallow : (d < 0.6 ? mid : deep);
	float a = fract(t * 0.25);
	float b = fract(t * 0.25 + 0.5);
	vec2 drift = vec2(0.12, 0.0) + UV2;
	float s = max(strokes(p - drift * a * 4.0, a), strokes(p - drift * b * 4.0 + 17.3, b));
	float line = step(UV.x, 0.14 + wob) + step(abs(UV.x - 0.52 - wob), 0.035);
	float f = clamp(line + s * step(0.6, UV.x), 0.0, 1.0);
	col = mix(col, foam, f);
	ALBEDO = col * (1.0 + glow);
	ALPHA = clamp(mix(0.62, 0.86, murk) + f * 0.4, 0.0, 1.0);
}
