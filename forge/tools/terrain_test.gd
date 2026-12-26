extends Node3D
## Scripted checks for ladders and water (BERT-FORGE §4.11, §10.9): climbing up, down and off, wading, swimming,
## diving, breath, currents, who drowns, and that everybody finds their way over both. And for elevators (§10.10):
## doors, calls, floors, locks, who rides along, and that nobody is left behind in the shaft.
##   godot --path . res://forge/tools/terrain_test.tscn [-- --only=ladders,elevators,riders,tower,water,flooded,mission]
## It brings its own levels, so it says the same in every game; "tower" and "mission" play the sample's high_rise
## and waterworks.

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

# an elevator in a wall with its door to the south, and one that stands free upstairs
const BLOCK := """
#########
####E####
#.......#
#.S...!.#
#.......#
#########
---
#########
####E####
#.......#
#.......#
#.......#
#########
---
,,,,,,,,,
,,,,E,,,,
,,,,,,,,,
,,,,,,,,,
,,,,,,,,,
,,,,,,,,,
"""

const HALL := """
##########
#........#
#S......E#
#........#
##########
---
##########
#........#
#.......E#
#........#
##########
"""
const PASSAGE := """
#########
#.S.E...#
#########
---
#########
#...E...#
#########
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
	var only := str(Game.args.get("only", "")).split(",", false)
	var does := func(part: String) -> bool: return only.is_empty() or only.has(part)
	if does.call("ladders"):
		await _ladders()
		await _others_climb()
	if does.call("elevators"):
		_elevator_rules()
		await _elevators()
	if does.call("riders"):
		await _others_ride()
		await _squad_rides()
	if does.call("tower"):
		await _tower()
	if does.call("water"):
		await _water()
		await _others_swim()
	if does.call("flooded"):
		await _flooded()
	if does.call("mission"):
		await _mission()
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("terrain test: %d checks, %d failed" % [results.size(), fails])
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


# ================================================================== elevators

func _elevator_rules() -> void:
	var d := LevelData.parse(BLOCK)
	check("an elevator opens to the side with floor", d.elevator_doors(4, 1, 0) == [Vector2i(0, 1)])
	check("standing free it has one door, on the side it has elsewhere", d.elevator_doors(4, 1, 2) == [Vector2i(0, 1)])
	check("nobody walks through its walls", d.elevator_lets(Vector3i(4, 2, 2), Vector3i(4, 1, 2)) and not d.elevator_lets(Vector3i(3, 1, 2), Vector3i(4, 1, 2)))
	check("in a corner of a hall it faces the hall, not the wall", LevelData.parse(HALL).elevator_doors(8, 2, 0) == [Vector2i(-1, 0)])
	check("between two rooms it opens to both", LevelData.parse(PASSAGE).elevator_doors(4, 1, 0).size() == 2)
	d.set_opts(4, 1, 2, {"doors": "nw"})
	check("or to the sides you say", d.elevator_doors(4, 1, 2) == [Vector2i(0, -1), Vector2i(-1, 0)])
	d.set_opts(4, 1, 1, {"stop": false})
	check("a storey can be passed by", d.elevator_stops(4, 1, 0) == [0, 2] and d.elevator_doors(4, 1, 1).is_empty())
	d.meta["basements"] = 1
	d.meta["storey_names"] = ["Boilers", "Lobby"]
	check("storeys have numbers and names", [d.storey_label(0), d.storey_label(1), d.storey_title(1), d.storey_title(2)] == ["B1", "1", "1  Lobby", "2"])
	d.remove_storey(0)
	check("which move along when one is taken out", d.storey_label(0) == "1" and d.storey_name(0) == "Lobby")
	d = LevelData.parse(BLOCK)
	d.set_opts(4, 1, 1, {"lock": "red"})
	var said := LevelValidator.check(d).filter(func(r: Dictionary) -> bool: return str(r.text).contains("red") or str(r.text).contains("levator"))
	check("a red card for a red floor is all right", said.is_empty())
	d.set_opts(4, 1, 2, {"doors": "e", "stop": true})
	d.set_ch(5, 1, 2, "#")
	check("a door into a wall isn't", LevelValidator.check(d).any(func(r: Dictionary) -> bool: return str(r.text).contains("levator door")))


## The button in the car, or the one outside at a stop.
func _press(el: Elevator, stop := -1) -> Elevator.ElevatorButton:
	for b in get_tree().get_nodes_in_group("interactable"):
		if b is Elevator.ElevatorButton and b.elevator == el and b.stop_index == stop:
			return b
	return null


func _shut(el: Elevator, i: int) -> bool:
	return el.landings[i]._doors.all(func(l: Elevator.Leaves) -> bool: return not l.shape.disabled)


func _elevators() -> void:
	await _stage(BLOCK, {"opts": {"2:4:1": {"lock": "red"}}, "storey_names": ["Lobby", "Offices", "Roof"]})
	var el: Elevator = level.elevators[Vector2i(4, 1)]
	check("a column of E is one elevator with a car", level.elevators.size() == 1 and el.stops == [0, 1, 2] and el.car != null and el.landings.size() == 3)
	await frames(30)
	check("its doors are shut while nobody is about", _shut(el, 0) and _shut(el, 1) and _shut(el, 2))
	_put(Vector3i(4, 2, 0))
	player.set_facing(0.0)
	check("and open for you", await until(2.0, func() -> bool: return not _shut(el, 0)) and _shut(el, 1))
	check("from outside there's nothing to call", _press(el, 0).interact_prompt(player) == "" and _press(el).interact_prompt(player) == "")
	_keys().move = Vector2(0, -1)
	check("you walk in, up to the back wall", await until(2.0, func() -> bool: return el.holds(player) and player.global_position.z < 1.35 * LevelData.CELL))
	await frames(30)
	_keys().move = Vector2.ZERO
	check("and no further", el.holds(player) and player.is_on_floor())
	check("three floors: you pick one", _press(el).interact_prompt(player) == "Pick a floor")
	_press(el).interact(player)
	await get_tree().process_frame
	var panel: ElevatorPanel = get_tree().get_first_node_in_group("modal") if get_tree().has_group("modal") else null
	if panel == null:
		for n in ModalPanel.scene_root().get_children():
			if n is ElevatorPanel:
				panel = n
	var rows: Array = panel.body.find_children("*", "Button", true, false) if panel else []
	check("the panel has them all, the top one first", rows.size() == 4 and str(rows[0].text).contains("Roof") and str(rows[2].text).contains("Lobby"))
	check("you're here, and one wants a card", rows.size() == 4 and rows[2].disabled and str(rows[0].text).contains("red"))
	if panel:
		panel._pick(2)
	await frames(10)
	check("without the card it stays", not el.moving and el.at == 0)
	var story := []
	var heard := func(id: String, data: Dictionary) -> void:
		if id == "elevator":
			story.append(data.get("storey"))
	Story.event_fired.connect(heard)
	check("the others are free", el.ask(1, player) and el.moving)
	check("it shuts the doors before it goes", await until(2.0, func() -> bool: return el._y > 0.05) and _shut(el, 0) and el.car.sides.all(func(n: Vector3) -> bool: return not el.car._doors[n].shape.disabled))
	check("nothing to press on the way", _press(el).interact_prompt(player) == "")
	check("and takes you up", await until(6.0, func() -> bool: return not el.moving and el.at == 1) and el.holds(player))
	check("the story hears where you are", story == ["2"])
	Story.event_fired.disconnect(heard)
	check("the doors there open", await until(2.0, func() -> bool: return not _shut(el, 1)) and _shut(el, 0))
	player.set_facing(PI)
	_keys().move = Vector2(0, -1)
	check("and you walk out", await until(3.0, func() -> bool: return player.global_position.z > 2.6 * LevelData.CELL) and level.floor_of(player.global_position) == 1)
	_keys().move = Vector2.ZERO
	# --- calling it
	el.go_to(0)
	await until(8.0, func() -> bool: return not el.moving and el.at == 0)
	_put(Vector3i(4, 2, 1))
	player.set_facing(0.0)
	_keys().move = Vector2(0, -1)
	await frames(90)
	_keys().move = Vector2.ZERO
	check("the shaft is shut while the car is away", player.global_position.z > 1.9 * LevelData.CELL and level.floor_of(player.global_position) == 1)
	check("the button outside calls it", _press(el, 1).interact_prompt(player) != "")
	_press(el, 1).interact(player)
	el.go_to(0)
	check("it comes", await until(6.0, func() -> bool: return not el.moving and el.at == 1))
	player.keys["red"] = true
	el.go_to(2)
	await until(8.0, func() -> bool: return not el.moving and el.at == 2)
	el.go_to(0)
	el.go_to(1)
	check("a call while it's busy waits its turn", await until(8.0, func() -> bool: return not el.moving and el.at == 0) and await until(12.0, func() -> bool: return not el.moving and el.at == 1))
	# --- the red floor
	player.global_position = el.global_position + Vector3.UP * (el._y + 0.1)
	await frames(10)
	check("with the card it goes to the red floor", el.ask(2, player) and el.locks.is_empty())
	check("and stays open for everyone", level.find_path(LevelData.cell_center(2, 3, 0), LevelData.cell_center(2, 3, 2), GridLevel.RIDE).size() > 4)
	# --- somebody in the doorway
	await until(8.0, func() -> bool: return not el.moving and el.at == 2)
	var saved := el.save_state()
	await until(3.0, func() -> bool: return el._open >= 1.0)
	player.global_position = el.global_position + Vector3(0, el._y + 0.1, 1.35)
	await frames(20)
	el.go_to(1)
	await frames(120)
	check("it waits for somebody in the doorway", el.moving and el._y > el.stop_y(2) - 0.01)
	check("but not for ever, and nobody is hurt", await until(8.0, func() -> bool: return not el.moving and el.at == 1) and el.holds(player) and player.is_alive())
	el.load_state(saved)
	await frames(3)
	check("a checkpoint knows where it was", el.at == 2 and is_equal_approx(el.car.position.y, el.stop_y(2)))
	# --- the old kind
	await _stage(BLOCK, {"elevators": "platform"})
	el = level.elevators[Vector2i(4, 1)]
	check("it can still be a bare platform", el.car == null and el.landings.is_empty())
	_put(Vector3i(4, 1, 0), 0.2)
	await frames(20)
	el.ask(1, player)
	check("which goes too", await until(4.0, func() -> bool: return not el.moving and el.at == 1) and level.floor_of(player.global_position) == 1)


func _others_ride() -> void:
	await _stage(BLOCK)
	var el: Elevator = level.elevators[Vector2i(4, 1)]
	var upstairs := LevelData.cell_center(2, 4, 1)
	check("enemies don't use it by themselves", level.find_path(level.markers.S[0].pos, upstairs).is_empty())
	check("companions, escorts and bots do", level.find_path(level.markers.S[0].pos, upstairs, GridLevel.RIDE).size() > 3)
	var npc := ForgeNPC.new()
	npc.position = LevelData.cell_center(2, 4, 0) + Vector3.UP * 0.1
	level.entities.add_child(npc)
	npc.level = level
	npc.following = true
	npc.leader = player
	var pal: Companion = null
	if not Registry.companions.is_empty():
		pal = Companion.create(Registry.companions.keys()[0])
		pal.leader = player
		pal.position = LevelData.cell_center(6, 4, 0) + Vector3.UP * 0.1
		level.entities.add_child(pal)
	await frames(30)
	player.global_position = el.global_position + Vector3.UP * 0.1
	await frames(90)
	el.ask(1, player)
	check("it waits for those who follow you", await until(7.0, func() -> bool: return not el.moving and el.at == 1) and el.holds(npc) and (pal == null or el.holds(pal)))
	player.global_position = LevelData.cell_center(2, 4, 1) + Vector3.UP * 0.1
	check("and they walk out after you", await until(8.0, func() -> bool:
		return npc.global_position.distance_to(player.global_position) < 4.5 and (pal == null or pal.global_position.distance_to(player.global_position) < 6.0)))
	# left behind: they call it themselves
	player.global_position = LevelData.cell_center(2, 4, 0) + Vector3.UP * 0.1
	var rode := [false]
	check("left upstairs, they come down on their own", await until(25.0, func() -> bool:
		rode[0] = rode[0] or el.moving and el.holds(npc)
		return npc.global_position.y < 0.5 and npc.global_position.distance_to(player.global_position) < 4.5) and rode[0])
	npc.queue_free()
	if pal:
		pal.queue_free()
	await frames(3)
	var w := Walker.new()
	var bot := _body(w, LevelData.cell_center(2, 3, 0))
	w.goal = LevelData.cell_center(6, 4, 2)
	check("a bot goes all the way to the top", await until(25.0, func() -> bool: return bot.global_position.y > 8.9 and bot.global_position.distance_to(w.goal) < 3.0))
	bot.queue_free()


func _squad_rides() -> void:
	await _stage(BLOCK, {"ai_elevators": true})
	var el: Elevator = level.elevators[Vector2i(4, 1)]
	_put(Vector3i(6, 4, 1))
	var foes := []
	for i in 3:
		foes.append(_foe(TestKit.enemy(), LevelData.cell_center(2 + i * 2, 3, 0)))
	await frames(5)
	check("enemies ride up after you, all of them", await until(40.0, func() -> bool:
		for f: Enemy in foes:
			if f.global_position.y < 4.0:
				f.target = player
				f.last_seen = player.global_position
				f.state = "chase"
				f._calm = 5.0
		player.hp = player.max_hp
		return foes.all(func(f: Enemy) -> bool: return f.global_position.y > 4.3 and not el.holds(f))))
	for f: Enemy in foes:
		f.queue_free()
	# --- through it, from room to room
	await _stage(PASSAGE)
	el = level.elevators[Vector2i(4, 1)]
	el.put_at(1)
	var w := Walker.new()
	var bot := _body(w, LevelData.cell_center(2, 1, 0))
	w.goal = LevelData.cell_center(7, 1, 0)
	check("with two doors it's a way through", await until(15.0, func() -> bool: return bot.global_position.x > 6.0 * LevelData.CELL))
	check("not for those who can't call it", level.find_path(LevelData.cell_center(2, 1, 0), LevelData.cell_center(7, 1, 0)).is_empty())
	bot.queue_free()


## The sample's high rise: down for the card, up to the floor it opens, and out with everybody.
func _tower() -> void:
	const RISE := "res://game/levels/high_rise.txt"
	if TestKit.lacks("the high rise", {"levels": [RISE]}):
		return
	var on := await _play(RISE)
	var el: Elevator = level.elevators[Vector2i(11, 8)]
	var aboard := func(who: Node3D) -> void: who.global_position = el.global_position + Vector3(0, el._y + 0.1, 0.3)
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		e.queue_free()
	var friend: Companion = Party.current.members[0]
	check("it stands at the street, not in the basement", level.floor_of(player.global_position) == 1 and level.data.storey_title(0) == "B1  Boiler room")
	el.put_at(1)
	aboard.call(player)
	friend.global_position = LevelData.cell_center(11, 10, 1) + Vector3.UP * 0.1
	await frames(60)
	check("the top floor is locked", not el.ask(3, player) and el.ask(0, player))
	check("down in the boiler room, together", await until(10.0, func() -> bool: return on.stage == 1) and el.at == 0 and el.holds(friend))
	player.global_position = LevelData.cell_center(4, 4, 0) + Vector3.UP * 0.1
	check("there's the card", await until(2.0, func() -> bool: return player.keys.get("red", false) == true))
	aboard.call(player)
	await frames(60)
	check("which opens the top floor", el.ask(3, player) and await until(2.0, func() -> bool: return on.stage == 2))
	check("all the way up", await until(20.0, func() -> bool: return not el.moving and el.at == 3) and el.holds(player))
	var term: Terminal = get_tree().get_first_node_in_group("terminal")
	player.global_position = LevelData.cell_center(11, 3, 3) + Vector3.UP * 0.1
	await frames(20)
	term.interact(player)
	check("the guards come up after you", await until(40.0, func() -> bool:
		player.hp = player.max_hp
		term.hp = term.max_hp
		return get_tree().get_nodes_in_group("enemy").any(func(e: Enemy) -> bool: return e.global_position.y > 13.0)))
	term.duration = 0.5
	check("with the books copied", await until(6.0, func() -> bool: return on.stage == 3))
	for i in 12:
		await frames(20)
		for e: Enemy in get_tree().get_nodes_in_group("enemy"):
			e.take_damage({"amount": 9999.0, "kind": "bullets", "attacker": player, "source": player, "point": e.global_position, "dir": Vector3.FORWARD})
	var keeper: ForgeNPC = get_tree().get_first_node_in_group("escort")
	player.global_position = keeper.global_position + Vector3(0, 0.1, 2.0)
	await frames(10)
	keeper.interact(player)
	el.put_at(3)
	await frames(30)
	aboard.call(player)
	aboard.call(keeper)
	keeper.global_position += Vector3(0.6, 0, 4.0)
	await frames(60)
	el.ask(1, player)
	check("the bookkeeper rides down with you", await until(20.0, func() -> bool: return not el.moving and el.at == 1) and el.holds(keeper) and el.holds(player))
	player.global_position = LevelData.cell_center(17, 22, 1) + Vector3.UP * 0.1
	check("and out to the street: that was the mission", await until(35.0, func() -> bool: return on.finished))
	await _played()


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
	var on := await _play(WORKS)
	var hit := func(who: Node, n: float) -> void: who.take_damage({"amount": n, "kind": "bullets", "attacker": player, "source": player, "point": who.global_position, "dir": Vector3.FORWARD})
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
	await _played()


var _scene: Node
var _saves := []


## Starts a real mission, with a player who can't die and listens to the test, and saves of its own.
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
	_take_over()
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


## The player of a real mission listens to the test from here on.
func _take_over() -> void:
	player.brain.queue_free()
	player.brain = Keys_.new()
	player.brain.body = player
	player.add_child(player.brain)
