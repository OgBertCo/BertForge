shader_type canvas_item;
// The world after a few drinks (BERT-FORGE §4.15): it swims, doubles and glows at the edges. Right round the crosshair it stays where it
// is, so that what's aimed at is what's hit.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float drunk = 0.0;              // 0..1
uniform float sway = 1.0;               // the player's setting: how much of the swimming they want
uniform float when = 0.0;

void fragment() {
	vec2 ratio = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 c = SCREEN_UV - 0.5;
	float out_there = length(c * ratio);
	float k = drunk * sway;
	float loose = k * smoothstep(0.03, 0.42, out_there);
	// slow waves, and a breath in and out; a little closer, so that no edge shows
	vec2 q = c * (1.0 - loose * (0.050 + 0.022 * sin(when * 0.9)));
	q += vec2(sin(c.y * 6.0 + when * 1.25) + 0.5 * sin(c.y * 11.0 - when * 0.8), cos(c.x * 5.0 + when * 1.05)) * 0.0125 * loose;
	q += 0.5;
	// two of everything, drifting apart and together
	vec2 apart = vec2(cos(when * 0.62), 0.4 * sin(when * 0.87)) * (0.006 + 0.030 * k) * smoothstep(0.10, 0.75, k) * (0.35 + 0.65 * smoothstep(0.03, 0.42, out_there));
	vec3 col = texture(screen, q).rgb;
	float ghost = 0.44 * smoothstep(0.10, 0.75, k) * (0.45 + 0.55 * smoothstep(0.04, 0.35, out_there));
	col = mix(col, texture(screen, q + apart).rgb * 0.55 + texture(screen, q - apart * 0.7).rgb * 0.45, ghost);
	// out of focus towards the edges
	float blur = loose * smoothstep(0.18, 0.75, out_there) * 0.010;
	if (blur > 0.0004) {
		vec3 soft = col;
		for (int i = 0; i < 6; i++) {
			float a = float(i) * 1.0472 + when * 0.1;
			soft += texture(screen, q + vec2(cos(a) / ratio.x, sin(a)) * blur).rgb;
		}
		col = mix(col, soft / 7.0, smoothstep(0.15, 0.6, k));
	}
	// and everything is a good deal warmer
	float grey = dot(col, vec3(0.30, 0.59, 0.11));
	col = mix(col, mix(vec3(grey), col, 1.22) * vec3(1.07, 0.99, 0.84), drunk * 0.75);
	float rim = smoothstep(0.42, 1.05, out_there) * drunk * (0.55 + 0.10 * sin(when * 1.9));
	COLOR = vec4(mix(col, vec3(0.62, 0.27, 0.07), rim), 1.0);
}
