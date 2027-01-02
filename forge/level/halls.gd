class_name Halls
extends RefCounted
## The rooms and tunnels inside something big out in space (BERT-FORGE §10.19): boxes that run into each other. They're what is
## carved out of a hull (HullKit, "halls"), what the map of it shows (HallMap), and how a drone, or a player who asks, gets from
## one of them to another. Where two overlap there's a gap to fly through; a SpaceDoor in it can be shut.

const EPS := 0.02
const GAP := 1.6                   # metres: less than that is no way through
const DOOR_NEAR := 9.0             # a door that close to a gap is the door of it

var all: Array[Dictionary] = []    # {"id", "name", "box": AABB, "row"}
var gaps: Array[Dictionary] = []   # {"a", "b": which two, "at": its middle, "box": AABB, "door": SpaceDoor or null}
var known := {}                    # which of them somebody has been in: {index: true}
var _of: Array[PackedInt32Array] = []      # the gaps of each


func add(row: Dictionary, box: AABB) -> void:
	all.append({"id": str(row.get("id", all.size())), "name": str(row.get("name", "")), "box": box, "row": row})


## Once all of them are there.
func join() -> void:
	gaps.clear()
	_of.clear()
	for i in all.size():
		_of.append(PackedInt32Array())
	for i in all.size():
		for j in range(i + 1, all.size()):
			var b := (all[i].box as AABB).intersection(all[j].box)
			if b.size.x < GAP or b.size.y < GAP or b.size.z < GAP:
				continue
			_of[i].append(gaps.size())
			_of[j].append(gaps.size())
			gaps.append({"a": i, "b": j, "at": b.get_center(), "box": b, "door": null})


## Which gap is shut when this door is: the one it stands in, or next to.
func hang(d: SpaceDoor) -> void:
	var best := -1
	var near := DOOR_NEAR
	for i in gaps.size():
		var b: AABB = gaps[i].box
		var far := d.position.distance_to(d.position.clamp(b.position, b.end))
		if far < near:
			near = far
			best = i
	if best >= 0:
		gaps[best].door = d


func find(id: String) -> int:
	for i in all.size():
		if all[i].id == id:
			return i
	return -1


## Which of them a place is in, the smallest if there are several; -1 for none. `grow`: metres it may be off.
func at(p: Vector3, grow := 0.0) -> int:
	var best := -1
	var big := INF
	for i in all.size():
		var b: AABB = all[i].box
		if b.grow(grow).has_point(p) and b.get_volume() < big:
			big = b.get_volume()
			best = i
	return best


## Somebody is here. True: nobody had been before.
func visit(p: Vector3) -> bool:
	var i := at(p)
	if i < 0 or known.has(i):
		return false
	known[i] = true
	return true


## What a checkpoint keeps of that.
func names_known() -> Array:
	return known.keys().map(func(i: int) -> String: return all[i].id)


func know(ids: Array) -> void:
	known = {}
	for id: Variant in ids:
		if find(str(id)) >= 0:
			known[find(str(id))] = true


## What the hall a place is in is called, "" if it has no name.
func name_at(p: Vector3) -> String:
	var i := at(p, 2.0)
	return str(all[i].name) if i >= 0 else ""


func has(p: Vector3) -> bool:
	return at(p) >= 0


## Those one can fly into from this one.
func beside(i: int) -> Array[int]:
	var out: Array[int] = []
	for g in _of[i]:
		out.append(int(gaps[g].b) if gaps[g].a == i else int(gaps[g].a))
	return out


static func shut(g: Dictionary) -> bool:
	return is_instance_valid(g.door) and (g.door as SpaceDoor).is_locked()


## The way from here to there, from gap to gap, and `to` at the end of it; empty if there's none, or one of the two is in no
## hall. `locked`: through doors that are, too.
func route(from: Vector3, to: Vector3, locked := false) -> PackedVector3Array:
	var a := _all_at(from)
	var b := _all_at(to)
	if a.is_empty() or b.is_empty():
		return PackedVector3Array()
	if a.any(func(i: int) -> bool: return b.has(i)):
		return PackedVector3Array([to])
	var far := {}                              # gap -> metres
	var came := {}
	var open := {}
	for i in a:
		for g in _of[i]:
			if (locked or not shut(gaps[g])) and not (a.has(int(gaps[g].a)) and a.has(int(gaps[g].b))):
				far[g] = from.distance_to(gaps[g].at)
				came[g] = -1
				open[g] = true
	var end := -1
	var best := INF
	while not open.is_empty():
		var g := -1
		for k: int in open:
			if g < 0 or far[k] < far[g]:
				g = k
		open.erase(g)
		if far[g] >= best:
			break
		if b.has(int(gaps[g].a)) or b.has(int(gaps[g].b)):
			var whole: float = far[g] + (gaps[g].at as Vector3).distance_to(to)
			if whole < best:
				best = whole
				end = g
		for side: int in [gaps[g].a, gaps[g].b]:
			for k in _of[side]:
				if k == g or not locked and shut(gaps[k]):
					continue
				var d: float = far[g] + (gaps[g].at as Vector3).distance_to(gaps[k].at)
				if not far.has(k) or d < far[k]:
					far[k] = d
					came[k] = g
					open[k] = true
	var out := PackedVector3Array()
	if end >= 0:
		out.append(to)
	while end >= 0:
		out.insert(0, gaps[end].at)
		end = came[end]
	return out


## Every one a place is in: where two meet, it's in both. The nearest, if it's just outside.
func _all_at(p: Vector3) -> Array[int]:
	var out: Array[int] = []
	for i in all.size():
		if (all[i].box as AABB).has_point(p):
			out.append(i)
	if out.is_empty() and at(p, 6.0) >= 0:
		out.append(at(p, 6.0))
	return out


## How long a way is, in metres.
static func long(from: Vector3, way: PackedVector3Array) -> float:
	var d := 0.0
	var was := from
	for p in way:
		d += was.distance_to(p)
		was = p
	return d


## How far a sound has to go from here to there: round the corners and through open doors, not through a deck. INF: it never gets there.
func heard(from: Vector3, to: Vector3) -> float:
	var a := at(from, 2.0)
	var b := at(to, 2.0)
	if a < 0 and b < 0:
		return from.distance_to(to)
	if a < 0 or b < 0:                        # one of them is outside: only if it's open to there
		return from.distance_to(to) if (all[maxi(a, b)].row as Dictionary).get("open", false) == true else INF
	var way := route(from, to)
	return INF if way.is_empty() else long(from, way)


# ------------------------------------------------------------------ carving

static func crosses(a: AABB, b: AABB) -> bool:
	for i in 3:
		if a.position[i] >= b.end[i] - EPS or b.position[i] >= a.end[i] - EPS:
			return false
	return true


## What's left of a block with holes in it, in boxes.
static func cut(from: AABB, holes: Array[AABB]) -> Array[AABB]:
	var left: Array[AABB] = [from]
	for h in holes:
		var next: Array[AABB] = []
		for b in left:
			if not crosses(b, h):
				next.append(b)
				continue
			var lo := b.position
			var hi := b.end
			for a: int in [0, 2, 1]:
				if h.position[a] > lo[a] + EPS:
					var end := hi
					end[a] = h.position[a]
					next.append(AABB(lo, end - lo))
					lo[a] = h.position[a]
				if h.end[a] < hi[a] - EPS:
					var start := lo
					start[a] = h.end[a]
					next.append(AABB(start, hi - start))
					hi[a] = h.end[a]
		left = next
	return left


## A side of it, as a rectangle: its two other directions.
static func flat(b: AABB, a: int) -> Rect2:
	var u := (a + 1) % 3
	var v := (a + 2) % 3
	return Rect2(b.position[u], b.position[v], b.size[u], b.size[v])
