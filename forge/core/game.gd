extends Node
## Game: session state, settings, scene changes, input map, command-line test flags,
## time scale (debug speed x Reflex Time x hitstop), camera shake. (BERT-FORGE §2, §3.3, §13.3, §14)

signal settings_changed
signal scene_changing(path: String)

const SETTINGS_PATH := "user://settings.cfg"

var settings := {
	"camera_mode": "toggle",     # fp | tp | toggle   (§12.1)
	"mouse_sens": 0.0022,
	"invert_y": false,
	"fov": 82.0,
	"master_db": 0.0,
	"music_db": -8.0,
	"sfx_db": 0.0,
	"reflex": true,              # Reflex Time in single-player missions
	"blood": true,               # splats, pools and spray (§6.9); a game can leave it out: BLOOD in the manifest
	"show_fps": false,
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

const INPUTS := {
	"move_forward": [KEY_W, KEY_UP, "jaxis:1-"],
	"move_back": [KEY_S, KEY_DOWN, "jaxis:1+"],
	"move_left": [KEY_A, KEY_LEFT, "jaxis:0-"],
	"move_right": [KEY_D, KEY_RIGHT, "jaxis:0+"],
	"jump": [KEY_SPACE, "joy:0"],
	"crouch": [KEY_CTRL, KEY_C, "joy:1"],
	"sprint": [KEY_SHIFT, "joy:7"],
	"fire": ["mouse:1", "jaxis:5+"],
	"aim": ["mouse:2", "jaxis:4+"],
	"reload": [KEY_R, "joy:2"],
	"interact": [KEY_E, "joy:3"],
	"pair": [KEY_Q],
	"melee": [KEY_F, "joy:8"],
	"toggle_view": [KEY_V],
	"swap_shoulder": [KEY_B],
	"weapon_next": ["joy:10"],          # the mouse wheel is read directly by LocalBrain
	"weapon_prev": ["joy:9"],
	"ability_1": [KEY_1],
	"ability_2": [KEY_2],
	"ability_3": [KEY_3],
	"ability_4": [KEY_4],
	"ability_5": [KEY_5],
	"pause": [KEY_ESCAPE, "joy:6"],
	"scoreboard": [KEY_TAB],
	"quest_log": [KEY_J],
	"inventory": [KEY_I],
	"look_left": ["jaxis:2-"],
	"look_right": ["jaxis:2+"],
	"look_up": ["jaxis:3-"],
	"look_down": ["jaxis:3+"],
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# text and icons are drawn at whatever size the window is: hard pixels would drop rows out of letters
	get_tree().root.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_setup_inputs()
	_parse_args()
	load_settings()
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


## Test harness (§14): --autoshot=<png> [--wait=s] [--view=tp] saves a screenshot and quits.
func _autoshot() -> void:
	await get_tree().create_timer(float(args.get("wait", 3.0)), true, false, true).timeout
	if args.get("view", "") == "tp":
		for p in get_tree().get_nodes_in_group("player"):
			if p.has_method("toggle_view") and p.get("camera_mode") == "fp":
				p.toggle_view()
		await get_tree().create_timer(1.0, true, false, true).timeout
	screenshot(str(args.autoshot))
	await get_tree().process_frame
	get_tree().quit()


# ------------------------------------------------------------------ input map

func _setup_inputs() -> void:
	for action: String in INPUTS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.25)
		for b in INPUTS[action]:
			var ev: InputEvent = null
			if b is int:
				var k := InputEventKey.new()
				k.physical_keycode = b
				ev = k
			elif String(b).begins_with("mouse:"):
				var m := InputEventMouseButton.new()
				m.button_index = int(String(b).substr(6)) as MouseButton
				ev = m
			elif String(b).begins_with("joy:"):
				var j := InputEventJoypadButton.new()
				j.button_index = int(String(b).substr(4)) as JoyButton
				ev = j
			elif String(b).begins_with("jaxis:"):
				var s := String(b).substr(6)
				var a := InputEventJoypadMotion.new()
				a.axis = int(s.substr(0, s.length() - 1)) as JoyAxis
				a.axis_value = -1.0 if s.ends_with("-") else 1.0
				ev = a
			if ev != null:
				InputMap.action_add_event(action, ev)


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


func flag(name: String) -> bool:
	return args.has(name)


# ------------------------------------------------------------------ settings

func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		for k in settings:
			settings[k] = cf.get_value("settings", k, settings[k])
	apply_audio()


func save_settings() -> void:
	var cf := ConfigFile.new()
	for k in settings:
		cf.set_value("settings", k, settings[k])
	cf.save(SETTINGS_PATH)
	apply_audio()
	settings_changed.emit()


func apply_audio() -> void:
	var m := AudioServer.get_bus_index("Master")
	if m >= 0:
		AudioServer.set_bus_volume_db(m, float(settings.master_db))
	var mu := AudioServer.get_bus_index("Music")
	if mu >= 0:
		AudioServer.set_bus_volume_db(mu, float(settings.music_db))


# ------------------------------------------------------------------ scenes

## Changes scene, handing `p` to the next scene through Game.params.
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
func hitstop(sec := 0.06) -> void:
	_hitstop_until = maxi(_hitstop_until, Time.get_ticks_msec() + int(sec * 1000.0))
	_apply_time_scale()


func in_hitstop() -> bool:
	return Time.get_ticks_msec() < _hitstop_until


func _apply_time_scale() -> void:
	var ts := speed * reflex_scale
	if in_hitstop():
		ts = minf(ts, 0.06 * speed)
	Engine.time_scale = maxf(ts, 0.01)


func shake(amount: float) -> void:
	shake_amount = clampf(maxf(shake_amount, amount), 0.0, 1.5)


## Meshes and materials kept in static caches are let go before the renderer shuts down.
func _exit_tree() -> void:
	AmericanoCharacter.clear_cache()
	AmericanoProp.clear_cache()


func _process(delta: float) -> void:
	var real := real_delta(delta)
	shake_amount = maxf(shake_amount - real * 2.2, 0.0)
	if _hitstop_until != 0 and not in_hitstop():
		_hitstop_until = 0
	_apply_time_scale()
	if _fps_label:
		_fps_label.visible = bool(settings.show_fps)
		_fps_label.text = "%d fps  x%.2f" % [Engine.get_frames_per_second(), Engine.time_scale]


# ------------------------------------------------------------------ developer keys (§13.3)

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
			settings.show_fps = not bool(settings.show_fps)
			_ensure_fps_label()
		KEY_F12:
			screenshot()


func _ensure_fps_label() -> void:
	if _fps_label:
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
