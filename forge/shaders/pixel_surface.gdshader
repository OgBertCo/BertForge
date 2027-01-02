shader_type spatial;
// BERT-FORGE §9.6: level surfaces painted by a triplanar pixel shader, quantised to 1/16 m texels
// so walls look hand-pixelled and line up with the 0.05 m prop voxels. The pattern list is the
// engine's texture library: add patterns per game as new branches.
//  0 concrete  1 tiles  2 planks  3 brick  4 lab panels  5 tread plate  6 grate  7 carpet
//  8 hazard stripes  9 padding  10 checker  11 corrugated  12 ceiling panels  13 grass  14 dirt  16 rock

uniform int pattern = 0;
uniform vec4 color_a : source_color = vec4(0.55, 0.56, 0.6, 1.0);
uniform vec4 color_b : source_color = vec4(0.42, 0.43, 0.47, 1.0);
uniform vec4 accent : source_color = vec4(0.2, 0.85, 1.0, 1.0);
uniform float grime = 0.35;
uniform float rough = 0.85;
uniform float metal = 0.0;
uniform float accent_glow = 0.0;
uniform float band_h = 0.0;       // a band low on walls in color_b (metres)
uniform float stripes = 0.0;      // hazard stripes on the band
uniform float storey = 4.5;
uniform float texel = 16.0;
uniform float scale = 1.0;        // so many times as big: the plates of something huge (HullKit)
uniform float plates = 0.0;       // and, over that, plates so many metres high, each a little different: what one sees of it from far off
uniform float sink = 0.0;         // pits: this many metres down it has faded into `deep`
uniform vec4 deep : source_color = vec4(0.02, 0.02, 0.03, 1.0);
uniform float deep_glow = 0.0;
uniform sampler2D sky_top : filter_nearest, repeat_disable;     // weather (§10.14): how high the highest thing over each cell is
uniform vec2 sky_size = vec2(0.0);        // in cells; 0 = this level has none
uniform float sky_ground = 0.0;
uniform float wet = 0.0;                  // how wet the ground under the sky is
uniform float patter = 0.0;               // how hard it rains on it just now
uniform float cover = 0.0;                // how much of it lies under snow, or sand
uniform vec4 cover_color = vec4(0.9, 0.93, 0.98, 1.0);

varying vec3 wpos;
varying vec3 wnorm;
varying float lift;                       // hilly land (§10.16): how high the ground under this wall is
#ifdef EDGE
varying vec2 kinds;                       // how much of the second kind of ground there is here; is this that one?
#endif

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

float top_at(vec2 xz) {
	vec2 c = floor(xz / 3.0);
	if (c.x < 0.0 || c.y < 0.0 || c.x >= sky_size.x || c.y >= sky_size.y) return sky_ground;
	return texelFetch(sky_top, ivec2(c), 0).r;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	lift = UV.y;
#ifdef EDGE
	kinds = COLOR.rg;
#endif
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / vec3(1.055), vec3(2.4)), c / vec3(12.92), lessThan(c, vec3(0.04045)));
}

void fragment() {
	vec3 an = abs(wnorm);
	bool is_floor = an.y > 0.6;
	vec2 uv;
	if (is_floor) {
		uv = wpos.xz;
	} else if (an.x > an.z) {
		uv = vec2(wpos.z, wpos.y - lift);
	} else {
		uv = vec2(wpos.x, wpos.y - lift);
	}
	uv /= scale;
	// nudge so texel edges never sit exactly on a face edge (no shimmer)
	vec2 t = floor(uv * texel + 0.001);
	float n = h21(t);
	float n4 = h21(floor(t / 4.0) + 17.0);
#ifdef EDGE
	float rag = vnoise((t + 0.5) / texel * 0.9) * 0.5 + n4 * 0.35 + n * 0.15;
#ifdef NEAT
	rag = 0.5 + (rag - 0.5) * 0.18;
#endif
	if ((kinds.x > 0.18 + 0.64 * rag) != (kinds.y > 0.5)) discard;
#endif
	vec3 a = color_a.rgb;
	vec3 b = color_b.rgb;
	vec3 col = a;
	float acc = 0.0;
	float r = rough;

	if (pattern == 0) {            // concrete: mottled slabs with seams every 1.5 m
		col = mix(a, b, n4 * 0.45 + step(0.82, n) * 0.35);
		vec2 s = mod(t, 24.0);
		if (s.x < 1.0 || s.y < 1.0) col = b * 0.8;
	} else if (pattern == 1) {     // tiles: 0.5 m tiles, 1-texel grout
		vec2 s = mod(t, 8.0);
		float tile = h21(floor(t / 8.0));
		col = mix(a, a * 0.92, tile);
		if (s.x < 1.0 || s.y < 1.0) col = b;
		r = rough * 0.6;
	} else if (pattern == 2) {     // planks: 0.25 m boards, staggered ends, grain
		float row = floor(t.y / 4.0);
		float off = h21(vec2(row, 3.0)) * 32.0;
		float px = mod(t.x + off, 32.0);
		col = mix(a, b, h21(vec2(row, floor((t.x + off) / 32.0))) * 0.6);
		col *= 0.92 + 0.08 * step(0.5, h21(vec2(t.x * 0.25, t.y)));
		if (mod(t.y, 4.0) < 1.0 || px < 1.0) col *= 0.6;
	} else if (pattern == 3) {     // brick: 8 x 4 texels, running bond
		float row = floor(t.y / 4.0);
		float px = mod(t.x + mod(row, 2.0) * 4.0, 8.0);
		col = mix(a, a * 0.8, h21(vec2(floor((t.x + mod(row, 2.0) * 4.0) / 8.0), row)));
		if (mod(t.y, 4.0) < 1.0 || px < 1.0) col = b;
	} else if (pattern == 4) {     // lab panels: 1 x 1.5 m, bevelled, accent light every other panel
		vec2 s = vec2(mod(t.x, 16.0), mod(t.y, 24.0));
		col = mix(a, a * 0.95, n * 0.3);
		if (s.x < 1.0 || s.y < 1.0) col = b * 0.7;
		else if (s.x < 2.0 || s.y < 2.0) col = a * 1.08;
		if (!is_floor && s.y > 10.0 && s.y < 12.0 && s.x > 3.0 && s.x < 13.0 && mod(floor(t.x / 16.0), 2.0) < 1.0) acc = 1.0;
		r = rough * 0.7;
	} else if (pattern == 5) {     // tread plate: raised diamonds on steel
		vec2 s = mod(t, 4.0);
		bool raised = (mod(floor(t.x / 4.0) + floor(t.y / 4.0), 2.0) < 1.0) ? (s.x == s.y) : (s.x == 3.0 - s.y);
		col = raised ? a * 1.25 : mix(a, b, n * 0.3);
		r = rough * 0.5;
	} else if (pattern == 6) {     // grate: dark holes in a steel grid
		vec2 s = mod(t, 3.0);
		col = (s.x < 1.0 || s.y < 1.0) ? a : b * 0.25;
	} else if (pattern == 7) {     // carpet: speckled with a border motif
		col = mix(a, b, step(0.6, n));
		vec2 s = mod(t, 16.0);
		if ((s.x == 7.0 || s.x == 8.0) && (s.y == 7.0 || s.y == 8.0)) col = accent.rgb;
	} else if (pattern == 8) {     // hazard stripes
		col = mod(floor((t.x + t.y) / 4.0), 2.0) < 1.0 ? a : accent.rgb;
	} else if (pattern == 9) {     // padding: quilted cushions
		vec2 s = mod(t, 8.0);
		float d = length(s - 3.5) / 5.0;
		col = mix(a, b, d);
		if (s.x < 1.0 && s.y < 1.0) col = b * 0.6;
	} else if (pattern == 10) {    // checker floor, 0.5 m squares
		col = mod(floor(t.x / 8.0) + floor(t.y / 8.0), 2.0) < 1.0 ? a : b;
		col *= 0.95 + n * 0.05;
		r = rough * 0.5;
	} else if (pattern == 11) {    // corrugated steel
		col = mix(a, b, step(1.0, mod(t.x, 3.0)) * 0.6);
		col *= 0.9 + n4 * 0.15;
	} else if (pattern == 12) {    // ceiling panels with lights
		vec2 s = mod(t, 24.0);
		col = a;
		if (s.x < 1.0 || s.y < 1.0) col = b;
		if (s.x > 8.0 && s.x < 16.0 && s.y > 10.0 && s.y < 14.0) acc = 1.0;
	} else if (pattern == 13) {    // grass
		col = mix(a, b, n * 0.6 + n4 * 0.4);
		if (n > 0.93) col = accent.rgb;
	} else if (pattern == 14) {    // dirt / gravel
		col = mix(a, b, n);
		if (n > 0.9) col *= 0.7;
	} else if (pattern == 16) {    // rock: big blotches in steps, with cracks between them
		float s = vnoise(t / vec2(22.0, 13.0)) * 0.7 + vnoise(t / 6.0) * 0.3;
		col = mix(a, b, floor(s * 5.0) / 4.0) * (0.95 + 0.07 * n);
		if (abs(fract(s * 5.0) - 0.5) < 0.05) col *= 0.82;
	}

	// far off, where a texel is smaller than a pixel, what the pattern comes to on average: no shimmer
	vec2 wide = fwidth(uv) * texel;
	float blur = smoothstep(1.0, 3.0, max(wide.x, wide.y));
	if (blur > 0.0) {
		if (pattern == 13) col = mix(col, mix(mix(a, b, 0.5), accent.rgb, 0.07), blur);
		else if (pattern == 14 || pattern == 16) col = mix(col, mix(a, b, 0.5) * 0.97, blur);
		else if (pattern == 1) col = mix(col, mix(a * 0.96, b, 0.23), blur);
		else if (pattern == 2) col = mix(col, mix(a, b, 0.3) * 0.86, blur);
		else if (pattern == 3) col = mix(col, mix(a * 0.9, b, 0.34), blur);
		else if (pattern == 4) col = mix(col, mix(a, b * 0.7, 0.1), blur);
		else if (pattern == 5) col = mix(col, mix(a, b, 0.1), blur);
		else if (pattern == 11) col = mix(col, mix(a, b, 0.4) * 0.97, blur);
		else if (pattern == 8) col = mix(col, mix(a, accent.rgb, 0.5), smoothstep(3.0, 7.0, max(wide.x, wide.y)));
		n = mix(n, 0.5, blur);
		n4 = mix(n4, 0.5, blur * 0.5);
	}

	if (plates > 0.0) {
		vec2 q = uv * scale / plates;
		float px = max(fwidth(uv.x), fwidth(uv.y)) * scale;
		vec2 size = vec2(2.6, 1.0);
		float pair = floor(q.y * 0.5);                                // two rows in one here and there, and no two rows alike: not bricks
		if (h21(vec2(pair, 5.0)) > 0.55) size.y = 2.0;
		float row = floor(q.y / size.y) + size.y * 37.0;
		size.x = 1.6 + 4.2 * h21(vec2(row, 9.0));
		vec2 at = vec2(q.x + h21(vec2(row, 7.0)) * size.x, q.y) / size;
		float id = h21(vec2(floor(at.x), row) + 3.0);
		vec2 in_it = fract(at);
		if (id > 0.62) in_it.x = fract(in_it.x * 2.0) * 0.5;            // some of them are two
		vec2 edge = min(in_it, (id > 0.62 ? vec2(0.5, 1.0) : vec2(1.0)) - in_it) * size * plates;
		float seam = min(edge.x, edge.y);
		col *= 0.86 + 0.28 * id;
		col *= 1.0 - 0.28 * (1.0 - smoothstep(0.12, 0.12 + max(px, 0.04), seam)) * clamp(0.6 / max(px, 0.6), 0.0, 1.0);
	}

	// a band low on walls, optional hazard stripes on it
	if (!is_floor && band_h > 0.0) {
		float wy = mod(wpos.y - lift + 0.001, storey);
		if (wy < band_h) {
			col = b;
			if (stripes > 0.0 && mod(floor((t.x + t.y) / 4.0), 2.0) < 1.0) col = accent.rgb;
			if (wy > band_h - 0.0625) col = b * 1.25;
		}
	}
	// grime: darker near the floor on walls, blotches everywhere
	float g = grime * (0.6 * n4 + 0.4 * step(0.9, n));
	if (!is_floor) {
		float wy = mod(wpos.y - lift + 0.001, storey);
		g += grime * 0.6 * clamp(1.0 - wy / 0.8, 0.0, 1.0);
	}
	col *= 1.0 - clamp(g, 0.0, 0.6) * 0.5;

	// weather: what the sky can see is wet, or white
	float spec = 0.5;
	if (sky_size.x > 0.0 && wet + cover > 0.001 && wnorm.y > -0.5) {
		vec3 q = wpos + wnorm * 0.3;
		float top = top_at(q.xz);
		if (q.y + 0.02 > top) {
			vec2 tm = (t + 0.5) / texel;
			if (is_floor) {
				float lie = vnoise(tm * 0.55) * 0.8 + n4 * 0.15 + n * 0.05;
				float pool = step(1.0 - wet * 0.46, vnoise(tm * 0.42 + 7.0) * 0.85 + n4 * 0.15) * step(0.3, wet);
				col *= 1.0 - wet * mix(0.3, 0.5, pool);
				r = mix(r, mix(0.42, 0.06, pool), wet);
				spec = mix(0.5, 0.75, wet * pool);
				if (pool > 0.5 && patter > 0.02) {               // rings where drops fall in
					vec2 c = floor(tm / 0.75);
					float ph = TIME * 1.6 + h21(c) * 7.0;
					vec2 at = (vec2(h21(c + floor(ph)), h21(c + 3.0 + floor(ph))) * 0.5 + 0.25) * 0.75;
					float far = abs(length(tm - c * 0.75 - at) - fract(ph) * 0.3);
					if (far < 0.032 && h21(c + 9.0 + floor(ph)) < patter * 1.4) col += 0.16 * (1.0 - fract(ph));
				}
				float deepness = cover * 1.12 - lie;
				if (deepness > 0.0) {
					col = cover_color.rgb * (deepness > 0.12 ? 0.97 + 0.03 * n4 : 0.86) * (n > 0.96 ? 1.04 : 1.0);
					r = 0.9;
				}
			} else {
				col *= 1.0 - wet * 0.18;
				r = mix(r, r * 0.6, wet);
				float drift = cover * (0.06 + 0.22 * h21(vec2(floor(t.x / 3.0), 5.0)));      // blown up against the walls
				if (wpos.y - top < drift && cover > 0.15) col = cover_color.rgb * 0.94;
			}
			acc *= 1.0 - step(0.5, cover) * float(is_floor);
		}
	}

	vec3 lin = to_linear(col);
	if (acc > 0.0) lin = mix(lin, to_linear(accent.rgb), acc);
	float down = sink > 0.0 ? clamp(-(t.y + 0.5) / texel / sink, 0.0, 1.0) : 0.0;
	if (is_floor) down = sink > 0.0 ? 1.0 : 0.0;
	lin = mix(lin, deep.rgb, floor(down * 12.0 + n4 * 0.6) / 12.0);
	lin *= 1.0 - down * down * min(deep_glow, 1.0);                 // what glows down there takes no shadows
	ALBEDO = lin;
	ROUGHNESS = r;
	SPECULAR = spec;
	METALLIC = metal;
	EMISSION = to_linear(accent.rgb) * acc * accent_glow * (1.0 - down) + deep.rgb * down * down * deep_glow;
}
