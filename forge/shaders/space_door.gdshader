shader_type spatial;
// A leaf of a SpaceDoor: plates with hazard stripes along the edge where the two meet, and a lamp that says whether it's open.
// Its texels are 1/16 m, like those of the walls.

uniform vec3 half_size = vec3(2.0, 4.0, 0.4);
uniform float side = 1.0;
uniform vec4 paint : source_color = vec4(0.54, 0.42, 0.23, 1.0);
uniform vec4 lit : source_color = vec4(1.0, 0.35, 0.24, 1.0);
varying vec3 o;
varying vec3 on;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	o = VERTEX;
	on = NORMAL;
}

void fragment() {
	vec2 uv = abs(on.z) > 0.5 ? o.xy : (abs(on.y) > 0.5 ? o.xz : o.zy);
	vec2 t = floor(uv * 16.0 + 0.001);
	float n = h21(t);
	vec3 c = mix(paint.rgb, paint.rgb * 0.7, step(0.8, n) * 0.5 + h21(floor(t / 6.0)) * 0.3);
	vec2 s = mod(t, 32.0);
	if (s.x < 1.0 || s.y < 1.0) c *= 0.5;
	float edge = half_size.x + o.x * side;          // from where the leaves meet
	if (abs(on.z) > 0.5 && edge < 0.9) {
		c = mod(floor((t.x + t.y) / 6.0), 2.0) < 1.0 ? vec3(0.66, 0.42, 0.05) : vec3(0.03, 0.03, 0.035);
		if (edge < 0.2 && abs(o.y) < half_size.y * 0.7) EMISSION = lit.rgb * 2.0;
	}
	ALBEDO = c;
	ROUGHNESS = 0.6;
	METALLIC = 0.35;
}
