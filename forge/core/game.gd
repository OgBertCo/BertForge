extends Node
## Game: session state, settings, scene changes, input map, command-line test flags,
## time scale (debug speed x Reflex Time x hitstop), camera shake. (BERT-FORGE §2, §3.3, §13.3, §14)

signal colors_changed               # other ones in Palette: whoever has painted something paints it again
signal language_changed             # what's on Labels is right already; what was put together for one has to be put together again
signal settings_changed
signal scene_changing(path: String)

var settings_path := "user://settings.cfg"

## Every value from SettingsTable (§13.4), plus what other screens keep there.
var settings := {
	"player_name": "Player",
	"bot_difficulty": 1,         # 0 easy, 1 normal, 2 hard
}

var args := {}                   # --key=value after "--"
var speed := 1.0                 # debug slow-motion (F7 / F8)
var params := {}                 # handed to the next scene by goto()
var runner := ""                 # chosen playable character id
var char_state := {}             # character id -> isolated state (hp, meters, ...)  (§8.1)
var shake_amount := 0.0          # cameras read and decay this
var reflex_scale := 1.0          # what Reflex Time wants (1 = normal)

var _hitstop_until := 0
var _fps_label: Label
var menu_nav: MenuNav              # menus with a controller (§13.6)
var _save_in := -1.0              # a changed setting is written once the player lets go of it
var no_screen := DisplayServer.get_name() == "headless"      # run with --headless, as CI does: nothing is ever drawn
var is_tool := false              # a scene from forge/tools: it runs on the standard settings and keys


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# text and icons are drawn at whatever size the window is: hard pixels would drop rows out of letters
	get_tree().root.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_parse_args()
	for a in OS.get_cmdline_args():
		is_tool = is_tool or a.contains("forge/tools/")
	is_tool = is_tool or args.has("check-build")
	settings.merge(SettingsTable.defaults(), true)
	Keys.setup()
	if is_tool:
		settings_path = "user://settings_tools.cfg"      # the player's own file isn't read or written by tests
	else:
		load_settings()
	Lang.use(str(args.get("lang", Lang.source() if is_tool else str(settings.language))))
	if args.get("lang", "") == Lang.STRANGE and ResourceLoader.exists("res://forge/tools/lang_watch.gd"):
		load("res://forge/tools/lang_watch.gd").call("start", self)
	Palette.use(str(args.get("colors", settings.color_vision)))
	if args.has("see-as") and ResourceLoader.exists("res://forge/tools/see_as.gd"):
		load("res://forge/tools/see_as.gd").call("start", self, str(args["see-as"]))
	_open_saves()
	apply_settings()
	menu_nav = MenuNav.new()
	add_child(menu_nav)
	if args.has("time-scale"):
		speed = clampf(float(args["time-scale"]), 0.05, 4.0)
	if args.has("runner"):
		runner = str(args["runner"])
	if runner == "" and not Registry.character_order.is_empty():
		runner = Registry.character_order[0]
	_apply_time_scale()
	if args.has("level") and not params.has("level"):
		params["level"] = args.level
	if args.has("mode"):
		params["mode"] = args.mode
	if args.has("bots"):
		params["bots"] = int(args.bots)
	if args.has("autoshot"):
		_autoshot.call_deferred()
	if args.has("check-build"):                 # an exported game doesn't take a scene from the command line
		goto.call_deferred("res://forge/tools/build_check.tscn")


## Tests and screenshots play missions too, and leave the player's own checkpoint, experience and prompts alone: they start
## from nothing, in files of their own. A picture or test scene from another folder asks for that with --own-saves.
func _open_saves() -> void:
	var slots: GDScript = load("res://forge/core/save_slots.gd")       # not by name: this file loads before nearly everything
	if is_tool or args.has("autoshot") or args.has("own-saves"):
		slots.call("start_clean", "user://tools_saves/%d/" % OS.get_process_id())         # tests may run side by side
	slots.call("begin")


## Test harness (§14): --autoshot=<png> [--wait=s] [--view=tp] saves a screenshot and quits.
## --press=joy:12,joy:0 (codes as in Keys) presses those first, one after the other. Settings aren't saved then.
func _autoshot() -> void:
	for i in 3:                                  # the wait counts from the first picture, not from while it's loading
		await get_tree().process_frame
	await get_tree().create_timer(float(args.get("wait", 3.0)), true, false, true).timeout
	if args.get("view", "") == "tp":
		for p in get_tree().get_nodes_in_group("player"):
			if p.has_method("toggle_view") and p.get("camera_mode") == "fp":
				p.toggle_view()
		await get_tree().create_timer(1.0, true, false, true).timeout
	for code in str(args.get("press", "")).split(",", false):
		for down: bool in [true, false]:
			Input.parse_input_event(Keys.press_event(code, down))
			await get_tree().create_timer(0.1, true, false, true).timeout
	if args.has("press"):
		await get_tree().create_timer(0.5, true, false, true).timeout
	screenshot(str(args.autoshot))
	await get_tree().process_frame
	get_tree().quit()


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		var s := String(a)
		if not s.begins_with("--"):
			continue
		s = s.substr(2)
		var eq := s.find("=")
		if eq >= 0:
			args[s.substr(0, eq)] = s.substr(eq + 1)
		else:
			args[s] = true


func flag(what: String) -> bool:
	return args.has(what)


# ------------------------------------------------------------------ settings

func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(settings_path) != OK:
		return
	for id: String in settings:
		if not cf.has_section_key("settings", id):
			continue
		var v: Variant = cf.get_value("settings", id)
		var row := SettingsTable.row(id)
		if row.is_empty():
			if typeof(v) == typeof(settings[id]):
				settings[id] = v
		elif row.get("hidden", false) != true:
			settings[id] = SettingsTable.clean(row, v)
	if Difficulty.on() and settings.difficulty != Difficulty.OWN:         # what a level means can change with an update
		settings.merge(Difficulty.values(str(settings.difficulty)), true)
	Keys.load_from(cf)


## Only what the player changed is written, so a game's new defaults still reach them.
func save_settings() -> void:
	_save_in = -1.0
	if args.has("press"):
		return
	var cf := ConfigFile.new()
	for id: String in settings:
		var row := SettingsTable.row(id)
		if row.is_empty() or (row.get("hidden", false) != true and settings[id] != row.default):
			cf.set_value("settings", id, settings[id])
	Keys.save_to(cf)
	cf.save(settings_path)


## Changes one setting: it takes effect at once, and is saved a moment later.
func set_setting(id: String, value: Variant) -> void:
	var row := SettingsTable.row(id)
	settings[id] = SettingsTable.clean(row, value) if not row.is_empty() else value
	match str(row.get("page", "")):
		"sound": apply_audio()
		"display": Video.apply(id)
	if id == "difficulty" and Difficulty.on():
		settings.merge(Difficulty.values(str(settings.difficulty)), true)
	elif Difficulty.PARTS.has(id) and Difficulty.on():
		settings["difficulty"] = Difficulty.matching()
	if id == "language":
		Lang.use(str(settings.language))
		language_changed.emit()
	elif id == "color_vision":
		Palette.use(str(settings.color_vision))
		UiKit.forget()
		colors_changed.emit()
	elif id == "pad_deadzone":
		Keys.set_deadzone(float(settings.pad_deadzone))
	elif id == "blood" and settings.blood == false:
		Blood.clear()
	elif id == "hints" and settings.hints == true:
		(load("res://forge/missions/hints.gd") as GDScript).call("forget_all")      # not by name: this file loads before nearly everything
	elif id == "show_fps":
		_ensure_fps_label()
	touch_settings()
	settings_changed.emit()


## Has the settings file written soon (keys and settings alike).
func touch_settings() -> void:
	_save_in = 0.5


## Everything on the page back to how the game came.
func reset_settings(page: String) -> void:
	for id: String in SettingsTable.on_page(page):
		set_setting(id, SettingsTable.row(id).default)
	if page == "keys":
		Keys.restore_all()
		touch_settings()


## At the start: what isn't read from `settings` as it's needed.
func apply_settings() -> void:
	apply_audio()
	Video.start()
	Keys.set_deadzone(float(settings.pad_deadzone))
	_ensure_fps_label()


## Called again by Sfx once its buses are there.
func apply_audio() -> void:
	for bus: String in ["Master", "Music", "Effects", "Voice"]:
		var i := AudioServer.get_bus_index(bus)
		if i >= 0:
			var db := float(settings[{"Master": "master_db", "Music": "music_db", "Effects": "sfx_db", "Voice": "voice_db"}[bus]])
			AudioServer.set_bus_mute(i, db <= SettingsTable.SILENT)
			AudioServer.set_bus_volume_db(i, db + (Sfx.VOICE_LIFT if bus == "Voice" else 0.0))


# ------------------------------------------------------------------ scenes

## Changes scene, handing `p` to the next scene through Game.params. A big level gets a picture to load behind (LoadingView).
func goto(path: String, p := {}) -> void:
	params = p
	scene_changing.emit(path)
	reflex_scale = 1.0
	_hitstop_until = 0
	shake_amount = 0.0
	_apply_time_scale()
	AudioServer.playback_speed_scale = 1.0
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var view := LoadingView.over(p)
	if view:
		add_child(view)
		await get_tree().process_frame            # it has to be on the screen before everything stops
		await get_tree().process_frame
	get_tree().call_deferred("change_scene_to_file", path)


func goto_menu() -> void:
	goto("res://game/scenes/main_menu.tscn")


## Writable folder for user levels: res:// while running from the Godot editor, user:// in exports.
func levels_dir() -> String:
	if OS.has_feature("editor"):
		return "res://game/levels/custom"
	DirAccess.make_dir_recursive_absolute("user://levels")
	return "user://levels"


# ------------------------------------------------------------------ per-character state (§8.1)

func state_for(char_id: String) -> Dictionary:
	if not char_state.has(char_id):
		char_state[char_id] = {}
	return char_state[char_id]


# ------------------------------------------------------------------ time

## Engine.time_scale without the debug multiplier: what Reflex Time reasons about (§3.3).
func world_time_scale() -> float:
	return Engine.time_scale / maxf(speed, 0.01)


## Converts a (scaled) physics/process delta into real seconds.
func real_delta(delta: float) -> float:
	return delta / maxf(Engine.time_scale, 0.0001)


func set_reflex_scale(v: float) -> void:
	reflex_scale = clampf(v, 0.05, 1.0)
	_apply_time_scale()


## Freezes the world for `sec` real seconds at time scale 0.06 (§5).
## The world holds its breath for a moment. `who` did it: only what you do yourself stops your picture.
func hitstop(sec := 0.06, who: Node = null) -> void:
	if who and who.get("is_local") != true:
		return
	_hitstop_until = maxi(_hitstop_until, Time.get_ticks_msec() + int(sec * 1000.0))
	_apply_time_scale()


func in_hitstop() -> bool:
	return Time.get_ticks_msec() < _hitstop_until


func _apply_time_scale() -> void:
	var ts := speed * reflex_scale
	if in_hitstop():
		ts = minf(ts, 0.06 * speed)
	Engine.time_scale = maxf(ts, 0.01)


## Shakes the picture and the controller. `from`: whoever did it, or where it happened. What you do yourself you feel in full, anything
## else less the further away it is, and nothing beyond `reach` metres.
func shake(amount: float, from: Variant = null, reach := 25.0) -> void:
	if from is Vector3 or (from is Node3D and (from as Node3D).get("is_local") != true):
		var at: Vector3 = from if from is Vector3 else (from as Node3D).global_position
		amount *= clampf(1.0 - (Sfx.from_ears(at) - 3.0) / maxf(reach - 3.0, 0.1), 0.0, 1.0)
		if amount < 0.02:
			return
	Rumble.play(amount * 0.9, amount * 0.5, 0.1 + amount * 0.25)
	shake_amount = clampf(maxf(shake_amount, amount * float(settings.shake)), 0.0, 1.5)


## Meshes and materials kept in static caches are let go before the renderer shuts down.
func _exit_tree() -> void:
	if _save_in >= 0.0:
		save_settings()
	AmericanoCharacter.clear_cache()
	AmericanoProp.clear_cache()
	(load("res://forge/core/save_slots.gd") as GDScript).call("throw_away")


func _process(delta: float) -> void:
	var real := real_delta(delta)
	shake_amount = maxf(shake_amount - real * 2.2, 0.0)
	if _hitstop_until != 0 and not in_hitstop():
		_hitstop_until = 0
	_apply_time_scale()
	if _save_in >= 0.0:
		_save_in -= real
		if _save_in < 0.0:
			save_settings()
	if _fps_label and _fps_label.visible:
		_fps_label.text = "%d fps  x%.2f   BERT-FORGE %s" % [Engine.get_frames_per_second(), Engine.time_scale, ForgeVersion.VERSION]      # not translated


# ------------------------------------------------------------------ developer keys (§13.3)

func _input(e: InputEvent) -> void:
	Keys.notice(e)
	menu_nav.handle(e)


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	match (e as InputEventKey).physical_keycode:
		KEY_F7:
			speed = maxf(speed * 0.5, 0.1)
			_apply_time_scale()
		KEY_F8:
			speed = minf(speed * 2.0, 2.0)
			_apply_time_scale()
		KEY_F3:
			set_setting("show_fps", settings.show_fps != true)
		KEY_F12:
			screenshot()


func _ensure_fps_label() -> void:
	if _fps_label:
		_fps_label.visible = settings.show_fps == true
		return
	if settings.show_fps != true:
		return
	var cl := CanvasLayer.new()
	cl.layer = 120
	add_child(cl)
	_fps_label = Label.new()
	_fps_label.position = Vector2(8, 4)
	_fps_label.add_theme_color_override("font_color", Color(0.6, 1, 0.7))
	cl.add_child(_fps_label)


func screenshot(path := "") -> String:
	var img := get_viewport().get_texture().get_image()
	if path == "":
		DirAccess.make_dir_recursive_absolute("res://screenshots" if OS.has_feature("editor") else "user://screenshots")
		var base := "res://screenshots" if OS.has_feature("editor") else "user://screenshots"
		path = "%s/shot_%s.png" % [base, Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")]
	img.save_png(path)
	print("screenshot: ", path)
	return path


## Test harness: --at=x,y[,rot[,storey]] starts the player on that cell (rot 0-3 = N/E/S/W)
## instead of at the level's "S" marker. Returns `start` unchanged without the flag.
func start_at(start: Dictionary) -> Dictionary:
	if not args.has("at"):
		return start
	var p := str(args["at"]).split(",")
	if p.size() < 2:
		return start
	var out := start.duplicate()
	out["pos"] = LevelData.cell_center(int(p[0]), int(p[1]), int(p[3]) if p.size() > 3 else 0)
	out["rot"] = int(p[2]) if p.size() > 2 else 0
	return out
