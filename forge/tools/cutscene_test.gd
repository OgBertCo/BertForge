extends Node3D
## Scripted checks for cutscenes (BERT-FORGE §15.1): every scene in the game and its levels is sound,
## then a small level runs the player through starting, walking, talking, skipping, choices and
## getting control back, in third person (hub) and first person (missions).
##   godot --path . res://forge/tools/cutscene_test.tscn [-- --only=play | cameras]
## Prints PASS / FAIL per check and exits 1 if any failed. Uses its own save file.

const TEST_SAVE := "user://cutscene_test_save.json"

var results := []
var level: GridLevel
var hud: HUD


func _ready() -> void:
	Story.save_path = TEST_SAVE
	Story.new_game()
	var only := str(Game.args.get("only", ""))
	if only in ["", "play"]:
		_audit()
		_checker()
		await _opening()
		for first_person in [false, true]:
			await _with_player(first_person)
	if only in ["", "cameras"]:
		await _cameras()
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	for r in results:
		print(("PASS  " if r[1] else "FAIL  ") + str(r[0]))
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("cutscene test: %d checks, %d failed" % [results.size(), fails])
	if not Game.args.has("autoshot"):
		get_tree().quit(1 if fails > 0 else 0)


func check(name: String, ok: bool) -> void:
	results.append([name, ok])


## A check that needs a picture or a window. CI has neither (--headless), so there it's left out.
func seen(name: String, ok: bool) -> void:
	if Game.no_screen:
		print("SKIP  ", name.get_slice(" (", 0))
	else:
		check(name, ok)


func secs(t: float) -> void:
	await get_tree().create_timer(t, false, true).timeout


## Waits for the running scene to end; false if it's still going after `limit` seconds.
func over(limit: float) -> bool:
	var t := 0.0
	while Cutscene.active() and t < limit:
		await get_tree().process_frame
		t += get_process_delta_time()
	await get_tree().physics_frame
	return not Cutscene.active()


# ================================================================== data

func _audit() -> void:
	var bad := []
	for id: String in Registry.cutscenes:
		var def := Registry.cutscene(id)
		var path := str(def.get("level", Registry.path("hub_level", "")))
		for p in Cutscene.problems(def, LevelData.load_file(path)):
			bad.append("%s: %s" % [id, p])
	var dir := DirAccess.open("res://game/levels")
	for f in dir.get_files() if dir else PackedStringArray():
		if not f.ends_with(".txt"):
			continue
		var d := LevelData.load_file("res://game/levels/" + f)
		for id: String in d.meta.get("cutscenes", {}):
			for p in Cutscene.problems(Cutscene.find(id, d), d):
				bad.append("%s in %s: %s" % [id, f, p])
	var first: String = Registry.manifest.get_script_constant_map().get("START_CUTSCENE", "") if Registry.manifest else ""
	if first != "" and Registry.cutscene(first).is_empty():
		bad.append("manifest START_CUTSCENE '%s' is missing" % first)
	for b in bad:
		print("   data: ", b)
	check("every cutscene's steps, marks and actors resolve (%d problems)" % bad.size(), bad.is_empty())


func _checker() -> void:
	var d := _level_data()
	var bad := Cutscene.problems({"steps": [["cut", "nowhere"], ["say", "player"], ["walk", "ghost", "spot"], ["fly"], ["pose", "player", "nope"], ["mood", "player", "hangry"], ["say", "player", "Hi.", {"mood": "peckish"}], ["wait", 1]]}, d)
	check("the data checker names each mistake (%d of 7)" % bad.size(), bad.size() == 7)
	check("and passes a sound scene", Cutscene.problems({"steps": [["cut", "cam"], ["walk", "pal", "spot"], ["say", "pal", "Hi."]]}, d).is_empty())


func _level_data() -> LevelData:
	var d := LevelData.blank(14, 12, 1)
	for y in range(1, 11):
		for x in range(1, 13):
			d.set_ch(x, y, 0, ",")
	d.set_ch(2, 5, 0, "S")
	d.set_ch(6, 3, 0, "N")
	d.set_opts(6, 3, 0, {"npc": Registry.npcs.keys()[0], "tag": "pal"})
	d.meta["marks"] = [
		{"name": "spot", "kind": "actor", "pos": [15.0, 0.0, 16.0], "yaw": 90.0},
		{"name": "cam", "kind": "camera", "pos": [12.0, 3.0, 26.0], "yaw": 0.0, "pitch": -8.0, "fov": 40.0}]
	d.meta["cutscenes"] = {
		"arrive": {"on": {"event": "test_enter", "where": "here"}, "steps": [["cut", "cam"], ["wait", 0.1]]},
		"picky": {"on": {"event": "test_enter"}, "if": {"flag": "never_set"}, "steps": [["wait", 5]]},
	}
	return d


# ================================================================== playing

## What the screen shows while a scene opens a level. The level is built the moment a real scene change
## would build it: after the frame's _process, just before the frame is drawn.
func _opening() -> void:
	var c := await _open_level([["fade", "out", 0.0], ["cut", "cam"], ["fade", "in", 1.0, {"wait": false}], ["wait", 1.2]])
	var first := await _light()
	var second := await _light()
	seen("opening a level: black from the first frame (%.3f, %.3f)" % [first, second], first < 0.01 and second < 0.04)
	c._process(2.0)
	check("a two-second hitch doesn't swallow the fade in (%.2f)" % c.overlay.fade_a, c.overlay.fade_a > 0.8)
	await secs(1.0)
	var lit := await _light()
	seen("then the picture comes up (%.2f)" % lit, lit > 0.15)
	await over(3.0)
	# the place has been seen now, so a scene cuts straight in
	c = Cutscene.play_data({"key": "o2", "steps": [["wait", 0.1], ["fade", "out", 0.15], ["wait", 0.0], ["fade", "in", 0.4]]})
	seen("a scene in the middle of play doesn't flash black", await _light() > 0.15)
	var most := 0.0
	while Cutscene.active() and not c._over:
		most = maxf(most, c.overlay.fade_a)
		await get_tree().process_frame
	check("a timed fade out gets all the way to black (%.2f)" % most, most > 0.99)
	level.queue_free()
	await secs(0.1)
	c = await _open_level([["cut", "cam"], ["wait", 0.3]])
	first = await _light()
	second = await _light()
	seen("without a fade, the first picture is the first shot (%.2f, %.2f)" % [first, second], first < 0.01 and second > 0.15
		and get_viewport().get_camera_3d() == c.camera and c.camera.global_position.distance_to(Vector3(12, 3, 26)) < 0.3)
	await over(3.0)
	level.queue_free()
	await secs(0.1)


func _open_level(steps: Array) -> Cutscene:
	await get_tree().create_timer(0.0).timeout         # timers and scene changes both come after _process
	level = GridLevel.create(_level_data())
	add_child(level)
	return Cutscene.play_data({"key": "o1", "steps": steps})


## How bright the next drawn frame is, 0 to 1.
func _light() -> float:
	if Game.no_screen:
		await get_tree().process_frame
		return 0.0
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.resize(32, 18, Image.INTERPOLATE_BILINEAR)
	var sum := 0.0
	for y in 18:
		for x in 32:
			sum += img.get_pixel(x, y).get_luminance()
	return sum / 576.0


## Films every scene in the game, sped up, and fails any whose camera goes through a wall.
func _cameras() -> void:
	Game.speed = 5.0
	for id: String in Registry.cutscenes:
		var def := Registry.cutscene(id)
		var d := LevelData.load_file(str(def.get("level", Registry.path("hub_level", ""))))
		if d == null or str(def.steps).contains("\"goto\"") or str(def.steps).contains("\"mission\""):
			continue
		level = GridLevel.create(d)
		add_child(level)
		var start: Dictionary = level.spawn_points("S")[0]
		var player := ExplorePlayer.new()
		player.setup(str(def.get("runner", Registry.character_order[0])))
		player.position = (start.pos as Vector3) + Vector3.UP * 0.1
		add_child(player)
		for i in 4:
			await get_tree().physics_frame
		var c := Cutscene.play(id, {"here": true, "replay": true})
		await get_tree().process_frame
		await get_tree().process_frame
		var through := ""
		var at := c.camera.global_position
		var cam_t := 0.0
		var limit := 150.0
		while is_instance_valid(c) and not c._over and limit > 0.0:
			var now := c.camera.global_position
			if c._cam_t >= cam_t and now.distance_to(at) > 0.001 and through == "":        # a cut starts the clock again
				var hit := Combat.ray(get_world_3d().direct_space_state, at, now, [], Layers.WORLD)
				if not hit.is_empty():
					through = ", at %.1f s near %s" % [c.clock, now.snappedf(0.1)]
			cam_t = c._cam_t
			at = now
			limit -= get_process_delta_time()
			await get_tree().process_frame
		check("%s: plays to the end and no camera goes through a wall%s" % [id, through], through == "" and limit > 0.0)
		while Cutscene.active():
			await get_tree().process_frame
		player.queue_free()
		level.queue_free()
		await get_tree().process_frame
	Game.speed = 1.0


func _with_player(first_person: bool) -> void:
	var who := "first person: " if first_person else "hub: "
	Story.new_game()
	level = GridLevel.create(_level_data())
	add_child(level)
	var player: Node3D
	if first_person:
		var fp := ForgePlayer.new()
		fp.setup(Registry.character_order[0], LocalBrain.new(), true)
		player = fp
	else:
		var tp := ExplorePlayer.new()
		tp.setup(Registry.character_order[0])
		player = tp
	player.position = Vector3(7.5, 0.1, 16.5)
	add_child(player)
	hud = HUD.new()
	add_child(hud)
	hud.set_mode("mission" if first_person else "hub")
	if first_person:
		hud.bind(player)
	var foe := Enemy.create(Registry.enemies.keys()[0], {"tag": "foe"})
	foe.position = Vector3(33, 0.05, 30)
	level.entities.add_child(foe)
	await secs(0.4)
	var own_cam := get_viewport().get_camera_3d()

	# --- a whole scene, played out
	var c := Cutscene.play_data({"key": "t1", "steps": [
		["cut", "cam"],
		["walk", "player", "spot", {"speed": 6.0}],
		["say", "player", "One line.", {"time": 0.3}],
		["pose", "player", "wave"],
		["cut", {"on": "player", "size": "close"}],
		["do", [["flag", "t1_ran", true]]],
		["wait", 0.2],
	]})
	await secs(0.3)
	check(who + "the scene's camera takes over", get_viewport().get_camera_3d() == c.camera)
	check(who + "it films from the camera mark", c.camera.global_position.distance_to(Vector3(12, 3, 26)) < 0.3 and absf(c.camera.fov - 40.0) < 0.5)
	check(who + "the HUD hides and enemies hold still", not hud.visible and foe.frozen)
	if first_person:
		var hp: float = player.hp
		player.take_damage({"damage": 50.0, "amount": 50.0})
		check(who + "nothing hurts the player meanwhile", is_equal_approx(player.hp, hp))
	check(who + "the scene ends by itself", await over(12.0))
	check(who + "the player walked to the mark", Vector2(player.position.x, player.position.z).distance_to(Vector2(15, 16)) < 0.6)
	check(who + "story steps ran", Story.get_flag("t1_ran") == true and Story.get_flag("seen:t1") == true)
	check(who + "camera, HUD and enemies are handed back", get_viewport().get_camera_3d() == own_cam and hud.visible and not foe.frozen)
	var before := player.position
	Input.action_press("move_forward")
	await secs(0.5)
	Input.action_release("move_forward")
	check(who + "the player can move again", player.position.distance_to(before) > 0.5)

	# --- a scene set after the fight, and no name tags floating over it
	var pal := get_tree().get_first_node_in_group("npc") as ForgeNPC
	Cutscene.play_data({"key": "aftermath", "enemies": false, "steps": [["wait", 0.5]]})
	await secs(0.25)
	check(who + "a scene can hide the enemies, and name tags hide", not foe.visible and pal != null and not pal._name_tag.visible)
	await over(3.0)
	await secs(0.1)
	check(who + "enemies and name tags come back", foe.visible and pal != null and pal._name_tag.visible)

	# --- skipping: what's left happens at once
	Cutscene.play_data({"key": "t2", "steps": [
		["cut", "cam"], ["wait", 60], ["say", "player", "Never read."],
		["walk", "player", "cell:3,5"], ["spawn", "guest", {"character": Registry.character_order[0], "at": "spot"}], ["wait", 60],
		["do", [["flag", "t2_ran", true]]],
	]})
	await secs(0.3)
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	Input.parse_input_event(esc)
	check(who + "Esc skips a two-minute scene", await over(2.0))
	await secs(0.2)
	check(who + "skipped steps still count", Story.get_flag("t2_ran") == true)
	check(who + "a skipped walk still arrives", Vector2(player.position.x, player.position.z).distance_to(Vector2(10.5, 16.5)) < 0.8)
	check(who + "people brought on for the scene leave", find_child("Actor_guest", true, false) == null)

	# --- starting by itself
	Story.emit_event("test_enter", {"where": "elsewhere"})
	check(who + "an event with other data starts nothing", not Cutscene.active())
	Story.emit_event("test_enter", {"where": "here"})
	check(who + "the level's own scene starts on its event, one whose \"if\" fails doesn't", Cutscene.active() and Cutscene.current.id == "arrive")
	await over(3.0)
	Story.emit_event("test_enter", {"where": "here"})
	check(who + "and only once in a save", not Cutscene.active())
	await over(3.0)

	# --- replays leave the save alone, and a second scene waits its turn
	Cutscene.play_data({"key": "t3", "steps": [["do", [["flag", "t3_ran", true]]], ["wait", 0.1]]}, {"replay": true})
	Cutscene.play("arrive", {"replay": true})
	await secs(0.05)
	check(who + "a second scene waits for the first", Cutscene.current != null and Cutscene.current.id == "t3")
	await secs(0.15)
	check(who + "then plays", Cutscene.current != null and Cutscene.current.id == "arrive")
	await over(3.0)
	check(who + "a replay changes nothing in the story", Story.get_flag("t3_ran") != true and Story.get_flag("seen:t3") != true)

	# --- triggers and dialogue
	Story.set_flag("seen:arrive", false)
	var tz := TriggerZone.new()
	tz.cutscene = "arrive"
	tz.position = player.position
	level.entities.add_child(tz)
	tz._on_enter(player)
	check(who + "a trigger volume can start one", Cutscene.active())
	await over(3.0)
	Story.set_flag("seen:arrive", false)
	DialogueRunner.run([["cutscene", "arrive"]])
	await get_tree().process_frame
	check(who + "so can a dialogue action", Cutscene.active())
	await over(3.0)

	for n in [player, hud, level]:
		n.queue_free()
	await secs(0.2)
