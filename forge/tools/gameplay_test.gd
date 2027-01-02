extends Node3D
## Scripted checks for movement, Reflex Time, weapons, melee, every ability, every enemy type and
## ragdolls (BERT-FORGE §14 --<feature>-test). Players are driven through ActorInput by a script
## brain, exactly like a human or a bot, so the checks exercise the real code paths.
##   godot --path . res://forge/tools/gameplay_test.tscn
## Prints PASS / FAIL per check and exits 1 if any failed.
## Movement and weapons use the sample game's firing range and operators, the ability checks its kits,
## and the reactions and blood its enemies: a game without them skips those sections (TestKit), and can
## point them at its own content. The enemy lanes and match rules are generic (every enemy is tested).

const DT := 1.0 / 120.0
const RANGE := "res://game/levels/range.txt"

var level: GridLevel
var results := []


## Holds buttons and a move vector; taps are one-tick presses.
class ScriptBrain:
	extends ActorBrain
	var hold := {}
	var move := Vector2.ZERO
	var taps: Array = []

	func think(input: ActorInput, _real: float) -> void:
		for b in ActorInput.BUTTONS:
			input.set_held(b, hold.get(b, false))
		input.move = move
		input.look = Vector2.ZERO
		input.commit()
		for t in taps:
			input.tap(t)
		taps.clear()


func _ready() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(40, 40, 60)
	cam.look_at(Vector3(40, 0, 30))
	cam.current = true
	var only := str(Game.args.get("only", ""))      # --only=movement|weapons|abilities|drink|bunfu|sounds|enemies|reactions|blood
	if only == "" or only == "movement" or only == "weapons":
		await _movement()
	if only == "" or only == "weapons":
		await _weapons()
	if only == "" or only == "abilities":
		await _abilities()
	if only == "" or only == "abilities" or only == "drink":
		await _drunk()
		await _bert()
	if only == "" or only == "abilities" or only == "bunfu":
		await _orbit()
	if only == "" or only == "abilities" or only == "sounds":
		await _sounds()
	if only == "" or only == "enemies":
		await _enemies()
	if only == "" or only == "enemies" or only == "reactions":
		await _reactions()
	if only == "" or only == "enemies" or only == "blood":
		await _blood()
	_rules()
	for r in results:
		print(("PASS  " if r[1] else "FAIL  ") + str(r[0]))
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("gameplay test: %d checks, %d failed" % [results.size(), fails])
	if not Game.args.has("autoshot"):
		get_tree().quit(1 if fails > 0 else 0)


func check(what: String, ok: bool) -> void:
	results.append([what, ok])


func secs(t: float) -> void:
	await get_tree().create_timer(t, false, true).timeout


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _use_level(d: LevelData) -> void:
	if level:
		level.queue_free()
		await frames(2)
	level = GridLevel.create(d)
	add_child(level)
	await frames(2)


func _flat(w: int, h: int) -> LevelData:
	var d := LevelData.blank(w, h, 1)
	d.meta = {"name": "test", "mode": "mission", "objectives": [{"type": "event", "event": "never"}]}
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			d.set_ch(x, y, 0, ",")
	return d


## A player of `id` at a world position, facing `yaw` (0 = north / -z), driven by a ScriptBrain.
func _player(id: String, at: Vector3, yaw := 0.0) -> ForgePlayer:
	var b := ScriptBrain.new()
	var p := ForgePlayer.new()
	p.setup(id, b, false)
	p.reflex_enabled = true
	p.position = at + Vector3.UP * 0.05
	p.rotation.y = yaw
	level.entities.add_child(p)
	return p


func _enemy(kind: String, at: Vector3, frozen := true, yaw := 0.0) -> Enemy:
	var e := Enemy.create(kind)
	e.frozen = frozen
	e.rotation.y = yaw
	level.entities.add_child(e)
	e.global_position = at + Vector3.UP * 0.05
	e.frozen = frozen
	return e


func _reset(p: ForgePlayer, at: Vector3, yaw: float) -> void:
	p.global_position = at + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO
	p.yaw = yaw
	p.rotation.y = yaw
	p.pitch = 0.0
	p.sprinting = false
	p.sliding = false
	p.momentum = false
	p.kicks = 0
	(p.brain as ScriptBrain).hold = {}
	(p.brain as ScriptBrain).move = Vector2.ZERO
	await frames(3)


## Pitch the head so the aim ray passes through `target`.
func _aim_at(p: ForgePlayer, target: Vector3) -> void:
	var to := target - p.head.global_position
	p.yaw = atan2(-to.x, -to.z)
	p.rotation.y = p.yaw
	p.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	p.head.rotation.x = p.pitch


# ================================================================== movement (§4)

func _movement() -> void:
	if TestKit.lacks("movement", {"levels": [RANGE], "characters": ["nova"]}):
		return
	await _use_level(LevelData.load_file("res://game/levels/range.txt"))
	var east := -PI / 2.0
	var lane := LevelData.cell_center(2, 17, 0)
	var p := _player("nova", lane, east)
	var b := p.brain as ScriptBrain
	await frames(4)
	var walk_want := p.walk * float(p.profile.get("speed", 1.0))
	# walk
	b.move = Vector2(0, -1)
	await secs(0.7)
	check("walking reaches walk speed (%.1f of %.1f m/s)" % [p.hspeed(), walk_want], absf(p.hspeed() - walk_want) < 0.8)
	# latched sprint: tap once, it stays on without holding
	b.taps.append("sprint")
	await secs(0.7)
	var sprint_want := p.sprint * float(p.profile.get("speed", 1.0))
	check("a sprint tap latches sprint (%.1f m/s, latched %s)" % [p.hspeed(), p.sprinting], p.sprinting and absf(p.hspeed() - sprint_want) < 0.9)
	# slide from a sprint: faster than sprinting, then it ends on its own
	b.taps.append("crouch")
	await frames(3)
	var slide_speed := p.hspeed()
	check("crouching at a sprint slides, faster than sprinting (%.1f m/s)" % slide_speed, p.sliding and slide_speed > sprint_want)
	await secs(2.0)
	check("the slide ends by itself", not p.sliding)
	# jump and land
	await _reset(p, lane, east)
	b.taps.append("jump")
	await secs(0.2)
	var up := p.global_position.y
	await secs(1.2)
	check("jumping leaves the floor and lands (peak %.2f m)" % up, up > 0.5 and p.is_on_floor())
	# wall kick: flying at the shaft wall, Jump bounces off it
	await _reset(p, Vector3(64.9, 1.6, 43.5), east)
	p.velocity = Vector3(8.0, 1.5, 0.0)
	b.taps.append("jump")
	await frames(3)
	check("jumping into a wall mid-air wall-kicks off it (kicks %d, vx %.1f)" % [p.kicks, p.velocity.x], p.kicks == 1 and p.velocity.x < -3.0)
	# mantle: from the second kick of a chain, a ledge within reach pulls you up onto it
	await _reset(p, Vector3(65.45, 2.6, 43.5), east)
	p.kicks = 2
	await secs(1.0)
	check("a ledge in reach after two kicks is mantled (y %.2f, x %.2f)" % [p.global_position.y, p.global_position.x],
		p.global_position.y > 4.3 and p.global_position.x > 66.0)
	# enemy kick: Jump at an enemy hurts it and bounces you off
	await _reset(p, LevelData.cell_center(7, 17, 0), east)
	var e := _enemy("trooper", LevelData.cell_center(7, 17, 0) + Vector3(1.3, 0, 0))
	e.hp = 1000.0
	await frames(2)
	p.global_position.y += 0.6
	p.velocity = Vector3(5.0, 1.0, 0.0)
	b.taps.append("jump")
	await frames(3)
	check("jumping at an enemy kicks it (hp %d, kicks %d)" % [int(e.hp), p.kicks], e.hp < 1000.0 and p.kicks == 1)
	e.queue_free()
	# Reflex Time: aiming while moving fast slows the world and drains the gauge
	await _reset(p, lane, east)
	b.move = Vector2(0, -1)
	b.taps.append("sprint")
	await secs(0.5)
	var g0 := p.gauge
	b.hold["aim"] = true
	await secs(0.6)
	check("aiming at speed starts Reflex Time (on %s, scale %.2f, gauge %d -> %d)" % [p.reflex_on, p.reflex_ts, int(g0), int(p.gauge)],
		p.reflex_on and p.reflex_ts < 0.8 and p.gauge < g0)
	b.hold = {}
	b.move = Vector2.ZERO
	await secs(0.6)
	check("Reflex Time ends when you stop (scale %.2f)" % p.reflex_ts, not p.reflex_on and p.reflex_ts > 0.95)
	p.queue_free()
	# Pip's charged jump: hold Jump, release, launch the way you look
	var lane2 := LevelData.cell_center(2, 14, 0)
	var pip := _player("pip", lane2, east)
	var pb := pip.brain as ScriptBrain
	await frames(4)
	await frames(20)
	pb.hold["jump"] = true
	await secs(1.0)
	var charged := pip.charging
	pb.hold["jump"] = false
	var x0 := pip.global_position.x
	await secs(0.7)
	check("Pip's held jump charges and launches forward (%.1f m)" % (pip.global_position.x - x0), charged and pip.global_position.x - x0 > 6.0)
	pip.queue_free()
	# Silas's dodge roll: double-tap a direction from standing
	var silas := _player("silas", lane2, east)
	var sb := silas.brain as ScriptBrain
	await frames(4)
	var rolled := false
	for m: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2.ZERO, Vector2(1, 0)]:
		sb.move = m
		await frames(3)
		rolled = rolled or silas.rolling
	check("Silas double-tapping a direction dodge-rolls", rolled)
	silas.queue_free()
	await frames(2)


# ================================================================== weapons & melee (§6)

func _weapons() -> void:
	if TestKit.lacks("weapons", {"levels": [RANGE], "characters": ["nova"], "weapons": ["shotgun", "hammer"]}):
		return
	# range dummies at row 3; stand 6 m south of the one at (14, 3)
	var dummy: TrainingDummy = null
	for t in get_tree().get_nodes_in_group("damageable"):
		if t is TrainingDummy and LevelData.world_to_cell((t as Node3D).global_position) == Vector3i(14, 3, 0):
			dummy = t
	check("the range has its training dummies", dummy != null)
	if dummy == null:
		return
	var spot := dummy.global_position + Vector3(0, 0, 6.0)
	var p := _player("nova", spot, 0.0)
	var b := p.brain as ScriptBrain
	var heads := [0]
	p.hit_confirmed.connect(func(head: bool, _k: bool) -> void:
		if head:
			heads[0] += 1)
	await frames(4)
	b.hold["aim"] = true
	await secs(0.35)
	# body shot with the paired sidearms: both guns fire, the dummy takes it
	_aim_at(p, dummy.global_position + Vector3.UP * 1.0)
	var t0 := dummy._total
	var mr := p.weapons.mag("r")
	var ml := p.weapons.mag("l")
	b.taps.append("fire")
	await secs(0.25)
	b.taps.append("fire")
	await secs(0.3)
	check("hitscan sidearm hits the dummy (%d damage)" % int(dummy._total - t0), dummy._total > t0)
	check("twin sidearms fire both guns (mags %d|%d -> %d|%d)" % [mr, ml, p.weapons.mag("r"), p.weapons.mag("l")],
		p.weapons.mag("r") < mr and p.weapons.mag("l") < ml)
	# headshot
	_aim_at(p, dummy.global_position + Vector3.UP * 1.65)
	await frames(2)
	b.taps.append("fire")
	await secs(0.3)
	check("a shot to the head registers a headshot", heads[0] > 0)
	# reload refills the magazines from reserve
	var reserve0 := int(p.weapons.reserve.get("bullets", 0))
	b.taps.append("reload")
	await secs(2.0)
	check("reloading refills both magazines from reserve (%d|%d, reserve %d -> %d)" % [p.weapons.mag("r"), p.weapons.mag("l"), reserve0, int(p.weapons.reserve.get("bullets", 0))],
		p.weapons.mag("r") == int(p.weapons.wr().get("mag", 0)) and p.weapons.mag("l") == int(p.weapons.wl().get("mag", 0)) and int(p.weapons.reserve.get("bullets", 0)) < reserve0)
	# shotgun: several pellets land
	p.weapons.give("shotgun")
	p.weapons.add_ammo("shells", 20)
	await secs(0.8)
	_aim_at(p, dummy.global_position + Vector3.UP * 1.0)
	t0 = dummy._total
	b.taps.append("fire")
	await secs(0.3)
	var pellet := float(Registry.weapon("shotgun").get("damage", 11.0))
	check("a shotgun blast lands several pellets (%d damage, pellet %d)" % [int(dummy._total - t0), int(pellet)], dummy._total - t0 > pellet * 2.5)
	# a projectile weapon travels and hits
	p.weapons.give("plasma")
	p.weapons.add_ammo("cells", 100)
	await secs(0.8)
	_aim_at(p, dummy.global_position + Vector3.UP * 1.0)
	t0 = dummy._total
	b.taps.append("fire")
	b.hold["fire"] = true
	await secs(0.6)
	b.hold["fire"] = false
	check("a projectile weapon's shots fly and hit (%d damage)" % int(dummy._total - t0), dummy._total > t0)
	b.hold = {}
	p.queue_free()
	await secs(3.2)                                   # let the dummy's tally reset
	# melee combo with fists: three swings, the finisher hits hardest
	var m := _player("nova", dummy.global_position + Vector3(0, 0, 1.6), 0.0)
	var mb := m.brain as ScriptBrain
	await frames(4)
	m.weapons._switch_to("fists")
	await secs(0.6)
	_aim_at(m, dummy.global_position + Vector3.UP * 1.1)
	var hits: Array = []
	for i in 4:
		var before := dummy._total
		mb.taps.append("fire")
		await secs(0.5)
		hits.append(dummy._total - before)
	check("a fist combo lands every swing (%s)" % str(hits.map(func(h: float) -> int: return int(h))), hits.slice(0, 4).all(func(h: float) -> bool: return h > 0.0))
	check("the combo's fourth blow hits hardest", hits[3] > hits[0])
	m.queue_free()
	# blocking with the blade cuts a frontal hit
	var s := _player("silas", spot, 0.0)
	var sb := s.brain as ScriptBrain
	await frames(4)
	s.weapons._switch_to("blade")
	await secs(0.6)
	sb.hold["aim"] = true
	await frames(3)
	var foe := _enemy("trooper", spot + Vector3(0, 0, -5))
	var r := s.take_damage({"amount": 40.0, "dir": Vector3(0, 0, 1), "source": foe, "point": s.global_position + Vector3.UP})
	check("guarding with the blade cuts a frontal hit (40 -> %d)" % int(r.get("dealt", 40.0)), s.weapons.blocking and float(r.get("dealt", 40.0)) < 15.0)
	foe.queue_free()
	s.queue_free()
	await _sights(spot)
	# ragdolls: a kill becomes physics bodies that fall and rest on the floor
	var victim := _enemy("trooper", LevelData.cell_center(20, 10, 0))
	await frames(3)
	var before_rd := get_tree().current_scene.find_children("Ragdoll", "Node3D", false, false).size()
	Combat.apply(victim, {"amount": 9999.0, "point": victim.global_position + Vector3.UP, "dir": Vector3.FORWARD, "launch": Vector3.FORWARD * 6.0})
	await secs(2.0)
	var rds := get_tree().current_scene.find_children("Ragdoll", "Node3D", false, false)
	var bodies: Array = []
	if rds.size() > before_rd:
		bodies = (rds[rds.size() - 1] as Node).find_children("*", "RigidBody3D", true, false)
	var resting := bodies.all(func(rb: Node) -> bool: return (rb as Node3D).global_position.y > -0.3)
	check("a kill becomes a ragdoll that rests on the floor (%d bodies)" % bodies.size(), bodies.size() >= 6 and resting)
	for rd in rds:
		rd.queue_free()


## Every gun, plain and drawn: aim it and nothing but its own sights may be near the crosshair.
func _sights(spot: Vector3) -> void:
	for id: String in ["nova", "ida"]:
		var p := ForgePlayer.new()
		p.setup(id, ScriptBrain.new(), true)
		p.position = spot + Vector3.UP * 0.05
		level.entities.add_child(p)
		await frames(3)
		var bad: Array[String] = []
		var n := 0
		for w: String in Registry.weapons:
			if not (Registry.weapon(w) as Dictionary).has("hip_r"):
				continue
			n += 1
			p.weapons.owned[w] = 1
			p.weapons.right = w
			p.weapons.left = ""
			p.weapons._refresh_models()
			var by := p.weapons.viewmodel.blocks_aim()
			if by != "":
				bad.append("%s: %s" % [w, by])
		check("aiming any of %d guns leaves %s a clear view%s" % [n, id, ": " + ", ".join(bad) if not bad.is_empty() else ""], bad.is_empty() and n > 0)
		p.queue_free()
		await frames(2)


## A sensed enemy shows only while something hides them, and never during a cutscene.
func _sensed(e: Enemy, mark: Sensed) -> void:
	await secs(0.6)
	check("a sensed enemy in plain view isn't painted", not mark.showing())
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6, 0.2, 6)
	cs.shape = box
	wall.add_child(cs)
	level.add_child(wall)
	wall.global_position = e.global_position + Vector3.UP * 3.0          # the camera looks down from above
	await secs(0.6)
	check("one behind a wall shows through it", mark.showing())
	var left := mark.left
	Cutscene.current = Cutscene.new()
	await secs(0.3)
	check("a cutscene hides the mark, and it keeps its time", not mark.showing() and is_equal_approx(mark.left, left))
	Cutscene.current.free()
	Cutscene.current = null
	await secs(0.6)
	check("it's back after the scene", mark.showing())
	wall.queue_free()
	mark.left = 0.0
	await secs(0.6)
	check("and it ends by itself", Sensed.on(e) == null and e.find_children("*", "MeshInstance3D", true, false).all(func(m: MeshInstance3D) -> bool: return m.material_overlay == null))


# ================================================================== a few drinks too many (§4.15)

func _drunk() -> void:
	await _use_level(_flat(20, 20))
	var c := LevelData.cell_center(10, 14, 0)
	var p := _player(TestKit.hero(), c, 0.0)
	await frames(4)
	var b := p.brain as ScriptBrain
	var steady := p.weapons.spread_now(p.weapons.def_of("fists"))
	check("sober, nothing sways", p.tipsy.roll() == 0.0 and p.tipsy.lean() == 0.0 and p.tipsy.wander(Vector3.FORWARD) == Vector3.FORWARD)
	p.tipsy.drink(0.6)
	p.tipsy.drink(0.9)
	check("there's an end to how drunk they get", p.tipsy.level == 1.0)
	await frames(2)
	check("it takes a moment to go to the head (%.2f)" % p.tipsy.seen, p.tipsy.seen > 0.0 and p.tipsy.seen < 0.1)
	b.move = Vector2(0, -1)
	var off := 0.0
	var lean := 0.0
	for i in 480:
		await get_tree().physics_frame
		off = maxf(off, absf(rad_to_deg(Vector2(p.velocity.x, p.velocity.z).angle_to(Vector2(0, -1)))) if p.hspeed() > 3.0 else 0.0)
		lean = maxf(lean, absf(p.body_model.rotation.z) if p.body_model else 0.0)
	b.move = Vector2.ZERO
	check("they walk in curves, but where they want to (up to %.1f degrees off)" % off, off > 2.0 and off < 12.0 and p.global_position.z < c.z - 10.0)
	check("and it shows (%.2f)" % lean, lean > 0.03 and (p.body_model == null or p.body_model.tipsy > 0.9))
	check("shots go astray", p.weapons.spread_now(p.weapons.def_of("fists")) > steady + 1.5)
	var was: float = Game.settings.tipsy_view
	var most := [0.0, 0.0]
	for how: int in 2:
		Game.settings.tipsy_view = float(how)
		for i in 240:
			p.tipsy.tick(0.05)
			most[how] = maxf(most[how], absf(p.tipsy.roll()))
	Game.settings.tipsy_view = was
	check("the picture leans as much as the setting lets it (%.3f, off: %.3f)" % [most[1], most[0]], most[0] == 0.0 and most[1] > 0.03)
	check("it wears off (%.2f)" % p.tipsy.level, p.tipsy.level < 0.8 and p.tipsy.level > 0.2)
	p.tipsy.keep(5.0)
	var held := p.tipsy.level
	p.tipsy.tick(2.0)
	check("unless something keeps it up", p.tipsy.level == held)
	for i in 100:
		p.tipsy.tick(1.0)
	check("until it's gone", p.tipsy.level == 0.0 and p.tipsy.seen == 0.0)
	p.tipsy.drink(1.0)
	p.respawn(c)
	check("a new life starts sober", p.tipsy.level == 0.0)
	# what another machine is told about it
	var copy := _player(TestKit.hero(), c + Vector3(3, 0, 0), 0.0)
	copy.puppet = true
	p.tipsy.drink(0.7)
	p.rolling = true
	copy.set_net_state(copy.global_transform, 0.0, Vector3(0, 0, -9), p.net_flags())
	check("other machines see it too", absf(copy.tipsy.level - 0.7) < 0.05 and copy.rolling and copy.roll_dir.is_equal_approx(Vector3.FORWARD))
	p.rolling = false
	p.tipsy.sober()
	copy.set_net_state(copy.global_transform, 0.0, Vector3.ZERO, p.net_flags())
	check("and see it end", copy.tipsy.level == 0.0 and not copy.rolling)
	copy.queue_free()
	# rolling: over the ground, head over heels, and back on their feet
	b.move = Vector2.ZERO
	await frames(4)
	p.start_roll(Vector3.FORWARD, 0.4, 9.0, 0.2)
	var over := 1.0
	for i in 30:
		await get_tree().physics_frame
		if p.body_model:
			over = minf(over, p.body_model.basis.y.y)
	check("a roll goes head over heels (%.2f)" % over, p.body_model == null or over < -0.5)
	await secs(0.5)
	check("and ends on their feet", not p.rolling and (p.body_model == null or p.body_model.basis.y.y > 0.95 and p.body_model.position == Vector3.ZERO))
	p.queue_free()
	await frames(2)


func _bert() -> void:
	if TestKit.lacks("Bert", {"characters": ["bert"], "enemies": ["trooper"]}):
		return
	await _use_level(_flat(20, 20))
	var c := LevelData.cell_center(10, 14, 0)
	var p := _player("bert", c, 0.0)
	var b := p.brain as ScriptBrain
	await frames(4)
	check("he boxes in his own way", p.weapons.right == "fists" and p.weapons.wr().key == "drunken_fist" and p.weapons.strikes())
	b.taps.append("ability_3")
	await frames(3)
	check("no fire without a drink", p.kit.slots[2].active_left == 0.0 and not p.kit.info(2).ready)
	p.hp = 60.0
	b.taps.append("ability_1")
	await secs(0.5)
	var up: bool = not p.weapons.item.is_empty() and (p.body_model == null or p.body_model.drinks)
	b.hold["fire"] = true
	await secs(0.2)
	check("both hands are for the gourd while he drinks", up and p.weapons.melee.phase == "idle")
	b.hold = {}
	await secs(0.7)
	check("a drink goes to the head and heals (%.2f, hp %d)" % [p.tipsy.level, int(p.hp)], is_equal_approx(p.tipsy.level, 0.2) and p.hp > 65.0 and p.weapons.item.is_empty() and int(p.kit.info(0).stacks) == 1)
	# the same four blows, sober and with five cups
	var hurt := []
	for cups: float in [0.0, 1.0]:
		await _reset(p, c, 0.0)
		p.tipsy.level = cups
		var e := _enemy("trooper", c + Vector3(0, 0, -1.6))
		e.hp = 5000.0
		await frames(3)
		_aim_at(p, e.aim_point())
		p.weapons.melee.step = 0
		b.taps.append("fire")
		await secs(0.35)
		hurt.append(5000.0 - e.hp)
		e.queue_free()
		await secs(1.0)
	check("five cups and he hits twice as hard (%d, %d)" % [int(hurt[0]), int(hurt[1])], hurt[0] > 10.0 and absf(hurt[1] / hurt[0] - 2.0) < 0.1)
	check("and feels less of it (%.2f, %.2f)" % [p.damage_taken_mult(), p.profile.armor], p.damage_taken_mult() < float(p.profile.armor) * 0.8)
	p.weapons.give("shotgun")
	p.weapons._switch_to("shotgun")
	await secs(0.6)
	var foe := _enemy("trooper", c + Vector3(0, 0, -4))
	foe.hp = 5000.0
	check("guns are none the better for it", is_equal_approx(p.damage_mult_vs(foe), 1.0))
	p.weapons._switch_to("fists")
	await secs(0.6)
	# fire
	_aim_at(p, foe.aim_point())
	p.tipsy.level = 1.0
	b.taps.append("ability_3")
	await secs(0.7)
	check("fire breath burns who's in front and costs a cup (hp %d, %.2f)" % [int(foe.hp), p.tipsy.level], foe.hp < 4950.0 and FireSystem.is_burning(foe) and p.tipsy.level < 0.85 and p.tipsy.level > 0.7)
	foe.queue_free()
	await frames(2)
	# the step, and the blow after it
	await _reset(p, c, 0.0)
	p.tipsy.sober()
	foe = _enemy("trooper", c + Vector3(0, 0, -5))
	foe.hp = 5000.0
	b.move = Vector2(1, 0)
	b.taps.append("ability_2")
	await frames(3)
	b.move = Vector2.ZERO
	check("the stagger step gets him out of the way (%.1f m/s)" % p.hspeed(), p.hspeed() > 9.0 and p.iframe_t > 0.1 and int(p.kit.slots[1].charges) == 1)
	check("and the next blow counts for more", is_equal_approx(p.damage_mult_vs(foe), 1.5))
	await secs(1.8)
	check("if it comes soon", is_equal_approx(p.damage_mult_vs(foe), 1.0))
	# the barrel
	await _reset(p, c, 0.0)
	b.move = Vector2(0, -1)
	b.taps.append("ability_4")
	await secs(0.6)
	b.move = Vector2.ZERO
	check("the barrel roll bowls them over (hp %d, %.1f m)" % [int(foe.hp), c.z - p.global_position.z], foe.hp < 4970.0 and foe._stun > 0.0 and c.z - p.global_position.z > 3.0)
	foe.queue_free()
	# gone in the middle of a drink
	b.taps.append("ability_1")
	await secs(1.2)
	b.taps.append("ability_1")
	await secs(0.3)
	p.hp = 1.0
	p.iframe_t = 0.0
	p.take_damage({"amount": 500.0, "kind": "bullet"})
	check("nothing stays in his hand when he goes", p.dead and p.weapons.item.is_empty())
	p.queue_free()
	await frames(2)


## Orbit: what he jumps off, his fists, his copies and his smoke.
func _orbit() -> void:
	if TestKit.lacks("Orbit", {"characters": ["orbit"], "enemies": ["trooper"]}):
		return
	await _use_level(_flat(20, 20))
	var c := LevelData.cell_center(10, 14, 0)
	var p := _player("orbit", c, 0.0)
	var b := p.brain as ScriptBrain
	await frames(4)
	# up, twice, and on for as long as the key is down
	b.taps.append("ability_2")
	var top := 0.0
	var t := 0.0
	await frames(3)
	while not p.is_on_floor() and t < 3.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		top = maxf(top, p.global_position.y)
	check("the moon hop goes high and comes down slowly (%.1f m, %.2f s)" % [top, t], top > 2.3 and top < 3.2 and t > 1.1 and t < 1.6 and p.kit.slots[1].charges == 1)
	await _reset(p, c, 0.0)
	b.hold["ability_2"] = true
	var landed := 0
	var was_up := false
	t = 0.0
	while t < 4.4:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if p.is_on_floor() and was_up:
			landed += 1
		was_up = not p.is_on_floor()
	b.hold = {}
	check("with the key down he bounces on, twice (%d landings)" % landed, landed == 3)
	# off somebody: a shove for them, a hop back for him
	await _reset(p, c, 0.0)
	var e := _enemy("trooper", c + Vector3(0, 0, -1.1), false)
	e.hp = 5000.0
	e._stun = 30.0
	p.kit.slots[1].charges = 0
	p.velocity.y = 4.0
	await frames(5)
	b.taps.append("jump")
	await frames(3)
	var up_at := p.velocity.y
	check("which gives him a hop back", p.kit.slots[1].charges == 1 and p.kit.slots[4].chain == 1)
	await secs(0.35)
	var shoved := c.z - 1.1 - e.global_position.z
	check("he springs off people higher than others (%.1f m/s), and they're only shoved (%.1f m, hp %d)" % [up_at, shoved, int(e.hp)],
		up_at > 7.0 and shoved > 0.4 and shoved < 1.8 and e.state != "dead" and e.hp < 5000.0)
	e.queue_free()
	await _reset(p, c, 0.0)
	e = _enemy("trooper", c)
	e.hp = 5000.0
	p.global_position = c + Vector3(0.1, 4.0, 0.1)
	p.velocity = Vector3.ZERO
	t = 0.0
	while p.velocity.y <= 0.5 and t < 1.5:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	check("coming down on a head does it too (%.1f m/s, hp %d)" % [p.velocity.y, int(e.hp)], p.velocity.y > 6.0 and e.hp < 5000.0)
	e.queue_free()
	await secs(1.2)
	# a hundred fists
	await _reset(p, c, 0.0)
	var foes := [_enemy("trooper", c + Vector3(0.5, 0, -2.4)), _enemy("trooper", c + Vector3(-0.6, 0, -2.6)), _enemy("trooper", c + Vector3(0, 0, 2.0)), _enemy("trooper", c + Vector3(0, 0, -7.0))]
	for f: Enemy in foes:
		f.hp = 5000.0
		f.frozen = false
		f._stun = 30.0
	_aim_at(p, c + Vector3(0, 1.2, -2.5))
	b.taps.append("ability_3")
	await secs(1.0)
	var busy: bool = p.weapons.holding > 0.0 and not p.weapons.at_mouth() and p.head.find_children("*", "FistStorm", false, false).size() == 1
	var one := 5000.0 - (foes[0] as Enemy).hp
	b.taps.append("fire")
	await secs(4.7)
	check("the flurry hits everybody in the cone, over and over (%d after a second, %d in all)" % [int(one), int(5000.0 - foes[0].hp)],
		busy and one > 30.0 and 5000.0 - foes[0].hp > one * 4.0 and 5000.0 - foes[1].hp > one * 4.0)
	check("and nobody behind him or too far off", foes[3].hp == 5000.0 and foes[2].hp == 5000.0)
	check("the last one sends them flying (%.1f m)" % (c.z - foes[0].global_position.z), c.z - foes[0].global_position.z > 3.0 and p.weapons.item.is_empty() and p.kit.slots[2].cooldown_left > 10.0)
	for f: Enemy in foes:
		f.queue_free()
	await frames(3)
	check("nothing is left of the fists", p.head.find_children("*", "FistStorm", false, false).is_empty() and (p.body_model == null or not p.body_model.punches))
	# ending it early
	await _reset(p, c, 0.0)
	b.taps.append("ability_3")
	await secs(0.8)
	b.taps.append("ability_3")
	await secs(0.2)
	check("the key again ends it", p.kit.slots[2].active_left == 0.0 and p.weapons.holding <= 0.0 and p.weapons.item.is_empty())
	# a smoke
	await _reset(p, c, 0.0)
	p.hp = 30.0
	b.taps.append("ability_1")
	await secs(0.6)
	check("he has it in his mouth", p.weapons.at_mouth() and (p.body_model == null or p.body_model._held.has("mouth")))
	await secs(1.4)
	check("a quick smoke heals (hp %d)" % int(p.hp), p.hp > 74.0 and p.hp < 80.0 and p.weapons.item.is_empty() and p.kit.slots[0].cooldown_left > 10.0)
	# three more of him
	await _reset(p, c, 0.0)
	e = _enemy("trooper", c + Vector3(0, 0, -3.4))
	e.hp = 5000.0
	b.taps.append("ability_4")
	await frames(4)
	var copies := get_tree().get_nodes_in_group("decoy")
	check("there are four of him", copies.size() == 3 and copies.all(func(d: Decoy) -> bool: return d.is_alive() and Combat.hostile(e, d) and not Combat.hostile(p, d)) and p.kit.hides_player())
	await secs(1.0)
	copies = copies.filter(func(d: Variant) -> bool: return is_instance_valid(d) and d.is_alive())
	check("which hop about round where he was", copies.size() > 0 and copies.all(func(d: Decoy) -> bool: return d.middle.distance_to(d.global_position) < 5.0 and d.middle.distance_to(d.global_position) > 0.8))
	if copies.size() > 0:
		var d: Decoy = copies[0]
		e.global_position = d.global_position + Vector3(0.9, 0, 0)
		var had := e.hp
		Combat.apply(d, {"amount": 5.0, "source": e, "point": d.global_position, "dir": Vector3.LEFT, "kind": "melee"})
		await frames(3)
		check("touch one and it goes off in your face (hp %d)" % int(e.hp), not d.is_alive() and e.hp < had - 10.0 and e._stun > 0.3)
	e.queue_free()
	await secs(8.0)
	check("and in the end there's one again", get_tree().get_nodes_in_group("decoy").is_empty())
	p.queue_free()
	await frames(2)


# ================================================================== what is heard, and from where (§13.2)

func _sounds() -> void:
	await _use_level(_flat(20, 20))
	var ears := get_viewport().get_camera_3d()
	var was := ears.global_transform
	ears.global_position = Vector3(0, 1.6, 0)
	var heard := []
	var listen := func(key: String, at: Variant, db: float) -> void: heard.append([key, at, db])
	Sfx.sounded.connect(listen)
	for key: String in ["reload_out", "pistol", "footstep", "explosion"]:
		Sfx.stream(key)
	await secs(0.3)
	var p := _player(TestKit.hero(), LevelData.cell_center(10, 14, 0), 0.0)
	await frames(4)
	heard.clear()
	Sfx.by(p, "reload_out")
	check("somebody else reloading 50 m away isn't heard", heard.is_empty())
	p.global_position = Vector3(6, 0, 0)
	Sfx.by(p, "reload_out")
	check("next to you it is, over there", heard.size() == 1 and heard[0][1] is Vector3)
	p.is_local = true
	Sfx.by(p, "reload_out")
	check("your own is at your ears", heard.size() == 2 and heard[1][1] == null)
	p.is_local = false
	heard.clear()
	var loud := []
	for m: float in [10.0, 30.0, 55.0]:
		Sfx.shot("pistol", Vector3(m, 1.6, 0), Vector3.FORWARD, 90.0)
		loud.append(heard[-1][2] if not heard.is_empty() else -99.0)
	check("a fight gets quieter the further off it is (%d, %d, %d dB)" % loud, heard.size() == 3 and loud[0] > loud[1] + 6.0 and loud[1] > loud[2] + 6.0)
	heard.clear()
	Sfx.shot("pistol", Vector3(Sfx.EARSHOT + 5.0, 1.6, 0), Vector3.FORWARD, 200.0)
	Sfx.shot("pistol", Vector3(45, 1.6, 0), Vector3.FORWARD, 35.0)
	check("and out of its range there's nothing", heard.is_empty())
	Sfx.shot("pistol", Vector3(Sfx.EARSHOT + 25.0, 1.6, 0), Vector3.LEFT, 120.0)
	check("unless it's you who is shot at", heard.size() == 1)
	heard.clear()
	Sfx.play_at("footstep", Vector3(40, 0, 0))
	Sfx.play_at("explosion", Vector3(65, 0, 0))
	check("small sounds carry less far than big ones", heard.size() == 1 and heard[0][0] == "explosion")
	Sfx.sounded.disconnect(listen)
	Game.shake_amount = 0.0
	Game.shake(0.5, p)
	var near: float = Game.shake_amount
	Game.shake_amount = 0.0
	p.global_position = Vector3(40, 0, 0)
	Game.shake(0.5, p)
	check("somebody else's blow doesn't shake you from afar (%.2f, %.2f)" % [near, Game.shake_amount], near > 0.1 and Game.shake_amount == 0.0)
	p.is_local = true
	Game.shake(0.5, p)
	check("your own always does", Game.shake_amount > 0.4)
	p.is_local = false
	Game.shake_amount = 0.0
	ears.global_transform = was
	p.queue_free()
	await frames(2)


# ================================================================== abilities (§8)

func _abilities() -> void:
	if TestKit.lacks("abilities", {"characters": ["nova", "silas", "pip", "juniper", "ida"]}):
		return
	await _use_level(_flat(20, 20))
	var c := LevelData.cell_center(10, 14, 0)
	# --- Nova
	var p := _player("nova", c, 0.0)
	var b := p.brain as ScriptBrain
	await frames(4)
	var e := _enemy("trooper", c + Vector3(0, 0, -20))   # frags are lobbed ~20 m
	e.hp = 1000.0
	b.taps.append("ability_1")
	await secs(3.0)
	check("Frag Grenade blasts an enemy ahead (hp %d)" % int(e.hp), e.hp < 1000.0)
	await _reset(p, c, 0.0)
	b.taps.append("ability_2")
	await frames(3)
	check("Burst Dash surges forward and spends a charge (%.1f m/s)" % p.hspeed(), p.hspeed() > 12.0 and int(p.kit.slots[1].charges) == 1)
	await _reset(p, c, 0.0)
	p.hp = 50.0
	b.taps.append("ability_3")
	await frames(2)
	check("Adrenaline heals and speeds you up (hp %d, move x%.2f)" % [int(p.hp), p.kit.move_mult()], p.hp > 60.0 and p.kit.move_mult() > 1.1)
	var puddles := get_tree().get_nodes_in_group("puddle").size()
	b.taps.append("ability_4")
	await secs(2.0)
	check("Incendiary Flask leaves a fuel puddle", get_tree().get_nodes_in_group("puddle").size() > puddles)
	p.gauge = 20.0
	p.report_hit(e, {"killed": true, "headshot": true, "dealt": 50.0})
	check("Overwatch refills gauge on a kill (20 -> %d)" % int(p.gauge), p.gauge > 30.0)
	p.queue_free()
	e.queue_free()
	await frames(2)
	# --- Silas
	var s := _player("silas", c, 0.0)
	var sb := s.brain as ScriptBrain
	await frames(4)
	e = _enemy("gunner", c + Vector3(0, 0, -8))
	e.hp = 1000.0
	await frames(2)
	sb.taps.append("ability_1")
	await secs(1.0)
	check("Throwing Knives hit an enemy in the crosshair cone (hp %d)" % int(e.hp), e.hp < 1000.0)
	sb.taps.append("ability_2")
	await secs(0.5)
	var g_cloak := s.gauge
	check("Cloak hides you and drains gauge", s.kit.hides_player() and g_cloak < s.gauge_max)
	s.gauge = 40.0
	s.report_hit(e, {"killed": true, "dealt": 10.0})
	check("Kill Streak refunds gauge for a kill while cloaked (40 -> %d)" % int(s.gauge), s.gauge > 44.0)
	sb.taps.append("ability_2")
	await frames(3)
	check("Cloak toggles off", not s.kit.hides_player())
	s.weapons._switch_to("blade")
	await secs(0.6)
	sb.hold["aim"] = true
	s.gauge = s.gauge_max
	await frames(3)
	var r := s.take_damage({"amount": 30.0, "dir": Vector3(0, 0, 1), "source": e, "point": s.global_position + Vector3.UP})
	check("Blade Ward deflects a frontal round while guarding (%d dealt)" % int(r.get("dealt", 30.0)), float(r.get("dealt", 30.0)) == 0.0)
	s.queue_free()
	e.queue_free()
	await frames(2)
	# --- Pip
	var pip := _player("pip", c, 0.0)
	var pb := pip.brain as ScriptBrain
	await frames(4)
	e = _enemy("trooper", c + Vector3(0, 0, -3))
	e.hp = 1000.0
	await frames(2)
	pb.taps.append("ability_1")
	await frames(4)
	check("Ground Slam hurts enemies around you (hp %d)" % int(e.hp), e.hp < 1000.0)
	pip.hp = 60.0
	pip.weapons._switch_to("hammer")
	await secs(0.6)
	_aim_at(pip, e.global_position + Vector3.UP * 1.0)
	pip.global_position = e.global_position + Vector3(0, 0, 1.8)
	await frames(2)
	_aim_at(pip, e.global_position + Vector3.UP * 1.0)
	var hp0 := e.hp
	pb.taps.append("fire")
	await secs(0.5)
	check("Bloodrush heals on a melee hit (hp 60 -> %d, enemy took %d)" % [int(pip.hp), int(hp0 - e.hp)], e.hp < hp0 and pip.hp > 60.0)
	for a: AbilityBase in pip.kit.each():
		if a.row.get("name", "") == "Instinct":
			a.cooldown_left = 0.0                    # pulse now (its first pulse fired before the enemy existed)
	await frames(3)
	var mark := Sensed.on(e)
	check("Instinct marks nearby enemies", mark != null)
	if mark:
		await _sensed(e, mark)
	pip.queue_free()
	e.queue_free()
	await frames(2)
	# --- Juniper
	var j := _player("juniper", c, 0.0)
	var jb := j.brain as ScriptBrain
	await frames(4)
	e = _enemy("trooper", c + Vector3(0, 0, -15))         # the EMP lands ~16 m out
	e.hp = 1000.0
	await frames(2)
	jb.taps.append("ability_1")
	await secs(3.0)
	check("EMP Grenade shuts down a synthetic (stun %.1f s)" % e._stun, e._stun > 1.0)
	e._stun = 0.0
	var turrets := get_tree().get_nodes_in_group("damageable").filter(func(n: Node) -> bool: return n is DeployableTurret).size()
	jb.taps.append("ability_2")
	await frames(3)
	check("Sentry Kit deploys a turret", get_tree().get_nodes_in_group("damageable").filter(func(n: Node) -> bool: return n is DeployableTurret).size() > turrets)
	var walls := get_tree().get_nodes_in_group("damageable").filter(func(n: Node) -> bool: return n is ShieldWall).size()
	jb.taps.append("ability_3")
	await frames(3)
	check("Barrier raises a shield wall", get_tree().get_nodes_in_group("damageable").filter(func(n: Node) -> bool: return n is ShieldWall).size() > walls)
	for n in get_tree().get_nodes_in_group("damageable"):
		if n is DeployableTurret or n is ShieldWall:
			n.queue_free()
	await frames(2)
	j.global_position = e.global_position + Vector3(0, 0.6, 1.3)
	j.velocity = Vector3(0, 1, -5)
	hp0 = e.hp
	jb.taps.append("jump")
	await frames(3)
	check("Haymaker replaces the jump-kick with a stun punch (hp -%d, stun %.1f)" % [int(hp0 - e.hp), e._stun], e.hp < hp0 and e._stun > 1.0)
	j.queue_free()
	e.queue_free()
	await frames(2)


# ================================================================== enemies (§7)

## Each enemy type in its own walled lane with a target: it must find the target and hurt it.
## What each kind of hit leaves behind, pools under bodies, and the player's switch for all of it.
func _blood() -> void:
	if TestKit.lacks("blood", {"enemies": ["repo_man", "trooper", "sentry"], "weapons": ["hammer"]}):
		return
	var was: bool = Game.settings.get("blood", true)
	Blood.set_on(true)
	await _use_level(_flat(20, 8))
	var at := LevelData.cell_center(4, 2, 0)
	var left := {}
	for how: Array in [["bullet", {"kind": "bullet", "amount": 20.0}], ["shotgun", {"kind": "pellet", "amount": 20.0}],
			["hammer", {"kind": "melee", "weapon": "hammer", "amount": 30.0}], ["fists", {"kind": "melee", "weapon": "fists", "amount": 15.0}],
			["blast", {"kind": "blast", "amount": 40.0}], ["fire", {"kind": "fire", "amount": 10.0}]]:
		var e := _enemy("repo_man", at)
		e.hp = 1e5
		await frames(2)
		Blood.clear()
		var info: Dictionary = (how[1] as Dictionary).duplicate()
		info.merge({"dir": Vector3(0, -0.1, -1).normalized(), "point": e.global_position + Vector3.UP * 1.1})
		e.take_damage(info)
		left[how[0]] = Blood.count()
		e.queue_free()
		await frames(1)
	check("bullets, shells, hammers and blasts leave splats (%s)" % left, left.bullet >= 3 and left.shotgun >= 8 and left.hammer >= 8 and left.blast >= 8)
	check("fists leave a few drops, fire none", left.fists >= 1 and left.fists <= 4 and left.fire == 0)
	check("voxel levels get pixel blood", Blood.style() == "pixel")
	# one blast of eight pellets is one wound
	var p := _enemy("repo_man", at)
	p.hp = 1e5
	await frames(2)
	Blood.clear()
	for i in 8:
		p.take_damage({"kind": "pellet", "amount": 8.0, "dir": Vector3.FORWARD, "point": p.global_position + Vector3.UP * 1.1})
	check("eight pellets bleed once (%d splats)" % Blood.count(), Blood.count() <= int(left.shotgun) + 12)
	# robots leak their own colour, turrets nothing
	Blood.clear()
	var bot := _enemy("trooper", at + Vector3(4, 0, 0))
	bot.hp = 1e5
	await frames(2)
	bot.take_damage({"kind": "bullet", "amount": 20.0, "dir": Vector3.FORWARD, "point": bot.global_position + Vector3.UP * 1.1})
	var tint: Color = (Blood._live[0] as Decal).modulate if Blood.count() > 0 else Color.RED
	check("robots leak coolant, not blood", Blood.count() > 0 and tint.g > tint.r)
	await secs(1.2)                               # let the last drops land
	Blood.clear()
	var gun := _enemy("sentry", at + Vector3(8, 0, 0))
	await frames(2)
	gun.take_damage({"kind": "bullet", "amount": 5.0, "dir": Vector3.FORWARD, "point": gun.global_position + Vector3.UP * 1.0})
	check("machines don't bleed", Blood.count() == 0)
	# a body bleeds out where it lies, and a little more when it's hit again
	for e: Enemy in [p, bot, gun]:
		e.queue_free()
	var dead := _enemy("repo_man", at)
	await frames(2)
	dead.take_damage({"kind": "bullet", "amount": 500.0, "dir": Vector3.FORWARD, "point": dead.global_position + Vector3.UP * 1.1})
	await secs(2.0)
	var pools := Blood._live.filter(func(d: Variant) -> bool: return is_instance_valid(d) and (d as Decal).size.x > 0.3 and Blood._textures("pixel")["pool"].has((d as Decal).texture_albedo))
	check("a pool spreads under a body", pools.size() == 1)
	var limb: RigidBody3D = null
	for b in get_tree().current_scene.get_node("Ragdoll").get_children():
		if b is RigidBody3D and b.has_meta("corpse"):
			limb = b
	var bled := 0
	var pushed := 0.0
	for i in 5:
		Blood.clear()
		await frames(2)
		var there := Blood.count()                # drops from the last one may still be landing
		if Blood.corpse_hit(limb, limb.global_position, Vector3(0, -0.5, -1).normalized()) and Blood.count() > there:
			bled += 1
		for tick in 3:                            # right away: on a busy computer it has settled again a few frames later
			await get_tree().physics_frame
			for b in limb.get_parent().get_children():             # any of it: the part that was hit may be wedged
				if b is RigidBody3D:
					pushed = maxf(pushed, (b as RigidBody3D).linear_velocity.length())
	await frames(2)
	check("shot again, it bleeds three more times and then no more (%d)" % bled, bled == Blood.CORPSE_BLEEDS)
	check("and the body moves (%.1f m/s)" % pushed, pushed > 0.2)
	# switched off
	var e2 := _enemy("repo_man", at)
	e2.hp = 1e5
	await frames(2)
	e2.take_damage({"kind": "blast", "amount": 40.0, "dir": Vector3.FORWARD, "point": e2.global_position + Vector3.UP * 1.1})
	var had := Blood.count()
	Blood.set_on(false)
	var hp := e2.hp
	await frames(2)
	check("switching blood off clears what is there", had > 0 and Blood.count() == 0)
	e2.take_damage({"kind": "blast", "amount": 40.0, "dir": Vector3.FORWARD, "point": e2.global_position + Vector3.UP * 1.1})
	await secs(0.8)
	check("and hits still hurt, without any", e2.hp < hp and Blood.count() == 0)
	Blood.set_on(was)


## Coming into view: every rank takes its moment before the first shot, minions the longest, and takes
## it again when a door opens on you. Nobody fires over their shoulder.
func _reactions() -> void:
	var kinds := ["trooper", "brute", "warden"]
	if TestKit.lacks("reactions", {"enemies": kinds}):
		return
	await _use_level(_flat(16, 16))
	var p := _player(str(Registry.character_order[0]), LevelData.cell_center(8, 8, 0))
	p.max_hp = 1e6
	p.hp = 1e6
	await frames(4)
	var es := []
	for i in kinds.size():
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 3.0)
		es.append(_enemy(kinds[i], p.global_position + way * 9.0, false, atan2(way.x, way.z)))
		(es[i] as Enemy)._moves.clear()          # this is about their guns
	var first: Array = await _first_shots(es, p)
	for i in kinds.size():
		var want: float = (es[i] as Enemy).reaction_time()
		check("a %s takes %.2f s to react (it should be about %.2f)" % [(es[i] as Enemy).rank(), first[i].t, want], first[i].t > want * 0.88 and first[i].t < want * 1.1 + 0.45)
	check("minions react slowest, then mini-bosses, then bosses", first[0].t > first[1].t and first[1].t > first[2].t)
	# a door shuts between them, then opens
	var doors := []
	for i in 4:
		var wall := StaticBody3D.new()
		wall.collision_layer = Layers.WORLD
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(3.4, 6.0, 0.2)
		cs.shape = box
		wall.add_child(cs)
		level.add_child(wall)
		wall.rotation.y = i * PI / 2.0
		wall.global_position = p.global_position + Vector3(0, 1, 1.6).rotated(Vector3.UP, i * PI / 2.0)
		doors.append(wall)
	await secs(2.4)
	for w: Node in doors:
		w.queue_free()
	var again: Array = await _first_shots(es, p)
	for i in kinds.size():
		var want: float = (es[i] as Enemy).reaction_time()
		check("and again when a door opens (%s: %.2f s)" % [(es[i] as Enemy).rank(), again[i].t], again[i].t > want * 0.88 and again[i].t < want * 1.1 + 0.8)
	# hunting already, but looking the other way
	for i in kinds.size():
		var e: Enemy = es[i]
		var to := p.global_position - e.global_position
		e.set_facing(atan2(to.x, to.z))
	var turned: Array = await _first_shots(es, p)
	check("nobody shoots before they've turned round (%.2f, %.2f, %.2f)" % [turned[0].facing, turned[1].facing, turned[2].facing],
		turned.all(func(s: Dictionary) -> bool: return s.facing > 0.85))          # they strafe a little in the same frame


## Seconds until each enemy fires, and how squarely it faces its target when it does.
func _first_shots(es: Array, p: Node3D) -> Array:
	var out := []
	for e: Enemy in es:
		e._cool = 0.0
		e._burst_left = 0
		out.append({"t": INF, "facing": -1.0})
	var t := 0.0
	while t < 4.0 and out.any(func(s: Dictionary) -> bool: return s.t == INF):
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		for i in es.size():
			var e: Enemy = es[i]
			if out[i].t == INF and (e._burst_left > 0 or e._cool > 0.0):
				var to: Vector3 = p.global_position - e.global_position
				to.y = 0
				out[i] = {"t": t, "facing": (-e.global_basis.z).dot(to.normalized())}
	return out


func _enemies() -> void:
	var kinds: Array = Registry.enemies.keys().filter(func(k: String) -> bool: return not bool(Registry.enemies[k].get("boss", false)) and not Registry.enemies[k].has("space"))          # those fly off to other lanes: space_test
	var d := LevelData.blank(16, kinds.size() * 3 + 2, 1)
	d.meta = {"name": "lanes", "mode": "mission", "objectives": [{"type": "event", "event": "never"}]}
	for i in kinds.size():
		for x in range(1, 15):
			d.set_ch(x, 1 + i * 3, 0, ",")
			d.set_ch(x, 2 + i * 3, 0, ",")
	await _use_level(d)
	var pairs := []
	for i in kinds.size():
		var t := _player(str(Registry.character_order[0]), LevelData.cell_center(2, 1 + i * 3, 0) + Vector3(0, 0, 1.5), -PI / 2.0)
		pairs.append([kinds[i], t])
	await frames(4)
	for i in kinds.size():
		var t: ForgePlayer = pairs[i][1]
		t.max_hp = 1e6
		t.hp = 1e6
		t.reflex_enabled = false
		_enemy(str(kinds[i]), LevelData.cell_center(9, 1 + i * 3, 0) + Vector3(0, 0, 1.5), false, PI / 2.0)
	await secs(10.0)
	for pr in pairs:
		var t: ForgePlayer = pr[1]
		check("enemy '%s' finds and hurts its target (%d damage)" % [pr[0], int(1e6 - t.hp)], t.hp < 1e6)


# ================================================================== match rules

func _rules() -> void:
	var pa := ForgePlayer.new()
	var pb := ForgePlayer.new()
	pa.team = 1
	pb.team = 1
	check("teammates can't hurt each other", not Combat.hostile(pa, pb))
	pb.team = 2
	check("opposing teams can", Combat.hostile(pa, pb))
	pa.team = 100
	pb.team = 101
	check("free-for-all players (team ids 100+) are all hostile", Combat.hostile(pa, pb))
	for x in [pa, pb]:
		x.free()
