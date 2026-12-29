extends Node3D
## Scripted checks for games in waves (BERT-FORGE §7.14): who comes, what pays, what can be bought, doors that cost points,
## and being helped up again.
##   godot --path . res://forge/tools/waves_test.tscn [-- --only=lineup,shop,points,game,down,sample]
## It brings its own levels, so it says the same in every game; only "sample" is the sample's.

const HALL := """
##############
#......#.....#
#.S....#...W.#
#......D.....#
#......#.....#
#.W....#.....#
##############
"""

var results := []
var scene: MissionScene
var player: ForgePlayer
var foe := ""


## Holds the keys it's told to.
class Hands:
	extends ActorBrain
	var held := []
	var tapped := []

	func think(input: ActorInput, _real: float) -> void:
		for b in ActorInput.BUTTONS:
			input.set_held(b, held.has(b) or tapped.has(b))
		tapped = []
		input.move = Vector2.ZERO
		input.look = Vector2.ZERO
		input.commit()


func _ready() -> void:
	foe = TestKit.enemy()
	var only := str(Game.args.get("only", "")).split(",", false)
	for part: Array in [["lineup", _lineup], ["shop", _shop], ["points", _points], ["game", _game], ["recover", _recover], ["down", _down], ["sample", _sample]]:
		if only.is_empty() or only.has(part[0]):
			await (part[1] as Callable).call()
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("waves test: %d checks, %d failed" % [results.size(), fails])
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


func _clear() -> void:
	if is_instance_valid(scene):
		scene.queue_free()
		await frames(3)
	get_tree().paused = false


func _play(params: Dictionary) -> void:
	await _clear()
	Game.params = params
	scene = (load("res://game/scenes/mission.tscn") as PackedScene).instantiate()
	add_child(scene)
	await frames(4)
	player = scene.player
	player.brain.queue_free()
	player.brain = Hands.new()
	player.brain.body = player
	player.add_child(player.brain)


## The hall above, in waves by these rules, with these things in "props".
func _stage(rules := {}, props := [], meta := {}, params := {}) -> void:
	var d := LevelData.parse(HALL)
	d.meta = ({"mode": "mission", "name": "Waves", "checkpoints": false, "props": props, "objectives": [({"type": "waves", "id": "waves", "kinds": [foe], "first": 0.3, "break": 0.5,
		"count": 2, "grow": 1, "every": 0.1, "boss_every": 0} as Dictionary).merged(rules, true)]} as Dictionary).merged(meta, true)
	d.set_opts(7, 3, 0, {"on": "gate"})
	await _play(({"level_data": d, "from_editor": true, "runner": TestKit.hero()} as Dictionary).merged(params, true))


func _hands() -> Hands:
	return player.brain as Hands


func _waves() -> WaveGame:
	for o: ObjectiveBase in scene.director.objectives:
		if o is WaveGame:
			return o
	return null


func _foes() -> Array:
	return get_tree().get_nodes_in_group("enemy").filter(func(e: Enemy) -> bool: return e.is_alive())


func _spot(sell: String) -> BuySpot:
	for b: BuySpot in get_tree().get_nodes_in_group("buy_spot"):
		if b.sell == sell and not b.is_queued_for_deletion():
			return b
	return null


# ------------------------------------------------------------------ who comes

func _lineup() -> void:
	var r := WaveGame.rules_of({"kinds": [foe], "count": 6, "grow": 2, "players": 0.5, "health": 0.1, "most": 20})
	var one := WaveGame.line_up(r, 1).size()
	var five := WaveGame.line_up(r, 5).size()
	check("the fifth wave is bigger than the first (%d, %d)" % [one, five], one >= 1 and five > one)
	check("two players get more of them", WaveGame.line_up(r, 5, 2).size() > five)
	check("but never more than there may be", WaveGame.line_up(r, 90, 4).size() == 20)
	check("later ones are tougher", is_equal_approx(WaveGame.line_up(r, 1)[0].hp, 1.0) and is_equal_approx(WaveGame.line_up(r, 11)[0].hp, 2.0))
	var ids := Registry.enemies.keys()
	var other: String = ids[1] if ids[0] == foe else ids[0]
	var late := r.merged({"kinds": [foe, {"kind": other, "from": 4, "share": 50}]}, true)
	var who := func(n: int) -> Array: return WaveGame.line_up(late, n).map(func(c: Dictionary) -> String: return c.kind)
	check("a kind stays away until its wave", not who.call(3).has(other) and who.call(4).has(other))
	var boss := r.merged({"bosses": [other], "boss_every": 3}, true)
	var n_boss := func(n: int) -> int: return WaveGame.line_up(boss, n).filter(func(c: Dictionary) -> bool: return c.kind == other).size()
	check("a boss every third wave", n_boss.call(2) == 0 and n_boss.call(3) == 1 and n_boss.call(6) == 1)
	check("no kinds that this game has: nobody, and no crash", WaveGame.line_up(r.merged({"kinds": ["nobody_at_all"]}, true), 3).is_empty())


# ------------------------------------------------------------------ buying

func _shop() -> void:
	var guns := Registry.weapon_order.filter(func(k: String) -> bool: return Registry.weapon(k).get("mag", 0) > 0 and str(Registry.weapon(k).get("ammo", "")) != "")
	await _stage({"first": 500.0, "start": 100})
	var gun := ""
	for g: String in guns:
		if not player.weapons.owned.has(g):
			gun = g
			break
	var props := [{"sell": "ammo", "pos": [7.5, 0, 3.4]}, {"sell": "health", "pos": [10.5, 0, 3.4]}, {"sell": "armor", "pos": [13.5, 0, 3.4]},
		{"sell": "random", "pos": [7.5, 0, 17.5]}, {"sell": "wire", "wire": "gate", "price": 200, "pos": [20.5, 0, 14.5]}]
	if gun != "":
		props.append({"sell": "weapon", "id": gun, "price": 300, "pos": [4.5, 0, 3.4]})
	await _stage({"first": 500.0, "start": 100}, props)
	check("everybody has something to begin with", player.score == 100)
	var gate := _spot("wire")
	gate.interact(player)
	check("too little for the gate", player.score == 100 and not scene.level.wires.is_on("gate") and gate.interact_prompt(player).contains("you have 100"))
	player.earn(2000)
	await secs(0.6)
	var inside := LevelData.cell_center(10, 3, 0)
	check("nobody comes out of a place that can't be reached", not scene.level.reachable(inside, player.global_position))
	gate.interact(player)
	await secs(0.3)
	check("200 for the gate, and it's gone", player.score == 1900 and scene.level.wires.is_on("gate") and not gate.works() and gate.interact_prompt(player) == "")
	check("the way is open", scene.level.reachable(inside, player.global_position))
	player.hp = 20.0
	_spot("health").interact(player)
	check("patched up", is_equal_approx(player.hp, player.max_hp) and player.score == 1900 - BuySpot.PRICES.health)
	var had := player.score
	await secs(0.6)
	_spot("health").interact(player)
	check("and not twice", player.score == had)
	_spot("armor").interact(player)
	check("a vest", is_equal_approx(player.armor, 100.0) and player.score == had - BuySpot.PRICES.armor)
	if gun != "":
		var rack := _spot("weapon")
		player.score = 1000
		rack.interact(player)
		check("a gun off the wall", player.weapons.owned.has(gun) and player.score == 700)
		player.weapons.reserve[Registry.weapon(gun).ammo] = 0
		await secs(0.6)
		rack.interact(player)
		check("then its ammunition, for half", player.weapons.reserve[Registry.weapon(gun).ammo] > 0 and player.score == 550)
	else:
		print("SKIP  the gun off the wall: this game has none to buy")
	player.score = 5000
	var owned := player.weapons.owned.size()
	if BuySpot._unowned(player).is_empty():
		print("SKIP  the lucky dip: this game has no other gun")
	else:
		_spot("random").interact(player)
		check("something from the lucky dip", player.weapons.owned.size() == owned + 1)
	var perks := Registry.perks
	Registry.perks = perks.duplicate()
	Registry.perks["test_perk"] = {"name": "Test", "price": 700, "add": {"hp": 50}, "mult": {"speed": 0.5}}
	var hp := player.max_hp
	var speed := float(player.profile.get("speed", 1.0))
	player.give_perk("test_perk")
	player.give_perk("test_perk")
	check("a perk works at once, and once", is_equal_approx(player.max_hp, hp + 50.0) and is_equal_approx(player.hp, player.max_hp) and float(player.profile.get("speed", 1.0)) > speed * 1.4)
	player.lose_perks()
	check("and can be lost again", is_equal_approx(player.max_hp, hp) and player.perks.is_empty())
	Registry.perks = perks
	var d := LevelData.parse(HALL)
	d.meta = {"objectives": [{"type": "waves"}]}
	check("a buying point that can't work says so", BuySpot.problem(d, {"sell": "weapon", "id": "no_such_gun"}) != "" and BuySpot.problem(d, {"sell": "wire", "wire": "nothing"}) != "" and BuySpot.problem(d, {"sell": "ammo"}) == "")


# ------------------------------------------------------------------ what pays

func _points() -> void:
	await _stage({"first": 500.0, "start": 0, "hit": 10, "kill": 50, "headshot": 30})
	var e := Enemy.create(foe, {})
	e.position = player.global_position + Vector3(0, 0.1, 4)
	scene.level.entities.add_child(e)
	e.frozen = true
	await frames(3)
	var hit := func(dmg: float) -> void: player._on_hit_result(e, Combat.apply(e, {"amount": dmg, "source": player, "pos": e.global_position + Vector3.UP * 0.8, "dir": Vector3.BACK, "kind": "bullet"}))
	hit.call(1.0)
	hit.call(1.0)
	check("a hit pays, and the pellets of one shot count once (%d)" % player.score, player.score == 10)
	await frames(3)
	hit.call(9999.0)
	check("a kill pays more (%d)" % player.score, player.score >= 60 and player.kills == 1)


# ------------------------------------------------------------------ a whole game

func _game() -> void:
	await _stage({"until": 2, "start": 0, "cleared": 50}, [], {"radio": [{"on": "wave:2", "lines": [["Control", "Two."]]}]})
	var w := _waves()
	check("a little time first", w.wave == 0 and Lang.t(w.progress_text()).contains("wave 1 is coming"))
	check("then they come", await until(3.0, func() -> bool: return w.wave == 1 and _foes().size() == WaveGame.line_up(w.rules, 1).size() and w.coming.is_empty()))
	await secs(0.4)
	check("they come out where you can be reached, and after you", _foes().all(func(e: Enemy) -> bool: return e.global_position.x < 21.0 and e.state == "chase"))
	check("the last ones are on the map", w.spots().size() == _foes().size())
	for e: Enemy in _foes():
		e.take_damage({"amount": 99999.0, "source": player})
	check("a wave is over, and pays", await until(2.0, func() -> bool: return w.pause > 0.0) and player.score >= 50)
	check("then the next, bigger", await until(4.0, func() -> bool: return w.wave == 2 and w.coming.is_empty()) and _foes().size() > WaveGame.line_up(w.rules, 1).size())
	for e: Enemy in _foes():
		e.take_damage({"amount": 99999.0, "source": player})
	check("after the last it's won", await until(4.0, func() -> bool: return scene.director.finished))
	# without an end: how far you got is what counts
	await _stage({"first": 0.1})
	await until(3.0, func() -> bool: return _waves().wave == 1)
	player.take_damage({"amount": 99999.0})
	check("alone there's nobody to help you up: it's over", player.dead and not player.down and await until(3.0, func() -> bool: return scene.director.finished))


# ------------------------------------------------------------------ down, and up again

func _recover() -> void:
	await _stage({"first": 60.0, "recover": 40.0, "recover_after": 1.0})
	player.iframe_t = 0.0
	player.take_damage({"amount": 50.0})
	var low := player.hp
	await secs(0.6)
	check("health doesn't come back at once", low < player.max_hp and is_equal_approx(player.hp, low))
	check("but it does when nobody has hurt you for a while", await until(4.0, func() -> bool: return player.hp == player.max_hp))
	await _stage({"first": 60.0, "recover": 0.0})
	player.iframe_t = 0.0
	player.take_damage({"amount": 50.0})
	low = player.hp
	await secs(1.0)
	check("unless the level doesn't want that", player.hp == low)


func _down() -> void:
	var friend := ""
	for id: String in Registry.companions:
		if Party.character_of(id) != TestKit.hero():
			friend = id
	if friend == "":                       # a game with nobody to bring along: somebody like the hero
		friend = "test_friend"
		Registry.characters = Registry.characters.merged({"test_other": Registry.character(TestKit.hero())})
		Registry.companions = {friend: {"name": "Friend", "character": "test_other"}}
	await _stage({"first": 500.0}, [], {}, {"companions": [friend]})
	if scene.party.members.is_empty():
		check("somebody has come along", false)
		return
	var c := scene.party.members[0]
	c.global_position = player.global_position + Vector3(8, 0, 6)
	player.take_damage({"amount": 99999.0})
	check("with a friend about you only go down", player.down and player.dead and player.is_in_group("interactable") and not scene.director.finished)
	check("you can't shoot from there", not player.is_alive())
	check("your friend comes and helps", await until(20.0, func() -> bool: return not player.down) and player.is_alive() and player.hp < player.max_hp)
	check("on your feet like before", not player.is_in_group("interactable") and player.collision_layer == Layers.PLAYER)
	# the other way round
	await secs(0.5)
	c.brain.set("enabled", false)
	c.take_damage({"amount": 99999.0})
	check("your friend goes down", c.down)
	c.global_position = player.global_position + Vector3(1.2, 0, 0)
	player.score = 0
	_hands().held = ["interact"]
	player.help(c)
	check("holding the key helps them up, and pays", await until(4.0, func() -> bool: return not c.down) and player.score == int(scene.waves.help))
	_hands().held = []
	# nobody left
	await secs(2.2)
	player.take_damage({"amount": 99999.0})
	c.iframe_t = 0.0
	c.take_damage({"amount": 99999.0})
	check("both on the floor: it's over", c.down and await until(3.0, func() -> bool: return scene.director.finished))


# ------------------------------------------------------------------ the sample

func _sample() -> void:
	const AT := "res://game/levels/graveyard_shift.txt"
	if TestKit.lacks("sample", {"levels": [AT]}):
		return
	var d := LevelData.load_file(AT)
	var wrong := LevelValidator.check(d)
	check("the sample's level has nothing to put right", wrong.is_empty())
	for i: Dictionary in wrong:
		print("      ", i.text)
	await _play({"level": AT, "runner": TestKit.hero(), "mission": "graveyard_shift"})
	var lv := scene.level
	var spots := get_tree().get_nodes_in_group("buy_spot").filter(func(b: BuySpot) -> bool: return lv.is_ancestor_of(b))
	var points := lv.spawn_points("W")
	var open := func() -> int: return points.filter(func(p: Dictionary) -> bool: return lv.reachable(p.pos, player.global_position)).size()
	var was: int = open.call()
	check("four ways in at first (%d of %d)" % [was, points.size()], was == 4)
	for w: String in ["workshop", "yard", "pumps", "store"]:
		lv.wires.turn(w, true)
	await secs(0.5)
	check("and all of them once every door is open (%d)" % open.call(), open.call() == points.size())
	var far := spots.filter(func(b: BuySpot) -> bool:
		var front := b.global_position - b.global_basis.z * 1.2
		return not lv.reachable(front, player.global_position))
	check("you can get to everything there is to buy (%d)" % spots.size(), spots.size() > 15 and far.is_empty())
	for b: BuySpot in far:
		print("      ", b.row)
	Engine.time_scale = 3.0
	for e in 1:
		var w := _waves()
		w.pause = 0.1
		await until(6.0, func() -> bool: return w.wave == 1 and w.coming.is_empty())
		player.max_hp = 100000.0
		player.hp = player.max_hp
		check("the first wave comes", w.wave == 1 and _foes().size() >= 3)
		await secs(5.0)
		var lost := _foes().filter(func(f: Enemy) -> bool: return f.state != "chase" and f.global_position.distance_to(player.global_position) > 9.0)
		check("and finds you, every one of them", lost.is_empty() and _foes().any(func(f: Enemy) -> bool: return f.global_position.distance_to(player.global_position) < 9.0))
	Engine.time_scale = 1.0
	await _clear()
