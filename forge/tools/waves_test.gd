extends Node3D
## Scripted checks for games in waves (BERT-FORGE §7.14): who comes, what pays, what can be bought, doors that cost points,
## waves that are different, power-ups, boards, traps, the workbench, goals and the way out, and being helped up again.
##   godot --path . res://forge/tools/waves_test.tscn [-- --only=lineup,rounds,shop,bench,trap,boards,mends,helpers,boons,goals,points,game,music,recover,down,sample]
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

## Two rooms with one gap between them.
const WINDOW := """
##############
#......#.....#
#......#.....#
#.S..........#
#......#.....#
#.W....#...W.#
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
	for part: Array in [["lineup", _lineup], ["rounds", _rounds], ["shop", _shop], ["bench", _bench], ["trap", _trap], ["boards", _boards], ["mends", _mends], ["helpers", _helpers], ["boons", _boons], ["goals", _goals],
			["points", _points], ["game", _game], ["music", _music], ["recover", _recover], ["down", _down], ["heap", _heap], ["sample", _sample]]:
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
	var d := LevelData.parse(str(params.get("hall", HALL)))
	d.meta = ({"mode": "mission", "name": "Waves", "checkpoints": false, "props": props, "objectives": [({"type": "waves", "id": "waves", "kinds": [foe], "first": 0.3, "break": 0.5,
		"count": 2, "grow": 1, "every": 0.1, "boss_every": 0, "round_every": 0} as Dictionary).merged(rules, true)]} as Dictionary).merged(meta, true)
	if not params.has("hall"):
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


# ------------------------------------------------------------------ waves that are different

func _rounds() -> void:
	var biter := ""
	var shooter := ""
	for id: String in Registry.enemies:
		var e: Dictionary = Registry.enemies[id]
		if e.get("boss", false) == true or e.get("turret", false) == true:
			continue
		if e.get("melee", false) == true:
			biter = id if biter == "" else biter
		else:
			shooter = id if shooter == "" else shooter
	var kinds := [biter, shooter].filter(func(id: String) -> bool: return id != "")
	var r := WaveGame.rules_of({"kinds": kinds, "count": 10, "grow": 1, "boss_every": 0, "round_from": 3, "round_every": 3, "rounds": ["rush", "line", "blackout", "elite"]})
	if biter != "" and shooter != "":
		var who := func(id: String) -> Array: return WaveGame.line_up(r, 9, 1, id).map(func(c: Dictionary) -> String: return c.kind)
		check("a rush is only those who bite, and more of them", (who.call("rush") as Array).all(func(k: String) -> bool: return k == biter) and who.call("rush").size() > who.call("").size())
		check("a firing line only those with guns", (who.call("line") as Array).all(func(k: String) -> bool: return k == shooter))
	else:
		print("SKIP  a rush and a firing line: this game has only one sort of enemy")
	var best := WaveGame.line_up(r, 9, 1, "elite")
	check("elites are few, and every one is", best.size() < WaveGame.line_up(r, 9).size() and best.all(func(c: Dictionary) -> bool: return c.get("elite", false) == true))
	var had := []
	var seen := []
	for n in range(1, 40):
		var id := WaveRounds.pick(r, n, had)
		check_quiet("wave %d is an ordinary one" % n, id == "" or n % 3 == 0)
		if id != "":
			seen.append(id)
	check("every third one is different", seen.size() == 13)
	check("never the same twice running, and all have their turn", range(1, seen.size()).all(func(i: int) -> bool: return seen[i] != seen[i - 1]) and WaveRounds.ROWS.keys().all(func(id: String) -> bool: return seen.has(id) or WaveRounds.suited(WaveRounds.row(id), WaveGame.kinds_at(r, 30)).is_empty()))
	check("a boss's wave is left alone", WaveRounds.pick(r.merged({"bosses": [foe], "boss_every": 3}, true), 6, []) == "" and WaveRounds.pick(r.merged({"round_every": 0}, true), 6, []) == "")
	# the lights
	await _stage({"first": 500.0}, [{"light": [1.0, 0.9, 0.8], "energy": 3.0, "range": 9.0, "pos": [7.5, 3.0, 10.5]}, {"light": [1.0, 0.9, 0.8], "energy": 3.0, "range": 9.0, "pos": [15.0, 3.0, 10.5]}])
	var lv := scene.level
	var sky := lv.env.environment.ambient_light_energy
	var lamps := lv.entities.get_children().filter(func(n: Node) -> bool: return n is OmniLight3D)
	_waves().begin(3, "blackout")
	await secs(2.0)
	check("in a blackout it's dark", lv.is_dark() and lv.env.environment.ambient_light_energy < sky * 0.3 and lamps.any(func(l: OmniLight3D) -> bool: return l.light_energy < 0.1))
	check("but everybody has a lamp of their own", not player.head.find_children("*", "SpotLight3D", true, false).is_empty())
	for e: Enemy in _foes():
		e.take_damage({"amount": 99999.0, "source": player})
	_waves().coming.clear()
	await until(3.0, func() -> bool: return _waves().pause > 0.0)
	await secs(2.0)
	check("and when it's over the lights come back", not lv.is_dark() and is_equal_approx(lv.env.environment.ambient_light_energy, sky) and lamps.all(func(l: OmniLight3D) -> bool: return is_equal_approx(l.light_energy, 3.0)))
	check("the last of them left something", get_tree().get_nodes_in_group("boon").size() == 1)
	var plain := Enemy.create(foe, {})
	var proud := Enemy.create(foe, {"elite": true})
	for e: Enemy in [plain, proud]:
		e.position = Vector3(28, 0.1, 10)
		lv.entities.add_child(e)
	check("an elite can take more, and hits harder", proud.max_hp > plain.max_hp * 2.0 and proud.damage_scale > plain.damage_scale)


## Only heard of when it goes wrong.
func check_quiet(what: String, yes: bool) -> void:
	if not yes:
		check(what, false)


# ------------------------------------------------------------------ the workbench

func _gun() -> String:
	for g: String in Registry.weapon_order:
		if Tiers.next_mark(g) != "" and int(Registry.weapon(g).get("mag", 0)) > 0:
			return g
	return ""


func _bench() -> void:
	var gun := _gun()
	if gun == "":
		print("SKIP  the workbench: this game has no gun it could work on")
		return
	await _stage({"first": 500.0, "start": 0}, [{"sell": "upgrade", "pos": [7.5, 0, 3.6], "needs": "gate"}, {"sell": "weapon", "id": gun, "price": 300, "pos": [4.5, 0, 3.4]}])
	player.weapons.give(gun, true)
	player.weapons.to_hand(gun)
	var bench := _spot("upgrade")
	player.score = 20000
	bench.interact(player)
	check("without power the bench does nothing", player.weapons.right == gun and player.score == 20000 and not bench.powered())
	scene.level.wires.turn("gate", true)
	await secs(0.6)
	var was := Registry.weapon(gun)
	bench.interact(player)
	var second := "%s@%s" % [gun, Tiers.marks().keys()[0]]
	check("with power the gun in hand gets better", player.weapons.right == second and player.weapons.owned.has(second) and not player.weapons.owned.has(gun) and player.score == 20000 - BuySpot.PRICES.upgrade)
	var now := player.weapons.wr()
	check("it hits harder and holds more", float(now.get("damage", 0.0)) > float(was.get("damage", 1.0)) * 1.5 and int(now.mag) >= int(was.mag) and player.weapons.mag("r") == int(now.mag))
	var had := player.score
	await secs(0.6)
	bench.interact(player)
	check("once more, for more", Tiers.of(player.weapons.right) == Tiers.marks().keys()[1] and had - player.score > BuySpot.PRICES.upgrade)
	had = player.score
	await secs(0.6)
	bench.interact(player)
	check("and then it's as good as it gets", player.score == had and bench.refusal(player) != "")
	check("it's still the same gun to whoever sells it", _spot("weapon")._has(player) == player.weapons.right and player.weapons.variant(gun) == player.weapons.right)
	player.weapons.give(gun, false)
	check("and finding another is only ammunition or its twin", not player.weapons.owned.has(gun))
	player.weapons.reserve[now.ammo] = 0
	player.weapons.mags[player.weapons.right + "|r"] = 0
	player.weapons.fill_all()
	check("everything loaded", player.weapons.mag("r") == int(player.weapons.wr().mag) and int(player.weapons.reserve[now.ammo]) == int(Registry.max_reserve.get(now.ammo, 999)))


# ------------------------------------------------------------------ traps

func _trap() -> void:
	await _stage({"first": 500.0, "start": 3000, "trap": 25}, [{"sell": "trap", "wire": "zap", "for": 2.0, "rest": 1.5, "price": 500, "pos": [7.5, 0, 3.4]},
		{"arc": true, "on": "zap", "pos": [16.5, 0, 13.5], "yaw": 90, "width": 2.6}])
	var spot := _spot("trap")
	var gate: ArcGate = scene.level.placed["prop:1"]
	var e := Enemy.create(foe, {"tag": WaveGame.TAG, "hp_mult": 0.01})
	e.died.connect(_waves()._on_died)
	e.position = gate.position + Vector3(0, 0.1, 0)
	scene.level.entities.add_child(e)
	e.frozen = true
	await secs(0.5)
	check("a trap nobody has paid for does nothing", is_instance_valid(e) and e.is_alive() and not gate.on)
	spot.interact(player)
	check("paid for, it's on", gate.on and player.score == 2500)
	check("it kills, and that pays whoever has bought it", await until(1.5, func() -> bool: return not is_instance_valid(e) or not e.is_alive()) and player.score == 2525)
	spot.interact(player)
	check("nobody pays twice while it runs", player.score == 2525)
	check("then it's off, and has to rest", await until(3.0, func() -> bool: return not gate.on) and spot.refusal(player) != "")
	check("until it can be had again", await until(3.0, func() -> bool: return spot.refusal(player) == ""))
	var d := scene.level.data
	check("one without a wire says so", ArcGate.problem(d, {"arc": true}) != "" and ArcGate.problem(d, {"arc": true, "on": "zap"}) == "" and BuySpot.problem(d, {"sell": "trap", "wire": "none"}) != "")


# ------------------------------------------------------------------ boards

func _boards() -> void:
	# the gap in the wall between the two rooms: first a doorway, then a window
	for window: bool in [false, true]:
		var what := "window" if window else "doorway"
		await _stage({"first": 500.0, "start": 0, "plank": 10, "planks": 3}, [{"boards": 3, "most": 4, "pos": [22.5, 0, 10.5], "yaw": 90, "window": window}], {}, {"hall": WINDOW})
		var b: Boards = scene.level.placed["prop:0"]
		check("%s: it stands across the gap" % what, Boards.problem(scene.level.data, b.row) == "" and Boards.problem(scene.level.data, {"boards": 3, "pos": [22.5, 0, 10.5], "yaw": 0}) != "")
		var inside := player.global_position
		var outside := Vector3(31.5, 0.1, 10.5)
		check("%s: enemies know a way in, players %s" % [what, "don't" if window else "do too"], scene.level.reachable(outside, inside, WaveGame.WAYS) and scene.level.reachable(outside, inside) != window)
		var e := Enemy.create(foe, {"tag": WaveGame.TAG, "hp_mult": 50.0})
		e.position = outside
		scene.level.entities.add_child(e)
		e.alert_to(inside)
		if e.def.get("melee", false) != true:            # those with guns would rather stay where they are
			e.def = e.def.duplicate()
			e.def["melee"] = true
		check("%s: somebody comes and tears one off" % what, await until(12.0, func() -> bool: return b.up == 2))
		check("%s: but isn't through yet" % what, e.global_position.x > 22.5)
		check("%s: once they're all off it's in" % what, await until(14.0, func() -> bool: return b.up == 0 and e.global_position.x < 21.0))
		e.queue_free()
		await frames(3)
		player.global_position = Vector3(20.9, 0.1, 10.5)
		player.set_facing(-PI / 2.0)
		await secs(0.2)
		check("%s: a player can put them back" % what, player.focus == b and b.interact_prompt(player) != "")
		_hands().held = ["interact"]
		check("%s: for as long as they hold the key" % what, await until(6.0, func() -> bool: return b.up == 4))
		_hands().held = []
		check("%s: that pays, but not for ever (%d)" % [what, player.score], player.score == 30)
		await secs(0.3)
		b.struck(player)
		check("%s: a blow takes one off a doorway, not a window" % what, b.up == (4 if window else 3))
		b.set_up(0)
		player.global_position = inside
		var big := _fighter(outside, {"height": 2.65, "radius": 0.62})
		check("%s: the biggest fit through as well" % what, await until(10.0, func() -> bool: return big.global_position.distance_to(player.global_position) < 4.0))
		big.queue_free()
		await frames(3)


## A boss is beaten: everything is boarded up again by itself.
func _mends() -> void:
	for on: bool in [true, false]:
		var more := {} if on else {"boss_mends": false}
		await _stage({"start": 0, "bosses": [foe], "boss_every": 2, "round_every": 0, "break": 1.2, "drop": 0.0, "kill": 0, "hit": 0, "headshot": 0, "cleared": 0}.merged(more),
				[{"boards": 1, "pos": [22.5, 0, 10.5], "yaw": 90, "window": false}], {}, {"hall": WINDOW})
		var w := _waves()
		w.boons = null                                       # a power-up could board things up as well
		var b: Boards = scene.level.placed["prop:0"]
		for n in 2:
			await until(5.0, func() -> bool: return w.wave == n + 1 and w.coming.is_empty())
			b.set_up(1)
			if n == 1:                                       # right in the doorway, of all places
				player.global_position = b.global_position + Vector3(0.05, 0.1, 0)
			for e: Enemy in _foes():
				e.take_damage({"amount": 99999.0, "source": player})
			await until(2.0, func() -> bool: return w.pause > 0.0)
			if n == 0:
				check("an ordinary wave leaves the planks as they are", b.up == 1)
		check("after a boss%s" % (" everything is boarded up again" if on else ", a level can leave it to them"), b.up == (b.most if on else 1))
		if on:
			check("and that pays nothing", player.score == 0)
			await secs(0.5)
			check("whoever stood in the doorway is beside the planks now", absf(b.to_local(player.global_position).z) > 0.3)
	check("there are ten seconds more to do it in than there were", is_equal_approx(float(WaveGame.RULES["break"]), 24.0))


## Whoever a boss sends for belongs to the wave: it isn't over while one of them is about.
func _helpers() -> void:
	await _stage({"start": 0, "bosses": [foe], "boss_every": 1, "round_every": 0, "break": 1.2, "drop": 0.0, "kill": 0, "hit": 0, "headshot": 0, "cleared": 0})
	var w := _waves()
	await until(5.0, func() -> bool: return w.wave == 1 and w.coming.is_empty() and not _foes().is_empty())
	var boss: Enemy = _foes()[0]
	var had := w.left()
	var sent := boss.call_wave({"count": 3, "kinds": [foe]}, "help")
	check("help is counted at once (%d, then %d)" % [had, w.left()], sent >= 3 and w.left() == had + sent)
	for e: Enemy in _foes():
		e.take_damage({"amount": 99999.0, "source": player})
	await frames(3)
	check("the wave goes on without its boss", w.pause <= 0.0 and w.left() == sent)
	await until(6.0, func() -> bool: return w.coming.is_empty())
	var here := get_tree().get_nodes_in_group("enemy").filter(func(e: Enemy) -> bool: return e.is_alive())
	check("until they've come (%d)" % here.size(), here.size() == sent and w.alive().size() == sent and w.pause <= 0.0)
	(here[0] as Enemy).take_damage({"amount": 99999.0, "source": player})
	await secs(0.5)
	check("and gone, every one of them", w.pause <= 0.0 and w.alive().size() == sent - 1)
	for e: Variant in here:
		if is_instance_valid(e) and e.is_alive():
			e.take_damage({"amount": 99999.0, "source": player})
	await until(2.0, func() -> bool: return w.pause > 0.0)
	check("then there's nobody left on the map", w.pause > 0.0 and get_tree().get_nodes_in_group("enemy").all(func(e: Enemy) -> bool: return not e.is_alive()))
	check("nobody can be sent for between two waves", w.call_in({"count": 2, "kinds": [foe]}) == 0)


## One who fights up close, on its way to the player from there.
func _fighter(at: Vector3, more := {}) -> Enemy:
	var e := Enemy.create(foe, {"tag": WaveGame.TAG, "hp_mult": 50.0})
	e.def = e.def.duplicate()
	e.def.merge({"melee": true}, true)
	e.def.merge(more, true)
	e.position = at
	scene.level.entities.add_child(e)
	e.alert_to(player.global_position)
	return e


# ------------------------------------------------------------------ power-ups

func _boons() -> void:
	await _stage({"first": 500.0, "start": 1000, "drop": 0.0}, [{"sell": "health", "pos": [7.5, 0, 3.4]}, {"boards": 0, "pos": [22.5, 0, 10.5], "yaw": 90, "window": true}], {}, {"hall": WINDOW})
	var bs := scene.boons
	bs.drop(player.global_position + Vector3(0, 0, -5), "double")
	await secs(0.3)
	check("one lies there until somebody comes", get_tree().get_nodes_in_group("boon").size() == 1 and bs.on.is_empty())
	player.global_position += Vector3(0, 0, -5)
	await secs(0.3)
	check("whoever walks over it has it", bs.on.has("double") and bs.factor("points") == 2.0 and get_tree().get_nodes_in_group("boon").is_empty())
	var had := player.score
	scene.pay(player, 30)
	check("points count twice", player.score == had + 60)
	bs.give("sale")
	check("everything costs half", _spot("health").price_for(player) == roundi(BuySpot.PRICES.health * 0.5))
	bs.give("fury")
	await frames(2)
	var e := Enemy.create(foe, {"hp_mult": 20.0})
	e.position = player.global_position + Vector3(0, 0.1, 4)
	scene.level.entities.add_child(e)
	e.frozen = true
	await frames(3)
	Combat.apply(e, {"amount": 30.0, "source": player, "point": e.global_position + Vector3.UP * 0.5, "dir": Vector3.BACK, "kind": "bullet"})
	check("one hit is enough", not is_instance_valid(e) or not e.is_alive())
	player.weapons.reserve = player.weapons.reserve.duplicate()
	for a: String in player.weapons.reserve:
		player.weapons.reserve[a] = 0
	bs.give("full")
	check("every gun is full", player.weapons.reserve.keys().all(func(a: String) -> bool: return int(player.weapons.reserve[a]) > 0 or not player.weapons.owned.keys().any(func(k: String) -> bool: return player.weapons.def_of(k).get("ammo", "") == a)))
	bs.give("mend")
	check("the boards are up again", (scene.level.placed["prop:1"] as Boards).up == Boards.MOST)
	var w := _waves()
	w.begin(1, "")
	await until(4.0, func() -> bool: return w.coming.is_empty())
	bs.give("clear")
	await secs(0.3)
	check("a clean sweep leaves nobody standing", _foes().is_empty())
	bs.on["double"] = 0.1
	bs.on["fury"] = 0.1
	bs.on["sale"] = 0.1
	await secs(0.4)
	check("and they all run out", bs.on.is_empty() and player.fury == 1.0 and BuySpot.sale == 1.0)
	check("a game can take one away, or change it", _with_boons({"double": {"off": true}, "full": {"name": "Other"}}))


func _with_boons(rows: Dictionary) -> bool:
	var was := Registry.boons
	Registry.boons = rows
	var ok: bool = not WaveBoons.rows().has("double") and WaveBoons.row("full").name == "Other" and WaveBoons.row("full").fill == true
	Registry.boons = was
	return ok


# ------------------------------------------------------------------ things to do meanwhile

func _goals() -> void:
	await _stage({"start": 0, "drop": 0.0}, [], {"objectives": [
		{"type": "waves", "id": "waves", "kinds": [foe], "first": 0.2, "break": 0.3, "count": 1, "grow": 0, "every": 0.1, "boss_every": 0, "round_every": 0, "start": 1, "drop": 0.0},
		{"type": "switch", "id": "power", "wire": "gate", "text": "Power", "wave": 1, "pay": 500, "boon": "double"},
		{"type": "event", "id": "job", "event": "job_done", "text": "A job", "wave": 1, "within": 1, "again": 2},
		{"type": "event", "id": "way_out", "event": "way_out", "text": "Get out", "after": "power", "wave": 2, "ends": true}]})
	var dir := scene.director
	var by_id := func(id: String) -> ObjectiveBase: return dir.objectives.filter(func(o: ObjectiveBase) -> bool: return o.id == id)[0]
	await frames(2)
	check("before the first wave there's nothing else to do", not by_id.call("power").active and not by_id.call("job").active)
	await until(3.0, func() -> bool: return dir.wave == 1)
	await secs(0.2)
	check("with the wave come the goals", by_id.call("power").active and by_id.call("job").active and not by_id.call("way_out").active)
	scene.level.wires.turn("gate", true)
	await secs(0.2)
	check("one that's done pays, and brings a power-up", by_id.call("power").done and player.score == 501 and scene.boons.on.has("double"))
	check("nobody has to do them: the game goes on", not dir.finished)
	var kill := func() -> void:
		for e: Enemy in _foes():
			e.take_damage({"amount": 99999.0, "source": null})
	await until(3.0, func() -> bool: return not _foes().is_empty() and _waves().coming.is_empty())
	kill.call()
	await until(3.0, func() -> bool: return _waves().pause > 0.0)
	check("what wasn't done in time is gone", not by_id.call("job").active and not by_id.call("job").done)
	await until(3.0, func() -> bool: return dir.wave == 2)
	await secs(0.2)
	check("the way out only once there's power", by_id.call("way_out").active and not by_id.call("job").active)
	await until(3.0, func() -> bool: return not _foes().is_empty() and _waves().coming.is_empty())
	kill.call()
	await until(3.0, func() -> bool: return dir.wave == 3)
	await secs(0.2)
	check("a job comes back after a while", by_id.call("job").active)
	Story.emit_event("way_out", {})
	await secs(0.2)
	check("and out: it's over, and won", dir.finished and dir.got_out)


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


# ------------------------------------------------------------------ what's heard meanwhile

func _music() -> void:
	var tiny := {"bpm": 240, "form": ["A"], "chords": {"A": [[48, 60, 64], [41, 57, 60], [43, 55, 59], [48, 55, 60]]}, "layers": [{"i": "bass", "line": "r...f...r...v...", "g": 0.4}]}
	var had := [Registry.music_pieces, Registry.music_lists]
	Registry.music_pieces = Registry.music_pieces.merged({"t_up": tiny.merged({"rise": true}), "t_fight": tiny, "t_big": tiny.merged({"bpm": 200}, true)})
	Registry.music_lists = Registry.music_lists.merged({"t_rest": ["t_up"], "t_wave": ["t_fight"], "t_boss": ["t_big"]})
	Sfx._to_make.clear()                               # what the levels before this one wanted takes long where nothing has been made yet
	for id: String in ["t_up", "t_fight", "t_big"]:
		Sfx.prepare_music("synth:" + id)
	await until(60.0, func() -> bool: return ["t_up", "t_fight", "t_big"].all(func(id: String) -> bool: return Sfx._made.has(id)))
	check("a build-up doesn't start before it has to", not Sfx.rise_music("synth:t_up", 60.0))
	await _stage({"first": 3.0, "break": 3.6, "boss_every": 2, "bosses": [foe], "music": {"rest": "list:t_rest", "wave": "list:t_wave", "boss": "list:t_boss"}}, [], {"combat_music": "synth:t_big"})
	var w := _waves()
	var off := func() -> float: return Sfx._music.stream.get_length() - Sfx.RING_OUT - Sfx._music.get_playback_position() - w.pause
	check("before a wave the music builds up", await until(1.0, func() -> bool: return Sfx.music_id() == "list:t_rest"))
	await secs(1.0)
	check("and it's at its highest just when the wave comes (%.2f s off)" % off.call(), absf(off.call()) < 0.4)
	check("whoever is a guest hears of it", scene.director.told().get("rest", false) == true)
	await until(4.0, func() -> bool: return w.wave == 1)
	check("then the music for a wave, at once, whoever hunts you", await until(0.3, func() -> bool: return Sfx.music_id() == "list:t_wave") and not scene.director.told().has("rest"))
	await until(3.0, func() -> bool: return w.coming.is_empty())
	await secs(0.7)
	check("until it's over", Sfx.music_id() == "list:t_wave")
	for e: Enemy in _foes():
		e.take_damage({"amount": 99999.0, "source": player})
	await until(2.0, func() -> bool: return w.pause > 0.0)
	check("and it builds up again", await until(0.5, func() -> bool: return Sfx.music_id() == "list:t_rest"))
	get_tree().paused = true
	await get_tree().create_timer(1.8).timeout
	get_tree().paused = false
	await secs(0.3)
	check("in step, even if the game stood still for a while (%.2f s off)" % off.call(), absf(off.call()) < 0.6)
	await until(5.0, func() -> bool: return w.wave == 2)
	check("a boss has music of their own", await until(0.3, func() -> bool: return Sfx.music_id() == "list:t_boss"))
	var d := scene.director
	d.mirror = true
	d.take({"stage": 0, "objectives": [], "wave": 2, "rest": true, "timer": 3.0})
	check("a guest is told how long it is", absf(float(d.wave_stands().rest) - 2.5) < 0.1)
	await _stage({"first": 60.0}, [], {"music": "synth:t_fight"})
	check("without any of that it's the level's music", await until(2.0, func() -> bool: return Sfx.music_id() == "synth:t_fight"))
	await _clear()
	Sfx.stop_music(0.05)
	Registry.music_pieces = had[0]
	Registry.music_lists = had[1]
	for f in DirAccess.get_files_at(MusicPieces.KEPT):
		if f.begins_with("t_"):
			DirAccess.remove_absolute(MusicPieces.KEPT + "/" + f)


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

## Several have got lost at once, and come in again at the same place.
func _heap() -> void:
	await _stage({"start": 0, "drop": 0.0, "first": 500.0}, [])
	var all: Array[Enemy] = []
	for i in 6:
		var e := Enemy.create(foe, {"tag": WaveGame.TAG})
		e.position = Vector3(4.5, 0.1, 10.5)
		scene.level.entities.add_child(e)
		all.append(e)
	var top := 0.0
	for i in 20:
		await secs(0.1)
		for e in all:
			top = maxf(top, e.global_position.y)
	check("six at the very same spot: nobody is carried up in the air (%.1f m)" % top, top < 6.0)
	for e in all:
		e.alert_to(player.global_position)
	check("and they come apart", await until(6.0, func() -> bool: return all.all(func(e: Enemy) -> bool: return e.global_position.y < 0.6)))
	var w := _waves()
	var spots := range(6).map(func(_i: int) -> Vector3: return w._room_at(Vector3(4.5, 0, 10.5)))
	check("whoever comes in takes a free place", spots.all(func(p: Vector3) -> bool: return p.distance_to(Vector3(4.5, 0.1, 10.5)) < 1.3))
	# something stands right in the way
	for e in all:
		e.queue_free()
	var box := StaticBody3D.new()
	box.collision_layer = Layers.WORLD
	scene.level.add_child(box)
	box.global_position = Vector3(10.5, 0, 10.5)
	Elevator._shape(box, Vector3(1.4, 1.2, 1.8), Vector3(0, 0.6, 0))
	player.global_position = Vector3(16.5, 0.1, 10.5)
	await frames(3)
	var one := _fighter(Vector3(5.0, 0.1, 10.5))
	check("somebody who walks straight into a box goes round it", await until(9.0, func() -> bool: return one.global_position.distance_to(player.global_position) < 3.0))


func _sample() -> void:
	for id: String in ["graveyard_shift", "no_vacancy"]:
		var at := "res://game/levels/%s.txt" % id
		if not TestKit.lacks("sample", {"levels": [at]}):
			await _map(id, at)


func _map(id: String, at: String) -> void:
	var d := LevelData.load_file(at)
	var wrong := LevelValidator.check(d)
	check("%s has nothing to put right" % id, wrong.is_empty())
	for i: Dictionary in wrong:
		print("      ", i.text)
	await _play({"level": at, "runner": TestKit.hero(), "mission": id})
	var lv := scene.level
	var spots := get_tree().get_nodes_in_group("buy_spot").filter(func(b: BuySpot) -> bool: return lv.is_ancestor_of(b))
	var points := lv.spawn_points("W")
	var open := func(how: int) -> int: return points.filter(func(p: Dictionary) -> bool: return lv.reachable(p.pos, player.global_position, how)).size()
	var was: int = open.call(WaveGame.WAYS)
	check("there are ways in from the start (%d of %d)" % [was, points.size()], was >= 4)
	check("and you don't get out by any", open.call(GridLevel.CLIMB) == 0)
	for b: BuySpot in spots:
		if b.sell == "wire":
			lv.wires.turn(str(b.row.wire), true)
	lv.wires.turn("power", true)
	await secs(0.5)
	check("all of them once every door is open (%d)" % open.call(WaveGame.WAYS), open.call(WaveGame.WAYS) == points.size())
	var far := spots.filter(func(b: BuySpot) -> bool: return not lv.reachable(b.global_position - b.global_basis.z * 1.2, player.global_position))
	check("you can get to everything there is to buy (%d)" % spots.size(), spots.size() > 15 and far.is_empty())
	for b: BuySpot in far:
		print("      ", b.row)
	var shut := get_tree().get_nodes_in_group("boards").filter(func(b: Boards) -> bool:
		return lv.is_ancestor_of(b) and not lv.reachable(WaveBot.stand_at(b, player.global_position), player.global_position) and not lv.reachable(b.global_position + b.global_basis.z * 1.1, player.global_position))
	check("and to everything there is to board up", shut.is_empty())
	for b: Boards in shut:
		print("      ", b.row)
	if id == "no_vacancy":
		var van: Node3D = scene.level.find_children("*", "Prop", true, false).filter(func(p: Prop) -> bool: return p.prop_id == "getaway_van")[0]
		var ring: Node3D = get_tree().get_nodes_in_group("zone").filter(func(z: TriggerZone) -> bool: return lv.is_ancestor_of(z) and z.trigger_id == "van")[0]
		var out: Node3D = get_tree().get_nodes_in_group("exit").filter(func(z: TriggerZone) -> bool: return lv.is_ancestor_of(z))[0]
		var door := van.to_local(out.global_position)
		check("the van stands in the middle of its circle, and the way out is at the driver's door (%.1f, %.1f)" % [door.x, door.z],
			van.global_position.distance_to(ring.global_position) < 0.3 and absf(door.x) > 2.0 and absf(door.x) < 3.2 and absf(door.z) > 0.8 and absf(door.z) < 1.6)
	var goals := scene.director.objectives.filter(func(o: ObjectiveBase) -> bool: return o.is_goal)
	check("there's more to do than stay alive, and a way out (%d)" % goals.size(), goals.size() >= 4 and goals.any(func(o: ObjectiveBase) -> bool: return o.def.get("ends", false) == true))
	Engine.time_scale = 3.0
	for e in 1:
		var w := _waves()
		w.pause = 0.1
		await until(6.0, func() -> bool: return w.wave == 1 and w.coming.is_empty())
		player.max_hp = 100000.0
		player.hp = player.max_hp
		check("the first wave comes", w.wave == 1 and _foes().size() >= 3)
		var sees := func(f: Enemy) -> bool:            # some come close, others shoot from where they have a clear line
			var off := f.global_position.distance_to(player.global_position)
			return off < 6.0 or off < 20.0 and Combat.line_clear(player.get_world_3d().direct_space_state, f.global_position + Vector3.UP * 1.4, player.global_position + Vector3.UP * 1.2, [player, f])
		await until(30.0, func() -> bool: return _foes().any(sees))
		var lost := _foes().filter(func(f: Enemy) -> bool: return f.state != "chase" and f.global_position.distance_to(player.global_position) > 9.0)
		check("and finds you, through the planks", lost.is_empty() and _foes().any(sees))
		for f: Enemy in ([] if results[-1][1] else _foes()):
			print("      ", f.kind, " ", f.state, " at ", f.global_position, ", you at ", player.global_position)
	Engine.time_scale = 1.0
	await _clear()
