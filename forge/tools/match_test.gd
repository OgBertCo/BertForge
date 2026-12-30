extends Node3D
## Scripted checks for matches (BERT-FORGE §16.3): the modes, Capture the Flag by its rules, and bots that play it.
##   godot --path . res://forge/tools/match_test.tscn [-- --only=modes,flag,places,bots,sample]
## It brings its own map, so it says the same in every game; only "sample" is the sample's.

const YARD := """
##################
#R......=.......B#
#................#
#R..=...##...=..B#
#.......##.......#
#R......=.......B#
##################
"""
const RED := Vector3(4.5, 0, 10.5)
const BLUE := Vector3(49.5, 0, 10.5)

var results := []
var arena: ArenaMatch


func _ready() -> void:
	var only := str(Game.args.get("only", "")).split(",", false)
	for part: Array in [["modes", _modes], ["flag", _flag], ["places", _places], ["bots", _bots], ["sample", _sample]]:
		if only.is_empty() or only.has(part[0]):
			await (part[1] as Callable).call()
	Engine.time_scale = 1.0
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("match test: %d checks, %d failed" % [results.size(), fails])
	get_tree().quit(1 if fails > 0 else 0)


func check(what: String, ok: bool) -> void:
	results.append([what, ok])
	print(("PASS  " if ok else "FAIL  ") + what)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func secs(t: float) -> void:
	await frames(int(t * Engine.physics_ticks_per_second))


func until(sec: float, so: Callable) -> bool:
	for i in int(sec * Engine.physics_ticks_per_second):
		if so.call():
			return true
		await get_tree().physics_frame
	return so.call()


func _data(props := []) -> LevelData:
	var d := LevelData.parse(YARD)
	d.meta = {"mode": "arena", "name": "Yard", "modes": ["ctf", "tdm", "ffa"], "roof_default": false, "props": props}
	return d


## A match on this map. The bots stand still until they're told otherwise.
func _play(params: Dictionary, still := true) -> void:
	if is_instance_valid(arena):
		arena.queue_free()
		await frames(3)
	Game.params = ({"level_data": _data([{"flag": "red", "pos": [RED.x, 0, RED.z]}, {"flag": "blue", "pos": [BLUE.x, 0, BLUE.z]}]), "from_editor": true,
		"mode": "ctf", "bots": 3, "score_limit": 2, "time_limit": 600.0, "difficulty": 1} as Dictionary).merged(params, true)
	arena = (load(Registry.path("arena_scene", "res://game/scenes/arena.tscn")) as PackedScene).instantiate()
	add_child(arena)
	await frames(4)
	if still:
		for id: int in arena.entries:
			arena.entries[id].node.brain.set("enabled", false)


func _me() -> ForgePlayer:
	return arena.entries[arena.local_id].node


func _of_team(t: int, not_me := true) -> ForgePlayer:
	for id: int in arena.entries:
		if int(arena.entries[id].team) % 2 == t and not (not_me and id == arena.local_id):
			return arena.entries[id].node
	return null


func _put(p: ForgePlayer, at: Vector3) -> void:
	p.stand_still()
	p.global_position = at + Vector3.UP * 0.05


# ------------------------------------------------------------------ modes

func _modes() -> void:
	for m: String in ArenaMatch.MODES:
		if RoyaleGame.in_mode(m):              # royale_test has those
			continue
		await _play({"mode": m, "bots": 3})
		var teams := {}
		for id: int in arena.entries:
			teams[int(arena.entries[id].team)] = true
		var want := 2 if m == "duel" else 4
		check("%s: %d in it, in %d camps" % [m, arena.entries.size(), teams.size()], arena.entries.size() == want and teams.size() == (2 if ArenaMatch.MODES[m].get("teams", false) else want))
		check("  flags only where it's about flags", (arena.flags != null) == (m == "ctf"))


# ------------------------------------------------------------------ the rules

func _flag() -> void:
	await _play({"bots": 3})
	var me := _me()
	var f := arena.flags
	var mate := _of_team(0)
	var foe := _of_team(1)
	check("two flags, each at its stand", f.flags[0].home.distance_to(RED) < 0.6 and f.flags[1].home.distance_to(BLUE) < 0.6 and arena.level.flag_stands.size() == 2)
	_put(mate, Vector3(10.5, 0, 4.5))
	_put(foe, Vector3(43.5, 0, 16.5))
	for id: int in arena.entries:
		if arena.entries[id].node not in [me, mate, foe]:
			_put(arena.entries[id].node, Vector3(40.5, 0, 16.5))
	_put(me, RED)
	await frames(4)
	check("your own flag stays where it is", f.flags[0].how == "home")
	_put(me, BLUE)
	check("theirs comes with you", await until(1.0, func() -> bool: return f.carried_by(arena.local_id) == 1))
	_put(me, Vector3(25.5, 0, 7.5))
	await frames(4)
	check("it moves as you do", f.flags[1].node.global_position.distance_to(me.global_position) < 2.0)
	me.take_damage({"amount": 9999.0, "source": foe})
	await frames(4)
	check("whoever falls loses it", f.flags[1].how == "lying" and f.flags[1].at.distance_to(Vector3(25.5, 0, 7.5)) < 1.5)
	_put(mate, Vector3(25.5, 0, 7.5))
	check("a mate picks it up", await until(1.0, func() -> bool: return f.flags[1].how == "carried" and f.flags[1].by == PlayScene.id_of(mate)))
	# theirs takes ours meanwhile
	_put(foe, RED)
	check("they can take yours", await until(1.0, func() -> bool: return f.flags[0].how == "carried"))
	_put(foe, Vector3(25.5, 0, 16.5))
	await frames(3)
	_put(mate, RED)
	await frames(8)
	check("no point while yours is gone", f.caps == [0, 0] and f.flags[1].how == "carried")
	foe.take_damage({"amount": 9999.0, "source": mate})
	await frames(4)
	check("yours is on the ground", f.flags[0].how == "lying")
	check("you're back after a while", await until(8.0, func() -> bool: return me.is_alive()))
	_put(me, Vector3(25.5, 0, 16.5))
	check("touching it sends it home", await until(1.0, func() -> bool: return f.flags[0].how == "home"))
	check("and now it's a point", await until(1.0, func() -> bool: return f.caps == [1, 0]) and f.flags[1].how == "home" and int(arena.entries[PlayScene.id_of(mate)].caps) == 1)
	check("not the end yet", not arena.over)
	await secs(2.5)                       # nobody can be hurt just after they came back
	# left alone it goes home by itself
	_put(me, BLUE)
	await until(1.0, func() -> bool: return f.carried_by(arena.local_id) == 1)
	_put(me, Vector3(25.5, 0, 7.5))
	await frames(3)
	_put(mate, RED)
	me.take_damage({"amount": 9999.0, "source": foe})
	await frames(3)
	f.flags[1].left = 0.3
	check("left alone it goes home by itself", await until(1.5, func() -> bool: return f.flags[1].how == "home"))
	await until(8.0, func() -> bool: return me.is_alive())
	_put(me, BLUE)
	await until(1.0, func() -> bool: return f.carried_by(arena.local_id) == 1)
	_put(me, RED)
	check("the second one wins", await until(1.0, func() -> bool: return arena.over) and f.caps == [2, 0])


# ------------------------------------------------------------------ maps

func _places() -> void:
	await _play({"level_data": _data(), "bots": 1})
	check("without stands the flags are where each team starts", arena.flags.flags[0].home.x < 9.0 and arena.flags.flags[1].home.x > 45.0)
	var d := _data()
	check("a flag in a wall, or nobody's, says so", FlagStand.problem(d, {"flag": "red", "pos": [25.5, 0, 10.5]}) != "" and FlagStand.problem(d, {"flag": "green", "pos": [4.5, 0, 4.5]}) != "" and FlagStand.problem(d, {"flag": "red", "pos": [4.5, 0, 4.5]}) == "")


# ------------------------------------------------------------------ bots

func _bots() -> void:
	await _play({"bots": 7, "score_limit": 3, "difficulty": 1}, false)
	_me().brain.set("enabled", false)
	var f := arena.flags
	var guards := arena.entries.keys().filter(func(id: int) -> bool: return arena.entries[id].bot and f.guards(id))
	check("each side leaves somebody at home (%d)" % guards.size(), guards.size() == 2)
	Engine.time_scale = 4.0
	var taken := [false, false]
	var scored := await until(240.0, func() -> bool:       # it takes them forty seconds on average, but that's luck: two in 150 failed once in fifteen games
		for t in 2:
			taken[t] = taken[t] or f.flags[t].how == "carried"
		return f.caps[0] + f.caps[1] >= 1)
	Engine.time_scale = 1.0
	print("      %s after %d s" % [f.caps, 600 - int(arena.time_left)])
	check("they go for the flags", taken[0] or taken[1])
	check("and bring them home", scored)


# ------------------------------------------------------------------ the sample

func _sample() -> void:
	const AT := "res://game/levels/arena_twin_yards.txt"
	if TestKit.lacks("sample", {"levels": [AT]}):
		return
	var d := LevelData.load_file(AT)
	var wrong := LevelValidator.check(d)
	check("the sample's map has nothing to put right", wrong.is_empty())
	for i: Dictionary in wrong:
		print("      ", i.text)
	await _play({"level_data": d, "bots": 9, "score_limit": 3}, false)
	_me().brain.set("enabled", false)
	var lv := arena.level
	check("every start leads to every other", lv.spawn_points("SRB").all(func(p: Dictionary) -> bool: return lv.reachable(p.pos, arena.flags.flags[0].home) and lv.reachable(p.pos, arena.flags.flags[1].home)))
	Engine.time_scale = 4.0
	var scored := await until(240.0, func() -> bool: return arena.flags.caps[0] + arena.flags.caps[1] >= 1)
	Engine.time_scale = 1.0
	print("      %s after %d s, kills %s" % [arena.flags.caps, 600 - int(arena.time_left), arena.entries.values().map(func(e: Dictionary) -> int: return e.kills)])
	check("bots score on it", scored)
