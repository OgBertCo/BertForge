extends Node3D
## Scripted checks for switches (BERT-FORGE §10.11), and for platforms, pits and falls (§10.12): what a wire works, who
## can throw what, where platforms go and who rides them, and that a fall puts you back where you jumped.
##   godot --path . res://forge/tools/platform_test.tscn [-- --only=wires,switches,platforms,routes,lifts,reach,crumbling,falls,jumps,others,mission]
## It brings its own levels, so it says the same in every game; only "mission" is the sample's. In them ¤ stands for a platform's cell (").

const ROOM := """
#############
#...........#
#.S...).....#
#...........#
#####D#######
#...........#
#...........#
#############
"""

const PITS := """
################
#......`````...#
#......`````...#
#.S....¤````...#
#......`````...#
#......`````...#
################
"""

const LIFT := """
#########
#.......#
#.S.¤...#
#.......#
#########
---
#########
#..___..#
#..___..#
#..___..#
#########
"""

# a gap of one cell, of two, of three
const GAPS := """
##################
#.....`..``...```#
#.S...`..``...```#
#.....`..``...```#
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
	for part: Array in [["wires", _wires], ["switches", _switches], ["platforms", _platforms], ["routes", _routes], ["lifts", _lifts], ["reach", _reach], ["crumbling", _crumbling], ["falls", _falls], ["jumps", _jumps], ["others", _others], ["mission", _mission]]:
		if only.is_empty() or only.has(part[0]):
			await (part[1] as Callable).call()
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("platform test: %d checks, %d failed" % [results.size(), fails])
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


## `cells`: {"x,y" or "x,y,storey": options}
func _stage(art: String, cells := {}, meta := {}) -> void:
	if level:
		level.queue_free()
		if is_instance_valid(player):
			player.queue_free()
		await frames(3)
	level = GridLevel.create(_drawn(art, cells, meta))
	add_child(level)
	await frames(2)
	player = _body(Hands.new(), level.markers.S[0].pos)
	await frames(20)


func _drawn(art: String, cells: Dictionary, meta := {}) -> LevelData:
	var d := LevelData.parse(art.replace("¤", "\""))
	d.meta = ({"mode": "mission"} as Dictionary).merged(meta, true)
	for k: String in cells:
		var at := k.split(",")
		var row: Dictionary = (cells[k] as Dictionary).duplicate(true)
		if row.has("rot"):
			d.set_rot(int(at[0]), int(at[1]), int(at[2]) if at.size() > 2 else 0, int(row.rot))
			row.erase("rot")
		if row.has("ch"):
			d.set_ch(int(at[0]), int(at[1]), int(at[2]) if at.size() > 2 else 0, row.ch)
			row.erase("ch")
		d.set_opts(int(at[0]), int(at[1]), int(at[2]) if at.size() > 2 else 0, row)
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


func _deck(x: int, y: int, f := 0) -> MovingPlatform:
	return _at(x, y, f) as MovingPlatform


func _off(p: Vector3, x: int, y: int, f := 0) -> float:
	var c := LevelData.cell_center(x, y, f)
	return Vector2(p.x - c.x, p.z - c.z).length()


# ================================================================== wires

func _wires() -> void:
	await _stage(ROOM, {"6,2": {"wire": "gate"}, "5,4": {"on": "gate", "door": "gate"}, "3,5": {"ch": "l", "on": "!gate"},
		"8,5": {"ch": ":", "hazard": "spike_trap", "on": "tick"}, "9,5": {"ch": "J", "on": ["gate", "both"]}, "10,5": {"ch": "J", "on": ["gate", "both"], "any": true},
		"2,6": {"ch": "%", "on": "gate", "wire": "done"}, "4,6": {"ch": "L", "wire": "found"}, "6,6": {"ch": ";", "wire": "been"}, "8,6": {"ch": "X", "on": "done"}},
		{"clocks": {"tick": [0.5, 0.5]}})
	var w := level.wires
	var door := _at(5, 4) as Door
	var lamp := _at(3, 5).find_children("*", "Light3D", true, false)[0] as Light3D
	check("a door on a wire starts shut to everybody", door.worked == "off" and door.shut_off() and not door.is_open)
	check("and paths don't go through it", not level.reachable(LevelData.cell_center(3, 2, 0), LevelData.cell_center(3, 6, 0)))
	check("\"!\" is the other way round", lamp.visible)
	var told := []
	w.changed.connect(func(name: String, on: bool) -> void: if name != "tick": told.append([name, on]))
	w.turn("gate", true)
	await frames(5)
	check("on: the door opens, the light goes out", door.is_open and not lamp.visible and told == [["gate", true]])
	check("and there's a way through", level.reachable(LevelData.cell_center(3, 2, 0), LevelData.cell_center(3, 6, 0)))
	await frames(700)
	check("it stays open with nobody near", door.is_open)
	check("a list wants all of them", (_at(9, 5) as JumpPad)._off and not (_at(10, 5) as JumpPad)._off)
	w.turn("both", true)
	check("and gets them", not (_at(9, 5) as JumpPad)._off)
	var spikes := _at(8, 5) as Trap
	var up := [0, 0]
	for i in 240:
		up[int(spikes._up)] += 1
		await get_tree().physics_frame
	check("a clock turns itself on and off (%d, %d)" % up, up[0] > 90 and up[1] > 90)
	check("a clock is no switch to remember", not w.save_state().has("tick"))
	w.turn("gate", false)
	check("off: it's shut again", door.shut_off() and lamp.visible)
	var term := _at(2, 6) as Terminal
	term.interact(player)
	check("a terminal without power does nothing", term.state == "idle" and term.interact_prompt(player).contains("power"))
	w.turn("gate", true)
	check("an exit can be shut too", not (_at(8, 6) as TriggerZone).visible)
	term.interact(player)
	check("with it, it turns on a wire of its own", w.is_on("done") and (_at(8, 6) as TriggerZone).visible)
	_put(Vector3i(4, 6, 0))
	await frames(10)
	check("so does a find", w.is_on("found"))
	_put(Vector3i(6, 6, 0))
	await frames(10)
	check("and a trigger", w.is_on("been"))
	w.turn("blink", true, true)
	check("a checkpoint keeps what's on for good", w.save_state().has("gate") and not w.save_state().has("blink"))
	Life.do_action("wire:!gate")
	check("a dialogue or a scene can turn it", not w.is_on("gate"))
	var kept := w.save_state()
	kept["gate"] = true
	await _stage(ROOM, {"6,2": {"wire": "gate"}, "5,4": {"on": "gate"}})
	level.wires.load_state(kept)
	await frames(10)
	check("and going back to it, the door is open", (_at(5, 4) as Door).is_open and (_at(6, 2) as Switch).is_on())


# ================================================================== switches

func _switches() -> void:
	await _stage(ROOM, {"6,2": {"wire": "a"}, "8,1": {"ch": ")", "switch": "button", "wire": "b", "time": 1.0, "rot": 2}, "9,2": {"ch": ")", "switch": "plate", "wire": "c"},
		"10,1": {"ch": ")", "switch": "target", "wire": "d", "rot": 2}, "2,1": {"ch": ")", "wire": "e", "lock": "red"}, "3,3": {"ch": ")", "wire": "a", "once": true},
		"11,2": {"ch": ")", "switch": "plate", "wire": "c"}})
	var w := level.wires
	var lever := _at(6, 2) as Switch
	check("a lever in the open stands on a post", not lever.on_wall and lever.is_in_group("interactable"))
	check("one with a wall at its back hangs on it", (_at(8, 1) as Switch).on_wall)
	_put(Vector3i(6, 1, 0))
	player.global_position.z += 1.4
	player.set_facing(PI)
	await frames(25)
	check("you're told what it does", player.focus == lever and player.focus_prompt.contains("lever"))
	lever.interact(player)
	check("E throws it", w.is_on("a"))
	await frames(60)
	check("another one on the same wire moves with it", (_at(3, 3) as Switch)._amount == 1.0 and lever._amount == 1.0)
	(_at(3, 3) as Switch).interact(player)
	check("\"once\" can't be thrown back", w.is_on("a"))
	lever.interact(player)
	check("others can", not w.is_on("a"))
	var red := _at(2, 1) as Switch
	red.interact(player)
	check("one with a lock wants the keycard", not w.is_on("e") and red.interact_prompt(player).contains("red"))
	player.keys["red"] = true
	await frames(50)
	red.interact(player)
	check("and takes it", w.is_on("e"))
	var button := _at(8, 1) as Switch
	button.interact(player)
	check("a button is on", w.is_on("b"))
	await frames(90)
	check("for as long as it says", w.is_on("b") and await until(1.0, func() -> bool: return not w.is_on("b")))
	_put(Vector3i(9, 2, 0))
	check("a plate is on while you stand on it", await until(0.5, func() -> bool: return w.is_on("c")))
	var foe := Enemy.create(TestKit.enemy())
	foe.position = LevelData.cell_center(11, 2, 0) + Vector3.UP * 0.1
	level.entities.add_child(foe)
	foe.frozen = true
	await frames(30)
	_put(Vector3i(3, 2, 0))
	await frames(30)
	check("and while anybody does, on this one or its twin", w.is_on("c"))
	foe.queue_free()
	check("then not any more", await until(0.5, func() -> bool: return not w.is_on("c")))
	var target := _at(10, 1) as Switch
	target.take_damage({"amount": 5.0, "source": null, "point": target.global_position})
	check("a target wants to be shot by somebody", not w.is_on("d"))
	_put(Vector3i(10, 3, 0))
	player.set_facing(0.0)
	var from := player.head.global_position
	var hit := Combat.ray(get_world_3d().direct_space_state, from, from + from.direction_to(target.global_position + Vector3(0, target.high, -1.35)) * 20.0, [player])
	check("it's there to be hit", not hit.is_empty() and hit.collider == target)
	Combat.apply(target, {"amount": 5.0, "source": player, "point": hit.position, "dir": Vector3.FORWARD, "kind": "bullet"})
	check("and turns when it is", w.is_on("d"))
	await _stage(ROOM, {"6,2": {"wire": "a"}, "5,4": {"on": "a", "door": "gate"}})
	var gate := _at(5, 4) as Door
	from = LevelData.cell_center(5, 3, 0) + Vector3.UP
	check("bars stop people", not Combat.ray(get_world_3d().direct_space_state, from, from + Vector3(0, 0, 6), [player], Layers.MOVE_MASK).is_empty())
	check("but not bullets", Combat.ray(get_world_3d().direct_space_state, from, from + Vector3(0, 0, 6), [player]).is_empty())
	level.wires.turn("a", true)
	check("and lift", await until(3.0, func() -> bool: return gate._hinge.position.y > 2.7))


# ================================================================== platforms

func _platforms() -> void:
	await _stage(PITS, {"7,3": {"stops": [[4, 0]], "speed": 3.0, "wait": 1.0}})
	var p := _deck(7, 3)
	check("a pit has no floor, and a platform's cell beside one neither", level.data.is_pit(8, 3, 0) and level.data.is_pit(7, 3, 0) and not level.walkable(7, 3, 0))
	check("but a roof like the room it's in", level.data.roofed(9, 3, 0) and level.data.roofed(7, 3, 0))
	_put(Vector3i(7, 3, 0))
	var ride := await until(6.0, func() -> bool: return p.at == 1 and p.to == 1)
	check("a platform goes to its stop and takes you along (%.2f m off)" % _off(player.global_position, 11, 3), ride and _off(player.global_position, 11, 3) < 0.3 and player.is_on_floor())
	check("and back", await until(6.0, func() -> bool: return p.at == 0 and p.to == 0) and _off(player.global_position, 7, 3) < 0.4)
	# jumping straight up while it's under way
	await until(3.0, func() -> bool: return p._v > 2.9)
	_hands().tapped = ["jump"]
	await frames(6)
	check("in the air above it", not player.is_on_floor())
	await until(2.0, func() -> bool: return player.is_on_floor())
	var place := player.global_position - p.place()
	check("a jump straight up lands where it left (%.2f m off)" % Vector2(place.x, place.z).length(), p.holds(player) and Vector2(place.x, place.z).length() < 0.6)


func _routes() -> void:
	await _stage(PITS, {"7,3": {"stops": [[2, 0], [4, 0]], "travel": "switch", "on": "go", "speed": 5.0, "wait": 0.2}})
	var p := _deck(7, 3)
	await frames(240)
	check("\"switch\": at home while its wire is off", p.at == 0 and p.to == 0)
	level.wires.turn("go", true)
	check("at the end of its way while it's on", await until(8.0, func() -> bool: return p.at == 2 and p.to == 2))
	await frames(120)
	check("where it stays", p.at == 2 and p.to == 2)
	level.wires.turn("go", false)
	check("and home again", await until(8.0, func() -> bool: return p.at == 0 and p.to == 0))

	await _stage(PITS, {"7,3": {"stops": [[4, 0]], "travel": "step", "speed": 5.0}})
	p = _deck(7, 3)
	await frames(200)
	check("\"step\": it waits for you", p.at == 0 and p.to == 0)
	_put(Vector3i(7, 3, 0))
	check("goes when you step on", await until(6.0, func() -> bool: return p.at == 1 and p.to == 1))
	await frames(240)
	check("and not back again while you stand there", p.at == 1 and p.to == 1)
	_put(Vector3i(6, 3, 0))
	check("it comes for you where you wait", await until(8.0, func() -> bool: return p.at == 0 and p.to == 0))

	await _stage(PITS, {"7,3": {"stops": [[2, 0], [2, 2], [0, 2]], "travel": "round", "speed": 6.0, "wait": 0.0}})
	p = _deck(7, 3)
	var been := []
	p.arrived.connect(func(i: int) -> void: been.append(i))
	await until(9.0, func() -> bool: return been.size() >= 5)
	check("\"round\" goes round " + str(been), been.slice(0, 5) == [1, 2, 3, 0, 1])


func _lifts() -> void:
	await _stage(LIFT, {"4,2": {"stops": [[0, 0, 4.5]], "speed": 3.0, "wait": 0.8}})
	var p := _deck(4, 2)
	check("amid floor it lies in a dip", level.data.under_platform(4, 2, 0) == "hollow" and not level.data.is_pit(4, 2, 0))
	_put(Vector3i(3, 2, 0))
	player.set_facing(-PI / 2.0)
	await until(4.0, func() -> bool: return p.at == 0 and p.to == 0)
	_hands().move = Vector2(0, -1)
	await until(1.0, func() -> bool: return p.holds(player) and _off(player.global_position, 4, 2) < 0.6)
	_hands().move = Vector2.ZERO
	check("you walk onto it", p.holds(player))
	check("and it lifts you a storey", await until(5.0, func() -> bool: return p.at == 1 and p.to == 1) and player.global_position.y > 4.4 and player.is_on_floor())
	_put(Vector3i(4, 2, 0), -0.2)
	check("coming down on somebody, it goes through them", await until(5.0, func() -> bool: return p.at == 0 and p.to == 0))
	await frames(30)
	check("and they stand on top", player.is_alive() and player.global_position.y > -0.05 and player.global_position.y < 0.3 and player.hp == player.max_hp)


# ================================================================== what the level report and the validator make of it

const WAY := """
###############
#....D..`.``..#
#.S..#..`.``..#
#....#..`.``.X#
###############
"""


func _reach() -> void:
	var d := _drawn(LIFT, {"4,2": {"stops": [[0, 0, 4.5]]}})
	var ways := MovingPlatform.ways(d)
	var up := Vector3i(4, 2, 1)
	check("a platform leads up a storey, and back", ways[Vector3i(4, 2, 0)].has(up) and ways[up].has(Vector3i(4, 2, 0)))
	check("from up there you jump to the edge", ways[up].has(Vector3i(2, 2, 1)) and ways[Vector3i(2, 2, 1)].has(up))
	check("and down through the hole, but not through the floor beside it", ways[up].has(Vector3i(3, 2, 0)) and not ways[up].has(Vector3i(2, 2, 0)))
	d = _drawn("##############\n#..``..```...#\n##############", {})
	ways = MovingPlatform.ways(d)
	check("a pit two cells wide can be jumped, a wider one can't", ways[Vector3i(2, 1, 0)].has(Vector3i(5, 1, 0)) and not ways.get(Vector3i(6, 1, 0), []).has(Vector3i(10, 1, 0)))
	# a gate, and three things that work it
	var gate := {"5,1": {"door": "gate", "on": "w"}}
	d = _drawn(WAY, gate)
	check("nobody gets through a gate that nothing opens", _walk(d) == 0.0)
	d = _drawn(WAY, gate.merged({"1,3": {"ch": ")", "switch": "lever", "wire": "w"}}))
	var by_lever := _walk(d)
	check("the report walks by the lever that does", by_lever > 0.0)
	d = _drawn(WAY, gate.merged({"4,3": {"ch": ")", "switch": "target", "wire": "w"}}))
	var by_target := _walk(d)
	check("a target is shot from where you stand", by_target > 0.0 and by_target < by_lever)
	d = _drawn(WAY, gate, {"radio": [{"on": "start", "wire": "w", "lines": [["?", "Go"]]}]})
	check("what the story opens needs no detour", _walk(d) > 0.0 and _walk(d) <= by_target)


## Metres from the start to the exit, 0 if the report finds no way.
func _walk(d: LevelData) -> float:
	var r := LevelReport.make(d)
	return 0.0 if r.notes.any(func(n: String) -> bool: return n.contains("can't be reached")) else float(r.metres)


func _crumbling() -> void:
	await _stage(PITS, {"7,3": {"platform": "crumbling", "time": 0.6, "back": 1.5}})
	var p := _deck(7, 3)
	await frames(120)
	check("crumbling floor holds until you step on it", p.here and p._state == "whole")
	_put(Vector3i(7, 3, 0))
	await frames(40)
	check("shakes", p._state == "giving" and player.is_on_floor())
	check("and gives way", await until(1.5, func() -> bool: return not p.here and player.global_position.y < -0.5))
	_put(Vector3i(5, 3, 0))
	check("to be back later", await until(4.0, func() -> bool: return p.here and p._state == "whole"))

	_put(Vector3i(5, 3, 0))
	player.puppet = true
	player.set_net_state(Transform3D(Basis(), LevelData.cell_center(7, 3, 0)), 0.0, Vector3.ZERO, 0)
	check("it does so under somebody who plays on another machine", await until(2.0, func() -> bool: return p._state == "giving"))

	await _stage(PITS, {"7,3": {"platform": "blinking", "time": 1.0, "gone": 1.0}})
	p = _deck(7, 3)
	var there := [0, 0]
	for i in 480:
		there[int(p.here)] += 1
		await get_tree().physics_frame
	check("a blinking one is there half the time (%d of 480)" % there[1], there[1] > 200 and there[1] < 280)
	await _stage(PITS, {"7,3": {"stops": [[4, 0]]}, "8,3": {"ch": "\"", "platform": "still", "height": 1.5}})
	check("a still one stands still, where it's put", _deck(8, 3).kind == "still" and is_equal_approx(_deck(8, 3).place().y, 1.5))
	p = _deck(7, 3)
	await until(9.0, func() -> bool: return p.at == 1)
	var state := p.save_state()
	var was := p.net_state()
	p.at = 0
	p.to = 0
	p.set_net_state(was)
	check("another machine's platform is put right", p.at == int(was[0]) and p.to == int(was[1]))
	p.load_state({"at": 1})
	check("and a checkpoint's", state.get("at") == 1 and p.at == 1)


# ================================================================== falls

func _falls() -> void:
	await _stage(PITS, {"7,3": {"stops": [[4, 0]]}})
	check("the level knows there's somewhere to fall", level.drops)
	_put(Vector3i(6, 1, 0))
	await frames(40)
	var hp := player.hp
	player.set_facing(-PI / 2.0)
	_hands().move = Vector2(0, -1)
	await until(3.0, func() -> bool: return player.global_position.y < -2.0)
	_hands().move = Vector2.ZERO
	check("you fall in", player.global_position.y < -1.0)
	check("and are back where you stood", await until(3.0, func() -> bool: return player.global_position.y > -0.1) and player.global_position.x < 7 * 3.0 and player.global_position.x > 5 * 3.0)
	await frames(30)
	check("on your feet, for %d health" % int(hp - player.hp), player.is_on_floor() and hp - player.hp > 5.0 and hp - player.hp < 40.0 and player.is_alive())
	player.hp = 6.0
	_put(Vector3i(9, 1, 0))
	await until(3.0, func() -> bool: return player.global_position.y < -4.0)
	await until(3.0, func() -> bool: return player.global_position.y > -0.1)
	await frames(20)
	check("a fall never takes the last of it", player.is_alive() and player.hp == 6.0)
	_put(Vector3i(2, 3, 0))
	await frames(40)
	_put(Vector3i(7, 3, 0))
	await frames(60)
	var spot: Vector3 = level.falls.spot(player)[0]
	check("a platform is no place to come back to", _off(spot, 2, 3) < 0.5)
	var foe := Enemy.create(TestKit.enemy(), {"wire": "won"})
	foe.position = LevelData.cell_center(10, 1, 0) + Vector3.DOWN
	level.entities.add_child(foe)
	foe._pushed_by = player
	var by := [null]
	foe.died.connect(func(_e: Enemy, k: Node) -> void: by[0] = k)
	check("an enemy who falls is gone", await until(3.0, func() -> bool: return not is_instance_valid(foe) or not foe.is_alive()))
	check("whoever pushed it gets the credit", by[0] == player and level.wires.is_on("won"))
	var npc := ForgeNPC.new()
	npc.position = LevelData.cell_center(5, 4, 0) + Vector3.UP * 0.1
	level.entities.add_child(npc)
	await frames(40)
	npc.global_position = LevelData.cell_center(9, 1, 0)
	await until(3.0, func() -> bool: return npc.global_position.y < -3.0)
	check("anybody else is put back", await until(2.0, func() -> bool: return npc.global_position.y > -0.2) and _off(npc.global_position, 5, 4) < 0.6)
	await _stage(PITS, {}, {"falls": "deadly"})
	_put(Vector3i(9, 1, 0))
	check("\"falls\": \"deadly\" is what it says", await until(3.0, func() -> bool: return player.dead))
	await _stage(PITS, {}, {"falls": "free"})
	hp = player.hp
	_put(Vector3i(9, 1, 0))
	await until(3.0, func() -> bool: return player.global_position.y < -3.0)
	check("and \"free\" too", await until(3.0, func() -> bool: return player.global_position.y > -0.1) and player.hp == hp)


# ================================================================== jumps

## Runs at the gap that begins at cell x and jumps at its edge. Where they end up.
func _leap(x: int, run: bool, short := 0.25) -> Vector3:
	_put(Vector3i(x - 2, 2, 0))
	player.set_facing(-PI / 2.0)
	await frames(10)
	var hands := _hands()
	hands.held = ["sprint"] if run else []
	hands.move = Vector2(0, -1)
	await until(3.0, func() -> bool: return player.global_position.x > x * 3.0 - short)
	hands.tapped = ["jump"]
	await frames(20)
	await until(2.0, func() -> bool: return player.is_on_floor() and not player.mantling or player.global_position.y < -2.0)
	hands.move = Vector2.ZERO
	hands.held = []
	return player.global_position


func _jumps() -> void:
	await _stage(GAPS)
	var to := await _leap(6, false, 0.6)
	check("a gap of a cell is an easy jump (%.1f)" % to.x, to.y > -0.1 and to.x > 7 * 3.0)
	to = await _leap(9, false, 0.3)
	check("two cells take a run, and hands (%.1f)" % to.x, to.y > -0.1 and to.x > 11 * 3.0)
	to = await _leap(9, true, 0.3)
	check("or a sprint (%.1f)" % to.x, to.y > -0.1 and to.x > 11 * 3.0)
	player.ledges = "none"
	to = await _leap(9, false, 1.4)
	check("without the hands it's a fall (%.1f, %.1f)" % [to.x, to.y], to.y < -1.0)
	await until(3.0, func() -> bool: return player.global_position.y > -0.1 and player.is_on_floor())
	# up onto platforms
	await _stage(PITS, {"7,3": {"platform": "still", "height": 1.8}, "9,3": {"ch": "\"", "platform": "still", "height": 3.6}})
	to = await _leap_up(7)
	check("a platform 1.8 m up can be reached from the floor (%.1f)" % to.y, absf(to.y - 1.8) < 0.1)
	_put(Vector3i(6, 1, 0))
	await _stage(PITS.replace("¤", "#"))
	to = await _leap_up(7)
	check("a wall can't", to.y < 0.1)
	await _stage(PITS, {"7,3": {"stops": [[0, 0, 3.0]], "height": 1.2, "speed": 0.8, "wait": 0.0}})
	to = await _leap_up(7)
	check("a moving one takes along whoever is climbing onto it", _deck(7, 3).holds(player))


func _leap_up(x: int) -> Vector3:
	_put(Vector3i(x - 1, 3, 0))
	player.set_facing(-PI / 2.0)
	await frames(10)
	var hands := _hands()
	hands.move = Vector2(0, -1)
	await until(2.0, func() -> bool: return player.global_position.x > x * 3.0 - 0.7)
	hands.tapped = ["jump"]
	await frames(20)
	await until(2.0, func() -> bool: return player.is_on_floor() and not player.mantling or player.global_position.y < -2.0)
	hands.move = Vector2.ZERO
	await frames(10)
	return player.global_position


# ================================================================== the others

func _others() -> void:
	await _stage(PITS, {"7,3": {"stops": [[4, 0]], "travel": "step", "speed": 4.0}})
	var foe := Enemy.create(TestKit.enemy())
	foe.position = LevelData.cell_center(5, 1, 0) + Vector3.UP * 0.1
	level.entities.add_child(foe)
	await frames(20)
	var kept := true
	for i in 240:
		foe.velocity.x = 4.0
		foe._mind_the_edge()
		foe.move_and_slide()
		foe.velocity.y = 0.0 if foe.is_on_floor() else foe.velocity.y - 0.1
		kept = kept and foe.global_position.y > -0.3
		await get_tree().physics_frame
	check("an enemy stops at the edge", kept and foe.global_position.x < 7 * 3.0)
	foe.queue_free()
	# somebody you lead steps on with you, and off again
	var npc := ForgeNPC.new()
	npc.position = LevelData.cell_center(5, 3, 0) + Vector3.UP * 0.1
	level.entities.add_child(npc)
	npc.following = true
	npc.leader = player
	_put(Vector3i(6, 3, 0))
	await frames(60)
	var p := _deck(7, 3)
	player.global_position = p.place() + Vector3(0.9, 0.1, 0)
	check("somebody you lead steps on with you", await until(4.0, func() -> bool: return p.holds(npc) and p.at != p.to))
	check("rides along", await until(5.0, func() -> bool: return p.at == 1 and p.to == 1) and p.holds(npc))
	_put(Vector3i(14, 3, 0))
	check("and off", await until(5.0, func() -> bool: return _off(npc.global_position, 14, 3) < 4.0 and npc.is_on_floor()))
	# across a gap they can't walk round, they turn up behind you
	npc.global_position = LevelData.cell_center(3, 1, 0) + Vector3.UP * 0.1
	check("left behind, they turn up by themselves", await until(9.0, func() -> bool: return _off(npc.global_position, 14, 3) < 4.5 and npc.global_position.y > -0.2))
	npc.queue_free()
	if Registry.companions.is_empty():
		print("SKIP  companions on platforms: this game has none")
		return
	var pal := Companion.create(str(Registry.companions.keys()[0]))
	pal.leader = player
	pal.position = LevelData.cell_center(13, 3, 0) + Vector3.UP * 0.1
	add_child(pal)
	await until(9.0, func() -> bool: return p.at == 1 and p.to == 1)
	await frames(60)
	player.global_position = p.place() + Vector3(-0.9, 0.1, 0)
	check("a companion steps on with you", await until(4.0, func() -> bool: return p.holds(pal) and p.at != p.to))
	check("rides along", await until(5.0, func() -> bool: return p.at == 0 and p.to == 0) and p.holds(pal))
	_put(Vector3i(3, 3, 0))
	check("and off, without a fall", await until(5.0, func() -> bool: return _off(pal.global_position, 3, 3) < 5.0 and pal.is_on_floor()) and pal.hp == pal.max_hp)
	pal.queue_free()


# ================================================================== a mission with all of it

const YARD := "res://game/levels/switchyard.txt"

var _scene: Node
var _saves := []


## The sample's old lift works from the first lever to the loading bay. The ways between the parts are long and dull,
## so it's put down at the next one; everything that takes timing is walked, ridden and jumped.
func _mission() -> void:
	if TestKit.lacks("the switchyard", {"levels": [YARD]}):
		return
	var on := await _play(YARD)
	var hands := _hands()
	var at := func(c: Vector3i) -> Node: return _at(c.x, c.y, c.z)
	var pull := func(c: Vector3i) -> void: at.call(c).interact(player)
	var east := func(x: float) -> bool: return player.global_position.x > x * LevelData.CELL
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		e.queue_free()
	# the gatehouse
	check("the first gate is shut", not level.doors[LevelData.key(0, 9, 11)].is_open)
	pull.call(Vector3i(8, 9, 0))
	_put(Vector3i(8, 11, 0))
	hands.move = Vector2(0, -1)
	player.set_facing(-PI / 2.0)
	check("the prompt about it needn't come up any more", await until(1.0, func() -> bool: return Hints.current == null or Hints.current.rows.any(func(h: Dictionary) -> bool: return h.state == "over" and str(h.row.get("do", "")) == "switch:gate")))
	check("the lever opens it", await until(4.0, func() -> bool: return east.call(10.2)))
	# the first drop, by platform
	hands.move = Vector2.ZERO
	var deck: MovingPlatform = at.call(Vector3i(18, 11, 0))
	await until(6.0, func() -> bool: return deck.at == 0 and deck.to == 0)
	player.global_position = deck.place() + Vector3.UP * 0.1
	check("the platform takes you over the drop", await until(6.0, func() -> bool: return deck.at == 1 and deck.to == 1) and deck.holds(player))
	hands.move = Vector2(0, -1)
	check("and you step off", await until(2.0, func() -> bool: return east.call(22.2)) and player.global_position.y > -0.2)
	# the press hall
	_put(Vector3i(27, 11, 0))
	player.set_facing(-PI / 2.0)
	pull.call(Vector3i(26, 9, 0))
	check("the second gate leaves you time enough", await until(8.0, func() -> bool: return east.call(38.2)))
	hands.move = Vector2.ZERO
	# the chasm, by bridge and over the planks
	_put(Vector3i(40, 12, 0))
	var target: Switch = at.call(Vector3i(45, 8, 0))
	target.take_damage({"amount": 10.0, "source": player, "point": target.global_position, "dir": Vector3.RIGHT})
	var bridge: MovingPlatform = at.call(Vector3i(49, 12, 0))
	check("the target calls the bridge", await until(9.0, func() -> bool: return bridge.at == 1 and bridge.to == 1))
	hands.move = Vector2(0, -1)
	await until(2.0, func() -> bool: return east.call(41.4))
	hands.move = Vector2.ZERO
	check("which takes you back with it", await until(14.0, func() -> bool: return bridge.at == 0 and bridge.to == 0) and bridge.holds(player))
	_put(Vector3i(40, 19, 0))
	hands.held = ["sprint"]
	hands.move = Vector2(0, -1)
	var dry := await until(8.0, func() -> bool: return east.call(50.2) or player.global_position.y < -1.0)
	check("whoever runs gets over the planks", dry and player.global_position.y > -0.3)
	hands.held = []
	hands.move = Vector2.ZERO
	# up, and through the gallery
	_put(Vector3i(51, 3, 0))
	check("a platform up", await until(8.0, func() -> bool: return player.global_position.y > 4.4))
	_put(Vector3i(50, 5, 1))
	check("the plate opens the gallery's gate", await until(3.0, func() -> bool: return level.doors[LevelData.key(1, 48, 3)].is_open))
	_put(Vector3i(49, 3, 1))
	player.set_facing(PI / 2.0)
	hands.move = Vector2(0, -1)
	check("for as long as it takes to get through", await until(4.0, func() -> bool: return not east.call(47.8)))
	hands.move = Vector2.ZERO
	var rounds: Array = [at.call(Vector3i(43, 2, 1)), at.call(Vector3i(46, 5, 1))]
	var mine: Array = []
	await until(12.0, func() -> bool:
		mine.assign(rounds.filter(func(p: MovingPlatform) -> bool: return p.at == p.to and p.place().x > 46.0 * LevelData.CELL and p._rest > 0.4))
		return not mine.is_empty())
	player.global_position = mine[0].place() + Vector3.UP * 0.1
	check("round and round over the chasm", await until(12.0, func() -> bool: return mine[0].holds(player) and mine[0].place().x < 44.0 * LevelData.CELL))
	hands.move = Vector2(0, -1)
	check("and off on the other side", await until(3.0, func() -> bool: return not east.call(42.6)) and player.global_position.y > 4.3)
	hands.move = Vector2.ZERO
	# the breaker, and what it gives back
	check("nothing's done yet", on.stage == 0 and not level.doors[LevelData.key(0, 39, 24)].is_open)
	var lift: Elevator = get_tree().get_nodes_in_group("elevator")[0]
	check("the elevator has no power", not lift.dark.is_empty())
	pull.call(Vector3i(39, 3, 1))
	check("the breaker is the objective", await until(2.0, func() -> bool: return on.stage == 1))
	check("the elevator runs, and the last gate opens", lift.dark.is_empty() and await until(2.0, func() -> bool: return level.doors[LevelData.key(0, 39, 24)].is_open))
	_put(Vector3i(38, 26, 0))
	for i in 60:
		for e in get_tree().get_nodes_in_group("enemy"):
			e.take_damage({"amount": 9999.0, "kind": "bullets", "attacker": player, "source": player, "point": e.global_position, "dir": Vector3.FORWARD})
		await frames(12)
		if level.wires.is_on("bay"):
			break
	check("with the guards gone the way out is open", level.wires.is_on("bay"))
	player.global_position = LevelData.cell_center(28, 26, 0) + Vector3.UP * 0.1
	check("and that was the mission", await until(4.0, func() -> bool: return on.finished))
	await _played()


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
