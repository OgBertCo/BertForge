class_name SeeAs
extends CanvasLayer
## Shows the whole game the way somebody sees it who is missing one kind of cone (BERT-FORGE §13.13), for looking over a game's
## colours without being one of them:  -- --see-as=deutan   (or protan, tritan, or grey: no colours at all)
## Together with --colors=red_green it shows what the setting for them does.

const CODE := "shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform vec3 r; uniform vec3 g; uniform vec3 b;
vec3 lin(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
vec3 out_(vec3 c) { return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c)); }
void fragment() {
	vec3 c = lin(texture(screen, SCREEN_UV).rgb);
	COLOR = vec4(out_(clamp(vec3(dot(r, c), dot(g, c), dot(b, c)), 0.0, 1.0)), 1.0);
}"
const GREY := [0.2126, 0.7152, 0.0722, 0.2126, 0.7152, 0.0722, 0.2126, 0.7152, 0.0722]


static func start(parent: Node, eyes: String) -> SeeAs:
	if not Palette.MISSING.has(eyes) and eyes != "grey":
		print("--see-as: deutan, protan, tritan or grey, not \"%s\"" % eyes)
		return null
	var s := SeeAs.new()
	s.layer = 128
	s.process_mode = Node.PROCESS_MODE_ALWAYS
	var m: Array = Palette.MISSING.get(eyes, GREY)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = CODE
	for i in 3:
		mat.set_shader_parameter("rgb"[i], Vector3(m[i * 3], m[i * 3 + 1], m[i * 3 + 2]))
	var all := ColorRect.new()
	all.set_anchors_preset(Control.PRESET_FULL_RECT)
	all.mouse_filter = Control.MOUSE_FILTER_IGNORE
	all.material = mat
	s.add_child(all)
	parent.add_child(s)
	return s
