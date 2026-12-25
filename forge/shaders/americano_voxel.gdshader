shader_type spatial;
render_mode specular_disabled;
// voxel.gdshader with the Chibi no Americano light: two flat tones. Levels with that look swap it in,
// so props, guns on the floor and voxel characters sit in the same drawing (BERT-FORGE §9.7).

uniform float emission_energy = 2.2;
uniform vec3 shade : source_color = vec3(0.70, 0.58, 0.70);
uniform float gain = 0.68;
instance uniform float hit_flash = 0.0;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float fade = 0.0;

varying vec3 v_lit;

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / vec3(1.055), vec3(2.4)), c / vec3(12.92), lessThan(c, vec3(0.04045)));
}

void fragment() {
	if (fade > 0.0) {
		int x = int(FRAGCOORD.x) % 4;
		int y = int(FRAGCOORD.y) % 4;
		const float bayer[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
		if ((bayer[y * 4 + x] + 0.5) / 16.0 < fade) {
			discard;
		}
	}
	vec3 lin = to_linear(COLOR.rgb) * tint.rgb;
	v_lit = mix(lin, vec3(0.95, 0.89, 0.80), hit_flash);
	ALBEDO = max(v_lit * shade, vec3(0.002));
	ROUGHNESS = 1.0;
	EMISSION = v_lit * shade * 0.18 + lin * UV.x * emission_energy + vec3(1.0, 0.2, 0.3) * hit_flash * 0.6;
}

void light() {
	float f = smoothstep(0.04, 0.12, dot(NORMAL, LIGHT));
	float reach = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		f *= smoothstep(0.25, 0.75, ATTENUATION);
		reach = 1.0;
	}
	vec3 here = ALBEDO / shade;             // with any decal on it (see americano_surface.gdshader)
	vec3 total = DIFFUSE_LIGHT * ALBEDO + here * f * reach * gain * LIGHT_COLOR / PI;
	float top = max(total.r, max(total.g, total.b));
	total *= min(1.0, 0.93 / max(top, 0.001));
	if (LIGHT_IS_DIRECTIONAL) total += (ALBEDO - max(v_lit * shade, vec3(0.002))) * 0.18;
	DIFFUSE_LIGHT = total / ALBEDO;
}
