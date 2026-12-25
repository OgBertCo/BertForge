extends Node3D
## Renders every model of a kind into one image for art review (BERT-FORGE §14).
##   godot --path . res://forge/tools/contact_sheet.tscn -- --kind=characters [--out=res://screenshots/sheet.png] [--turn=30] [--only=a,b]
## kind: characters | weapons | props (the .vox folders), or bodies | sculpts (Chibi no Americano).
## Characters are posed with their rig; turn rotates them. Sculpts are laid out in rows by size.

var kind := "characters"
var out := ""
var turn := 25.0


func _ready() -> void:
	kind = str(Game.args.get("kind", "characters"))
	turn = float(Game.args.get("turn", 25.0))
	out = str(Game.args.get("out", "res://screenshots/sheet_%s.png" % kind))
	var dir: String = Registry.vox_dirs.get(kind, "res://game/assets/vox/" + kind)
	var files: Array = []
	if kind == "bodies":
		files = Registry.bodies.keys()
	elif kind == "sculpts":
		files = Registry.sculpts.keys()
	else:
		for f in DirAccess.open(dir).get_files():
			if f.ends_with(".vox"):
				files.append(f.get_basename())
		files.sort()
	var only := str(Game.args.get("only", ""))
	if only != "":
		files = files.filter(func(n: String) -> bool: return only.split(",").has(n))
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#e6e3df")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.85, 0.9)
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.ssao_enabled = true
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	add_child(sun)
	var people := kind == "characters" or kind == "bodies"
	var spacing := 1.5 if people else (0.8 if kind == "weapons" else 3.2)
	var x := 0.0
	var i := 0
	var cols := ceili(sqrt(files.size() * 1.8)) if kind == "sculpts" else files.size()
	for n: String in files:
		var node: Node3D
		if people:
			node = BodyUtil.make_body("characters", n, BodyUtil.rig_used_by(n))
		elif kind == "sculpts":
			# every sculpt at the same size on the page, whatever it measures
			node = Node3D.new()
			var m := AmericanoProp.make(n)
			var a := m.mesh.get_aabb()
			var k := 2.2 / maxf(a.size.length(), 0.01)
			m.scale = Vector3.ONE * k
			m.position = -a.get_center() * k + Vector3.UP * 0.9
			node.add_child(m)
		else:
			node = VoxModel.make("%s/%s.vox" % [dir, n], 0.012 if kind == "weapons" else 0.05)
		add_child(node)
		x = (i % cols) * spacing
		var y := -(i / cols) * 2.7
		node.position = Vector3(x, y, 0)
		node.rotation_degrees = Vector3(18 if kind == "sculpts" else 0, 90.0 if kind == "weapons" else turn, 0)
		var lbl := Label3D.new()
		lbl.text = n
		lbl.pixel_size = 0.003 if kind != "sculpts" else 0.007
		lbl.modulate = Color(0.1, 0.1, 0.12)
		lbl.outline_size = 0
		lbl.position = Vector3(x, y - (0.15 if kind != "sculpts" else 0.4), 1.5)
		add_child(lbl)
		i += 1
	var rows := ceili(float(files.size()) / cols)
	var width := cols * spacing
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.position = Vector3((width - spacing) * 0.5, 1.0 if people else 0.6, 8.0)
	var win := Vector2i(1800, 700)
	if kind == "sculpts":
		cam.position.y = 0.7 - (rows - 1) * 1.35
		win = Vector2i(1800, int(1800.0 * rows * 2.7 / width))
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.size = width
	else:
		cam.size = maxf(width * 0.62 * 0.72, 2.7) if people else width * 0.6
	cam.current = true
	add_child(cam)
	get_window().size = win
	await get_tree().create_timer(0.8).timeout
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	get_viewport().get_texture().get_image().save_png(out)
	print("contact sheet: ", out)
	get_tree().quit()

