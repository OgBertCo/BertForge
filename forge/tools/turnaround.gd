extends Node3D
## Photographs a character from every side onto one sheet, the way a model gets checked before it
## goes in the game (BERT-FORGE §9.7). Works for any body: Chibi no Americano recipes and voxels.
##   godot --path . res://forge/tools/turnaround.tscn -- --body=mox --show=turn
## --show: turn (five views), poses, moods (the face), head (hair and hats close up), close, walk (one
## step, frame by frame), game (as small as it looks in play), all bodies side by side with --body=a,b,c --show=lineup
## Saves screenshots/turn_<body>_<show>.png and quits. --dark tries it at night.

const W := 420
const H := 620

var _vp: SubViewport
var _cam: Camera3D
var _stage: Node3D
var _shots: Array[Image] = []


func _ready() -> void:
	var ids := str(Game.args.get("body", "")).split(",", false)
	if ids.is_empty():
		ids = PackedStringArray(Registry.bodies.keys())
	var view := str(Game.args.get("show", "turn"))
	_vp = SubViewport.new()
	_vp.size = Vector2i(W, H)
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_stage = Node3D.new()
	_vp.add_child(_stage)
	_light()
	_cam = Camera3D.new()
	_cam.fov = 26
	_vp.add_child(_cam)
	for id in ids:
		_shots.clear()
		await _shoot(id, view, ids)
		_save("%s_%s" % [id if view != "lineup" else "all", view])
		if view == "lineup":
			break
	get_tree().quit()


func _light() -> void:
	var dark := Game.args.has("dark")
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#23262f") if dark else Color("#d9d8cf")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#5a6a9a") if dark else Color("#aab4d8")
	e.ambient_light_energy = 0.35 if dark else 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	_stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -42, 0)
	sun.light_color = Color("#ffedd0")
	sun.light_energy = 0.25 if dark else 1.0
	sun.shadow_enabled = true
	_stage.add_child(sun)
	if dark:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(1.4, 2.2, 1.2)
		lamp.light_color = Color("#ffb070")
		lamp.light_energy = 2.5
		lamp.omni_range = 7.0
		lamp.shadow_enabled = true
		_stage.add_child(lamp)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("#2c303b") if dark else Color("#cfcdc2")
	fm.roughness = 1.0
	fl.material_override = fm
	_stage.add_child(fl)


func _make(id: String) -> VoxelCharacter:
	var rig := ""
	for p: Dictionary in Registry.characters.values() + Registry.npcs.values():
		if str(p.get("body", p.get("model", ""))) == id:
			rig = str(p.get("rig", ""))
	var b := BodyUtil.make_body("characters", id, rig)
	if b == null:
		push_error("turnaround: no body '%s'" % id)
	return b


## Camera on a circle round the body: degrees from the front, metres of picture height.
func _aim(deg: float, y: float, tall: float, lift := 0.04) -> void:
	var dist := tall * 0.5 / tan(deg_to_rad(_cam.fov * 0.5))
	var a := deg_to_rad(deg)
	_cam.position = Vector3(sin(a) * dist, y + dist * lift, cos(a) * dist)
	_cam.look_at(Vector3(0, y, 0))


func _snap(settle := 2) -> void:
	for i in settle:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	_shots.append(img)


func _settle(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _shoot(id: String, view: String, ids: PackedStringArray) -> void:
	if view == "lineup":
		_vp.size = Vector2i(300 * ids.size(), 620)
		for i in ids.size():
			var o := _make(ids[i])
			if o:
				o.position.x = (i - (ids.size() - 1) * 0.5) * 1.05
				o.rotation.y = 0.25
				_stage.add_child(o)
		_aim(0, 1.03, 2.34)
		await _settle(0.6)
		await _snap()
		return
	var b := _make(id)
	if b == null:
		return
	_stage.add_child(b)
	if b is AmericanoCharacter and (b as AmericanoCharacter).info.has("tris"):
		print("%s: %d triangles" % [id, (b as AmericanoCharacter).info.tris])
	match view:
		"poses":
			for p: String in ["idle", "run", "aim", "aim_both", "combat", "crouch", "sit", "jump", "talk", "guard"]:
				for f in ["airborne", "aiming", "aim_both", "talking", "crouching", "combat", "sitting", "blade_guard"]:
					b.set(f, false)
				b.move_speed = 7.0 if p == "run" else 0.0
				match p:
					"aim": b.aiming = true
					"aim_both": b.aim_both = true
					"combat": b.combat = true
					"crouch": b.crouching = true
					"sit": b.sitting = true
					"jump": b.airborne = true
					"talk": b.talking = true
					"guard": b.blade_guard = true
				_aim(32, 0.95, 2.15)
				await _settle(0.45)
				await _snap()
		"moods":
			_vp.size = Vector2i(W, W)
			for m: String in AmericanoCharacter.MOODS:
				b.set_mood(m)
				var c: AABB = b.head_box()
				_aim(16, (b.parts.head as Node3D).global_position.y + c.get_center().y, 0.80, 0.0)
				await _settle(0.45)
				await _snap()
		"walk":
			for run: float in [2.4, 7.5]:
				b.move_speed = run
				await _settle(0.4)
				_aim(90, 0.95, 2.15)
				for i in 5:
					await _snap()
					await _settle(TAU / (4.0 + run * 1.6) / 5.0 - 0.034)
		"game":
			_vp.size = Vector2i(640, 360)
			_cam.fov = 65
			for d: Array in [[20, 3.0], [200, 3.0], [35, 6.0], [150, 6.0], [30, 12.0], [90, 12.0]]:
				var a := deg_to_rad(d[0])
				_cam.position = Vector3(sin(a) * d[1], 2.0, cos(a) * d[1])
				_cam.look_at(Vector3(0, 1.0, 0))
				await _settle(0.1)
				await _snap()
		"head":
			# hair, hats and faces from all round, as near as a cutscene gets
			_vp.size = Vector2i(W + 200, H)
			var mid := 1.5
			if b is AmericanoCharacter:
				mid = ((b as AmericanoCharacter).info.head_center as Vector3).y + 0.03
			for d: float in [0.0, 25.0, -40.0, 65.0, 130.0, 180.0]:
				_aim(d, mid, 0.78, 0.10 if absf(d) > 60.0 else 0.0)
				await _settle(0.12)
				await _snap()
		"close":
			_vp.size = Vector2i(W + 200, H)
			for d: Array in [[0, 1.42, 1.0], [35, 1.42, 1.0], [20, 0.95, 0.9], [25, 0.30, 0.75], [90, 0.80, 0.7], [180, 1.35, 1.2]]:
				_aim(d[0], d[1], d[2])
				await _settle(0.12)
				await _snap()
		_:
			for d: float in [0.0, 35.0, 90.0, 180.0, 325.0]:
				_aim(d, 0.98, 2.15)
				await _settle(0.35 if d == 0.0 else 0.05)
				await _snap()
	b.queue_free()


func _save(what: String) -> void:
	if _shots.is_empty():
		return
	var cols := mini(_shots.size(), 5 if _shots.size() != 6 else 3)
	var rows := ceili(_shots.size() / float(cols))
	var s := _shots[0].get_size()
	var sheet := Image.create_empty(s.x * cols, s.y * rows, false, Image.FORMAT_RGB8)
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(Vector2i.ZERO, s), Vector2i(i % cols * s.x, i / cols * s.y))
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	sheet.save_png("res://screenshots/turn_%s.png" % what)
	print("saved screenshots/turn_%s.png" % what)
