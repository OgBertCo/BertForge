extends Node3D
## Model viewer (BERT-FORGE §9.8): every .vox in the game's model folders and every Chibi no Americano
## body and sculpt, in collapsible groups with a filter box, on a turntable, plus buttons for the
## procedural animations and moods. F5 reloads the files after editing them. Drag to orbit, wheel to
## zoom. --show=<name> opens on a model.

var _list: VBoxContainer
var _filter: LineEdit
var _model: Node3D
var _body: VoxelCharacter
var _pivot: Node3D
var _cam: Camera3D
var _yaw := 0.6
var _pitch := -0.25
var _dist := 3.5
var _spin := true
var _drag := false
var _info: Label
var _anim := ""
var _moods: Control
var _open := {"bodies": true, "characters": true, "sculpts": false, "weapons": false, "props": false}
const TITLES := {"bodies": "Chibi no Americano", "sculpts": "Chibi no Americano props"}
var _current := ["", ""]
var _mid := 0.3


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#1a1d26")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.72, 0.85)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.ssao_enabled = true
	e.glow_enabled = true
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(8, 8)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.22, 0.24, 0.3)
	floor_mi.material_override = fm
	add_child(floor_mi)
	_pivot = Node3D.new()
	add_child(_pivot)
	_cam = Camera3D.new()
	_cam.fov = 40
	add_child(_cam)
	_cam.current = true
	_build_ui()


func _build_ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	var p := UiKit.panel(Vector2(300, 0))
	p.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	cl.add_child(p)
	var v := UiKit.vbox(6)
	p.add_child(v)
	v.add_child(UiKit.label("MODEL VIEWER", 20, UiKit.GOLD))
	_filter = LineEdit.new()
	_filter.placeholder_text = "filter"
	_filter.text_changed.connect(func(_t: String) -> void: _fill())
	v.add_child(_filter)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)
	_list = UiKit.vbox(2)
	sc.add_child(_list)
	v.add_child(UiKit.button("Reload files (F5)", _reload))
	v.add_child(UiKit.button("Back to menu", Game.goto_menu))
	var anims := UiKit.panel(Vector2(0, 0))
	anims.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	anims.offset_left = 310
	anims.offset_top = -64
	cl.add_child(anims)
	var row := UiKit.hbox(4)
	anims.add_child(row)
	for a in ["idle", "walk", "run", "aim", "aim both", "combat", "crouch", "sit", "talk", "jump", "slash", "stab", "cast", "flinch", "death", "ragdoll", "spin"]:
		var an: String = a
		row.add_child(UiKit.button(a, func() -> void: _play(an)))
	_moods = UiKit.panel(Vector2(0, 0))
	_moods.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_moods.offset_left = 310
	_moods.offset_top = -124
	_moods.offset_bottom = -68
	_moods.visible = false
	cl.add_child(_moods)
	var faces := UiKit.hbox(4)
	_moods.add_child(faces)
	for m: String in AmericanoCharacter.MOODS:
		faces.add_child(UiKit.button(m if m != "" else "neutral", func() -> void:
			if _body is AmericanoCharacter:
				(_body as AmericanoCharacter).set_mood(m)))
	_info = UiKit.label("", 15, UiKit.TEXT)
	_info.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_info.position = Vector2(-420, 16)
	cl.add_child(_info)
	_fill()
	var first := str(Game.args.get("show", ""))
	if Registry.bodies.has(first):
		_show("bodies", first)
	elif Registry.sculpts.has(first):
		_show("sculpts", first)


func _fill() -> void:
	for c in _list.get_children():
		c.queue_free()
	var q := _filter.text.to_lower()
	for kind: String in _open:
		var names: Array = []
		if TITLES.has(kind):
			names = (Registry.bodies if kind == "bodies" else Registry.sculpts).keys()
		else:
			var d := DirAccess.open(Registry.vox_dirs.get(kind, "res://game/assets/vox/" + kind))
			if d == null:
				continue
			for f in d.get_files():
				if f.ends_with(".vox"):
					names.append(f.get_basename())
			names.sort()
		names = names.filter(func(n: String) -> bool: return q == "" or n.to_lower().contains(q))
		if names.is_empty():
			continue
		var k: String = kind
		var head := UiKit.button(("v  " if _open[kind] or q != "" else ">  ") + "%s (%d)" % [TITLES.get(kind, kind.capitalize()), names.size()], func() -> void:
			_open[k] = not _open[k]
			_fill())
		head.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_list.add_child(head)
		if not _open[kind] and q == "":
			continue
		for n in names:
			var nm: String = n
			var b := UiKit.button("    " + n, func() -> void: _show(k, nm))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.flat = true
			_list.add_child(b)


func _show(kind: String, n: String) -> void:
	_current = [kind, n]
	if _model:
		_model.queue_free()
	_body = null
	_moods.visible = kind == "bodies"
	if TITLES.has(kind):
		_show_drawn(kind, n)
		return
	var dir: String = Registry.vox_dirs.get(kind, "res://game/assets/vox/" + kind)
	var path := "%s/%s.vox" % [dir, n]
	if kind == "characters":
		_body = BodyUtil.make_body("characters", n, BodyUtil.rig_used_by(n))
		_model = _body
		_dist = 3.9
	else:
		_model = VoxModel.make(path, 0.012 if kind == "weapons" else 0.05)
		_dist = 1.2 if kind == "weapons" else 4.0
	_pivot.add_child(_model)
	var d := VoxLoader.load_data(path)
	_info.text = "%s\n%s\n%d x %d x %d voxels, %d filled" % [n, path, d.size.x, d.size.y, d.size.z, d.count] if d else path


## A body or a prop made from a recipe instead of a file.
func _show_drawn(kind: String, n: String) -> void:
	if kind == "bodies":
		var ac := AmericanoCharacter.create(n)
		_body = ac
		_model = ac
		_pivot.add_child(ac)
		_dist = 3.9
		_info.text = "%s\nChibi no Americano body\n%d triangles" % [n, int(ac.info.get("tris", 0))]
	else:
		var p := AmericanoProp.make(n)
		_model = p
		_pivot.add_child(p)
		var b := p.mesh.get_aabb()
		_dist = maxf(b.size.length() * 1.6, 1.0)
		_mid = b.get_center().y
		_info.text = "%s\nChibi no Americano prop\n%.1f x %.1f x %.1f m" % [n, b.size.x, b.size.y, b.size.z]

func _play(a: String) -> void:
	if a == "spin":
		_spin = not _spin
		return
	if _body == null:
		return
	if _body.dead or _body.ragdoll or _body.parts.is_empty():
		_body.dead = false
		_body.ragdoll = false
		_body.rotation = Vector3.ZERO
		_body.position = Vector3.ZERO
		_body.build()
	for f in ["airborne", "aiming", "aim_both", "talking", "crouching", "combat", "sitting"]:
		_body.set(f, false)
	_body.move_speed = 0.0
	match a:
		"walk": _body.move_speed = 2.8
		"run": _body.move_speed = 8.0
		"aim": _body.aiming = true
		"aim both": _body.aim_both = true
		"combat": _body.combat = true
		"crouch": _body.crouching = true
		"sit": _body.sitting = true
		"talk": _body.talking = true
		"jump": _body.airborne = true
		"slash": _body.slash("slash_r")
		"stab": _body.slash("stab")
		"cast": _body.cast()
		"flinch":
			_body.flinch()
			_body.flash()
		"death": _body.play_death()
		"ragdoll": _body.ragdoll = true


func _process(delta: float) -> void:
	if _spin and not _drag:
		_yaw += delta * 0.5
	var dir := Vector3(sin(_yaw) * cos(_pitch), -sin(_pitch), cos(_yaw) * cos(_pitch))
	var target := Vector3(0, 0.9 if _body else (_mid if _current[0] == "sculpts" else 0.3), 0)
	_cam.position = target + dir * _dist
	_cam.look_at(target)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_drag = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_dist = maxf(_dist * 0.9, 0.4)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_dist = minf(_dist * 1.1, 200.0)
	elif e is InputEventMouseMotion and _drag:
		_yaw -= (e as InputEventMouseMotion).relative.x * 0.01
		_pitch = clampf(_pitch - (e as InputEventMouseMotion).relative.y * 0.01, -1.4, 0.4)
	elif e is InputEventKey and e.pressed and (e as InputEventKey).physical_keycode == KEY_F5:
		_reload()
	elif e is InputEventKey and e.pressed and (e as InputEventKey).physical_keycode == KEY_ESCAPE:
		Game.goto_menu()


func _reload() -> void:
	VoxLoader.clear_cache()
	VoxelCharacter.clear_cache()
	AmericanoCharacter.clear_cache()
	AmericanoProp.clear_cache()
	Registry.refresh()
	if _current[1] != "":
		_show(_current[0], _current[1])
