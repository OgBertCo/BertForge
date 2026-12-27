shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, shadows_disabled, depth_draw_never;
// Where the drops land (BERT-FORGE §10.14): on whatever is highest in a cell, ground, water, roof or the top of a wall.

uniform bool drawn = false;
uniform float t = 0.0;
uniform vec4 color : source_color = vec4(0.8, 0.87, 0.93, 1.0);
uniform sampler2D sky_top : filter_nearest, repeat_disable;
uniform vec2 sky_size = vec2(1.0);
uniform float sky_ground = 0.0;

varying float v_k;
varying float v_a;

float h11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float top_at(vec2 xz) {
	vec2 c = floor(xz / 3.0);
	if (c.x < 0.0 || c.y < 0.0 || c.x >= sky_size.x || c.y >= sky_size.y) return sky_ground;
	return texelFetch(sky_top, ivec2(c), 0).r;
}

void vertex() {
	float id = float(INSTANCE_ID);
	float ph = t / 0.34 + h11(id * 1.31 + 91.0);
	float go = floor(ph);
	v_k = fract(ph);
	float span = 22.0;
	vec2 at = vec2(h11(id + 1.7 + go * 7.13), h11(id * 0.77 + 311.0 + go * 3.71)) * span;
	vec2 lo = CAMERA_POSITION_WORLD.xz - INV_VIEW_MATRIX[2].xz * span * 0.3 - span * 0.5;
	at = lo + mod(at - lo, span);
	vec3 p = vec3(at.x, top_at(at), at.y);
	float far = length(CAMERA_POSITION_WORLD - p);
	v_a = 1.0 - smoothstep(span * 0.4, span * 0.75, far);
	float s = (drawn ? 0.2 : 0.17) * (p.y < -15.0 ? 0.0 : 1.0);
	vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	VERTEX = (VIEW_MATRIX * vec4(p + side * VERTEX.x * s + vec3(0.0, 1.0, 0.0) * (VERTEX.y + 0.5) * s * 0.7, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	// three drops flying up and out, on a small grid
	vec2 g = drawn ? UV : (floor(UV * 9.0) + 0.5) / 9.0;
	float up = 1.0 - g.y;
	float hit = 0.0;
	for (int i = -1; i <= 1; i++) {
		vec2 c = vec2(0.5 + float(i) * (0.12 + 0.30 * v_k), 4.0 * v_k * (1.0 - v_k) * (i == 0 ? 0.85 : 0.55));
		hit = max(hit, step(length((vec2(g.x, up) - c) * vec2(1.0, 0.8)), drawn ? 0.085 : 0.075));
	}
	if (hit < 0.5) discard;
	ALBEDO = color.rgb;
	ALPHA = (drawn ? 0.9 : 0.55) * v_a * (1.0 - v_k * 0.6);
}
