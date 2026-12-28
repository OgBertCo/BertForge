extends Node3D
## Scripted checks for the battle royale (BERT-FORGE §16.5) and for jumping from the air (§4.13): the rules, the ring, what
## lies about, being out and watching the others, pairs, and bots that play a whole one.
##   godot --path . res://forge/tools/royale_test.tscn [-- --only=rules,ring,drop,loot,hurt,out,pairs,bots,far,numbers,many,sample]
## It brings its own level, so it says the same in every game; only "sample" is the sample's.

const N := 48                      # cells on a side
const QUICK := [{"wait": 16, "close": 5, "size": 0.6, "hurt": 10}, {"wait": 4, "close": 5, "size": 0.25, "hurt": 20}, {"wait": 3, "close": 5, "size": 0.0, "hurt": 60}]

var results := []
var arena: ArenaMatch


func _ready() -> void:
	var only := str(Game.args.get("only", "")).split(",", false)
	for part: Array in [["rules", _rules], ["ring", _ring], ["drop", _drop], ["loot", _loot], ["hurt", _hurt], ["out", _out], ["pairs", _pairs], ["bots", _bots], ["far", _far], ["numbers", _numbers], ["many", _many], ["sample", _sample]]:
		if only.is_empty() or only.has(part[0]):
			await (part[1] as Callable).call()
	Engine.time_scale = 1.0
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("royale test: %d checks, %d failed" % [results.size(), fails])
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


## A meadow with four huts, places to start around it and loot all over.
func _data(rules := {}) -> LevelData:
	var d := LevelData.blank(N, N, 2, "~")
	for y in N:
		for x in N:
			d.set_ch(x, y, 0, "#" if x == 0 or y == 0 or x == N - 1 or y == N - 1 else ",")
	for h: Vector2i in [Vector2i(10, 10), Vector2i(32, 10), Vector2i(10, 32), Vector2i(32, 32)]:
		for y in 6:
			for x in 6:
				d.set_ch(h.x + x, h.y + y, 0, "#" if x in [0, 5] or y in [0, 5] else ".")
		d.set_ch(h.x + 2, h.y + 5, 0, "D")
		d.set_ch(h.x + 1, h.y + 1, 0, "O")
	for y in range(4, N - 3, 7):
		for x in range(4, N - 3, 7):
			if d.ch(x, y, 0) == ",":
				d.set_ch(x, y, 0, "O")
	for c: Vector2i in [Vector2i(2, 2), Vector2i(24, 2), Vector2i(45, 2), Vector2i(45, 24), Vector2i(45, 45), Vector2i(24, 45), Vector2i(2, 45), Vector2i(2, 24)]:
		d.set_ch(c.x, c.y, 0, "S")
	d.meta = {"mode": "arena", "name": "Meadow", "modes": ["royale", "royale_pairs"], "roof_default": false, "fence": true, "no_fall_damage": true}
	if not rules.is_empty():
		d.meta["royale"] = rules
	return d


## The same meadow, 420 m wide, and with a place to start for everybody.
const WIDE := 140

func _wide(rules := {}, holds := 0) -> LevelData:
	var d := LevelData.blank(WIDE, WIDE, 2, "~")
	for y in WIDE:
		for x in WIDE:
			d.set_ch(x, y, 0, "#" if x == 0 or y == 0 or x == WIDE - 1 or y == WIDE - 1 else ",")
	for y in range(9, WIDE - 8, 12):
		for x in range(9, WIDE - 8, 12):
			d.set_ch(x, y, 0, "O")
	for i in maxi(holds, 16):
		d.set_ch(3 + (i % 8) * 18, 3 + i / 8 * 18, 0, "S")
	d.meta = {"mode": "arena", "name": "Wide meadow", "modes": ["royale"], "roof_default": false, "fence": true, "ground": true, "no_fall_damage": true, "royale": rules}
	if holds > 0:
		d.meta["max_players"] = holds
	return d


## A battle royale here. The bots stand still until they're told otherwise.
func _play(rules := {}, bots := 3, mode := "royale", still := true, level: LevelData = null) -> void:
	if is_instance_valid(arena):
		arena.queue_free()
		await frames(3)
	Game.params = {"level_data": level if level else _data(rules), "from_editor": true, "mode": mode, "bots": bots, "difficulty": 1, "seed": 7}
	arena = (load(Registry.path("arena_scene", "res://game/scenes/arena.tscn")) as PackedScene).instantiate()
	add_child(arena)
	await frames(4)
	if still:
		for id: int in arena.entries:
			arena.entries[id].node.brain.set("enabled", false)


func _me() -> ForgePlayer:
	return arena.body_of(arena.local_id)


func _bot(i: int) -> ForgePlayer:
	return arena.body_of(ArenaMatch.BOT_ID + i)


func _put(p: ForgePlayer, at: Vector3) -> void:
	p.dive.stop()
	p.stand_still()
	p.global_position = at + Vector3.UP * 0.05


## The player's own hands, from here on: what's in `held` they hold.
class Hands:
	extends ActorBrain
	var held := []
	var way := Vector2.ZERO

	func think(input: ActorInput, _real: float) -> void:
		for b in ActorInput.BUTTONS:
			input.set_held(b, held.has(b))
		input.move = way
		input.look = Vector2.ZERO
		input.commit()


func _hands() -> Hands:
	var p := _me()
	p.brain.queue_free()
	var h := Hands.new()
	h.body = p
	p.brain = h
	p.add_child(h)
	return h


func _press(h: Hands, what: String) -> void:
	h.held = [what]
	await frames(2)
	h.held = []
	await frames(2)


func _pickups() -> Array:
	return get_tree().get_nodes_in_group("pickup").filter(func(p: Pickup) -> bool: return not p.is_queued_for_deletion() and arena.is_ancestor_of(p))


# ------------------------------------------------------------------ the rules

func _rules() -> void:
	check("a level made for it has nothing to put right", RoyaleGame.problems(_data()).is_empty())
	var few := _data()
	for c in few.find_all("O").slice(6):
		few.set_ch(c.x, c.y, c.z, ",")
	check("one with next to no loot does", RoyaleGame.problems(few).size() == 1 and LevelValidator.check(few).any(func(i: Dictionary) -> bool: return str(i.text).contains("loot")))
	check("a rule there isn't, a weapon there isn't and half a stage are found", RoyaleGame.wrong_rules({"stagse": []}).size() == 1 and RoyaleGame.wrong_rules({"loot": {"no_such_gun": 3}}).size() == 1
		and RoyaleGame.wrong_rules({"stages": [{"wait": 3}]}).size() == 1 and RoyaleGame.wrong_rules({"from": "boat"}).size() == 1)
	check("this game's own rules are in order", RoyaleGame.wrong_rules(Registry.royale).is_empty())
	var r := RoyaleGame.rules_for(_data({"height": 40.0}))
	check("a level's rules win over the game's, and the rest is as it always is", r.height == 40.0 and r.has("stages") and r.has("spill"))
	check("only levels that name it are offered for it", MatchSetup.levels().all(func(l: Dictionary) -> bool:
		return not (l["for"] as Array).has("royale") or (LevelData.load_file(l.path).meta.modes as Array).has("royale")))
	var was := MatchSetup.choice.duplicate(true)
	MatchSetup.choice.many = {}
	MatchSetup.choice.bots = 4
	check("it starts at as many bots as fit, whatever another mode has", MatchSetup.bots_for("royale") == 15 and MatchSetup.bots_for("ffa") == 4)
	MatchSetup.choice.many = {"royale": 6}
	check("or as many as were chosen for it", MatchSetup.bots_for("royale") == 6 and MatchSetup.bots_for("royale_pairs") == 15)
	MatchSetup.choice = was


# ------------------------------------------------------------------ the ring

func _ring() -> void:
	var lv := GridLevel.create(_data())
	add_child(lv)
	await frames(2)
	var a := ClosingRing.new()
	var b := ClosingRing.new()
	var c := ClosingRing.new()
	for r: ClosingRing in [a, b, c]:
		add_child(r)
		r.plan(lv, RoyaleGame.RULES.stages, 11 if r != c else 12)
	check("the same number gives the same ring, another one another", a.stages == b.stages and a.stages != c.stages)
	var inside := true
	var ends := true
	for s in 40:
		c.plan(lv, RoyaleGame.RULES.stages, s)
		for i in range(1, c.stages.size()):
			inside = inside and (c.stages[i].a as Vector2).distance_to(c.stages[i].b) + float(c.stages[i].rb) <= float(c.stages[i].ra) + 0.1
		var end: Vector2 = c.stages[-1].b
		ends = ends and lv.walkable(int(end.x / 3.0), int(end.y / 3.0), 0) and lv.reachable(Vector3(end.x, 0, end.y), lv.spawn_points("S")[0].pos)
	check("every circle lies inside the one before", inside)
	check("the last spot can be stood on and got to", ends)
	var s0 := a.stages[0]
	check("it waits first, all of the level inside", not a.at(1.0).closing and not a.at(float(s0.shut) - 0.1).closing and a.at(1.0).r >= N * 1.5 * sqrt(2.0) - 0.1)
	var half := a.at((float(s0.shut) + float(s0.done)) * 0.5)
	check("then it closes", half.closing and is_equal_approx(half.r, (float(s0.ra) + float(s0.rb)) * 0.5))
	check("and waits again", not a.at(float(s0.done) + 0.1).closing and is_equal_approx(a.at(float(s0.done) + 0.1).r, s0.rb) and a.at(float(s0.done) + 0.1).stage == 1)
	check("in the end nothing is left", a.at(9999.0).r == 0.0 and a.at(9999.0).last)
	a.set_time(float(s0.done) + 1.0)
	var mid := Vector3((s0.b as Vector2).x, 0, (s0.b as Vector2).y)
	check("inside and outside", not a.outside(mid) and a.outside(mid + Vector3(float(s0.rb) + 2.0, 0, 0)))
	for n: Node in [a, b, c, lv]:
		n.queue_free()


# ------------------------------------------------------------------ from the air

func _drop() -> void:
	await _play()
	var g := arena.royale
	var me := _me()
	check("everybody hangs under the airship", arena.entries.values().all(func(e: Dictionary) -> bool: return e.node.dive.how == SkyDive.ABOARD))
	check("each at a place of their own", arena.entries.values().all(func(e: Dictionary) -> bool:
		return arena.entries.values().all(func(o: Dictionary) -> bool: return o == e or e.node.global_position.distance_to(o.node.global_position) > 1.0)))
	var h := _hands()
	check("the flight begins outside the level", g.ship.closed)
	await _press(h, "jump")
	check("where nobody can jump yet", me.dive.how == SkyDive.ABOARD)
	await until(8.0, func() -> bool: return not g.ship.closed)
	var from := me.global_position
	await secs(0.5)
	check("they're carried along", me.global_position.distance_to(from) > 1.0)
	await _press(h, "jump")
	check("jump lets go", me.dive.how == SkyDive.FALLING)
	from = me.global_position
	h.way = Vector2(0, -1)
	await secs(1.2)
	var fell := from.y - me.global_position.y
	check("they fall, and steer (%.0f m down, %.0f m on)" % [fell, Vector2(me.global_position.x - from.x, me.global_position.z - from.z).length()], fell > 12.0 and Vector2(me.global_position.x - from.x, me.global_position.z - from.z).length() > 6.0)
	h.way = Vector2.ZERO
	await _press(h, "jump")
	await secs(0.8)
	var slow := -me.velocity.y
	check("jump again opens the canopy (%.1f m/s)" % slow, me.dive.how == SkyDive.GLIDING and slow < SkyDive.GLIDE + 1.0)
	h.held = ["crouch"]
	await secs(0.5)
	check("crouch goes down faster", -me.velocity.y > slow + 2.0)
	check("nobody shoots up there", me.hands_busy())
	var hp := me.hp
	check("they land on their feet, unhurt", await until(12.0, func() -> bool: return me.dive.how == SkyDive.NONE) and me.hp == hp and me.is_on_floor())
	h.held = []
	check("whoever stays aboard is put out before it's gone", await until(30.0, func() -> bool: return arena.entries.values().all(func(e: Dictionary) -> bool: return e.node.dive.how != SkyDive.ABOARD)))
	check("low over the ground the canopy opens by itself, and all of them come down in the level", await until(25.0, func() -> bool: return arena.entries.values().all(func(e: Dictionary) -> bool: return e.node.dive.how == SkyDive.NONE))
		and arena.entries.values().all(func(e: Dictionary) -> bool: return e.node.is_alive() and e.node.global_position.x > 0.0 and e.node.global_position.x < N * 3.0 and e.node.global_position.z > 0.0 and e.node.global_position.z < N * 3.0))
	await _play({"from": "ground"})
	check("or they start on the ground", arena.royale.ship == null and arena.entries.values().all(func(e: Dictionary) -> bool: return e.node.dive.how == SkyDive.NONE and e.node.global_position.y < 1.0))


# ------------------------------------------------------------------ what lies about

func _what_lies() -> Array:
	return _pickups().map(func(p: Pickup) -> String: return "%s %s %s" % [p.get_meta("key", ""), p.kind, p.id])


func _loot() -> void:
	await _play({"from": "ground"})
	var once := _what_lies()
	await _play({"from": "ground"})
	check("the same number, the same things in the same places (%d)" % once.size(), once.size() > 24 and once == _what_lies())
	var me := _me()
	check("they start with their fists", me.weapons.right == "fists" and me.weapons.owned.keys() == ["fists"])
	var guns := _pickups().filter(func(p: Pickup) -> bool: return p.kind == "weapon")
	if guns.is_empty():
		print("SKIP  guns: this game has none")
		return
	check("there are guns, and rounds with them", guns.size() >= 8 and _pickups().any(func(p: Pickup) -> bool: return p.kind == "ammo"))
	var gun: Pickup = guns[0]
	var id := gun.id
	var at := gun.global_position
	_put(me, at)
	check("the first gun goes straight into the hand", await until(1.5, func() -> bool: return me.weapons.right == id))
	await secs(0.3)
	check("and is gone from there", not is_instance_valid(gun) or not gun.visible or gun.is_queued_for_deletion())
	var there := Vector3(24.5 * 3.0, 0, 21.5 * 3.0)
	_put(me, there)
	await frames(3)
	var before := _what_lies()
	me.iframe_t = 0.0
	me.take_damage({"amount": 9999.0, "source": _bot(0)})
	await frames(4)
	var left := _pickups().filter(func(p: Pickup) -> bool: return str(p.get_meta("key", "")).begins_with("spill"))
	check("whoever falls leaves it to the others", before.size() < _what_lies().size() and left.any(func(p: Pickup) -> bool: return p.kind == "weapon" and p.id == id and p.global_position.distance_to(there) < 3.0))
	await _play({"from": "ground", "start": "own"})
	check("with \"own\" everybody has what they always have", _me().weapons.owned.size() > 1 or _me().weapons.right != "fists")
	var one: String = arena.royale.guns().keys()[0]
	await _play({"from": "ground", "loot": {one: 1}})
	check("a level can say which guns there are", _pickups().all(func(p: Pickup) -> bool: return p.kind != "weapon" or p.id == one))


# ------------------------------------------------------------------ outside it

func _hurt() -> void:
	await _play({"from": "ground"})
	var g := arena.royale
	var me := _me()
	var s0 := g.ring.stages[0]
	var mid := Vector3((s0.b as Vector2).x, 0, (s0.b as Vector2).y)
	var far := Vector3(4.5, 0, 4.5)
	for c: Vector3 in [Vector3(4.5, 0, 139.5), Vector3(139.5, 0, 4.5), Vector3(139.5, 0, 139.5)]:
		far = c if c.distance_to(mid) > far.distance_to(mid) else far
	for i in 3:
		_put(_bot(i), arena.level.nearest_floor(mid) + Vector3(i * 1.5, 0, 0))
	_put(me, far)
	await secs(1.2)
	check("before it closes nobody is hurt", me.hp >= me.max_hp - 0.01)
	g.t = float(s0.done) + 0.5
	await frames(2)
	var hp := me.hp
	var others := _bot(0).hp
	await secs(2.1)
	check("outside it costs health every second (%.0f)" % (hp - me.hp), absf(hp - me.hp - float(s0.hurt if g.ring.now.stage == 0 else g.ring.stages[1].hurt) * 2.0) < 0.6)
	check("inside it doesn't", _bot(0).hp == others)
	check("they're told the way", arena.hud.marks.any(func(m: Dictionary) -> bool: return m.text == "Get inside"))
	check("and both circles are on the map", arena.hud.rings.size() == 2)
	me.hp = 1.0
	check("it can be the end of them", await until(1.5, func() -> bool: return arena.entries[arena.local_id].has("out")) and int(arena.entries[arena.local_id].place) == 4)
	MapPanel.open(arena.hud.map, null, _bot(0))
	await frames(3)
	check("the map opens in a match", ModalPanel.any_open())
	for p in get_tree().root.find_children("*", "MapPanel", true, false):
		(p as MapPanel).close()
	await frames(3)


# ------------------------------------------------------------------ out, and the end

func _out() -> void:
	await _play({"from": "ground"}, 4)
	var g := arena.royale
	var e := arena.entries
	check("five are in it", g.still_in().size() == 5 and g.words().begins_with("5 left"))
	_bot(0).iframe_t = 0.0
	_bot(0).take_damage({"amount": 9999.0, "source": _me()})
	await frames(3)
	check("the first to fall is fifth, for good", int(e[ArenaMatch.BOT_ID].place) == 5 and g.still_in().size() == 4 and int(e[arena.local_id].kills) == 1)
	_me().take_damage({"amount": 9999.0, "source": _bot(1)})
	_me().iframe_t = 0.0
	if _me().is_alive():
		_me().take_damage({"amount": 9999.0, "source": _bot(1)})
	await secs(0.5)
	check("the player is fourth", int(e[arena.local_id].place) == 4 and not arena.over)
	check("after a moment they're told, and can go on watching", await until(4.0, func() -> bool: return arena.hud.ended != "") and arena.hud.ended == "4th of 5" and g.watch != null)
	check("over the shoulder of whoever it was", g.watch.who == _bot(1) and arena.hud.watching == _bot(1))
	arena.hud.hide_end_screen()
	g.watch.next(1)
	check("or of the next one", g.watch.who != _bot(1) and g.watch.who.is_alive())
	await secs(3.5)
	check("nobody comes back", not _me().is_alive() and not _bot(0).is_alive())
	var seen := g.watch.who
	seen.iframe_t = 0.0
	seen.take_damage({"amount": 9999.0, "source": _bot(1)})
	await secs(3.0)
	check("when that one falls it looks at somebody else", is_instance_valid(g.watch.who) and g.watch.who != seen and g.watch.who.is_alive())
	var last := g.still_in().map(func(id: int) -> ForgePlayer: return arena.body_of(id))
	last[0].iframe_t = 0.0
	last[0].take_damage({"amount": 9999.0, "source": last[1]})
	await secs(0.3)
	var ended := Lang.t(arena.hud.ended)
	check("the last one standing wins: %s" % ended, arena.over and ended == "%s wins" % last[1].display_name and not g.won())
	check("everybody has a place", e.values().map(func(x: Dictionary) -> int: return int(x.get("place", 0))).reduce(func(a: int, b: int) -> int: return a + b, 0) == 15)
	await _play({"from": "ground"}, 1)
	_bot(0).iframe_t = 0.0
	_bot(0).take_damage({"amount": 9999.0, "source": _me()})
	await secs(0.3)
	check("and if that's the player, it says so", arena.over and arena.royale.won() and arena.hud.ended == "You win!")


# ------------------------------------------------------------------ two and two

func _pairs() -> void:
	await _play({"from": "ground"}, 5, "royale_pairs")
	var g := arena.royale
	var me := _me()
	check("three pairs, and the first bot is with the player", g.sides_left() == 3 and arena.entries[ArenaMatch.BOT_ID].team == arena.entries[arena.local_id].team and not Combat.hostile(me, _bot(0)) and Combat.hostile(me, _bot(1)))
	for i in 5:
		_put(_bot(i), Vector3(20.0 if i == 0 else 90.0 + i * 6.0, 0, 70.0))
	_put(me, Vector3(20.0, 0, 73.0))
	await frames(2)
	me.iframe_t = 0.0
	me.take_damage({"amount": 9999.0, "source": _bot(1)})
	await frames(3)
	check("with a mate about they only go down", me.down and not arena.entries[arena.local_id].has("out") and g.still_in().size() == 6)
	(_bot(0).brain as BotBrain).enabled = true
	check("a bot helps its mate up", await until(14.0, func() -> bool: return me.is_alive()))
	(_bot(0).brain as BotBrain).enabled = false
	me.iframe_t = 0.0
	me.take_damage({"amount": 9999.0, "source": _bot(1)})
	await frames(3)
	_bot(0).iframe_t = 0.0
	_bot(0).take_damage({"amount": 9999.0, "source": _bot(1)})
	await frames(6)
	check("nobody left to help: both are out", arena.entries[arena.local_id].has("out") and arena.entries[ArenaMatch.BOT_ID].has("out") and g.still_in().size() == 4)
	check("and share a place", int(arena.entries[arena.local_id].place) == 3 and int(arena.entries[ArenaMatch.BOT_ID].place) == 3)
	for i: int in [1, 2]:
		_bot(i).iframe_t = 0.0
		_bot(i).take_damage({"amount": 9999.0, "source": _bot(3)})
		await frames(4)
	await secs(0.3)
	var ended := Lang.t(arena.hud.ended)
	check("the last pair wins together: %s" % ended, arena.over and ended.contains(" and ") and ended.ends_with("win"))


# ------------------------------------------------------------------ bots by themselves

func _bots() -> void:
	await _play({"stages": QUICK, "flight": 8.0, "height": 45.0}, 7, "royale", false)
	var g := arena.royale
	_me().brain.set("enabled", false)
	check("every bot knows what to do", g.bots.minds.size() == 7)
	Engine.time_scale = 4.0
	var jumped := await until(20.0, func() -> bool: return arena.entries.values().filter(func(e: Dictionary) -> bool: return e.bot and e.node.dive.how != SkyDive.ABOARD).size() == 7)
	check("bots jump by themselves", jumped)
	var armed := {}
	var ended := await until(70.0, func() -> bool:
		for id: int in arena.entries:
			if RoyaleBots.armed(arena.body_of(id)):
				armed[id] = true
		return arena.over)
	Engine.time_scale = 1.0
	print("      %s after %d s, %d had a gun\n%s" % [arena.hud.ended, int(g.t), armed.size(), arena._board_text().indent("      ")])
	check("they find guns", armed.size() >= 3 or g.guns().is_empty())
	check("and it comes to an end with a winner", ended and g.still_in().size() <= 1)


# ------------------------------------------------------------------ bots nobody can see

## They're looked at ten times a second.
func _looked() -> void:
	await frames(int(FarPlay.LOOK * Engine.physics_ticks_per_second) + 3)


func _far() -> void:
	await _play({"from": "ground"}, 4, "royale", true, _wide({"from": "ground"}))
	var g := arena.royale
	var me := _me()
	var h := _hands()
	for i in 4:
		_put(_bot(i), Vector3(390.0, 0, 30.0 + i * 90.0))
	_put(me, Vector3(120.0, 0, 210.0))
	me.set_facing(PI * 0.5)                       # to the west: nobody is there
	await _looked()
	check("bots far from everybody go by numbers", g.far != null and g.far.real_ones == 0 and _bot(0).away and not _bot(0).visible and not _bot(0).can_process())
	check("and are still in it", g.still_in().size() == 5 and _bot(0).is_alive())
	var at := Vector3(270.0, 0, 210.0)
	_put(_bot(0), at)
	await _looked()
	check("150 m behind the player's back it's still numbers", _bot(0).away)
	me.set_facing(-PI * 0.5)
	await _looked()
	check("they turn round, and it stands there, right where it was", not _bot(0).away and _bot(0).visible and _bot(0).can_process() and _bot(0).global_position.distance_to(at) < 0.3)
	check("whoever is far off in front isn't", _bot(1).away and g.far.real_ones == 1)
	_put(_bot(1), at + Vector3(0, 0, FarPlay.MIX - 6.0))
	_put(_bot(2), at + Vector3(110.0, 0, 0))
	await _looked()
	check("somebody close to a real one is real too: no fight is half and half", not _bot(1).away and _bot(2).away)
	me.cam.fov = 75.0
	var plain := float(g.far.eyes()[0].far)
	me.cam.fov = 25.0
	check("through a scope it reaches further", float(g.far.eyes()[0].far) > plain * 1.5)
	me.cam.fov = 75.0
	me.set_facing(PI * 0.5)
	_put(_bot(0), me.global_position + Vector3(FarPlay.NEAR - 5.0, 0, 0))
	_put(_bot(1), Vector3(390.0, 0, 120.0))
	await _looked()
	check("near by they're real wherever one looks", not _bot(0).away and _bot(1).away)
	_bot(0).global_position.x += 12.0
	await _looked()
	check("and at the edge nobody flickers", not _bot(0).away)
	_bot(0).global_position.x += 20.0
	await _looked()
	check("until they're well beyond it", _bot(0).away)
	# the ring, and being out
	g.ring.stages[0].merge({"b": Vector2(120, 210), "r1": 40.0}, true)
	var hp := _bot(1).hp
	g.t = float(g.ring.stages[0].done) + 0.5
	await secs(1.5)
	check("the ring hurts them all the same", _bot(1).away and _bot(1).hp < hp)
	h.held = []
	me.iframe_t = 0.0
	me.take_damage({"amount": 9999.0, "source": _bot(1)})
	check("the player is out and watches the one that did it", await until(4.0, func() -> bool: return g.watch != null and g.watch.who == _bot(1)))
	await _looked()
	check("who is real now", not _bot(1).away and _bot(1).visible)
	await _play({"from": "ground"}, 2, "royale", true, _wide({"from": "ground", "far": false}))
	_put(_me(), Vector3(30, 0, 30))
	for i in 2:
		_put(_bot(i), Vector3(390, 0, 390.0 - i * 6.0))
	await _looked()
	check("a level can have them all real, all the time", arena.royale.far == null and not _bot(0).away and _bot(0).visible)


## What they do while nobody looks.
func _numbers() -> void:
	await _play({}, 5, "royale", true, _wide({"from": "ground"}))
	var g := arena.royale
	var guns := g.guns().keys()
	_put(_me(), Vector3(30.0, 0, 30.0))
	for i in 5:
		_put(_bot(i), Vector3(390.0, 0, 390.0 - i * 60.0))
	await _looked()
	if not guns.is_empty():
		var a := _bot(0)
		var b := _bot(1)
		var gun: String = guns.filter(func(id: String) -> bool: return float(Registry.weapon(id).get("range", 100.0)) >= 20.0)[0]
		var ammo := str(Registry.weapon(gun).get("ammo", ""))
		a.weapons.give(gun, true)
		if ammo != "":
			a.weapons.reserve[ammo] = 400
		a.global_position = Vector3(300, 0, 300)
		b.global_position = Vector3(312, 0, 300)
		a.set_facing(-PI * 0.5)
		var chance := func(d: float) -> float: return FarPlay.hit_chance(a.weapons.def_of(gun), (a.brain as BotBrain).skill(), d)
		check("near by they hit more often than far off, and never beyond the gun's reach", chance.call(5.0) > chance.call(float(Registry.weapon(gun).get("range", 100.0)) * 0.95) and chance.call(9999.0) == 0.0)
		check("with nothing in it a gun is no use", FarPlay.best_gun(a, 12.0) != "" and FarPlay.best_gun(b, 12.0) == "")
		var rounds := func() -> int: return int(a.weapons.reserve.get(ammo, 0)) + int(a.weapons.mags.get(gun + "|r", 0))
		var had: int = rounds.call()
		a.damage_scale *= 5.0
		(a.brain as BotBrain).enabled = true
		var fell := await until(20.0, func() -> bool: return arena.entries[ArenaMatch.BOT_ID + 1].has("out"))
		(a.brain as BotBrain).enabled = false
		check("nobody stays unhurt for being out of sight", b.iframe_t == 0.0)
		check("one with a gun beats one without, with nobody there to see it", fell and a.away and int(arena.entries[ArenaMatch.BOT_ID].kills) == 1)
		check("and it has cost rounds", ammo == "" or rounds.call() < had)
	var c := _bot(2)
	var spots := _pickups().filter(func(k: Pickup) -> bool: return k.kind == ("weapon" if not guns.is_empty() else "ammo") and k.global_position.distance_to(_me().global_position) > 250.0)
	if not spots.is_empty():
		var it: Pickup = spots[0]
		var what := it.id
		c.global_position = arena.level.nearest_floor(it.global_position + Vector3(9, 0, 0))
		(c.brain as BotBrain).enabled = true
		var key := it.get_instance_id()
		var took := await until(12.0, func() -> bool: return not is_instance_id_valid(key))
		(c.brain as BotBrain).enabled = false
		check("they walk to what lies about and take it", took and c.away and (guns.is_empty() or c.weapons.owned.has(what)))
	# two and two, and nobody looks at all
	var quick := {"from": "ground", "stages": [{"wait": 7, "close": 4, "size": 0.4, "hurt": 10}, {"wait": 2, "close": 5, "size": 0.0, "hurt": 40}], "spare": 1.0}
	var pairs := _wide(quick)
	pairs.meta.modes = ["royale_pairs"]
	await _play({}, 7, "royale_pairs", true, pairs)
	arena.royale.far.blind = true
	await _looked()
	var p := _bot(1)
	var mate := _bot(2)
	p.global_position = Vector3(200, 0, 200)
	mate.global_position = Vector3(206, 0, 200)
	for i: int in [0, 3, 4, 5, 6]:
		_bot(i).global_position = Vector3(30, 0, 30.0 + i * 50.0)
	p.iframe_t = 0.0
	p.take_damage({"amount": 9999.0, "source": _bot(4)})
	check("with a mate about they only go down there too", p.down and p.away)
	(mate.brain as BotBrain).enabled = true
	check("and the mate gets them up", await until(16.0, func() -> bool: return p.is_alive()) and mate.away)
	# and a whole one
	await _play({}, 11, "royale", false, _wide(quick))
	g = arena.royale
	g.far.blind = true
	_me().brain.set("enabled", false)
	var over := await until(80.0, func() -> bool: return arena.over)
	print("      %s after %d s\n%s" % [arena.hud.ended, int(g.t), arena._board_text().indent("      ")])
	check("a match by numbers alone comes to an end with a winner", over and g.still_in().size() <= 1 and g.far.real_ones == 0)


# ------------------------------------------------------------------ thirty and fifty

func _many() -> void:
	var d := _wide({"flight": 12.0, "height": 60.0, "stages": QUICK}, 50)
	check("a level for fifty has 49 bots, a usual one 15, and a duel is still a duel", ArenaMatch.most_bots("royale", d) == 49 and ArenaMatch.most_bots("royale", _data()) == 15 and ArenaMatch.most_bots("duel", d) == ArenaMatch.most_bots("duel"))
	var was := MatchSetup.choice.duplicate(true)
	MatchSetup.choice.many = {}
	check("the menu starts at as many as the level holds", MatchSetup.bots_for("royale", 30) == 29 and MatchSetup.bots_for("royale", 50) == 49 and MatchSetup.bots_for("royale") == 15)
	MatchSetup.choice.many = {"royale": 40}
	check("and never at more", MatchSetup.bots_for("royale", 30) == 29 and MatchSetup.bots_for("royale", 50) == 40)
	MatchSetup.choice = was
	check("a level for fifty with places for sixteen people's loot is told so", RoyaleGame.problems(d).size() == 1 and RoyaleGame.problems(d)[0].contains("150"))
	await _play({}, 49, "royale", true, d)
	var g := arena.royale
	check("fifty are in it, and no two have the same name", g.still_in().size() == 50 and arena.entries.values().map(func(e: Dictionary) -> String: return e.name).reduce(func(all: Dictionary, n: String) -> Dictionary: return all.merged({n: true}), {}).size() == 50)
	var places := range(50).map(func(i: int) -> Vector3: return g.ship.place(i))
	check("every one hangs from the airship, with room between them", places.all(func(a: Vector3) -> bool: return places.all(func(b: Vector3) -> bool: return a == b or a.distance_to(b) > 1.2)) and places.reduce(func(s: Dictionary, a: Vector3) -> Dictionary: return s.merged({a: true}), {}).size() == 50)
	check("in the air they're all real", g.far.real_ones == 49 and arena.entries.keys().all(func(id: int) -> bool: return arena.body_of(id).dive.how == SkyDive.ABOARD and arena.body_of(id).global_position.distance_to(g.ship.global_position) < 30.0))
	var small := Airship.cross(arena.level, 60.0, 12.0, 7)
	check("the one for sixteen is as it was", small._size() == 1.0 and small.place(3) == Vector3(0.8, -1.4, -5.4 + 1.35))
	small.free()
	for id: int in arena.entries:
		if id != arena.local_id:
			arena.entries[id].node.brain.set("enabled", true)
	_me().brain.set("enabled", false)
	Engine.time_scale = 3.0
	var down := await until(60.0, func() -> bool: return arena.entries.values().all(func(e: Dictionary) -> bool: return e.has("out") or e.node.dive.how == SkyDive.NONE))
	Engine.time_scale = 1.0
	check("they all come down, and nobody outside the level", down and arena.entries.values().all(func(e: Dictionary) -> bool: return e.has("out") or Rect2(0, 0, WIDE * 3.0, WIDE * 3.0).has_point(Vector2(e.node.global_position.x, e.node.global_position.z)) and e.node.global_position.y > -3.0))


# ------------------------------------------------------------------ the sample

func _sample() -> void:
	for map: Array in [["arena_harrow_vale", 16], ["arena_larkmoor", 30], ["arena_tarrow_reach", 50]]:
		if not TestKit.lacks("sample", {"levels": ["res://game/levels/%s.txt" % map[0]]}):
			await _map(map[0], map[1])


func _map(file: String, holds: int) -> void:
	var d := LevelData.load_file("res://game/levels/%s.txt" % file)
	var called := str(d.meta.name)
	var wrong := LevelValidator.check(d)
	check("%s has nothing to put right" % called, wrong.is_empty())
	for i: Dictionary in wrong:
		print("      ", i.text)
	check("it's made for %d" % holds, int(d.meta.max_players) == holds and ArenaMatch.most_bots("royale", d) == holds - 1)
	if is_instance_valid(arena):
		arena.queue_free()
		await frames(3)
	var lv := GridLevel.create(d)
	add_child(lv)
	await frames(2)
	var starts := lv.spawn_points("S")
	var from: Vector3 = starts[0].pos
	var spots := lv.spawn_points("O")
	check("all of its %d places for loot can be got to, and all %d starts" % [spots.size(), starts.size()], spots.size() >= holds * 6 and starts.size() >= holds and (spots + starts).all(func(p: Dictionary) -> bool: return lv.reachable(from, p.pos)))
	check("from a roof there's a way to the ground", spots.all(func(p: Dictionary) -> bool: return lv.open_near(p.pos + Vector3.UP * 12.0) != Vector3.INF))
	if file == "arena_harrow_vale":
		check("the top of a ramp is no roof, and a house has one", not lv.on_roof(Vector3(61.5 * 3.0, 4.2, 59.5 * 3.0)) and lv.on_roof(Vector3(49.5 * 3.0, 4.6, 49.5 * 3.0)))
	lv.queue_free()
	await frames(2)
