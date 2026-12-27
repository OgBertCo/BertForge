extends Node3D
## Scripted checks for ziplines and the grapple hook (BERT-FORGE §4.12, §10.13): riding, leaping off, being pulled up a
## ledge, swinging over a gap, what a hook that bites anything does, and who else uses them.
##   godot --path . res://forge/tools/rope_test.tscn [-- --only=zipline,slopes,pull,swing,free,foes,friends,reach,mission]
## It brings its own levels, so it says the same in every game; only "mission" is the sample's. In them ¬ stands for a zipline (\).

const GORGE := """
####################
#....``````````....#
#.S¬.``````````....#
#....``````````....#
####################
"""

const CLIFF := """
##############
#,,,,,,,,,,,,#
#,,S,,,,,,,,,#
#,,,,,,,,,,,,#
#,,,,,,,,,,,,#
##############
---
##############
#~~~~~~~~,,,,#
#~~~~~~~~,,,,#
#~~~~~~~~,,,,#
#~~~~~~~~~~~~#
##############
"""

const CHASM := """
##################
#,,,,`````````,,,#
#,,S,`````````,,,#
#,,,,`````````,,,#
##################
"""

var results := []
var level: GridLevel
var player: ForgePlayer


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
	var only := str(Game.args.get("only", "")).split(",", false)
	for part: Array in [["zipline", _zipline], ["slopes", _slopes], ["pull", _pull], ["swing", _swing], ["free", _free], ["foes", _foes], ["friends", _friends], ["reach", _reach], ["mission", _mission]]:
		if only.is_empty() or only.has(part[0]):
			await (part[1] as Callable).call()
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("rope test: %d checks, %d failed" % [results.size(), fails])
	get_tree().quit(1 if fails > 0 else 0)


func check(name: String, ok: bool) -> void:
	results.append([name, ok])
	print(("PASS  " if ok else "FAIL  ") + name)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func until(sec: float, so: Callable) -> bool:
	for i in int(sec * Engine.physics_ticks_per_second):
		if so.call():
			return true
		await get_tree().physics_frame
	return so.call()


## `cells`: {"x,y" or "x,y,storey": options}, `points`: rows for the sidecar's "props"
func _stage(art: String, cells := {}, points := [], meta := {}) -> void:
	if level:
		level.queue_free()
		if is_instance_valid(player):
			player.queue_free()
		await frames(3)
	level = GridLevel.create(_drawn(art, cells, ({"props": points} as Dictionary).merged(meta)))
	add_child(level)
	await frames(2)
	player = _body(Hands.new(), level.markers.S[0].pos)
	player.set_facing(-PI / 2.0)                   # east
	await frames(20)


func _drawn(art: String, cells := {}, meta := {}) -> LevelData:
	var d := LevelData.parse(art.replace("¬", Zipline.CHAR))
	d.meta = ({"mode": "mission"} as Dictionary).merged(meta, true)
	for k: String in cells:
		var at := k.split(",")
		var c := Vector3i(int(at[0]), int(at[1]), int(at[2]) if at.size() > 2 else 0)
		var row: Dictionary = (cells[k] as Dictionary).duplicate(true)
		if row.has("ch"):
			d.set_ch(c.x, c.y, c.z, row.ch)
			row.erase("ch")
		d.set_opts(c.x, c.y, c.z, row)
	return d


func _body(brain: ActorBrain, at: Vector3) -> ForgePlayer:
	var p := ForgePlayer.new()
	p.setup(TestKit.hero(), brain, brain is Hands)
	p.position = at + Vector3.UP * 0.1
	add_child(p)
	return p


func _hands() -> Hands:
	return player.brain as Hands


func _put(cell: Vector3i, up := 0.1) -> void:
	player.stand_still()
	player.global_position = LevelData.cell_center(cell.x, cell.y, cell.z) + Vector3.UP * up


func _at(x: int, y: int, f := 0) -> Node3D:
	return level.placed.get(LevelData.key(f, x, y))


func _off(p: Vector3, x: int, y: int, f := 0) -> float:
	var c := LevelData.cell_center(x, y, f)
	return Vector2(p.x - c.x, p.z - c.z).length()


## Turns the player's eyes to a place.
func _look(to: Vector3) -> void:
	var way := to - player.head.global_position
	player.set_facing(atan2(-way.x, -way.z))
	player.pitch = atan2(way.y, Vector2(way.x, way.z).length())


func _tap(b: String) -> void:
	_hands().tapped = [b]


# ================================================================== ziplines

func _zipline() -> void:
	await _stage(GORGE, {"3,2": {"to": [13, 0, 0]}})
	var z := _at(3, 2) as Zipline
	var end := LevelData.cell_center(16, 2, 0)
	check("a zipline stands there", z != null and level.ziplines == [z] and z.length == 39.0)
	_put(Vector3i(3, 2, 0))
	await frames(20)
	check("you're told you can take it", player.focus == z and player.focus_prompt.contains("zipline"))
	var hp := player.hp
	_tap("interact")
	await frames(4)
	check("E takes hold", player.zip.on == z and player.hangs())
	await frames(60)
	check("you hang under the cable", absf(player.global_position.y + Zipline.HANG - z.point(player.zip.s).y) < 0.05)
	check("with a hand free", not player.hands_busy())
	_hands().held = ["aim"]
	await frames(30)
	check("aiming slows time (if you have it)", player.reflex_on or not player.reflex_enabled or not player.weapons.can_aim())
	_hands().held = []
	var fastest := [0.0]
	var t0 := Time.get_ticks_msec()
	check("it takes you across", await until(9.0, func() -> bool:
		fastest[0] = maxf(fastest[0], player.zip.v if player.zip.on else 0.0)
		return player.zip.on == null))
	print("      %.1f m/s, %.1f s" % [fastest[0], (Time.get_ticks_msec() - t0) / 1000.0])
	check("at its speed (%.1f m/s)" % fastest[0], fastest[0] > 12.5 and fastest[0] < 13.5)
	await frames(60)
	check("and puts you down at the end, unhurt", _off(player.global_position, 16, 2) < 1.4 and player.is_on_floor() and player.hp == hp)
	check("not back again", player.focus == null and player.zip.offer() == null)

	# off it early
	_put(Vector3i(3, 2, 0))
	player.set_facing(-PI / 2.0)
	await frames(20)
	_tap("interact")
	await until(4.0, func() -> bool: return player.zip.on and player.zip.s > 26.0)
	var x := player.global_position.x
	_tap("jump")
	await frames(3)
	check("jump leaps off with the speed you have", player.zip.on == null and player.hspeed() > 11.0 and player.velocity.y > 3.0)
	await until(3.0, func() -> bool: return player.is_on_floor())
	check("and that's far (%.1f m)" % (player.global_position.x - x), player.global_position.x - x > 8.0 and player.global_position.y > -0.1)
	_put(Vector3i(3, 2, 0))
	await frames(20)
	_tap("interact")
	await until(4.0, func() -> bool: return player.zip.on and player.zip.s > 10.0)
	_tap("crouch")
	await frames(3)
	check("crouch lets go", player.zip.on == null and player.velocity.y < 1.0)
	await until(3.0, func() -> bool: return player.is_on_floor())
	await frames(90)
	check("over a pit that's a fall", _off(player.global_position, 3, 2) < 3.5)

	# caught in the air, a moment too early
	_put(Vector3i(6, 2, 0), 2.3)
	_tap("interact")
	check("falling past, you catch hold of it", await until(1.0, func() -> bool: return player.zip.on == z))
	player.zip.let_go()
	_put(Vector3i(3, 2, 0))


## Down a slope, both ways, on a wire; and with somebody in the way.
func _slopes() -> void:
	await _stage(CLIFF, {"9,2,1": {"ch": Zipline.CHAR, "to": [-7, 0, -4.5], "both": true, "on": "power"}})
	var z := _at(9, 2, 1) as Zipline
	var fastest := [0.0]
	check("nothing's in its way", Zipline.problem(level.data, Vector3i(9, 2, 1)) == "")
	_put(Vector3i(9, 2, 1))
	player.set_facing(PI / 2.0)
	await frames(20)
	check("without power it says so", player.focus == z and player.focus_prompt.contains("power"))
	_tap("interact")
	await frames(5)
	check("and doesn't take you", player.zip.on == null)
	level.wires.turn("power", true)
	_tap("interact")
	fastest[0] = 0.0
	await frames(5)
	check("downhill it's faster", player.zip.on == z)
	await until(6.0, func() -> bool:
		fastest[0] = maxf(fastest[0], player.zip.v if player.zip.on else 0.0)
		return player.zip.on == null)
	check("(%.1f m/s)" % fastest[0], fastest[0] > 13.2)
	await frames(40)
	check("you get down", _off(player.global_position, 2, 2) < 1.6 and player.global_position.y < 0.1)
	await frames(20)
	_tap("interact")
	await frames(5)
	check("one that goes both ways takes you back", player.zip.on == z and player.zip.way == -1)
	await until(8.0, func() -> bool: return player.zip.on == null)
	await frames(40)
	check("up again", _off(player.global_position, 9, 2) < 1.6 and player.global_position.y > 4.3)

	# somebody in the way
	await _stage(GORGE.replace("`", "."), {"3,2": {"to": [13, 0, 0]}})
	var foe := Enemy.create(TestKit.enemy())
	foe.position = LevelData.cell_center(10, 2, 0) + Vector3.UP * 0.1
	level.entities.add_child(foe)
	await frames(5)
	foe.set_physics_process(false)
	_put(Vector3i(3, 2, 0))
	await frames(20)
	_tap("interact")
	check("whoever's in the way gets both feet", await until(5.0, func() -> bool: return not foe.is_alive() or foe.hp < foe.max_hp))
	foe.set_physics_process(true)
	check("and you glide on", await until(5.0, func() -> bool: return player.zip.on == null) and _off(player.global_position, 16, 2) < 2.5)


# ================================================================== the hook

const RING := {"grapple": "pull", "pos": [26.4, 6.4, 7.5]}

func _pull() -> void:
	await _stage(CLIFF, {}, [RING])
	var g := level.grapples[0]
	check("a point knows its ledge", g.lands and _off(g.land, 9, 2) < 0.1 and absf(g.land.y - 4.5) < 0.01)
	check("out of sight, nothing's offered", player.focus == null)
	_look(g.global_position)
	await frames(20)
	check("look at it and you're told", player.focus == g and player.focus_prompt == "Grapple")
	check("and it lights up", g._how == 2)
	_tap("interact")
	await frames(3)
	check("the hook flies", player.grapple.on)
	check("you're up on the ledge", await until(3.0, func() -> bool: return not player.grapple.on and player.is_on_floor() and player.global_position.y > 4.3))
	await frames(40)
	check("and stay there", _off(player.global_position, 9, 2) < 1.6 and player.global_position.y > 4.3)
	# let go half way
	_put(Vector3i(3, 2, 0))
	await frames(10)
	_look(g.global_position)
	await frames(20)
	_tap("interact")
	await until(1.0, func() -> bool: return player.grapple.holds and player.global_position.x > 15.0)
	_tap("jump")
	await frames(3)
	check("jump lets go with a leap", not player.grapple.on and player.velocity.y > 3.0 and player.hspeed() > 8.0)
	await until(3.0, func() -> bool: return player.is_on_floor())
	# a wall in between
	_put(Vector3i(3, 4, 0))
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.4, 12, 12)
	cs.shape = bs
	wall.add_child(cs)
	wall.position = Vector3(16, 6, 9)
	level.add_child(wall)
	_look(g.global_position)
	await frames(20)
	check("not through a wall", player.focus == null and g._how == 0)
	wall.queue_free()
	await frames(20)
	check("without it, yes", player.focus == g)
	player.grapple.how = "none"
	await frames(20)
	check("who has no hook sees nothing to do", player.focus == null and g._how == 0)

	# without a ledge you fly on, and hook the next
	await _stage(CHASM, {}, [{"grapple": "pull", "pos": [24.0, 6.5, 7.5]}, {"grapple": "pull", "pos": [36.0, 6.5, 7.5]}])
	g = level.grapples[0]
	check("over a chasm there's no ledge", not g.lands)
	_put(Vector3i(4, 2, 0))
	await frames(5)
	_look(g.global_position)
	await frames(20)
	_tap("interact")
	check("past it you fly on", await until(2.0, func() -> bool: return not player.grapple.on and player.global_position.x > 23.0))
	check("fast (%.1f m/s)" % player.hspeed(), player.hspeed() > 12.0)
	await frames(6)
	_look(level.grapples[1].global_position)
	await frames(16)
	_tap("interact")
	await until(3.0, func() -> bool: return player.is_on_floor())
	check("from one to the next, and over (%.1f m)" % player.global_position.x, player.global_position.x > 42.0 and player.global_position.y > -0.2)


func _swing() -> void:
	await _stage(CHASM, {}, [{"grapple": "swing", "pos": [28.5, 8.0, 7.5]}])
	var g := level.grapples[0]
	_put(Vector3i(4, 2, 0))
	await frames(5)
	_look(g.global_position)
	await frames(20)
	check("a swing point says so", player.focus == g and player.focus_prompt == "Swing")
	_hands().move = Vector2(0, -1)
	_tap("interact")
	var low := [99.0]
	var far := [0.0]
	var top := [0.0]
	await until(5.0, func() -> bool:
		if Engine.get_physics_frames() % 12 == 0 and Game.flag("path"):
			print("      %.1f %.1f  v %.1f %.1f  rope %.1f" % [player.global_position.x, player.global_position.y, player.velocity.x, player.velocity.y, player.grapple._long])
		if player.grapple.holds:
			low[0] = minf(low[0], player.global_position.y)
			top[0] = maxf(top[0], player.hspeed())
		far[0] = player.global_position.x
		return player.global_position.x > 32.0)
	print("      lowest %.2f, fastest %.1f, at %.1f, y %.2f, v %s" % [low[0], top[0], far[0], player.global_position.y, player.velocity])
	check("your feet stay off the ground", low[0] > -0.4)
	_tap("jump")
	await frames(2)
	check("jump lets go", not player.grapple.on)
	await until(3.0, func() -> bool: return player.is_on_floor())
	print("      landed at %.1f, %.1f" % [player.global_position.x, player.global_position.y])
	check("and you're over a gap of 27 metres", player.global_position.x > 42.0 and player.global_position.y > -0.2)
	_hands().move = Vector2.ZERO
	# from as far back as the hook reaches, with and without walking
	for w: float in [0.0, -1.0]:
		_put(Vector3i(3, 2, 0))
		await frames(5)
		_look(g.global_position)
		await frames(20)
		_hands().move = Vector2(0, w)
		_tap("interact")
		await until(4.0, func() -> bool: return player.global_position.x > 28.5 or player.global_position.y < -2.0)
		check("from well behind the edge too, %s" % ("walking" if w else "standing still"), player.grapple.on and player.global_position.x > 28.0)
		player.grapple.let_go()
	# what another machine shows of it
	player.puppet = true
	for w: Array in [[8, "climb"], [16, "swim"], [32, "hang"], [0, ""]]:
		player.set_net_state(player.global_transform, 0.0, Vector3.ZERO, w[0])
		await frames(8)
		check("a player on another machine is seen to %s" % (w[1] if w[1] else "stand"), player.body_model.stance == w[1])
	player.puppet = false
	# and nobody goes round and round
	_put(Vector3i(4, 2, 0))
	await frames(5)
	_look(g.global_position)
	await frames(20)
	_hands().move = Vector2(0, -1)
	_tap("interact")
	await frames(40)
	top[0] = 0.0
	for i in 480:
		top[0] = maxf(top[0], player.global_position.y + Grapple.HANDS)
		await get_tree().physics_frame
	check("held on to, it swings back (%.1f m high)" % top[0], player.grapple.on and top[0] < 8.5 and top[0] > 4.0)
	_hands().move = Vector2.ZERO


# the ledge has a wall under it here
const WALL := """
##############
#,,,,,,,,####~
#,,S,,,,,####~
#,,,,,,,,####~
#,,,,,,,,,,,,~
##############
---
##############
#~~~~~~~~,,,,#
#~~~~~~~~,,,,#
#~~~~~~~~,,,,#
#~~~~~~~~~~~~#
##############
"""

## A hook that bites anything, with a key of its own.
func _free() -> void:
	await _stage(WALL)
	player.grapple.how = "points"
	_look(Vector3(27, 3.6, 7.5))
	await frames(10)
	_tap("grapple")
	await frames(10)
	check("a hook for points only leaves walls alone", not player.grapple.on)
	player.grapple.how = "all"
	_tap("grapple")
	await frames(5)
	check("one for everything bites a wall", player.grapple.on)
	check("and takes you over its top", await until(3.0, func() -> bool: return not player.grapple.on and player.is_on_floor() and player.global_position.y > 4.3))
	_put(Vector3i(3, 2, 0))
	_look(Vector3(27, 1.0, 7.5))
	await frames(30)
	_tap("grapple")
	await frames(5)
	await until(3.0, func() -> bool: return not player.grapple.on)
	await frames(60)
	check("low down it only takes you there", player.global_position.x > 24.5 and player.global_position.y < 0.2)
	_put(Vector3i(3, 2, 0))
	_look(Vector3(9.0, 60.0, 7.5))
	await frames(10)
	_tap("grapple")
	await frames(10)
	check("into the sky it does nothing", not player.grapple.on)
	var foe := Enemy.create(TestKit.enemy())
	foe.position = LevelData.cell_center(7, 2, 0) + Vector3.UP * 0.1
	level.entities.add_child(foe)
	foe.set_physics_process(false)
	_look(foe.global_position + Vector3.UP * 1.2)
	await frames(20)
	_tap("grapple")
	await frames(3)
	foe.set_physics_process(true)
	var near := [99.0]
	await until(2.0, func() -> bool:
		near[0] = minf(near[0], foe.global_position.distance_to(player.global_position))
		return near[0] < 3.0)
	check("somebody light comes to you (%.1f m)" % near[0], near[0] < 4.0 and foe.is_alive() and not player.grapple.on)
	foe.queue_free()
	var big := Enemy.create(TestKit.enemy())
	big.position = LevelData.cell_center(8, 2, 0) + Vector3.UP * 0.1
	level.entities.add_child(big)
	big.armored = true
	big.set_physics_process(false)
	_put(Vector3i(3, 2, 0))
	_look(big.global_position + Vector3.UP * 1.2)
	await frames(20)
	_tap("grapple")
	await frames(5)
	check("to somebody in armour, you go", await until(2.0, func() -> bool: return not player.grapple.on and big.global_position.distance_to(player.global_position) < 3.2))


# ================================================================== everybody else

func _foes() -> void:
	await _stage(GORGE, {"3,2": {"to": [13, 0, 0], "on": "power"}})
	var z := _at(3, 2) as Zipline
	var a := LevelData.cell_center(2, 1, 0)
	var b := LevelData.cell_center(17, 2, 0)
	check("no path over it without power", level.find_path(a, b, GridLevel.ZIP).is_empty())
	level.wires.turn("power", true)
	await frames(2)
	check("with it, there is", level.find_path(a, b, GridLevel.ZIP).size() > 2 and level.find_path(a, b).is_empty())
	check("only the way it goes", level.find_path(b, a, GridLevel.ZIP).is_empty())
	_put(Vector3i(17, 2, 0))
	var two: Array[Enemy] = []
	for y: int in [1, 3]:
		var foe := Enemy.create(TestKit.enemy())
		foe.position = LevelData.cell_center(1, y, 0) + Vector3.UP * 0.1
		level.entities.add_child(foe)
		two.append(foe)
	await frames(10)
	for foe in two:
		foe.weapon = {}
		foe.target = player
		foe.last_seen = player.global_position
		foe.state = "chase"
	var hung := [false]
	var together := [99.0]
	var held := {}                            # every time somebody took hold
	player.max_hp = 9999.0
	player.hp = 9999.0
	check("those who hunt you take it too", await until(14.0, func() -> bool:
		for f in two:
			f.last_seen = player.global_position
			f._calm = 5.0
			if f._ride:
				held[f._ride] = true
		if z.last and z.last.hangs():
			hung[0] = hung[0] or (z.last.body as Enemy).body_model != null and (z.last.body as Enemy).body_model.stance == "hang"
		if two.all(func(f: Enemy) -> bool: return f._ride is ZipRide and f._ride.stage == 1):
			together[0] = minf(together[0], two[0].global_position.distance_to(two[1].global_position))
		return two.all(func(f: Enemy) -> bool: return f.global_position.x > 45.0)))
	check("hanging from it", hung[0])
	check("they take hold once each, however fast they come (%d)" % held.size(), held.size() == 2)
	check("one after the other (%.1f m)" % together[0], together[0] > 3.0)
	var foe := two[0]
	foe.global_position = LevelData.cell_center(3, 2, 0) + Vector3.UP * 0.1
	foe.velocity = Vector3.ZERO
	foe._ride = LadderRide.between(foe, level, LevelData.cell_center(3, 2, 0), LevelData.cell_center(16, 2, 0))
	check("(on it again)", foe._ride is ZipRide and await until(3.0, func() -> bool: return foe.global_position.x > 25.0))
	foe.take_damage({"amount": 1.0, "point": foe.global_position + Vector3.UP, "dir": Vector3.BACK, "source": player, "kind": "kick", "launch": Vector3(0, 2, 12)})
	check("a blow knocks them off, and down", await until(4.0, func() -> bool: return not is_instance_valid(foe) or not foe.is_alive()))


func _friends() -> void:
	await _stage(GORGE, {"3,2": {"to": [13, 0, 0]}})
	_put(Vector3i(16, 2, 0))
	var npc := ForgeNPC.new()
	npc.position = LevelData.cell_center(2, 3, 0) + Vector3.UP * 0.1
	level.entities.add_child(npc)
	npc.following = true
	npc.leader = player
	var rode := [false]
	check("somebody you lead comes after you", await until(9.0, func() -> bool:
		rode[0] = rode[0] or npc._ride is ZipRide
		return npc.global_position.x > 44.0 and npc._ride == null))
	check("on the zipline", rode[0])
	npc.queue_free()
	var bot := _body(BotBrain.new(), LevelData.cell_center(2, 1, 0))
	level.set_meta("x", 1)
	rode[0] = false
	bot.brain.set("_goal", LevelData.cell_center(17, 1, 0))
	(bot.brain as BotBrain).repath_every = 60.0
	bot.brain.set("_repath", 60.0)
	bot.brain.set("_path", level.find_path(bot.global_position, LevelData.cell_center(17, 1, 0), GridLevel.ZIP))
	check("so does a bot", await until(9.0, func() -> bool:
		rode[0] = rode[0] or bot.zip.on != null
		return bot.global_position.x > 47.0 and bot.is_on_floor()) and rode[0])
	bot.queue_free()
	if Registry.companions.is_empty():
		print("SKIP  companions on ropes: this game has none")
		return
	var pal := Companion.create(str(Registry.companions.keys()[0]))
	pal.leader = player
	pal.position = LevelData.cell_center(1, 2, 0) + Vector3.UP * 0.1
	add_child(pal)
	rode[0] = false
	check("a companion takes it", await until(9.0, func() -> bool:
		rode[0] = rode[0] or pal.zip.on != null
		return pal.global_position.x > 44.0 and pal.is_on_floor()) and rode[0] and pal.hp == pal.max_hp)
	pal.queue_free()
	await _stage(CLIFF, {}, [RING])
	_put(Vector3i(10, 2, 1))
	pal = Companion.create(str(Registry.companions.keys()[0]))
	pal.leader = player
	pal.position = LevelData.cell_center(2, 2, 0) + Vector3.UP * 0.1
	add_child(pal)
	rode[0] = false
	check("and hooks up a ledge behind you", await until(9.0, func() -> bool:
		rode[0] = rode[0] or pal.grapple.holds
		return pal.global_position.y > 4.3 and pal.is_on_floor()) and rode[0])


# ================================================================== what the editor's tools make of it

func _reach() -> void:
	var says := func(d: LevelData, bit: String) -> bool:
		return LevelValidator.check(d).any(func(r: Dictionary) -> bool: return str(r.text).contains(bit))
	var d := _drawn(GORGE, {"3,2": {}, "17,2": {"ch": "X"}}, {"objectives": [{"id": "out", "type": "reach", "text": "Get out"}]})
	check("a zipline that goes nowhere is pointed out", says.call(d, "goes nowhere"))
	check("and the exit is out of reach", _walk(d) == 0.0)
	d.set_opts(3, 2, 0, {"to": [13, 0, 0]})
	check("with an end, it's in reach", not says.call(d, "ipline") and _walk(d) > 40.0)
	d.set_opts(3, 2, 0, {"to": [8, 0, 0]})
	check("not one over the pit", says.call(d, "no floor to stand on"))
	d.set_opts(3, 2, 0, {"to": [13, 0, 0]})
	d.set_ch(9, 2, 0, "#")
	check("not one through a wall", says.call(d, "runs into a wall"))
	d.set_ch(9, 2, 0, "`")
	d.set_opts(3, 2, 0, {"to": [13, 0, 0], "on": "power"})
	check("nor one that never gets power", _walk(d) == 0.0)
	d.set_ch(1, 1, 0, Switch.CHAR)
	d.set_opts(1, 1, 0, {"switch": "lever", "wire": "power"})
	check("a lever does it", _walk(d) > 40.0)
	d = _drawn(CLIFF, {"12,2,1": {"ch": "X"}}, {"props": [RING], "objectives": [{"id": "out", "type": "reach", "text": "Get out"}]})
	check("a grapple point is a way up", Ways.hooks(d) == (_walk(d) > 0.0) and GrapplePoint.problem(d, RING) == "")
	check("(from where you see it)", GrapplePoint.ways(d).get(Vector3i(4, 2, 0), []) == [Vector3i(9, 2, 1)])
	d.meta.props = [{"grapple": "pull", "pos": [26.4, 40.0, 7.5]}]
	check("one out of reach is pointed out", says.call(d, "Nobody can use"))
	d.meta.props = [{"grapple": "swing", "pos": [20.4, 3.0, 7.5]}]
	check("and a swing that hangs too low", says.call(d, "too low"))
	d = LevelData.parse(CHASM.replace("`,,,#", "`...#"))
	d.meta["props"] = [{"grapple": "swing", "pos": [16.5, 7.5, 7.5]}]
	check("and one over a roof", says.call(d, "right under this swing"))
	d = _drawn(CHASM, {"16,2": {"ch": "X"}}, {"props": [{"grapple": "swing", "pos": [28.5, 8.0, 7.5]}], "objectives": [{"id": "out", "type": "reach", "text": "Get out"}]})
	check("a swing leads over a gap", Ways.hooks(d) == (_walk(d) > 0.0))
	# turned and mirrored with the room it's in
	d = _drawn(CLIFF, {"9,2,1": {"ch": Zipline.CHAR, "to": [-7, 0, -4.5]}}, {"props": [RING]})
	var t := LevelPiece.turned(d)
	var c := t.find_all(Zipline.CHAR)[0]
	check("a room keeps its zipline when it's turned", Zipline.problem(t, c) == "" and (t.opts(c.x, c.y, c.z).to as Array)[1] == -7)
	t = LevelPiece.mirrored(d)
	c = t.find_all(Zipline.CHAR)[0]
	check("and mirrored", Zipline.problem(t, c) == "" and (t.opts(c.x, c.y, c.z).to as Array)[0] == 7)
	check("the grapple point goes along", GrapplePoint.ledge(t, GrapplePoint.at(t.meta.props[0])) == Vector3i(4, 2, 1))
	check("what's in the way of a line", d.in_the_way(Vector3(4, 1, 7), Vector3(-0.0, 1, 7)) == "a wall" and d.in_the_way(Vector3(30, 1, 7), Vector3(30, 6, 7)) == "a floor" and d.in_the_way(Vector3(10, 1, 7), Vector3(10, 8, 7)) == "")


## Metres from the start to the exit, 0 if the report finds no way.
func _walk(d: LevelData) -> float:
	var r := LevelReport.make(d)
	return 0.0 if r.notes.any(func(n: String) -> bool: return n.contains("can't be reached")) else float(r.metres)


# ================================================================== a mission with all of it

const CABLEWAY := "res://game/levels/cableway.txt"

var _scene: Node
var _saves := []


## The sample's cable station from the first cable to the exit. Nobody shoots back, and the ways between the parts are skipped.
func _mission() -> void:
	if TestKit.lacks("the cableway", {"levels": [CABLEWAY]}):
		return
	var on := await _play(CABLEWAY)
	var issues := LevelValidator.check(level.data)
	check("the checks find nothing wrong with it", issues.is_empty())
	for i: Dictionary in issues:
		print("      ", i.text)
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		e.queue_free()
	_put(Vector3i(12, 11, 2))
	await frames(20)
	_tap("interact")
	check("the first cable goes down to the pylon", await until(9.0, func() -> bool: return player.zip.on == null and player.is_on_floor() and _off(player.global_position, 27, 11) < 3.0))
	_put(Vector3i(34, 11, 0))
	_look(Vector3(118.5, 7.6, 34.5))
	await frames(30)
	check("the arm isn't out yet", player.focus == null)
	check("the hook takes you up the block", await _hook(Vector3i(30, 12, 0), Vector3(92.0, 6.3, 27.7), Vector3i(30, 8, 1)))
	(_at(31, 7, 1) as Switch).interact(player)
	check("over to the survey", await _hook(Vector3i(34, 8, 0), Vector3(113.3, 2.2, 13.5), Vector3i(38, 4, 0)))
	check("and back", await _hook(Vector3i(38, 4, 0), Vector3(102.7, 2.2, 22.5), Vector3i(34, 7, 0)))
	_put(Vector3i(34, 11, 0))
	_look(Vector3(118.5, 7.6, 34.5))
	await frames(30)
	_hands().move = Vector2(0, -1)
	_tap("interact")
	await until(5.0, func() -> bool: return player.global_position.x > 122.0)
	_tap("jump")
	await until(3.0, func() -> bool: return player.is_on_floor())
	_hands().move = Vector2.ZERO
	check("you swing over to the far bank", player.global_position.x > 44 * 3.0 and player.global_position.y > -0.2)
	check("up the first ledge", await _hook(Vector3i(48, 12, 0), Vector3(155.3, 6.4, 37.5), Vector3i(52, 12, 1)))
	check("and the second", await _hook(Vector3i(52, 13, 1), Vector3(164.3, 10.9, 40.5), Vector3i(55, 13, 2)))
	_put(Vector3i(55, 23, 2))
	await frames(20)
	_tap("interact")
	await frames(5)
	check("the long cable has no power", player.zip.on == null)
	(_at(58, 18, 2) as Switch).interact(player)
	await frames(10)
	_tap("interact")
	await frames(5)
	check("the winch gives it some", player.zip.on != null)
	check("and it's a long way down", await until(16.0, func() -> bool: return player.zip.on == null and player.global_position.y < 3.0))
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		e.queue_free()
	_put(Vector3i(2, 24, 0))
	check("the mission is done", await until(5.0, func() -> bool: return on.finished))
	await _played()


## From a cell, looking at a point, to the ledge beside it.
func _hook(from: Vector3i, at: Vector3, to: Vector3i) -> bool:
	_put(from)
	await frames(10)
	_look(at)
	await frames(30)
	if not player.focus is GrapplePoint:
		return false
	_tap("interact")
	await frames(10)
	await until(3.0, func() -> bool: return not player.grapple.on and not player.mantling and player.is_on_floor())
	return absf(player.global_position.y - to.z * LevelData.STOREY) < 0.3 and _off(player.global_position, to.x, to.y) < 3.2


## The mission as it's really played, but with files of its own, so it never touches anybody's saves.
func _play(path: String) -> MissionDirector:
	if level:
		level.queue_free()
		if is_instance_valid(player):
			player.queue_free()
		await frames(3)
	_saves = [Campaign.save_path, Progress.save_path, Hints.save_path]
	Campaign.save_path = "user://campaign_test.dat"
	Progress.save_path = "user://progress_test.dat"
	Hints.save_path = "user://hints_test.dat"
	Game.params = {"level": path, "runner": TestKit.hero()}
	_scene = (load("res://game/scenes/mission.tscn") as PackedScene).instantiate()
	add_child(_scene)
	await frames(6)
	player = get_tree().get_first_node_in_group("player")
	level = player.level
	player.brain.queue_free()
	player.brain = Hands.new()
	player.brain.body = player
	player.add_child(player.brain)
	player.max_hp = 1e6
	player.hp = 1e6
	return MissionDirector.current


func _played() -> void:
	_scene.queue_free()
	player = null
	level = null
	await frames(3)
	for path: String in [Campaign.save_path, Progress.save_path, Hints.save_path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Campaign.save_path = _saves[0]
	Progress.save_path = _saves[1]
	Hints.save_path = _saves[2]
