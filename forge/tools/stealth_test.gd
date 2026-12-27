extends Node3D
## Scripted checks for sneaking (BERT-FORGE §7.13): what gives you away, what they do about it, takedowns, light, noises,
## bodies, cameras and the alarm.
##   godot --path . res://forge/tools/stealth_test.tscn [-- --only=plain,notice,dark,noise,takedown,bodies,camera,alarm,rounds,mission]
## It brings its own levels, so it says the same in every game; only "mission" is the sample's.

const HALL := """
##########################
#........................#
#..S.....................#
#........................#
#........................#
##########################
#..#######################
##########################
"""
const CLOSET := Vector2i(1, 6)           # nobody sees you in there

const ROOMS := """
####################
#.......#..........#
#..S...............#
#.......#..........#
#########..........#
#########..........#
####################
"""

var results := []
var level: GridLevel
var player: ForgePlayer
var kind := ""


## Holds the keys it's told to.
class Hands:
	extends ActorBrain
	var move := Vector2.ZERO
	var held := []
	var tapped := []

	func think(input: ActorInput, _real: float) -> void:
		for b in ActorInput.BUTTONS:
			input.set_held(b, held.has(b) or tapped.has(b))
		tapped = []
		input.move = move
		input.look = Vector2.ZERO
		input.commit()


func _ready() -> void:
	kind = _somebody()
	var only := str(Game.args.get("only", "")).split(",", false)
	for part: Array in [["plain", _plain], ["notice", _notice], ["dark", _dark], ["noise", _noise], ["takedown", _takedown], ["bodies", _bodies],
			["camera", _camera], ["alarm", _alarm], ["rounds", _rounds], ["mission", _mission]]:
		if only.is_empty() or only.has(part[0]):
			await (part[1] as Callable).call()
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("stealth test: %d checks, %d failed" % [results.size(), fails])
	get_tree().quit(1 if fails > 0 else 0)


func check(name: String, ok: bool) -> void:
	results.append([name, ok])
	print(("PASS  " if ok else "FAIL  ") + name)


## An enemy with a neck and two legs, whatever this game calls it.
func _somebody() -> String:
	for id: String in Registry.enemies:
		var d := Registry.enemy(id)
		if d.get("rank", "minion") == "minion" and d.get("material", "organic") == "organic" and d.get("armored", false) != true and d.get("turret", false) != true and float(d.get("speed", 4.0)) > 2.0 and d.get("swims", false) != true and d.get("flies", false) != true:
			return id
	return TestKit.enemy()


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


func _stage(art: String, meta := {}, cells := {}) -> void:
	if level:
		level.queue_free()
		if is_instance_valid(player):
			player.queue_free()
		for r in get_children():
			if r.name.begins_with("Ragdoll"):
				r.queue_free()
		await frames(3)
	var d := LevelData.parse(art)
	d.meta = ({"mode": "mission", "env": {"ambient_energy": 0.0, "sun_energy": 0.0}} as Dictionary).merged(meta, true)
	for k: String in cells:
		var at := k.split(",")
		var row: Dictionary = (cells[k] as Dictionary).duplicate(true)
		if row.has("ch"):
			d.set_ch(int(at[0]), int(at[1]), 0, row.ch)
			row.erase("ch")
		d.set_opts(int(at[0]), int(at[1]), 0, row)
	level = GridLevel.create(d)
	add_child(level)
	await frames(2)
	player = ForgePlayer.new()
	player.setup(TestKit.hero(), Hands.new(), true)
	player.position = level.markers.S[0].pos + Vector3.UP * 0.1
	add_child(player)
	player.damage_scale = 1.0
	player.set_facing(-PI / 2.0)                   # east
	await frames(20)


func _hands() -> Hands:
	return player.brain as Hands


func _put(cell: Vector2i) -> void:
	player.stand_still()
	player.global_position = LevelData.cell_center(cell.x, cell.y, 0) + Vector3.UP * 0.05
	await frames(4)


## Somebody at a cell, looking along `yaw` (0 = north, PI / 2 = west, -PI / 2 = east), who doesn't hurt anybody.
func _foe(cell: Vector2i, yaw := 0.0, opts := {}) -> Enemy:
	var e := Enemy.create(kind, ({"still": true, "patrol": false} as Dictionary).merged(opts, true))
	e.position = LevelData.cell_center(cell.x, cell.y, 0) + Vector3.UP * 0.05
	e.rotation.y = yaw
	level.entities.add_child(e)
	e.damage_scale = 0.0
	await frames(3)
	return e


func _low(yes := true) -> void:
	_hands().held = ["crouch"] if yes else []
	await frames(40)


# ------------------------------------------------------------------ an ordinary level

func _plain() -> void:
	await _stage(HALL)
	var st := level.stealth
	check("a level isn't for sneaking unless it says so", not st.on and Stealth.here(get_tree()) == st)
	var foe := await _foe(Vector2i(9, 2), PI / 2.0)
	check("there, they see you at once when you're standing", await until(0.4, func() -> bool: return foe.state == "chase"))
	foe.queue_free()
	await _low()
	foe = await _foe(Vector2i(12, 2), PI / 2.0)
	await secs(0.3)
	check("and need a moment when you creep", foe.state != "chase" and foe.aware > 0.0)
	check("but not a long one", await until(2.0, func() -> bool: return foe.state == "chase"))
	foe.queue_free()
	await _put(Vector2i(4, 2))
	foe = await _foe(Vector2i(5, 2), -PI / 2.0)
	player.global_position.x = foe.global_position.x - 2.0
	await secs(1.0)
	check("creep, and you can be right behind them", foe.state in Stealth.CALM and foe.aware <= 0.0)
	await _low(false)
	check("stand up there, and they know", await until(0.6, func() -> bool: return foe.state == "chase"))
	foe.queue_free()


# ------------------------------------------------------------------ being noticed

func _notice() -> void:
	await _stage(HALL, {"stealth": {"dark": 1.0}})
	var st := level.stealth
	check("a level for sneaking has rules of its own", st.on and st.num("notice") > 0.5 and st.num("dark") == 1.0)
	var foe := await _foe(Vector2i(9, 2), PI / 2.0)
	await secs(0.25)
	check("here they need a moment even when you stand in front of them", foe.state != "chase" and foe.aware > 0.0)
	check("and the HUD knows who it is", st.watch.size() == 1 and st.watch[0].who == foe)
	check("then they stop and wonder", await until(2.0, func() -> bool: return foe.state == "curious"))
	check("and then they know", await until(3.0, func() -> bool: return foe.state == "chase") and st.seen == 1 and st.watch.is_empty())
	foe.queue_free()
	await frames(2)
	# somebody they lose sight of again
	await _put(Vector2i(5, 2))
	foe = await _foe(Vector2i(10, 2), PI / 2.0)
	await until(3.0, func() -> bool: return foe.state == "curious")
	await _put(CLOSET)
	await _low()
	check("whoever wonders goes to see", await until(4.0, func() -> bool: return foe.global_position.x < LevelData.cell_center(10, 2, 0).x - 2.0) and foe.state == "curious")
	check("finds nobody, and goes back to where they were", await until(25.0, func() -> bool: return foe.state == "idle") and foe.global_position.distance_to(foe.post) < 1.6)
	check("facing the way they did", absf(wrapf(foe.rotation.y - foe.post_yaw, -PI, PI)) < 0.2 and foe.aware < 0.05)
	foe.queue_free()
	await _low(false)
	# how long it takes
	var near := st.look(player, 5.0, 1.0, 0.1)
	check("far away takes longer", near > st.look(player, 15.0, 1.0, 0.1) * 2.0)
	check("so does the corner of an eye", near > st.look(player, 5.0, 0.0, 0.1) * 1.3)
	check("whoever is on their guard is quicker", st.look(player, 5.0, 1.0, 0.1, 2.0) > near * 1.8)
	Game.settings.foe_notice = 2.0
	check("and there's a setting for it", is_equal_approx(st.look(player, 5.0, 1.0, 0.1), near * 0.5))
	Game.settings.foe_notice = 1.0
	var far := st.sight(player, 40.0)
	await _low()
	check("creeping, it takes longer, and they don't see as far", st.look(player, 5.0, 1.0, 0.1) < near * 0.7 and st.sight(player, 40.0) < far * 0.9)
	await _low(false)
	# telling the others
	await _put(Vector2i(3, 2))
	foe = await _foe(Vector2i(8, 2), PI / 2.0)
	var other := await _foe(Vector2i(12, 3), -PI / 2.0)
	await until(4.0, func() -> bool: return foe.state == "chase")
	check("it takes them a moment to call out", other.state in Stealth.CALM)
	await secs(0.5)
	check("and you have that long to stop them", other.state in Stealth.CALM)
	check("then the others come and look", await until(3.0, func() -> bool: return other.state in ["search", "chase"]))
	foe.queue_free()
	other.queue_free()
	await frames(2)
	await _put(Vector2i(3, 2))
	foe = await _foe(Vector2i(8, 2), PI / 2.0)
	other = await _foe(Vector2i(12, 3), -PI / 2.0)
	await until(4.0, func() -> bool: return foe.state == "chase")
	player.global_position = LevelData.cell_center(3, 2, 0)
	Combat.apply(foe, {"amount": 9999.0, "source": player, "kind": "melee", "point": foe.eye(), "dir": Vector3.RIGHT})
	await secs(2.5)
	check("stopped in time, nobody hears of it", other.state in Stealth.CALM)
	other.queue_free()


# ------------------------------------------------------------------ light and dark

func _dark() -> void:
	await _stage(ROOMS, {"stealth": true}, {"14,3": {"ch": "l", "energy": 3.0, "range": 8.0}, "4,2": {}})
	var st := level.stealth
	await _put(Vector2i(14, 3))
	var under := st.light(player.global_position + Vector3.UP, player)
	await _put(Vector2i(16, 3))
	var beside := st.light(player.global_position + Vector3.UP, player)
	await _put(Vector2i(2, 1))
	var away := st.light(player.global_position + Vector3.UP, player)
	await secs(0.3)
	var hidden := st.lit(player)
	check("there's light under a lamp, less beside it and none in the next room (%.2f, %.2f, %.2f)" % [under, beside, away], under > beside and beside > away and away < 0.1)
	check("in the dark you're hardly there", hidden < 0.2)
	var short := st.sight(player, 40.0)
	await _put(Vector2i(14, 3))
	await secs(0.3)
	check("and they have to come much closer to see you", st.lit(player) > 0.9 and st.sight(player, 40.0) > short * 2.0)
	# a lamp that goes out
	var lamp: Node3D = level.placed["0:14:3"]
	var glass := lamp.get_node_or_null("Glass")
	check("lamps can be shot", glass != null)
	Combat.apply(glass, {"amount": 5.0, "source": null, "kind": "blast"})
	await secs(0.3)
	check("only by the player", st.lit(player) > 0.9)
	Combat.apply(glass, {"amount": 5.0, "source": player, "kind": "bullet"})
	await secs(0.3)
	check("and then it's dark there", st.lit(player) < 0.2)
	check("a checkpoint remembers which", (st.save_state().out as Array) == ["0:14:3"])
	level.wires.link(lamp, "never_on")
	level.wires.turn("never_on", true)
	await secs(0.3)
	check("no switch brings it back", st.lit(player) < 0.2)
	await _stage(ROOMS, {}, {"14,3": {"ch": "l"}})
	check("in an ordinary level nobody cares, and the lamps stay on", level.stealth.lit(player) == 1.0 and (level.placed["0:14:3"] as Node).get_node_or_null("Glass") == null)


# ------------------------------------------------------------------ noises

func _noise() -> void:
	await _stage(ROOMS, {"stealth": true})
	var st := level.stealth
	var foe := await _foe(Vector2i(6, 1), -PI / 2.0)
	await _put(Vector2i(2, 2))
	player.set_facing(-PI / 2.0)
	_hands().held = ["crouch"]
	await frames(40)
	_hands().move = Vector2(0, -1)
	await secs(1.2)
	check("nobody hears you creep", foe.state == "idle" and foe.aware <= 0.0)
	_hands().held = []
	check("but they hear you walk", await until(1.5, func() -> bool: return foe.state == "curious"))
	_hands().move = Vector2.ZERO
	foe.queue_free()
	await frames(2)
	foe = await _foe(Vector2i(15, 4), -PI / 2.0)
	await _put(Vector2i(2, 2))
	_hands().move = Vector2(0, -1)
	await secs(0.8)
	check("not from two rooms away", foe.state == "idle")
	_hands().move = Vector2.ZERO
	# a pebble
	_hands().held = ["crouch"]
	await _put(Vector2i(9, 4))
	player.set_facing(-PI / 2.0 + 0.62)            # past them, at the far wall
	await frames(40)
	_hands().tapped = ["throw"]
	check("a pebble makes them look", await until(3.0, func() -> bool: return foe.state == "curious"))
	check("where it fell, not where you are", foe.last_seen.distance_to(player.global_position) > 8.0)
	foe.queue_free()
	await frames(2)
	foe = await _foe(Vector2i(15, 4), -PI / 2.0)
	level.alert_near(player.global_position, 40.0, player)
	await frames(3)
	check("a shot has them looking for you at once", foe.state == "search")
	foe.queue_free()
	await _stage(ROOMS)
	foe = await _foe(Vector2i(6, 1), -PI / 2.0)
	await _put(Vector2i(2, 2))
	st = level.stealth
	st.step(player, 2.0)
	_hands().tapped = ["throw"]
	await secs(0.5)
	check("in an ordinary level steps don't count, and there are no pebbles", foe.state == "idle" and get_tree().get_nodes_in_group("projectile").is_empty())
	foe.queue_free()


# ------------------------------------------------------------------ from behind

func _takedown() -> void:
	await _stage(HALL, {"stealth": true})
	var st := level.stealth
	var foe := await _foe(Vector2i(8, 2), -PI / 2.0)
	var other := await _foe(Vector2i(14, 2), -PI / 2.0)
	await _low()
	await _put(Vector2i(7, 2))
	player.global_position.x = foe.global_position.x - 1.5
	player.set_facing(-PI / 2.0)
	check("behind somebody, there's something to press", await until(0.5, func() -> bool: return player.focus == foe and player.focus_prompt != ""))
	_hands().tapped = ["interact"]
	await frames(3)
	check("they can't do a thing", foe._seized and foe.state != "dead")
	check("and down they go", await until(1.0, func() -> bool: return not is_instance_valid(foe) or foe.state == "dead"))
	await secs(1.0)
	check("without anybody noticing", is_instance_valid(other) and other.state == "idle" and st.takedowns == 1 and st.seen == 0 and player.kills == 1)
	other.queue_free()
	foe = await _foe(Vector2i(8, 2), PI / 2.0)
	check("not from the front", not foe.can_be_taken(player))
	foe.queue_free()
	foe = await _foe(Vector2i(8, 2), -PI / 2.0)
	foe.look_for(player.global_position)
	check("nor when they're looking for you", not foe.can_be_taken(player))
	foe.queue_free()
	foe = await _foe(Vector2i(8, 2), -PI / 2.0, {"role": "miniboss"})
	player.global_position = foe.global_position - Vector3(1.4, 0, 0)
	check("somebody bigger can't be taken like that", foe.rank() == "minion" or not foe.can_be_taken(player))
	foe.def["takedown"] = 0.4
	check("unless their row says what it costs them", foe.can_be_taken(player) and foe.interact_prompt(player) == "Strike from behind")
	var hp := foe.hp
	player.take_down(foe)
	await secs(0.6)
	check("and then they know", foe.state == "chase" and foe.hp < hp and foe.hp > 0.0)
	foe.queue_free()
	await frames(2)
	await _put(Vector2i(3, 2))
	foe = await _foe(Vector2i(12, 2), -PI / 2.0, {"hp_mult": 50.0})
	hp = foe.hp
	Combat.apply(foe, {"amount": 10.0, "source": player, "kind": "bullet", "point": foe.global_position + Vector3.UP, "dir": Vector3.RIGHT})
	var first := hp - foe.hp
	hp = foe.hp
	Combat.apply(foe, {"amount": 10.0, "source": player, "kind": "bullet", "point": foe.global_position + Vector3.UP, "dir": Vector3.RIGHT})
	check("a hit nobody expects counts double", is_equal_approx(first, (hp - foe.hp) * st.num("surprise")) and foe.state == "chase")
	foe.queue_free()


# ------------------------------------------------------------------ bodies

func _bodies() -> void:
	await _stage(HALL, {"stealth": {"dark": 1.0}})
	var st := level.stealth
	await _low()
	var foe := await _foe(Vector2i(8, 2), -PI / 2.0)
	player.global_position = foe.global_position - Vector3(1.4, 0, 0)
	player.take_down(foe)
	await secs(1.5)
	check("a body stays where it fell", st.bodies.size() == 1 and is_instance_valid(st.bodies[0].rag))
	if st.bodies.is_empty():
		return
	var rag: Node3D = st.bodies[0].rag
	player.global_position = Stealth.middle(rag) - Vector3(1.2, 0.0, 0)
	player.global_position.y = 0.05
	player.set_facing(-PI / 2.0)
	player.pitch = -0.9
	check("and can be picked up", await until(1.0, func() -> bool: return player.focus is Stealth.Body))
	_hands().tapped = ["interact"]
	await frames(4)
	check("over the shoulder, with no hand free", player.carry.rag == rag and player.hands_busy() and player.focus_prompt == "Put the body down")
	_hands().held = []
	await frames(40)
	_hands().move = Vector2(0, 1)
	await secs(2.0)
	check("they walk slower with it (%.1f m/s)" % player.hspeed(), player.hspeed() > 1.0 and player.hspeed() < player.walk * 0.75)
	check("and it comes along (%.2f m off)" % Stealth.middle(rag).distance_to(player.head.global_position), Stealth.middle(rag).distance_to(player.head.global_position) < 0.8)
	_hands().move = Vector2.ZERO
	await secs(0.3)
	_hands().tapped = ["interact"]
	await secs(1.5)
	check("put down, it lies there", player.carry.rag == null and not rag.has_meta("carried") and Stealth.middle(rag).y < 0.8)
	# and is found
	await _low()
	var at := LevelData.world_to_cell(Stealth.middle(rag))
	await _put(CLOSET)
	var friend := await _foe(Vector2i(at.x + 8, 3), -PI / 2.0)
	var guard := await _foe(Vector2i(at.x + 5, 2), PI / 2.0)
	check("somebody who sees it is alarmed", await until(2.0, func() -> bool: return guard.state == "search") and st.bodies_found == 1)
	check("and calls the others", friend.state == "search")
	guard.queue_free()
	friend.queue_free()
	await _stage(HALL)
	foe = await _foe(Vector2i(8, 2), -PI / 2.0)
	Combat.apply(foe, {"amount": 9999.0, "source": player, "kind": "melee", "point": foe.eye(), "dir": Vector3.RIGHT})
	await frames(5)
	check("in an ordinary level nobody keeps count of them", level.stealth.bodies.is_empty())


# ------------------------------------------------------------------ cameras

func _camera() -> void:
	var on_wall := WatchCamera.place(LevelData.parse(HALL), Vector3(12.0 * 3 + 1.5, 3.3, 3.6), 0.0)
	check("a camera hangs on the wall it's put beside, looking away from it", on_wall.wall == true and absf(wrapf(float(on_wall.yaw) - 180.0, -180.0, 180.0)) < 0.1 and float(on_wall.pos.z) < 3.4)
	var row := {"camera": "still", "pos": [36.0, 3.3, 3.3], "yaw": 180.0, "wire": "spotted", "tilt": 30.0}
	await _stage(HALL, {"stealth": true, "props": [row, {"camera": "sweep", "pos": [60.0, 3.3, 3.3], "yaw": 180.0, "on": "power", "period": 2.0}]})
	var st := level.stealth
	var cam: WatchCamera = level.placed["prop:0"]
	var second: WatchCamera = level.placed["prop:1"]
	check("nothing wrong with it", WatchCamera.problem(level.data, row) == "" and not WatchCamera.seen_cells(level.data, row).is_empty())
	check("one without power does nothing", not second.works())
	level.wires.turn("power", true)
	var from := second._arm.rotation.y
	await secs(0.5)
	check("and with it, it turns", second.works() and absf(second._arm.rotation.y - from) > 0.1)
	await _low()
	player.global_position = Vector3(36.0, 0.05, 8.5)
	await secs(0.4)
	check("it takes a camera a moment (%.2f)" % cam.amount, cam.amount > 0.1 and cam.amount < 1.0 and st.watch.size() == 1)
	player.global_position = Vector3(9.0, 0.05, 8.5)
	check("out of its light, it forgets", await until(3.0, func() -> bool: return cam.amount <= 0.0) and not st.alarm)
	player.global_position = Vector3(36.0, 0.05, 8.5)
	check("stay in it, and the alarm rings, dark or not", await until(3.0, func() -> bool: return st.alarm) and st.seen == 1 and level.wires.is_on("spotted"))
	Combat.apply(cam, {"amount": 100.0, "source": player, "kind": "bullet"})
	await frames(3)
	check("a shot puts it out", cam.dead and not cam.works() and cam.save_state() == {"dead": true})
	second.emp(0.5)
	check("a pulse only for a while", not second.works() and await until(1.0, second.works))


# ------------------------------------------------------------------ the alarm

func _alarm() -> void:
	var row := {"alarm": "panel", "pos": [57.0, 1.4, 3.12], "yaw": 180.0, "wire": "bells"}
	await _stage(HALL, {"stealth": {"dark": 1.0, "alarm": 3.0}, "props": [row]})
	var st := level.stealth
	var panel: AlarmPanel = level.placed["prop:0"]
	check("nothing wrong with it", AlarmPanel.problem(level.data, row) == "")
	await _put(Vector2i(9, 3))
	var foe := await _foe(Vector2i(14, 2), PI / 2.0)
	var far := await _foe(Vector2i(23, 4), -PI / 2.0)
	await until(4.0, func() -> bool: return foe.state == "chase")
	check("whoever finds you runs to the alarm", await until(3.0, func() -> bool: return foe._errand == panel))
	check("and rings it", await until(12.0, func() -> bool: return st.alarm) and level.wires.is_on("bells") and st.alarms == 1)
	check("everybody comes", far.state in ["search", "chase"])
	foe.queue_free()
	far.queue_free()
	await _put(Vector2i(1, 4))
	check("it stops by itself", await until(14.0, func() -> bool: return not st.alarm) and not level.wires.is_on("bells"))
	st.ring(player.global_position)
	panel.get_child(panel.get_child_count() - 1).interact(player)
	check("or you turn it off", not st.alarm)
	panel.get_child(panel.get_child_count() - 1).interact(player)
	check("cut, it never rings again", panel.cut and not panel.works() and st.panel_for(await _foe(Vector2i(17, 2))) == null)


# ------------------------------------------------------------------ patrols

func _rounds() -> void:
	await _stage(HALL, {"stealth": true})
	await _put(Vector2i(1, 4))
	await _low()
	var foe := await _foe(Vector2i(10, 2), 0.0, {"stops": [[4, 0], [4, 2]], "wait": 0.3})
	var at := func(c: Vector2i) -> bool: return Vector2(foe.global_position.x, foe.global_position.z).distance_to(Vector2(c.x * 3 + 1.5, c.y * 3 + 1.5)) < 1.0
	check("a guard walks to the first stop", await until(15.0, at.bind(Vector2i(14, 2))))
	check("and the second", await until(10.0, at.bind(Vector2i(14, 4))))
	check("and back again", await until(20.0, at.bind(Vector2i(10, 2))))
	foe.wonder(foe.global_position + Vector3(6, 0, 0))
	check("called away", foe.state == "curious")
	check("they take it up again", await until(25.0, func() -> bool: return foe.state == "idle") and await until(20.0, func() -> bool: return at.call(Vector2i(14, 2)) or at.call(Vector2i(10, 2)) or at.call(Vector2i(14, 4))))
	foe.queue_free()
	foe = await _foe(Vector2i(14, 2), 0.0, {"still": false})
	var least := 0.0
	var most := 0.0
	for i in 60:
		await secs(0.2)
		least = minf(least, wrapf(foe.rotation.y, -PI, PI))
		most = maxf(most, wrapf(foe.rotation.y, -PI, PI))
	check("one who stands there looks to both sides (%.1f, %.1f)" % [least, most], least < -0.5 and most > 0.5)
	foe.queue_free()


# ------------------------------------------------------------------ the sample's

var _scene: MissionScene


func _to(x: int, y: int, f := 0) -> void:
	player.stand_still()
	player.global_position = LevelData.cell_center(x, y, f) + Vector3.UP * 0.05
	await frames(12)


func _thing(x: int, y: int, f := 0) -> Node:
	for n: Node in get_tree().get_nodes_in_group("interactable") + get_tree().get_nodes_in_group("pickup"):
		if n is Node3D and LevelData.world_to_cell((n as Node3D).global_position) == Vector3i(x, y, f):
			return n
	return null


func _guard(x: int, y: int, f := 0) -> Enemy:
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		if e.placed == Vector3i(x, y, f):
			return e
	return null


## The way somebody quiet goes: in by the store, the cameras off, the card from the corner office, the ledger, the cable, the car.
func _mission() -> void:
	const AT := "res://game/levels/after_hours.txt"
	if TestKit.lacks("mission", {"levels": [AT]}):
		return
	var d := LevelData.load_file(AT)
	var wrong := LevelValidator.check(d)
	check("the sample's own mission has nothing to put right", wrong.is_empty())
	for i: Dictionary in wrong:
		print("      ", i.text)
	if level:
		level.queue_free()
		if is_instance_valid(player):
			player.queue_free()
		await frames(3)
	Game.params = {"level": AT, "runner": TestKit.hero(), "mission": "after_hours"}
	_scene = (load("res://game/scenes/mission.tscn") as PackedScene).instantiate()
	add_child(_scene)
	await frames(6)
	player = get_tree().get_first_node_in_group("player")
	level = player.level
	player.brain.queue_free()
	player.brain = Hands.new()
	player.brain.body = player
	player.add_child(player.brain)
	var st := level.stealth
	var on := MissionDirector.current
	check("ten guards, four cameras, three alarms", get_tree().get_nodes_in_group("enemy").size() == 10 and st.cameras.size() == 4 and st.panels.size() == 3)
	await secs(3.0)
	check("nobody sees you where you begin", st.seen == 0 and not st.alarm)
	await _to(9, 9)
	var walk := {}
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		if (e.opts.get("stops", []) as Array).size() > 0:
			walk[e] = [e.global_position, 0.0]
	for i in 32:
		await secs(0.25)
		for e: Enemy in walk:
			walk[e][1] = maxf(walk[e][1], e.global_position.distance_to(walk[e][0]))
	var stuck := walk.keys().filter(func(e: Enemy) -> bool: return walk[e][1] < 1.5 and not e.asleep).map(func(e: Enemy) -> Vector3i: return e.placed)
	check("the guards are on their rounds %s" % [stuck], stuck.is_empty() and walk.size() == 7)
	check("nobody sees you in the store either", st.seen == 0)
	# one of them, from behind, the way it's meant to be done
	var g := _guard(13, 15)
	var victim: WeakRef = weakref(g)
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		if e != g:
			e.frozen = true
	_hands().held = ["crouch"]
	player.global_position = g.global_position + g.global_basis.z * 1.5
	player.stand_still()
	player.set_facing(g.global_rotation.y)
	await frames(8)
	_hands().tapped = ["interact"]
	check("the one in the lobby can be taken from behind", await until(2.0, func() -> bool: return victim.get_ref() == null or victim.get_ref().state == "dead") and st.takedowns == 1 and st.seen == 0)
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):      # the rest of this is about the building
		if e != g:
			e.queue_free()
	await frames(4)
	_hands().held = []
	await _to(31, 17)
	(_thing(31, 17) as Switch).interact(player)
	await frames(10)
	check("the lever in the guard room puts out every camera", st.cameras.all(func(c: WatchCamera) -> bool: return not c.works()))
	await _to(23, 6)
	await _to(21, 18, 1)
	await _to(12, 12, 1)
	player.global_position.z += 1.1
	player.set_facing(PI)
	await frames(10)
	_hands().tapped = ["interact"]
	check("the card opens the vault", await until(3.0, func() -> bool: return Combat.line_clear(player.get_world_3d().direct_space_state, LevelData.cell_center(12, 14, 1) + Vector3.UP, LevelData.cell_center(12, 12, 1) + Vector3.UP, [player])))
	# the last checkpoint knows how quiet it has been
	var lamp := LevelData.key(1, 18, 8)
	st.put_out(lamp)
	await frames(3)
	var dark := st.light(LevelData.cell_center(18, 8, 1) + Vector3.UP)
	var snap := Checkpoint.take(_scene, "here", "")
	check("a checkpoint keeps it", int(snap.stealth.takedowns) == 1)
	await _to(11, 18, 1)
	check("the ledger is the only thing you came for", await until(3.0, func() -> bool: return on.stage == 1))
	await _to(32, 16, 1)
	player.set_facing(atan2(-9.0, 24.0))
	await secs(0.5)
	_hands().tapped = ["interact"]
	check("the cable goes down to the car park", await until(12.0, func() -> bool: return player.zip.on == null and player.is_on_floor() and player.global_position.y < 1.0 and player.global_position.x > 99.0))
	await _to(35, 3)
	check("and that's the mission", await until(5.0, func() -> bool: return on.finished))
	var ghost: ObjectiveBase = on.objectives.filter(func(o: ObjectiveBase) -> bool: return o.id == "ghost")[0]
	check("with nobody the wiser", ghost.done and not ghost.failed)
	check("which the results say", st.summary() != "")
	print("      ", st.summary())
	_scene.queue_free()
	await frames(3)
	Game.params["checkpoint"] = snap
	_scene = (load("res://game/scenes/mission.tscn") as PackedScene).instantiate()
	add_child(_scene)
	await frames(10)
	player = get_tree().get_first_node_in_group("player")
	level = player.level
	check("back at the checkpoint: the lamp is out, the cameras are off, it knows how quiet you were",
		absf(level.stealth.light(LevelData.cell_center(18, 8, 1) + Vector3.UP) - dark) < 0.02 and level.stealth.cameras.all(func(c: WatchCamera) -> bool: return not c.works())
		and level.stealth.takedowns == 1)
	_scene.queue_free()
	player = null
	level = null
	await frames(3)
	Game.params = {}
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
