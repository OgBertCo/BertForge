class_name GrapplePoint
extends Node3D
## Something for a grapple hook to bite (BERT-FORGE §10.13). It's placed freely, a row in the sidecar's "props":
##   {"grapple": "pull", "pos": [x, y, z]}     it reels you in. Near a ledge (from 2.7 m above its floor down to its edge)
##                                             it puts you down there; anywhere else you fly on past it
##   {"grapple": "swing", "pos": [x, y, z]}    you swing on it until you let go
## "range": metres from which it can be reached (the player's own reach otherwise), "on": a wire it needs.
## Whoever has a hook (MOVEMENT "grapple") is shown it's there: it lights up when it's near enough and in sight.

const KINDS := {
	"pull": {"name": "Grapple point", "prompt": "Grapple", "color": "#ffb24a", "desc": "Whoever has a hook looks at it, uses it and is pulled there: up onto the floor beside it, or on past it if there's none."},
	"swing": {"name": "Swing point", "prompt": "Swing", "color": "#4fe0c8", "desc": "Whoever has a hook swings on it until they jump off. Hang it high: 7 metres over the gap or more, and no more than 15 from where they stand."},
}
const LEDGE_UP := 2.7            # a floor counts as beside it if it's no further below it than this
const LEDGE_DOWN := 0.8          # nor further above
const LEDGE_OUT := 3.0           # nor further away
const FLING := 9.0               # metres you fly on past one without a ledge
const SWING_OUT := 16.0          # metres to the side from which you can swing on one, and that far you get beyond it

var kind := "pull"
var reach := 0.0
var color := Color("#ffb24a")
var level: GridLevel
var lands := false               # is there a ledge to be put down on?
var land := Vector3.ZERO         # the middle of its cell
var sides: Array[Vector3] = []   # the sides of that cell where the floor ends
var _on := true
var _stands: Array[Vector3i] = []
var _looked := false
var _how := 0                    # 0 not now, 1 in reach, 2 it's the one
var _shown := 0.0
var _ring: Node3D
var _lamp: StandardMaterial3D


static func make(p: Dictionary) -> GrapplePoint:
	var g := GrapplePoint.new()
	g.kind = str(p.get("grapple", "pull"))
	if not KINDS.has(g.kind):
		g.kind = "pull"
	g.reach = float(p.get("range", 0.0))
	g.color = Color(KINDS[g.kind].color)
	return g


static func at(p: Dictionary) -> Vector3:
	var a: Array = p.get("pos", [0, 0, 0])
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


# ------------------------------------------------------------------ where it leads

## The cell whose floor it's beside, x = -1 if there's none.
static func ledge(d: LevelData, pos: Vector3) -> Vector3i:
	var best := Vector3i(-1, -1, -1)
	var near := LEDGE_OUT
	var c := LevelData.world_to_cell(pos)
	for f in d.floors():
		var y := f * LevelData.STOREY + LevelData.rise(pos.x, pos.z)
		if y > pos.y + LEDGE_DOWN or y < pos.y - LEDGE_UP:
			continue
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var n := Vector3i(c.x + dx, c.y + dy, f)
				var mid := LevelData.cell_center(n.x, n.y, f)
				var off := Vector2(mid.x - pos.x, mid.z - pos.z).length()
				if off < near and Ladder.stands(d, n) and d.in_the_way(Vector3(pos.x, maxf(pos.y, y + 1.0), pos.z), mid + Vector3.UP * 1.0) == "":
					near = off
					best = n
	return best


## The sides of a cell where its floor ends and there's nothing but air.
static func edges(d: LevelData, c: Vector3i) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for s: Vector2i in LevelData.SIDES.values():
		if d.inside(c.x + s.x, c.y + s.y, c.z) and d.no_floor(c.x + s.x, c.y + s.y, c.z):
			out.append(Vector3(s.x, 0, s.y))
	return out


## The cells it can be reached from by somebody standing there, nearest first.
static func stands(d: LevelData, p: Dictionary, most := 999) -> Array[Vector3i]:
	var pos := at(p)
	var far := float(p.get("range", Grapple.REACH))
	var swing := str(p.get("grapple", "pull")) == "swing"
	var c := LevelData.world_to_cell(pos)
	var n := ceili(far / LevelData.CELL)
	var found: Array = []
	for f in d.floors():
		for y in range(maxi(c.y - n, 0), mini(c.y + n, d.height - 1) + 1):
			for x in range(maxi(c.x - n, 0), mini(c.x + n, d.width - 1) + 1):
				var eye := LevelData.cell_center(x, y, f) + Vector3.UP * 1.6
				var off := eye.distance_to(pos)
				if off > far or off < Grapple.LEAST or swing and (eye.y > pos.y - 1.0 or Vector2(eye.x - pos.x, eye.z - pos.z).length() > SWING_OUT):
					continue
				if Ladder.stands(d, Vector3i(x, y, f)):
					found.append([off, found.size(), Vector3i(x, y, f)])
	found.sort()
	var out: Array[Vector3i] = []
	for e: Array in found:
		if out.size() >= most:
			break
		var g: Vector3i = e[2]
		if d.in_the_way(LevelData.cell_center(g.x, g.y, g.z) + Vector3.UP * 1.6, pos) == "":
			out.append(g)
	return out


## What's wrong with this one, "" for nothing.
static func problem(d: LevelData, p: Dictionary) -> String:
	if not KINDS.has(str(p.get("grapple", ""))):
		return "A grapple point is \"%s\", not '%s'." % ["\" or \"".join(KINDS.keys()), p.get("grapple", "")]
	var pos := at(p)
	var c := LevelData.world_to_cell(pos)
	if d.inside(c.x, c.y, 0) and c.z < d.floors() and LevelData.is_solid(d.ch(c.x, c.y, c.z)):
		return "This grapple point is inside a wall."
	if stands(d, p, 1).is_empty():
		return "Nobody can use this grapple point: there's nowhere to stand within %d m that it can be seen from." % int(float(p.get("range", Grapple.REACH)))
	if p.grapple == "swing":
		var under := d.in_the_way(pos, Vector3(pos.x, mini(c.z, d.floors()) * LevelData.STOREY - 0.5 + LevelData.rise(pos.x, pos.z), pos.z)) if c.z > 0 else ""
		if under == "a ceiling" or under == "a floor":
			return "There's %s right under this swing point, so nobody can swing on it." % under
		for s in stands(d, p):
			if pos.y - LevelData.cell_center(s.x, s.y, s.z).y >= Grapple.HANDS + Grapple.CLEAR + 2.5:
				return ""
		return "This swing point hangs too low to swing on: 5 m over the floor you come from at least, 7 is better."
	return ""


## The cell it hangs in, for whoever has to go by it.
static func node_of(d: LevelData, pos: Vector3) -> Vector3i:
	var c := LevelData.world_to_cell(pos)
	return Vector3i(c.x, c.y, mini(c.z, d.floors() - 1))


## Ways over for somebody with a hook, for the validator and the level report: {cell: [cells]}. The cells the points
## hang in are part of the way, though there may be nothing in them.
static func ways(d: LevelData, some: Variant = null) -> Dictionary:
	var out := {}
	var link := func(a: Vector3i, b: Vector3i) -> void:
		if a != b:
			if not out.has(a):
				out[a] = []
			if not out[a].has(b):
				out[a].append(b)
	var all: Array = some if some is Array else (d.meta.get("props", []) as Array).filter(func(p: Dictionary) -> bool: return p.has("grapple"))
	for p: Dictionary in all:
		var pos := at(p)
		var hub := node_of(d, pos)
		var swing := str(p.get("grapple", "pull")) == "swing"
		var on := Vector3i(-1, -1, -1) if swing else ledge(d, pos)
		for c in stands(d, p):
			link.call(c, on if on.x >= 0 else hub)
		if on.x >= 0:
			continue
		var far := SWING_OUT if swing else FLING
		var n := ceili(far / LevelData.CELL)
		for f in d.floors():
			for dy in range(-n, n + 1):
				for dx in range(-n, n + 1):
					var g := Vector3i(hub.x + dx, hub.y + dy, f)
					var mid := LevelData.cell_center(g.x, g.y, f)
					if Vector2(mid.x - pos.x, mid.z - pos.z).length() < far and mid.y < pos.y - 0.5 and Ladder.stands(d, g) and d.in_the_way(pos, mid + Vector3.UP * 1.2) == "":
						link.call(hub, g)
		for q: Dictionary in all:                                      # and from one straight to the next
			if q != p and at(q).distance_to(pos) < float(q.get("range", Grapple.REACH)) * 0.9 and d.in_the_way(pos, at(q)) == "":
				var next := Vector3i(-1, -1, -1) if str(q.get("grapple", "pull")) == "swing" else ledge(d, at(q))
				link.call(hub, next if next.x >= 0 else node_of(d, at(q)))
	return out


# ------------------------------------------------------------------ in the game

func _ready() -> void:
	add_to_group("grapple_point")
	rotation = Vector3.ZERO
	if level:
		var c := ledge(level.data, global_position)
		lands = kind == "pull" and c.x >= 0
		if lands:
			land = LevelData.cell_center(c.x, c.y, c.z)
			sides = edges(level.data, c)
	add_child(hanger(level.data if level else null, global_position))
	_build()


func set_power(yes: bool) -> void:
	if level and yes != _on:
		level.forget_rides(GridLevel.HOOK)
	_on = yes
	_how = -1
	show_as(0)


## The nearest cells to stand in and use it from, for those who go by themselves.
func near_stands() -> Array[Vector3i]:
	if not _looked:
		_looked = true
		_stands = stands(level.data, {"grapple": kind, "pos": [global_position.x, global_position.y, global_position.z], "range": reach if reach > 0.0 else Grapple.REACH}, 16)
	return _stands


func runs() -> bool:
	return _on


func interact_prompt(who: Node) -> String:
	return str(KINDS[kind].prompt) if _on and who is ForgePlayer else ""


func interact(who: Node) -> void:
	if who is ForgePlayer:
		(who as ForgePlayer).grapple.hook(self)


## What it looks like to the player here: 0 out of reach, 1 in reach, 2 the one the hook would go for.
func show_as(how: int) -> void:
	if how != _how:
		_how = how
		_lamp.emission_energy_multiplier = ([0.7, 1.8, 3.6][how] if _on else 0.05)
		_lamp.albedo_color = color.lightened(0.35) if how == 2 else (color if _on else color.darkened(0.6))
		set_process(true)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and kind == "pull":                   # a ring always shows its face
		var to := cam.global_position - _ring.global_position
		if Vector2(to.x, to.z).length() > 0.3:
			_ring.rotation.y = atan2(to.x, to.z)
	elif kind == "swing":
		_ring.rotation.y += delta * 0.8
	_shown = move_toward(_shown, 1.0 if _how == 2 else 0.0, delta * 7.0)
	_ring.scale = Vector3.ONE * (1.0 + 0.35 * smoothstep(0.0, 1.0, _shown))


func _build() -> void:
	_lamp = Elevator._lamp(color, 0.7)
	_ring = Node3D.new()
	add_child(_ring)
	model(_ring, kind, _lamp)
	_how = -1
	show_as(0)


## A ring to hook into, or a ball in a ring to swing on.
static func model(on: Node3D, what: String, lamp: Material) -> void:
	var dark := Elevator._metal(Color("#2a2d36"))
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.24
	tm.outer_radius = 0.34
	tm.rings = 20
	tm.ring_segments = 8
	ring.mesh = tm
	ring.material_override = lamp
	on.add_child(ring)
	if what == "swing":
		Switch._ball(on, 0.17, Vector3.ZERO, lamp)
		Elevator._box(on, Vector3(0.1, 0.16, 0.1), Vector3(0, 0.24, 0), dark)
	else:
		ring.rotation.x = PI / 2.0
		Elevator._box(on, Vector3(0.16, 0.14, 0.12), Vector3(0, 0.34, 0), dark)


## One to look at in the editor, with what it hangs from in this level.
static func stand_in(p: Dictionary, d: LevelData = null) -> Node3D:
	var what := str(p.get("grapple", "pull"))
	var root := Node3D.new()
	model(root, what, Elevator._lamp(Color(KINDS.get(what, KINDS.pull).color), 1.6))
	root.add_child(hanger(d, at(p)))
	return root


## What it hangs from: a chain if there's a ceiling over it, an arm if there's a wall beside it, a post on the ledge it leads
## to, else it floats.
static func hanger(d: LevelData, pos: Vector3) -> Node3D:
	var root := Node3D.new()
	var mat := Elevator._metal(Color("#3a3f4c"))
	if d:
		var c := LevelData.world_to_cell(pos + Vector3.DOWN * 0.6)
		for f in range(maxi(c.z, 0), d.floors()):
			var up := (f + 1) * LevelData.STOREY + LevelData.rise(pos.x, pos.z) - pos.y - 0.25
			if d.roofed(c.x, c.y, f) or f + 1 < d.floors() and not d.no_floor(c.x, c.y, f + 1):
				if up > 0.4 and up < 7.0:
					Elevator._box(root, Vector3(0.06, up - 0.38, 0.06), Vector3(0, 0.38 + (up - 0.38) * 0.5, 0), mat)
					Elevator._box(root, Vector3(0.4, 0.1, 0.4), Vector3(0, up - 0.05, 0), mat)
					return root
				break
		for s: Vector2i in LevelData.SIDES.values():
			if not d.ch(c.x + s.x, c.y + s.y, mini(c.z, d.floors() - 1)) in ["#", "&"]:
				continue
			var mid := LevelData.cell_center(c.x, c.y, 0)
			var gap := LevelData.CELL * 0.5 - (Vector3(pos.x - mid.x, 0, pos.z - mid.z)).dot(Vector3(s.x, 0, s.y))
			if gap < 1.7:
				var out := Vector3(s.x, 0, s.y)
				var arm := Elevator._box(root, Vector3(0.1, 0.1, maxf(gap, 0.1)), Vector3(0, 0.44, 0) + out * gap * 0.5, mat)
				arm.basis = Basis.looking_at(out, Vector3.UP)
				var plate := Elevator._box(root, Vector3(0.44, 0.44, 0.08), Vector3(0, 0.44, 0) + out * (gap - 0.04), mat)
				plate.basis = arm.basis
				return root
		var on := ledge(d, pos)
		if on.x >= 0:
			var to := LevelData.cell_center(on.x, on.y, on.z) - pos
			var flat := Vector3(to.x, 0, to.z)
			var way := (Vector3(signf(flat.x), 0, 0) if absf(flat.x) > absf(flat.z) else Vector3(0, 0, signf(flat.z))) if flat.length() > 0.3 else Vector3.RIGHT
			var foot := way * maxf(absf(flat.dot(way)) - 0.7, 0.35) + way.cross(Vector3.UP) * 0.75
			var tall := 0.44 - to.y
			Elevator._box(root, Vector3(0.14, tall, 0.14), foot + Vector3(0, 0.44 - tall * 0.5, 0), mat)
			Elevator._box(root, Vector3(0.4, 0.08, 0.4), foot + Vector3(0, 0.48 - tall, 0), mat)
			var beam := Elevator._box(root, Vector3(0.1, 0.1, foot.length()), foot * 0.5 + Vector3(0, 0.44, 0), mat)
			beam.basis = Basis.looking_at(foot.normalized(), Vector3.UP)
			return root
	Elevator._box(root, Vector3(0.5, 0.07, 0.5), Vector3(0, 0.46, 0), mat)
	Elevator._box(root, Vector3(0.22, 0.12, 0.22), Vector3(0, 0.54, 0), mat)
	return root
