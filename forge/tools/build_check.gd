extends Node
## Is everything in the exported game? (docs/SHIPPING.md §3.) Any build runs this with
##   <the game> --headless -- --check-build
## Files that weren't packed are the usual fault of an export: it looks for every table, script, model,
## level and icon the tables name, then starts the menu, a mission, the hub and an arena for a moment.
## Any error in the log counts. Exits with 0 when all is well.

const SECONDS := 2.5               # in each scene
const SAVE := "user://build_check.json"

var results := []
var log_ := Errors.new()


## Errors the engine reports while we run, from any thread.
class Errors extends Logger:
	var found: Array[String] = []
	var _lock := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _notify: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_WARNING:
			return
		_lock.lock()
		found.append("%s (%s:%d)" % [rationale if rationale != "" else code, file, line])
		_lock.unlock()


func _ready() -> void:
	OS.add_logger(log_)
	Story.save_path = SAVE              # never the player's own
	Campaign.save_path = SAVE
	Progress.save_path = SAVE + ".xp"
	Campaign.read_again()
	_tables()
	_files()
	await _scenes()
	check("no errors in the log %s" % [log_.found.slice(0, 5)], log_.found.is_empty())
	OS.remove_logger(log_)
	if FileAccess.file_exists(SAVE):
		SafeFile.remove(SAVE)
	for r in results:
		print(("PASS  " if r[1] else "FAIL  ") + str(r[0]))
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("build check: %d checks, %d failed (%s, on BERT-FORGE %s, %s)" % [results.size(), fails, ProjectSettings.get_setting("application/config/name"),
		ForgeVersion.VERSION, "exported" if OS.has_feature("template") else "not exported"])
	get_tree().quit(1 if fails > 0 else 0)


func check(name: String, ok: bool) -> void:
	results.append([name, ok])


func _tables() -> void:
	check("the manifest is there", Registry.manifest != null)
	var bad := []
	for id: String in Registry._defs:
		if not ResourceLoader.exists(Registry._defs[id]) or Registry._consts(Registry._defs, id).is_empty():
			bad.append(id)
	bad.erase("settings")              # may be empty: that's a game without settings of its own
	check("every table can be read %s" % [bad], bad.is_empty() and not Registry._defs.is_empty())
	var before := Registry.weapons.size()
	Registry.refresh()
	check("and is still there after reading them again", Registry.weapons.size() == before)
	bad = []
	for id: String in Registry.paths:
		var p: String = Registry.paths[id]
		if id == "rooms":
			continue                   # a folder, and it may not be there yet
		if not (LevelData.load_file(p) != null if p.ends_with(".txt") else ResourceLoader.exists(p)):
			bad.append(p)
	check("the scenes and levels in the manifest %s" % [bad], bad.is_empty())


func _files() -> void:
	var bad := Lang.languages().filter(func(code: String) -> bool: return code != Lang.source() and not load("%s/%s.po" % [Lang.folder(), code]) is Translation)
	check("every language can be read: %s %s" % [", ".join(PackedStringArray(Lang.languages())), bad], bad.is_empty())
	if Lang.languages().any(func(code: String) -> bool: return code.get_slice("_", 0) in ["ja", "zh", "th", "lo", "km", "my"]):
		check("lines without spaces can be broken", ProjectSettings.get_setting("internationalization/locale/include_text_server_data", false) == true)
	bad = []
	for id: String in Registry.missions:
		if LevelData.load_file(str(Registry.missions[id].get("level", ""))) == null:
			bad.append(id)
	check("every mission's level %s" % [bad], bad.is_empty())
	bad = LevelPiece.rooms().filter(func(p: String) -> bool: return LevelData.load_file(p) == null or LevelData.load_file(p).mode() != "room")
	check("every saved room (%d) %s" % [LevelPiece.rooms().size(), bad], bad.is_empty())
	bad = []
	for id: String in Registry.abilities:
		var a: Dictionary = Registry.abilities[id]
		if a.get("script", "") != "" and not ResourceLoader.exists(a.script):
			bad.append(a.script)
		if Registry.ability_icons.has(id) and AbilityIcon.texture(id) == null:
			bad.append(id + " (icon)")
	check("every ability's script and icon %s" % [bad], bad.is_empty())
	bad = []
	for t: Array in [["characters", Registry.characters, "body"], ["characters", Registry.npcs, "model"], ["enemies", Registry.enemies, "model"]]:
		for id: String in t[1]:
			var d: Dictionary = t[1][id]
			var m := str(d.get(t[2], ""))
			if m != "" and not BodyUtil.has_body(t[0], m, str(d.get("rig", ""))) and not FileAccess.file_exists(Registry.vox("props", m)):
				bad.append("%s (%s)" % [id, m])
	check("every character's model %s" % [bad], bad.is_empty())
	bad = []
	for id: String in Registry.weapons:
		var m := str(Registry.weapons[id].get("model", ""))
		if m != "" and not FileAccess.file_exists(Registry.vox("weapons", m)) and not AmericanoProp.has("gun_" + m):
			bad.append(id)
	check("every weapon's model %s" % [bad], bad.is_empty())


func _scenes() -> void:
	Game.args["no-cutscenes"] = true     # one would play on after its scene is gone
	var first: String = Registry.missions.values()[0].level if not Registry.missions.is_empty() else ""
	var hub := Registry.path("hub_scene") if FileAccess.file_exists(Registry.path("hub_level")) else ""
	var arena := Registry.path("arena_scene") if FileAccess.file_exists(Registry.path("arena_level")) else ""
	for s: Array in [["the menu", str(ProjectSettings.get_setting("application/run/main_scene")), {}],
			["a mission", Registry.path("mission_scene"), {"level": Registry.path("default_mission", first)}],
			["the hub", hub, {}],
			["an arena", arena, {"level": Registry.path("arena_level"), "bots": 3}]]:
		if s[1] == "" or not ResourceLoader.exists(s[1]):
			continue                   # a game without one
		var errors := log_.found.size()
		Game.params = s[2]
		var n := (load(s[1]) as PackedScene).instantiate()
		add_child(n)
		await get_tree().create_timer(SECONDS, true, false, true).timeout
		check("%s starts and runs" % s[0], is_instance_valid(n) and n.is_inside_tree() and log_.found.size() == errors)
		if is_instance_valid(n):
			n.queue_free()
		get_tree().paused = false
		await get_tree().process_frame
