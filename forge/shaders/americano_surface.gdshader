shader_type spatial;
render_mode specular_disabled;
// Walls, floors and ceilings in the Chibi no Americano look (BERT-FORGE §9.7). Takes the same settings
// and the same pattern numbers as pixel_surface.gdshader, but draws them the way a cartoonist would:
// flat colour, two tones, and only a few of the bricks.

uniform int pattern = 0;
uniform vec4 color_a : source_color = vec4(0.55, 0.56, 0.6, 1.0);
uniform vec4 color_b : source_color = vec4(0.42, 0.43, 0.47, 1.0);
uniform vec4 accent : source_color = vec4(0.2, 0.85, 1.0, 1.0);
uniform vec3 shade : source_color = vec3(0.70, 0.58, 0.70);      // what shadow does to every colour
uniform float grime = 0.35;             // unused here; kept so the two shaders swap freely
uniform float rough = 0.85;
uniform float metal = 0.0;
uniform float accent_glow = 0.0;
uniform float band_h = 0.0;
uniform float stripes = 0.0;
uniform float storey = 4.5;
uniform float scale = 1.0;               // so many times as big: the plates of something huge (HullKit)
uniform float gain = 0.68;
uniform float edge = 0.08;
uniform float soft = 0.03;
uniform float sink = 0.0;               // pits: this many metres down it has faded into `deep`
uniform vec4 deep : source_color = vec4(0.02, 0.02, 0.03, 1.0);
uniform float deep_glow = 0.0;
uniform sampler2D sky_top : filter_nearest, repeat_disable;     // weather (§10.14): how high the highest thing over each cell is
uniform vec2 sky_size = vec2(0.0);        // in cells; 0 = this level has none
uniform float sky_ground = 0.0;
uniform float wet = 0.0;                  // how wet the ground under the sky is
uniform float patter = 0.0;               // how hard it rains on it just now
uniform float cover = 0.0;                // how much of it lies under snow, or sand
uniform vec4 cover_color : source_color = vec4(0.9, 0.93, 0.98, 1.0);

varying vec3 wpos;
varying vec3 wnorm;
varying float lift;                       // hilly land (§10.16): how high the ground under this wall is
#ifdef EDGE
varying vec2 kinds;                       // how much of the second kind of ground there is here; is this that one?
#endif
varying vec3 v_lit;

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

// a drawn line, w metres wide, d metres away; thins into nothing far off instead of flickering
float line(float d, float w, float px) {
	float ww = max(w * 0.5, px * 0.6);
	return (1.0 - smoothstep(ww - px * 0.6, ww + px * 0.6, abs(d))) * min(1.0, w / px);
}

// distance to the nearest multiple of `step`
float grid(float v, float s) {
	return abs(fract(v / s + 0.5) - 0.5) * s;
}

// a short stroke that swells in the middle: from the middle of p, half length l
float dash(vec2 p, float l, float w, float px) {
	float k = clamp(1.0 - abs(p.x) / l, 0.0, 1.0);
	return abs(p.x) < l ? line(p.y, w * sqrt(k), px) : 0.0;
}

void fragment() {
	vec3 an = abs(wnorm);
	bool is_floor = an.y > 0.6;
	vec2 uv = is_floor ? wpos.xz : (an.x > an.z ? vec2(wpos.z, wpos.y - lift) : vec2(wpos.x, wpos.y - lift));
#ifdef EDGE
	float rag = vnoise(wpos.xz * 0.6) * 0.8 + vnoise(wpos.xz * 1.9) * 0.2;
#ifdef NEAT
	rag = 0.5 + (rag - 0.5) * 0.14;
#endif
	if ((kinds.x > 0.18 + 0.64 * rag) != (kinds.y > 0.5)) discard;
#endif
	uv /= scale;
	float px = max(length(fwidth(uv)) * 0.7, 0.0005);
	vec3 a = color_a.rgb;
	vec3 b = color_b.rgb;
	vec3 col = a;
	float acc = 0.0;
	float mark = 0.0;           // where to draw in b's colour

	if (pattern == 0) {            // concrete: big slabs and the odd crack
		mark = max(line(grid(uv.x, 3.0), 0.03, px), is_floor ? line(grid(uv.y, 3.0), 0.03, px) : 0.0);
		vec2 c = floor(uv / 1.5);
		vec2 p = (fract(uv / 1.5) - 0.5) * 1.5;
		if (h21(c) > 0.80) {
			p += (vec2(h21(c + 3.1), h21(c + 7.7)) - 0.5) * 0.6;
			mark = max(mark, dash(vec2(p.x, p.y - p.x * 0.6), 0.22, 0.022, px));
			mark = max(mark, dash(vec2(p.x - 0.16, p.y + p.x * 0.7 - 0.2), 0.14, 0.018, px));
		}
	} else if (pattern == 1) {     // tiles
		col = mix(a, b, 0.22 * step(0.72, h21(floor(uv / 0.5))));
		mark = max(line(grid(uv.x, 0.5), 0.018, px), line(grid(uv.y, 0.5), 0.018, px));
	} else if (pattern == 2) {     // planks
		float row = floor(uv.y / 0.3);
		float x = uv.x + h21(vec2(row, 3.0)) * 2.4;
		col = mix(a, b, 0.35 * step(0.6, h21(vec2(row, floor(x / 2.4)))));
		mark = line(grid(uv.y, 0.3), 0.022, px);
		if (abs(fract(uv.y / 0.3) - 0.5) < 0.46) mark = max(mark, line(grid(x, 2.4), 0.022, px));
		vec2 c = vec2(floor(x / 1.2), row);
		if (h21(c + 9.0) > 0.6) mark = max(mark, 0.8 * dash(vec2((fract(x / 1.2) - 0.5) * 1.2, (fract(uv.y / 0.3) - 0.5) * 0.3), 0.30, 0.016, px));
	} else if (pattern == 3) {     // brick: patches of them, the way they'd be drawn
		vec2 s = vec2(0.42, 0.20);
		float row = floor(uv.y / s.y);
		float x = uv.x + mod(row, 2.0) * s.x * 0.5;
		vec2 c = vec2(floor(x / s.x), row);
		float patch = h21(floor(vec2(c.x / 5.0, c.y / 6.0)) + 2.0);
		float on = step(patch > 0.55 ? 0.35 : 0.93, h21(c));
		vec2 p = (vec2(fract(x / s.x), fract(uv.y / s.y)) - 0.5) * s;
		vec2 d = s * 0.5 - 0.018 - abs(p);
		col = mix(a, mix(a, b, 0.45), on * step(0.0, min(d.x, d.y)));
		mark = on * (min(d.x, d.y) > -0.02 ? line(min(d.x, d.y), 0.018, px) : 0.0);
	} else if (pattern == 4) {     // panels, with a light strip in every other one
		mark = max(line(grid(uv.x, 1.5), 0.024, px), line(grid(uv.y, 1.5), 0.024, px));
		vec2 p = vec2(abs(fract(uv.x / 3.0) - 0.25) * 3.0, mod(uv.y, 1.5) - 0.72);
		if (!is_floor && p.x < 0.55 && abs(p.y) < 0.05) acc = 1.0;
	} else if (pattern == 5) {     // tread plate
		vec2 c = floor(uv / 0.3);
		vec2 p = (fract(uv / 0.3) - 0.5) * 0.3;
		float s = mod(c.x + c.y, 2.0) < 1.0 ? 1.0 : -1.0;
		mark = dash(vec2(p.x + p.y * s, p.y - p.x * s) * 0.707, 0.09, 0.034, px);
	} else if (pattern == 6) {     // grate
		col = mix(b * 0.35, a, max(step(fract(uv.x / 0.25), 0.3), step(fract(uv.y / 0.25), 0.3)));
		col = mix(col, mix(b * 0.35, a, 0.5), clamp(px * 8.0, 0.0, 1.0));
	} else if (pattern == 7) {     // carpet: a loose diamond print
		vec2 p = abs(fract(uv / 0.8 + vec2(0.0, 0.5 * mod(floor(uv.x / 0.8), 2.0))) - 0.5) * 0.8;
		col = mix(a, b, 1.0 - smoothstep(-px, px, p.x + p.y - 0.13));
	} else if (pattern == 8) {     // hazard stripes
		float d = fract((uv.x + uv.y) / 0.9) - 0.5;
		col = mix(a, accent.rgb, smoothstep(-px, px, 0.25 * 0.9 - abs(d) * 0.9));
	} else if (pattern == 9) {     // padding: buttoned diamonds
		mark = max(line(grid(uv.x + uv.y, 0.8), 0.026, px), line(grid(uv.x - uv.y, 0.8), 0.026, px));
	} else if (pattern == 10) {    // checker
		vec2 p = (abs(fract(uv / 1.5) - 0.5) - 0.25) * 1.5;
		float s = clamp(p.x / px, -1.0, 1.0) * clamp(p.y / px, -1.0, 1.0);
		col = mix(a, b, 0.5 - 0.5 * s);
	} else if (pattern == 11) {    // corrugated
		float s = fract(uv.x / 0.4);
		col = mix(a, b, 0.55 * smoothstep(0.55 - px, 0.55 + px, s));
		mark = 0.7 * line(grid(uv.x, 0.4), 0.02, px);
	} else if (pattern == 12) {    // ceiling panels with lights
		mark = max(line(grid(uv.x, 1.5), 0.026, px), line(grid(uv.y, 1.5), 0.026, px));
		vec2 p = abs(fract(uv / 1.5) - 0.5) * 1.5;
		if (p.x < 0.30 && p.y < 0.14 && mod(floor(uv.x / 1.5) + floor(uv.y / 1.5), 2.0) < 1.0) acc = 1.0;
	} else if (pattern == 13) {    // grass: tufts of three blades
		vec2 c = floor(uv / 0.9);
		vec2 p = (fract(uv / 0.9) - 0.5) * 0.9 + (vec2(h21(c), h21(c + 5.0)) - 0.5) * 0.5;
		if (h21(c + 11.0) > 0.45) {
			for (int i = -1; i <= 1; i++) {
				mark = max(mark, dash(vec2(p.y, p.x - float(i) * (0.03 - p.y * 0.35)), 0.07 - 0.02 * abs(float(i)), 0.026, px));
			}
		}
	} else if (pattern == 14) {    // dirt, sand: pebbles and ripples
		vec2 c = floor(uv / 1.3);
		vec2 p = (fract(uv / 1.3) - 0.5) * 1.3 + (vec2(h21(c), h21(c + 5.0)) - 0.5) * 0.7;
		float k = h21(c + 11.0);
		if (k > 0.72) {
			mark = 1.0 - smoothstep(-px, px, length(p * vec2(1.0, 1.7)) - 0.035 - 0.05 * h21(c + 2.0));
		} else if (k > 0.45) {
			mark = dash(vec2(p.x, p.y - 0.05 * cos(p.x * 6.0)), 0.30, 0.030, px);
		}
	} else if (pattern == 15) {    // clapboard: long boards lying over one another
		mark = is_floor ? 0.0 : line(grid(uv.y, 0.45), 0.028, px);
	} else if (pattern == 16) {    // rock: flat patches of two greys, and a crack here and there
		float s = vnoise(uv * vec2(0.30, 0.42) + 3.0) * 0.75 + vnoise(uv * 1.3) * 0.25;
		col = mix(a, b, 0.55 * smoothstep(0.52 - px * 0.3, 0.52 + px * 0.3, s));
		vec2 c = floor(uv / 2.2);
		vec2 p = (fract(uv / 2.2) - 0.5) * 2.2 + (vec2(h21(c), h21(c + 5.0)) - 0.5) * 0.8;
		if (h21(c + 11.0) > 0.55) {
			mark = dash(vec2(p.x, p.y - p.x * 0.5), 0.42, 0.036, px);
			mark = max(mark, dash(vec2(p.x - 0.3, p.y + p.x * 0.9 - 0.42), 0.22, 0.028, px));
		}
	}
	col = mix(col, b, mark);

	// a band low on walls, with a thin line on top of it
	if (!is_floor && band_h > 0.0) {
		float wy = mod(wpos.y - lift + 0.001, storey);
		float in_band = 1.0 - smoothstep(band_h - px, band_h + px, wy);
		vec3 band = accent_glow > 0.0 ? b : accent.rgb;
		if (stripes > 0.0) band = mix(b, accent.rgb, smoothstep(-px, px, 0.25 * 0.9 - abs(fract((uv.x + uv.y) / 0.9) - 0.5) * 0.9));
		col = mix(col, band, in_band);
		col = mix(col, b, line(wy - band_h, 0.05, px));
	}
	// weather, the way it would be drawn: flat puddles with a light edge, flat snow with a wavy one
	if (sky_size.x > 0.0 && wet + cover > 0.001 && wnorm.y > -0.5) {
		vec3 q = wpos + wnorm * 0.3;
		float top = top_at(q.xz);
		if (q.y + 0.02 > top) {
			if (is_floor) {
				col *= 1.0 - wet * 0.16;
				float lie = vnoise(uv * 0.42 + 7.0) * 0.8 + vnoise(uv * 1.7) * 0.2;
				float e = max(px * 0.6, 0.004);
				float pool = smoothstep(-e, e, lie - (1.0 - wet * 0.44)) * step(0.3, wet);
				float rim = pool * (1.0 - smoothstep(0.018 - e, 0.018 + e, lie - (1.0 - wet * 0.44)));
				col = mix(col, col * 0.62 + vec3(0.10, 0.14, 0.20), pool);
				col = mix(col, col * 0.5 + vec3(0.42, 0.46, 0.5), rim);
				if (patter > 0.02 && pool > 0.5) {
					vec2 c = floor(uv / 0.8);
					float ph = TIME * 1.5 + h21(c) * 7.0;
					vec2 at = (vec2(h21(c + floor(ph)), h21(c + 3.0 + floor(ph))) * 0.5 + 0.25) * 0.8;
					float ring = line(length(uv - c * 0.8 - at) - fract(ph) * 0.3, 0.02, px) * (1.0 - fract(ph));
					col += 0.3 * ring * step(h21(c + 9.0 + floor(ph)), patter * 1.4);
				}
				float deepness = cover * 1.1 - (vnoise(uv * 0.5) * 0.75 + vnoise(uv * 1.9) * 0.25);
				float lies = smoothstep(-e, e, deepness);
				col = mix(col, cover_color.rgb * mix(0.82, 0.98, smoothstep(0.05 - e, 0.05 + e, deepness)), lies);
				acc *= 1.0 - lies;
			} else {
				col *= 1.0 - wet * 0.08;
				float drift = cover * (0.08 + 0.2 * vnoise(vec2(uv.x * 0.9, 3.0)));
				if (cover > 0.15) col = mix(col, cover_color.rgb * 0.94, 1.0 - smoothstep(drift - px, drift + px, wpos.y - top));
			}
		}
	}
	vec3 lamp = accent.rgb * acc;
	col = mix(col, accent.rgb, acc);
	float down = sink > 0.0 ? clamp(-wpos.y / sink, 0.0, 1.0) : 0.0;
	col = mix(col, deep.rgb, floor(down * 5.0 + 0.5) / 5.0);
	col *= 1.0 - down * down * min(deep_glow, 1.0);                 // what glows down there takes no shadows
	v_lit = col;
	ALBEDO = max(v_lit * shade, vec3(0.002));
	// under 1: the ink pass draws the corners of walls, and leaves characters' faces alone
	ROUGHNESS = 0.8;
	EMISSION = v_lit * shade * 0.18 + lamp * max(accent_glow, 0.6) + deep.rgb * down * down * deep_glow;
}

void light() {
	float n = dot(NORMAL, LIGHT);
	float f = smoothstep(edge - soft, edge + soft, n);
	float reach = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		f *= smoothstep(0.25, 0.75, ATTENUATION);
		reach = 1.0;
	} else {
		// lamps fall off in two flat pools
		float k = ATTENUATION * 2.0;
		float st = floor(k);
		reach = (st + smoothstep(0.36, 0.64, k - st)) * 0.5;
	}
	// decals (blood, bullet holes) have changed ALBEDO by now: light what is there, not what was
	vec3 here = ALBEDO / shade;
	vec3 total = DIFFUSE_LIGHT * ALBEDO + here * f * reach * gain * LIGHT_COLOR / PI;
	float top = max(total.r, max(total.g, total.b));
	total *= min(1.0, 0.93 / max(top, 0.001));
	// and take back the glow the bare surface gave off where one covers it
	if (LIGHT_IS_DIRECTIONAL) total += (ALBEDO - max(v_lit * shade, vec3(0.002))) * 0.18;
	DIFFUSE_LIGHT = total / ALBEDO;
}
