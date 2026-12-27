shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// The ink line around everything that has no outline of its own (BERT-FORGE §9.7): one screen-wide pass
// that draws where the depth jumps or a wall turns a corner. Forward+ only (it reads the normals).

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D nr_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform vec3 ink_color : source_color = vec3(0.17, 0.115, 0.12);
uniform float thickness = 1.25;         // pixels at 720 lines
uniform float reach = 55.0;             // corners stop being drawn this far off; outlines go on
uniform float strength = 0.92;
uniform float fog = 0.0;                // weather (§10.14): lines go under in it like everything else

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float dist(float d, vec2 uv, mat4 inv) {
	vec4 v = inv * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec2 o = thickness * max(VIEWPORT_SIZE.y / 720.0, 0.8) / VIEWPORT_SIZE;
	vec2 dirs[4] = { vec2(1, 0), vec2(0, 1), vec2(0.7, 0.7), vec2(0.7, -0.7) };
	float d0 = texture(depth_tex, SCREEN_UV).r;
	vec4 n0 = texture(nr_tex, SCREEN_UV);
	vec3 a0 = normalize(n0.xyz * 2.0 - 1.0);
	float jump = 0.0;
	float near = d0;                    // the closest thing here: the line is part of that
	float turn = 0.0;
	float wall = step(n0.a, 0.93);
	for (int i = 0; i < 4; i++) {
		vec2 u1 = SCREEN_UV + dirs[i] * o;
		vec2 u2 = SCREEN_UV - dirs[i] * o;
		float d1 = texture(depth_tex, u1).r;
		float d2 = texture(depth_tex, u2).r;
		// depth is straight across a flat face, so only a real step bends it
		jump = max(jump, abs(d1 + d2 - 2.0 * d0) / max(max(d0, max(d1, d2)), 1e-5));
		near = max(near, max(d1, d2));
		vec4 n1 = texture(nr_tex, u1);
		vec4 n2 = texture(nr_tex, u2);
		if (n1.a < 0.93 && n2.a < 0.93) {
			turn = max(turn, 1.0 - dot(normalize(n1.xyz * 2.0 - 1.0), normalize(n2.xyz * 2.0 - 1.0)));
		}
	}
	float z = d0 > 0.0 ? dist(d0, SCREEN_UV, INV_PROJECTION_MATRIX) : 1e4;
	float ink = smoothstep(0.05, 0.11, jump);
	ink = max(ink, wall * smoothstep(0.25, 0.5, turn) * (1.0 - smoothstep(reach * 0.5, reach, z)));
	ALBEDO = ink_color;
	ALPHA = ink * strength * (fog > 0.0 && near > 0.0 ? exp(-fog * dist(near, SCREEN_UV, INV_PROJECTION_MATRIX)) : 1.0);
}
