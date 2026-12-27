extends Node
## Scripted checks for what long levels need (BERT-FORGE §7.8, §7.9, §10.8): enemies that sleep till you
## get there, areas and their sealed doors, checkpoints, campaigns and the level report.
##   godot --path . res://forge/tools/longlevel_test.tscn [-- --only=areas|checkpoints|campaigns|report|walk]
## "walk" plays whole missions along the report's route: doors, cards, terminals, fights and all. Pick one
## with --walk=<n>. Every level listed in WALKS has to be finishable.

const ART := """
##############################
#........#.........#.........#
#.h......#..e......#......k..#
#........#.........#.........#
#S..L....D....W....1....K...X#
#..x.....#.........#.........#
#........#..e......#......k..#
#........#....!....#.........#
##############################
"""

const WALKS := [
	{"level": "res://game/levels/night_freight.txt", "resume": "offices"},
	{"procgen": "sabotage", "size": "long", "seed": 7},
	{"procgen": "warehouse", "size": "huge", "seed": 3},
	{"procgen": "hack_and_hold", "size": "long", "seed": 2, "storeys": 2},
]

var results := []
var scene: MissionScene
var _heard := []


func _ready() -> void:
	Campaign.save_path = "user://campaign_test.dat"
	Campaign.read_again()
	Progress.save_path = "user://progress_longlevel.dat"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Campaign.save_path))
	var only := str(Game.args.get("only", ""))
	if only == "" or only == "areas" or only == "checkpoints":
		await _areas()
		await _checkpoints()
	if only == "" or only == "campaigns":
		_campaigns()
	if only == "" or only == "report":
		_report()
	if only == "" or only == "walk":
		for i in WALKS.size():
			if (not Game.args.has("walk") or int(Game.args.walk) == i) and not (WALKS[i].has("level") and TestKit.lacks("a walk", {"levels": [WALKS[i].level]})):
				await _walk(WALKS[i])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Campaign.save_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.save_path))
	for r in results:
		print(("PASS  " if r[1] else "FAIL  ") + str(r[0]))
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("long level test: %d checks, %d failed" % [results.size(), fails])
	get_tree().quit(1 if fails > 0 else 0)


func check(name: String, ok: bool) -> void:
	results.append([name, ok])


func _level() -> LevelData:
	var d := LevelData.parse(ART)
	d.meta = {"name": "Three rooms", "mode": "mission", "themes": ["facility"],
		"opts": {"0:12:2": {"tag": "guard"}, "0:12:6": {"tag": "guard"}},
		"areas": [
			{"id": "a", "name": "The Landing", "rect": [1, 1, 8, 7]},
			{"id": "b", "name": "The Vault", "rect": [10, 1, 18, 7], "seal": true, "wave": "more"},
			{"id": "c", "name": "The Core", "rect": [20, 1, 28, 7], "checkpoint": false}],
		"waves": {"more": {"count": 2, "kinds": ["trooper"], "interval": 0.3, "tag": "guard"}},
		"objectives": [{"type": "exterminate", "id": "guards", "tag": "guard"}, {"type": "destroy", "id": "core"}, {"type": "reach", "id": "out"}],
		"radio": [{"on": "start", "event": "t_start"}, {"on": "area:b", "event": "t_area"}, {"on": "cleared:b", "event": "t_cleared"}]}
	return d


func _play(params: Dictionary) -> void:
	if scene:
		scene.queue_free()
		await get_tree().process_frame
	_heard.clear()
	Game.params = params
	scene = (load("res://game/scenes/mission.tscn") as PackedScene).instantiate()
	add_child(scene)
	scene.player.reflex_enabled = false
	await _wait(0.5)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, false).timeout


func _tagged(area: String) -> Array:
	return get_tree().get_nodes_in_group("enemy").filter(func(e: Enemy) -> bool: return e.area == area and e.is_alive())


func _put(x: int, y: int) -> void:
	scene.player.global_position = LevelData.cell_center(x, y, 0) + Vector3.UP * 0.1
	scene.player.velocity = Vector3.ZERO


func _kill(list: Array) -> void:
	for e: Enemy in list:
		if is_instance_valid(e) and e.is_alive():
			e.def["phases"] = []          # fights_test sees to those
			e.take_damage({"amount": 9999.0, "point": e.global_position + Vector3.UP, "dir": Vector3.FORWARD, "source": scene.player, "kind": "blast"})


# ------------------------------------------------------------------ areas

func _areas() -> void:
	Story.event_fired.connect(func(n: String, _d: Dictionary) -> void:
		if n.begins_with("t_"):
			_heard.append(n))
	await _play({"level_data": _level(), "runner": Registry.character_order[0]})
	var lv := scene.level
	var p := scene.player
	p.max_hp = 100000.0
	p.hp = p.max_hp
	check("the first area is entered at the start", lv.areas.current == "a" and lv.areas.visited.has("a"))
	var guards := _tagged("b")
	check("enemies know the area they were placed in", guards.size() == 2 and _tagged("c").size() == 2)
	lv.alert_near(LevelData.cell_center(9, 4, 0), 60.0, p)
	await _wait(0.6)
	check("nobody in an area you haven't reached hears a thing", guards.all(func(e: Enemy) -> bool: return e.asleep and e.state == "idle"))
	(guards[0] as Enemy).take_damage({"amount": 1.0, "point": guards[0].global_position + Vector3.UP, "dir": Vector3.FORWARD, "source": p, "kind": "bullet"})
	await _wait(0.4)
	check("hurting one wakes their area, not the next", lv.areas.awake("b") and not lv.areas.awake("c") and not guards[0].asleep)
	# things a checkpoint has to remember
	_put(2, 2)
	p.hp = 60.0
	p.max_hp = 100.0
	await _wait(0.3)
	_put(4, 4)
	await _wait(0.3)
	p.max_hp = 100000.0
	p.hp = p.max_hp
	var stock: int = p.weapons.reserve[p.weapons.reserve.keys()[0]]
	p.weapons.reserve[p.weapons.reserve.keys()[0]] = stock - 3
	_heard.clear()
	_put(14, 5)
	await _wait(0.5)
	var doors: Array = lv.doors.values().filter(func(d: Door) -> bool: return d.lock_color == "")
	check("walking in seals the doors", lv.areas.sealed("b") and doors[0].sealed and not doors[0].is_open)
	(doors[0] as Door).open_for(p)
	check("a sealed door doesn't open for anyone", not doors[0].is_open and not doors[0].kick(p))
	check("the area's radio line and wave go off", _heard.has("t_area") and scene.director.waves_pending() + _tagged("b").size() > 2)
	check("a checkpoint is saved on the way in", scene.checkpoint.get("label", "") == "The Vault" and scene.checkpoint.get("area", "") == "b")
	await _wait(0.8)
	var all_in := _tagged("b")
	check("the wave arrives in the area you're in (%d there)" % all_in.size(), all_in.size() == 4 and all_in.all(func(e: Enemy) -> bool: return lv.areas.holds(lv.areas.find("b"), LevelData.world_to_cell(e.global_position), 1)))


# ------------------------------------------------------------------ checkpoints

func _checkpoints() -> void:
	var p := scene.player
	var lv := scene.level
	var first := scene.checkpoint
	_kill(_tagged("b"))
	await _wait(0.6)
	check("the doors open once everyone in there is dead", not lv.areas.sealed("b") and _heard.has("t_cleared"))
	check("a new stage saves a checkpoint too", scene.director.stage == 1 and int(scene.checkpoint.mission.stage) == 1)
	# back to the way into the vault
	await _play({"level_data": _level(), "runner": p.char_id, "checkpoint": first})
	p = scene.player
	lv = scene.level
	check("going back puts you where you were", LevelData.world_to_cell(p.global_position).x >= 10 and not first.is_empty())
	check("what you took is still taken", not lv.data.find_all("h").is_empty() and get_tree().get_nodes_in_group("pickup").filter(func(k: Pickup) -> bool: return k.kind == "health" or k.kind == "collectible").is_empty())
	check("who was alive is back, and only them", _tagged("b").size() >= 2 and _tagged("c").size() == 2 and int(scene.director.stage) == 0)
	check("your ammo is what it was", p.weapons.reserve == first.player.weapons.reserve and p.weapons.right == first.player.weapons.right)
	await _wait(0.4)
	check("the arrival plays again, the opening doesn't", _heard.has("t_area") and not _heard.has("t_start") and lv.areas.sealed("b"))
	p.max_hp = 100000.0
	p.hp = p.max_hp
	await _wait(0.7)
	_kill(_tagged("b"))
	await _wait(0.6)
	check("the fight can be won from there", scene.director.stage == 1 and not lv.areas.sealed("b"))
	# hurt, through the locked door, target half broken
	_put(14, 7)
	await _wait(0.3)
	var red: Door = lv.doors.values().filter(func(d: Door) -> bool: return d.lock_color == "red")[0]
	check("the key was picked up", p.keys.get("red", false) == true and not red.unlocked)
	red.unlock()
	var core: DestroyTarget = get_tree().get_first_node_in_group("destroy_target")
	core.take_damage({"amount": 60.0, "kind": "blast", "dir": Vector3.FORWARD})
	p.max_hp = 100.0
	p.hp = 4.0
	scene._save_checkpoint("by hand", "")
	var second := scene.checkpoint
	# it has to survive being written to disk
	Campaign.keep_checkpoint({"level": "res://x.txt", "runner": p.char_id}, second)
	Campaign.read_again()
	check("the checkpoint is kept for next time", Campaign.has_saved() and Campaign.saved_name() == "X: by hand")
	second = Campaign._load().saved.checkpoint
	await _play({"level_data": _level(), "runner": p.char_id, "checkpoint": second})
	p = scene.player
	lv = scene.level
	red = lv.doors.values().filter(func(d: Door) -> bool: return d.lock_color == "red")[0]
	core = get_tree().get_first_node_in_group("destroy_target")
	check("nobody is sent back nearly dead (%d hp)" % int(p.hp), is_equal_approx(p.hp, p.max_hp * Checkpoint.MIN_HP))
	check("keys, unlocked doors and damage done all last", p.keys.get("red", false) == true and red.unlocked and is_equal_approx(core.hp, 180.0))
	check("the dead stay dead and the mission is where it was", _tagged("b").is_empty() and scene.director.stage == 1 and scene.director.objectives[0].done and scene.director.objectives[1].active)
	check("and the doors aren't sealed again", not lv.areas.sealed("b") and not _heard.has("t_area"))
	var changed := _level()
	changed.set_ch(2, 5, 0, "#")
	check("a checkpoint of an edited level is dropped", not Checkpoint.fits(second, changed))
	core.take_damage({"amount": 9999.0, "kind": "blast", "dir": Vector3.FORWARD})
	p.max_hp = 100000.0
	p.hp = p.max_hp
	await _wait(0.4)
	_put(28, 4)
	await _wait(0.5)
	check("the mission can be finished from a checkpoint", scene.director.finished)
	scene.queue_free()
	scene = null
	await get_tree().process_frame


# ------------------------------------------------------------------ campaigns

func _campaigns() -> void:
	var real := [Registry.missions, Registry.campaigns]        # the tables are constants: work on copies
	Registry.missions = Registry.missions.duplicate()
	Registry.campaigns = Registry.campaigns.duplicate()
	Registry.missions["t_one"] = {"name": "One", "level": "res://one.txt"}
	Registry.missions["t_two"] = {"name": "Two", "level": "res://two.txt"}
	Registry.campaigns["t"] = {"name": "Test", "missions": ["t_one", "t_two"], "carry": true}
	Game.runner = Registry.character_order[0]
	var p := Campaign.params_for("t_one", "t")
	check("a campaign knows what comes next", Campaign.next(p) == "t_two" and Campaign.next(Campaign.params_for("t_two", "t")) == "" and Campaign.next(Campaign.params_for("t_one")) == "")
	check("only its first mission is open", Campaign.is_open("t", "t_one") and not Campaign.is_open("t", "t_two") and Campaign.upcoming("t") == "t_one")
	Campaign.keep_checkpoint(p, {"label": "Halfway"})
	Campaign.finished(p, {"time": 90.0, "kills": 7}, {"who": Game.runner, "armor": 40.0, "weapons": {}})
	Campaign.read_again()
	check("winning opens the next and is remembered", Campaign.is_open("t", "t_two") and Campaign.is_done("t", "t_one") and Campaign.upcoming("t") == "t_two")
	check("the checkpoint is gone with the mission it belonged to", not Campaign.has_saved())
	Campaign.finished(p, {"time": 120.0, "kills": 9}, {})
	check("the best time stays", is_equal_approx(float(Campaign.best("t_one").time), 90.0))
	Campaign.finished(p, {"time": 120.0, "kills": 9}, {"who": Game.runner, "armor": 40.0, "weapons": {}})
	check("your weapons come along", float(Campaign.kit_for(Campaign.params_for("t_two", "t")).get("armor", 0.0)) == 40.0 and Campaign.kit_for(Campaign.params_for("t_two")).is_empty())
	Campaign.finished(Campaign.params_for("t_two", "t"), {"time": 50.0, "kills": 1}, {})
	check("the end is the end", Campaign.upcoming("t") == "")
	Campaign.reset("t")
	check("a campaign can be started again", Campaign.upcoming("t") == "t_one" and not Campaign.is_open("t", "t_two") and not Campaign.best("t_one").is_empty())
	Registry.missions = real[0]
	Registry.campaigns = real[1]


# ------------------------------------------------------------------ the report

func _report() -> void:
	var r := LevelReport.make(_level())
	var cells: Array = r.route
	check("the report fetches the card before the locked door", cells.has(Vector3i(14, 7, 0)) and cells.find(Vector3i(14, 7, 0)) < cells.find(Vector3i(19, 4, 0)))
	check("it ends at the exit, by way of the core", cells[-1] == Vector3i(28, 4, 0) and r.metres > 80.0)
	check("it counts who's there and who's coming", r.enemies == 4 and r.wave_enemies == 2 and r.areas.size() == 3 and r.areas[1].wave)
	var d := _level()
	for c: Vector3i in d.find_all("!"):
		d.set_ch(c.x, c.y, c.z, ".")
	check("it says so when there's no way through", LevelReport.text(LevelReport.make(d)).contains("can't be reached"))
	for i in Registry.missions.size():          # a sample that can't be walked shouldn't ship
		var m: Dictionary = Registry.missions.values()[i]
		if m.has("level"):
			check("%s can be walked" % m.name, not LevelReport.text(LevelReport.make(LevelData.load_file(m.level))).contains("can't be reached"))


# ------------------------------------------------------------------ whole missions, start to finish

func _walk(w: Dictionary) -> void:
	var d := LevelData.load_file(w.level) if w.has("level") else ProcGen.generate(w.procgen, w.seed, w.size, {"storeys": w.get("storeys", 1)})
	var route: Array = LevelReport.make(d).route
	d.meta["reward"] = 0
	for o: Dictionary in d.meta.objectives:
		if o.has("time"):
			o["time"] = 4.0
	var title := str(d.meta.name)
	await _play({"level_data": d, "runner": Registry.character_order[0]})
	var kept := {}
	var at := 0
	var stuck := await _follow(route, 0, func(i: int) -> void:
		if kept.is_empty() and scene.checkpoint.get("area", "") == w.get("resume", "-"):
			kept.merge(scene.checkpoint.duplicate(true))
			kept["_i"] = i)
	check("%s: every door on the way opens%s" % [title, stuck], stuck == "")
	var won := await _won()
	check("%s: finished, all objectives done%s" % [title, _left()], won)
	var areas: Array = d.meta.get("areas", [])
	check("%s: it goes through all %d areas" % [title, areas.size()], areas.all(func(a: Dictionary) -> bool: return scene.level.areas.visited.has(a.id)))
	if not w.has("resume"):
		return
	at = int(kept.get("_i", 0))
	kept.erase("_i")
	check("%s: a checkpoint was kept in '%s'" % [title, w.resume], at > 0)
	await _play({"level_data": d, "runner": Registry.character_order[0], "checkpoint": kept})
	var here := scene.level.areas.current
	check("%s: back at the checkpoint, there and not at the start" % title, here == str(w.resume))
	stuck = await _follow(route, at, func(_i: int) -> void: pass)
	won = await _won()
	check("%s: and the rest can be finished from there%s%s" % [title, stuck, _left()], stuck == "" and won)


## Along the route a cell at a time, waiting at doors until they let you through. "" or where it got stuck.
func _follow(route: Array, from: int, each: Callable) -> String:
	var p := scene.player
	var lv := scene.level
	p.max_hp = 1000000.0
	p.hp = p.max_hp
	for i in range(from, route.size()):
		var c: Vector3i = route[i]
		var door := lv.doors.get("%d:%d:%d" % [c.z, c.x, c.y]) as Door
		var tries := 0
		if door and i > 0 and not door.is_open:      # right up to it, the way you'd walk into one
			p.global_position = door.global_position.lerp(LevelData.cell_center(route[i - 1].x, route[i - 1].y, route[i - 1].z), 0.4) + Vector3.UP * 0.1
			p.velocity = Vector3.ZERO
		while door and not door.is_open:
			_fight()
			await get_tree().physics_frame
			tries += 1
			if tries > 900:
				return " (stuck at the door in (%d, %d), storey %d)" % [c.x, c.y, c.z + 1]
		p.global_position = LevelData.cell_center(c.x, c.y, c.z) + Vector3.UP * (2.6 if LevelData.is_ramp(lv.data.ch(c.x, c.y, c.z)) else 0.15)
		p.velocity = Vector3.ZERO
		for k in 3:
			await get_tree().physics_frame
		_fight()
		for t: Node3D in get_tree().get_nodes_in_group("destroy_target") + get_tree().get_nodes_in_group("terminal"):
			if t.global_position.distance_to(p.global_position) > LevelData.CELL * 1.6 or t.is_queued_for_deletion():
				continue
			if t is Terminal:
				if (t as Terminal).interact_prompt(p) != "":
					(t as Terminal).interact(p)
					var waited := 0
					while t.state == "running" and waited < 900:
						_fight()
						waited += 1
						await get_tree().physics_frame
			else:
				t.take_damage({"amount": 9999.0, "point": t.global_position, "dir": Vector3.FORWARD, "source": p, "kind": "bullet"})
		each.call(i)
	return ""


## Everyone who's awake and close, or locked in with you.
func _fight() -> void:
	var p := scene.player
	var here := scene.level.areas.current
	_kill(get_tree().get_nodes_in_group("enemy").filter(func(e: Enemy) -> bool:
		return e.global_position.distance_to(p.global_position) < 14.0 or (e.area != "" and (e.area == here or scene.level.areas.sealed(e.area)))))


func _won() -> bool:
	for i in 600:
		if scene.director.objectives.all(func(o: ObjectiveBase) -> bool: return o.done or o.def.get("optional", false) == true):
			return true
		_fight()
		await get_tree().physics_frame
	return false


func _left() -> String:
	var open: Array = scene.director.objectives.filter(func(o: ObjectiveBase) -> bool: return not o.done and o.def.get("optional", false) != true)
	return "" if open.is_empty() else " (still to do: %s)" % ", ".join(open.map(func(o: ObjectiveBase) -> String: return o.text))
