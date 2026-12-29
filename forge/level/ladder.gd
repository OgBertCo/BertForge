class_name Ladder
extends RefCounted
## A ladder (BERT-FORGE §10.9): a | cell, up to the storey above, or further through | cells on top of each
## other. It hangs on the side of its cell that has a wall below and floor to step onto above; the cell's rot
## picks the next side that would do. ForgePlayer climbs it with LadderClimb, everybody else with LadderRide.

const C := LevelData.CELL
const H := LevelData.STOREY
const FROM_WALL := 0.57          # how far from the edge of the cell you climb
const WIDE := 0.56

var cell: Vector3i               # the lowest
var storeys := 1
var dir := Vector3.FORWARD       # from whoever's climbing to the rungs
var foot := Vector3.ZERO         # where you climb, at the bottom
var top := 0.0                   # the floor it leads to
var exits: Array[Vector3i] = []  # cells to step off into; the first is where it leads
var ride: LadderRide             # who's on it, of those who queue


## Every ladder in a level.
static func all(d: LevelData) -> Array[Ladder]:
	var out: Array[Ladder] = []
	for c in d.find_all("|"):
		if d.ch(c.x, c.y, c.z - 1) != "|" or c.z == 0:
			out.append(Ladder.new(d, c))
	return out


func _init(d: LevelData, c: Vector3i) -> void:
	cell = c
	while d.ch(c.x, c.y, c.z + storeys) == "|" and c.z + storeys < d.floors():
		storeys += 1
	top = LevelData.cell_center(c.x, c.y, c.z + storeys).y
	var best: Array = []
	for s: Vector2i in WaterMap.FACING:
		var up := Vector3i(c.x + s.x, c.y + s.y, c.z + storeys)
		best.append([(0 if stands(d, up) else 2) + (0 if d.ch(c.x + s.x, c.y + s.y, c.z) == "#" else 1), best.size(), s])
	best.sort()
	var good := best.filter(func(b: Array) -> bool: return b[0] < 2)
	if good.is_empty():
		good = best
	var way: Vector2i = good[d.rot(c.x, c.y, c.z) % good.size()][2]
	dir = Vector3(way.x, 0, way.y)
	foot = LevelData.cell_center(c.x, c.y, c.z) + dir * (C * 0.5 - FROM_WALL)
	for up in range(storeys, 0, -1):
		for s: Vector2i in [way, Vector2i(-way.y, way.x), Vector2i(way.y, -way.x), -way]:
			var to := Vector3i(c.x + s.x, c.y + s.y, c.z + up)
			if stands(d, to):
				exits.append(to)


## Is there floor to stand on in this cell?
static func stands(d: LevelData, c: Vector3i) -> bool:
	var ch := d.ch(c.x, c.y, c.z)
	return d.inside(c.x, c.y, c.z) and not (d.blocks(c.x, c.y, c.z) or LevelData.is_void(ch) or LevelData.is_ramp(ch) or ch == "=" or ch == "K" or ch == "/" or d.is_shaft_void(c.x, c.y, c.z))


## Does the hole it goes up through have room? "" or what's wrong.
func problem(d: LevelData) -> String:
	if cell.z + storeys >= d.floors():
		return "A ladder on the top storey has nowhere to go (add a storey)."
	var above := d.ch(cell.x, cell.y, cell.z + storeys)
	if not LevelData.is_void(above):
		return "The cell above a ladder needs to be a hole (_)."
	return "" if not exits.is_empty() and exits[0].z == cell.z + storeys else "There's no floor beside the top of this ladder."


## A point's place on it: x to the side, y up from the foot, z towards the rungs.
func local(p: Vector3) -> Vector3:
	var r := p - foot
	return Vector3(r.dot(side()), r.y, r.dot(dir))


func side() -> Vector3:
	return dir.cross(Vector3.UP)


func point(y: float) -> Vector3:
	return Vector3(foot.x, y, foot.z)


## Rails and rungs. The rails go on past the top, so you see from above where it is.
func build(st: SurfaceTool) -> void:
	var at := foot + dir * (FROM_WALL - 0.14)
	var s := side()
	for k in [-0.5, 0.5]:
		_bar(st, at + s * WIDE * float(k), Vector3(0.07, top - foot.y + 0.95, 0.09))
	var y := foot.y + 0.3
	while y < top + 0.05:
		_bar(st, Vector3(at.x, y, at.z), Vector3(WIDE, 0.05, 0.05))
		y += 0.3


func _bar(st: SurfaceTool, base: Vector3, size: Vector3) -> void:
	var b := Basis(side(), Vector3.UP, dir)
	var mid := base + Vector3.UP * size.y * 0.5
	for n: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var u := Vector3(n.y, n.z, n.x)
		var v := n.cross(u)
		var q: Array[Vector3] = []
		for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			q.append(mid + b * ((n + u * k.x + v * k.y) * size * 0.5))
		var out := (b * n).normalized()
		var flip := (q[1] - q[0]).cross(q[2] - q[0]).dot(out) > 0.0        # front faces are clockwise
		for i: int in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]):
			st.set_normal(out)
			st.add_vertex(q[i])
