class_name MissionScene
extends Node3D
## The first-person mission scene (game/scenes/mission.tscn): builds the level from its file,
## spawns the chosen character at the Player Start, enemies at their markers, the HUD and the
## mission director, and handles the end of the mission (rewards, retry, back to hub / editor).
## Params (Game.params or --args): level, runner, job, story, return_scene, from_editor, buffs,
## companions ([ids]: §7.11), mission and campaign (ids: §7.9), checkpoint (a snapshot to pick up from: §7.8).

var level: GridLevel
var player: ForgePlayer
var director: MissionDirector
var party: Party
var hints: Hints
var way: Wayfinder
var hud: HUD
var data: LevelData
var level_path := ""
var from_editor := false
var checkpoint := {}            # the last snapshot, {} before the first
var earned := 0                 # experience so far; it only counts once the mission is won (Progress)


func _ready() -> void:
	level_path = Game.params.get("level", Game.args.get("level", Registry.path("default_mission", "")))
	if level_path != "" and not level_path.begins_with("res://") and not level_path.begins_with("user://"):
		level_path = "res://game/levels/%s.txt" % level_path
	from_editor = bool(Game.params.get("from_editor", false))
	Progress.in_story = Game.params.get("story", false) == true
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
	checkpoint = Game.params.get("checkpoint", {})
	if not Checkpoint.fits(checkpoint, data):
		checkpoint = {}
	level = GridLevel.create(data)
	add_child(level)
	if not checkpoint.is_empty():
		Checkpoint.restore_level(level, checkpoint)
	hud = HUD.new()
	hud.set_mode("mission")
	add_child(hud)
	_spawn_player()
	_spawn_party()
	_spawn_enemies()
	director = MissionDirector.new()
	add_child(director)
	director.setup(level, player)
	way = Wayfinder.new()
	add_child(way)
	way.setup(director, SeenMap.new(level))
	way.load_state(checkpoint.get("way", {}))
	hud.chart(way.seen, way)
	hints = Hints.new()
	add_child(hints)
	hints.setup(level, player, hud, checkpoint.get("hints", []))
	if Game.flag("autoplay"):
		hints.set_physics_process(false)
	director.mission_complete.connect(_on_complete)
	director.mission_failed.connect(_on_failed)
	director.checkpoint_reached.connect(_save_checkpoint)
	if checkpoint.is_empty():
		director.call_deferred("begin")
	else:
		director.resume.call_deferred(checkpoint.mission)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not checkpoint.is_empty():
		return                        # they've seen the opening
	if data.meta.has("name"):
		HUD.toast(str(data.meta.name), UiKit.ACCENT, 4.0)
	Story.emit_event.call_deferred("entered", {"scene": data.meta.get("id", level_path.get_file().get_basename())})


func _process(delta: float) -> void:
	if not from_editor:
		SaveSlots.tick(Game.real_delta(delta))


func _exit_tree() -> void:
	SaveSlots.touch()


func _on_settings() -> void:
	_set_reflex()
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		e.fit_difficulty()


func _set_reflex() -> void:
	if player.dead:
		return
	var on: bool = Game.settings.reflex and data.meta.get("reflex", true) == true and not Net.is_online() and player.can_reflex
	if player.reflex_enabled and not on:
		player.stop_reflex()
	player.reflex_enabled = on


func _spawn_player() -> void:
	var back: Dictionary = checkpoint.get("player", {})
	var starts := level.spawn_points("S")
	var start: Dictionary = starts[0] if not starts.is_empty() else {"pos": Vector3(4.5, 0, 4.5), "rot": 0, "opts": {}}
	start = Game.start_at(start)
	var runner: String = Game.params.get("runner", "")
	if runner == "":
		runner = str(Game.args.get("runner", ""))
	if runner == "":
		runner = (start.opts as Dictionary).get("runner", data.meta.get("runner", Game.runner))
	if not back.is_empty():
		runner = back.who
	if not Registry.characters.has(runner):
		runner = Registry.character_order[0]
	player = ForgePlayer.new()
	var brain: ActorBrain = LocalBrain.new()
	if Game.flag("autoplay"):
		var bb := BotBrain.new()
		bb.difficulty = 2
		brain = bb
	player.setup(runner, brain, true)
	Progress.equip(player.profile, runner)
	_set_reflex()
	Game.settings_changed.connect(_on_settings)
	player.position = start.pos + Vector3.UP * 0.1
	player.rotation.y = -int(start.rot) * PI / 2.0
	add_child(player)
	if not back.is_empty():
		player.global_position = (back.pos as Vector3) + Vector3.UP * 0.1
		player.set_facing(float(back.yaw))
		for n: ForgeNPC in get_tree().get_nodes_in_group("escort"):
			if n.following:
				n.leader = player
	hud.bind(player)
	var buffs: Dictionary = Game.params.get("buffs", {})
	if buffs.has("gauge_mult"):
		player.gauge_max *= float(buffs.gauge_mult)
		player.gauge = player.gauge_max
	if bool(Game.params.get("story", false)):
		var st := Game.state_for(runner)
		if st.has("hp"):
			player.hp = clampf(float(st.hp), 25.0, player.max_hp)
	Checkpoint.restore_player(player, back if not back.is_empty() else Campaign.kit_for(Game.params), back.is_empty())
	player.weapons.give_gifts(player.profile)
	earned = int(checkpoint.get("earned", 0))
	if Progress.on():
		Story.event_fired.connect(_on_story)
		_earn(0)


func _on_story(ev: String, d: Dictionary) -> void:
	if ev == "enemy_killed":
		_earn(Progress.bounty(d.kind))
	elif ev == "objective_done":
		_earn(int(Progress.worth("optional" if d.get("optional", false) == true else "objective")))


func _earn(n: int) -> void:
	earned += n
	hud.experience(Progress.level(player.char_id), earned)


func _spawn_party() -> void:
	party = Party.new()
	add_child(party)
	party.setup(level, player)
	if checkpoint.is_empty():
		for id: String in Party.ids_for(Game.params, data.meta, player.char_id):
			party.join(id, Vector3.INF, 0.0, true)
	else:
		party.load_state(checkpoint.get("party", []))
	# whoever is with you already isn't also standing there waiting to be asked, and nobody meets themselves
	for n: ForgeNPC in get_tree().get_nodes_in_group("npc"):
		if n.companion != "" and (party.find(n.companion) != null or Party.character_of(n.companion) == player.char_id):
			n.queue_free()


func _spawn_enemies() -> void:
	for c in level.markers:
		var lc: Dictionary = Registry.level_char(c)
		if lc.get("kind", "") != "enemy":
			continue
		for m: Dictionary in level.markers[c]:
			if not checkpoint.is_empty() and not (checkpoint.alive as Array).has(LevelData.key(m.cell.z, m.cell.x, m.cell.y)):
				continue
			var e := Enemy.create(lc.id, m.opts)
			e.placed = m.cell
			e.area = str(LevelAreas.of(data, m.cell).get("id", ""))
			e.position = m.pos + Vector3.UP * 0.05
			e.rotation.y = -int(m.rot) * PI / 2.0
			level.entities.add_child(e)
	for o: Dictionary in checkpoint.get("others", []):
		var e := Enemy.create(o.kind, o.opts)
		e.wave = true
		e.area = o.area
		e.position = o.pos + Vector3.UP * 0.05
		level.entities.add_child(e)
		e.alert_to(player.global_position)


# ------------------------------------------------------------------ checkpoints (§7.8)

func _save_checkpoint(label: String, area: String) -> void:
	if data.meta.get("checkpoints", true) != true or director.finished or not player.is_alive():
		return
	if area != "" and checkpoint.get("area", "") == area:
		return                        # back at the one we came from
	var el := level.riding(player)
	if el:                            # between two floors: once they're out of the way of the doors
		el.arrived.connect(func(_stop: int) -> void: _save_checkpoint(label, area), CONNECT_ONE_SHOT)
		return
	checkpoint = Checkpoint.take(self, label, area)
	checkpoint["area"] = area
	Campaign.keep_checkpoint(Game.params, checkpoint)
	HUD.toast("Checkpoint", UiKit.OK, 2.0)


func _on_complete() -> void:
	var reward := int(data.meta.get("reward", 0))
	var t := "%d:%02d" % [int(director.elapsed) / 60, int(director.elapsed) % 60]
	Game.state_for(player.char_id)["hp"] = player.hp
	var got := _bank()
	Campaign.finished(Game.params, {"time": director.elapsed, "kills": player.kills}, Checkpoint.player_state(player))
	var last := Campaign.of(Game.params) != "" and Campaign.next(Game.params) == ""
	_results("CAMPAIGN COMPLETE" if last else "MISSION COMPLETE", "%s\nTime %s   Kills %d%s%s%s" % [data.meta.get("name", ""), t, player.kills, ("   Reward %d" % reward) if reward > 0 else "", "\n" + level.stealth.summary() if level.stealth.on else "", got])
	get_tree().paused = false
	player.brain.set("enabled", false)
	_report(true)


func _results(head: String, text: String) -> void:
	var b := _end_buttons(true)
	if Progress.on() and not from_editor:
		b.push_front([UpgradesUI.button_text(player.char_id), func() -> void:
			UpgradesUI.open(player.char_id).closed.connect(func() -> void: _results(head, text))])
	hud.end_screen(head, text, true, b)


## What the mission paid, and a line about it. Trying a level from the editor pays nothing.
func _bank() -> String:
	if not Progress.on() or from_editor:
		return ""
	var first := Game.params.has("procgen") or Campaign.best(str(Game.params.get("mission", "-"))).is_empty()
	if Game.params.get("story", false) == true:
		first = Game.params.has("procgen") or Story.get_flag("job_done_" + str(Game.params.get("job", ""))) != true
	elif not Game.params.has("mission") and not Game.params.has("procgen"):
		first = false                 # a level file opened by hand: nobody knows whether you've been here
	var n := Progress.pay(earned, data.meta, first)
	var up := Progress.add_xp(player.char_id, n)
	return "\n+%d experience%s" % [n, "   Level %d!" % Progress.level(player.char_id) if up > 0 else ""]


func _on_failed(reason: String) -> void:
	_failed_screen(reason)
	player.brain.set("enabled", false)
	_report(false)


func _failed_screen(reason: String) -> void:
	var b := _end_buttons(false)
	if Difficulty.on() and SettingsTable.offered("difficulty"):
		b.insert(b.size() - 1, ["Difficulty: %s" % Difficulty.title(), func() -> void:
			SettingsMenu.open("difficulty").closed.connect(_failed_screen.bind(reason))])
	hud.end_screen("MISSION FAILED", reason, false, b)


func _report(success: bool) -> void:
	if bool(Game.params.get("story", false)):
		Life.mission_finished({"success": success, "job": Game.params.get("job", ""), "mission": data.meta.get("id", level_path.get_file().get_basename()),
			"reward": int(data.meta.get("reward", 0))})


func _end_buttons(success: bool) -> Array:
	var b := []
	if from_editor:
		b.append(["Back to editor  [F5]", _back_to_editor])
	if success and Campaign.next(Game.params) != "":
		var to := Campaign.next(Game.params)
		b.append(["Next: %s" % Registry.mission(to).get("name", to), func() -> void: Campaign.play(to, Campaign.of(Game.params))])
	if not success and not checkpoint.is_empty():
		b.append(["Back to the checkpoint", _to_checkpoint])
	if not success or not bool(Game.params.get("story", false)):
		b.append(["Restart mission" if not success and not checkpoint.is_empty() else "Retry", _retry])
	var ret: String = Game.params.get("return_scene", "")
	if ret != "":
		b.append(["Continue", func() -> void: Game.goto(ret, {"returning": true})])
	b.append(["Main menu", Game.goto_menu])
	return b


## From the very beginning.
func _retry() -> void:
	var p := Game.params.duplicate()
	p.erase("checkpoint")
	Campaign.keep_checkpoint(p, {})
	Game.goto(scene_file_path, p)


func _to_checkpoint() -> void:
	var p := Game.params.duplicate()
	p["checkpoint"] = checkpoint
	Game.goto(scene_file_path, p)


func _back_to_editor() -> void:
	Game.goto(Registry.path("editor_scene", "res://game/scenes/level_editor.tscn"), {"level": level_path, "level_data": data, "returning": true})


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).physical_keycode == KEY_F5:
		if from_editor:
			_back_to_editor()
	elif ModalPanel.any_open():
		return
	elif e.is_action_pressed("pause") and not director.finished:
		var extra := []
		if from_editor:
			extra.append(["Back to editor", _back_to_editor])
		if not checkpoint.is_empty():
			extra.append(["Back to the checkpoint", _to_checkpoint])
		extra.append(["Map", _open_map])
		extra.append(["Quest log", InventoryUI.open.bind("quests")])
		PauseMenu.open_menu(extra, _retry)
	elif e.is_action_pressed("quest_log"):
		InventoryUI.open("quests")
	elif e.is_action_pressed("map"):
		_open_map()
	elif e.is_action_pressed("bearings"):
		way.ask()


func _open_map() -> void:
	MapPanel.open(way.seen, way, player)
