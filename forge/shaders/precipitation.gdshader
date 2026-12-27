shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, shadows_disabled, depth_draw_never;
// Rain, snow and sand (BERT-FORGE §10.14). A box of drops that goes along with the camera: each has a place of its own in
// the world and comes round again at the other side. The height of whatever is over a cell stops them, so it's dry indoors.

uniform int what = 0;                   // 0 rain  1 snow  2 sand
uniform bool drawn = false;             // for Chibi no Americano: flat, round, no see-through
uniform float t = 0.0;
uniform vec2 wind = vec2(0.0);
uniform vec4 color : source_color = vec4(0.75, 0.82, 0.9, 1.0);
uniform sampler2D sky_top : filter_nearest, repeat_disable;
uniform vec2 sky_size = vec2(1.0);
uniform float sky_ground = 0.0;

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
	vec4 h = vec4(h11(id + 1.7), h11(id * 1.31 + 91.0), h11(id * 0.77 + 311.0), h11(id * 1.93 + 577.0));
	vec3 box = what == 0 ? vec3(30.0, 18.0, 30.0) : (what == 1 ? vec3(26.0, 13.0, 26.0) : vec3(30.0, 9.0, 30.0));
	vec3 vel;
	if (what == 0) vel = vec3(wind.x, -21.0, wind.y);
	else if (what == 1) vel = vec3(wind.x * 0.9, -1.9, wind.y * 0.9);
	else vel = vec3(wind.x * 1.5, -0.7, wind.y * 1.5);
	vel *= 0.8 + 0.4 * h.w;
	vec3 p = h.xyz * box + vel * t;
	if (what == 1) p.xz += vec2(sin(t * (0.8 + h.w) + h.x * 30.0), cos(t * (0.7 + h.z) + h.y * 30.0)) * 0.35;
	if (what == 2) p.y += sin(t * (1.0 + h.w * 2.0) + h.x * 30.0) * 0.3;
	vec3 ahead = -INV_VIEW_MATRIX[2].xyz * vec3(1.0, 0.25, 1.0) * box.x * 0.3;
	vec3 lo = CAMERA_POSITION_WORLD + ahead - box * 0.5;
	p = lo + mod(p - lo, box);
	vec3 to = CAMERA_POSITION_WORLD - p;
	float far = length(to);
	vec3 up;
	vec3 side;
	float w;
	float l;
	if (what == 1) {
		side = INV_VIEW_MATRIX[0].xyz;
		up = INV_VIEW_MATRIX[1].xyz;
		w = (drawn ? 0.075 : 0.042) * (0.6 + 0.8 * h.w);
		l = w;
	} else {
		up = normalize(vel);
		side = normalize(cross(up, to / max(far, 0.01)));
		w = what == 0 ? (drawn ? 0.024 : 0.014) : (drawn ? 0.035 : 0.022);
		l = what == 0 ? 0.55 + 0.35 * h.w : 0.16 + 0.5 * h.w;
	}
	w = max(w, far * 0.0011);               // never thinner than a pixel or so, or it flickers
	v_a = (what == 1 ? smoothstep(0.5, 1.6, far) : smoothstep(1.0, 3.2, far)) * (1.0 - smoothstep(box.x * 0.55, box.x * 0.8, far));
	if (p.y < top_at(p.xz) || v_a <= 0.0) {
		w = 0.0;
		l = 0.0;
	}
	VERTEX = (VIEW_MATRIX * vec4(p + side * VERTEX.x * w + up * VERTEX.y * l, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	if (what == 1 && drawn && length(UV - 0.5) > 0.5) discard;
	ALBEDO = color.rgb;
	float a = what == 0 ? 0.42 : (what == 1 ? 0.95 : 0.6);
	if (drawn) a = what == 0 ? 0.75 : 1.0;
	else if (what == 0) a *= 1.0 - abs(UV.y - 0.5) * 1.4;
	ALPHA = a * v_a;
}
