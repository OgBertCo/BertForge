extends Node3D
## Scripted checks for bigger fights (BERT-FORGE §7.12, §7.11): special moves, bosses that change as they
## lose health, and companions who fight beside you.
##   godot --path . res://forge/tools/fights_test.tscn [-- --only=moves|phases|shell|companions]
## It brings its own boss and its own companion, so it says the same in every game.

const ART := """
####################
#..................#
#.S..............W.#
#..................#
#..................#
#..................#
#..................#
#..................#
#................W.#
####################
"""

const BOSS := {"name": "Test boss", "boss": true, "hp": 400.0, "speed": 3.0, "weapon": "", "melee": true, "damage": 1.0, "range": 0.1, "cooldown": 99.0,
	"material": "synthetic", "height": 2.0, "radius": 0.5, "reaction": 0.05,
	"phases": [
		{"at": 0.6, "pause": 0.4, "speed": 6.0, "name": "Angrier", "event": "t_angry", "say": "Now then.", "moves": [{"move": "slam"}]},
		{"at": 0.3, "pause": 0.4, "armor": 0.5, "guard": true, "wave": {"count": 2, "kinds": [], "interval": 0.1}}]}

var results := []
var level: GridLevel
var director: MissionDirector
var player: ForgePlayer
var events := []


func _ready() -> void:
	Story.event_fired.connect(func(n: String, d: Dictionary) -> void: events.append([n, d]))
	Registry.enemies = Registry.enemies.merged({"test_boss": BOSS})
	var only := str(Game.args.get("only", ""))
	if only == "" or only == "moves":
		await _moves()
	if only == "" or only == "phases":
		await _phases()
	if only == "" or only == "shell":
		await _shell()
	if only == "" or only == "companions":
		await _companions()
	for r in results:
		print(("PASS  " if r[1] else "FAIL  ") + str(r[0]))
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("fights test: %d checks, %d failed" % [results.size(), fails])
	get_tree().quit(1 if fails > 0 else 0)


func check(what: String, ok: bool) -> void:
	results.append([what, ok])


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Waits until something is so, `sec` at most. Returns whether it was.
func until(sec: float, so: Callable) -> bool:
	for i in int(sec * Engine.physics_ticks_per_second):
		if so.call():
			return true
		await get_tree().physics_frame
	return so.call()


func _saw(what: String) -> bool:
	return events.any(func(e: Array) -> bool: return e[0] == what)


func _stage(meta := {}) -> void:
	for p in get_tree().get_nodes_in_group("projectile"):
		p.queue_free()                                 # rockets from before would come after whoever is next
	if level:
		level.queue_free()
		director.queue_free()
		await level.tree_exited
	events.clear()
	var d := LevelData.parse(ART)
	d.meta = {"name": "Ring", "mode": "mission", "objectives": [{"type": "survive", "id": "stay", "time": 9999.0}]}.merged(meta, true)
	level = GridLevel.create(d)
	add_child(level)
	player = ForgePlayer.new()
	player.setup(TestKit.hero(), ActorBrain.new(), true)
	player.position = LevelData.cell_center(9, 4, 0) + Vector3.UP * 0.05
	level.entities.add_child(player)
	director = MissionDirector.new()
	add_child(director)
	director.setup(level, player)
	director.begin()
	player.max_hp = 100000.0
	player.hp = player.max_hp
	await frames(3)


func _foe(id: String, at: Vector2i, moves := []) -> Enemy:
	var e := Enemy.create(id)
	e.def = e.def.duplicate(true)
	if not moves.is_empty():
		e.def["moves"] = moves
		e.def["phases"] = []
	level.entities.add_child(e)
	e.global_position = LevelData.cell_center(at.x, at.y, 0) + Vector3.UP * 0.05
	e.alert_to(player.global_position)
	return e


## Somebody with one move, ready at once. Returns it once the move has begun.
func _with(move: Dictionary, at: Vector2i) -> Enemy:
	var e := _foe("test_boss", at, [{"first": 0.0, "every": 60.0}.merged(move, true)])
	await until(4.0, func() -> bool: return e._move != null)
	return e


# ================================================================== special moves

func _moves() -> void:
	await _stage()
	var had := player.hp
	var e := await _with({"move": "slam", "radius": 4.0, "damage": 40.0}, Vector2i(10, 4))
	check("a slam begins with a warning (%s)" % (e._move.stage if e._move else "nothing"), e._move != null and e._move.stage == "windup" and is_instance_valid(e._move._mark))
	check("nobody is hurt by the warning", player.hp == had)
	await until(2.0, func() -> bool: return player.hp < had)
	check("then everybody near it is, and flies (%.0f)" % (had - player.hp), player.hp < had and player.velocity.y > 1.0)
	await until(3.0, func() -> bool: return e._move == null)
	check("after which it's an ordinary enemy again, and waits", e._move == null and e._moves[0].cool > 30.0)
	e.queue_free()
	await _stage()
	had = player.hp
	e = await _with({"move": "slam", "radius": 4.0, "windup": 0.5}, Vector2i(10, 4))
	await until(1.0, func() -> bool: return e._move.t < 0.12)
	player.global_position.y += 1.6
	player.velocity.y = 3.0
	await until(1.0, func() -> bool: return e._move == null or e._move.stage != "windup")
	check("a jump clears it", player.hp == had)
	e.queue_free()
	await _stage()
	had = player.hp
	e = await _with({"move": "slam", "windup": 1.0}, Vector2i(10, 4))
	e.stun(0.3)
	await frames(80)
	check("being stunned in the middle of winding up stops it", player.hp == had and e._moves[0].cool > 30.0)
	e.queue_free()
	await _stage()
	had = player.hp
	e = await _with({"move": "charge", "damage": 35.0}, Vector2i(14, 4))
	await until(3.0, func() -> bool: return player.hp < had)
	check("a charge goes through whoever stays in its lane", player.hp < had)
	e.queue_free()
	await _stage()
	had = player.hp
	e = await _with({"move": "charge", "length": 60.0, "windup": 0.6}, Vector2i(14, 4))
	player.global_position = LevelData.cell_center(9, 1, 0) + Vector3.UP * 0.05
	var dazed := await until(4.0, func() -> bool: return e._stun > 0.5)
	check("out of the lane it runs into the wall, and stands there dazed", dazed and player.hp == had)
	e.queue_free()
	await _stage()
	had = player.hp
	e = await _with({"move": "leap", "damage": 20.0}, Vector2i(15, 4))
	await until(3.0, func() -> bool: return player.hp < had)
	check("a leap comes down where you were", player.hp < had and e.global_position.distance_to(LevelData.cell_center(9, 4, 0)) < 3.0)
	e.queue_free()
	await _stage()
	had = player.hp
	e = await _with({"move": "barrage", "count": 3, "gap": 0.1, "fuse": 0.6}, Vector2i(15, 4))
	await until(4.0, func() -> bool: return player.hp < had)
	check("a barrage lands on people who stand still", player.hp < had)
	e.queue_free()
	await _stage()
	had = player.hp
	e = await _with({"move": "volley", "count": 24, "times": 1}, Vector2i(12, 4))
	await until(2.0, func() -> bool: return e._move == null or e._move.stage == "recover")
	var shots := _shots(self)
	check("a volley goes all round (%d)" % shots, shots >= 20)
	e.queue_free()
	await _stage()
	e = await _with({"move": "summon", "count": 2, "kinds": [TestKit.enemy()]}, Vector2i(12, 4))
	await until(4.0, func() -> bool: return get_tree().get_nodes_in_group("enemy").size() >= 3)
	check("a summons brings company", get_tree().get_nodes_in_group("enemy").size() == 3)


func _shots(n: Node) -> int:
	return n.find_children("*", "Node3D", true, false).filter(func(c: Node) -> bool: return c is Projectile).size()


# ================================================================== phases

func _phases() -> void:
	var helper := TestKit.enemy()
	Registry.enemies["test_boss"] = BOSS.merged({"phases": [BOSS.phases[0], BOSS.phases[1].merged({"wave": {"count": 2, "kinds": [helper], "interval": 0.1}}, true)]}, true)
	await _stage({"radio": [{"on": "phase:test_boss:2", "event": "t_radio"}]})
	var hud := HUD.new()
	add_child(hud)
	var b := _foe("test_boss", Vector2i(12, 4))
	b.stun(0.1)
	await frames(4)
	var hit := {"amount": 100000.0, "source": player, "point": b.aim_point(), "dir": Vector3.RIGHT, "headshot_ok": false}
	b.take_damage(hit)
	check("one enormous hit stops at the next phase (%.0f)" % b.hp, b.is_alive() and is_equal_approx(b.hp, 240.0) and b.phase == 2)
	check("the row changes with it", float(b.def.speed) == 6.0 and b.def.name == "Angrier" and b._moves.size() == 1)
	check("everybody hears: the story, the level's radio, the row's own event", _saw("boss_phase") and _saw("t_radio") and _saw("t_angry"))
	b.take_damage(hit)
	check("nothing gets through while it changes", b.hp == 240.0 and b.untouchable())
	check("the bar shows its new name, grey, with a mark for each phase", _bar(hud).get_node("Name").text == "Angrier" and _bar(hud).get_node("Bar").get_child_count() == 2)
	await until(2.0, func() -> bool: return not b.untouchable())
	b.take_damage(hit)
	check("then it goes on to the next", b.phase == 3 and is_equal_approx(b.hp, 120.0))
	await until(3.0, func() -> bool: return get_tree().get_nodes_in_group("enemy").size() == 3)
	await frames(60)
	b.take_damage(hit)
	check("its people have to go before it can be hurt", b.untouchable() and b.hp == 120.0 and get_tree().get_nodes_in_group("enemy").size() == 3)
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		if e != b:
			e._die(player, Vector3.ZERO)
	check("and then it can", await until(2.0, func() -> bool: return not b.untouchable()))
	b.take_damage(hit)
	check("after the last phase it dies", not b.is_alive())
	await frames(3)
	check("and its bar goes", hud._bosses.get_child_count() == 0)
	hud.queue_free()
	var one := _foe("test_boss", Vector2i(12, 4))
	one._bleed_t = 5.0
	one._bleed_dps = 100000.0
	await frames(3)
	check("bleeding can't skip a phase either", one.is_alive() and one.phase == 2)
	one.queue_free()


# ================================================================== plates, a beam, a pulse, and what comes after you

const SHELL := {"hp": 50.0, "shelled": 0.1, "stun": 0.3, "box": [0.9, 0.7, 0.12], "at": [[0, 1.4, -0.7, 0], [0, 0.6, -0.7, 0]],
	"bare": {"speed": 7.0, "moves": [{"move": "slam"}], "say": "Oh."}}


func _shell() -> void:
	Registry.enemies["test_shell"] = BOSS.merged({"plates": SHELL, "phases": []}, true)
	await _stage({"radio": [{"on": "plate:test_shell:1", "event": "t_one"}, {"on": "plate:test_shell:0", "event": "t_bare"}]})
	var hud := HUD.new()
	add_child(hud)
	var b := _foe("test_shell", Vector2i(12, 4))
	await frames(4)
	b.stun(30.0)
	b.set_facing(PI * 0.5)
	var hit := {"amount": 40.0, "source": player, "point": b.aim_point(), "dir": Vector3.RIGHT, "headshot_ok": true}
	var full := b.hp
	b.take_damage(hit)
	check("with its plates on, hardly anything gets through (%.1f of 40)" % (full - b.hp), is_equal_approx(full - b.hp, 4.0))
	await frames(2)
	var eye := player.global_position + Vector3.UP * 1.4
	var seen := Combat.ray(get_world_3d().direct_space_state, eye, b.global_position + Vector3.UP * 1.4, [player])
	check("a shot at its chest meets a plate", not seen.is_empty() and seen.collider is BossPlate)
	check("its own shots don't", not Combat.ray(get_world_3d().direct_space_state, b.eye(), eye, b._not_me()).get("collider") is BossPlate)
	full = b.hp
	Combat.apply(b.plates[0], hit)
	check("what hits a plate wears the plate, and nothing else", b.hp == full and is_equal_approx(b.plates[0].hp, 50.0 * b._tough - 40.0))
	var loose := get_tree().get_nodes_in_group("damageable").size()
	Combat.apply(b.plates[0], hit.merged({"amount": 200.0}, true))
	await frames(2)
	check("worn through, it comes off", b.plates_left() == 1 and b.plates[0].gone and not b.plates[0].visible and loose > 0 and _saw("boss_plate") and _saw("t_one"))
	check("the bar stays grey while one is on", b.plates_left() == 1 and not b.stripped)
	Combat.apply(b.plates[1], hit.merged({"amount": 200.0}, true))
	await frames(2)
	check("with the last of them it changes, as in a phase", b.stripped and float(b.def.speed) == 7.0 and b._moves.size() == 1 and _saw("t_bare"))
	full = b.hp
	b.take_damage(hit.merged({"headshot_ok": false}, true))
	check("and then it can be hurt", full - b.hp > 30.0)
	b.queue_free()
	Registry.enemies["test_rich"] = BOSS.merged({"boss": false, "phases": [], "loot": [{"kind": "ammo", "item": "bullets", "count": 9, "chance": 1.0}, {"kind": "health", "count": 5, "chance": 0.0}]}, true)
	var rich := _foe("test_rich", Vector2i(12, 4))
	await frames(2)
	rich.take_damage(hit.merged({"amount": 9999.0}, true))
	await frames(3)
	var left := get_tree().get_nodes_in_group("pickup").filter(func(p: Pickup) -> bool: return p.kind in ["ammo", "health"] and p.amount in [9.0, 5.0])
	check("somebody beaten can leave ammunition behind", left.size() == 1 and left[0].kind == "ammo" and left[0].id == "bullets")
	hud.queue_free()

	Registry.enemies["test_boss"] = BOSS
	await _stage()
	# the beam: at whoever stands still, not at whoever is behind something, and no faster than it says
	var e := await _with({"move": "beam", "windup": 0.5, "lasts": 1.2, "damage": 50.0}, Vector2i(12, 4))
	check("a beam warns first", e._beam != null and e._beam.shows() and not e._beam.is_on())
	var had := player.hp
	await frames(10)
	check("and doesn't hurt yet", player.hp == had)
	await until(3.0, func() -> bool: return e._move == null)
	check("then it burns whoever stands in it (%.0f)" % (had - player.hp), had - player.hp > 15.0 and not e._beam.shows())
	e.queue_free()
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 4.0, 3.0)
	cs.shape = box
	wall.add_child(cs)
	level.add_child(wall)
	wall.global_position = player.global_position + Vector3(2.0, 1.5, 0.0)
	e = _foe("test_boss", Vector2i(12, 4), [{"move": "beam", "windup": 0.3, "lasts": 0.8, "first": 0.0, "every": 60.0}])
	e.target = player
	e._move = e._moves[0]
	e._move.start()
	had = player.hp
	await until(3.0, func() -> bool: return e._move == null)
	check("nobody behind a wall", player.hp == had)
	e.queue_free()
	wall.queue_free()
	await frames(3)

	e = await _with({"move": "pulse", "windup": 0.4, "radius": 6.0, "range": [0.0, 9.0]}, Vector2i(10, 4))
	had = player.hp
	await until(3.0, func() -> bool: return player.velocity.length() > 6.0)
	check("a pulse throws off whoever is close", player.velocity.x < -5.0 and player.velocity.y > 1.0)
	await until(3.0, func() -> bool: return e._move == null)
	check("and hurts them", player.hp < had)
	e.queue_free()
	player.global_position = LevelData.cell_center(9, 4, 0) + Vector3.UP * 0.05
	player.velocity = Vector3.ZERO
	await frames(20)

	e = await _with({"move": "seekers", "windup": 0.2, "count": 4, "gap": 0.1}, Vector2i(14, 4))
	await until(2.0, func() -> bool: return _seekers().size() >= 4)
	var out := _seekers()
	check("rockets come after you (%d)" % out.size(), out.size() == 4 and out.all(func(p: Projectile) -> bool: return p.homing_target == player and p.shootable))
	had = player.hp
	if not out.is_empty():
		var p: Projectile = out[0]
		for i in range(1, mini(out.size(), 3)):            # they fan out as they like: two of them close by
			(out[i] as Projectile).global_position = p.global_position + Vector3(0.0, 0.5 * i, 0.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		Combat.apply(p, {"amount": 5.0, "source": player, "point": p.global_position, "dir": Vector3.RIGHT, "kind": "bullet"})
		await frames(2)
		check("and can be shot down", not is_instance_valid(p) or p._spent or p.is_queued_for_deletion())
	check("along with the ones flying beside it", _seekers().size() <= 2)
	e.queue_free()
	await frames(3)
	e = await _with({"move": "seekers", "windup": 0.2, "count": 3, "gap": 0.3}, Vector2i(14, 4))
	had = player.hp
	check("left alone, they arrive", await until(8.0, func() -> bool: return player.hp < had))
	e.queue_free()


func _seekers() -> Array:
	return get_tree().get_nodes_in_group("projectile").filter(func(p: Projectile) -> bool: return p.homing > 0.0 and not p.is_queued_for_deletion())


func _bar(h: HUD) -> Control:
	return h._bosses.get_child(0)


# ================================================================== companions

const FRIEND := {"name": "Tester", "damage": 0.5, "gets_up": 2.0, "near": 3.0, "hp": 90.0, "lines": {"join": ["Here."], "down": ["Ow."]}}


func _friend(at: Vector2i) -> Companion:
	var c := party.join("test_friend", LevelData.cell_center(at.x, at.y, 0), 0.0, true)
	(c.brain as CompanionBrain).enabled = true
	return c


var party: Party


## A stage with the player at (3, 4), somebody who isn't the player's character, and nobody else.
func _with_party(meta := {}) -> void:
	await _stage(meta)
	player.global_position = LevelData.cell_center(3, 4, 0) + Vector3.UP * 0.05
	if is_instance_valid(party):
		party.queue_free()
	party = Party.new()
	add_child(party)
	party.setup(level, player)


func _companions() -> void:
	var others := Registry.characters.keys().filter(func(k: String) -> bool: return k != TestKit.hero())
	var who: String = others[0] if not others.is_empty() else TestKit.hero()
	if others.is_empty():                    # a game with one character: somebody with the same body will do
		who = "test_other"
		Registry.characters = Registry.characters.merged({who: Registry.character(TestKit.hero())})
	var gun := ""
	for w: String in Registry.weapon_order:
		if Registry.weapons[w].get("type", "hitscan") == "hitscan" and int(Registry.weapons[w].get("mag", 0)) > 0:
			gun = w
			break
	Registry.weapons = Registry.weapons.merged({"test_gun": {"name": "Test gun", "type": "hitscan", "ammo": "bullets", "mag": 12, "damage": 20.0,
		"rate": 0.12, "auto": true, "reload": 0.8, "range": 90.0, "spread": 1.0, "model": Registry.weapon(gun).get("model", gun)}})
	Registry.companions = {"test_friend": FRIEND.merged({"character": who, "start_weapons": ["fists", "test_gun"], "start_weapon": "test_gun", "signature": "test_gun", "abilities": []})}
	await _with_party()
	var c := _friend(Vector2i(8, 4))
	await frames(4)
	check("a companion has the character's body and the row's own numbers", c.char_id == who and c.max_hp == 90.0 and c.damage_scale == 0.5 and c.display_name == "Tester")
	check("they aren't the player", not c.is_in_group("player") and get_tree().get_nodes_in_group("player").size() == 1 and not Combat.hostile(player, c))
	check("they come to you", await until(4.0, func() -> bool: return c.global_position.distance_to(player.global_position) < 4.0))
	await frames(120)
	check("and stop near you", c.hspeed() < 0.5 and c.global_position.distance_to(player.global_position) < 4.0)
	# in the line of fire
	c.global_position = player.global_position + Vector3(2, 0, 0)
	c.brain.enabled = false
	var e := _foe("test_boss", Vector2i(9, 4))
	e.frozen = true
	e.def["phases"] = []
	await frames(3)
	var hp := e.hp
	player.set_facing(-PI / 2.0)
	player.weapons.defs.clear()
	player.weapons._add_owned("test_gun")
	player.weapons.right = "test_gun"
	player.weapons.left = ""
	var way := (e.aim_point() - player.head.global_position).normalized()
	player.weapons._hitscan(get_world_3d().direct_space_state, player.head.global_position, way, player.weapons.def_of("test_gun"), "test_gun",
		player.head.global_position, Color.WHITE, 1, false, [player] + Combat.friends(player))
	check("your shots go past them and hit what's behind", e.hp < hp and c.hp == c.max_hp)
	hp = c.hp
	Combat.blast(self, c.global_position + Vector3.UP, 4.0, 60.0, player)
	check("your grenades leave them alone", c.hp == hp)
	# fights
	c.brain.enabled = true
	e.state = "idle"
	e.hp = e.max_hp
	player.brain.set("enabled", false)
	await frames(200)
	check("they don't start a fight", e.hp == e.max_hp and c.weapons.mag("r") == 12)
	e.global_position = LevelData.cell_center(6, 4, 0) + Vector3.UP * 0.05
	e.alert_to(player.global_position)
	e.state = "chase"
	check("but they join one", await until(12.0, func() -> bool: return e.hp < e.max_hp))
	check("they reload, and don't run out", await until(8.0, func() -> bool: return c.weapons.reloading()) and c.weapons.reserve_for("r") >= 12)
	check("they stay near you all the while", c.global_position.distance_to(player.global_position) < 14.0)
	e.queue_free()
	await _with_party()
	c = _friend(Vector2i(4, 5))
	# down and up
	c.take_damage({"amount": 9999.0, "point": c.global_position, "dir": Vector3.RIGHT})
	check("they go down instead of dying", c.dead and not c.is_alive() and is_instance_valid(c) and _saw("companion_down") and c.body_model.stance == "down")
	check("and ask for help", c.interact_prompt(player) == "Help Tester up")
	c.interact(player)
	check("help gets them up", c.is_alive() and is_equal_approx(c.hp, 90.0 * Companion.HELPED) and c.body_model.stance == "")
	c.iframe_t = 0.0
	c.take_damage({"amount": 9999.0, "point": c.global_position, "dir": Vector3.RIGHT})
	check("left alone, they get up by themselves", await until(3.0, func() -> bool: return c.is_alive()) and c.hp < 90.0 * 0.5)
	# orders
	player.set_facing(-PI / 2.0)
	c.interact(player)
	check("told to wait, they wait", c.waiting)
	player.global_position = LevelData.cell_center(13, 4, 0) + Vector3.UP * 0.05
	await frames(240)
	check("however far you go", c.global_position.distance_to(player.global_position) > 20.0)
	c.come()
	check("and come when they're called", await until(8.0, func() -> bool: return c.global_position.distance_to(player.global_position) < 5.0))
	player.head.global_position = player.global_position + Vector3.UP * 1.6
	var there := LevelData.cell_center(16, 6, 0)
	party.point(Transform3D(Basis.looking_at(there - player.head.global_position), player.head.global_position))
	check("pointing at the floor sends them there", c.waiting and await until(6.0, func() -> bool: return c.global_position.distance_to(there) < 2.5))
	party.call_back()
	e = _foe("test_boss", Vector2i(16, 2))
	e.def["phases"] = []
	e.frozen = true
	e.state = "idle"
	await frames(2)
	party.point(Transform3D(Basis.looking_at(e.aim_point() - player.head.global_position), player.head.global_position))
	check("pointing at an enemy sets them on it", (c.brain as CompanionBrain).ordered == e and await until(12.0, func() -> bool: return e.hp < e.max_hp))
	e.queue_free()
	await frames(2)
	# left behind
	c.global_position = LevelData.cell_center(1, 8, 0) + Vector3.UP * 0.05
	c.brain.set("_behind", 100.0)
	await frames(4)
	check("left behind, they turn up where you aren't looking", c.global_position.distance_to(player.global_position) < 4.0
		and (-player.global_basis.z).dot((c.global_position - player.global_position).normalized()) < 0.5)
	# remembered
	c.hp = 60.0
	c.stay(c.global_position)
	var saved := party.save_state()
	await _with_party()
	party.load_state(saved)
	var back := party.find("test_friend")
	check("a checkpoint brings them back as they were", back != null and back.hp == 60.0 and back.waiting)
	party.leave("test_friend")
	check("they can leave", party.members.is_empty())
	# who comes along
	Life.party.clear()
	check("the level says who comes", Party.ids_for({}, {"companions": ["test_friend", "nobody"]}, TestKit.hero()) == ["test_friend"])
	check("nobody comes along with themselves", Party.ids_for({}, {"companions": ["test_friend"]}, who).is_empty())
	Registry.companions["test_twin"] = {"character": TestKit.hero()}
	check("a choice takes the first who can", Party.ids_for({}, {"companions": [["test_twin", "test_friend"]]}, TestKit.hero()) == ["test_friend"])
	Progress.in_story = true
	DialogueRunner.run([["join", "test_friend"]])
	check("somebody asked in the story joins, there and on the next jobs", party.find("test_friend") != null and Life.party == ["test_friend"]
		and DialogueRunner.check({"with": "test_friend"}) and Party.ids_for({"story": true}, {}, TestKit.hero()) == ["test_friend"])
	check("unless the level says nobody may come", Party.ids_for({"story": true}, {"companions": false}, TestKit.hero()).is_empty())
	var kept: Dictionary = Life.to_dict()
	Life.party = []
	Life.from_dict(kept)
	check("the story's save knows", Life.party == ["test_friend"])
	DialogueRunner.run([["leave", "test_friend"]])
	check("and they can go home again", Life.party.is_empty() and party.members.is_empty())
	Progress.in_story = false
	var npc := ForgeNPC.new()
	npc.opts = {"companion": "test_friend"}
	level.entities.add_child(npc)
	npc.global_position = LevelData.cell_center(12, 5, 0)
	await frames(2)
	check("somebody met on the way can be asked", npc.interact_prompt(player) == "Ask Tester to come along")
	npc.interact(player)
	await frames(2)
	check("and comes from where they stood", not is_instance_valid(npc) and party.find("test_friend") != null
		and party.find("test_friend").global_position.distance_to(LevelData.cell_center(12, 5, 0)) < 2.0)
