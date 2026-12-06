class_name ProcGen
extends RefCounted
## Procedural levels (BERT-FORGE §10.7): the same grid + sidecar data as hand-made levels, built
## from a seed and a template, so procedural jobs use exactly the same loader, editor and
## validation. Rooms are scattered, joined by a spanning tree of corridors (plus a few loops),
## doors go where corridors break room walls, then the template places its objectives, enemies,
## cover, pickups, lights and hazards. The same seed always gives the same level.
##   ProcGen.generate("rescue", 1234, "medium", {"difficulty": 1, "hazards": 0.3})

const TEMPLATES := {
	"warehouse": {"name": "Warehouse Sweep", "theme": "warehouse", "yards": 0.35, "crates": 4,
		"enemies": ["trooper", "gunner", "brute", "skitter", "marksman"]},
	"rescue": {"name": "Rescue", "theme": "facility", "yards": 0.1, "crates": 2,
		"enemies": ["trooper", "gunner", "skitter", "marksman"]},
	"hack_and_hold": {"name": "Hack and Hold", "theme": "facility", "yards": 0.15, "crates": 2,
		"enemies": ["trooper", "gunner", "brute"]},
	"sabotage": {"name": "Sabotage", "theme": "warehouse", "yards": 0.25, "crates": 3,
		"enemies": ["trooper", "gunner", "marksman", "sentry", "brute"]},
}
const SIZES := {"small": Vector2i(24, 18), "medium": Vector2i(32, 24), "large": Vector2i(42, 30)}
const ROOMS := {"small": 6, "medium": 9, "large": 13}

static var _rng: RandomNumberGenerator


## A validated level. Tries a few nearby seeds if one comes out broken (rare).
static func generate(template: String, seed: int, size := "medium", opts := {}) -> LevelData:
	if template == "" or template == "random" or not TEMPLATES.has(template):
		template = TEMPLATES.keys()[posmod(seed, TEMPLATES.size())]
	if not SIZES.has(size):
		size = "medium"
	var d: LevelData = null
	for attempt in 8:
		d = _build(template, seed + attempt * 7919, size, opts)
		var errors := LevelValidator.check(d).filter(func(i: Dictionary) -> bool: return i.level == "error" or i.text.contains("can't be reached"))
		if errors.is_empty():
			break
	d.meta.procgen = {"template": template, "seed": seed, "size": size}
	return d


static func _build(template: String, seed: int, size: String, opts: Dictionary) -> LevelData:
	_rng = RandomNumberGenerator.new()
	_rng.seed = seed
	var tp: Dictionary = TEMPLATES[template]
	var dim: Vector2i = SIZES[size]
	var d := LevelData.blank(dim.x, dim.y, 1)
	for y in dim.y:
		for x in dim.x:
			d.set_ch(x, y, 0, "#")
	var difficulty := int(opts.get("difficulty", 1))
	var hazard_density := float(opts.get("hazards", 0.3))
	# --- rooms
	var rooms: Array[Rect2i] = []
	var want := int(ROOMS[size])
	for i in 400:
		if rooms.size() >= want:
			break
		var rw := _rng.randi_range(5, 10)
		var rh := _rng.randi_range(5, 9)
		var r := Rect2i(_rng.randi_range(0, dim.x - rw), _rng.randi_range(0, dim.y - rh), rw, rh)
		var ok := true
		for o in rooms:
			if o.grow(1).intersects(r):
				ok = false
				break
		if ok:
			rooms.append(r)
	var yards := {}
	for i in rooms.size():
		var r := rooms[i]
		var yard := i > 0 and _rng.randf() < float(tp.yards)
		yards[i] = yard
		for y in range(r.position.y + 1, r.end.y - 1):
			for x in range(r.position.x + 1, r.end.x - 1):
				d.set_ch(x, y, 0, "," if yard else ".")
	# --- corridors: a spanning tree over room centres, plus a couple of loops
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
			_corridor(d, rooms[e[0]].get_center(), rooms[e[1]].get_center())
	# outer border stays solid
	for x in dim.x:
		d.set_ch(x, 0, 0, "#")
		d.set_ch(x, dim.y - 1, 0, "#")
	for y in dim.y:
		d.set_ch(0, y, 0, "#")
		d.set_ch(dim.x - 1, y, 0, "#")
	# --- doors where a corridor breaks a room wall (walls on both sides of the gap)
	var room_doors := {}
	for i in rooms.size():
		room_doors[i] = []
		var r := rooms[i]
		for c in _ring(r):
			if d.ch(c.x, c.y, 0) == "#":
				continue
			var horiz := c.y == r.position.y or c.y == r.end.y - 1
			var a := d.ch(c.x - 1, c.y, 0) if horiz else d.ch(c.x, c.y - 1, 0)
			var b := d.ch(c.x + 1, c.y, 0) if horiz else d.ch(c.x, c.y + 1, 0)
			if a == "#" and b == "#":
				d.set_ch(c.x, c.y, 0, "D")
				room_doors[i].append(c)
	# --- start and exit: the corner-most room, and the room furthest from it on foot
	var start := 0
	for i in rooms.size():
		if rooms[i].position.x + rooms[i].position.y < rooms[start].position.x + rooms[start].position.y:
			start = i
	var dist := _bfs(d, rooms[start].get_center())
	var far := start
	for i in rooms.size():
		if dist.get(rooms[i].get_center(), -1) > dist.get(rooms[far].get_center(), -1):
			far = i
	var used := {}
	var s_cell := _free(d, rooms[start], used)
	d.set_ch(s_cell.x, s_cell.y, 0, "S")
	d.set_rot(s_cell.x, s_cell.y, 0, _facing(s_cell, rooms[far].get_center()))
	var objectives := []
	var radio := []
	var waves := {}
	var exit_room := far
	var lock_room := far
	var reward: int = {"small": 500, "medium": 800, "large": 1200}[size]
	match template:
		"warehouse":
			objectives = [{"type": "exterminate", "id": "sweep", "text": "Clear the warehouse"}, {"type": "reach", "id": "exit", "stage": 1}]
			radio = [{"on": "start", "lines": [["Control", "Warehouse sweep. Nothing walks out of there but you."]]},
				{"on": "objective:sweep", "lines": [["Control", "Clean. Get to the exit."]]}]
		"rescue":
			exit_room = start
			for k in _rng.randi_range(1, 3):
				var hc := _free(d, rooms[far], used)
				d.set_ch(hc.x, hc.y, 0, "H")
				d.set_opts(hc.x, hc.y, 0, {"npc": "scientist"})
			objectives = [{"type": "escort", "id": "evac", "text": "Bring the hostages back to the entrance", "watch": true},
				{"type": "exterminate", "id": "clear", "optional": true, "text": "Clear the hostiles (optional)"}]
			radio = [{"on": "start", "lines": [["Control", "Hostages in the far rooms. Free them and walk them back out."]]},
				{"on": "objective:evac", "lines": [["Control", "Everyone's out. Good work."]]}]
		"hack_and_hold":
			var big := _biggest(rooms, [start])
			var tc := _free(d, rooms[big], used, true)
			d.set_ch(tc.x, tc.y, 0, "%")
			d.set_opts(tc.x, tc.y, 0, {"tag": "uplink"})
			var by_dist := range(rooms.size())
			by_dist.sort_custom(func(a: int, b: int) -> bool: return rooms[a].get_center().distance_to(tc) > rooms[b].get_center().distance_to(tc))
			for k in mini(3, by_dist.size()):
				if by_dist[k] == start:
					continue
				var wc := _free(d, rooms[by_dist[k]], used)
				d.set_ch(wc.x, wc.y, 0, "W")
			waves = {"a": {"count": 3 + difficulty, "kinds": tp.enemies.slice(0, 3)}, "b": {"count": 4 + difficulty, "kinds": tp.enemies}}
			objectives = [{"type": "defend", "id": "uplink", "tag": "uplink", "time": 35.0 + difficulty * 10.0, "waves": ["a", "b"], "wave_every": 12.0, "max_waves": 3},
				{"type": "reach", "id": "exit", "stage": 1}]
			radio = [{"on": "start", "lines": [["Control", "The uplink terminal is in the big room. Start the upload and hold it."]]},
				{"on": "hack_start", "lines": [["Control", "Upload running. Stay close, they'll come for it."]]}]
		"sabotage":
			var targets := 0
			var order := range(rooms.size())
			order.sort_custom(func(a: int, b: int) -> bool: return dist.get(rooms[a].get_center(), 0) > dist.get(rooms[b].get_center(), 0))
			for i in order:
				if i == start or targets >= 3:
					continue
				var kc := _free(d, rooms[i], used, true)
				d.set_ch(kc.x, kc.y, 0, "K")
				d.set_opts(kc.x, kc.y, 0, {"tag": "target", "hp": 220 + difficulty * 60})
				targets += 1
			objectives = [{"type": "destroy", "id": "targets", "tag": "target", "text": "Destroy the generators"}, {"type": "reach", "id": "exit", "stage": 1}]
			radio = [{"on": "start", "lines": [["Control", "Generators somewhere in the deep rooms. Explosives work best."]]}]
	var x_cell := _free(d, rooms[exit_room], used)
	d.set_ch(x_cell.x, x_cell.y, 0, "X")
	# --- a locked door on the far room with its keycard elsewhere, sometimes
	if rooms.size() > 3 and _rng.randf() < 0.45 and (room_doors[lock_room] as Array).size() == 1 and lock_room != start:
		var door: Vector2i = room_doors[lock_room][0]
		d.set_ch(door.x, door.y, 0, "1")
		var key_room := _rng.randi_range(0, rooms.size() - 1)
		var guard := 0
		while (key_room == lock_room or key_room == start) and guard < 20:
			key_room = _rng.randi_range(0, rooms.size() - 1)
			guard += 1
		var kc2 := _free(d, rooms[key_room], used)
		d.set_ch(kc2.x, kc2.y, 0, "!")
		radio.append({"on": "start", "delay": 4.0, "lines": [["Control", "One door's on a red lock. The keycard is in there somewhere."]]})
	# --- enemies, cover, lights, crates, pickups, hazards per room
	var pool: Array = tp.enemies
	var weapons := ["G", "M", "Q", "A", "C", "F"]
	for i in rooms.size():
		var r := rooms[i]
		var area := (r.size.x - 2) * (r.size.y - 2)
		if not yards[i]:
			var lc := Vector2i(r.get_center())
			if d.ch(lc.x, lc.y, 0) == ".":
				d.set_ch(lc.x, lc.y, 0, "l")
				used[lc] = true
		if area >= 20:
			for k in _rng.randi_range(1, 2):
				var cc := _free(d, r, used, true)
				d.set_ch(cc.x, cc.y, 0, "=")
				d.set_rot(cc.x, cc.y, 0, _rng.randi_range(0, 1))
		for k in _rng.randi_range(0, int(tp.crates)):
			var bc := _free_wall(d, r, used)
			if bc.x >= 0:
				d.set_ch(bc.x, bc.y, 0, "b")
		if i == start:
			continue
		var n := clampi(int(area / 14.0) + difficulty + _rng.randi_range(-1, 1), 1, 6)
		for k in n:
			var ec := _free(d, r, used)
			var kind: String = pool[_rng.randi_range(0, pool.size() - 1)]
			if kind == "marksman" and area < 25:
				kind = pool[0]
			var ch := Registry.char_for("enemy", kind)
			if ch == "":
				continue
			d.set_ch(ec.x, ec.y, 0, ch)
			d.set_rot(ec.x, ec.y, 0, _rng.randi_range(0, 3))
		if _rng.randf() < 0.4:
			var hc2 := _free(d, r, used)
			d.set_ch(hc2.x, hc2.y, 0, "h")
		if _rng.randf() < 0.45:
			var ac := _free(d, r, used)
			d.set_ch(ac.x, ac.y, 0, ["a", "s", "c", "*"][_rng.randi_range(0, 3)])
		if _rng.randf() < 0.3:
			var xc := _free(d, r, used)
			d.set_ch(xc.x, xc.y, 0, "x")
			if _rng.randf() < hazard_density * 2.0:
				var oc := _free_near(d, xc, used)
				if oc.x >= 0:
					d.set_ch(oc.x, oc.y, 0, ":")
					d.set_opts(oc.x, oc.y, 0, {"hazard": "oil"})
		if _rng.randf() < hazard_density:
			var hz: String = ["gas_pipe", "steam_valve", "shock_box", "spike_trap", "caltrops", "tripwire"][_rng.randi_range(0, 5)]
			var zc := _free_wall(d, r, used) if hz in ["gas_pipe", "steam_valve", "shock_box"] else _free(d, r, used)
			if zc.x >= 0:
				d.set_ch(zc.x, zc.y, 0, ":")
				d.set_opts(zc.x, zc.y, 0, {"hazard": hz})
	var mid := rooms.size() / 2
	if mid != start:
		var wc2 := _free(d, rooms[mid], used)
		d.set_ch(wc2.x, wc2.y, 0, weapons[_rng.randi_range(0, weapons.size() - 1)])
	d.meta = {"name": "%s #%d" % [tp.name, posmod(seed, 10000)], "id": "procgen_%s" % template, "mode": "mission",
		"themes": [tp.theme], "reward": reward + difficulty * 200, "objectives": objectives, "radio": radio,
		"waves": waves, "sequential": false, "music": "synth:tension", "combat_music": "synth:combat",
		"opts": d.meta.get("opts", {}), "rots": d.meta.get("rots", {})}
	return d


static func _corridor(d: LevelData, a: Vector2i, b: Vector2i) -> void:
	var x := a.x
	var y := a.y
	var horizontal_first := _rng.randf() < 0.5
	var steps := [[Vector2i(signi(b.x - a.x), 0), absi(b.x - a.x)], [Vector2i(0, signi(b.y - a.y)), absi(b.y - a.y)]]
	if not horizontal_first:
		steps.reverse()
	for s in steps:
		var dir: Vector2i = s[0]
		for i in int(s[1]):
			x += dir.x
			y += dir.y
			if d.ch(x, y, 0) == "#":
				d.set_ch(x, y, 0, ".")


static func _ring(r: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in range(r.position.x + 1, r.end.x - 1):
		out.append(Vector2i(x, r.position.y))
		out.append(Vector2i(x, r.end.y - 1))
	for y in range(r.position.y + 1, r.end.y - 1):
		out.append(Vector2i(r.position.x, y))
		out.append(Vector2i(r.end.x - 1, y))
	return out


static func _bfs(d: LevelData, from: Vector2i) -> Dictionary:
	var dist := {from: 0}
	var q := [from]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for n in [c + Vector2i.RIGHT, c + Vector2i.LEFT, c + Vector2i.UP, c + Vector2i.DOWN]:
			if dist.has(n) or not d.inside(n.x, n.y, 0) or d.ch(n.x, n.y, 0) == "#":
				continue
			dist[n] = int(dist[c]) + 1
			q.append(n)
	return dist


## A free interior cell of a room (away from doors); `open` keeps it off the walls too.
static func _free(d: LevelData, r: Rect2i, used: Dictionary, open := false) -> Vector2i:
	var pad := 2 if open and r.size.x > 5 and r.size.y > 5 else 1
	for i in 60:
		var c := Vector2i(_rng.randi_range(r.position.x + pad, r.end.x - 1 - pad), _rng.randi_range(r.position.y + pad, r.end.y - 1 - pad))
		var ch := d.ch(c.x, c.y, 0)
		if (ch == "." or ch == ",") and not used.has(c) and not _next_to_door(d, c):
			used[c] = true
			return c
	for y in range(r.position.y + 1, r.end.y - 1):
		for x in range(r.position.x + 1, r.end.x - 1):
			var c := Vector2i(x, y)
			if (d.ch(x, y, 0) == "." or d.ch(x, y, 0) == ",") and not used.has(c):
				used[c] = true
				return c
	return Vector2i(r.get_center())


## A free cell against a room wall (for crates and wall fixtures), or (-1, -1).
static func _free_wall(d: LevelData, r: Rect2i, used: Dictionary) -> Vector2i:
	for i in 30:
		var c := _free(d, r, used)
		var walls := 0
		for n in [c + Vector2i.RIGHT, c + Vector2i.LEFT, c + Vector2i.UP, c + Vector2i.DOWN]:
			if d.ch(n.x, n.y, 0) == "#":
				walls += 1
		if walls >= 1:
			return c
		used.erase(c)
	return Vector2i(-1, -1)


static func _free_near(d: LevelData, c: Vector2i, used: Dictionary) -> Vector2i:
	for n in [c + Vector2i.RIGHT, c + Vector2i.LEFT, c + Vector2i.UP, c + Vector2i.DOWN]:
		if (d.ch(n.x, n.y, 0) == "." or d.ch(n.x, n.y, 0) == ",") and not used.has(n):
			used[n] = true
			return n
	return Vector2i(-1, -1)


static func _next_to_door(d: LevelData, c: Vector2i) -> bool:
	for n in [c + Vector2i.RIGHT, c + Vector2i.LEFT, c + Vector2i.UP, c + Vector2i.DOWN]:
		if LevelData.is_door(d.ch(n.x, n.y, 0)):
			return true
	return false


static func _biggest(rooms: Array[Rect2i], skip: Array) -> int:
	var best := 0
	var ba := -1
	for i in rooms.size():
		if skip.has(i):
			continue
		var a := rooms[i].get_area()
		if a > ba:
			ba = a
			best = i
	return best


static func _facing(from: Vector2i, to: Vector2i) -> int:
	var d := to - from
	if absi(d.x) > absi(d.y):
		return 1 if d.x > 0 else 3
	return 2 if d.y > 0 else 0
