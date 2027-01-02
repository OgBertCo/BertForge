shader_type spatial;
// Shared material for every .vox mesh.
// COLOR = palette color (sRGB) with baked AO, UV.x = emission, UV.y = roughness, UV2.x = metallic.

uniform float emission_energy = 2.2;
instance uniform float hit_flash = 0.0;
instance uniform float glow = 1.0;         // how much of what shines does: an engine that idles, or is off
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float fade = 0.0;        // 0..1 screen-door see-through (third-person camera squeezed in close)
// Nothing is drawn beyond the walls of what they sit in (VoxelCharacter.keep_inside): the rows of a transform into a box from
// -1 to 1. All zero: no box.
instance uniform vec4 cabin_x = vec4(0.0);
instance uniform vec4 cabin_y = vec4(0.0);
instance uniform vec4 cabin_z = vec4(0.0);

bool beyond_cabin(vec3 world) {
	vec4 p = vec4(world, 1.0);
	return any(greaterThan(abs(vec3(dot(cabin_x, p), dot(cabin_y, p), dot(cabin_z, p))), vec3(1.0)));
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / vec3(1.055), vec3(2.4)), c / vec3(12.92), lessThan(c, vec3(0.04045)));
}

void fragment() {
	if (beyond_cabin((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)) {
		discard;
	}
	if (fade > 0.0) {
		// ordered 4x4 dither: stays opaque (correct depth, no seeing the inside of his head)
		int x = int(FRAGCOORD.x) % 4;
		int y = int(FRAGCOORD.y) % 4;
		const float bayer[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
		if ((bayer[y * 4 + x] + 0.5) / 16.0 < fade) {
			discard;
		}
	}
	vec3 lin = to_linear(COLOR.rgb) * tint.rgb;
	lin *= 1.0 - 0.8 * (1.0 - min(glow, 1.0)) * step(0.02, UV.x);
	ALBEDO = mix(lin, vec3(1.0, 0.25, 0.3), hit_flash);
	ROUGHNESS = UV.y;
	METALLIC = UV2.x;
	SPECULAR = 0.5;
	EMISSION = lin * UV.x * emission_energy * min(glow, 1.5) + vec3(1.0, 0.2, 0.3) * hit_flash * 1.5;
}
