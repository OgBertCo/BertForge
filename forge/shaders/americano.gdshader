shader_type spatial;
render_mode specular_disabled;
// Chibi no Americano (BERT-FORGE §9.7): two flat tones with a crisp edge between them, a warm rim on
// the light's side, and a face inked straight onto the head.
// COLOR = lit tone (sRGB, alpha: glow), CUSTOM0 = shade tone, UV = place on the face in metres from
// the middle of the head (9 = not the face), UV2 = how far it sways (x hair, y cloth).

uniform float edge = 0.08;              // where light turns to shade
uniform float soft = 0.025;             // how crisp that turn is
uniform float shade_floor = 0.22;       // shade never drops below this much of its own colour
uniform float rim_power = 0.30;
uniform float gain = 0.68;              // a lamp of energy 1 on top of ordinary ambient gives the picked colour
uniform float glow_energy = 2.0;

group_uniforms face;
uniform vec3 ink_color : source_color = vec3(0.17, 0.115, 0.12);
uniform float head_scale = 1.0;
uniform vec4 eye = vec4(0.084, -0.026, 0.0172, 0.043);      // x, y, half width, half height
uniform vec4 brow = vec4(0.050, 0.0075, 0.030, 0.0);        // length / 2, thickness, height above the eye, tilt
uniform vec4 mouth = vec4(-0.004, -0.108, 0.022, 0.0045);   // x, y, half width, thickness
uniform float lash = 0.0;               // upper lash line: its thickness, 0 = none
uniform float blush = 0.0;              // cheek colour, 0 = none
uniform vec3 blush_color : source_color = vec3(0.93, 0.45, 0.38);
uniform float stubble = 0.0;            // a beard shadow tone, 0 = none
uniform float freckles = 0.0;
uniform vec4 iris : source_color = vec4(0.0);          // coloured eyes instead of black ovals (alpha: on)
uniform float lid = 0.0;                // and how much of them the upper lid always covers, 0 to 0.8
uniform float lid_tilt = 0.0;           // the lid hangs this much lower towards the nose
uniform float pupil = 1.0;              // of a coloured eye, 0 = none
uniform vec2 nose = vec2(0.0, -0.08);   // a small stroke: half its width (0 = none), y
uniform vec4 brow_color : source_color = vec4(0.0);    // bushy brows of a colour of their own (alpha: on)
uniform vec3 tongue_color : source_color = vec3(0.80, 0.33, 0.32);

instance uniform float hit_flash = 0.0;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float fade = 0.0;
instance uniform vec3 sway = vec3(0.0);       // hair, in body space
instance uniform vec3 sway_cloth = vec3(0.0);
instance uniform vec4 eyes_now = vec4(1.0, 0.0, 0.0, 0.0);    // open, smiling arc, look x, look y
instance uniform vec4 brows_now = vec4(0.0);                  // raise, anger tilt, right brow raise, extra blush
instance uniform vec4 mouth_now = vec4(0.0);                  // open, smile, width change, skew
// Nothing is drawn beyond the walls of what they sit in (VoxelCharacter.keep_inside): the rows of a transform into a box from
// -1 to 1. All zero: no box.
instance uniform vec4 cabin_x = vec4(0.0);
instance uniform vec4 cabin_y = vec4(0.0);
instance uniform vec4 cabin_z = vec4(0.0);

bool beyond_cabin(vec3 world) {
	vec4 p = vec4(world, 1.0);
	return any(greaterThan(abs(vec3(dot(cabin_x, p), dot(cabin_y, p), dot(cabin_z, p))), vec3(1.0)));
}

varying vec3 v_shade;
varying vec3 v_lit;

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / vec3(1.055), vec3(2.4)), c / vec3(12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	v_shade = CUSTOM0.rgb;
	VERTEX += sway * UV2.x + sway_cloth * UV2.y;
}

float ellipse(vec2 p, vec2 r) {
	float k = length(p / r);
	return (k - 1.0) * min(r.x, r.y) * mix(1.0, k, 0.0);
}

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

// a curved stroke: a parabola through (-w, 0), (0, -bend), (w, 0), measured straight up and down
float arc(vec2 p, float w, float bend, float th) {
	float x = clamp(p.x, -w, w);
	float y = -bend * (1.0 - x * x / (w * w));
	float slope = 2.0 * bend * x / (w * w);
	float d = abs(p.y - y) / sqrt(1.0 + slope * slope);
	float end = length(p - vec2(sign(p.x) * w, 0.0));
	return (abs(p.x) > w ? end : d) - th * (1.0 - 0.45 * abs(x) / w);
}

// a drop: round at a, a point at b
float drop(vec2 p, vec2 a, vec2 b, float r) {
	vec2 ba = b - a;
	float t = clamp(dot(p - a, ba) / dot(ba, ba), 0.0, 1.0);
	return length(p - a - ba * t) - r * (1.0 - t);
}

float cover(float d, float aa) {
	return 1.0 - smoothstep(-aa, aa, d);
}

void draw_face(vec2 p, inout vec3 lit, inout vec3 shade) {
	float aa = max(fwidth(p.y), 0.0004) * 0.75;
	vec3 inked = ink_color;
	float side = p.x < 0.0 ? -1.0 : 1.0;
	vec2 m = vec2(p.x * side, p.y);          // folded: both eyes at once
	float open = eyes_now.x;
	vec2 look = eyes_now.zw * vec2(0.014, 0.010);

	if (stubble > 0.0) {
		// along the jaw, low on the cheeks and climbing towards the ears
		float jaw = p.y - mix(-0.122, -0.050, smoothstep(0.07, 0.215, abs(p.x)));
		float st = cover(jaw, aa * 2.0) * (1.0 - cover(ellipse(p - vec2(mouth.x, mouth.y + 0.004), vec2(0.045, 0.022)), aa * 2.0));
		lit = mix(lit, lit * vec3(0.72, 0.70, 0.72), st * stubble);
		shade = mix(shade, shade * vec3(0.74, 0.72, 0.76), st * stubble);
	}
	float bl = blush + brows_now.w;
	if (bl > 0.0) {
		float d = ellipse(m - vec2(eye.x + 0.040, eye.y - 0.058), vec2(0.030, 0.017));
		float b = cover(d, aa * 2.0) * clamp(bl, 0.0, 1.0);
		lit = mix(lit, blush_color, b * 0.55);
		shade = mix(shade, blush_color * 0.6, b * 0.45);
	}
	if (freckles > 0.0) {
		vec2 q = m - vec2(eye.x + 0.012, eye.y - 0.060);
		float d = min(min(length(q), length(q - vec2(0.020, 0.007))), length(q - vec2(0.012, -0.014))) - 0.0042;
		float b = cover(d, aa) * freckles;
		lit = mix(lit, shade, b);
	}
	float black = 0.0;
	float colored = 0.0;                     // of the eye
	float bushy = 0.0;                       // of the brows
	// eyes: tall ovals, no whites; closed they're a flat stroke, smiling an upturned arc
	vec2 e = p - vec2(eye.x * side, eye.y) - look;
	float ry = max(eye.w * open, eye.z * 0.36);
	float rx = mix(eye.z * 1.75, eye.z, smoothstep(0.12, 0.45, open));
	if (iris.a > 0.5) {
		// big coloured ones: the lid comes down like a shutter, and the pupil hangs from it
		vec2 o = p - vec2(eye.x * side, eye.y);
		float up = eye.w * (2.0 * clamp(open * (1.0 - lid), 0.0, 1.0) - 1.0);
		if (eyes_now.y > 0.5) {
			black = max(black, cover(arc(o, eye.z * 0.95, -0.026, 0.0075), aa));
		} else if (up < -eye.w * 0.80) {
			black = max(black, cover(segment(o, vec2(-eye.z, -eye.w * 0.35), vec2(eye.z, -eye.w * 0.35)) - 0.0055, aa));
		} else {
			float cut = up + o.x * side * lid_tilt;
			float d = max(ellipse(o, vec2(eye.z, eye.w)), o.y - cut);
			float wide = eye.z * sqrt(max(1.0 - (up / eye.w) * (up / eye.w), 0.0));
			black = max(black, cover(d - 0.0055, aa));
			black = max(black, cover(segment(o, vec2(-wide, up - wide * side * lid_tilt), vec2(wide, up + wide * side * lid_tilt)) - 0.0080, aa));
			float hangs = (up + eye.w) * 0.42;
			vec2 at = vec2(eyes_now.z * eye.z * 0.45 + eye.z * 0.10, up + eyes_now.w * 0.008);
			float dot_ = segment(o, at, at - vec2(0.0, hangs)) - eye.z * 0.17 * pupil;
			colored = cover(d + 0.0015, aa) * (1.0 - cover(o.y * -1.0 + cut - 0.0070, aa)) * (pupil > 0.0 ? 1.0 - cover(dot_, aa) : 1.0);
		}
	} else {
		float oval = ellipse(e, vec2(rx, ry));
		float happy = arc(e - vec2(0.0, -0.008), eye.z * 2.1, -0.026, 0.0068);
		black = max(black, cover(mix(oval, happy, step(0.5, eyes_now.y)), aa));
	}
	if (lash > 0.0 && eyes_now.y < 0.5) {
		vec2 l0 = vec2(eye.x - eye.z * 1.9, eye.y + ry * 0.92 - 0.001);
		vec2 l1 = vec2(eye.x + eye.z * 2.5, eye.y + ry * 0.92 + 0.004);
		black = max(black, cover(segment(m - look * vec2(side, 1.0), l0, l1) - lash * 0.5, aa));
	}
	// brows: one flat stroke each
	if (brow.y > 0.0) {
		float up = brows_now.x + (side < 0.0 ? brows_now.z : 0.0);
		float tilt = brow.w + brows_now.y;
		vec2 c = vec2(eye.x + 0.004, eye.y + eye.w + brow.z + up);
		vec2 dir = vec2(cos(tilt), sin(tilt));
		vec2 b0 = c - dir * brow.x * 0.5;
		vec2 b1 = c + dir * brow.x * 0.5;
		float t = clamp(dot(m - b0, b1 - b0) / dot(b1 - b0, b1 - b0), 0.0, 1.0);
		if (brow_color.a > 0.5) {
			// a tuft: cut off square by the nose, thicker outwards and torn into points at the end
			vec2 n = vec2(-dir.y, dir.x);
			float d = max(segment(m, b0, b1) - brow.y * mix(0.50, 0.80, t), dot(b0 - m, dir) - brow.y * 0.16);
			d = min(d, drop(m, b1 - dir * 0.004, b1 + dir * brow.y * 1.55 + n * brow.y * 0.75, brow.y * 0.60));
			d = min(d, drop(m, b1 - dir * 0.004 - n * brow.y * 0.2, b1 + dir * brow.y * 1.75 - n * brow.y * 0.55, brow.y * 0.55));
			d = min(d, drop(m, b1 - dir * brow.y * 0.9, b1 + dir * brow.y * 0.1 + n * brow.y * 1.30, brow.y * 0.55));
			float edge_ink = cover(d - 0.0058, aa);
			colored *= 1.0 - edge_ink;
			black = max(black, edge_ink);
			bushy = cover(d, aa);
		} else {
			black = max(black, cover(segment(m, b0, b1) - brow.y * mix(0.62, 0.40, t), aa));
		}
	}
	if (nose.x > 0.0) {
		black = max(black, cover(arc(p - vec2(mouth.x * 0.5, nose.y), nose.x, 0.0035, 0.0042), aa));
	}
	// mouth: one stroke, or a small dark shape with a tongue when it opens
	float w = mouth.z * (1.0 + mouth_now.z);
	vec2 q = p - mouth.xy;
	q.y -= q.x * mouth_now.w;
	float mo = mouth_now.x;
	if (mo > 0.03) {
		float bend = 0.010 * mouth_now.y;
		vec2 r = vec2(w * mix(1.0, 0.78, mo), 0.005 + 0.027 * mo);
		vec2 mq = q + vec2(0.0, bend * (1.0 - q.x * q.x / (w * w)));
		// flatter on top than below
		mq.y = mq.y > 0.0 ? mq.y * 1.7 : mq.y;
		float d = ellipse(mq, r);
		float tg = cover(ellipse(mq - vec2(0.0, -r.y * 0.85), r * vec2(0.72, 0.62)), aa) * cover(d + 0.003, aa);
		float inside = cover(d - 0.002, aa);
		black = max(black, inside);
		lit = mix(mix(mix(lit, inked, black), iris.rgb, colored), brow_color.rgb, bushy);
		shade = mix(mix(mix(shade, inked, black), iris.rgb * vec3(0.72, 0.60, 0.55), colored), brow_color.rgb * vec3(0.72, 0.62, 0.62), bushy);
		lit = mix(lit, tongue_color, tg);
		shade = mix(shade, tongue_color * 0.6, tg);
		return;
	}
	black = max(black, cover(arc(q, w, 0.012 * mouth_now.y, mouth.w), aa));
	lit = mix(mix(mix(lit, inked, black), iris.rgb, colored), brow_color.rgb, bushy);
	shade = mix(mix(mix(shade, inked, black), iris.rgb * vec3(0.72, 0.60, 0.55), colored), brow_color.rgb * vec3(0.72, 0.62, 0.62), bushy);
}

void fragment() {
	if (beyond_cabin((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)) {
		discard;
	}
	if (fade > 0.0) {
		int x = int(FRAGCOORD.x) % 4;
		int y = int(FRAGCOORD.y) % 4;
		const float bayer[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
		if ((bayer[y * 4 + x] + 0.5) / 16.0 < fade) {
			discard;
		}
	}
	vec3 lit = to_linear(COLOR.rgb);
	vec3 sh = to_linear(v_shade);
	if (max(abs(UV.x), abs(UV.y)) < 0.3 * head_scale) {       // beyond that it only runs from the last bit of face to 9
		draw_face(UV / head_scale, lit, sh);
	}
	lit *= tint.rgb;
	sh *= tint.rgb;
	vec3 flash = vec3(0.95, 0.89, 0.80);
	lit = mix(lit, flash, hit_flash);
	sh = mix(sh, flash, hit_flash);
	v_lit = lit;
	ALBEDO = max(sh, vec3(0.002));
	ROUGHNESS = 1.0;
	EMISSION = sh * shade_floor + to_linear(COLOR.rgb) * COLOR.a * glow_energy + flash * hit_flash * 0.6;
}

void light() {
	// ALBEDO is the shade tone, so ambient light alone gives the dark side; each lamp adds the rest
	float n = dot(NORMAL, LIGHT);
	float f = smoothstep(edge - soft, edge + soft, n);
	float reach = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		f *= smoothstep(0.25, 0.75, ATTENUATION);
		reach = 1.0;
	}
	float rim = smoothstep(0.62, 0.70, 1.0 - max(dot(NORMAL, VIEW), 0.0)) * smoothstep(0.1, 0.4, n);
	vec3 add = v_lit * (1.0 + rim * rim_power) * f * reach * gain * LIGHT_COLOR / PI;
	// flat colour shouldn't bloom: the total stops just under white, keeping its hue
	vec3 total = DIFFUSE_LIGHT * ALBEDO + add;
	float top = max(total.r, max(total.g, total.b));
	total *= min(1.0, 0.93 / max(top, 0.001));
	DIFFUSE_LIGHT = total / ALBEDO;
}
