class_name CutsceneStage
extends Node3D
## A scene that exists to play one cutscene (game/scenes/cutscene.tscn): builds its level, puts the
## player and the enemies at their markers, plays it, then goes on. The scene viewer in the main
## menu, the level editor's Preview, an opening scene and scenes set in another level all come here.
## Params (Game.params or --args): cutscene, level, level_data, replay, then (scene path),
## then_params, from_editor, runner.
##   godot --path . res://game/scenes/cutscene.tscn -- --cutscene=welcome
## --sheet[=seconds] saves a contact sheet instead (screenshots/<id>_sheet.png, one frame every
## `seconds` of scene time, default 1.5) and quits: the quick way to check a whole scene.

var level: GridLevel
var player: ExplorePlayer
var hud: HUD
var data: LevelData
var scene_id := ""
var _frames: Array[Image] = []


func _ready() -> void:
	scene_id = str(Game.params.get("cutscene", Game.args.get("cutscene", "")))
	var path: String = str(Game.params.get("level", ""))
	if path == "":
		path = str(Registry.cutscene(scene_id).get("level", Registry.path("hub_level", "")))
	data = Game.params.level_data if Game.params.has("level_data") else LevelData.load_file(path)
	if data == null:
		data = LevelData.blank(12, 12)
	if not Story.started:
		if Game.params.get("replay", Game.args.has("cutscene")) == true or not Story.load_game():
			Story.new_game()
	level = GridLevel.create(data)
	add_child(level)
	var starts := level.spawn_points("S")
	var start: Dictionary = starts[0] if not starts.is_empty() else {"pos": Vector3(4.5, 0, 4.5), "rot": 0}
	player = ExplorePlayer.new()
	var who: String = str(Game.params.get("runner", Registry.cutscene(scene_id).get("runner", Game.runner)))
	player.setup(who if Registry.characters.has(who) else Registry.character_order[0])
	player.position = (start.pos as Vector3) + Vector3.UP * 0.1
	player.rotation.y = -int(start.rot) * PI / 2.0
	add_child(player)
	hud = HUD.new()
	add_child(hud)
	hud.set_mode("hub")
	for c in level.markers:
		var lc: Dictionary = Registry.level_char(c)
		if lc.get("kind", "") != "enemy":
			continue
		for m: Dictionary in level.markers[c]:
			var e := Enemy.create(lc.id, m.opts)
			e.position = (m.pos as Vector3) + Vector3.UP * 0.05
			e.rotation.y = -int(m.rot) * PI / 2.0
			level.entities.add_child(e)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_begin.call_deferred()


func _begin() -> void:
	# a couple of frames, in the dark, so every body is built and standing on the floor
	var dark := CutsceneOverlay.new()
	add_child(dark)
	dark.cover(true)
	for i in 4:
		await get_tree().physics_frame
	var c := Cutscene.play(scene_id, {"here": true, "covered": true, "replay": Game.params.get("replay", Game.args.has("cutscene"))})
	dark.cover(false)
	if c and Game.args.has("sheet"):
		await _sheet(c)
		return
	if c:
		var state := {"done": false, "going": ""}
		c.finished.connect(func(_s: bool) -> void:
			dark.cover(true)           # the walk-about camera is back: nothing to see before we go
			state.done = true
			state.going = c.going)
		while not state.done:
			await get_tree().process_frame
		if state.going != "":           # a "goto" or "mission" step has already picked what's next
			return
	_leave()


func _leave() -> void:
	if Game.args.has("autoshot"):
		return
	if Game.args.has("cutscene") and not Game.params.has("then"):
		get_tree().quit()
		return
	if Game.params.get("from_editor", false) == true:
		LevelEditor.back_from_playtest(Game.params)
		return
	var then: String = str(Game.params.get("then", ""))
	if then == "":
		Game.goto_menu()
	else:
		Game.goto(then, Game.params.get("then_params", {}))


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).physical_keycode == KEY_F5 and Game.params.get("from_editor", false) == true:
		LevelEditor.back_from_playtest(Game.params)


func _sheet(c: Cutscene) -> void:
	var every := float(Game.args.sheet) if str(Game.args.sheet).is_valid_float() else 1.5
	var next := every * 0.5
	while is_instance_valid(c) and Cutscene.active() and _frames.size() < 60:
		await RenderingServer.frame_post_draw
		if is_instance_valid(c) and c.clock >= next:
			next += every
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(480, 270, Image.INTERPOLATE_BILINEAR)
			_frames.append(img)
	if not _frames.is_empty():
		var cols := 4
		var rows := ceili(_frames.size() / float(cols))
		var sheet := Image.create_empty(480 * cols, 270 * rows, false, Image.FORMAT_RGB8)
		for i in _frames.size():
			sheet.blit_rect(_frames[i], Rect2i(0, 0, 480, 270), Vector2i(i % cols * 480, i / cols * 270))
		DirAccess.make_dir_recursive_absolute("res://screenshots")
		sheet.save_png("res://screenshots/%s_sheet.png" % scene_id)
		print("cutscene sheet: screenshots/%s_sheet.png, %d frames, %.1f s" % [scene_id, _frames.size(), next])
	get_tree().quit()
