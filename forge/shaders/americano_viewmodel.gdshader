shader_type spatial;
render_mode specular_disabled, shadows_disabled;
// Chibi no Americano for first-person arms and guns (BERT-FORGE §9.7, §12.4): the two flat tones of
// americano.gdshader without the face, and never darkened by the player's own body.
// COLOR = lit tone (sRGB, alpha: glow), CUSTOM0 = shade tone.

uniform float edge = 0.08;
uniform float soft = 0.025;
uniform float shade_floor = 0.22;
uniform float rim_power = 0.30;
uniform float gain = 0.68;
uniform float glow_energy = 2.0;

varying vec3 v_shade;
varying vec3 v_lit;

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / vec3(1.055), vec3(2.4)), c / vec3(12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	v_shade = CUSTOM0.rgb;
}

void fragment() {
	vec3 sh = to_linear(v_shade);
	v_lit = to_linear(COLOR.rgb);
	ALBEDO = max(sh, vec3(0.002));
	ROUGHNESS = 1.0;
	EMISSION = sh * shade_floor + v_lit * COLOR.a * glow_energy;
}

void light() {
	float n = dot(NORMAL, LIGHT);
	float f = smoothstep(edge - soft, edge + soft, n);
	float reach = LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION;
	float rim = smoothstep(0.62, 0.70, 1.0 - max(dot(NORMAL, VIEW), 0.0)) * smoothstep(0.1, 0.4, n);
	vec3 total = DIFFUSE_LIGHT * ALBEDO + v_lit * (1.0 + rim * rim_power) * f * reach * gain * LIGHT_COLOR / PI;
	float top = max(total.r, max(total.g, total.b));
	total *= min(1.0, 0.93 / max(top, 0.001));
	DIFFUSE_LIGHT = total / ALBEDO;
}
