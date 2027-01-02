extends Node
## Scripted checks for what long levels need (BERT-FORGE §7.8, §7.9, §10.8): enemies that sleep till you
## get there, areas and their sealed doors, checkpoints, campaigns and the level report.
##   godot --path . res://forge/tools/longlevel_test.tscn [-- --only=areas|checkpoints|campaigns|report|wide|faces|things|walk]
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
	SafeFile.remove(Campaign.save_path)
	var only := str(Game.args.get("only", ""))
	if only == "" or only == "areas" or only == "checkpoints":
		await _areas()
		await _checkpoints()
	if only == "" or only == "campaigns":
		_campaigns()
	if only == "" or only == "report":
		_report()
	if only == "" or only == "wide":
		await _wide()
	if only == "" or only == "faces":
		_faces()
	if only == "" or only == "things":
		_things()
	if only == "" or only == "walk":
		for i in WALKS.size():
			if (not Game.args.has("walk") or int(Game.args.walk) == i) and not (WALKS[i].has("level") and TestKit.lacks("a walk", {"levels": [WALKS[i].level]})):
				await _walk(WALKS[i])
	SafeFile.remove(Campaign.save_path)
	SafeFile.remove(Progress.save_path)
	for r in results:
		print(("PASS  " if r[1] else "FAIL  ") + str(r[0]))
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("long level test: %d checks, %d failed" % [results.size(), fails])
	get_tree().quit(1 if fails > 0 else 0)


func check(what: String, ok: bool) -> void:
	results.append([what, ok])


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
	check("the wave arrives in the area you're in (%d there)" % all_in.size(), all_in.size() == 4 and all_in.all(func(e: Enemy) -> bool: return LevelAreas.holds(lv.areas.find("b"), LevelData.world_to_cell(e.global_position), 1)))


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


# ------------------------------------------------------------------ wide ones (§10.15)

## Open ground 330 m wide with a hut, a pond, a pit and a line of crates.
func _field(ground: Variant) -> LevelData:
	const N := 110
	var d := LevelData.blank(N, N, 2, "~")
	for y in N:
		for x in N:
			d.set_ch(x, y, 0, "#" if x == 0 or y == 0 or x == N - 1 or y == N - 1 else ",")
	for y in 6:
		for x in 7:
			d.set_ch(44 + x, 45 + y, 0, "#" if x in [0, 6] or y in [0, 5] else ".")
			d.set_ch(70 + x, 71 + y, 0, "'")
	d.set_ch(47, 50, 0, "D")
	for x in 30:
		d.set_ch(8 + x, 33, 0, "=")
	d.set_ch(5, 5, 0, "S")
	d.set_ch(100, 100, 0, "O")
	d.meta = {"mode": "arena", "name": "Field", "roof_default": false, "fence": true, "props": []}
	if ground != null:
		d.meta["ground"] = ground
	return d


## Square metres of what one can walk on at street level, all of it and by piece.
func _ground_of(m: LevelMesher) -> Dictionary:
	var out := {}
	for key: String in m.tools:
		var f: LevelMesher.Faces = m.tools[key]
		var sum := 0.0
		for i in range(0, f.at.size(), 3):
			if f.out[i].y > 0.9 and absf(f.at[i].y) < 0.05 and absf(f.at[i + 1].y) < 0.05:
				sum += (f.at[i + 1] - f.at[i]).cross(f.at[i + 2] - f.at[i]).length() * 0.5
		out[key] = sum
	return out


# three storeys, each in another style: windows over windows, over doors and under walls, floors and roofs over all of it
const HOUSE := """
,,,,,,,,,,,,,
,##[#D#(#[##,
,#.........[,
,[..>>.....#,
,#.........D,
,##[#1#{#[##,
,,,,,,,,,,,,,
---
~~~~~~~~~~~~~
~##[#[#D#(##~
~#.........[~
~[..__.....[~
~#.........#~
~##[#(###.##~
~~~~~~~~~,~~~
---
~~~~~~~~~~~~~
~,,=,,,=,##~~
~,,,,,,,,.[~~
~=,,,,,,,.#~~
~,,,,,,,,(#~~
~,,=,,=,,,,~~
~~~~~~~~~~~~~
"""

## And of all that can be put into a level: nothing has two faces in the same place.
func _things() -> void:
	var many := 0
	var bad: Array[String] = []
	for e: Dictionary in EditorCatalog.entries():
		if e.get("model", {}).get("type", "") in ["room", "character", "vox"]:
			continue
		var m := PreviewRenderer.build_model(e)
		add_child(m)
		many += 1
		for l in TestKit.flickers(m):
			bad.append("%s %s" % [e.id, l])
		m.free()
	check("nothing in the palette flickers (%d looked at)%s" % [many, "" if bad.is_empty() else ": %d, %s" % [bad.size(), "; ".join(bad.slice(0, 12))]], many > 30 and bad.is_empty())
	var two := Node3D.new()
	add_child(two)
	for i in 2:
		Elevator._box(two, Vector3(1, 1, 0.1 + 0.1 * i), Vector3(0.5 * i, 1.0 + 0.1 * i, -0.05 * i), Elevator._metal(Color.RED))
	check("one that does would be found", TestKit.flickers(two).size() == 1)
	two.free()


func _faces() -> void:
	var themes: Array = Registry.themes.keys()
	var d := LevelData.parse(HOUSE)
	d.meta = {"mode": "arena", "name": "House", "roof_default": false, "themes": range(3).map(func(i: int) -> String: return themes[i % themes.size()])}
	for f in [1, 2, 99]:
		var m := LevelMesher.new(d)
		m.max_storey = f
		m.hide_roof_storey = f
		m.build()
		var twice := m.doubled()
		check("no two surfaces of a house in the same place, seen up to storey %d%s" % [f, "" if twice.is_empty() else ": %d, the first %s" % [twice.size(), twice[0]]], twice.is_empty())
	var whole := LevelMesher.new(d)
	whole.build()
	# from above and from below: every square of a floor and a ceiling is there, once
	var up := {}
	var down := {}
	for k: String in whole.tools:
		var st: LevelMesher.Faces = whole.tools[k]
		for i in range(0, st.at.size(), 3):
			if absf(st.out[i].y) > 0.9:
				var into := up if st.out[i].y > 0.0 else down
				var y := roundi(st.at[i].y * 10.0)
				var mid := (st.at[i] + st.at[i + 1] + st.at[i + 2]) / 3.0
				var key := Vector3i(floori(mid.x / 3.0), floori(mid.z / 3.0), y)
				into[key] = float(into.get(key, 0.0)) + (st.at[i + 1] - st.at[i]).cross(st.at[i + 2] - st.at[i]).length() * 0.5
	var floors := []
	var ceilings := []
	for y in d.height:
		for x in d.width:
			for f in 3:
				var c := d.ch(x, y, f)
				if c in "[({.,D1=" and absf(float(up.get(Vector3i(x, y, f * 45), 0.0)) - 9.0) > 0.01:
					floors.append([x, y, f, c])
				if f > 0 and (c == "." or LevelData.is_window(c)) and d.ch(x, y, f - 1) in "[(." and absf(float(down.get(Vector3i(x, y, f * 45 - 3), 0.0)) - 9.0) > 0.01:
					ceilings.append([x, y, f, c])
	check("every floor is whole, under windows as well %s" % [floors.slice(0, 3)], floors.is_empty())
	check("and so is every ceiling %s" % [ceilings.slice(0, 3)], ceilings.is_empty())
	var extra := LevelMesher.Faces.new()
	whole.tools["of its own|floor"] = extra
	whole.quad(extra, Vector3(6, 0, 6), Vector3(6, 0, 9), Vector3(9, 0, 9), Vector3(9, 0, 6), Vector3.UP)
	check("one too many would be found", whole.doubled().size() == 1 and whole.doubled()[0][0] == Vector3i(2, 2, 0))
	var wet := LevelData.blank(6, 6, 3, "~")
	for x in 6:
		for y in 6:
			wet.set_ch(x, y, 0, "~")
			wet.set_ch(x, y, 1, "#" if y == 1 else "'" if y == 2 else ".")
	var basin := LevelMesher.new(wet)
	basin.build()
	check("shallow water beside a wall upstairs has one side there, not two", basin.doubled().is_empty())
	# stairs on top of a wall have both of their sides, all the way down: a triangle and what comes after it, seen from both ways
	var stairs := LevelData.blank(6, 6, 3, "#")
	for x in 6:
		for y in 6:
			stairs.set_ch(x, y, 1, ">" if y == 2 and x in [2, 3] else ",")
			stairs.set_ch(x, y, 2, "~")
	var steps := LevelMesher.new(stairs)
	steps.build()
	var sides := 0.0
	for k: String in steps.tools:
		var st: LevelMesher.Faces = steps.tools[k]
		for i in range(0, st.at.size(), 3):
			var mid := (st.at[i] + st.at[i + 1] + st.at[i + 2]) / 3.0
			if absf(st.out[i].z) > 0.99 and mid.y > LevelData.STOREY and mid.x > 6.0 and mid.x < 12.0 and mid.z > 5.9 and mid.z < 9.1:
				sides += (st.at[i + 1] - st.at[i]).cross(st.at[i + 2] - st.at[i]).length() * 0.5
	check("stairs on a wall have whole sides (%.1f m²)" % sides, absf(sides - 54.0) < 0.1)
	for p: String in MatchSetup.level_files():
		if p.begins_with("res://"):
			var m := LevelMesher.new(LevelData.load_file(p))
			m.build()
			var twice := m.doubled()
			check("nor in %s%s" % [p.get_file(), "" if twice.is_empty() else ": %d, the first %s" % [twice.size(), twice[0]]], twice.is_empty())


## A wall that comes down on a big level: the ways are changed there and then, and come out as if they'd been made anew.
func _wall_gone() -> void:
	var d := LevelData.blank(100, 100, 1, ",")
	for x in range(20, 41):
		for y in range(20, 41):
			if x in [20, 30, 40] or y in [20, 40]:
				d.set_ch(x, y, 0, "#")
	d.set_ch(30, 25, 0, "&")
	d.set_ch(30, 35, 0, "D")
	d.set_ch(20, 30, 0, "D")
	d.set_ch(5, 5, 0, "S")
	var lv := GridLevel.new()
	lv.data = d
	add_child(lv)
	lv.build()
	await get_tree().process_frame
	var a := LevelData.cell_center(29, 25, 0)
	var b := LevelData.cell_center(31, 25, 0)
	var was := lv.find_path(a, b).size()
	var g := lv.astar
	lv.break_wall(Vector3i(30, 25, 0))
	var made := lv._make_graph(GridLevel.CLIMB)
	var same := made.get_point_count() == g.get_point_count()
	for y in range(22, 29):
		for x in range(27, 34):
			var id := lv.pid(x, y, 0)
			var one := Array(g.get_point_connections(id)) if g.has_point(id) else []
			var two := Array(made.get_point_connections(id)) if made.has_point(id) else []
			one.sort()
			two.sort()
			same = same and one == two
	check("a wall that comes down on a big level opens the way at once, without making all of them anew", lv.wide() and lv.astar == g and same and was > 5 and lv.find_path(a, b).size() <= 3)
	lv.queue_free()
	await get_tree().process_frame


func _wide() -> void:
	await _wall_gone()
	var area := []
	var points := []
	for ground: Variant in [null, true]:
		var m := LevelMesher.new(_field(ground))
		m.build()
		var by := _ground_of(m)
		area.append(by.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0))
		points.append(m.collision.size())
		if ground == true:
			check("a wide level is drawn in pieces", by.keys().filter(func(k: String) -> bool: return k.contains("|0_0")).size() > 0 and by.keys().filter(func(k: String) -> bool: return k.contains("|2_2")).size() > 0)
	var open := 0
	var d := _field(true)
	for y in d.height:
		for x in d.width:
			open += int(d.ch(x, y, 0) in [",", ".", "D", "S", "O", "="])
	check("its ground is laid once everywhere, in big sheets or cell by cell (%d and %d m2)" % [area[1], area[0]], absf(area[1] - area[0]) < 1.0 and absf(area[1] - open * 9.0) < 9.0 * 40.0)
	check("in sheets it's far fewer faces (%d instead of %d)" % [points[1] / 3, points[0] / 3], points[1] * 5 < points[0])
	var lv := GridLevel.create(d)
	add_child(lv)
	await get_tree().physics_frame
	check("a camera sees from one end to the other, elsewhere 400 m", lv.wide() and GridLevel.sight(get_tree()) >= 400.0)
	var far_goal := Vector3(300, 0, 300)
	var leg := lv.leg(Vector3(30, 0, 30), far_goal)
	check("the way to somewhere far off is looked for bit by bit", absf(leg.distance_to(Vector3(30, 0, 30)) - GridLevel.LEG) < 6.0 and lv.leg(Vector3(250, 0, 250), far_goal) == far_goal)
	var space := lv.get_world_3d().direct_space_state
	var gaps := 0
	for i in 400:
		var at := Vector3(6.0 + (i % 20) * 16.7, 4.0, 6.0 + i / 20 * 16.7)
		gaps += int(space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 12.0, 1)).is_empty())
	check("and there\'s no hole in it", gaps == 0)
	# what lies about, near and far
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	cam.global_position = Vector3(30, 3, 30)
	var here := Pickup.new()
	var there := Pickup.new()
	for p: Array in [[here, Vector3(36, 0, 30)], [there, Vector3(280, 0, 280)]]:
		lv.add_child(p[0])
		(p[0] as Pickup).global_position = p[1]
	await get_tree().create_timer(0.7).timeout
	var got := lv.pickups.near(Vector3(35, 0, 30), 3.0) if lv.pickups else []
	check("everybody can ask what lies near them", got.size() == 1 and got[0] == here and lv.pickups.near(Vector3(100, 0, 100), 20.0).is_empty() and lv.pickups.near(Vector3(35, 9, 30), 3.0).is_empty())
	check("what nobody can make out rests", here.model_root.visible and here.is_processing() and not there.model_root.visible and not there.is_processing())
	cam.global_position = Vector3(270, 3, 280)
	await get_tree().create_timer(0.7).timeout
	check("till somebody comes near", there.model_root.visible and there.is_processing() and not here.model_root.visible)
	cam.queue_free()
	lv.queue_free()
	await get_tree().physics_frame
	# windows above one another, as a house of flats has them
	var h := LevelData.blank(12, 12, 2)
	for f in 2:
		for x in [4, 5, 7]:
			h.set_ch(x, 5, f, "[")
	var house := GridLevel.create(h)
	add_child(house)
	await get_tree().physics_frame
	var pane := func(x: int, f: int, off: Vector3, dir: Vector3) -> bool:
		return house.window_near(LevelData.cell_center(x, 5, f) + off, dir) == house.windows.get(Vector3i(x, 5, f), self)
	check("the window in front of somebody is the nearest, on their own storey", house.windows.size() == 6 and pane.call(5, 0, Vector3(0, 0, 1.5), Vector3.FORWARD) and pane.call(5, 1, Vector3(0, 0, 1.5), Vector3.FORWARD) and pane.call(4, 1, Vector3(0.5, 0.9, 1.5), Vector3.FORWARD))
	check("none behind them or out of reach", house.window_near(LevelData.cell_center(5, 5, 0) + Vector3(0, 0, 1.5), Vector3.BACK) == null and house.window_near(LevelData.cell_center(7, 5, 0) + Vector3(0, 0, 2.5), Vector3.FORWARD) == null)
	house.queue_free()
	# while it loads
	var img := LoadingView.plan(d)
	var shows := func(x: int, y: int, c: Color) -> bool: return Vector3(img.get_pixel(x, y).r - c.r, img.get_pixel(x, y).g - c.g, img.get_pixel(x, y).b - c.b).length() < 0.02
	check("the picture for loading shows its plan", img.get_size() == Vector2i(d.width, d.height) and shows.call(44, 45, SeenMap.WALL) and shows.call(60, 60, LoadingView.OPEN) and shows.call(71, 72, SeenMap.SHALLOW))
	var small := LevelData.blank(30, 30, 1, ",")
	check("only a big level has one", LoadingView.over({"level_data": small}) == null and (Game.no_screen or LoadingView.over({"level_data": d}) != null))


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
