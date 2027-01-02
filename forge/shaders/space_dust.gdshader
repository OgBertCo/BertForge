shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Motes that hang in space round the camera (Space): the box of them is always where the camera is, each goes out on one side and
// comes in again on the other, and they're drawn out the way they rush past.

uniform float box = 46.0;
uniform vec3 blow = vec3(0.0);
varying float shine;

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 at = mod(home - eye, box) - box * 0.5;
	float far = length(at);
	float fast = length(blow);
	vec3 along = fast > 1.0 ? blow / fast : INV_VIEW_MATRIX[0].xyz;
	vec3 to_eye = normalize(-at);
	vec3 side = cross(along, to_eye);
	float sl = length(side);
	side = sl > 0.05 ? side / sl : INV_VIEW_MATRIX[1].xyz;
	float wide = 0.018 + far * 0.0011;
	float streak = wide + min(fast, 60.0) * 0.016;
	vec3 w = eye + at + along * VERTEX.x * streak + side * VERTEX.y * wide;
	shine = smoothstep(box * 0.5, box * 0.28, far) * smoothstep(1.2, 4.0, far) * clamp(0.25 + fast * 0.05, 0.0, 1.0) * (wide / streak * 0.6 + 0.4);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(w, 1.0));
}

void fragment() {
	ALBEDO = vec3(0.62, 0.74, 0.92) * 0.6;
	ALPHA = shine * 0.7;
}
