extends Node
## Registry: loads the game's data tables once at startup (BERT-FORGE §3.1).
## Engine scripts call Registry.weapon("shotgun") and never preload game files.
## The game manifest is named by the project setting bert_forge/game_manifest.

signal reloaded

var manifest: Script
var title := "BERT-FORGE"
var language := "en"           # manifest LANGUAGE: what the game's own texts are written in (Lang)
var fonts := {}                # manifest FONTS: language -> a font for letters the standard one doesn't have
var colors := {}               # manifest COLORS: a game's own colours for what the engine shows (Palette)

var weapons := {}
var enemy_weapons := {}
var weapon_order: Array = []
var max_reserve := {}
var weapon_tiers := {}         # other numbers for the tiers of what is found (Tiers.ROWS)
var weapon_marks := {}         # and for what a workbench makes of a gun (Tiers.MARKS)
var characters := {}
var character_order: Array = []
var abilities := {}
var ability_icon_dir := ""
var ability_icons := {}        # ability -> recipe for its picture (forge/tools/gen_icons.tscn)
var enemies := {}
var enemy_groups: Array = []
var themes := {}
var grounds := {}              # what the ground of a level with "land" can look like, besides Land.LOOKS
var biomes := {}               # what new maps are made of, besides Wilds.BIOMES
var default_theme := ""
var props := {}
var vehicles := {}                 # what can be driven (Vehicle), placed like props
var hulls := {}                # what's built out in space (HullKit)
var decor_groups: Array = []
var enemy_for := {}          # level char -> enemy id
var pickup_for := {}         # level char -> weapon / item id
var prop_for := {}           # level char -> prop id
var items := {}
var shops := {}
var npcs := {}
var hints: Array = []           # tutorial prompts for the whole game (Hints)
var companions := {}            # who can come along and fight (Companion)
var companion_max := 2         # how many at a time, in the story
var dialogues := {}
var quests := {}
var jobs := {}
var missions := {}
var campaigns := {}                # missions in a row (Campaign)
var bodies := {}                   # Chibi no Americano recipes (AmericanoBody)
var sculpts := {}                  # Chibi no Americano props (AmericanoProp)
var _defs := {}                    # table name -> script path, from the manifest
var cutscenes := {}
var cutscene_poses := {}     # the game's own named poses, on top of CutsceneActor.POSES
var cutscene_starts := {}    # Story event -> [ids of the scenes that start on it]
var upgrades := {}           # what players can buy with experience (Progress); {} = this game has none
var upgrade_groups: Array = []
var upgrade_levels := {}
var upgrade_xp := {}
var wave_rules := {}         # manifest "waves" table, RULES: other numbers for games played in waves (WaveGame.RULES)
var perks := {}              # and PERKS: what players can buy there with points (BuySpot)
var wave_rounds := {}        # ROUNDS: waves that are different (WaveRounds)
var boons := {}              # POWERUPS: what enemies leave lying there (WaveBoons)
var coop := {}               # manifest COOP: other numbers for playing missions together (Coop.RULES)
var sound_recipes := {}      # the game's own sounds, or other recipes for the engine's (Sfx, SoundSynth)
var music_pieces := {}       # its own pieces of music (MusicPieces)
var music_lists := {}        # which of them go together, "list:calm"
var procgen := {}            # the game's own templates for generated levels (ProcGen), {} = the engine's
var vox_dirs := {}
var movement := {}            # manifest MOVEMENT: default movement tuning / toggles
var stealth := {}             # manifest STEALTH: other numbers for sneaking (Stealth.RULES)
var weather := {}             # manifest WEATHER: kinds of weather of the game's own, or other numbers for the engine's (Weather.KINDS)
var survival := {}            # manifest SURVIVAL: other numbers for warmth, food and water (Survival.RULES)
var royale := {}              # manifest ROYALE: other numbers for the last one standing (RoyaleGame.RULES)
var camera_mode := ""         # manifest CAMERA: fp | tp | toggle ("" = the player's setting)
var blood := true              # manifest BLOOD: false = this game never shows any, and has no option for it
var settings_table := {}     # the game's own settings, keys and what it leaves out (SettingsTable, Keys)
var paths := {}              # named scenes / levels the engine can jump to
## Who has a hook that bites anything, or can buy one: the key for it is only there if somebody does.
var free_hooks: Dictionary:
	get:
		var out := {}
		for id: String in characters:
			if Grapple.of(characters[id]) == "all":
				out[id] = true
		for id: String in upgrades:
			if str((upgrades[id].get("set", {}) as Dictionary).get("grapple", "")) == "all":
				out[id] = true
		return out


## The vehicles that fly (Exoframe): their keys are only there if the game has one.
var flyers: Dictionary:
	get:
		var out := {}
		for id: String in vehicles:
			if vehicles[id].get("flies", false) == true:
				out[id] = true
		return out


func _ready() -> void:
	load_all()


func load_all() -> void:
	var mpath: String = ProjectSettings.get_setting("bert_forge/game_manifest", "res://game/game_manifest.gd")
	manifest = load(mpath)
	if manifest == null:
		push_error("Registry: no game manifest at %s" % mpath)
		return
	var c := manifest.get_script_constant_map()
	title = c.get("TITLE", title)
	language = c.get("LANGUAGE", "en")
	fonts = c.get("FONTS", {})
	colors = c.get("COLORS", {})
	vox_dirs = c.get("VOX", {})
	movement = c.get("MOVEMENT", {})
	stealth = c.get("STEALTH", {})
	coop = c.get("COOP", {})
	weather = c.get("WEATHER", {})
	survival = c.get("SURVIVAL", {})
	royale = c.get("ROYALE", {})
	camera_mode = c.get("CAMERA", "")
	blood = c.get("BLOOD", true) == true
	paths = c.get("PATHS", {})
	var defs: Dictionary = c.get("DEFS", {})
	_defs = defs
	var w := _consts(defs, "weapons")
	weapons = w.get("WEAPONS", {})
	enemy_weapons = w.get("ENEMY_WEAPONS", {})
	weapon_order = w.get("ORDER", weapons.keys())
	max_reserve = w.get("MAX_RESERVE", {})
	weapon_tiers = w.get("TIERS", {})
	weapon_marks = w.get("MARKS", {})
	var ch := _consts(defs, "characters")
	characters = ch.get("PROFILES", {})
	character_order = ch.get("ORDER", characters.keys())
	var ab := _consts(defs, "abilities")
	abilities = ab.get("ABILITIES", {})
	ability_icon_dir = ab.get("ICON_DIR", "")
	ability_icons = _consts(defs, "ability_icons").get("ICONS", {})
	var en := _consts(defs, "enemies")
	enemies = en.get("KINDS", {})
	enemy_groups = en.get("GROUPS", [])
	var th := _consts(defs, "themes")
	themes = th.get("THEMES", {})
	grounds = th.get("GROUNDS", {})
	biomes = th.get("BIOMES", {})
	default_theme = th.get("DEFAULT", themes.keys()[0] if not themes.is_empty() else "")
	var pr := _consts(defs, "props")
	props = pr.get("PROPS", {})
	decor_groups = pr.get("GROUPS", [])
	var lc := _consts(defs, "level_chars")
	enemy_for = lc.get("ENEMY_FOR", {})
	pickup_for = lc.get("PICKUP_FOR", {})
	prop_for = lc.get("PROP_FOR", {})
	vehicles = {}
	add_vehicles(_consts(defs, "vehicles").get("VEHICLES", {}))
	hulls = _consts(defs, "hulls").get("HULLS", {})
	var it := _consts(defs, "items")
	items = it.get("ITEMS", {})
	shops = it.get("SHOPS", {})
	npcs = _consts(defs, "npcs").get("NPCS", {})
	hints = _consts(defs, "hints").get("HINTS", [])
	var co := _consts(defs, "companions")
	companions = co.get("COMPANIONS", {})
	companion_max = int(co.get("MAX", 2))
	dialogues = _consts(defs, "dialogue").get("DIALOGUE", {})
	var q := _consts(defs, "quests")
	quests = q.get("QUESTS", {})
	jobs = q.get("JOBS", {})
	missions = q.get("MISSIONS", {})
	campaigns = q.get("CAMPAIGNS", {})
	bodies = _consts(defs, "bodies").get("BODIES", {})
	sculpts = _consts(defs, "sculpts").get("SCULPTS", {})
	settings_table = _consts(defs, "settings")
	var so := _consts(defs, "sounds")
	sound_recipes = so.get("RECIPES", {})
	music_pieces = so.get("PIECES", {})
	music_lists = so.get("LISTS", {})
	procgen = _consts(defs, "procgen").get("TEMPLATES", {})
	var up := _consts(defs, "upgrades")
	upgrades = up.get("UPGRADES", {})
	upgrade_groups = up.get("GROUPS", [])
	upgrade_levels = up.get("LEVELS", {})
	upgrade_xp = up.get("XP", {})
	var wv := _consts(defs, "waves")
	wave_rules = wv.get("RULES", {})
	perks = wv.get("PERKS", {})
	wave_rounds = wv.get("ROUNDS", {})
	boons = wv.get("POWERUPS", {})
	var cs := _consts(defs, "cutscenes")
	cutscenes = cs.get("CUTSCENES", {})
	cutscene_poses = cs.get("POSES", {})
	cutscene_starts = {}
	for id in cutscenes:
		var ev := str((cutscenes[id] as Dictionary).get("on", {}).get("event", ""))
		if ev != "":
			cutscene_starts[ev] = cutscene_starts.get(ev, []) + [id]
	_check_level_chars()
	reloaded.emit()


## Reads the tables from disk again, picking up edits made while the game runs (the model viewer's F5).
## An exported game has no source files to read: its tables stay as they are.
func refresh() -> void:
	for p: String in _defs.values():
		var s := load(p) as GDScript
		if s and FileAccess.file_exists(p):
			s.source_code = FileAccess.get_file_as_string(p)
			s.reload()
	load_all()


func _consts(defs: Dictionary, key: String) -> Dictionary:
	if not defs.has(key):
		return {}
	var s: Script = load(defs[key])
	if s == null:
		push_error("Registry: cannot load %s" % defs[key])
		return {}
	return s.get_script_constant_map()


## The engine refuses game level characters that collide with core ones (§10.3).
func _check_level_chars() -> void:
	for table in [enemy_for, pickup_for, prop_for]:
		for k in table.keys():
			if LevelData.CORE.has(k):
				push_error("Registry: game level char '%s' collides with a core character; ignored" % k)
				table.erase(k)


# ------------------------------------------------------------------ lookups (return copies)

## A row that says "like": "<another>" is that one, except for what it says itself.
static func _copy(table: Dictionary, key: String) -> Dictionary:
	if not table.has(key):
		return {}
	var out: Dictionary = (table[key] as Dictionary).duplicate(true)
	var other := str(out.get("like", ""))
	if other != "" and other != key and table.has(other):
		var own := out
		out = _copy(table, other)
		for k: String in own:
			if own[k] is Dictionary and out.get(k) is Dictionary:
				(out[k] as Dictionary).merge(own[k], true)
			else:
				out[k] = own[k]
	out["key"] = key
	return out


## "rifle", "rifle@s" (one of a higher tier: Tiers), or an item that can be held and used (Belt).
func weapon(key: String) -> Dictionary:
	if weapons.has(key):
		return _copy(weapons, key)
	if key.contains("@") and weapons.has(Tiers.base(key)):
		var row := Tiers.better(_copy(weapons, Tiers.base(key)), Tiers.of(key))
		row["key"] = key
		return row
	if Belt.is_aid(key):
		var c := Belt.aid(key)
		return {"key": key, "name": str(items[key].get("name", key)), "type": "aid", "ammo": "", "no_pair": true, "no_support": true, "model": str(c.get("model", key)),
			"model_origin": c.get("model_origin", null), "hip_r": c.get("hip_r", Vector3(0.2, -0.2, -0.52))}
	return _copy(enemy_weapons, key)


## Is it a gun of the game's, whatever its tier?
func has_weapon(key: String) -> bool:
	return weapons.has(Tiers.base(key))


func character(id: String) -> Dictionary:
	return _copy(characters, id)


func ability(id: String) -> Dictionary:
	return _copy(abilities, id)


func enemy(id: String) -> Dictionary:
	return _copy(enemies, id)


func theme(id: String) -> Dictionary:
	if themes.has(id):
		return _copy(themes, id)
	return _copy(themes, default_theme)


func prop(id: String) -> Dictionary:
	return _copy(props, id)


## They're placed like props, by the same names.
func add_vehicles(rows: Dictionary) -> void:
	if rows.is_empty():
		return
	vehicles = vehicles.merged(rows, true)
	props = props.duplicate()
	for id: String in rows:
		var v: Dictionary = rows[id]
		props[id] = {"name": v.get("name", id), "vehicle": id, "group": "Vehicles", "model": v.get("model", id), "size": v.get("size", 0.05),
			"color": v.get("color", "#8a8f9a"), "metal": true}


func vehicle(id: String) -> Dictionary:
	return _copy(vehicles, id)


func perk(id: String) -> Dictionary:
	return _copy(perks, id)


func item(id: String) -> Dictionary:
	return _copy(items, id)


func npc(id: String) -> Dictionary:
	return _copy(npcs, id)


func companion(id: String) -> Dictionary:
	return _copy(companions, id)


func quest(id: String) -> Dictionary:
	return _copy(quests, id)


func job(id: String) -> Dictionary:
	return _copy(jobs, id)


func mission(id: String) -> Dictionary:
	return _copy(missions, id)


func campaign(id: String) -> Dictionary:
	return _copy(campaigns, id)


func cutscene(id: String) -> Dictionary:
	return _copy(cutscenes, id)


func path(key: String, fallback := "") -> String:
	return paths.get(key, fallback)


## What a game-owned level character stands for: {"kind": "enemy"|"pickup"|"prop", "id": ...}.
func level_char(c: String) -> Dictionary:
	if enemy_for.has(c):
		return {"kind": "enemy", "id": enemy_for[c]}
	if pickup_for.has(c):
		return {"kind": "pickup", "id": pickup_for[c]}
	if prop_for.has(c):
		return {"kind": "prop", "id": prop_for[c]}
	return {}


## A Chibi no Americano recipe, {} if there isn't one.
func body(id: String) -> Dictionary:
	return _copy(bodies, id)


func sculpt(id: String) -> Dictionary:
	return _copy(sculpts, id)


func char_for(kind: String, id: String) -> String:
	var table: Dictionary = {"enemy": enemy_for, "pickup": pickup_for, "prop": prop_for}.get(kind, {})
	for k in table:
		if table[k] == id:
			return k
	return ""


## Path of a .vox model by folder kind ("characters", "weapons", "props", "enemies").
func vox(kind: String, model: String) -> String:
	if model == "":
		return ""
	if model.begins_with("res://"):
		return model
	return "%s/%s.vox" % [vox_dirs.get(kind, "res://game/assets/vox/" + kind), model]


func rig_for(kind: String, model: String) -> String:
	var dir: String = vox_dirs.get(kind, "res://game/assets/vox/" + kind)
	var own := "%s/%s.rig.json" % [dir, model]
	if FileAccess.file_exists(own):
		return own
	return "%s/%s" % [dir, vox_dirs.get("default_rig", "humanoid.rig.json")]
