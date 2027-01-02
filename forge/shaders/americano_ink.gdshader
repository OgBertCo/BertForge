shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// The ink line around Chibi no Americano models (BERT-FORGE §9.7): the back of a slightly bigger
// copy of the model. Up close the line has a fixed thickness in the world, like a pen on a figure;
// far away it stops thinning, so the drawing still holds together.
// The line is drawn as far forward as it can go without covering its own model. Left where the hull
// puts it, the part next to the model sinks into whatever the model rests on: a moustache would get
// a strip of bare lip between its hair and its outline.
// COLOR = ink (sRGB, alpha: half the thickness), UV.x = metres further forward still, for things
// that lie on a surface, UV2 = sway, as in americano.gdshader.

uniform float width = 0.0130;           // metres
uniform float min_px = 1.35;
uniform float max_px = 9.0;

instance uniform float hit_flash = 0.0;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float fade = 0.0;
instance uniform vec3 sway = vec3(0.0);
instance uniform vec3 sway_cloth = vec3(0.0);
// Nothing is drawn beyond the walls of what they sit in (VoxelCharacter.keep_inside): the rows of a transform into a box from
// -1 to 1. All zero: no box.
instance uniform vec4 cabin_x = vec4(0.0);
instance uniform vec4 cabin_y = vec4(0.0);
instance uniform vec4 cabin_z = vec4(0.0);

bool beyond_cabin(vec3 world) {
	vec4 p = vec4(world, 1.0);
	return any(greaterThan(abs(vec3(dot(cabin_x, p), dot(cabin_y, p), dot(cabin_z, p))), vec3(1.0)));
}

varying vec3 v_world;

void vertex() {
	VERTEX += sway * UV2.x + sway_cloth * UV2.y;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	float depth = max(-(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z, 0.05);
	// how big a pixel is out there (in a flat, orthographic view: the same everywhere)
	if (PROJECTION_MATRIX[3][3] > 0.5) {
		depth = 1.0;
	}
	float px = 2.0 * depth / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float w = clamp(width * size, min_px * px, max_px * px) * COLOR.a * 2.0;
	VERTEX += normalize(NORMAL) * w / size;
	// straight towards the eye, so nothing moves on screen
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float near = w * 0.9 + UV.x * size;
	if (PROJECTION_MATRIX[3][3] > 0.5) {
		v.z += near;
	} else {
		v.xyz *= 1.0 - min(near / length(v.xyz), 0.5);
	}
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	if (beyond_cabin(v_world)) {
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
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * mix(vec3(1.0), tint.rgb, 0.5);
}
