extends Node3D
## Scripted checks for ladders and water (BERT-FORGE §4.11, §10.9): climbing up, down and off, wading, swimming,
## diving, breath, currents, who drowns, and that everybody finds their way over both.
##   godot --path . res://forge/tools/terrain_test.tscn [-- --only=ladders|water|flooded|mission]
## It brings its own levels, so it says the same in every game; the last part plays the sample's waterworks.

const TOWER := """
############
#....|.....#
#..........#
#.S........#
############
---
,,,,,,,,,,,,
~~~~~_~~~~~~
~~~~~~~~~~~~
~~~~~~~~~~~~
~~~~~~~~~~~~
"""

const TALL := """
#######
#..|..#
#.S...#
#######
---
#######
~~~|,,~
~~~~~~~
~~~~~~~
---
,,,,,,,
~~~_~~~
~~~~~~~
~~~~~~~
"""

const POND := """
################
#..............#
#.S..''''////..#
#....''''////..#
#....''''////..#
#..............#
################
"""

# two pools and a way between them under the floor
const TUNNEL := """
############
###//////###
############
---
############
#..//..//..#
#.S........#
############
"""

var results := []
var level: GridLevel
var player: ForgePlayer


## Walks where it's told, as a bot would.
class Walker:
	extends BotBrain
	var goal := Vector3.INF

	func _choose_goal(_p: ForgePlayer, _f: bool) -> Vector3:
		return goal

	func _pick_target(_p: ForgePlayer) -> void:
		pass


## Holds the keys it's told to.
class Keys_:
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
	var only := str(Game.args.get("only", ""))
	if only == "" or only == "ladders":
		await _ladders()
		await _others_climb()
	if only == "" or only == "water":
		await _water()
		await _others_swim()
	if only == "" or only == "flooded":
		await _flooded()
	if only == "" or only == "mission":
		await _mission()
	for r in results:
		print(("PASS  " if r[1] else "FAIL  ") + str(r[0]))
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("terrain test: %d checks, %d failed" % [results.size(), fails])
	get_tree().quit(1 if fails > 0 else 0)


func check(name: String, ok: bool) -> void:
	results.append([name, ok])


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func until(sec: float, so: Callable) -> bool:
	for i in int(sec * Engine.physics_ticks_per_second):
		if so.call():
			return true
		await get_tree().physics_frame
	return so.call()


func _stage(art: String, meta := {}) -> void:
	if level:
		level.queue_free()
		if is_instance_valid(player):
			player.queue_free()
		await frames(3)
	var d := LevelData.parse(art)
	d.meta = ({"mode": "mission"} as Dictionary).merged(meta, true)
	level = GridLevel.create(d)
	add_child(level)
	await frames(2)
	player = _body(Keys_.new(), level.markers.S[0].pos)
	await frames(20)


func _body(brain: ActorBrain, at: Vector3) -> ForgePlayer:
	var p := ForgePlayer.new()
	p.setup(TestKit.hero(), brain, brain is Keys_)
	p.position = at + Vector3.UP * 0.1
	add_child(p)
	return p


func _keys() -> Keys_:
	return player.brain as Keys_


func _put(cell: Vector3i, up := 0.1) -> void:
	player.global_position = LevelData.cell_center(cell.x, cell.y, cell.z) + Vector3.UP * up
	player.velocity = Vector3.ZERO


func _foe(id: String, at: Vector3, over := {}) -> Enemy:
	var row: Dictionary = {"speed": 4.0, "weapon": "", "melee": true, "damage": 1.0, "moves": [], "hp": 60.0}
	Registry.enemies = Registry.enemies.merged({"test_foe": (Registry.enemies[id] as Dictionary).merged(row, true).merged(over, true)}, true)
	var e := Enemy.create("test_foe")
	e.position = at + Vector3.UP * 0.1
	level.entities.add_child(e)
	return e


# ================================================================== ladders

func _ladders() -> void:
	await _stage(TOWER)
	var l := level.ladders[0] if not level.ladders.is_empty() else null
	check("a | cell is a ladder", l != null and level.ladders.size() == 1)
	check("it hangs on the wall that has floor above it", l.dir == Vector3(0, 0, -1) and l.exits == [Vector3i(5, 0, 1)])
	check("and nothing is wrong with it", l.problem(level.data) == "" and LevelValidator.check(level.data).filter(func(r: Dictionary) -> bool: return r.level == "error").is_empty())
	var bad := level.data.duplicate_data()
	bad.set_ch(5, 1, 1, ",")
	check("a floor over it is found out", LevelValidator.check(bad).any(func(r: Dictionary) -> bool: return r.level == "error" and str(r.text).contains("hole")))
	_put(Vector3i(5, 2, 0))
	player.set_facing(0.0)
	_keys().move = Vector2(0, -1)
	check("walking into it takes hold", await until(2.0, func() -> bool: return player.climb.on != null))
	check("the hands are full", player.hands_busy())
	await frames(20)
	_keys().move = Vector2.ZERO
	var y := player.global_position.y
	await frames(60)
	check("letting go of the key, you hang there", absf(player.global_position.y - y) < 0.05 and player.climb.on != null)
	_keys().move = Vector2(0, -1)
	check("and climb to the top and over it", await until(4.0, func() -> bool: return player.climb.on == null and not player.mantling and player.is_on_floor() and player.global_position.y > 4.4))
	_keys().move = Vector2.ZERO
	await frames(30)
	check("onto the floor there", level.floor_of(player.global_position) == 1 and player.global_position.z < 3.0)
	# back down: walk off the edge, still holding forward
	player.set_facing(PI)
	var hp := player.hp
	_keys().move = Vector2(0, -0.6)
	check("walking off the edge takes hold too", await until(2.0, func() -> bool: return player.climb.on != null))
	await frames(90)
	check("turned to the rungs, and going down", absf(wrapf(player.yaw, -PI, PI)) < 0.2 and player.global_position.y < 4.0)
	check("all the way, without a scratch", await until(4.0, func() -> bool: return player.climb.on == null and player.is_on_floor() and player.global_position.y < 0.2) and player.hp == hp)
	_keys().move = Vector2.ZERO
	player.set_facing(0.0)
	_put(Vector3i(5, 2, 0))
	_keys().move = Vector2(0, -1)
	await until(2.0, func() -> bool: return player.climb.on != null and player.global_position.y > 1.5)
	_keys().move = Vector2.ZERO
	_keys().tapped = ["jump"]
	await frames(4)
	check("jump lets go", player.climb.on == null)
	check("and you land", await until(2.0, func() -> bool: return player.is_on_floor()))
	await _stage(TALL)
	l = level.ladders[0]
	check("| on | is one long ladder", level.ladders.size() == 1 and l.storeys == 2 and is_equal_approx(l.top, 9.0))
	check("with a way off in the middle", l.exits.has(Vector3i(4, 1, 1)) and l.exits[0] == Vector3i(3, 0, 2))
	_put(Vector3i(3, 2, 0))
	player.set_facing(0.0)
	_keys().move = Vector2(0, -1)
	await until(4.0, func() -> bool: return player.climb.on != null and player.global_position.y > 4.4)
	_keys().move = Vector2(1, 0)
	check("sideways steps off there", await until(2.0, func() -> bool: return player.climb.on == null and player.is_on_floor()) and level.floor_of(player.global_position) == 1)
	_keys().move = Vector2.ZERO


func _others_climb() -> void:
	await _stage(TOWER)
	var up := LevelData.cell_center(8, 0, 1)
	check("paths go up ladders", level.find_path(level.markers.S[0].pos, up).size() > 3 and absf(level.find_path(level.markers.S[0].pos, up)[-1].y - 4.5) < 0.1)
	check("but not for those who can't", level.find_path(level.markers.S[0].pos, up, 0).is_empty())
	_put(Vector3i(8, 0, 1))
	var foe := _foe(TestKit.enemy(), LevelData.cell_center(2, 2, 0))
	await frames(5)
	foe.target = player
	foe.last_seen = player.global_position
	foe.state = "chase"
	var climbed := [false]
	check("an enemy comes up after you", await until(9.0, func() -> bool:
		climbed[0] = climbed[0] or foe._ride != null
		foe.last_seen = player.global_position
		foe._calm = 5.0
		return foe.global_position.y > 4.3 and foe.is_on_floor()) and climbed[0])
	foe.queue_free()
	var w := Walker.new()
	var bot := _body(w, LevelData.cell_center(2, 3, 0))
	w.goal = up
	check("so does a companion or a bot", await until(9.0, func() -> bool: return bot.global_position.y > 4.4 and bot.is_on_floor()))
	w.goal = LevelData.cell_center(2, 3, 0)
	var hp := bot.hp
	check("and down again", await until(9.0, func() -> bool: return bot.global_position.y < 0.2 and bot.is_on_floor()) and bot.hp == hp)
	bot.queue_free()
	var npc := ForgeNPC.new()
	npc.position = LevelData.cell_center(3, 3, 0) + Vector3.UP * 0.1
	level.entities.add_child(npc)
	npc.level = level
	npc.following = true
	npc.leader = player
	check("and somebody you lead", await until(12.0, func() -> bool: return npc.global_position.y > 4.3))
	npc.queue_free()


# ================================================================== water

func _water() -> void:
	await _stage(POND)
	var w := level.water
	check("there's water in 12 shallow and 12 deep cells", w.cells.size() == 24 and w.cells.values().filter(func(c: Dictionary) -> bool: return c.deep).size() == 12)
	var last := 0.0
	var worst := 0.0
	var x := 14.0
	while x < 38.9:
		var hit := Combat.ray(get_world_3d().direct_space_state, Vector3(x, 1.0, 10.4), Vector3(x, -4.0, 10.4), [], Layers.WORLD)
		var y: float = hit.position.y if not hit.is_empty() else -99.0
		worst = maxf(worst, absf(y - last))
		last = y
		x += 0.1
	check("the ground slopes down into it without a step", worst < 0.12 and last < -2.2)
	player.set_facing(-PI / 2.0)
	_put(Vector3i(6, 3, 0))
	await frames(30)
	check("shallow water comes to the knees", player.wading.depth > 0.25 and player.wading.depth < 0.6 and not player.swim.active)
	_keys().move = Vector2(0, -1)
	await frames(40)
	check("and slows you down", player.hspeed() < player.walk * 0.92 and player.hspeed() > player.walk * 0.5)
	FireSystem.ignite(player)
	await frames(3)
	check("it puts you out", not FireSystem.is_burning(player))
	check("further out you swim", await until(3.0, func() -> bool: return player.swim.active))
	_put(Vector3i(10, 3, 0), -1.0)
	_keys().move = Vector2.ZERO
	await frames(240)
	check("with your head above it", absf(player.global_position.y - (-0.15 - Wading.FLOAT)) < 0.12 and not player.swim.under)
	check("free to shoot", not player.hands_busy())
	player.pitch = -1.2
	_keys().move = Vector2(0, -1)
	player.set_facing(PI / 2.0)
	player.pitch = -1.2
	check("looking down and swimming dives", await until(2.0, func() -> bool: return player.swim.under))
	await frames(40)
	check("and then the hands are busy", player.hands_busy() and player.swim.breath < player.swim.breath_max)
	_keys().move = Vector2.ZERO
	_keys().held = ["crouch"]
	player.pitch = 0.0
	_put(Vector3i(11, 3, 0), -2.2)
	player.swim.breath = 0.2
	var hp := player.hp
	await until(3.0, func() -> bool: return player.hp < hp)
	check("out of breath, it hurts", player.hp < hp and player.swim.breath <= 0.0)
	_keys().held = ["jump"]
	check("jump brings you up", await until(3.0, func() -> bool: return not player.swim.under))
	_keys().held = []
	await frames(120)
	check("where you catch your breath", player.swim.breath > 3.0)
	player.set_facing(-PI / 2.0)
	_put(Vector3i(12, 3, 0), -1.4)
	_keys().move = Vector2(0, -1)
	check("swimming at the side climbs out", await until(3.0, func() -> bool: return player.is_on_floor() and player.global_position.x > 39.0 and player.global_position.y > -0.1))
	_keys().move = Vector2.ZERO
	hp = player.hp
	_put(Vector3i(11, 3, 0), 2.0)
	player.velocity.y = -30.0
	await until(4.0, func() -> bool: return player.swim.active)
	await frames(30)
	check("a fall into deep water is only wet", player.hp >= hp)
	await _stage(POND, {"water": {"flow": 2.0, "hurts": 20.0}, "rots": {"0:10:3": 2, "0:11:3": 2, "0:9:3": 2, "0:12:3": 2}})
	_put(Vector3i(10, 3, 0), -1.4)
	var z := player.global_position.z
	hp = player.hp
	await frames(120)
	check("a current carries you", player.global_position.z > z + 0.8)
	check("and some water hurts", player.hp < hp)
	check("a shot at it splashes where it hits", absf(level.water.crossing(Vector3(31.5, 2, 10.5), Vector3(31.5, -2, 10.5)).y + 0.15) < 0.01 and level.water.crossing(Vector3(4, 2, 4), Vector3(4, -2, 4)) == Vector3.INF)


func _others_swim() -> void:
	await _stage(POND)
	_put(Vector3i(2, 1, 0))
	var a := LevelData.cell_center(6, 3, 0)
	var b := LevelData.cell_center(13, 3, 0)
	var deep := func(p: Vector3) -> bool: return level.water.is_deep(Vector3i(floori(p.x / 3.0), floori(p.z / 3.0), 0))
	check("paths go round deep water", not Array(level.find_path(a, b)).any(deep) and level.find_path(a, b)[-1].distance_to(b) < 0.1)
	check("and through it for swimmers", Array(level.find_path(a, b, GridLevel.SWIM)).any(deep))
	var foe := _foe(TestKit.enemy(), LevelData.cell_center(10, 3, 0) + Vector3.DOWN * 1.2)
	var id := foe.get_instance_id()
	check("somebody who can't swim drowns", await until(6.0, func() -> bool: return instance_from_id(id) == null or instance_from_id(id).get("state") == "dead"))
	var fish := _foe(TestKit.enemy(), LevelData.cell_center(10, 3, 0) + Vector3.DOWN * 1.2, {"swims": true})
	await frames(40)
	check("somebody who can floats", absf(fish.global_position.y + 0.15 + Wading.FLOAT) < 0.3)
	await frames(3 * Engine.physics_ticks_per_second)                 # it may be out and after the player by now
	check("and is none the worse for it", is_instance_valid(fish) and fish.state != "dead" and fish.hp >= fish.max_hp)
	fish.queue_free()
	var edge := _foe(TestKit.enemy(), LevelData.cell_center(13, 3, 0) + Vector3.LEFT * 0.9)
	await frames(10)
	edge.velocity = Vector3(-3, 0, 0)
	edge._keep_out()
	check("nobody steps in by accident", edge.velocity.x == 0.0)
	edge.queue_free()
	var w := Walker.new()
	var bot := _body(w, LevelData.cell_center(7, 3, 0))
	w.goal = b
	check("a companion swims across and climbs out", await until(9.0, func() -> bool: return bot.global_position.x > 38.5 and bot.is_on_floor() and bot.global_position.y > -0.1))
	bot.queue_free()


# ================================================================== under the floor

func _flooded() -> void:
	await _stage(TUNNEL)
	var w := level.water
	var mid := LevelData.cell_center(5, 1, 0) + Vector3.UP
	check("deep water under deep water has one surface", w.cells[Vector3i(3, 1, 0)].full and w.cells[Vector3i(3, 1, 1)].open and is_equal_approx(w.at(mid).surface, 4.35))
	check("and fills what's joined to it", w.cells[Vector3i(5, 1, 0)].full and w.at(mid + Vector3.UP * 2.0).full)
	var errors := LevelValidator.check(level.data).filter(func(r: Dictionary) -> bool: return str(r.text).contains("water"))
	check("nothing is wrong with that", errors.is_empty())
	var a := LevelData.cell_center(3, 1, 1)
	var b := LevelData.cell_center(8, 1, 1)
	var path := Array(level.graph_for(GridLevel.SWIM).get_point_path(level.pid(3, 1, 0), level.pid(8, 1, 0)))
	check("swimmers' paths go through it", path.size() == 6 and path.all(func(p: Vector3) -> bool: return p.y < 3.0))
	player.global_position = a + Vector3.DOWN * 1.5
	player.set_facing(-PI / 2.0)
	_keys().held = ["crouch"]
	await until(3.0, func() -> bool: return player.global_position.y < 1.0)
	_keys().held = []
	_keys().move = Vector2(0, -1)
	check("you can swim it", await until(6.0, func() -> bool: return player.global_position.x > b.x - 1.0) and player.swim.under)
	_keys().move = Vector2.ZERO
	_keys().held = ["jump"]
	check("and come up on the other side", await until(5.0, func() -> bool: return not player.swim.under))
	_keys().held = []
	await get_tree().create_timer(0.8).timeout
	check("the water there holds you at its surface", absf(player.global_position.y - (4.35 - Wading.FLOAT)) < 0.25 and not player.swim.under)
	_keys().move = Vector2(0, -1)
	check("and lets you climb out", await until(3.0, func() -> bool: return player.is_on_floor() and player.global_position.y > 4.4))
	_keys().move = Vector2.ZERO


# ================================================================== a mission with all of it

const WORKS := "res://game/levels/waterworks.txt"


## The sample's pump station from the culvert on: only somebody who can dive gets into the hall, so the walks of
## longlevel_test can't. Somebody's along, the hall locks, its keeper changes phase, and the way out opens.
func _mission() -> void:
	if TestKit.lacks("the waterworks", {"levels": [WORKS]}):
		return
	if level:
		level.queue_free()
		player.queue_free()
		await frames(3)
	var real := [Campaign.save_path, Progress.save_path, Hints.save_path]
	Campaign.save_path = "user://campaign_test.dat"
	Progress.save_path = "user://progress_test.dat"
	Hints.save_path = "user://hints_test.dat"
	Game.params = {"level": WORKS, "runner": TestKit.hero()}
	var scene: Node = (load("res://game/scenes/mission.tscn") as PackedScene).instantiate()
	add_child(scene)
	await frames(6)
	player = get_tree().get_first_node_in_group("player")
	level = player.level
	var on := MissionDirector.current
	var hit := func(who: Node, n: float) -> void: who.take_damage({"amount": n, "kind": "bullets", "attacker": player, "source": player, "point": who.global_position, "dir": Vector3.FORWARD})
	_take_over()
	player.max_hp = 1e6
	player.hp = 1e6
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		if not e.boss:
			e.queue_free()
	check("somebody comes along", Party.current != null and Party.current.members.size() == 1)
	var friend: Companion = Party.current.members[0]
	for pump in get_tree().get_nodes_in_group("destroy_target"):
		hit.call(pump, 9999.0)
	check("with the pumps down it wants you in the hall", await until(2.0, func() -> bool: return on.stage == 1))
	player.global_position = LevelData.cell_center(28, 21, 1) + Vector3.DOWN * 1.5
	player.set_facing(-PI / 2.0)
	_keys().held = ["crouch"]
	await until(3.0, func() -> bool: return player.global_position.y < 1.6)
	_keys().held = []
	_keys().move = Vector2(0, -1)
	check("there's a way in under the wall", await until(8.0, func() -> bool: return player.global_position.x > 32.6 * LevelData.CELL) and player.swim.breath > player.swim.breath_max * 0.4)
	_keys().held = ["jump"]
	await until(4.0, func() -> bool: return not player.swim.under)
	_keys().held = []
	check("you climb out in the pump hall", await until(4.0, func() -> bool: return player.is_on_floor() and player.global_position.x > 34.2 * LevelData.CELL and on.stage == 2))
	_keys().move = Vector2.ZERO
	check("the doors lock behind you", await until(1.0, func() -> bool: return level.areas.sealed("hall")))
	check("whoever came along turns up", await until(10.0, func() -> bool: return friend.global_position.distance_to(player.global_position) < 14.0 and friend.global_position.y > 2.5))
	var keeper: Enemy = get_tree().get_nodes_in_group("enemy").filter(func(e: Enemy) -> bool: return e.tag == "keeper")[0]
	hit.call(keeper, keeper.max_hp * 0.7)
	check("the keeper has a second phase", await until(3.0, func() -> bool: return keeper.phase == 2))
	for i in 60:
		for e in get_tree().get_nodes_in_group("enemy"):
			hit.call(e, 9999.0)
		await frames(12)
		if on.stage == 3 and not level.areas.sealed("hall"):
			break
	check("without it the way out is open", on.stage == 3 and not level.areas.sealed("hall"))
	player.global_position = LevelData.cell_center(32, 1, 0) + Vector3.UP * 0.1
	check("and that was the mission", await until(4.0, func() -> bool: return on.finished))
	scene.queue_free()
	player = null
	level = null
	for path: String in [Campaign.save_path, Progress.save_path, Hints.save_path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Campaign.save_path = real[0]
	Progress.save_path = real[1]
	Hints.save_path = real[2]


## The player of a real mission listens to the test from here on.
func _take_over() -> void:
	player.brain.queue_free()
	player.brain = Keys_.new()
	player.brain.body = player
	player.add_child(player.brain)
