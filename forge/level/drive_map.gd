class_name DriveMap
extends RefCounted
## Where wheels can go on a level's ground floor (BERT-FORGE §4.14): which cells are open and even enough, what it costs to
## cross them, and the way from one to another, along the roads where that's quicker. Wilds.park() puts vehicles on it, the
## level check looks whether they can get away, and bots drive by it.

const OPEN := ",'SRBWPOh+as*c;"
const STEEP := 1.9                 # a cell that goes up by more than this is a wall to them
const AHEAD := 5                   # cells there have to be free in front of one that's parked

var data: LevelData
var land: Land
var w := 0
var h := 0
var cost := PackedFloat32Array()   # 0: nobody drives there
var region := PackedInt32Array()   # open cells that hang together have the same number
var main := 0                      # the largest of these
var _way: AStarGrid2D


func _init(d: LevelData, lie: Land = null) -> void:
	data = d
	land = lie
	w = d.width
	h = d.height
	cost.resize(w * h)
	var rows: Array = d.storeys[0]
	for y in h:
		var row: String = rows[y]
		for x in w:
			var c := row[x]
			if not OPEN.contains(c):
				continue
			var up := land.rise_in(x, y) if land else 0.0
			if up > STEEP:
				continue
			cost[y * w + x] = (1.0 + up * up * 0.6) * (4.0 if c == "'" else 1.0)
	_stand_in_it()
	_edges()
	_regions()


## What stands on it. A trunk at the corner of a cell leaves room beside it; anything in the middle of one doesn't.
func _stand_in_it() -> void:
	for p: Dictionary in data.meta.get("props", []):
		var row: Dictionary = Registry.prop(str(p.get("prop", "")))
		var pos: Array = p.get("pos", [])
		if row.is_empty() or pos.size() < 3 or float(pos[1]) > 2.5 or row.has("vehicle") or row.get("collide", true) != true:
			continue
		var at := Vector2(float(pos[0]), float(pos[2])) / LevelData.CELL
		var body: Array = row.get("body", row.get("box", [1.2, 1.0, 1.2]))
		var r := maxf(float(body[0]), float(body[2])) * 0.5 / LevelData.CELL
		if at.distance_to(at.round()) + r < 0.36:
			for c: Vector2i in [Vector2i(at.round()), Vector2i(at.round()) - Vector2i(1, 0), Vector2i(at.round()) - Vector2i(0, 1), Vector2i(at.round()) - Vector2i.ONE]:
				if inside(c) and cost[c.y * w + c.x] > 0.0:
					cost[c.y * w + c.x] += 2.5
			continue
		for y in range(floori(at.y - r), floori(at.y + r) + 1):
			for x in range(floori(at.x - r), floori(at.x + r) + 1):
				if inside(Vector2i(x, y)):
					cost[y * w + x] = 0.0


## Rather not along a wall, and gladly on a road.
func _edges() -> void:
	var was := cost.duplicate()
	for y in h:
		for x in w:
			var i := y * w + x
			if was[i] <= 0.0:
				continue
			var tight := x == 0 or y == 0 or x == w - 1 or y == h - 1 or was[i - 1] <= 0.0 or was[i + 1] <= 0.0 or was[i - w] <= 0.0 or was[i + w] <= 0.0
			if tight:
				cost[i] += 2.0
			if land and land.road[i]:
				cost[i] *= 0.45


func _regions() -> void:
	region.resize(w * h)
	var sizes := [0]
	for start in w * h:
		if cost[start] <= 0.0 or region[start] > 0:
			continue
		var id := sizes.size()
		var n := 0
		var todo := PackedInt32Array([start])
		region[start] = id
		while not todo.is_empty():
			var i := todo[todo.size() - 1]
			todo.remove_at(todo.size() - 1)
			n += 1
			var x := i % w
			for j: int in [i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1, i - w, i + w]:
				if j >= 0 and j < w * h and cost[j] > 0.0 and region[j] == 0:
					region[j] = id
					todo.append(j)
		sizes.append(n)
	for id in sizes.size():
		if sizes[id] > sizes[main]:
			main = id


func inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < w and c.y < h


func can(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < w and y < h and cost[y * w + x] > 0.0


## Is this cell part of the open country, and not of a yard with a gate that's too narrow?
func gets_away(x: int, y: int) -> bool:
	return can(x, y) and region[y * w + x] == main


func cost_at(p: Vector3) -> float:
	var c := cell(p)
	return cost[c.y * w + c.x] if inside(c) else 0.0


## Is there nothing in the way between two places, for something as wide as a car?
func clear(a: Vector3, b: Vector3) -> bool:
	var d := Vector2(b.x - a.x, b.z - a.z)
	var side := Vector2(-d.y, d.x).normalized() * 1.0
	var n := maxi(int(d.length() / 1.2), 1)
	for i in n + 1:
		var at := Vector2(a.x, a.z) + d * (float(i) / n)
		for s: float in [-1.0, 1.0]:
			var q := (at + side * s) / LevelData.CELL
			if not can(floori(q.x), floori(q.y)):
				return false
	return true


static func cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / LevelData.CELL), floori(p.z / LevelData.CELL))


## The nearest cell to a place that wheels get to, (-1, -1) if there's none so near.
func near(p: Vector3, reach := 6) -> Vector2i:
	var c := cell(p)
	var best := Vector2i(-1, -1)
	var far := INF
	for y in range(c.y - reach, c.y + reach + 1):
		for x in range(c.x - reach, c.x + reach + 1):
			if gets_away(x, y):
				var d := Vector2(x + 0.5, y + 0.5).distance_squared_to(Vector2(p.x, p.z) / LevelData.CELL)
				if d < far:
					far = d
					best = Vector2i(x, y)
	return best


## From one place to another over the ground, or as near to it as wheels get. Empty: not at all.
func way(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var a := near(from, 3)
	var b := near(to, 10)
	if a.x < 0 or b.x < 0 or a == b:
		return out
	if _way == null:
		_way = AStarGrid2D.new()
		_way.region = Rect2i(0, 0, w, h)
		_way.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_way.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		_way.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		_way.update()
		for y in h:
			for x in w:
				var c := cost[y * w + x]
				if c <= 0.0:
					_way.set_point_solid(Vector2i(x, y))
				elif c != 1.0:
					_way.set_point_weight_scale(Vector2i(x, y), c)
	for c: Vector2i in _way.get_id_path(a, b):
		out.append(LevelData.cell_center(c.x, c.y, 0))
	return out


## So many places to leave a vehicle: near the places people go to and along the roads, on level ground, with a way out.
## [{at: cell, yaw, road}]; the same dice give the same ones.
func parking(rng: RandomNumberGenerator, count: int) -> Array:
	var out := []
	var rects: Array = (data.meta.get("areas", []) as Array).filter(func(a: Dictionary) -> bool: return (a.get("rect", []) as Array).size() == 4)
	for i in range(rects.size() - 1, 0, -1):        # shuffled by our own dice
		var k := rng.randi() % (i + 1)
		var t: Variant = rects[i]
		rects[i] = rects[k]
		rects[k] = t
	var taken := {}
	for c: String in ["O", "S"]:
		for m in data.find_all(c):
			if m.z == 0:
				taken[Vector2i(m.x, m.y)] = true
	for tries in count * 60:
		if out.size() >= count:
			break
		var c: Vector2i
		if tries < rects.size() * 6 and out.size() < count * 0.55:
			var r: Array = rects[tries % rects.size()].rect
			var x0 := int(r[0]) - 4
			var y0 := int(r[1]) - 4
			c = Vector2i(rng.randi_range(x0, int(r[2]) + 4), rng.randi_range(y0, int(r[3]) + 4))
			if tries % rects.size() < out.size() and out.any(func(o: Dictionary) -> bool: return Rect2i(x0, y0, int(r[2]) - x0 + 5, int(r[3]) - y0 + 5).has_point(o.at)):
				continue
		else:
			c = Vector2i(rng.randi_range(4, w - 5), rng.randi_range(4, h - 5))
			if land and not land.road.is_empty() and _to_road(c) > 3:
				continue
		if not _room(c, taken) or out.any(func(o: Dictionary) -> bool: return (o.at as Vector2i).distance_to(c) < maxf(w * 0.045, 6.0)):
			continue
		var best := -1
		var run := AHEAD - 1
		for q in 4:
			var v: Vector2i = [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 0)][(q + c.x) % 4]
			var n := 0
			while n < 14 and gets_away(c.x + v.x * (n + 1), c.y + v.y * (n + 1)):
				n += 1
			if n > run:
				run = n
				best = (q + c.x) % 4
		if best >= 0:
			out.append({"at": c, "yaw": best * 90.0 + rng.randf_range(-9.0, 9.0), "road": _to_road(c)})
	return out


## Nine free cells, nearly level, and not in the middle of a road.
func _room(c: Vector2i, taken: Dictionary) -> bool:
	if c.x < 3 or c.y < 3 or c.x > w - 4 or c.y > h - 4 or land and land.road[c.y * w + c.x]:
		return false
	for y in range(c.y - 1, c.y + 2):
		for x in range(c.x - 1, c.x + 2):
			if not gets_away(x, y) or data.ch(x, y, 0) == "'" or taken.has(Vector2i(x, y)) or land and land.rise_in(x, y) > 0.7:
				return false
			if fmod(cost[y * w + x], 1.0) == 0.5 or cost[y * w + x] > 4.4:             # a tree in the corner of it
				return false
	return true


## Cells to the nearest road, 99 if there's none about.
func _to_road(c: Vector2i) -> int:
	if land == null:
		return 99
	for r in range(0, 8):
		for y in range(maxi(c.y - r, 0), mini(c.y + r + 1, h)):
			for x in range(maxi(c.x - r, 0), mini(c.x + r + 1, w)):
				if land.road[y * w + x]:
					return r
	return 99


## The vehicles of a level that couldn't go anywhere. Texts for the level check.
static func problems(d: LevelData) -> Array:
	var out := []
	var map: DriveMap = null
	for p: Dictionary in d.meta.get("props", []):
		var id := str(p.get("prop", ""))
		if not Registry.vehicles.has(id) or Registry.vehicle(id).get("flies", false) == true:       # a pod goes anywhere
			continue
		if map == null:
			map = DriveMap.new(d, Land.of(d))
			for v: String in Registry.vehicles:
				out.append_array(Vehicle.problems(v))
		var c := cell(Vector3(float(p.pos[0]), 0, float(p.pos[2])))
		if float(p.pos[1]) > 2.0:
			out.append("The %s at (%d, %d) isn't on the ground: it can only drive where a level is on its lowest floor." % [Registry.vehicle(id).get("name", id), c.x, c.y])
		elif map.near(Vector3(float(p.pos[0]), 0, float(p.pos[2])), 1).x < 0:
			out.append("The %s at (%d, %d) can't get away from there: it needs open ground (,) that goes on." % [Registry.vehicle(id).get("name", id), c.x, c.y])
	return out
