extends Node
## Scripted checks for the settings and the key bindings (BERT-FORGE §13.4, §13.5): the tables, the file,
## what each setting does to a running game, real key and controller events, and the screen itself.
##   godot --path . res://forge/tools/settings_test.tscn [-- --only=tables|file|sound|display|play|screen]
## Everything goes to a file of its own: the player's settings are neither read nor written.

const ART := """
################
#..............#
#..............#
#..S...........#
#..............#
#..............#
#..............#
################
"""
var file := "user://settings_test.cfg"
var results := []
var scene: MissionScene


func _ready() -> void:
	check("tools run on a file of their own", Game.is_tool and Game.settings_path != "user://settings.cfg")
	check("and leave the player's saves alone", [Campaign.save_path, Progress.save_path, Hints.save_path].all(func(p: String) -> bool: return p.begins_with("user://tools_")))
	var only := str(Game.args.get("only", ""))
	file = "user://settings_test%s.cfg" % only        # parts can run side by side
	Game.settings_path = file
	if only == "" or only == "tables":
		_tables()
	if only == "" or only == "file":
		await _file()
	if only == "" or only == "sound":
		await _sound()
	if only == "" or only == "display":
		await _display()
	if only == "" or only == "play":
		await _play()
	if only == "" or only == "screen":
		await _screen()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	for r in results:
		print(("PASS  " if r[1] else "FAIL  ") + str(r[0]))
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("settings test: %d checks, %d failed" % [results.size(), fails])
	Game._save_in = -1.0
	get_tree().quit(1 if fails > 0 else 0)


func check(what: String, ok: bool) -> void:
	results.append([what, ok])


## A check that needs a picture or a window. CI has neither (--headless), so there it's left out.
func seen(what: String, ok: bool) -> void:
	if Game.no_screen:
		print("SKIP  ", what.get_slice(" (", 0))
	else:
		check(what, ok)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _fresh() -> void:
	for p: Array in SettingsTable.pages():
		Game.reset_settings(p[0])


## Presses something for `sec` seconds, as the hardware would. 0 = down and up in the same frame.
func _press(code: String, sec := 0.0) -> void:
	_send(code, true)
	if sec > 0.0:
		await _wait(sec)
	_send(code, false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame


func _send(code: String, down: bool) -> void:
	Input.parse_input_event(Keys.press_event(code, down))


# ------------------------------------------------------------------ tables

func _tables() -> void:
	var bad := []
	var pages := SettingsTable.pages().map(func(p: Array) -> String: return p[0])
	for id: String in SettingsTable.rows():
		var r := SettingsTable.row(id)
		if not r.get("page", "") in pages or str(r.get("name", "")) == "" or not r.get("kind", "") in ["toggle", "slider", "choice", "volume"]:
			bad.append(id)
		elif typeof(SettingsTable.clean(r, r.default)) != typeof(r.default) or SettingsTable.clean(r, r.default) != r.default:
			bad.append(id + " (default)")
		elif SettingsTable.text(r, r.default) == "" or not Game.settings.has(id):
			bad.append(id + " (text)")
	check("every setting has a page, a name, a kind and a default it can have %s" % [bad], bad.is_empty())
	bad = []
	var groups := (Keys.GROUPS + (Registry.settings_table.get("GROUPS", []) as Array)).map(func(g: Array) -> String: return g[0])
	for id: String in Keys.actions():
		var a: Dictionary = Keys.actions()[id]
		if str(a.get("name", "")) == "" or not a.get("group", "other") in groups or not InputMap.has_action(id):
			bad.append(id)
		for c: String in a["keys"]:
			var e := Keys.event_for(c)
			if e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton:
				e.set("pressed", true)
			if Keys.code_of(e) != c or Keys.code_label(c) == "" or not InputMap.action_has_event(id, Keys.event_for(c)):
				bad.append("%s %s" % [id, c])
			if not Keys.clashes(id, c).is_empty():
				bad.append("%s and %s share %s" % [id, Keys.clashes(id, c), c])
		if Keys.in_slot(id, 0) == "" and Keys.in_slot(id, 1) != "" or Keys.codes(id).size() > 3:
			bad.append(id + " (boxes)")
	check("every action has a name, keys that exist, and no two fight over one %s" % [bad], bad.is_empty())
	check("every button a character reads is an action", ActorInput.BUTTONS.all(func(b: String) -> bool: return Keys.actions().has(b)))
	bad = []
	for code: String in ["", "key:", "key:Nonsense", "mouse:0", "mouse:77", "mouse:x", "joy:-1", "joy:999", "jaxis:1", "jaxis:x+", "jaxis:99+", "banana", "banana:3"]:
		if Keys.event_for(code) != null:
			bad.append(code)
	check("codes that mean nothing are turned down %s" % [bad], bad.is_empty())
	# what a game adds, changes and leaves out
	var was := Registry.settings_table
	Registry.settings_table = {
		"SETTINGS": {"gore": {"page": "extra", "name": "Gore", "kind": "slider", "default": 0.5, "min": 0.0, "max": 1.0, "show": "%"}},
		"PAGES": [["extra", "Extra"]], "DEFAULTS": {"fov": 95.0, "crouch_mode": "toggle", "shake": 7.0}, "HIDDEN": ["bob"],
		"ACTIONS": {"lamp": {"name": "Lamp", "group": "move", "keys": [KEY_G, "joy:13"]}, "melee": {"keys": [KEY_X]}},
		"HIDDEN_ACTIONS": ["pair"]}
	SettingsTable.refresh()
	Keys.setup()
	check("a game can add a setting on a page of its own", SettingsTable.on_page("extra") == ["gore"] and SettingsTable.defaults().gore == 0.5)
	check("a game can start the engine's settings elsewhere", SettingsTable.row("fov").default == 95.0 and SettingsTable.row("crouch_mode").default == "toggle" and SettingsTable.row("shake").default == 1.0)
	check("a game can leave one out", not SettingsTable.on_page("game").has("bob") and SettingsTable.on_page("game").has("shake"))
	check("a game can add an action", InputMap.has_action("lamp") and Keys.label("lamp") == "G")
	check("a game can move the engine's keys", Keys.codes("melee") == ["key:X"] and Keys.actions().melee.name == "Quick melee")
	check("a game can drop an action", InputMap.action_get_events("pair").is_empty())
	InputMap.erase_action("lamp")
	Registry.settings_table = was
	SettingsTable.refresh()
	Keys.setup()
	check("text names the player's keys", Keys.fill("{key:jump}, {key:interact}, {key:move} and {key:nothing}") == "Space, E, WASD and {key:nothing}")
	check("dialogue can use them too", DialogueRunner.fill("{key:jump} {money}") == "Space %s" % Life.money)


# ------------------------------------------------------------------ the file

func _file() -> void:
	_fresh()
	Game.set_setting("fov", 100.0)
	Game.set_setting("aim_mode", "toggle")
	Game.set_setting("music_db", -20.0)
	Game.settings.player_name = "Tester"
	Keys.bind("jump", 0, "key:K")
	Keys.bind("fire", 1, "mouse:8")
	Keys.clear("reload", 0)
	check("a change isn't written while a slider is still moving", not FileAccess.file_exists(file))
	for i in 40:
		if Game._save_in < 0.0:
			break
		await _wait(0.05)
	check("it is written a moment later", FileAccess.file_exists(file))
	var text := FileAccess.get_file_as_string(file)
	check("only what the player changed is written", text.contains("jump=") and text.contains("fov=") and not text.contains("crouch=") and not text.contains("glow="))
	_fresh()
	check("a page can go back to standard", Game.settings.fov == 82.0 and Keys.codes("jump") == ["key:Space", "joy:0"])
	Game.load_settings()
	check("everything comes back from the file", Game.settings.fov == 100.0 and Game.settings.aim_mode == "toggle" and Game.settings.music_db == -20.0 and Game.settings.player_name == "Tester")
	check("so do the keys", Keys.codes("jump") == ["key:K", "joy:0"] and Keys.codes("fire") == ["mouse:1", "mouse:8", "jaxis:5+"] and Keys.codes("reload") == ["joy:2"])
	# a file from an older version, or one somebody edited
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string("[settings]\nfov=900.0\nblood=\"maybe\"\ncamera_mode=\"sideways\"\nmouse_sens=0.004\nmaster_db=-6.0\nlong_gone=3\nmax_fps=61\n[keys]\njump=[\"key:Nonsense\", \"key:F5\", \"key:Escape\", \"key:E\"]\npause=[\"key:P\"]\nmystery=[\"key:M\"]\nmelee=\"key:X\"\nsprint=[\"key:1\", \"key:2\", \"key:3\", \"joy:1\", \"joy:2\"]\n")
	f.close()
	_fresh()
	Game.load_settings()
	check("impossible values are put right", Game.settings.fov == 110.0 and Game.settings.blood == true and Game.settings.camera_mode == "toggle" and Game.settings.max_fps == 0)
	check("an older file's good values still count", is_equal_approx(Game.settings.mouse_sens, 0.004) and Game.settings.master_db == -6.0)
	check("keys nobody can use are dropped", Keys.codes("jump") == ["key:E"] and Keys.codes("melee") == Keys.actions().melee["keys"])
	check("no more keys than there are boxes", Keys.codes("sprint") == ["key:1", "key:2", "joy:1"])
	check("the menu keeps Esc, whatever the file says", Keys.codes("pause") == ["key:Escape", "key:P"])
	check("a standard key gives way to one the player chose", Keys.codes("interact") == ["joy:3"] and not Keys.codes("ability_1").has("key:1"))
	f = FileAccess.open(file, FileAccess.WRITE)
	f.store_string("[settings\nfov=]]]=\n\u0001")
	f.close()
	_fresh()
	Game.load_settings()
	check("a broken file is ignored", Game.settings.fov == 82.0 and Keys.codes("jump") == ["key:Space", "joy:0"])
	# giving keys away
	check("taking a key says who lost it", Keys.bind("jump", 0, "key:C") == ["crouch"] and Keys.codes("crouch") == ["key:Ctrl", "joy:1"])
	check("a key swaps boxes within an action", Keys.bind("move_left", 0, "key:Left").is_empty() and Keys.codes("move_left") == ["key:Left", "key:A", "jaxis:0-"])
	check("two actions can share a key if they never meet", Keys.bind("scoreboard", 0, "key:J").is_empty() and Keys.codes("quest_log").has("key:J"))
	check("Esc and the engine's keys can't be given away", Keys.bind("jump", 0, "key:Escape").is_empty() and not Keys.codes("jump").has("key:Escape") and Keys.refusal("key:F5") != "" and Keys.refusal("key:Escape") != "" and Keys.refusal("key:F6") == "")
	Keys.clear("pause", 0)
	check("the menu key can't be emptied", Keys.codes("pause").has("key:Escape"))
	check("a controller button stays in its own box", Keys.bind("jump", 0, "joy:5").is_empty() and not Keys.codes("jump").has("joy:5"))
	check("going back to standard takes the key back", Keys.restore("crouch") == ["jump"] and Keys.codes("crouch") == Keys.actions().crouch["keys"])
	_fresh()


# ------------------------------------------------------------------ sound

func _db(bus: String) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))


func _sound() -> void:
	_fresh()
	check("music starts at the volume in the settings", absf(_db("Music") - float(Game.settings.music_db)) < 0.01)
	for p: Array in [["master_db", "Master", 0.0], ["music_db", "Music", 0.0], ["sfx_db", "Effects", 0.0], ["voice_db", "Voice", Sfx.VOICE_LIFT]]:
		Game.set_setting(p[0], SettingsTable.from_percent(50.0))
		check("%s turns down its own bus" % p[1], absf(_db(p[1]) - (linear_to_db(0.5) + float(p[2]))) < 0.05 and SettingsTable.percent(Game.settings[p[0]]) == 50)
	Game.set_setting("music_db", SettingsTable.from_percent(0.0))
	check("0 % is silent", AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")))
	Game.set_setting("music_db", SettingsTable.from_percent(40.0))
	check("and it comes back", not AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")))
	check("effects and menu clicks play through Effects", AudioServer.get_bus_send(AudioServer.get_bus_index("World")) == &"Effects" and AudioServer.get_bus_send(AudioServer.get_bus_index("UI")) == &"Effects")
	Sfx.muffle(0.1)
	await _wait(1.6)
	check("a blast that muffles the world leaves the player's volume alone", absf(_db("Effects") - linear_to_db(0.5)) < 0.05 and absf(_db("World")) < 0.1)
	_fresh()


# ------------------------------------------------------------------ display

func _start(meta := {}) -> void:
	if scene:
		scene.queue_free()
		await get_tree().process_frame
	var d := LevelData.parse(ART)
	d.meta = {"name": "Settings room", "mode": "mission", "themes": ["facility"], "objectives": [{"type": "event", "event": "never", "text": "Press {key:jump}"}]}
	d.meta.merge(meta, true)
	Game.params = {"level_data": d, "runner": Registry.character_order[0]}
	scene = (load("res://game/scenes/mission.tscn") as PackedScene).instantiate()
	add_child(scene)
	await _wait(0.5)


func _env() -> Environment:
	return scene.level.env.environment


func _display() -> void:
	_fresh()
	await _start()
	var root := get_tree().root
	check("a level starts with the glow and contact shadows it asks for", _env().glow_enabled and _env().ssao_enabled)
	Game.set_setting("glow", false)
	Game.set_setting("ao", false)
	Game.set_setting("brightness", 1.4)
	check("glow, contact shadows and brightness change at once", not _env().glow_enabled and not _env().ssao_enabled and is_equal_approx(_env().adjustment_brightness, 1.4))
	await _start()
	check("and hold in the next level", not _env().glow_enabled and not _env().ssao_enabled and is_equal_approx(_env().adjustment_brightness, 1.4))
	Game.set_setting("glow", true)
	Game.set_setting("ao", true)
	check("switched back on, the level has them again", _env().glow_enabled and _env().ssao_enabled)
	await _start({"env": {"glow": false}})
	check("a level without glow doesn't get any", not _env().glow_enabled and _env().ssao_enabled)
	var ok := root.msaa_3d == Viewport.MSAA_4X
	for p: Array in [["off", 0, 0], ["fxaa", 0, 1], ["msaa2", 1, 0], ["msaa8", 3, 0], ["msaa4", 2, 0]]:
		Game.set_setting("aa", p[0])
		ok = ok and int(root.msaa_3d) == p[1] and int(root.screen_space_aa) == p[2]
	check("smooth edges", ok)
	Game.set_setting("render_scale", 0.6)
	check("render scale", is_equal_approx(root.scaling_3d_scale, 0.6) and root.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR)
	Game.set_setting("render_scale", 1.0)
	check("render scale at 100 % is the plain picture", is_equal_approx(root.scaling_3d_scale, 1.0) and root.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR)
	Game.set_setting("shadows", "low")
	var low := root.positional_shadow_atlas_size
	Game.set_setting("shadows", "high")
	check("shadows", low == 2048 and root.positional_shadow_atlas_size == int(ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/atlas_size")))
	var size_was := root.size
	Game.set_setting("window_size", "1280x720")
	Game.set_setting("window_mode", "borderless")
	seen("tests and screenshots keep the window they were started in", Video.window_locked() and root.size == size_was and root.mode == Window.MODE_WINDOWED)
	_fresh()


# ------------------------------------------------------------------ playing

func _play() -> void:
	_fresh()
	await _start()
	var p := scene.player
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	check("a key does what it says", await _jumps("key:Space"))
	Keys.bind("jump", 0, "key:K")
	check("the new key works at once", await _jumps("key:K"))
	check("and the old one no longer does", not await _jumps("key:Space"))
	check("the objective names the new key", _hud_text(scene.hud).contains("Press K"))
	Keys.bind("jump", 1, "mouse:4")
	check("a turn of the wheel can jump", await _jumps("mouse:4"))
	check("a controller button works", await _jumps("joy:0"))
	Keys.restore_all()
	# prompts follow the hands
	Keys.notice(Keys.event_for("joy:0"))
	var on_pad := Keys.prompt("interact", "Open")
	Keys.notice(Keys.event_for("key:E"))
	check("prompts follow what you play with", on_pad == "[Y] Open" and Keys.prompt("interact", "Open") == "[E] Open")
	check("the ability boxes show the keys", Keys.short("ability_1") == "1" and Keys.short("fire") == "LMB")
	# weapons on the wheel
	p.weapons.give("rifle")
	var before := p.weapons.right
	await _press("mouse:5")
	await _wait(0.5)
	check("the wheel changes weapon", p.weapons.right != before)
	while p.weapons.is_melee():
		await _press("mouse:4")
		await _wait(0.5)
	# hold, or press once
	_send("mouse:2", true)
	await _wait(0.15)
	var held := p.aiming
	_send("mouse:2", false)
	await _wait(0.1)
	check("aim while the button is down", held and not p.aiming)
	Game.set_setting("aim_mode", "toggle")
	await _press("mouse:2", 0.05)
	await _wait(0.1)
	held = p.aiming
	await _press("mouse:2", 0.05)
	await _wait(0.1)
	check("or press once to aim, once to stop", held and not p.aiming)
	Game.set_setting("crouch_mode", "toggle")
	await _press("key:Ctrl", 0.05)
	await _wait(0.4)
	held = p.crouch_amt > 0.9
	await _press("key:Space", 0.05)
	await _wait(0.5)
	check("press once to crouch, and a jump stands you up", held and p.crouch_amt < 0.1)
	_send("key:W", true)
	await _press("key:Shift", 0.05)
	await _wait(0.3)
	held = p.sprint_on()
	await _press("key:Ctrl", 0.05)
	var slid := p.sliding
	await _wait(1.6)
	check("a slide isn't left crouching", slid and p.crouch_amt < 0.1)
	_send("key:W", false)
	await _wait(0.5)
	Game.set_setting("sprint_mode", "hold")
	p.global_position = scene.level.spawn_points("S")[0].pos + Vector3.UP * 0.1
	_send("key:W", true)
	await _press("key:Shift", 0.15)
	await _wait(0.1)
	check("sprint keeps on after one press, or stops with the key", held and not p.sprint_on())
	_send("key:W", false)
	await _wait(0.3)
	# speeds
	var turn := await _turn(p)
	Game.set_setting("mouse_sens", 0.0044)
	seen("mouse speed", absf(await _turn(p) / turn - 2.0) < 0.05)
	Game.set_setting("mouse_sens", 0.0022)
	Game.set_setting("aim_mode", "hold")
	Game.set_setting("aim_sens", 0.5)
	_send("mouse:2", true)
	await _wait(0.3)
	seen("a speed of its own while aiming", absf(await _turn(p) / turn - 0.5) < 0.05)
	_send("mouse:2", false)
	await _wait(0.2)
	Game.set_setting("pad_deadzone", 0.5)
	var yaw := p.rotation.y
	_stick(2, 0.4)
	await _wait(0.2)
	var still := absf(angle_difference(p.rotation.y, yaw)) < 0.001
	Game.set_setting("pad_deadzone", 0.2)
	await _wait(0.2)
	_stick(2, 0.0)
	check("a stick inside its dead zone does nothing", still and absf(angle_difference(p.rotation.y, yaw)) > 0.01)
	# the view
	Game.set_setting("fov", 104.0)
	await _wait(0.4)
	check("field of view", absf(p.cam.fov - 104.0) < 1.0)
	Game.set_setting("camera_mode", "tp")
	await _wait(0.1)
	var tp := p.camera_mode == "tp" and p.tp_cam.camera.current
	Game.set_setting("camera_mode", "fp")
	await _wait(0.1)
	check("the camera changes in the middle of a mission", tp and p.camera_mode == "fp" and p.cam.current)
	Game.set_setting("shake", 0.0)
	Game.shake_amount = 0.0
	Game.shake(1.0)
	check("no screen shake if you don't want any", Game.shake_amount == 0.0)
	Game.set_setting("reflex", false)
	var off := not p.reflex_enabled
	Game.set_setting("reflex", true)
	p.reflex_ts = 0.4
	p._show_reflex()
	Game.set_setting("reflex", false)
	check("Reflex Time off, even in the middle of it", off and is_equal_approx(Engine.time_scale, 1.0) and AudioServer.playback_speed_scale == 1.0)
	Game.set_setting("hud_scale", 1.4)
	Game.set_setting("text_scale", 1.5)
	await _wait(0.1)
	var r := scene.hud.root
	var full := r.get_viewport_rect().size
	check("a bigger HUD still fits the screen", (r.size * 1.4 - full).length() < 3.0 and scene.hud._subtitle.get_theme_font_size("font_size") == 30)
	# the menu key, on both
	_fresh()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _press("joy:6")
	var open := ModalPanel.any_open() and get_tree().paused
	await _press("joy:6")
	check("a controller opens and closes the menu", open and not ModalPanel.any_open() and not get_tree().paused)
	await _press("key:J")
	open = ModalPanel.any_open()
	await _press("key:Escape")
	check("the quest log opens on its key, Esc closes it", open and not ModalPanel.any_open())
	Keys.bind("quest_log", 0, "key:L")
	await _press("key:J")
	open = ModalPanel.any_open()
	await _press("key:L")
	check("and on its new one", not open and ModalPanel.any_open())
	await _press("key:Escape")
	Keys.restore_all()
	Keys.using_pad = false


func _jumps(code: String) -> bool:
	var p := scene.player
	for i in 60:
		if p.is_on_floor():
			break
		await _wait(0.05)
	await _wait(0.1)
	await _press(code)
	await _wait(0.1)
	var up := p.velocity.y > 0.5 or not p.is_on_floor()
	await _wait(0.6)
	return up


## How far a push of the mouse turns the player.
func _turn(p: ForgePlayer) -> float:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await get_tree().physics_frame
	var from := p.rotation.y
	for i in 5:
		var e := InputEventMouseMotion.new()
		e.relative = Vector2(40, 0)
		Input.parse_input_event(e)
		await get_tree().process_frame
	await _wait(0.1)
	return absf(angle_difference(from, p.rotation.y))


func _stick(axis: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis as JoyAxis
	e.axis_value = v
	Input.parse_input_event(e)


func _hud_text(n: Node) -> String:
	var out := ""
	if n is Label:
		out += (n as Label).text + "\n"
	for c in n.get_children():
		out += _hud_text(c)
	return out


# ------------------------------------------------------------------ the screen

func _screen() -> void:
	_fresh()
	var m := SettingsMenu.new()
	add_child(m)
	await get_tree().process_frame
	var v := m.view
	var bad := []
	for p: Array in SettingsTable.pages():
		if not v._tabs.get_children().any(func(b: Button) -> bool: return b.get_meta("page") == p[0]):
			continue
		v.open(p[0])
		await get_tree().process_frame
		await get_tree().process_frame
		if p[0] != "keys" and v.controls.keys() != SettingsTable.on_page(p[0]):
			bad.append(p[0])
		var inner := v._scroll.get_child(0) as Control
		if inner.size.x > v._scroll.size.x + 0.5 or m.panel.size.y > 880.0:
			bad.append("%s doesn't fit: %s in %s" % [p[0], inner.size, v._scroll.size])
	check("every page opens and fits %s" % [bad], bad.is_empty())
	v.open("game")
	(v.controls.fov as HSlider).value = 90.0
	(v.controls.blood as CheckBox).button_pressed = false
	var cam := v.controls.camera_mode as OptionButton
	cam.select(1)
	cam.item_selected.emit(1)
	check("the controls set the settings", Game.settings.fov == 90.0 and Game.settings.blood == false and Game.settings.camera_mode == "tp")
	v._reset_page()
	check("\"Reset page\" puts them back, on screen too", Game.settings.fov == 82.0 and Game.settings.blood == true and (v.controls.fov as HSlider).value == 82.0)
	v.open("sound")
	(v.controls.sfx_db as HSlider).value = 25.0
	check("a volume is a percentage on screen", SettingsTable.percent(Game.settings.sfx_db) == 25 and absf(_db("Effects") - linear_to_db(0.25)) < 0.05)
	v.open("keys")
	await get_tree().process_frame
	var k := v._scroll.get_child(0) as KeysView
	var offered := Keys.actions().keys().filter(func(id: String) -> bool: return not Keys.actions()[id].get("hidden", false))
	check("a row for every action this game has", k._boxes.size() == offered.size() and k._boxes.has_all(offered))
	await _ask(k, "jump", 0, ["key:K"])
	check("press a key into a box", Keys.codes("jump")[0] == "key:K" and (k._boxes.jump[0] as Button).text == "K")
	await _ask(k, "jump", 0, ["key:Escape"])
	check("Esc leaves it as it was, and the menu open", Keys.codes("jump")[0] == "key:K" and k.waiting == "" and is_instance_valid(m) and not m._closed)
	await _ask(k, "jump", 1, ["mouse:1"])
	check("the mouse works too, and says what it took", Keys.in_slot("jump", 1) == "mouse:1" and not Keys.codes("fire").has("mouse:1") and v._hint.text.contains("\"Fire\" lost it and has no key"))
	await _ask(k, "melee", 0, ["key:F5"])
	var refused := k.waiting == "melee"
	await _ask(k, "", 0, ["key:X"])
	check("one of the engine's keys is turned down, and it waits for another", refused and Keys.in_slot("melee", 0) == "key:X")
	await _ask(k, "ability_5", Keys.PAD_SLOT, ["key:Z"])
	refused = k.waiting == "ability_5" and not Keys.codes("ability_5").has("key:Z")
	await _ask(k, "", 0, ["jaxis:4+"])
	check("the controller column only takes a controller", refused and Keys.in_slot("ability_5", Keys.PAD_SLOT) == "jaxis:4+" and Keys.in_slot("aim", Keys.PAD_SLOT) == "")
	k.empty("jump", 0)
	check("a box can be emptied", Keys.codes("jump") == ["mouse:1", "joy:0"])
	k.restore("fire")
	check("one action can have its standard keys back", Keys.codes("fire") == Keys.actions().fire["keys"] and Keys.codes("jump") == ["joy:0"])
	v._reset_page()
	check("or all of them", Keys.actions().keys().all(func(id: String) -> bool: return not Keys.is_changed(id)))
	await _press("key:Escape")
	await get_tree().process_frame
	check("Esc closes the settings", not is_instance_valid(m) or m._closed)
	check("and nothing is left open", not ModalPanel.any_open())
	_fresh()


func _ask(k: KeysView, id: String, slot: int, codes: Array) -> void:
	if id != "":
		k.ask(id, slot)
	await get_tree().process_frame
	await get_tree().process_frame
	for c: String in codes:
		await _press(c)
