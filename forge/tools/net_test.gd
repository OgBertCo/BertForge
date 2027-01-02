extends Node
## Two machines, for real (BERT-FORGE §16): this scene hosts, starts the game a second time without a window to be its guest,
## and has that one do things. Then both sides have to agree.
##   godot --headless --path . res://forge/tools/net_test.tscn [-- --only=mission,waves,rounds,flags,loading,far,royale,ride,space,deep]
## It brings its own levels, so it says the same in every game.

const HALL := """
######################
#S......#............#
#S......D............#
#S......#....a.......#
#..)....#..........X.#
#.....!.#.x..........#
######################
"""
const SLOW := {"speed": 0.2, "life": 2.5, "radius": 1.0, "blast": 5.0}        # something thrown that stays up for a while
const GATE := Vector2i(8, 2)
const LEVER := Vector2i(3, 4)
const CARD := Vector2i(6, 5)
const BARREL := Vector2i(10, 5)
const PIT := """
################
#S.....#.......#
#S.....D.......#
#......#.......#
#.W....#.......#
################
"""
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
var port := 0
var other := 0                      # the guest's number
var foe := ""
var _have := false
var _answer: Variant = null


## Holds the keys it's told to.
class Hands:
	extends ActorBrain
	var held := []
	var move := Vector2.ZERO

	func think(input: ActorInput, _real: float) -> void:
		for b in ActorInput.BUTTONS:
			input.set_held(b, held.has(b))
		input.move = move
		input.look = Vector2.ZERO
		input.commit()


func _ready() -> void:
	foe = TestKit.enemy()
	Registry.props = Registry.props.duplicate()            # the same on both sides
	Registry.props["test_fire"] = {"name": "Fire", "collide": false, "color": "#806040", "warm": {"range": 4.0, "degrees": 45.0}, "fire": {"lit": false}}
	Registry.add_vehicles((load("res://forge/tools/vehicle_test.gd") as GDScript).get_script_constant_map().TRIES)
	var out_there: Dictionary = (load("res://forge/tools/space_test.gd") as GDScript).get_script_constant_map()
	Registry.add_vehicles(out_there.FRAME)
	Registry.props.merge(out_there.PROPS)
	Registry.enemies = Registry.enemies.duplicate()
	Registry.enemies.merge(out_there.FOES)
	Registry.enemies["try_shell"] = Registry.enemy(foe).merged({"boss": true, "hp": 900.0, "speed": 0.0, "height": 2.6, "radius": 0.6,
		"moves": [{"move": "beam", "first": 0.5, "every": 4.0, "lasts": 2.0, "damage": 1.0}, {"move": "seekers", "first": 0.2, "every": 3.0, "damage": 1.0}],
		"plates": {"box": [0.8, 0.8, 0.2], "hp": 60.0, "at": [[0, 1.4, -0.7, 0], [0, 1.4, 0.7, 180]], "bare": {"speed": 1.0}}}, true)
	Registry.hulls = Registry.hulls.duplicate()
	Registry.hulls.merge(out_there.HULL)
	name = "NetTest"
	_stay.call_deferred()
	await get_tree().create_timer(0.3).timeout
	if Game.args.get("role", "") == "guest":
		_be_the_guest()
	else:
		_host()


## Matches change the scene; this one stays beside it.
func _stay() -> void:
	reparent(get_tree().root)
	var stand_in := Node.new()
	get_tree().root.add_child(stand_in)
	get_tree().current_scene = stand_in


func check(what: String, ok: bool) -> void:
	results.append([what, ok])
	print(("PASS  " if ok else "FAIL  ") + what)


func secs(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout


func until(sec: float, so: Callable) -> bool:
	var end := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < end:
		if so.call():
			return true
		await get_tree().physics_frame
	return so.call()


# ------------------------------------------------------------------ the host

func _host() -> void:
	port = 25000 + OS.get_process_id() % 9000
	var log_file := OS.get_user_data_dir().path_join("net_test_%d.log" % port)
	check("a game to join", Net.host(port))
	check("another game, or another version of this one, isn't let in", Net._refusal({"game": Registry.title, "version": "0.0.1"}) != ""
		and Net._refusal({"game": "Something else", "version": ForgeVersion.VERSION}) != "" and Net._refusal(Net._my_info()) == "")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", log_file,
		"res://forge/tools/net_test.tscn", "--", "--role=guest", "--port=%d" % port])
	var here := await until(40.0, func() -> bool: return Net.roster.size() == 2)
	check("somebody joins", here)
	if here:
		for id: int in Net.roster:
			if id != 1:
				other = id
		var only := str(Game.args.get("only", "")).split(",", false)
		for part: Array in [["mission", _mission], ["waves", _waves], ["rounds", _rounds], ["flags", _flags], ["loading", _loading], ["far", _far], ["royale", _royale], ["ride", _ride], ["space", _space], ["deep", _deep], ["aboard", _aboard]]:
			if only.is_empty() or only.has(part[0]):
				await (part[1] as Callable).call()
		var said := log_file.get_basename() + ".txt"
		var screen := "CONNECTION LOST" if PlayScene.here else ""        # in the lobby it only closes
		Net.leave()
		check("when the host leaves, the guest is told", await until(6.0, func() -> bool: return FileAccess.file_exists(said)) and FileAccess.get_file_as_string(said) == screen)
		DirAccess.remove_absolute(said)
	if not await until(4.0, func() -> bool: return not OS.is_process_running(pid)):
		OS.kill(pid)
	var log_text := FileAccess.get_file_as_string(log_file)
	check("nothing broke at the guest's", log_text != "" and not log_text.contains("SCRIPT ERROR"))
	if log_text.contains("ERROR"):
		print(log_text.right(6000).indent("      | "))
	DirAccess.remove_absolute(log_file)
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("net test: %d checks, %d failed" % [results.size(), fails])
	get_tree().quit(1 if fails > 0 else 0)


## Has the guest do g_<what>, and waits for what comes of it.
func there(what: String, args := []) -> Variant:
	_have = false
	_answer = null
	_do.rpc_id(other, what, args)
	if not await until(12.0, func() -> bool: return _have):
		check("the guest answers (%s)" % what, false)
	return _answer


@rpc("any_peer", "reliable")
func _answered(a: Variant) -> void:
	_answer = a
	_have = true


func _me() -> ForgePlayer:
	return PlayScene.here.body_of(PlayScene.here.local_id) if PlayScene.here else null


func _them() -> ForgePlayer:
	return PlayScene.here.body_of(other) if PlayScene.here else null


## The same level on both sides, and everybody in it.
func _start(params: Dictionary) -> bool:
	var was := PlayScene.here
	Net.start_match(params)
	var ok := await until(25.0, func() -> bool: return PlayScene.here != null and PlayScene.here != was and _them() != null and (not PlayScene.here is MissionScene or (PlayScene.here as MissionScene).begun))
	if ok:
		_take_over(_me())
		await there("ready")
	return ok


## The guest goes somewhere, and the host has seen it.
func _goes(at: Vector3) -> void:
	await there("go", [at])
	await until(3.0, func() -> bool: return _them().global_position.distance_to(at) < 1.0)


func _take_over(p: ForgePlayer) -> Hands:
	if p.brain is Hands:
		return p.brain
	p.brain.queue_free()
	p.brain = Hands.new()
	p.brain.body = p
	p.add_child(p.brain)
	return p.brain


func _put(p: ForgePlayer, at: Vector3) -> void:
	p.stand_still()
	p.global_position = at + Vector3.UP * 0.05


func _cell(c: Vector2i) -> Vector3:
	return LevelData.cell_center(c.x, c.y, 0)


# ------------------------------------------------------------------ a mission together

func _mission() -> void:
	var d := LevelData.parse(HALL)
	d.meta = {"mode": "mission", "name": "Together", "objectives": [{"type": "reach", "id": "out", "text": "Get out"}],
		"weather": {"kind": "clear", "shift": 0.4, "degrees": -10, "inside": -10, "when": {"gate": "snow"}}, "survival": true,
		"props": [{"prop": "test_fire", "pos": [4.5, 0, 16.5]}]}
	d.set_opts(GATE.x, GATE.y, 0, {"on": "gate"})
	d.set_opts(LEVER.x, LEVER.y, 0, {"switch": "lever", "wire": "gate"})
	var alone := LevelData.parse(HALL)
	alone.meta = {"mode": "mission", "stealth": true}
	check("a level says whether it's fit for it", Coop.refusal(d) == "" and Coop.refusal(alone) != "" and Coop.refusal(null) != "")
	if not await _start({"scene": "mission_scene", "level_data": d}):
		check("both are in the mission", false)
		return
	var s := PlayScene.here as MissionScene
	var how: Dictionary = await there("mission")
	check("both are in the mission", s.people().size() == 2 and how.players == 2 and how.begun)
	check("a level only the host has comes along", how.name == "Together")
	_throw(_me())
	await secs(0.4)
	check("what the host throws is seen by the guest, once", _in_the_air() == [1, 0] and await there("air") == [1, 1])
	await secs(2.6)
	check("and is gone for both", _in_the_air()[0] == 0 and (await there("air"))[0] == 0)
	await there("throw")
	await secs(0.4)
	check("what the guest throws is seen by the host, once", _in_the_air() == [1, 1] and await there("air") == [1, 0])
	await secs(2.6)
	check("they start side by side", _them().global_position.distance_to(_me().global_position) < 8.0)
	check("the guest hears what to do", how.objectives.size() == 1 and how.objectives[0].begins_with("Get out"))
	# enemies
	var e := Enemy.create(foe, {"tag": "one"})
	e.position = Vector3(16.5, 0.1, 4.5)
	s.level.entities.add_child(e)
	e.frozen = true
	await secs(0.4)
	var seen: Array = await there("foes")
	check("an enemy is there for both, at the same place", seen.size() == 1 and (seen[0][0] as Vector3).distance_to(e.global_position) < 0.5 and seen[0][1] == foe)
	check("tougher because there are two", is_equal_approx(e.max_hp / float(e.def.get("hp", 30.0)), Coop.toughness(2) * Difficulty.of("foe_hp")))
	var hp := e.hp
	await there("hit", [3.0])
	check("the guest's hit counts", await until(2.0, func() -> bool: return e.hp < hp))
	await there("hit", [99999.0])
	check("the guest can kill it", await until(2.0, func() -> bool: return _foe() == null) and int(s.entries[other].kills) == 1)
	await secs(0.3)
	how = await there("mission")
	check("and is told so", how.kills == 1 and (await there("foes")).is_empty())
	# being hurt
	var e2 := Enemy.create(foe, {"tag": "two"})
	e2.position = Vector3(16.5, 0.1, 4.5)
	s.level.entities.add_child(e2)
	e2.frozen = true
	await secs(0.2)
	Combat.apply(_them(), {"amount": 11.0, "kind": "bullet", "source": e2, "point": _them().aim_point(), "dir": Vector3.LEFT})
	await secs(0.4)
	how = await there("mission")
	check("an enemy hurts the guest (%.0f)" % how.hp, how.hp < how.max_hp)
	var had := _them().hp
	Combat.apply(_them(), {"amount": 11.0, "kind": "bullet", "source": _me(), "point": _them().aim_point(), "dir": Vector3.LEFT})
	await secs(0.3)
	check("a friend doesn't", (await there("mission")).hp >= how.hp - 0.1 and had > 0.0)
	# down, and up again
	_put(_them(), _them().global_position)
	await there("hurt", [9999.0])
	check("the guest goes down, and the host sees it", await until(2.0, func() -> bool: return _them().down))
	_put(_me(), _them().global_position + Vector3(1.2, 0, 0))
	(_me().brain as Hands).held = ["interact"]
	_me().help(_them())
	check("the host helps them up", await until(4.0, func() -> bool: return not _them().down))
	(_me().brain as Hands).held = []
	check("and up they are", (await there("mission")).hp > 0.0)
	_me().iframe_t = 0.0
	_me().take_damage({"amount": 99999.0, "source": e2})
	check("the host goes down", _me().down and not s.director.finished)
	await secs(0.2)
	await there("help", [_me().global_position])
	check("and the guest helps", await until(4.0, func() -> bool: return _me().is_alive()))
	# the level
	await there("go", [_cell(LEVER) + Vector3(1.2, 0, 0)])
	await secs(0.3)
	await there("use", [LevelData.key(0, LEVER.x, LEVER.y)])
	check("the guest throws the switch at the host's", await until(2.0, func() -> bool: return s.level.wires.is_on("gate")))
	await secs(0.4)
	how = await there("mission")
	check("and it's thrown for both", how.wires.has("gate"))
	await secs(0.6)
	how = await there("sky")
	check("the weather turns for both (%s)" % how.weather, s.level.weather.kind == "snow" and how.weather == "snow")
	check("each of them is as cold as they are", how.warmth < -1.0 and not how.lit)
	await there("go", [Vector3(6.0, 0, 16.5)])
	await secs(0.3)
	await there("light")
	var fire: Prop = s.level.placed["prop:0"]
	check("the guest lights a fire at the host's", await until(2.0, func() -> bool: return fire._fire.lit))
	await secs(0.3)
	check("and it burns for both", (await there("sky")).lit == true)
	s.level.weather.strike(_cell(Vector2i(18, 1)))
	PlayScene.here.send_strike(_cell(Vector2i(18, 1)))
	await there("sky")
	await there("go", [_cell(CARD)])
	check("a keycard is everybody's", await until(3.0, func() -> bool: return _me().keys.size() == 1) and (await there("mission")).keys == 1)
	var barrel := s.level.placed[LevelData.key(0, BARREL.x, BARREL.y)] as Node
	_put(_me(), _cell(Vector2i(3, 2)))
	await there("go", [_cell(Vector2i(2, 3))])
	barrel.call("take_damage", {"amount": 9999.0})
	await secs(0.6)
	check("what blows up is gone for both", not is_instance_valid(barrel) and not await there("stands", [LevelData.key(0, BARREL.x, BARREL.y)]))
	# somebody's copies, their fists and their smoke
	await there("go", [_cell(Vector2i(17, 3))])
	var copies := Decoy.put(_me(), 3, 20.0, 10.0)
	FistStorm.start(_me(), 3.4, 1.5)
	PlayScene.here.send_built("fists", [PlayScene.id_of(_me()), 3.4, 1.5])
	PlayScene.here.send_built("smoke", [_me().global_position, Vector3.UP, 8, 0.4, 2.0])
	await secs(0.4)
	how = await there("copies")
	check("there are as many of somebody at the guest's, and their fists fly there too (%d)" % how.alive, copies.size() == 3 and how.alive == 3 and how.fists)
	copies[1].take_damage({"amount": 5.0})
	await secs(0.4)
	how = await there("copies")
	check("one that's hit is gone for both", how.alive == 2 and not how.keys.has(copies[1].key))
	await there("pop")
	check("whoever hit it", await until(2.0, func() -> bool: return get_tree().get_nodes_in_group("decoy").filter(func(x: Decoy) -> bool: return x.is_alive()).size() == 1))
	await secs(1.2)
	check("and the fists stop by themselves", not (await there("copies")).fists)
	# out
	e2.queue_free()
	_put(_me(), _cell(Vector2i(19, 4)))
	await secs(0.5)
	check("one alone can't leave", not s.director.finished)
	how = await there("mission")
	check("the guest hears who is waiting: %s" % Lang.t(how.objectives[0]), Lang.t(how.objectives[0]).contains("1 of 2"))
	await there("go", [_cell(Vector2i(19, 4))])
	check("both can", await until(3.0, func() -> bool: return s.director.finished))
	await secs(0.3)
	how = await there("mission")
	check("and it's over for both", how.finished and how.screen == "MISSION COMPLETE")
	# and round again
	Net.to_lobby()
	await secs(1.5)
	check("back in the lobby, still together", Net.roster.size() == 2 and PlayScene.here == null and await there("lobby"))
	var lobby: LobbyUI = null
	for n in get_tree().root.find_children("*", "LobbyUI", true, false):
		lobby = n
	check("and the lobby is open, with what to play next", lobby != null and lobby._setup != null)
	if lobby and lobby._setup:
		check("the guest reads what the host has chosen", (await there("reads")) == Lang.t(lobby._setup.about()))
		check("more than can play together: it doesn't start", MatchSetup.is_match(MatchSetup.choice.what) or lobby._setup.refusal(99) != "")


# ------------------------------------------------------------------ waves together

func _waves() -> void:
	var d := LevelData.parse(PIT)
	d.meta = {"mode": "mission", "name": "Pit", "checkpoints": false, "objectives": [{"type": "waves", "id": "waves", "kinds": [foe], "first": 0.4, "break": 1.0,
		"count": 2, "grow": 0, "every": 0.1, "boss_every": 0, "start": 300, "kill": 50}], "props": [{"sell": "wire", "wire": "gate", "price": 200, "pos": [19.5, 0, 4.5]}]}
	d.set_opts(7, 2, 0, {"on": "gate"})
	if not await _start({"scene": "mission_scene", "level_data": d}):
		check("both are in the pit", false)
		return
	var s := PlayScene.here as MissionScene
	var w: WaveGame = s.director.objectives[0]
	check("the first wave comes", await until(5.0, func() -> bool: return w.wave == 1 and w.coming.is_empty()))
	for f: Enemy in w.alive():
		f.frozen = true
	await secs(0.5)
	var how: Dictionary = await there("mission")
	check("the guest is told which one", how.wave == 1 and Lang.t(how.objectives[0]).contains("wave 1") and (await there("foes")).size() == w.alive().size())
	check("everybody has points of their own", how.score == 300 and _me().score == 300)
	await there("hit", [99999.0])
	await secs(0.5)
	how = await there("mission")
	check("the guest is paid for what the guest does (%d)" % how.score, how.score >= 350 and _me().score == 300)
	await there("go", [Vector3(19.5, 0, 6.0)])
	await secs(0.3)
	await there("buy")
	check("the guest opens the way for both", await until(2.0, func() -> bool: return s.level.wires.is_on("gate")))
	var left: int = (await there("mission")).score
	check("and pays for it", left == how.score - 200)
	await there("hurt", [99999.0])
	await until(2.0, func() -> bool: return _them().down)
	await there("bleed")
	check("nobody helped: the guest is out for now", await until(3.0, func() -> bool: return _them().dead and not _them().down) and not s.director.finished)
	for f: Enemy in w.alive():
		f.take_damage({"amount": 99999.0, "source": _me()})
	check("the wave is over, and they're back", await until(4.0, func() -> bool: return _them().is_alive()))
	check("then the next one", await until(5.0, func() -> bool: return w.wave == 2 and w.coming.is_empty()))
	for f: Enemy in w.alive():
		f.frozen = true
	await secs(2.2)
	await there("hurt", [99999.0])
	_me().iframe_t = 0.0
	_me().take_damage({"amount": 99999.0})
	check("everybody on the floor: that's it", await until(4.0, func() -> bool: return s.director.finished))
	await secs(0.4)
	how = await there("mission")
	check("for both, and both know how far they got: %s" % how.screen, how.finished and how.screen == "WAVE 2")


## What makes waves differ, what else there is to buy, and what's lying about: is it the same for both?
func _rounds() -> void:
	var d := LevelData.parse(PIT)
	d.set_ch(7, 2, 0, ".")
	d.meta = {"mode": "mission", "name": "Pit", "checkpoints": false, "objectives": [
		{"type": "waves", "id": "waves", "kinds": [foe], "first": 500.0, "break": 500.0, "count": 2, "grow": 0, "every": 0.1, "boss_every": 0, "start": 5000, "drop": 0.0, "plank": 10, "planks": 5},
		{"type": "reach", "id": "out", "text": "Get out", "wave": 2, "pay": 700, "boon": "double"}],
		"props": [{"boards": 0, "pos": [22.5, 0, 7.5], "yaw": 90}, {"sell": "trap", "wire": "zap", "price": 500, "for": 2.0, "rest": 1.0, "pos": [4.5, 0, 3.4]},
			{"sell": "upgrade", "price": 1000, "pos": [10.5, 0, 3.4]}, {"arc": true, "on": "zap", "pos": [13.5, 0, 13.5], "yaw": 90}]}
	d.set_ch(14, 4, 0, "X")
	if not await _start({"scene": "mission_scene", "level_data": d}):
		check("both are where the rounds are", false)
		return
	var s := PlayScene.here as MissionScene
	var w: WaveGame = s.director.objectives[0]
	await secs(0.5)
	w.begin(1, "blackout")
	await secs(1.0)
	for f: Enemy in w.alive():
		f.frozen = true
	var how: Dictionary = await there("horde")
	check("the lights go out for both", s.level.is_dark() and how.dark and how.round == "blackout")
	# boards
	var b := get_tree().get_first_node_in_group("boards") as Boards
	await _goes(Vector3(20.6, 0, 7.5))
	await there("board")
	check("the guest puts a plank up for both", await until(2.0, func() -> bool: return b.up == 1) and await until(1.0, func() -> bool: return how.score == 5000))
	await secs(0.6)
	how = await there("horde")
	check("and is paid for it (%d)" % how.score, how.up == 1 and how.score > 5000)
	var had: int = how.score
	b.struck(_me())
	await secs(0.6)
	check("one the host takes off is off for both", b.up == 0 and (await there("horde")).up == 0)
	# a trap
	await _goes(Vector3(4.5, 0, 4.8))
	await there("buy_at", ["trap"])
	check("the guest sets the trap off for both", await until(2.0, func() -> bool: return s.level.wires.is_on("zap")))
	await secs(0.4)
	how = await there("horde")
	check("and pays for it (%d)" % how.score, how.zap and how.score == had - 500)
	await secs(2.2)
	check("it stops for both", not s.level.wires.is_on("zap") and not (await there("horde")).zap)
	# the bench
	var gun := ""
	for k: String in Registry.weapon_order:
		if gun == "" and Tiers.next_mark(k) != "":
			gun = k
	if gun != "":
		await there("holds", [gun])
		await _goes(Vector3(10.5, 0, 4.8))
		await there("buy_at", ["upgrade"])
		await secs(0.6)
		how = await there("horde")
		check("the guest has a gun improved, and the host sees it: %s" % how.gun, how.gun == Tiers.next_mark(gun) and _them().weapons.right == how.gun)
		check("and pays for that", how.score == had - 1500)
	# elites, and what they drop
	for f: Enemy in w.alive():
		f.take_damage({"amount": 99999.0})
	w.begin(2, "elite")
	await until(3.0, func() -> bool: return w.coming.is_empty())
	await secs(0.5)
	for f: Enemy in w.alive():
		f.frozen = true
	how = await there("horde")
	check("the light is back", not s.level.is_dark() and not how.dark)
	check("both see the same elites (%d)" % how.elites, how.elites == w.alive().filter(func(f: Enemy) -> bool: return f.elite).size() and how.elites > 0)
	check("who falls last in a wave like that leaves something", s.boons.lying.size() == 1 and how.lying == 1)
	for k: int in s.boons.lying.keys():
		s.tell(&"_boon_gone", [k])
		s.boons.gone(k)
	s.boons.drop(Vector3(4.5, 0, 10.5), "fury")
	await secs(0.4)
	check("what's lying there is there for both", s.boons.lying.size() == 1 and (await there("horde")).lying == 1)
	await _goes(Vector3(4.5, 0, 10.5))
	await secs(0.5)
	how = await there("horde")
	check("one takes it, both have it", s.boons.on.has("fury") and how.on.has("fury") and how.lying == 0 and s.boons.lying.is_empty())
	# a goal
	had = how.score
	var mine := _me().score
	await _goes(Vector3(43.5, 0, 13.5))
	_put(_me(), Vector3(43.5, 0, 12.8))
	check("the way out is there from the second wave on, and it counts", await until(3.0, func() -> bool: return s.director.objectives[1].done))
	await secs(0.5)
	how = await there("horde")
	check("a goal pays both, and what comes with it is for both (%d, %d)" % [_me().score - mine, how.score - had], _me().score == mine + 700 and how.score == had + 700 and how.on.has("double") and s.boons.on.has("double"))
	await there("hurt", [99999.0])
	await until(2.0, func() -> bool: return _them().down)
	_me().iframe_t = 0.0
	_me().take_damage({"amount": 99999.0})
	check("and it ends for both", await until(4.0, func() -> bool: return s.director.finished))


# ------------------------------------------------------------------ Capture the Flag

func _flags() -> void:
	var d := LevelData.parse(YARD)
	d.meta = {"mode": "arena", "name": "Yard", "roof_default": false, "props": [{"flag": "red", "pos": [RED.x, 0, RED.z]}, {"flag": "blue", "pos": [BLUE.x, 0, BLUE.z]}]}
	if not await _start({"scene": "arena_scene", "level_data": d, "mode": "ctf", "bots": 0, "score_limit": 2, "time_limit": 300.0}):
		check("both are in the match", false)
		return
	var a := PlayScene.here as ArenaMatch
	check("one on each side", _me().team % 2 != _them().team % 2)
	var ours := _me().team % 2
	var homes := [RED, BLUE]
	_put(_me(), Vector3(25.5, 0, 4.5))
	await there("go", [homes[ours]])
	check("the guest takes the host's flag", await until(2.0, func() -> bool: return a.flags.flags[ours].how == "carried" and a.flags.flags[ours].by == other))
	await secs(0.2)
	var how: Dictionary = await there("match")
	check("the guest knows", how.flags[ours] == "carried")
	await there("go", [homes[1 - ours]])
	check("and brings it home", await until(2.0, func() -> bool: return a.flags.caps[1 - ours] == 1))
	await secs(0.3)
	how = await there("match")
	check("both count the same", how.caps == a.flags.caps and how.flags == ["home", "home"])
	await there("go", [Vector3(25.5, 0, 16.5)])
	await secs(2.5)
	await there("hurt", [99999.0, true])
	check("a kill is counted at both", await until(2.0, func() -> bool: return int(a.entries[1].kills) == 1) and (await there("match")).kills[1] == 1)
	check("and the guest is back after a while", await until(9.0, func() -> bool: return _them().is_alive() and _them().hp > 0.0))
	for i in 1:
		await there("go", [homes[ours]])
		await until(2.0, func() -> bool: return a.flags.flags[ours].how == "carried")
		await there("go", [homes[1 - ours]])
	check("the second one ends it", await until(3.0, func() -> bool: return a.over))
	await secs(0.3)
	check("for both", (await there("match")).over)


# ------------------------------------------------------------------ the last one standing

func _meadow(rules: Dictionary, n := 40) -> LevelData:
	var d := LevelData.blank(n, n, 1, ",")
	for i in n:
		for c: Vector2i in [Vector2i(i, 0), Vector2i(i, n - 1), Vector2i(0, i), Vector2i(n - 1, i)]:
			d.set_ch(c.x, c.y, 0, "#")
	for y in range(4, 38, 6):
		for x in range(4, 38, 6):
			d.set_ch(x, y, 0, "O")
	for x: int in [2, 14, 26, 37]:
		d.set_ch(x, 2, 0, "S")
	d.meta = {"mode": "arena", "name": "Meadow", "modes": ["royale", "royale_pairs"], "roof_default": false, "fence": true, "no_fall_damage": true, "royale": rules}
	return d


func _still(a: ArenaMatch) -> void:
	for id: int in a.entries:
		if a.entries[id].bot:
			a.body_of(id).brain.set("enabled", false)


## A machine that is loading a big level answers nobody for as long as that takes.
func _loading() -> void:
	Net.be_patient(true)
	_do.rpc_id(other, "sleep", [9.0])
	await secs(9.6)
	check("a guest who loads for nine seconds is waited for", Net.roster.has(other) and await there("sleep", [0.0]) == true)
	Net.be_patient(false)


## Bots nobody can see are numbers on the host (FarPlay), and whose eyes those are makes no difference.
func _far() -> void:
	if not await _start({"scene": "arena_scene", "level_data": _meadow({"from": "ground"}, 130), "mode": "royale", "bots": 2, "difficulty": 1}):
		check("both are on the big meadow", false)
		return
	var a := PlayScene.here as ArenaMatch
	_still(a)
	await secs(0.5)
	var b := a.body_of(ArenaMatch.BOT_ID)
	b.stand_still()
	b.global_position = Vector3(370, 0, 370)
	_put(a.body_of(ArenaMatch.BOT_ID + 1), Vector3(20, 0, 370))
	_put(_me(), Vector3(20, 0, 20))
	await there("go", [Vector3(40, 0, 20)])
	check("far from both a bot is numbers", await until(3.0, func() -> bool: return b.away))
	b.global_position = Vector3(350, 0, 360)
	await secs(1.2)
	var how: Array = await there("bot", [ArenaMatch.BOT_ID])
	check("the guest knows where it is all the same, and doesn't draw it", (how[0] as Vector3).distance_to(b.global_position) < 1.0 and not how[1])
	await there("go", [Vector3(330, 0, 350)])
	check("the guest comes near, and it's real on the host", await until(3.0, func() -> bool: return not b.away and b.visible))
	await secs(0.5)
	how = await there("bot", [ArenaMatch.BOT_ID])
	check("and there for the guest", how[1] and (how[0] as Vector3).distance_to(b.global_position) < 0.5)
	check("the other one still isn't", a.body_of(ArenaMatch.BOT_ID + 1).away)


## One drives and one sits beside them, on two machines (§4.14).
func _ride() -> void:
	var d := _meadow({"from": "ground"}, 60)
	for i in 8:
		d.meta.get_or_add("props", []).append({"prop": "try_car" if i == 0 else "try_bike", "pos": [24 + 12 * i, 0, 66], "yaw": 180})
	if not await _start({"scene": "arena_scene", "level_data": d, "mode": "royale_pairs", "bots": 2, "difficulty": 1, "vehicles": 0.5}):
		check("both are where the vehicles are", false)
		return
	var a := PlayScene.here as ArenaMatch
	check("half of the vehicles are there, and the same ones for both", a.level.vehicles.size() < 8 and a.level.vehicles.size() > 0 and await there("vehicles") == _parked(a))
	if not await _start({"scene": "arena_scene", "level_data": d, "mode": "royale_pairs", "bots": 2, "difficulty": 1, "vehicles": 1.0}):
		check("both are where the vehicles are", false)
		return
	a = PlayScene.here as ArenaMatch
	_still(a)
	for i in 2:
		a.body_of(ArenaMatch.BOT_ID + i).global_position = Vector3(170, 0, 12)
	await secs(0.5)
	var car := a.level.vehicles[0]
	var key := str(car.get_meta("key"))
	await there("go", [car.global_position + Vector3(2.4, 0, 0)])
	await until(3.0, func() -> bool: return _them().global_position.distance_to(car.global_position) < 4.0)
	await there("use", [key])
	await until(3.0, func() -> bool: return car.driver() == _them())
	await secs(0.4)
	check("the guest gets in, and both know who drives", car.driver() == _them() and (await there("ride", [key])).mine == 0)
	_put(_me(), car.global_position + Vector3(-2.4, 0, 0))
	await secs(0.2)
	car.interact(_me())
	check("the host gets in beside them", _me().ride.on == car and _me().ride.shoots())
	await secs(0.4)
	check("and sits there for the guest too", (await there("ride", [key]))["in"] == [other, 1])
	var from := car.global_position
	await there("keys", [Vector2(0, -1), []])
	await secs(2.0)
	await there("keys", [Vector2(0, 1), []])
	await secs(0.9)
	await there("keys", [Vector2.ZERO, ["jump"]])
	await secs(1.2)
	var how: Dictionary = await there("ride", [key])
	check("the guest drives, and the host goes along (%.0f m)" % from.distance_to(car.global_position), from.distance_to(car.global_position) > 8.0 and _me().global_position.distance_to(car.global_position) < 2.0)
	check("they agree where it is (%.2f m apart)" % (how.at as Vector3).distance_to(car.global_position), (how.at as Vector3).distance_to(car.global_position) < 0.5)
	Combat.apply(car, {"amount": 100.0, "kind": "bullet", "point": car.global_position + Vector3.UP * 0.5, "dir": Vector3.RIGHT})
	await secs(1.0)
	how = await there("ride", [key])
	check("and how much is left of it (%.0f of %.0f)" % [how.hp, car.hp], car.hp < car.max_hp() and absf(float(how.hp) - car.hp) < car.max_hp() / 30.0)
	await there("keys", [Vector2.ZERO, ["interact"]])
	check("the guest gets out for both", await until(3.0, func() -> bool: return car.driver() == null and _them().ride.on == null))
	await there("keys", [Vector2.ZERO, []])
	_take_over(_me()).held = ["jump"]
	await until(2.0, func() -> bool: return car.driver() == _me())
	_take_over(_me()).held = []
	await secs(0.4)
	check("then the host slides over", car.driver() == _me() and (await there("ride", [key]))["in"] == [1, -1])
	_me().iframe_t = 99.0
	car.explode()
	await secs(0.6)
	how = await there("ride", [key])
	check("a wreck is one for both, with nobody in it", car.wrecked and how.wreck and how["in"] == [-1, -1] and _me().ride.on == null)


# ------------------------------------------------------------------ out in space, each in a pod of their own

func _space() -> void:
	var d := LevelData.blank(20, 20, 1, "~")
	for y in range(7, 13):
		for x in range(7, 13):
			d.set_ch(x, y, 0, ",")
	d.set_ch(9, 9, 0, "S")
	d.set_ch(10, 9, 0, "S")
	d.meta = {"mode": "mission", "name": "Out there", "roof_default": false, "objectives": [{"type": "way_in", "id": "in", "text": "Get in"}],
		"props": [{"prop": "try_frame", "pos": [30, 20, 60], "yaw": 0, "crew": 1}, {"prop": "try_frame", "pos": [60, 20, 60], "yaw": 0, "crew": 2}, {"prop": "try_frame", "pos": [90, 20, 60], "yaw": 0, "crew": 3},
			{"prop": "try_crate", "pos": [59, 20, 50]}, {"panel": "lock", "pos": [45, 20, 20], "time": 0.8, "wire": "open"}, {"rip": "try_plate", "pos": [90, 20, 20], "time": 0.5, "wire": "ripped"},
			{"prop": "try_med", "pos": [60, 50, 60]}, {"cough": [4, 5], "pos": [200, 0, 0], "every": 5.0}],
		"space": {"radius": 300, "middle": [30, 0, 30], "weight": [[[30, 3, 30], [20, 6, 20]]], "dust": 0.0, "aboard": true, "hulls": [{"hull": "try_hull", "pos": [30, 20, -60]}],
			"ways": [{"id": "front", "name": "Front", "at": [30, 20, -64], "size": [26, 16, 20]}],
			"foes": [{"kind": "try_gun", "at": [60, 20, 0]}, {"kind": "try_drone", "at": [200, 120, 0], "crew": 2}, {"kind": "try_drone", "at": [220, 120, 0], "crew": 3}]}}
	if not await _start({"scene": "mission_scene", "level_data": d}):
		check("both are out in space", false)
		return
	var s := PlayScene.here as MissionScene
	var foes := get_tree().get_nodes_in_group("space_foe")
	for e: Enemy in foes:
		e.frozen = true
	check("there's a pod for each of them, and no more", s.level.vehicles.size() == 2)
	check("and as many guards as two should have", foes.size() == 2 and (await there("foes")).size() == 2)
	var mine := _me().ride.on as Exoframe
	var f := _them().ride.on as Exoframe
	check("both begin in one", mine != null and f != null and mine != f)
	if f == null or mine == null:
		return
	var key := str(f.get_meta("key"))
	var told := -1
	for i in 40:                                       # it's on its way
		told = (await there("ride", [key])).mine
		if told == 0:
			break
		await secs(0.1)
	check("the guest knows which is theirs", told == 0)
	# flying
	var from := f.global_position
	await there("keys", [Vector2(1, 0), []])
	await secs(0.8)
	await there("keys", [Vector2.ZERO, []])
	await secs(1.6)
	var how: Dictionary = await there("frame", [key])
	check("the guest flies, and the host sees it (%.0f m; %.2f m apart)" % [from.distance_to(f.global_position), (how.at as Vector3).distance_to(f.global_position)], from.distance_to(f.global_position) > 5.0 and (how.at as Vector3).distance_to(f.global_position) < 0.6 + f.velocity.length() * 0.12)      # it drifts on: what one sees is a moment old
	_take_over(_me()).held = ["jump"]
	await secs(0.5)
	_take_over(_me()).held = []
	await secs(1.2)
	how = await there("frame", [str(mine.get_meta("key"))])
	check("and the other way round", mine.global_position.y > 23.0 and (how.at as Vector3).distance_to(mine.global_position) < 0.6 + mine.velocity.length() * 0.12)
	# an arm
	var c := s.level.placed["prop:3"] as Drifter
	await there("frame_to", [key, Vector3(60, 20, 60)])
	await there("keys", [Vector2.ZERO, ["fire"]])
	check("what the guest grabs is in a claw for the host as well", await until(4.0, func() -> bool: return c.held != null and c.held.frame == f and c.global_position.distance_to(f.global_position) < 6.0))
	how = await there("frame", [key])
	check("the same thing at the guest's", how.holds == ["prop:3", ""])
	await there("keys", [Vector2.ZERO, []])
	check("and when it's thrown it flies, for both", await until(2.0, func() -> bool: return c.held == null and c.linear_velocity.length() > 15.0))
	await secs(0.4)
	var at: Vector3 = await there("where", ["prop:3"])
	check("to about the same place (%.1f m apart)" % at.distance_to(c.global_position), at.distance_to(c.global_position) < 6.0)
	c.linear_velocity = Vector3(0, 30, 0)
	# guns
	var gun: Enemy = null
	for e: Enemy in foes:
		if e.kind == "try_gun":
			gun = e
	var hp := gun.hp
	await there("keys", [Vector2.ZERO, ["frame_switch"]])
	await secs(0.2)
	await there("keys", [Vector2.ZERO, ["fire"]])
	var hurt := await until(4.0, func() -> bool: return gun.hp < hp - 20.0)
	await there("keys", [Vector2.ZERO, []])
	check("the host knows the guest has their guns out", f.armed)
	check("what the guest hits is hurt where it counts", hurt)
	hp = f.hp + f.shield
	gun.frozen = false
	gun.hp = gun.max_hp
	f.heard(3.0)
	var hit := await until(12.0, func() -> bool: return f.hp + f.shield < hp - 15.0)
	how = await there("frame", [key])
	check("a gun on a hull hits the guest's pod, and both know (%d, %d)" % [f.shield, how.shield], hit and absf(float(how.shield) - f.shield) < 30.0)
	gun.frozen = true
	gun.global_position = Vector3(300, 0, 0)
	# something to hack, and something to tear off
	await there("keys", [Vector2.ZERO, ["frame_switch"]])
	await secs(0.2)
	await there("keys", [Vector2.ZERO, []])
	await there("frame_to", [key, Vector3(45, 20, 32)])
	await there("keys", [Vector2.ZERO, ["fire"]])
	check("the guest's arm hacks a panel for everybody", await until(6.0, func() -> bool: return s.level.wires.is_on("open")))
	await there("keys", [Vector2.ZERO, []])
	await secs(0.5)
	await there("frame_to", [key, Vector3(90, 20, 32)])
	await there("keys", [Vector2.ZERO, ["aim"]])
	check("and tears a plate off", await until(6.0, func() -> bool: return s.level.wires.is_on("ripped")))
	await secs(1.0)
	how = await there("frame", [key])
	check("which is then in the same claw on both sides (%s)" % [how.holds], is_instance_valid(f.arms[1].thing) and how.holds[1] == str(f.arms[1].thing.get_meta("key", "?")))
	await there("keys", [Vector2.ZERO, []])
	# out of it
	await there("frame_to", [key, Vector3(60, 46, 60)])
	await there("keys", [Vector2.ZERO, ["frame_out"]])
	check("the guest climbs out, and floats for the host too", await until(3.0, func() -> bool: return f.driver() == null and _them().ride.on == null and _them().loose))
	await there("keys", [Vector2.ZERO, []])
	await there("hurt", [60.0])
	await there("use", ["prop:6"])
	await secs(0.4)
	check("a first aid box they use is gone for both", not is_instance_valid(s.level.placed.get("prop:6")) and await there("gone", ["prop:6"]))
	await there("go", [f.global_position + Vector3(2.6, 0, 0)])
	await secs(0.3)
	await there("use", [key])
	check("and gets back in", await until(3.0, func() -> bool: return f.driver() == _them()))
	check("both hear the old engine at the same time", absf(float(await there("clock")) - s.level.wires.time()) < 0.5)
	# shot down, and in on foot
	mine.place(Vector3(30, 20, -58), 0.0)
	mine.velocity = Vector3.ZERO
	await secs(0.5)
	check("one of them being in isn't enough yet", not s.director.finished and (s.director.objectives[0] as WayIn).way.get("id", "") == "front")
	f.explode()
	await secs(0.6)
	how = await there("frame", [key])
	check("a pod that's shot to pieces is a wreck for both, and its pilot lives", f.wrecked and how.wreck and _them().is_alive() and _them().ride.on == null)
	await there("go", [Vector3(30, 18, -62)])
	check("when the other one floats in as well, it's done", await until(4.0, func() -> bool: return s.director.finished))
	await secs(0.5)
	check("for both of them", (await there("mission")).finished)


## Inside something big, together: doors, what waits for power, a keeper with its plates, and the airlock.
func _deep() -> void:
	var d := LevelData.blank(20, 20, 1, "~")
	for y in range(7, 13):
		for x in range(7, 13):
			d.set_ch(x, y, 0, ",")
	d.set_ch(9, 9, 0, "S")
	d.set_ch(10, 9, 0, "S")
	var plates := ["over", "under", "left", "right"].map(func(w: String) -> Dictionary: return {"rip": "try_plate", "pos": [30, 20, -240], "rides": "boss", "side": w, "time": 0.4, "hp": 100, "shoots": true, "wire": "plate_" + w})
	d.meta = {"mode": "mission", "name": "Deep in", "roof_default": false, "objectives": [{"type": "switch", "id": "dock", "text": "Dock", "wire": "docked"}],
		"props": [{"prop": "try_frame", "pos": [30, 20, 60], "yaw": 0, "crew": 1}, {"prop": "try_frame", "pos": [60, 20, 60], "yaw": 0, "crew": 2},
			{"hatch": [10, 10], "pos": [30, 20, -103], "near": 14}, {"dock": 12, "pos": [100, 20, 20], "on": "free", "wire": "docked"}] + plates,
		"space": {"radius": 500, "middle": [30, 0, 30], "weight": [[[30, 3, 30], [20, 6, 20]]], "dust": 0.0, "aboard": true, "hulls": [{"hull": "try_den", "pos": [30, 20, -120]}],
			"foes": [{"kind": "try_drone", "at": [30, 20, -155], "on": "lights", "hunts": true}, {"kind": "try_keeper", "at": [30, 20, -240], "tag": "boss", "on": "up", "racks": [[60, 20, -260]], "hunts": true}]}}
	if not await _start({"scene": "mission_scene", "level_data": d}):
		check("both are at the den", false)
		return
	var s := PlayScene.here as MissionScene
	var mine := _me().ride.on as Exoframe
	var f := _them().ride.on as Exoframe
	var key := str(f.get_meta("key"))
	var drone: SpaceFoe = null
	var boss: SpaceKeeper = null
	for e: SpaceFoe in get_tree().get_nodes_in_group("space_foe"):
		if e is SpaceKeeper:
			boss = e
		else:
			drone = e
	var id := PlayScene.id_of(boss)
	var how: Dictionary = await there("deep", [id])
	check("the guest's keeper wears its plates, and sleeps", how.plates == 4 and how.dormant and boss.shell.size() == 4)
	await there("frame_to", [key, Vector3(30, 20, -94)])
	var door: SpaceDoor = null
	for n: Variant in s.level.placed.values():
		if n is SpaceDoor:
			door = n
	var opens := await until(4.0, func() -> bool: return door.is_open())
	for i in 20:                                     # each side slides its own
		how = await there("deep", [id])
		if how.door:
			break
		await secs(0.1)
	check("a door opens for the guest, for both", opens and how.door)
	await secs(0.5)
	check("where one has been is on the other's map", s.level.space.halls.known.size() >= 1 and (await there("deep", [id])).known >= 1)
	s.level.wires.turn("lights", true)
	await secs(0.5)
	check("what had no power wakes for both", not drone.dormant and not (await there("deep", [PlayScene.id_of(drone)])).dormant)
	drone.go_off()
	await there("frame_to", [key, Vector3(30, 20, -196)])
	mine.place(Vector3(44, 20, -196), 0.0)
	mine.velocity = Vector3.ZERO
	s.level.wires.turn("up", true)
	var seen := {}
	for i in 90:
		await secs(0.1)
		f.hp = 400.0
		mine.hp = 400.0
		how = await there("deep", [id])
		if boss._beam.is_on() and how.beam:
			seen["beam"] = true
		if int(how.shots) > 0:
			seen["volley"] = true
		if seen.size() == 2:
			break
	check("its beam and its rockets are there for the guest (%s)" % [seen.keys()], seen.size() == 2)
	boss.frozen = true
	boss.shell[0].torn(null)
	await secs(0.5)
	how = await there("deep", [id])
	check("a plate that comes off is off for both", boss._plates() == 3 and how.plates == 3)
	for t: TearOff in boss.shell.duplicate():
		t.torn(null)
	await secs(0.6)
	how = await there("deep", [id])
	check("and when it's bare, both see that", boss.bared and how.bared)
	boss.frozen = false
	for i in 30:
		if not is_instance_valid(boss) or boss.state == "dead":
			break
		boss.take_damage({"amount": 300.0, "point": boss.global_position, "dir": Vector3.FORWARD, "kind": "energy"})
		await secs(0.15)
	await secs(6.0)
	check("it's gone for both", not is_instance_valid(boss) and (await there("deep", [id])).gone)
	for e in get_tree().get_nodes_in_group("space_foe"):
		e.queue_free()
	s.level.wires.turn("free", true)
	mine.hp = 400.0
	mine.place(Vector3(100, 20, 27), 0.0)
	mine.velocity = Vector3.ZERO
	await secs(2.0)
	check("one of them at the airlock waits for the other", not s.level.wires.is_on("docked"))
	await there("frame_to", [key, Vector3(103, 20, 40)])
	var there_ := await until(6.0, func() -> bool: return s.level.wires.is_on("docked") and s.director.finished)
	check("with both there it has them, and it's done (%.0f and %.0f m off%s)" % [mine.global_position.distance_to(Vector3(100, 20, 24)), f.global_position.distance_to(Vector3(100, 20, 24)), ", a wreck" if f.wrecked else ""], there_)
	await secs(0.5)
	check("for the guest too", (await there("mission")).finished)


## Through an airlock together, and then on foot: a boss with pieces to shoot off.
func _aboard() -> void:
	var d := LevelData.blank(30, 24, 3, "~")
	for y in range(5, 17):
		for x in range(5, 24):
			d.set_ch(x, y, 2, "#" if x in [5, 23] or y in [5, 16] else ".")
	d.set_ch(7, 10, 2, "S")
	d.set_ch(7, 12, 2, "S")
	d.meta = {"mode": "mission", "name": "Going aboard", "roof_default": false, "objectives": [{"type": "switch", "id": "dock", "text": "Dock", "wire": "docked"}, {"type": "boss", "id": "boss", "text": "Win", "tag": "boss", "stage": 2}],
		"props": [{"prop": "try_frame", "pos": [30, 20, -60], "yaw": 0, "crew": 1}, {"prop": "try_frame", "pos": [60, 20, -60], "yaw": 0, "crew": 2},
			{"dock": 12, "pos": [45, 20, -120], "wire": "docked", "inside": [25.5, 9.0, 31.5], "facing": -90.0}],
		"space": {"radius": 500, "middle": [30, 0, 0], "dust": 0.0, "aboard": true, "weight": [[[43.5, 11, 33], [57, 8, 36]]]}}
	if not await _start({"scene": "mission_scene", "level_data": d}):
		check("both are outside", false)
		return
	var s := PlayScene.here as MissionScene
	var mine := _me().ride.on as Exoframe
	var f := _them().ride.on as Exoframe
	mine.place(Vector3(44, 20, -113), 0.0)
	mine.velocity = Vector3.ZERO
	await there("frame_to", [str(f.get_meta("key")), Vector3(48, 20, -110)])
	check("the airlock takes both of them in", await until(12.0, func() -> bool: return _me().ride.on == null and _them().ride.on == null and _me().global_position.y < 12.0 and _them().global_position.y < 12.0))
	await until(6.0, func() -> bool: return s.level.wires.is_on("docked"))
	await secs(0.8)
	var how: Dictionary = await there("stands_on")
	check("beside each other, on their feet, on both sides", how.floor and _me().is_on_floor() and how.ride == false and (how.at as Vector3).distance_to(_me().global_position) < 4.0
		and (how.at as Vector3).distance_to(_them().global_position) < 0.5 and (how.at as Vector3).distance_to(_me().global_position) > 0.6)
	check("it counts as done for both", s.director.stage == 2 and (await there("mission")).stage == 2)
	var boss := Enemy.create("try_shell", {"tag": "boss"})
	boss.position = Vector3(55.5, 9.1, 31.5)
	s.level.entities.add_child(boss)
	await until(3.0, func() -> bool: return PlayScene.id_of(boss) >= 0)
	await secs(0.6)
	var id := PlayScene.id_of(boss)
	how = await there("shell", [id])
	check("a boss's plates are on for the guest as well", how.left == 2 and boss.plates_left() == 2)
	boss.take_damage({"amount": 1.0, "source": _me(), "point": boss.aim_point(), "dir": Vector3.RIGHT})
	var saw := {}
	for i in 100:
		await secs(0.1)
		_me().hp = _me().max_hp
		how = await there("shell", [id])
		if how.beam:
			saw["beam"] = true
		if int(how.shots) > 0:
			saw["seekers"] = true
		if saw.size() == 2:
			break
	check("they see its beam and its rockets (%s)" % [saw.keys()], saw.size() == 2)
	boss.stun(60.0)
	await there("hit_plate", [id, 0, 500.0])
	check("a plate the guest shoots off is off for both", await until(3.0, func() -> bool: return boss.plates_left() == 1))
	await secs(0.4)
	how = await there("shell", [id])
	check("and not the other one", how.left == 1 and boss.plates[0].gone and not boss.plates[1].gone and how.first)
	boss.lose_plate(1)
	await secs(0.6)
	how = await there("shell", [id])
	check("bare, for both", boss.stripped and how.stripped and how.left == 0)
	boss.take_damage({"amount": 99999.0, "point": boss.aim_point(), "dir": Vector3.RIGHT})
	check("and with that it's won", await until(4.0, func() -> bool: return s.director.finished))
	await secs(0.5)
	check("for the guest too", (await there("mission")).finished)


func _parked(a: ArenaMatch) -> Array:
	return a.level.vehicles.map(func(v: Vehicle) -> String: return str(v.get_meta("key")))


func _royale() -> void:
	if not await _start({"scene": "arena_scene", "level_data": _meadow({"height": 45, "flight": 14}), "mode": "royale", "bots": 2, "difficulty": 1}):
		check("both are in the battle royale", false)
		return
	var a := PlayScene.here as ArenaMatch
	var g := a.royale
	_still(a)
	await secs(0.5)
	var how: Dictionary = await there("royale")
	var off := INF
	for i in 12:                      # the host says what time it is every two seconds: until then the guest is a moment behind
		off = (how.ship as Vector3).distance_to(g.ship.position)
		if off < 3.0:
			break
		await secs(0.25)
		how = await there("royale")
	check("both see the same ring", how.stages == str(g.ring.stages))
	check("the same airship (%.1f m off)" % off, off < 3.0)
	check("and the same things lying about (%d, and %d here)" % [how.lies.size(), _lying(a).size()], how.lies.size() > 20 and how.lies == _lying(a))
	check("the guest hangs under it for both", how.dive == SkyDive.ABOARD and await until(2.0, func() -> bool: return _them().dive.how == SkyDive.ABOARD and _them().global_position.distance_to(g.ship.position) < 14.0))
	await until(8.0, func() -> bool: return not g.ship.closed)
	await secs(0.4)
	await there("fall")
	check("the host sees the guest fall", await until(2.0, func() -> bool: return _them().dive.how == SkyDive.FALLING))
	_me().dive.fall()
	check("and hang from a canopy", await until(6.0, func() -> bool: return _them().dive.how == SkyDive.GLIDING and is_instance_valid(_them().dive._canopy)))
	check("and come down", await until(12.0, func() -> bool: return _them().dive.how == SkyDive.NONE))
	await until(12.0, func() -> bool: return _me().dive.how == SkyDive.NONE)
	var guns := get_tree().get_nodes_in_group("pickup").filter(func(p: Pickup) -> bool: return p.kind == "weapon" and p.visible)
	var gun := ""
	if not guns.is_empty():
		var key := str(guns[0].get_meta("key"))
		gun = guns[0].id
		await there("go", [guns[0].global_position])
		check("what the guest takes is gone for the host", await until(3.0, func() -> bool: return not _lying(a).has(key)))
	await secs(1.0)
	await there("hurt", [99999.0, true])
	check("the guest is out, last of four, and the host has a kill", await until(3.0, func() -> bool: return a.entries[other].has("out")) and int(a.entries[other].place) == 4 and int(a.entries[1].kills) == 1)
	await secs(0.5)
	how = await there("royale")
	check("both see what the guest has left", how.lies == _lying(a) and how.lies.any(func(k: String) -> bool: return k.begins_with("spill")) and (gun == "" or how.spilled.has(gun)))
	check("the guest knows the place", how.place == 4 and how.left == 3)
	await secs(2.5)
	how = await there("royale")
	check("and watches the others: %s" % how.screen, how.screen == "4th of 4" and how.watching)
	for i in 2:
		var b := a.body_of(ArenaMatch.BOT_ID + i)
		b.iframe_t = 0.0
		b.take_damage({"amount": 99999.0, "source": _me()})
		await secs(0.3)
	how = await there("royale")
	how.screen = Lang.t(how.screen)
	check("the host has won, and both know: %s" % how.screen, a.over and g.won() and how.over and how.screen == "%s wins" % a.entries[1].name)
	# two and two
	if not await _start({"scene": "arena_scene", "level_data": _meadow({"from": "ground"}), "mode": "royale_pairs", "bots": 2, "difficulty": 1}):
		check("both are in the pairs", false)
		return
	a = PlayScene.here as ArenaMatch
	_still(a)
	check("the two of them are a pair", a.entries[1].team == a.entries[other].team and a.royale.sides_left() == 2)
	await secs(0.5)
	await there("hurt", [99999.0])
	check("the guest is down, not out", await until(3.0, func() -> bool: return _them().down) and not a.entries[other].has("out") and (await there("royale")).left == 4)
	_put(_me(), _them().global_position + Vector3(1.2, 0, 0))
	await secs(0.2)
	_take_over(_me()).held = ["interact"]
	_me().help(_them())
	check("the host helps the guest up", await until(6.0, func() -> bool: return not _them().down and _them().is_alive()))
	_take_over(_me()).held = []
	await there("hurt", [99999.0])
	await until(3.0, func() -> bool: return _them().down)
	_me().iframe_t = 0.0
	_me().take_damage({"amount": 99999.0})
	check("both on the floor: the bots have won", await until(4.0, func() -> bool: return a.over) and not a.royale.won())
	await secs(0.4)
	how = await there("royale")
	how.screen = Lang.t(how.screen)
	check("for the guest too: %s" % how.screen, how.over and how.place == 2 and how.screen.ends_with("win"))


## The names of what lies about.
func _lying(a: ArenaMatch) -> Array:
	var out := get_tree().get_nodes_in_group("pickup").filter(func(p: Pickup) -> bool: return a.is_ancestor_of(p) and p.visible and not p.is_queued_for_deletion()).map(func(p: Pickup) -> String: return str(p.get_meta("key", "?")))
	out.sort()
	return out


# ------------------------------------------------------------------ the guest

func _be_the_guest() -> void:
	port = int(Game.args.get("port", 0))
	for i in 20:
		if Net.is_online():
			break
		Net.join("127.0.0.1", port)
		await until(1.5, Net.is_online)
	Net.disconnected.connect(func() -> void:
		await secs(0.5)
		var said := FileAccess.open(OS.get_user_data_dir().path_join("net_test_%d.txt" % port), FileAccess.WRITE)
		said.store_string(_screen())
		said.close()
		get_tree().quit())
	await secs(170.0)
	get_tree().quit(1)


@rpc("any_peer", "reliable")
func _do(what: String, args: Array) -> void:
	var a: Variant = await Callable(self, "g_" + what).callv(args)
	_answered.rpc_id(1, a)


func _screen() -> String:
	return HUD.current.ended if HUD.current else ""


func g_ready() -> bool:
	await until(10.0, func() -> bool: return _me() != null)
	_take_over(_me())
	return true


func g_mission() -> Dictionary:
	var s := PlayScene.here as MissionScene
	var p := _me()
	return {"players": s.people().size(), "begun": s.begun, "name": s.data.meta.get("name", ""), "hp": p.hp, "max_hp": p.max_hp, "kills": p.kills, "score": p.score, "keys": p.keys.size(),
		"objectives": s.director.objectives.map(func(o: ObjectiveBase) -> String: return o.progress_text()), "wires": s.level.wires.all_on(), "finished": s.director.finished, "stage": s.director.stage,
		"wave": s._wave_now(), "screen": _screen()}


func g_sky() -> Dictionary:
	var l := PlayScene.here.level
	return {"weather": l.weather.kind, "warmth": _me().survival.warmth, "lit": (l.placed["prop:0"] as Prop)._fire.lit}


func g_light() -> void:
	(PlayScene.here.level.placed["prop:0"] as Prop)._fire.interact(_me())


func g_copies() -> Dictionary:
	var up := get_tree().get_nodes_in_group("decoy").filter(func(d: Decoy) -> bool: return d.is_alive())
	return {"alive": up.size(), "keys": up.map(func(d: Decoy) -> String: return d.key), "fists": not get_tree().root.find_children("*", "FistStorm", true, false).is_empty()}


func g_pop() -> void:
	for d: Decoy in get_tree().get_nodes_in_group("decoy"):
		if d.is_alive():
			d.take_damage({"amount": 5.0})
			return


func g_match() -> Dictionary:
	var a := PlayScene.here as ArenaMatch
	var kills := {}
	for id: int in a.entries:
		kills[id] = int(a.entries[id].kills)
	return {"caps": a.flags.caps, "flags": a.flags.flags.map(func(f: Dictionary) -> String: return f.how), "over": a.over, "kills": kills}


func g_royale() -> Dictionary:
	var a := PlayScene.here as ArenaMatch
	var g := a.royale
	return {"stages": str(g.ring.stages), "ship": g.ship.position if g.ship else Vector3.ZERO, "lies": _lying(a), "dive": _me().dive.how, "place": int(a.entries[a.local_id].get("place", 0)), "left": g.still_in().size(),
		"spilled": get_tree().get_nodes_in_group("pickup").filter(func(p: Pickup) -> bool: return str(p.get_meta("key", "")).begins_with("spill")).map(func(p: Pickup) -> String: return p.id),
		"over": a.over, "screen": _screen(), "watching": g.watch != null and is_instance_valid(g.watch.who)}


func g_vehicles() -> Array:
	return _parked(PlayScene.here as ArenaMatch)


func g_ride(key: String) -> Dictionary:
	var v := PlayScene.here.level.placed[key] as Vehicle
	return {"mine": _me().ride.seat if _me().ride.on == v else -1, "in": v.riders.map(func(p: Variant) -> int: return PlayScene.id_of(p) if is_instance_valid(p) else -1), "at": v.global_position, "hp": v.hp, "wreck": v.wrecked}


func g_frame(key: String) -> Dictionary:
	var f := PlayScene.here.level.placed[key] as Exoframe
	return {"at": f.global_position, "shield": f.shield, "hp": f.hp, "wreck": f.wrecked, "armed": f.armed,
		"holds": f.arms.map(func(a: FrameArm) -> String: return str(a.thing.get_meta("key", "")) if is_instance_valid(a.thing) else "")}


func g_deep(id: int) -> Dictionary:
	var e := PlayScene.here.anybody(id) as SpaceFoe
	var k := e as SpaceKeeper
	var l := PlayScene.here.level
	if _me().ride.on is Exoframe:                 # nobody dies of this
		(_me().ride.on as Exoframe).hp = 400.0
	return {"gone": e == null or not e.is_alive(), "dormant": e != null and e.dormant, "plates": k._plates() if k else 0, "bared": k != null and k.bared, "beam": k != null and k._beam.visible,
		"shots": _in_the_air()[0], "door": l.placed.values().any(func(n: Variant) -> bool: return n is SpaceDoor and (n as SpaceDoor).is_open()), "known": l.space.halls.known.size()}


func g_stands_on() -> Dictionary:
	return {"at": _me().global_position, "floor": _me().is_on_floor(), "ride": _me().ride.on != null}


func g_shell(id: int) -> Dictionary:
	var e := PlayScene.here.anybody(id) as Enemy
	_me().hp = _me().max_hp
	if e == null:
		return {"left": -1, "beam": false, "shots": 0, "stripped": false, "first": false}
	return {"left": e.plates_left(), "beam": e._beam != null and e._beam.shows(), "shots": _in_the_air()[0], "stripped": e.stripped, "first": e.plates[0].gone}


func g_hit_plate(id: int, n: int, amount: float) -> void:
	var e := PlayScene.here.anybody(id) as Enemy
	Combat.apply(e.plates[n], {"amount": amount, "source": _me(), "point": e.plates[n].global_position, "dir": Vector3.RIGHT})


## Puts the pod they're in somewhere, its nose to the north.
func g_frame_to(key: String, at: Vector3) -> void:
	var f := PlayScene.here.level.placed[key] as Exoframe
	f.velocity = Vector3.ZERO
	f.look = Vector2.ZERO
	f.spin = Vector3.ZERO
	f.place(at, 0.0)
	await secs(0.3)


func g_where(key: String) -> Vector3:
	return (PlayScene.here.level.placed[key] as Node3D).global_position


func g_gone(key: String) -> bool:
	return not is_instance_valid(PlayScene.here.level.placed.get(key))


func g_clock() -> float:
	return PlayScene.here.level.wires.time()


func g_keys(move: Vector2, held: Array) -> void:
	var h := _take_over(_me())
	h.move = move
	h.held = held


func g_bot(id: int) -> Array:
	var p := PlayScene.here.body_of(id)
	return [p.global_position, p.visible]


func g_sleep(t: float) -> bool:
	OS.delay_msec(int(t * 1000.0))
	return true


func g_fall() -> void:
	_me().dive.fall()


func _foe() -> Enemy:
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		if e.is_alive():
			return e
	return null


func g_foes() -> Array:
	return get_tree().get_nodes_in_group("enemy").filter(func(e: Enemy) -> bool: return e.is_alive()).map(func(e: Enemy) -> Array: return [e.global_position, e.kind, e.hp])


## Things in the air: [all of them, those that are only a picture].
func _in_the_air() -> Array:
	var all := get_tree().get_nodes_in_group("projectile")
	return [all.size(), all.filter(func(p: Projectile) -> bool: return p.harmless).size()]


func _throw(p: ForgePlayer) -> void:
	Projectile.spawn(p, p.head.global_position + Vector3.UP * 0.6, Vector3.UP, SLOW, p, 0.0)


func g_air() -> Array:
	return _in_the_air()


func g_throw() -> void:
	_throw(_me())


func g_hit(amount: float) -> bool:
	var e := _foe()
	if e:
		_me()._on_hit_result(e, Combat.apply(e, {"amount": amount, "source": _me(), "point": e.global_position + Vector3.UP * 0.8, "dir": Vector3.FORWARD, "kind": "bullet"}))
	return e != null


func g_hurt(amount: float, by_host := false) -> void:
	_me().iframe_t = 0.0
	_me().take_damage({"amount": amount, "source": PlayScene.here.body_of(1)} if by_host else {"amount": amount})


func g_bleed() -> void:
	_me().down_t = 0.05


func g_help(at: Vector3) -> void:
	_put(_me(), at + Vector3(1.2, 0, 0))
	await secs(0.2)
	var h := _take_over(_me())
	h.held = ["interact"]
	_me().help(PlayScene.here.body_of(1))
	await until(4.0, func() -> bool: return not PlayScene.here.body_of(1).down)
	h.held = []


func g_go(at: Vector3) -> void:
	_put(_me(), at)
	await secs(0.15)


func g_use(key: String) -> void:
	_me()._use(PlayScene.here.level.placed[key])


func g_buy() -> void:
	_me()._use(get_tree().get_first_node_in_group("buy_spot"))


func g_buy_at(sell: String) -> void:
	for b: BuySpot in get_tree().get_nodes_in_group("buy_spot"):
		if b.sell == sell:
			_me()._use(b)


func g_board() -> void:
	_me()._use(get_tree().get_first_node_in_group("boards"))


func g_holds(gun: String) -> void:
	_me().weapons.give(gun, true)
	_me().weapons.to_hand(gun)


## What there is to know of a game in waves.
func g_horde() -> Dictionary:
	var s := PlayScene.here as MissionScene
	return {"dark": s.level.is_dark(), "round": s.director.round_id, "score": _me().score, "up": (get_tree().get_first_node_in_group("boards") as Boards).up, "zap": s.level.wires.is_on("zap"),
		"gun": _me().weapons.right, "elites": get_tree().get_nodes_in_group("enemy").filter(func(e: Enemy) -> bool: return e.is_alive() and e.elite).size(), "lying": s.boons.lying.size(), "on": s.boons.on.keys()}


func g_stands(key: String) -> bool:
	var n: Variant = PlayScene.here.level.placed.get(key)
	return is_instance_valid(n) and not (n as Node).is_queued_for_deletion()


func g_reads() -> String:
	await secs(0.3)
	for n in get_tree().root.find_children("*", "LobbyUI", true, false):
		return (n as LobbyUI)._what.text
	return ""


func g_lobby() -> bool:
	return PlayScene.here == null and Net.is_online() and get_tree().current_scene.scene_file_path.ends_with("main_menu.tscn")
