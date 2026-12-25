class_name MissionScene
extends Node3D
## The first-person mission scene (game/scenes/mission.tscn): builds the level from its file,
## spawns the chosen character at the Player Start, enemies at their markers, the HUD and the
## mission director, and handles the end of the mission (rewards, retry, back to hub / editor).
## Params (Game.params or --args): level, runner, job, story, return_scene, from_editor, buffs.

var level: GridLevel
var player: ForgePlayer
var director: MissionDirector
var hud: HUD
var data: LevelData
var level_path := ""
var from_editor := false


func _ready() -> void:
	level_path = Game.params.get("level", Game.args.get("level", Registry.path("default_mission", "")))
	if level_path != "" and not level_path.begins_with("res://") and not level_path.begins_with("user://"):
		level_path = "res://game/levels/%s.txt" % level_path
	from_editor = bool(Game.params.get("from_editor", false))
	if Game.params.has("procgen") or Game.args.has("procgen"):
		var pg: Dictionary = Game.params.get("procgen", {"template": str(Game.args.get("procgen", "random")), "seed": int(Game.args.get("seed", randi() % 100000)), "size": str(Game.args.get("size", "medium")), "storeys": int(Game.args.get("storeys", 1))})
		Game.params["procgen"] = pg
		data = ProcGen.generate(pg.get("template", "random"), int(pg.get("seed", 0)), pg.get("size", "medium"), pg)
		level_path = ""
	elif Game.params.has("level_data"):
		data = Game.params.level_data
	elif level_path != "":
		data = LevelData.load_file(level_path)
	if data == null:
		data = LevelData.blank(12, 12)
		data.set_ch(3, 3, 0, "S")
	level = GridLevel.create(data)
	add_child(level)
	hud = HUD.new()
	hud.set_mode("mission")
	add_child(hud)
	_spawn_player()
	_spawn_enemies()
	director = MissionDirector.new()
	add_child(director)
	director.setup(level, player)
	director.mission_complete.connect(_on_complete)
	director.mission_failed.connect(_on_failed)
	director.call_deferred("begin")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if data.meta.has("name"):
		HUD.toast(str(data.meta.name), UiKit.ACCENT, 4.0)
	Story.emit_event.call_deferred("entered", {"scene": data.meta.get("id", level_path.get_file().get_basename())})


func _spawn_player() -> void:
	var starts := level.spawn_points("S")
	var start: Dictionary = starts[0] if not starts.is_empty() else {"pos": Vector3(4.5, 0, 4.5), "rot": 0, "opts": {}}
	start = Game.start_at(start)
	var runner: String = Game.params.get("runner", "")
	if runner == "":
		runner = str(Game.args.get("runner", ""))
	if runner == "":
		runner = (start.opts as Dictionary).get("runner", data.meta.get("runner", Game.runner))
	if not Registry.characters.has(runner):
		runner = Registry.character_order[0]
	player = ForgePlayer.new()
	var brain: ActorBrain = LocalBrain.new()
	if Game.flag("autoplay"):
		var bb := BotBrain.new()
		bb.difficulty = 2
		brain = bb
	player.setup(runner, brain, true)
	player.reflex_enabled = bool(Game.settings.reflex) and bool(data.meta.get("reflex", true)) and not Net.is_online()
	player.position = start.pos + Vector3.UP * 0.1
	player.rotation.y = -int(start.rot) * PI / 2.0
	add_child(player)
	hud.bind(player)
	var buffs: Dictionary = Game.params.get("buffs", {})
	if buffs.has("gauge_mult"):
		player.gauge_max *= float(buffs.gauge_mult)
		player.gauge = player.gauge_max
	if bool(Game.params.get("story", false)):
		var st := Game.state_for(runner)
		if st.has("hp"):
			player.hp = clampf(float(st.hp), 25.0, player.max_hp)


func _spawn_enemies() -> void:
	for c in level.markers:
		var lc: Dictionary = Registry.level_char(c)
		if lc.get("kind", "") != "enemy":
			continue
		for m: Dictionary in level.markers[c]:
			var e := Enemy.create(lc.id, m.opts)
			e.position = m.pos + Vector3.UP * 0.05
			e.rotation.y = -int(m.rot) * PI / 2.0
			level.entities.add_child(e)


func _on_complete() -> void:
	var reward := int(data.meta.get("reward", 0))
	var t := "%d:%02d" % [int(director.elapsed) / 60, int(director.elapsed) % 60]
	Game.state_for(player.char_id)["hp"] = player.hp
	hud.end_screen("MISSION COMPLETE", "%s\nTime %s   Kills %d%s" % [data.meta.get("name", ""), t, player.kills, ("   Reward %d" % reward) if reward > 0 else ""], true, _end_buttons(true))
	get_tree().paused = false
	player.brain.set("enabled", false)
	_report(true)


func _on_failed(reason: String) -> void:
	hud.end_screen("MISSION FAILED", reason, false, _end_buttons(false))
	player.brain.set("enabled", false)
	_report(false)


func _report(success: bool) -> void:
	if bool(Game.params.get("story", false)):
		Life.mission_finished({"success": success, "job": Game.params.get("job", ""), "mission": data.meta.get("id", level_path.get_file().get_basename()),
			"reward": int(data.meta.get("reward", 0))})


func _end_buttons(success: bool) -> Array:
	var b := []
	if from_editor:
		b.append(["Back to editor  [F5]", _back_to_editor])
	if not success or not bool(Game.params.get("story", false)):
		b.append(["Retry", _retry])
	var ret: String = Game.params.get("return_scene", "")
	if ret != "":
		b.append(["Continue", func() -> void: Game.goto(ret, {"returning": true})])
	b.append(["Main menu", Game.goto_menu])
	return b


func _retry() -> void:
	Game.goto(scene_file_path, Game.params)


func _back_to_editor() -> void:
	Game.goto(Registry.path("editor_scene", "res://game/scenes/level_editor.tscn"), {"level": level_path, "level_data": data, "returning": true})


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match (e as InputEventKey).physical_keycode:
			KEY_F5:
				if from_editor:
					_back_to_editor()
			KEY_ESCAPE:
				if not ModalPanel.any_open() and not director.finished:
					var extra := []
					if from_editor:
						extra.append(["Back to editor", _back_to_editor])
					PauseMenu.open_menu(extra, _retry)
			KEY_J:
				if not ModalPanel.any_open():
					InventoryUI.open("quests")
