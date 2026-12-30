extends Node3D
## Scripted checks for the hazard, fire and elevator systems (BERT-FORGE §14 --<feature>-test):
##   godot --path . res://forge/tools/hazard_test.tscn [-- --autoshot=res://screenshots/hazards.png]
## Builds a small level, sets each mechanic off and prints PASS / FAIL per check.

## A rocket that can be shot down, as a weapon row has it.
const ROCKET := {"speed": 34.0, "radius": 6.5, "blast": 150.0, "color": "#ffa040", "size": 0.18, "life": 6.0, "kind": "blast", "shootable": true}

var level: GridLevel
var results := []


func _ready() -> void:
	var d := LevelData.blank(14, 10, 2)
	d.meta = {"name": "Hazard test", "mode": "mission", "themes": ["warehouse", "warehouse"], "objectives": [{"type": "event", "event": "never"}]}
	for y in range(1, 9):
		for x in range(1, 13):
			d.set_ch(x, y, 0, ",")
	d.set_ch(2, 2, 0, "S")
	d.set_ch(4, 4, 0, ":")
	d.set_opts(4, 4, 0, {"hazard": "oil"})
	d.set_ch(5, 4, 0, ":")
	d.set_opts(5, 4, 0, {"hazard": "oil"})
	d.set_ch(4, 4, 0, ":")
	d.set_ch(8, 3, 0, ":")
	d.set_opts(8, 3, 0, {"hazard": "gas_pipe"})
	d.set_ch(10, 7, 0, ":")
	d.set_opts(10, 7, 0, {"hazard": "shock_box"})
	d.set_ch(3, 7, 0, ":")
	d.set_opts(3, 7, 0, {"hazard": "spike_trap"})
	d.set_ch(12, 2, 0, "E")
	d.set_ch(12, 2, 1, "E")
	for y in range(1, 4):
		for x in range(9, 12):
			d.set_ch(x, y, 1, ".")
	d.meta["ai_elevators"] = true
	d.meta.props = [{"prop": "crate", "pos": [19.5, 0, 13.0]}, {"prop": "crate", "pos": [20.8, 0, 13.0]}, {"prop": "locker", "pos": [22.3, 0, 13.0]}]
	level = GridLevel.create(d)
	add_child(level)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(21, 16, 30)
	cam.look_at(Vector3(18, 0, 13))
	cam.current = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _run()
	for r in results:
		print(("PASS  " if r[1] else "FAIL  ") + str(r[0]))
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("hazard test: %d checks, %d failed" % [results.size(), fails])
	if not Game.args.has("autoshot"):
		get_tree().quit(1 if fails > 0 else 0)


func check(what: String, ok: bool) -> void:
	results.append([what, ok])


func _enemy(at: Vector3) -> Enemy:
	var e := Enemy.create(TestKit.enemy())
	e.frozen = true
	level.entities.add_child(e)
	e.global_position = at
	e.frozen = true
	return e


## Godot throws a shader away with its last material and builds it anew for the next: 6 ms at every shot. Fx keeps one of each kind.
func _effects() -> void:
	var all := func() -> void:
		Fx.tracer(level, Vector3.ZERO, Vector3.ONE)
		Fx.muzzle_flash(level, Color.ORANGE)
		Fx.sparks(level, Vector3.ONE, Vector3.UP)
		Fx.dust(level, Vector3.ONE, Vector3.UP)
		Fx.droplets(level, Vector3.ONE, Vector3.UP, Color.RED)
		Fx.ring(level, Vector3.ONE, 2.0, Color.RED)
	all.call()
	var kinds := Fx._kept.keys()
	await get_tree().create_timer(1.3).timeout
	all.call()
	check("one material of every kind of effect stays, and the next ones share its shader", kinds.size() >= 5 and Fx._kept.keys() == kinds)


func _run() -> void:
	await _effects()
	# 1. oil soaks, gunfire lights it, the soaked enemy burns
	var puddles := get_tree().get_nodes_in_group("puddle")
	check("oil puddles spawned from ':' cells", puddles.size() == 2)
	var e1 := _enemy(LevelData.cell_center(4, 4, 0) + Vector3.UP * 0.1)
	await get_tree().create_timer(0.3).timeout
	check("standing in oil soaks", FireSystem.is_soaked(e1))
	var hp0 := e1.hp
	FireSystem.on_impact(level, LevelData.cell_center(4, 4, 0), "bullet")
	await get_tree().create_timer(0.3).timeout
	check("a bullet into the puddle lights it", (puddles[0] as LiquidPuddle).lit)
	check("the enemy in it catches fire", FireSystem.is_burning(e1))
	await get_tree().create_timer(1.5).timeout
	check("fire spreads to the neighbouring puddle after 1.6 s", is_instance_valid(puddles[1]) and (puddles[1] as LiquidPuddle).lit)
	check("burning hurts (%.1f -> %.1f)" % [hp0, e1.hp if is_instance_valid(e1) else 0.0], not is_instance_valid(e1) or e1.hp < hp0)
	# 2. props: wood burns and spreads, metal is a firebreak
	if not TestKit.lacks("burning props", {"props": ["crate", "locker"]}):
		var crates: Array = get_tree().get_nodes_in_group("prop")
		var wood: Prop = crates[0]
		FireSystem.ignite(wood)
		check("a crate ignites", FireSystem.is_burning(wood))
		await get_tree().create_timer(2.2).timeout
		check("fire spreads to the next crate", is_instance_valid(crates[1]) and FireSystem.is_burning(crates[1]))
		check("the metal locker doesn't burn", is_instance_valid(crates[2]) and not FireSystem.is_burning(crates[2]))
	# 3. gas pipe: shoot it, a cloud appears, an enemy inside is hurt and loses sight
	var pipe: HazardFixture = get_tree().get_nodes_in_group("hazard").filter(func(h: Node) -> bool: return h.kind == "gas_pipe")[0]
	var e2 := _enemy(pipe.global_position + Vector3(1.0, 0.1, 0))
	pipe.take_damage({"amount": 10.0, "kind": "bullet"})
	await get_tree().create_timer(1.0).timeout
	check("shooting the gas pipe releases a cloud", get_tree().get_nodes_in_group("hazard_cloud").size() == 1)
	check("gas hurts and blinds", e2.hp < e2.max_hp and e2._blind > 0.0)
	check("gas blocks sight lines", HazardCloud.blocks(get_tree(), pipe.global_position + Vector3(-6, 1, 0), pipe.global_position + Vector3(6, 1, 0)))
	# 4. shock box arcs to a nearby enemy
	var box: HazardFixture = get_tree().get_nodes_in_group("hazard").filter(func(h: Node) -> bool: return h.kind == "shock_box")[0]
	var e3 := _enemy(box.global_position + Vector3(-2.0, 0.1, 0))
	box.take_damage({"amount": 10.0, "kind": "bullet"})
	await get_tree().create_timer(0.2).timeout
	check("the shock box zaps and stuns", e3.hp < e3.max_hp and e3._stun > 0.0)
	# 5. spike trap
	var e4 := _enemy(LevelData.cell_center(3, 7, 0) + Vector3.UP * 0.1)
	await get_tree().create_timer(0.4).timeout
	check("the spike plate hurts what steps on it", e4.hp < e4.max_hp)
	# 6. elevator: rides from storey 1 to 2
	var el: Elevator = get_tree().get_nodes_in_group("elevator")[0]
	check("an elevator spawned for the E column", el.stops == [0, 1])
	el.go_to(1)
	await get_tree().create_timer(4.0).timeout      # it shuts its doors first
	check("the elevator reaches the next storey", not el.moving and el.at == 1 and is_equal_approx(el._platform.position.y, LevelData.STOREY))
	# 7. optional AI elevator hook: an enemy downstairs sent upstairs calls the car and rides it
	check("ai_elevators links the shaft into the path graph", level.ai_elevators and level.find_path(LevelData.cell_center(10, 2, 0), LevelData.cell_center(10, 2, 1)).size() > 2)
	for other in get_tree().get_nodes_in_group("enemy") + get_tree().get_nodes_in_group("hazard_cloud") + get_tree().get_nodes_in_group("burning"):
		other.queue_free()                 # nothing else may distract the rider
	await get_tree().physics_frame
	var rider := _enemy(LevelData.cell_center(10, 2, 0) + Vector3.UP * 0.1)
	rider.frozen = false
	rider.post = LevelData.cell_center(10, 2, 1)
	rider.state = "return"
	rider._set_path(rider.post)
	for i in 40:
		await get_tree().create_timer(0.5).timeout
		if LevelData.world_to_cell(rider.global_position + Vector3.UP * 0.3).z == 1 and not el.holds(rider):
			break
	check("an enemy rides the elevator upstairs (storey %d)" % LevelData.world_to_cell(rider.global_position + Vector3.UP * 0.3).z, LevelData.world_to_cell(rider.global_position + Vector3.UP * 0.3).z == 1)
	# 8. music: synth track renders and loops, beat phase runs
	Sfx.play_music("synth:combat", 0.1)
	await get_tree().create_timer(4.0).timeout
	check("synth music renders and plays with a beat", Sfx.beat_phase() >= 0.0)
	# 9. a shootable rocket must not catch its own hitbox in its blast (used to recurse to a crash)
	var dummy := TrainingDummy.new()
	level.entities.add_child(dummy)
	dummy.global_position = LevelData.cell_center(6, 6, 0)
	var r1 := Projectile.spawn(level, dummy.global_position + Vector3(0, 1.0, 6.0), Vector3.FORWARD, ROCKET, null, 40.0)
	var blasts := [0]
	r1.exploded.connect(func(_p: Vector3) -> void: blasts[0] += 1)
	await get_tree().create_timer(0.6).timeout
	check("a rocket explodes once on a training dummy (%d blasts, dummy took %d)" % [blasts[0], int(dummy._total)], blasts[0] == 1 and dummy._total > 0.0)
	# two rockets side by side: shooting one chains the other, each still explodes once
	var mid := LevelData.cell_center(7, 3, 0) + Vector3.UP * 2.0
	var ra := Projectile.spawn(level, mid, Vector3.UP, {"speed": 0.0, "radius": 6.5, "blast": 150.0, "shootable": true, "life": 5.0, "kind": "blast"}, null)
	var rb := Projectile.spawn(level, mid + Vector3.RIGHT * 1.5, Vector3.UP, {"speed": 0.0, "radius": 6.5, "blast": 150.0, "shootable": true, "life": 5.0, "kind": "blast"}, null)
	var chain := [0]
	ra.exploded.connect(func(_p: Vector3) -> void: chain[0] += 1)
	rb.exploded.connect(func(_p: Vector3) -> void: chain[0] += 1)
	await get_tree().physics_frame
	await get_tree().physics_frame
	ra.take_damage({"amount": 10.0})
	ra.take_damage({"amount": 10.0})
	await get_tree().physics_frame
	check("shooting a rocket mid-air chains its neighbour, one blast each (%d)" % chain[0], chain[0] == 2)
	# 10. doors swing away from the opener and never trap anyone
	var door := Door.new()
	level.entities.add_child(door)
	door.global_position = LevelData.cell_center(10, 5, 0)
	var opener := _enemy(door.global_position + Vector3(0, 0.1, 1.6))
	await get_tree().physics_frame
	door.open_for(opener)
	await get_tree().create_timer(1.0).timeout
	check("a swing door opens away from whoever opens it", door.to_local(door._panel.global_position).z < -0.5 and door.solid)
	opener.global_position = door.global_position + Vector3(0.0, 0.1, 0.1)   # step into the doorway
	door.close()
	var trapped := 0
	for i in 120:                       # 1 s: the panel is never solid while it overlaps them
		await get_tree().physics_frame
		if door.solid and door._actor_in_panel():
			trapped += 1
	check("a closing door never goes solid on someone in the doorway (%d bad frames)" % trapped, trapped == 0)
	opener.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	door.close()
	await get_tree().create_timer(1.5).timeout
	check("the door is solid again once it's shut and clear", door.solid and not door.is_open)
	await get_tree().create_timer(0.3).timeout
	var slept := not door.is_physics_processing()
	var caller := _enemy(door.global_position + Vector3(0, 0.1, 1.4))
	await get_tree().create_timer(0.6).timeout
	check("it costs nothing while nobody is about, and opens for whoever comes", slept and door.is_open)
	caller.queue_free()
	# a locked one holds however hard you lean on it, and so does one an area has sealed
	for how: String in ["a locked door", "a sealed door"]:
		var shut := Door.new()
		if how == "a locked door":
			shut.lock_color = "red"
		level.entities.add_child(shut)
		shut.global_position = LevelData.cell_center(10, 5, 0)
		if how == "a sealed door":
			shut.seal(true)
		var pusher := CharacterBody3D.new()
		pusher.collision_layer = Layers.PLAYER
		pusher.collision_mask = Layers.WORLD
		pusher.add_to_group("player")
		var pcs := CollisionShape3D.new()
		var pcap := CapsuleShape3D.new()
		pcap.radius = 0.35
		pcap.height = 1.75
		pcs.shape = pcap
		pcs.position.y = 0.95
		pusher.add_child(pcs)
		level.entities.add_child(pusher)
		pusher.global_position = shut.global_position + Vector3(0, 0.05, 1.5)
		for i in 90:
			await get_tree().physics_frame
			pusher.velocity = Vector3(0, 0, -8.0)
			pusher.move_and_slide()
		check("%s holds against someone pushing on it (%.2f m short)" % [how, pusher.global_position.z - shut.global_position.z], pusher.global_position.z - shut.global_position.z > 0.3)
		pusher.queue_free()
		shut.queue_free()
		await get_tree().physics_frame
	await _gone()
	# 11. Pip's Bull Rush charges forward and hurls what it hits
	if TestKit.lacks("Bull Rush", {"characters": ["pip"]}):
		return
	var pip := ForgePlayer.new()
	pip.setup("pip", null, false)
	pip.position = LevelData.cell_center(3, 3, 0) + Vector3.UP * 0.1
	level.entities.add_child(pip)
	pip.set_facing(-PI / 2.0)                  # face +x
	var bull := _enemy(LevelData.cell_center(5, 3, 0) + Vector3.UP * 0.1)
	bull.hp = 1000.0
	var bull_hp := bull.hp
	await get_tree().physics_frame
	var rush: AbilityBase = null
	for a: AbilityBase in pip.kit.each():
		if a.row.get("name", "") == "Bull Rush":
			rush = a
	var start_x := pip.global_position.x
	if rush:
		rush.use()
	await get_tree().create_timer(0.6).timeout
	check("Bull Rush charges forward and hits (moved %.1f m, enemy hp %d -> %d)" % [pip.global_position.x - start_x, int(bull_hp), int(bull.hp)],
		rush != null and pip.global_position.x - start_x > 3.0 and bull.hp < bull_hp)
	pip.queue_free()


## Whoever did it can be gone by the time it matters: dead and taken away, a copy gone up in smoke, a player who has left. Godot stops
## at a freed object that's cast or handed on, so whatever remembers somebody has to ask first.
func _gone() -> void:
	var at := func(x: int, y: int) -> Enemy:
		var e := _enemy(LevelData.cell_center(x, y, 0) + Vector3.UP * 0.1)
		e.material = "organic"
		e.hp = 1000.0
		return e
	for n in get_tree().get_nodes_in_group("enemy") + get_tree().get_nodes_in_group("puddle"):
		n.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var by: Enemy = at.call(1, 1)
	var first: Enemy = at.call(3, 3)
	var beside := _enemy(first.global_position + Vector3(0.8, 0, 0))
	beside.material = "organic"
	beside.hp = 1000.0
	var cut: Enemy = at.call(3, 5)
	var pool := LiquidPuddle.new()
	level.entities.add_child(pool)
	pool.global_position = LevelData.cell_center(6, 5, 0)
	FireSystem.ignite(first, by)
	pool.light(by)
	cut.take_damage({"amount": 1.0, "kind": "bullet", "bleed": 5.0, "source": by})
	cut.frozen = false                         # a frozen one doesn't bleed either
	cut.def = cut.def.merged({"speed": 0.0}, true)
	by.free()
	await get_tree().create_timer(0.2, false).timeout
	var hp := cut.hp
	var late := _enemy(pool.global_position + Vector3.UP * 0.1)
	late.material = "organic"
	late.hp = 1000.0
	await get_tree().create_timer(2.4, false).timeout
	check("who started a fire is gone: it burns and spreads all the same", FireSystem.is_burning(beside) and beside.hp < 1000.0)
	check("so does a burning pool", FireSystem.is_burning(late) and late.hp < 1000.0)
	check("a wound bleeds on without whoever dealt it (%.1f)" % (hp - cut.hp), hp - cut.hp > 5.0)
	var held: Enemy = at.call(5, 3)
	var who := Node3D.new()
	level.entities.add_child(who)
	held.def = held.def.merged({"takedown": 0.5}, true)
	held.seize(who)
	who.free()
	await get_tree().create_timer(0.5, false).timeout
	check("and a blow from behind lands", held.hp < 1000.0 and not held._seized)
	for e: Enemy in [first, beside, cut, late, held]:
		e.queue_free()
	pool.queue_free()
	await get_tree().physics_frame
