class_name MatchSetup
extends VBoxContainer
## What to play, where and with how many (BERT-FORGE §16.1): the rows on the menu's Multiplayer page and, for the host, in
## the lobby. A match, a game in waves or a mission, alone with bots and companions or with others.

signal changed

const WAVES := "waves"
const MISSION := "mission"

static var choice := {"what": "", "map": {}, "score": {}, "bots": 5, "many": {}, "friends": 0, "difficulty": 1, "wheels": 1}         # map and score: for each thing to play its own; many: bots, where a mode has its own number

var _levels: Array = []
var _rows := {}                 # name -> [label, control]
var _what: OptionButton
var _map: OptionButton
var _new: Button
var _bots: SpinBox
var _friends: SpinBox
var _wheels: OptionButton
var _score: SpinBox


# ------------------------------------------------------------------ what there is

static func level_files() -> Array:
	var out := []
	for dir in ["res://game/levels", Game.levels_dir()]:
		var d := DirAccess.open(dir)
		if d == null:
			continue
		for f in d.get_files():
			var p: String = dir + "/" + f
			if f.ends_with(".txt") and not out.has(p):
				out.append(p)
	return out


## Every level with what can be played in it: [{path, name, mission, for: [ids]}]. An arena says which "modes" it's made
## for; one that doesn't is good for all of them but those that have to be named ("listed"). Of the game's own levels only those in the missions table are missions.
static func levels() -> Array:
	var out := []
	for p: String in level_files():
		var d := LevelData.load_file(p)
		if d == null:
			continue
		var what := []
		var mission := ""
		if d.mode() == "arena":
			var named: Variant = d.meta.get("modes")
			what = ArenaMatch.MODES.keys().filter(func(m: String) -> bool:
				return (named as Array).has(m) if named is Array else ArenaMatch.MODES[m].get("listed", false) != true)
		elif Coop.refusal(d) == "":
			for id: String in Registry.missions:
				if Registry.missions[id].get("level", "") == p:
					mission = id
			if mission != "" or p.begins_with("user://"):
				what = [MISSION if WaveGame.row_in(d).is_empty() else WAVES]
		if not what.is_empty():
			out.append({"path": p, "for": what, "mission": mission, "holds": int(d.meta.get("max_players", 0)), "wheels": (d.meta.get("props", []) as Array).filter(func(x: Dictionary) -> bool: return Registry.vehicles.has(str(x.get("prop", "")))).size(),
				"name": str(Registry.mission(mission).get("name", d.meta.get("name", p.get_file().get_basename().capitalize())))})
	return out


static func name_of(what: String) -> String:
	return Lang.later("Waves") if what == WAVES else Lang.later("Mission together") if what == MISSION else str(ArenaMatch.MODES.get(what, {}).get("name", what))


static func is_match(what: String) -> bool:
	return ArenaMatch.MODES.has(what)


# ------------------------------------------------------------------ the rows

func _init() -> void:
	add_theme_constant_override("separation", 8)
	_levels = levels()
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	add_child(g)
	_what = OptionButton.new()
	for w: String in _kinds():
		_what.add_item(name_of(w))
		_what.set_item_metadata(_what.item_count - 1, w)
		if w == choice.what:
			_what.selected = _what.item_count - 1
	_what.item_selected.connect(func(i: int) -> void:
		choice.what = _what.get_item_metadata(i)
		_fit())
	_row(g, "what", "Play", _what)
	_map = OptionButton.new()
	_map.item_selected.connect(func(i: int) -> void:
		choice.map[choice.what] = _map.get_item_metadata(i)
		choice.many.erase(choice.what)             # another map is made for another number
		_fit())
	var where := UiKit.hbox(6)
	_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	where.add_child(_map)
	_new = UiKit.button("New map…", func() -> void: NewMap.open(_have))
	where.add_child(_new)
	_row(g, "map", "Where", where)
	_bots = _number(0, 11, choice.bots, func(x: int) -> void:
		if ArenaMatch.MODES[choice.what].has("bots"):
			choice.many[choice.what] = x
		else:
			choice.bots = x)
	_row(g, "bots", "Bots", _bots)
	var skill := OptionButton.new()
	for n in ["Easy", "Normal", "Hard"]:
		skill.add_item(n)
	skill.selected = choice.difficulty
	skill.item_selected.connect(func(i: int) -> void:
		choice.difficulty = i
		changed.emit())
	_row(g, "skill", "Bot skill", skill)
	_wheels = OptionButton.new()
	_wheels.add_item("None")
	_wheels.add_item("Some")
	_wheels.add_item("Many")
	_wheels.selected = choice.wheels
	_wheels.item_selected.connect(func(i: int) -> void:
		choice.wheels = i
		changed.emit())
	_row(g, "wheels", "Vehicles", _wheels)
	_friends = _number(0, mini(Registry.companions.size(), int(Coop.num("most")) - 1), choice.friends, func(x: int) -> void: choice.friends = x)
	_row(g, "friends", "Companions", _friends)
	_score = _number(1, 100, 15, func(x: int) -> void: choice.score[choice.what] = x)
	_row(g, "score", "First to", _score)
	if _what.item_count > 0:
		choice.what = _what.get_item_metadata(maxi(_what.selected, 0))
	_fit()


## A map they had made: it's one of their levels from now on, and the one that's chosen.
func _have(d: LevelData) -> void:
	var p := NewMap.keep(d)
	if p == "":
		return
	_levels = levels()
	choice.map[choice.what] = p
	choice.many.erase(choice.what)
	_fit()


func _kinds() -> Array:
	return (ArenaMatch.MODES.keys() + [WAVES, MISSION]).filter(func(w: String) -> bool: return not _for(w).is_empty())


func _for(what: String) -> Array:
	return _levels.filter(func(l: Dictionary) -> bool: return (l["for"] as Array).has(what))


func _row(g: GridContainer, id: String, text: String, c: Control) -> void:
	var l := UiKit.label(text, 15)
	g.add_child(l)
	g.add_child(c)
	_rows[id] = [l, c]


func _number(from: int, to: int, now: int, on: Callable) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = from
	s.max_value = to
	s.value = clampi(now, from, to)
	s.value_changed.connect(func(x: float) -> void:
		on.call(int(x))
		changed.emit())
	return s


func empty() -> bool:
	return _what.item_count == 0


## Only the rows that this has a use for, and only the maps it can be played on.
func _fit() -> void:
	var w: String = choice.what
	var m: Dictionary = ArenaMatch.MODES.get(w, {})
	_map.clear()
	for l: Dictionary in _for(w):
		var beside := Lang.t("for %d", int(l.holds)) if m.has("bots") and int(l.holds) > 1 else _so_far(l) if w == WAVES else ""
		_map.add_item(Lang.t(l.name) + ("  ·  " + beside if beside != "" else ""))
		_map.set_item_metadata(_map.item_count - 1, l.path)
		if l.path == choice.map.get(w, ""):
			_map.selected = _map.item_count - 1
	if _map.item_count > 0:
		choice.map[w] = _map.get_item_metadata(maxi(_map.selected, 0))
	for id: String in ["bots", "skill", "score", "friends"]:
		for c: Control in _rows[id]:
			c.visible = is_match(w) != (id == "friends") and (id != "friends" or _friends.max_value > 0.0) and (id != "score" or m.get("royale", false) != true)
	for c: Control in _rows.wheels:
		c.visible = m.get("royale", false) == true and int(_level().get("wheels", 0)) > 0
	_new.visible = m.get("royale", false) == true
	_bots.set_block_signals(true)                # what fits this one isn't what they chose for another
	_bots.max_value = most(w, int(_level().get("holds", 0)))
	_bots.value = bots_for(w, int(_level().get("holds", 0)))
	_bots.set_block_signals(false)
	(_rows.score[0] as Label).text = Lang.later("Flags to win") if m.get("flags", false) else Lang.later("First to")
	_score.max_value = int(m.get("most", 100))
	_score.set_value_no_signal(int(choice.score.get(w, m.get("score", 15))))
	changed.emit()


## How far they've come there, in waves.
static func _so_far(l: Dictionary) -> String:
	var key := str(l.mission) if str(l.get("mission", "")) != "" else str(l.path).get_file().get_basename()
	var out := Campaign.escapes(key)
	var n := Campaign.wave_best(key)
	return Lang.t("your best: wave %d, and you've got out", n) if not out.is_empty() else Lang.t("your best: wave %d", n) if n > 0 else ""


# ------------------------------------------------------------------ what comes of it

func _level() -> Dictionary:
	for l: Dictionary in _for(choice.what):
		if l.path == choice.map.get(choice.what, ""):
			return l
	return {}


## The most bots there can be, on a level that holds so many players (0: it doesn't say).
static func most(w: String, holds := 0) -> int:
	var d := LevelData.new()
	d.meta["max_players"] = holds
	return ArenaMatch.most_bots(w, d)


## How many bots this is played with: as many as they last chose, or else what the level is made for, or the mode starts at.
static func bots_for(w: String, holds := 0) -> int:
	var m: Dictionary = ArenaMatch.MODES.get(w, {})
	if not m.has("bots"):
		return mini(int(choice.bots), most(w))
	return mini(int(choice.many.get(w, holds - 1 if holds > 1 else int(m.bots))), most(w, holds))


## For Game.goto, or Net.start_match. `scene` is where to: a key of the manifest's PATHS.
func params(online := false) -> Dictionary:
	var l := _level()
	var w: String = choice.what
	if is_match(w):
		var it := {"scene": "arena_scene", "level": l.get("path", ""), "mode": w, "bots": bots_for(w, int(l.get("holds", 0))), "difficulty": choice.difficulty,
			"score_limit": int(_score.value), "time_limit": float(ArenaMatch.MODES[w].get("time", 300.0)), "runner": Game.runner, "online": online}
		if choice.wheels != 1:                     # some: as many as the level, or the game, says
			it["vehicles"] = float(choice.wheels) * 0.5
		return it
	var p := {"scene": "mission_scene", "level": l.get("path", ""), "runner": Game.runner, "online": online}
	if str(l.get("mission", "")) != "":
		p["mission"] = l.mission
	if int(_friends.value) > 0:
		p["companions"] = _who(int(_friends.value), online)
	return p


## The first so many who aren't being played by somebody.
static func _who(n: int, online: bool) -> Array:
	var played := [Game.runner]
	if online:
		played = Net.roster.values().map(func(r: Dictionary) -> String: return str(r.get("char", "")))
		n = mini(n, int(Coop.num("most")) - played.size())
	return Registry.companions.keys().filter(func(id: String) -> bool: return not played.has(Party.character_of(id))).slice(0, maxi(n, 0))


## In one line, for those who can't choose.
func about() -> String:
	var out := Lang.later("%s  ·  %s", [name_of(choice.what), _level().get("name", "")])
	if is_match(choice.what):
		var n := bots_for(choice.what, int(_level().get("holds", 0)))
		var last: bool = ArenaMatch.MODES[choice.what].get("royale", false) == true
		return Lang.later("%s  ·  %s, %s", [out, Lang.later("the last one wins") if last else Lang.later("first to %d", int(_score.value)), Lang.later_n("%d bot", "%d bots", n) if n > 0 else Lang.later("no bots")])
	return Lang.later("%s  ·  %s", [out, Lang.later_n("%d companion", "%d companions", int(_friends.value))]) if _friends.value > 0.0 else out


## Why it can't be started with so many, "" if it can.
func refusal(players: int) -> String:
	if _level().is_empty():
		return Lang.later("There is nothing to play it on")
	if not is_match(choice.what) and players > int(Coop.num("most")):
		return Lang.later("%d can play this together at most", int(Coop.num("most")))
	return ""


func has_teams() -> bool:
	return ArenaMatch.MODES.get(choice.what, {}).get("teams", false) == true


func play_alone() -> void:
	var p := params()
	Game.goto(Registry.path(p.scene, "res://game/scenes/%s.tscn" % str(p.scene).trim_suffix("_scene")), p)
