extends Node3D
## Renders every model of a folder into one image for art review (BERT-FORGE §14).
##   godot --path . res://forge/tools/contact_sheet.tscn -- --kind=characters [--out=res://screenshots/sheet.png] [--turn=30]
## kind: characters | weapons | props. Characters are posed with their rig; turn rotates them.

var kind := "characters"
var out := ""
var turn := 25.0


func _ready() -> void:
	kind = str(Game.args.get("kind", "characters"))
	turn = float(Game.args.get("turn", 25.0))
	out = str(Game.args.get("out", "res://screenshots/sheet_%s.png" % kind))
	var dir: String = Registry.vox_dirs.get(kind, "res://game/assets/vox/" + kind)
	var files: Array = []
	var d := DirAccess.open(dir)
	for f in d.get_files():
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
	var spacing := 1.5 if kind == "characters" else (0.8 if kind == "weapons" else 3.2)
	var x := 0.0
	var max_h := 0.0
	for n in files:
		var node: Node3D
		if kind == "characters":
			var rig := Registry.rig_for("characters", n)
			for r in ["chibi.rig.json", "realistic.rig.json"]:
				if _is_style(n, r):
					rig = dir + "/" + r
			var vc := VoxelCharacter.new()
			vc.vox_path = "%s/%s.vox" % [dir, n]
			vc.rig_path = rig
			node = vc
			max_h = 2.1
		else:
			var vm := VoxModel.make("%s/%s.vox" % [dir, n], 0.012 if kind == "weapons" else 0.05)
			node = vm
		add_child(node)
		node.position = Vector3(x, 0, 0)
		node.rotation_degrees.y = turn if kind == "characters" else (90.0 if kind == "weapons" else turn)
		var lbl := Label3D.new()
		lbl.text = n
		lbl.pixel_size = 0.003
		lbl.modulate = Color(0.1, 0.1, 0.12)
		lbl.position = Vector3(x, -0.15, 0.5)
		add_child(lbl)
		x += spacing
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var width := maxf(x, spacing)
	cam.size = maxf(width * 0.62, max_h * 1.3) if kind == "characters" else width * 0.6
	cam.position = Vector3((x - spacing) * 0.5, 1.0 if kind == "characters" else 0.6, 8.0)
	cam.current = true
	add_child(cam)
	get_window().size = Vector2i(1800, 700)
	await get_tree().create_timer(0.8).timeout
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	get_viewport().get_texture().get_image().save_png(out)
	print("contact sheet: ", out)
	get_tree().quit()


func _is_style(n: String, rig: String) -> bool:
	var f := FileAccess.open("res://game/defs/characters.gd", FileAccess.READ)
	var _t := f.get_as_text() if f else ""
	var chibi := ["pip", "juniper", "bram", "tink", "skitter"]
	return (rig == "chibi.rig.json") == chibi.has(n)
