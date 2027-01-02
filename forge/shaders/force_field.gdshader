shader_type spatial;
// The screen across a big opening (SpaceDoor with "field"): something to see through and not to fly through. It gets thinner
// and flickers with everything that holds it up going down (`held`, 0..1), and `gone` takes it away. Its texels are 1/4 m.
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, depth_draw_never;

uniform vec2 half_size = vec2(8.0, 4.0);
uniform vec4 paint : source_color = vec4(1.0, 0.42, 0.18, 1.0);
uniform float held = 1.0;
uniform float gone = 0.0;
uniform float still_ = 0.0;           // 1: it doesn't flicker (for people who can't have that)
varying vec2 o;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	o = VERTEX.xy;
}

void fragment() {
	vec2 t = floor(o * 4.0);
	vec2 cell = floor(t / 6.0);
	vec2 in_cell = mod(t + vec2(mod(cell.y, 2.0) * 3.0, 0.0), 6.0);
	float line = step(in_cell.x, 0.5) + step(in_cell.y, 0.5);
	float wave = 0.5 + 0.5 * sin(o.y * 0.9 - TIME * 2.2 + sin(o.x * 0.35) * 1.5);
	float edge = smoothstep(2.2, 0.0, min(half_size.x - abs(o.x), half_size.y - abs(o.y)));
	float spark = step(0.985, h21(cell + floor(TIME * 3.0))) * 0.5;
	float a = 0.055 + 0.16 * min(line, 1.0) * (0.35 + 0.65 * wave) + 0.45 * edge + spark * 0.5;
	float bad = (1.0 - held) * (1.0 - still_);
	a *= mix(0.35, 1.0, held) * (1.0 - bad * 0.7 * step(0.55, h21(vec2(floor(TIME * 14.0), cell.y))));
	a *= step(h21(t * 0.37 + 3.0), 1.0 - gone);
	ALBEDO = paint.rgb * 1.6;
	ALPHA = clamp(a, 0.0, 1.0);
}
