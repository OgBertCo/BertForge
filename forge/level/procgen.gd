class_name ProcGen
extends RefCounted
## Procedural levels (BERT-FORGE §10.7): the same grid + sidecar data as hand-made levels, built
## from a seed and a template, so procedural jobs use exactly the same loader, editor and
## validation. Each storey gets its own rooms joined by a spanning tree of corridors (plus a few
## loops); storeys are linked by ramps and elevator columns; doors go where corridors break room
## walls; then the template places objectives, enemies, cover, pickups, lights and hazards.
## The same seed always gives the same level.
##   ProcGen.generate("rescue", 1234, "medium", {"storeys": 2, "difficulty": 1, "hazards": 0.3})
##
## Storey links follow the level format's rules exactly:
##   ramp     four cells in a row inside one room on storey f: entry, two ramp cells, and the cell
##            under the landing, with a free lane beside the ramp; on storey f + 1 the two cells
##            above the ramp become stairwell holes "_" and the landing becomes floor, joined to
##            that storey by a corridor that starts beside the landing, never across the holes.
##   elevator an "E" cell inside a room on storey f and the same cell on f + 1 (an existing column
##            is extended when it can be), with a corridor from a cell beside the shaft.
## The long sizes are made of sections (SECTIONS): each has its own rooms, one door leads to the next,
## and some of those are locked with the keycard deep in the section before. So the way through visits
## every one, in order, and each is an area (§10.8) with its own checkpoint.
##
## Every level is checked with LevelValidator and the reachability flood before it's returned.

## What to generate, unless the game brings its own (the manifest's `procgen` table, TEMPLATES, same keys).
## "plot" is what there is to do: warehouse (clear it), rescue, hack_and_hold or sabotage.
const TEMPLATES := {
	"warehouse": {"name": "Warehouse Sweep", "theme": "warehouse", "yards": 0.35, "crates": 4,
		"enemies": ["trooper", "gunner", "brute", "skitter", "marksman"], "boss": "warden",
		"places": ["Goods In", "The Racks", "Cold Store", "Sorting Floor", "Repair Bay", "Dispatch"]},
	"rescue": {"name": "Rescue", "theme": "facility", "yards": 0.1, "crates": 2,
		"enemies": ["trooper", "gunner", "skitter", "marksman"],
		"places": ["Reception", "Offices", "The Ward", "Records", "Observation", "Ambulance Bay"]},
	"hack_and_hold": {"name": "Hack and Hold", "theme": "facility", "yards": 0.15, "crates": 2,
		"enemies": ["trooper", "gunner", "brute"],
		"places": ["Front Desk", "Server Hall", "Workshops", "Switch Room", "The Uplink", "Service Exit"]},
	"sabotage": {"name": "Sabotage", "theme": "warehouse", "yards": 0.25, "crates": 3,
		"enemies": ["trooper", "gunner", "marksman", "sentry", "brute"], "boss": "warden",
		"places": ["The Yard", "Turbine Hall", "Pump Room", "Fuel Store", "Control Room", "The Stacks"]},
}
const SIZES := {"small": Vector2i(24, 18), "medium": Vector2i(32, 24), "large": Vector2i(42, 30), "long": Vector2i(50, 42), "huge": Vector2i(75, 42)}
const ROOMS := {"small": 6, "medium": 9, "large": 13, "long": 5, "huge": 5}       # a section's worth, for the long ones
const SECTIONS := {"long": Vector2i(2, 2), "huge": Vector2i(3, 2)}
const REWARDS := {"small": 500, "medium": 800, "large": 1200, "long": 2000, "huge": 3000}
const KEEP := ["S", "X", "H", "%", "K", "!", "@", "$", "W", ";", "E", "_"]       # what a mission can't do without
const MAX_STOREYS := 4
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const RAMP_FOR := {Vector2i(1, 0): ">", Vector2i(-1, 0): "<", Vector2i(0, 1): "V", Vector2i(0, -1): "^"}

static var _rng: RandomNumberGenerator


## A validated level. Tries a few nearby seeds if one comes out broken.
static func generate(template: String, seed_: int, size := "medium", opts := {}) -> LevelData:
	if template == "" or template == "random" or not templates().has(template):
		template = templates().keys()[posmod(seed_, templates().size())]
	if not SIZES.has(size):
		size = "medium"
	var d: LevelData = null
	for attempt in 12:
		d = _build(template, seed_ + attempt * 7919, size, opts)
		if problems(d).is_empty():
			break
	d.meta.procgen = {"template": template, "seed": seed_, "size": size, "storeys": d.floors()}
	return d


## Validation errors plus anything unreachable, ramp or elevator warnings (the acceptance test).
static func problems(d: LevelData) -> Array:
	var out := LevelValidator.check(d).filter(func(i: Dictionary) -> bool:
		var t := str(i.text)
		return i.level == "error" or t.contains("reached") or t.contains("ramp") or t.contains("elevator") or t.contains("stairwell"))
	var starts := d.find_all("S")
	if starts.is_empty():
		return out
	var reach := LevelValidator._flood(d, starts[0])
	for c in ["X", "H", "%", "K", "!", "@", "$", "W"]:
		for cell in d.find_all(c):
			var near := reach.has(cell)
			for dv in DIRS:
				near = near or reach.has(Vector3i(cell.x + dv.x, cell.y + dv.y, cell.z))
			if not near:
				out.append({"level": "error", "text": "'%s' can't be reached from the start." % c, "cell": cell})
	if out.is_empty():                # and in order, each card before its door
		for n: String in LevelReport.make(d).notes:
			if n.contains("can't be reached"):
				out.append({"level": "error", "text": n, "cell": starts[0]})
	return out


static func templates() -> Dictionary:
	return TEMPLATES if Registry.procgen.is_empty() else Registry.procgen


## A template with only what this game has: enemies it knows (else any of its own that walk), a boss it
## knows, a theme it knows.
static func _fitted(template: String) -> Dictionary:
	var tp: Dictionary = (templates()[template] as Dictionary).duplicate(true)
	var placeable := func(id: String) -> bool: return Registry.char_for("enemy", id) != ""
	tp["enemies"] = (tp.get("enemies", []) as Array).filter(placeable)
	if tp.enemies.is_empty():
		tp.enemies = Registry.enemies.keys().filter(func(id: String) -> bool:
			var e: Dictionary = Registry.enemies[id]
			return placeable.call(id) and e.get("boss", false) != true and e.get("turret", false) != true)
	if tp.has("boss") and not placeable.call(tp.boss):
		tp.erase("boss")
	if not Registry.themes.has(tp.get("theme", "")):
		tp["theme"] = Registry.default_theme
	return tp


static func _build(template: String, seed_: int, size: String, opts: Dictionary) -> LevelData:
	_rng = RandomNumberGenerator.new()
	_rng.seed = seed_
	var tp := _fitted(template)
	var dim: Vector2i = SIZES[size]
	var storeys := clampi(int(opts.get("storeys", 1)), 1, MAX_STOREYS)
	var d := LevelData.blank(dim.x, dim.y, storeys)
	for f in storeys:
		for y in dim.y:
			for x in dim.x:
				d.set_ch(x, y, f, "#")
	var difficulty := int(opts.get("difficulty", 1))
	var hazard_density := float(opts.get("hazards", 0.3))
	# --- rooms and corridors, storey by storey (open-air yards only on the top storey)
	var rooms: Array = []
	var yards: Array = []
	var want := int(ROOMS[size])
	var sections := _sections(size, dim)
	var part: Array = []              # storey -> [the section each room is in]
	for f in storeys:
		var rs: Array[Rect2i] = []
		var yd := {}
		var pt := []
		for si in sections.size():
			var own := _place_rooms(sections[si], want if f == 0 else maxi(want - 2 - f, 3))
			for i in own.size():
				var yard := f == storeys - 1 and i > 0 and _rng.randf() < float(tp.yards)
				yd[rs.size()] = yard
				_carve_room(d, own[i], f, "," if yard else ".")
				rs.append(own[i])
				pt.append(si)
			_connect(d, own, f)
		rooms.append(rs)
		yards.append(yd)
		part.append(pt)
	var gates := _gates(d, sections, rooms[0], part[0])
	var own_rooms := func(f: int, si: int) -> Array:
		return range((rooms[f] as Array).size()).filter(func(i: int) -> bool: return part[f][i] == si).map(func(i: int) -> Rect2i: return rooms[f][i])
	# --- links between storeys
	var used := {}
	for g: Dictionary in gates:
		for s in 3:
			used[Vector3i(g.cell.x + (s - 1) * g.dir.x, g.cell.y + (s - 1) * g.dir.y, 0)] = true
	for si in sections.size():
		var columns: Array[Vector2i] = []
		for f in storeys - 1:
			var lower: Array = own_rooms.call(f, si)
			var upper: Array = own_rooms.call(f + 1, si)
			var linked := false
			var prefer_ramp := _rng.randf() < 0.55
			for pass_i in 2:
				if linked:
					break
				if prefer_ramp == (pass_i == 0):
					linked = _link_ramp(d, lower, upper, f, used)
				else:
					linked = _link_elevator(d, lower, upper, f, used, columns)
			if linked and _rng.randf() < 0.35:
				if prefer_ramp:
					_link_elevator(d, lower, upper, f, used, columns)
				else:
					_link_ramp(d, lower, upper, f, used)
	# solid outer border on every storey
	for f in storeys:
		for x in dim.x:
			d.set_ch(x, 0, f, "#")
			d.set_ch(x, dim.y - 1, f, "#")
		for y in dim.y:
			d.set_ch(0, y, f, "#")
			d.set_ch(dim.x - 1, y, f, "#")
	# --- doors where corridors break room walls
	var room_doors := {}
	for f in storeys:
		var rs: Array = rooms[f]
		for i in rs.size():
			room_doors[Vector2i(f, i)] = _doors(d, rs[i], f)
	# --- start (storey 0, corner-most room) and distances through the whole building
	var start := 0
	var r0: Array = rooms[0]
	for i in r0.size():
		if part[0][i] == 0 and r0[i].position.x + r0[i].position.y < r0[start].position.x + r0[start].position.y:
			start = i
	var s_room: Rect2i = r0[start]
	var s_cell := _free(d, s_room, 0, used)
	var dist := _bfs3(d, Vector3i(s_cell.x, s_cell.y, 0))
	var all_rooms: Array = []
	for f in storeys:
		for i in (rooms[f] as Array).size():
			all_rooms.append(Vector2i(f, i))
	var depth := func(fr: Vector2i) -> int:
		var r: Rect2i = rooms[fr.x][fr.y]
		var c := r.get_center()
		return int(dist.get(Vector3i(c.x, c.y, fr.x), -1))
	all_rooms.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return depth.call(a) > depth.call(b))
	var start_key := Vector2i(0, start)
	var in_section := func(si: int) -> Array:             # deepest first
		return all_rooms.filter(func(fr: Vector2i) -> bool: return part[fr.x][fr.y] == si)
	var long := sections.size() > 1
	if long:                                              # the end is in the last section
		all_rooms = in_section.call(sections.size() - 1) + all_rooms.filter(func(fr: Vector2i) -> bool: return part[fr.x][fr.y] != sections.size() - 1)
	var far: Vector2i = all_rooms[0]
	if depth.call(far) < 0:
		far = start_key
	d.set_ch(s_cell.x, s_cell.y, 0, "S")
	d.set_rot(s_cell.x, s_cell.y, 0, _facing(s_cell, (rooms[far.x][far.y] as Rect2i).get_center()))
	var objectives := []
	var radio := []
	var waves := {}
	var exit_room := far
	var lock_room := far
	var reward: int = REWARDS[size]
	reward += (storeys - 1) * 250
	match str(tp.get("plot", template)):
		"warehouse":
			objectives = [{"type": "exterminate", "id": "sweep", "text": Lang.later("Clear the building")}, {"type": "reach", "id": "exit", "stage": 1}]
			radio = [{"on": "start", "lines": [["Control", Lang.later("Building sweep. Nothing walks out of there but you.")]]},
				{"on": "objective:sweep", "lines": [["Control", Lang.later("Clean. Get to the exit.")]]}]
			if long:                  # one part at a time: nobody wants to look for the last one in fifty rooms
				objectives = []
				for si in sections.size():
					objectives.append({"type": "exterminate", "id": "sweep_%d" % si, "tag": "s%d" % si, "stage": si, "text": Lang.later("Clear %s", _place(tp, si))})
				objectives.append({"type": "reach", "id": "exit", "stage": sections.size()})
				radio[1].on = "stage:%d" % sections.size()
		"rescue":
			var held := far
			if long:                  # in the middle, and on to the far end: no walk back through empty rooms
				held = in_section.call(sections.size() / 2)[0]
			else:
				exit_room = start_key
			for k in _rng.randi_range(1, 3):
				var hc := _free(d, rooms[held.x][held.y], held.x, used)
				d.set_ch(hc.x, hc.y, held.x, "H")
				d.set_opts(hc.x, hc.y, held.x, {"npc": "scientist"})
			objectives = [{"type": "escort", "id": "evac", "text": Lang.later("Bring the hostages back to the entrance"), "watch": true},
				{"type": "exterminate", "id": "clear", "optional": true, "text": Lang.later("Clear the hostiles (optional)")}]
			radio = [{"on": "start", "lines": [["Control", Lang.later("Hostages in the far rooms upstairs. Free them and walk them back out.") if far.x > 0 else Lang.later("Hostages in the far rooms. Free them and walk them back out.")]]},
				{"on": "objective:evac", "lines": [["Control", Lang.later("Everyone's out. Good work.")]]}]
			if long:
				objectives[0].text = Lang.later("Find the hostages and get them to the exit")
				radio[0].lines = [["Control", Lang.later("They're holding people in %s. The way out is on the far side, past %s.", [_place(tp, sections.size() / 2), _place(tp, sections.size() - 1)])]]
		"hack_and_hold":
			var big := start_key
			var ba := -1
			for fr: Vector2i in all_rooms:
				var r: Rect2i = rooms[fr.x][fr.y]
				if long and part[fr.x][fr.y] != sections.size() - 2:
					continue
				if fr != start_key and r.get_area() > ba:
					ba = r.get_area()
					big = fr
			var tc := _free(d, rooms[big.x][big.y], big.x, used, true)
			d.set_ch(tc.x, tc.y, big.x, "%")
			d.set_opts(tc.x, tc.y, big.x, {"tag": "uplink"})
			var spawn_rooms := all_rooms.filter(func(fr: Vector2i) -> bool: return fr.x == big.x and fr != big and fr != start_key and part[fr.x][fr.y] == part[big.x][big.y])
			spawn_rooms.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
				return (rooms[a.x][a.y] as Rect2i).get_center().distance_to(tc) > (rooms[b.x][b.y] as Rect2i).get_center().distance_to(tc))
			for k in mini(3, spawn_rooms.size()):
				var fr: Vector2i = spawn_rooms[k]
				var wc := _free(d, rooms[fr.x][fr.y], fr.x, used)
				d.set_ch(wc.x, wc.y, fr.x, "W")
			if spawn_rooms.is_empty():
				var wc0 := _free(d, rooms[big.x][big.y], big.x, used)
				d.set_ch(wc0.x, wc0.y, big.x, "W")
			waves = {"a": {"count": 3 + difficulty, "kinds": (tp.enemies as Array).slice(0, 3)}, "b": {"count": 4 + difficulty, "kinds": tp.enemies}}
			objectives = [{"type": "defend", "id": "uplink", "tag": "uplink", "time": 35.0 + difficulty * 10.0, "waves": ["a", "b"], "wave_every": 12.0, "max_waves": 3},
				{"type": "reach", "id": "exit", "stage": 1}]
			radio = [{"on": "start", "lines": [["Control", Lang.later("The uplink terminal is in the big room on level %d. Start the upload and hold it.", big.x + 1) if storeys > 1 else Lang.later("The uplink terminal is in the big room. Start the upload and hold it.")]]},
				{"on": "hack_start", "lines": [["Control", Lang.later("Upload running. Stay close, they'll come for it.")]]}]
		"sabotage":
			var targets := 0
			var hosts: Array = all_rooms
			if long:                  # one deep in each section but the first
				hosts = range(1, sections.size()).map(func(si: int) -> Vector2i: return in_section.call(si)[0])
			for fr: Vector2i in hosts:
				if fr == start_key or targets >= (5 if long else 3):
					continue
				var kc := _free(d, rooms[fr.x][fr.y], fr.x, used, true)
				d.set_ch(kc.x, kc.y, fr.x, "K")
				d.set_opts(kc.x, kc.y, fr.x, {"tag": "target", "hp": 220 + difficulty * 60})
				targets += 1
			objectives = [{"type": "destroy", "id": "targets", "tag": "target", "text": Lang.later("Destroy the generators")}, {"type": "reach", "id": "exit", "stage": 1}]
			radio = [{"on": "start", "lines": [["Control", Lang.later("Generators somewhere in the deep rooms. Explosives work best.")]]}]
	var x_cell := _free(d, rooms[exit_room.x][exit_room.y], exit_room.x, used)
	d.set_ch(x_cell.x, x_cell.y, exit_room.x, "X")
	# --- a locked door on the far room with its keycard elsewhere, sometimes
	var lock_doors: Array = room_doors.get(lock_room, [])
	if not long and all_rooms.size() > 3 and _rng.randf() < 0.45 and lock_doors.size() == 1 and lock_room != start_key:
		var door: Vector2i = lock_doors[0]
		d.set_ch(door.x, door.y, lock_room.x, "1")
		var key_room: Vector2i = all_rooms[_rng.randi_range(1, all_rooms.size() - 1)]
		var guard := 0
		while (key_room == lock_room or key_room == start_key) and guard < 20:
			key_room = all_rooms[_rng.randi_range(0, all_rooms.size() - 1)]
			guard += 1
		var kc2 := _free(d, rooms[key_room.x][key_room.y], key_room.x, used)
		d.set_ch(kc2.x, kc2.y, key_room.x, "!")
		radio.append({"on": "start", "delay": 4.0, "lines": [["Control", Lang.later("One door's on a red lock. The keycard is in there somewhere.")]]})
	# --- the gates between sections: some want a keycard from deep in the one before
	var locks := [["1", "!", "red"], ["2", "@", "blue"], ["3", "$", "gold"]]
	for g: Dictionary in gates:
		if not locks.is_empty() and _rng.randf() < 0.65:
			var lock: Array = locks.pop_front()
			var deep: Array = in_section.call(g.from).filter(func(fr: Vector2i) -> bool: return fr != start_key)
			var kr: Vector2i = deep[_rng.randi_range(0, mini(1, deep.size() - 1))] if not deep.is_empty() else start_key
			var kc3 := _free(d, rooms[kr.x][kr.y], kr.x, used)
			d.set_ch(kc3.x, kc3.y, kr.x, lock[1])
			d.set_ch(g.cell.x, g.cell.y, 0, lock[0])
			var by := _free_near(d, kc3, kr.x, used)
			if by.x >= 0:             # taking the card brings company, so the way back isn't empty
				var id := "card_%s" % lock[2]
				d.set_ch(by.x, by.y, kr.x, ";")
				d.set_opts(by.x, by.y, kr.x, {"trigger": id, "w": 3, "d": 3, "checkpoint": true})
				var door_room: Vector2i = in_section.call(g.from)[-1]
				var wc3 := _free(d, rooms[door_room.x][door_room.y], door_room.x, used)
				d.set_ch(wc3.x, wc3.y, door_room.x, "W")
				waves["card"] = {"count": 3 + difficulty, "kinds": (tp.enemies as Array).slice(0, 3), "interval": 1.2}
				radio.append({"on": "trigger:" + id, "wave": "card", "lines": [["Control", Lang.later("That's the %s card. They've noticed.", Lang.later_c("keycard", lock[2]))]]})
			radio.append({"on": "area:s%d" % g.from, "delay": 3.0, "lines": [["Control", Lang.later("The way on to %s is locked (%s). Someone in there has the card.", [_place(tp, g.from + 1), Lang.later_c("keycard", lock[2])])]]})
		else:
			d.set_ch(g.cell.x, g.cell.y, 0, "D")
	# --- something to start each new section with
	var armoury := ["G", "M", "Q", "A", "C", "F"].filter(func(c: String) -> bool: return Registry.pickup_for.has(c))
	if armoury.is_empty():
		armoury = Registry.pickup_for.keys() if not Registry.pickup_for.is_empty() else ["*"]
	if long:
		_shuffle(armoury)
		for si in range(1, sections.size()):
			var first: Vector2i = in_section.call(si)[-1]
			for c: String in ["h", "+", ["a", "s", "c"][si % 3], armoury[si % armoury.size()]]:
				var gc := _free(d, rooms[first.x][first.y], first.x, used)
				d.set_ch(gc.x, gc.y, first.x, c)
	# --- enemies, cover, lights, crates, pickups, hazards per room
	var pool: Array = tp.enemies
	var crowd := {}                   # section -> enemies so far
	var weapons := armoury.duplicate()
	weapons.sort_custom(func(a: String, b: String) -> bool: return "GMQACF".find(a) < "GMQACF".find(b))      # back in order, so a seed keeps its level
	for fr: Vector2i in all_rooms:
		var f := fr.x
		var r: Rect2i = rooms[f][fr.y]
		var area := (r.size.x - 2) * (r.size.y - 2)
		if not yards[f][fr.y]:
			var lc := Vector2i(r.get_center())
			if d.ch(lc.x, lc.y, f) == "." and not used.has(Vector3i(lc.x, lc.y, f)):
				d.set_ch(lc.x, lc.y, f, "l")
				used[Vector3i(lc.x, lc.y, f)] = true
		if area >= 20:
			for k in _rng.randi_range(1, 2):
				var cc := _free(d, r, f, used, true)
				d.set_ch(cc.x, cc.y, f, "=")
				d.set_rot(cc.x, cc.y, f, _rng.randi_range(0, 1))
		for k in _rng.randi_range(0, int(tp.crates)):
			var bc := _free_wall(d, r, f, used)
			if bc.x >= 0 and Registry.prop_for.has("b"):
				d.set_ch(bc.x, bc.y, f, "b")
		if fr == start_key or pool.is_empty():
			continue
		var n := clampi(int(area / 14.0) + difficulty + _rng.randi_range(-1, 1), 1, 6)
		for k in n:
			if long:
				var si: int = part[f][fr.y]
				if int(crowd.get(si, 0)) >= 12:
					break
				crowd[si] = int(crowd.get(si, 0)) + 1
			var ec := _free(d, r, f, used)
			var kind: String = pool[_rng.randi_range(0, pool.size() - 1)]
			if kind == "marksman" and area < 25:
				kind = pool[0]
			var ch := Registry.char_for("enemy", kind)
			if ch == "":
				continue
			d.set_ch(ec.x, ec.y, f, ch)
			d.set_rot(ec.x, ec.y, f, _rng.randi_range(0, 3))
			if long:
				d.set_opts(ec.x, ec.y, f, {"tag": "s%d" % part[f][fr.y]})
		if _rng.randf() < 0.4:
			var hc2 := _free(d, r, f, used)
			d.set_ch(hc2.x, hc2.y, f, "h")
		if _rng.randf() < 0.45:
			var ac := _free(d, r, f, used)
			d.set_ch(ac.x, ac.y, f, ["a", "s", "c", "*"][_rng.randi_range(0, 3)])
		if _rng.randf() < 0.3:
			var xc := _free(d, r, f, used)
			d.set_ch(xc.x, xc.y, f, "x")
			if _rng.randf() < hazard_density * 2.0:
				var oc := _free_near(d, xc, f, used)
				if oc.x >= 0:
					d.set_ch(oc.x, oc.y, f, ":")
					d.set_opts(oc.x, oc.y, f, {"hazard": "oil"})
		if _rng.randf() < hazard_density:
			var hz: String = ["gas_pipe", "steam_valve", "shock_box", "spike_trap", "caltrops", "tripwire"][_rng.randi_range(0, 5)]
			var zc := _free_wall(d, r, f, used) if hz in ["gas_pipe", "steam_valve", "shock_box"] else _free(d, r, f, used)
			if zc.x >= 0:
				d.set_ch(zc.x, zc.y, f, ":")
				d.set_opts(zc.x, zc.y, f, {"hazard": hz})
	var mid: Vector2i = all_rooms[all_rooms.size() / 2]
	if mid != start_key:
		var wc2 := _free(d, rooms[mid.x][mid.y], mid.x, used)
		d.set_ch(wc2.x, wc2.y, mid.x, weapons[_rng.randi_range(0, weapons.size() - 1)])
	if long and tp.has("boss"):
		var bc2 := _free(d, rooms[far.x][far.y], far.x, used, true)
		d.set_ch(bc2.x, bc2.y, far.x, Registry.char_for("enemy", tp.boss))
		d.set_opts(bc2.x, bc2.y, far.x, {"tag": "s%d" % (sections.size() - 1)})
	var themes := []
	for f in storeys:
		themes.append(tp.theme)
	d.meta = {"name": Lang.later("%s #%d", [tp.name, posmod(seed_, 10000)]), "id": "procgen_%s" % template, "mode": "mission",
		"themes": themes, "reward": reward + difficulty * 200, "objectives": objectives, "radio": radio,
		"waves": waves, "sequential": false, "music": "synth:tension", "combat_music": "synth:combat",
		"opts": d.meta.get("opts", {}), "rots": d.meta.get("rots", {})}
	if long:
		d.meta["areas"] = range(sections.size()).map(func(si: int) -> Dictionary:
			var s: Rect2i = sections[si]
			return {"id": "s%d" % si, "name": _place(tp, si), "rect": [s.position.x, s.position.y, s.end.x - 1, s.end.y - 1], "storey": -1})
	return d


# ------------------------------------------------------------------ sections (the long sizes)

## The parts of the grid that get their own rooms, in the order you go through them: back and forth, row by
## row. A column or row of solid rock stays free between two of them. Ordinary sizes are one section.
static func _sections(size: String, dim: Vector2i) -> Array[Rect2i]:
	if not SECTIONS.has(size):
		return [Rect2i(Vector2i.ZERO, dim)]
	var n: Vector2i = SECTIONS[size]
	var s := Vector2i(dim.x / n.x, dim.y / n.y)
	var out: Array[Rect2i] = []
	for row in n.y:
		for i in n.x:
			var col := i if row % 2 == 0 else n.x - 1 - i
			out.append(Rect2i(col * s.x, row * s.y, s.x - 1, s.y - 1))
	return out


## One corridor from each section to the next, between the two rooms that are closest. Returns the cells
## where they pass through the rock: [{cell, dir (across the doorway), from (section)}].
static func _gates(d: LevelData, sections: Array[Rect2i], rooms: Array, part: Array) -> Array:
	var out := []
	for si in sections.size() - 1:
		var a := Vector2i.ZERO
		var b := Vector2i.ZERO
		var bd := INF
		for i in rooms.size():
			for j in rooms.size():
				if part[i] == si and part[j] == si + 1:
					var ca: Vector2i = (rooms[i] as Rect2i).get_center()
					var cb: Vector2i = (rooms[j] as Rect2i).get_center()
					if Vector2(ca).distance_to(Vector2(cb)) < bd:
						bd = Vector2(ca).distance_to(Vector2(cb))
						a = ca
						b = cb
		var s := sections[si]
		var t := sections[si + 1]
		if s.position.y == t.position.y:               # side by side: straight across, then up or down
			_corridor(d, a, b, 0, 0)
			out.append({"cell": Vector2i(maxi(s.position.x, t.position.x) - 1, a.y), "dir": Vector2i(1, 0), "from": si})
		else:
			_corridor(d, a, b, 0, 1)
			out.append({"cell": Vector2i(a.x, maxi(s.position.y, t.position.y) - 1), "dir": Vector2i(0, 1), "from": si})
	return out


static func _place(tp: Dictionary, si: int) -> String:
	var names: Array = tp.get("places", [])
	return str(names[si]) if si < names.size() else Lang.later("Section %d", si + 1)


# ------------------------------------------------------------------ rooms & corridors

static func _place_rooms(area: Rect2i, want: int) -> Array[Rect2i]:
	var rooms: Array[Rect2i] = []
	for i in 400:
		if rooms.size() >= want:
			break
		var rw := _rng.randi_range(5, 10)
		var rh := _rng.randi_range(5, 9)
		var r := Rect2i(area.position.x + _rng.randi_range(0, area.size.x - rw), area.position.y + _rng.randi_range(0, area.size.y - rh), rw, rh)
		var ok := true
		for o in rooms:
			if o.grow(1).intersects(r):
				ok = false
				break
		if ok:
			rooms.append(r)
	return rooms


static func _carve_room(d: LevelData, r: Rect2i, f: int, floor_ch: String) -> void:
	for y in range(r.position.y + 1, r.end.y - 1):
		for x in range(r.position.x + 1, r.end.x - 1):
			d.set_ch(x, y, f, floor_ch)


## A spanning tree over room centres plus a couple of loops.
static func _connect(d: LevelData, rooms: Array[Rect2i], f: int) -> void:
	if rooms.size() < 2:
		return
	var connected := [0]
	var edges := []
	while connected.size() < rooms.size():
		var best := [-1, -1]
		var bd := INF
		for a in connected:
			for b in rooms.size():
				if connected.has(b):
					continue
				var dd := Vector2(rooms[a].get_center()).distance_to(Vector2(rooms[b].get_center()))
				if dd < bd:
					bd = dd
					best = [a, b]
		connected.append(best[1])
		edges.append(best)
	for i in mini(2, rooms.size() - 2):
		edges.append([_rng.randi_range(0, rooms.size() - 1), _rng.randi_range(0, rooms.size() - 1)])
	for e in edges:
		if e[0] != e[1]:
			_corridor(d, rooms[e[0]].get_center(), rooms[e[1]].get_center(), f)


## An L-shaped corridor. Only solid cells are carved, so holes, shafts and rooms stay as they are.
static func _corridor(d: LevelData, a: Vector2i, b: Vector2i, f: int, first_axis := -1) -> void:
	var x := a.x
	var y := a.y
	var horizontal_first := _rng.randf() < 0.5 if first_axis < 0 else first_axis == 0
	var steps := [[Vector2i(signi(b.x - a.x), 0), absi(b.x - a.x)], [Vector2i(0, signi(b.y - a.y)), absi(b.y - a.y)]]
	if not horizontal_first:
		steps.reverse()
	for s in steps:
		var dir: Vector2i = s[0]
		for i in int(s[1]):
			x += dir.x
			y += dir.y
			if d.ch(x, y, f) == "#":
				d.set_ch(x, y, f, ".")


static func _ring(r: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in range(r.position.x + 1, r.end.x - 1):
		out.append(Vector2i(x, r.position.y))
		out.append(Vector2i(x, r.end.y - 1))
	for y in range(r.position.y + 1, r.end.y - 1):
		out.append(Vector2i(r.position.x, y))
		out.append(Vector2i(r.end.x - 1, y))
	return out


static func _interior(r: Rect2i, c: Vector2i) -> bool:
	return c.x > r.position.x and c.x < r.end.x - 1 and c.y > r.position.y and c.y < r.end.y - 1


## Doors where a corridor broke a room wall and the gap has walls both sides.
static func _doors(d: LevelData, r: Rect2i, f: int) -> Array:
	var out := []
	for c in _ring(r):
		if d.ch(c.x, c.y, f) != ".":
			continue
		var horiz := c.y == r.position.y or c.y == r.end.y - 1
		var a := d.ch(c.x - 1, c.y, f) if horiz else d.ch(c.x, c.y - 1, f)
		var b := d.ch(c.x + 1, c.y, f) if horiz else d.ch(c.x, c.y + 1, f)
		if a == "#" and b == "#":
			d.set_ch(c.x, c.y, f, "D")
			out.append(c)
	return out


## True when a cell sits next to a gap in its room's wall (where a door or corridor will be).
static func _near_opening(d: LevelData, r: Rect2i, c: Vector2i, f: int) -> bool:
	for dv in DIRS:
		var n := c + dv
		if not _interior(r, n) and d.ch(n.x, n.y, f) != "#":
			return true
	return false


# ------------------------------------------------------------------ storey links

## A ramp from storey f up to f + 1 inside one room on f. See the class notes.
static func _link_ramp(d: LevelData, lower: Array, upper: Array, f: int, used: Dictionary) -> bool:
	var order := range(lower.size())
	_shuffle(order)
	for i in order:
		var r: Rect2i = lower[i]
		var dirs := DIRS.duplicate()
		_shuffle(dirs)
		for dv: Vector2i in dirs:
			var perp := Vector2i(dv.y, dv.x)
			for t in 24:
				var p := Vector2i(_rng.randi_range(r.position.x + 1, r.end.x - 2), _rng.randi_range(r.position.y + 1, r.end.y - 2))
				var cells: Array[Vector2i] = [p, p + dv, p + dv * 2, p + dv * 3]
				if not _ramp_fits(d, r, cells, perp, f, used, upper):
					continue
				var r1 := cells[1]
				var r2 := cells[2]
				var land := cells[3]
				var ch: String = RAMP_FOR[dv]
				d.set_ch(r1.x, r1.y, f, ch)
				d.set_ch(r2.x, r2.y, f, ch)
				d.set_ch(r1.x, r1.y, f + 1, "_")
				d.set_ch(r2.x, r2.y, f + 1, "_")
				d.set_ch(land.x, land.y, f + 1, ".")
				for c in cells:
					used[Vector3i(c.x, c.y, f)] = true
				for c in [r1, r2, land]:
					used[Vector3i(c.x, c.y, f + 1)] = true
				# leave the landing sideways so the corridor never crosses the stairwell holes
				var side := land + perp
				if d.ch(side.x, side.y, f + 1) == "_" or side.x <= 0 or side.y <= 0 or side.x >= d.width - 1 or side.y >= d.height - 1:
					side = land - perp
				if d.ch(side.x, side.y, f + 1) == "#":
					d.set_ch(side.x, side.y, f + 1, ".")
				used[Vector3i(side.x, side.y, f + 1)] = true
				_corridor(d, side, _nearest_room(upper, side), f + 1, 0 if dv.y != 0 else 1)
				return true
	return false


static func _ramp_fits(d: LevelData, r: Rect2i, cells: Array[Vector2i], perp: Vector2i, f: int, used: Dictionary, upper: Array) -> bool:
	for c in cells:
		if not _interior(r, c) or d.ch(c.x, c.y, f) != "." or used.has(Vector3i(c.x, c.y, f)) or _near_opening(d, r, c, f):
			return false
	# a free lane beside the ramp, so it never seals the room in half
	var lane := 0
	for s in [perp, -perp]:
		var ok := true
		for c in [cells[0], cells[1], cells[2], cells[3]]:
			var n: Vector2i = c + s
			if not _interior(r, n) or used.has(Vector3i(n.x, n.y, f)):
				ok = false
		if ok:
			lane += 1
	if lane == 0:
		return false
	# storey f + 1: the holes, the landing and a side cell must not land on doors, shafts or the border
	for c in [cells[1], cells[2], cells[3]]:
		if c.x <= 1 or c.y <= 1 or c.x >= d.width - 2 or c.y >= d.height - 2:
			return false
		var up := d.ch(c.x, c.y, f + 1)
		if up == "D" or up == "E" or up == "_" or LevelData.is_ramp(up) or used.has(Vector3i(c.x, c.y, f + 1)):
			return false
	# the holes may only replace solid rock or the middle of an upper room (with a lane beside them),
	# never a corridor: a hole in a corridor would cut that storey in two
	for c in [cells[1], cells[2]]:
		if d.ch(c.x, c.y, f + 1) != "#" and not _in_room_with_lane(upper, cells[1], cells[2], perp):
			return false
	var land := cells[3]
	var side_ok := false
	for s in [perp, -perp]:
		var sc: Vector2i = land + s
		var sch := d.ch(sc.x, sc.y, f + 1)
		if sch != "_" and sch != "E" and sch != "D" and sc.x > 0 and sc.y > 0 and sc.x < d.width - 1 and sc.y < d.height - 1:
			side_ok = true
	if not side_ok:
		return false
	# nothing may stand where the storey above's own ramp holes are
	if f + 2 < d.floors():
		for c in [cells[1], cells[2], cells[3]]:
			if d.ch(c.x, c.y, f + 2) == "_":
				return false
	return true


## An elevator stop from storey f to f + 1, extending an existing column when possible.
static func _link_elevator(d: LevelData, lower: Array, upper: Array, f: int, used: Dictionary, columns: Array[Vector2i]) -> bool:
	for col in columns:
		if d.ch(col.x, col.y, f) == "E" and d.ch(col.x, col.y, f + 1) != "E" and _shaft_ok_above(d, col, f, used):
			_open_shaft(d, col, f, upper, used)
			return true
	var order := range(lower.size())
	_shuffle(order)
	for i in order:
		var r: Rect2i = lower[i]
		for t in 30:
			var c := Vector2i(_rng.randi_range(r.position.x + 1, r.end.x - 2), _rng.randi_range(r.position.y + 1, r.end.y - 2))
			if d.ch(c.x, c.y, f) != "." or used.has(Vector3i(c.x, c.y, f)) or _near_opening(d, r, c, f):
				continue
			if not _shaft_ok_above(d, c, f, used):
				continue
			d.set_ch(c.x, c.y, f, "E")
			used[Vector3i(c.x, c.y, f)] = true
			for dv in DIRS:                 # keep the cells around the shaft clear on this storey
				used[Vector3i(c.x + dv.x, c.y + dv.y, f)] = true
			_open_shaft(d, c, f, upper, used)
			columns.append(c)
			return true
	return false


static func _shaft_ok_above(d: LevelData, c: Vector2i, f: int, used: Dictionary) -> bool:
	if c.x <= 1 or c.y <= 1 or c.x >= d.width - 2 or c.y >= d.height - 2:
		return false
	var up := d.ch(c.x, c.y, f + 1)
	if up == "D" or up == "_" or LevelData.is_ramp(up) or used.has(Vector3i(c.x, c.y, f + 1)):
		return false
	if up != "#" and up != "E" and not _in_upper_room(d, c, f + 1):
		return false                        # never sink a shaft into a corridor
	for dv in DIRS:
		var n := c + dv
		var nc := d.ch(n.x, n.y, f + 1)
		if nc != "_" and nc != "D" and nc != "E" and not used.has(Vector3i(n.x, n.y, f + 1)) and n.x > 0 and n.y > 0 and n.x < d.width - 1 and n.y < d.height - 1:
			return true
	return false


static func _open_shaft(d: LevelData, c: Vector2i, f: int, upper: Array, used: Dictionary) -> void:
	d.set_ch(c.x, c.y, f + 1, "E")
	used[Vector3i(c.x, c.y, f + 1)] = true
	var exit := Vector2i(-1, -1)
	for dv in DIRS:
		var n := c + dv
		var nc := d.ch(n.x, n.y, f + 1)
		if nc == "_" or nc == "D" or nc == "E" or used.has(Vector3i(n.x, n.y, f + 1)) or n.x <= 0 or n.y <= 0 or n.x >= d.width - 1 or n.y >= d.height - 1:
			continue
		if exit.x < 0 or nc == "." or nc == ",":
			exit = n
		if nc == "." or nc == ",":
			break
	if exit.x < 0:
		return
	if d.ch(exit.x, exit.y, f + 1) == "#":
		d.set_ch(exit.x, exit.y, f + 1, ".")
	used[Vector3i(exit.x, exit.y, f + 1)] = true
	for dv in DIRS:                         # the cells around the upper stop stay clear too
		used[Vector3i(c.x + dv.x, c.y + dv.y, f + 1)] = true
	var axis := 0 if exit.y == c.y else 1
	_corridor(d, exit, _nearest_room(upper, exit), f + 1, 1 - axis)


static func _nearest_room(rooms: Array, from: Vector2i) -> Vector2i:
	var best := from
	var bd := INF
	for r: Rect2i in rooms:
		var dd := Vector2(r.get_center()).distance_to(Vector2(from))
		if dd < bd:
			bd = dd
			best = r.get_center()
	return best


static func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t


# ------------------------------------------------------------------ distances (across storeys)

static func _bfs3(d: LevelData, from: Vector3i) -> Dictionary:
	var dist := {from: 0}
	var q := [from]
	while not q.is_empty():
		var c: Vector3i = q.pop_front()
		var ch := d.ch(c.x, c.y, c.z)
		var nbrs: Array[Vector3i] = []
		for dv in DIRS:
			nbrs.append(Vector3i(c.x + dv.x, c.y + dv.y, c.z))
		var climbs := false
		if LevelData.is_ramp(ch):
			var rd: Vector2i = LevelData.RAMP_DIR[ch]
			if d.ch(c.x - rd.x, c.y - rd.y, c.z) == ch:
				nbrs.append(Vector3i(c.x + rd.x, c.y + rd.y, c.z + 1))
				climbs = true
		if ch == "E":
			nbrs.append(Vector3i(c.x, c.y, c.z + 1))
			nbrs.append(Vector3i(c.x, c.y, c.z - 1))
		for n in nbrs:
			if dist.has(n) or not d.inside(n.x, n.y, n.z):
				continue
			var nc := d.ch(n.x, n.y, n.z)
			if nc == "#" or LevelData.is_void(nc):
				continue
			if n.z != c.z and not (nc == "E" and ch == "E") and not climbs:
				continue
			dist[n] = int(dist[c]) + 1
			q.append(n)
	return dist


# ------------------------------------------------------------------ cell picking

## A free interior cell of a room (away from doors); `open` keeps it off the walls too.
static func _free(d: LevelData, r: Rect2i, f: int, used: Dictionary, open := false) -> Vector2i:
	var pad := 2 if open and r.size.x > 5 and r.size.y > 5 else 1
	for i in 60:
		var c := Vector2i(_rng.randi_range(r.position.x + pad, r.end.x - 1 - pad), _rng.randi_range(r.position.y + pad, r.end.y - 1 - pad))
		var ch := d.ch(c.x, c.y, f)
		if (ch == "." or ch == ",") and not used.has(Vector3i(c.x, c.y, f)) and not _next_to_door(d, c, f):
			used[Vector3i(c.x, c.y, f)] = true
			return c
	for y in range(r.position.y + 1, r.end.y - 1):
		for x in range(r.position.x + 1, r.end.x - 1):
			if (d.ch(x, y, f) == "." or d.ch(x, y, f) == ",") and not used.has(Vector3i(x, y, f)) and not _next_to_door(d, Vector2i(x, y), f):
				used[Vector3i(x, y, f)] = true
				return Vector2i(x, y)
	# the room is full: replace something nobody will miss, never a card, a door, a ramp or the exit
	var inside: Array = [r.get_center()]
	for y in range(r.position.y + 1, r.end.y - 1):
		for x in range(r.position.x + 1, r.end.x - 1):
			inside.append(Vector2i(x, y))
	for c: Vector2i in inside:
		var ch := d.ch(c.x, c.y, f)
		if not (ch in KEEP or d.blocks(c.x, c.y, f) or LevelData.is_door(ch) or LevelData.is_ramp(ch) or LevelData.is_void(ch)):
			return c
	return r.get_center()


## A free cell against a room wall (for crates and wall fixtures), or (-1, -1).
static func _free_wall(d: LevelData, r: Rect2i, f: int, used: Dictionary) -> Vector2i:
	for i in 30:
		var c := _free(d, r, f, used)
		var walls := 0
		for dv in DIRS:
			if d.ch(c.x + dv.x, c.y + dv.y, f) == "#":
				walls += 1
		if walls >= 1:
			return c
		used.erase(Vector3i(c.x, c.y, f))
	return Vector2i(-1, -1)


static func _free_near(d: LevelData, c: Vector2i, f: int, used: Dictionary) -> Vector2i:
	for dv in DIRS:
		var n := c + dv
		if (d.ch(n.x, n.y, f) == "." or d.ch(n.x, n.y, f) == ",") and not used.has(Vector3i(n.x, n.y, f)) and not _next_to_door(d, n, f):
			used[Vector3i(n.x, n.y, f)] = true
			return n
	return Vector2i(-1, -1)


## Next to a door, a ramp, a shaft or a stairwell hole: keep those approaches clear.
static func _next_to_door(d: LevelData, c: Vector2i, f: int) -> bool:
	for dv in DIRS:
		var ch := d.ch(c.x + dv.x, c.y + dv.y, f)
		if LevelData.is_door(ch) or LevelData.is_ramp(ch) or ch == "E" or ch == "_":
			return true
	return false


static func _facing(from: Vector2i, to: Vector2i) -> int:
	var dd := to - from
	if absi(dd.x) > absi(dd.y):
		return 1 if dd.x > 0 else 3
	return 2 if dd.y > 0 else 0


static func _in_room_with_lane(upper: Array, a: Vector2i, b: Vector2i, perp: Vector2i) -> bool:
	for r: Rect2i in upper:
		if _interior(r, a) and _interior(r, b):
			for s in [perp, -perp]:
				if _interior(r, a + s) and _interior(r, b + s):
					return true
	return false


## True when a cell is surrounded by open floor (the middle of a room, not a 1-wide corridor).
static func _in_upper_room(d: LevelData, c: Vector2i, f: int) -> bool:
	var open := 0
	for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
		var ch := d.ch(c.x + dv.x, c.y + dv.y, f)
		if ch != "#" and ch != "_":
			open += 1
	return open >= 7
