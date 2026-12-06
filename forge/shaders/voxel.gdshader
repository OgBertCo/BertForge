shader_type spatial;
// Shared material for every .vox mesh.
// COLOR = palette color (sRGB) with baked AO, UV.x = emission, UV.y = roughness, UV2.x = metallic.

uniform float emission_energy = 2.2;
instance uniform float hit_flash = 0.0;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float fade = 0.0;        // 0..1 screen-door see-through (third-person camera squeezed in close)

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / vec3(1.055), vec3(2.4)), c / vec3(12.92), lessThan(c, vec3(0.04045)));
}

void fragment() {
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
	ALBEDO = mix(lin, vec3(1.0, 0.25, 0.3), hit_flash);
	ROUGHNESS = UV.y;
	METALLIC = UV2.x;
	SPECULAR = 0.5;
	EMISSION = lin * UV.x * emission_energy + vec3(1.0, 0.2, 0.3) * hit_flash * 1.5;
}
