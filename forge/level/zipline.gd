class_name Zipline
extends Node3D
## A cable to ride (BERT-FORGE §10.13), in a \ cell: it starts over that cell and goes to where its option "to" says
## ([dx, dy, up]: cells from here, and metres up). Whoever's under it, or falls past it, takes hold and glides along;
## ForgePlayer does it with ZipGlide, everybody else with ZipRide.
##   to      [dx, dy, up]      where it ends
##   both    true              it takes you back as well (else only from here to there)
##   speed   13                m/s; downhill it gets faster by itself
##   height  2.9               metres of the cable over the floor, at both ends
##   on      a wire            it only takes you while that's on

const CHAR := "\\"
const HANG := 2.3                # from the cable down to the feet
const REACH := 1.7               # this near the cable you can take hold of it
const LET_GO := 2.0              # metres before the end where it's no use to start any more
const POST := 1.15               # the posts stand this far behind either end

var to := Vector3.ZERO           # its other end, from this one
var both := false
var speed := 13.0
var high := 2.9
var color := Color("#ffd24a")
var emblem := ""                 # the sign of the wire that works it (Wires.emblem_of)
var level: GridLevel
var cell := Vector3i.ZERO
var length := 1.0
var dir := Vector3.FORWARD
var sag := 0.0
var last: ZipRide                # who set off last, of those who go by themselves
var _on := true
var _lamps: Array[StandardMaterial3D] = []
var _links := []


static func make(o: Dictionary, col: Color) -> Zipline:
	var z := Zipline.new()
	z.to = to_of(o)
	z.both = o.get("both", false) == true
	z.speed = maxf(float(o.get("speed", 13.0)), 2.0)
	z.high = height_of(o)
	z.color = col
	return z


## The colour of the wire that works it, or its own.
static func tint(d: LevelData, o: Dictionary) -> Color:
	var by := Wires.heard(o)
	return Wires.color_of(d, by[0]) if not by.is_empty() else Color(LevelData.CORE[CHAR].color)


static func height_of(o: Dictionary) -> float:
	return clampf(float(o.get("height", 2.9)), 2.4, 40.0)


## Its other end in metres from this one, ZERO if it has none yet.
static func to_of(o: Dictionary) -> Vector3:
	var t: Variant = o.get("to", [])
	if not t is Array or t.size() < 2:
		return Vector3.ZERO
	return Vector3(float(t[0]) * LevelData.CELL, float(t[2]) if t.size() > 2 else 0.0, float(t[1]) * LevelData.CELL)


## The cell it takes you to.
static func end_of(c: Vector3i, o: Dictionary) -> Vector3i:
	return LevelData.world_to_cell(LevelData.cell_center(c.x, c.y, c.z) + to_of(o) + Vector3.UP * 0.05)


## Where it takes you, for the validator, the level report and the paths of those who go by themselves: {cell: [cells]}.
static func ways(d: LevelData) -> Dictionary:
	var out := {}
	for c in d.find_all(CHAR):
		var o := d.opts(c.x, c.y, c.z)
		if to_of(o) == Vector3.ZERO:
			continue
		var e := end_of(c, o)
		out[c] = out.get(c, []) + [e]
		if o.get("both", false) == true:
			out[e] = out.get(e, []) + [c]
	return out


## What's wrong with this one, "" for nothing.
static func problem(d: LevelData, c: Vector3i) -> String:
	var o := d.opts(c.x, c.y, c.z)
	var way := to_of(o)
	if way == Vector3.ZERO:
		return "This zipline goes nowhere: select it, press T and click where it ends."
	if way.length() < LevelData.CELL * 1.9:
		return "This zipline is too short to ride: give it two cells at least."
	if absf(way.y) > Vector2(way.x, way.z).length():
		return "This zipline is too steep to ride: take its end further away."
	var e := end_of(c, o)
	if not Ladder.stands(d, e):
		return "There's no floor to stand on where this zipline ends."
	var from := LevelData.cell_center(c.x, c.y, c.z) + Vector3.UP * height_of(o)
	for low: float in [0.0, HANG - 0.1]:
		var bad := d.in_the_way(from + Vector3.DOWN * low, from + way + Vector3.DOWN * low)
		if bad != "":
			return "This zipline runs into %s." % bad
	return ""


func _ready() -> void:
	add_to_group("zipline")
	rotation = Vector3.ZERO          # it knows no front
	length = maxf(to.length(), 0.01)
	dir = to / length
	sag = minf(length * 0.012, 0.3)
	if to != Vector3.ZERO:
		cell = LevelData.world_to_cell(global_position + Vector3.UP * 0.05)
		var end := LevelData.world_to_cell(global_position + to + Vector3.UP * 0.05)
		_links = [[cell, end]] + ([[end, cell]] if both else [])
	_build()


## [[from this cell, to that one]], one for each way it takes people.
func links() -> Array:
	return _links


func set_power(yes: bool) -> void:
	if level and yes != _on:
		level.forget_rides(GridLevel.ZIP)
	_on = yes
	for m in _lamps:
		m.emission_energy_multiplier = 2.2 if yes else 0.1
		m.albedo_color = color if yes else color.darkened(0.6)


func runs() -> bool:
	return _on and to != Vector3.ZERO


## The cable `s` metres from its start, in the world.
func point(s: float) -> Vector3:
	return global_position + _along(s)


func _along(s: float) -> Vector3:
	var k := clampf(s / length, 0.0, 1.0)
	return Vector3.UP * high + dir * s + Vector3.DOWN * sag * 4.0 * k * (1.0 - k)


## How far along it is the place nearest to somebody whose feet are here.
func nearest(feet: Vector3) -> float:
	return clampf((feet + Vector3.UP * HANG - global_position - Vector3.UP * high).dot(dir), 0.0, length)


## Can somebody whose feet are here reach it?
func in_reach(feet: Vector3) -> bool:
	var off := feet + Vector3.UP * HANG - point(nearest(feet))
	return Vector2(off.x, off.z).length() < REACH and off.y > -1.5 and off.y < 1.5


## Which way it takes somebody from there: 1 to its end, -1 back, 0 nowhere (it's at its end, or has no power).
func way_for(feet: Vector3, look: Vector3) -> int:
	if not runs():
		return 0
	var s := nearest(feet)
	var on := length - s > LET_GO
	var back := both and s > LET_GO
	if on and back:
		var flat := Vector3(dir.x, 0, dir.z).normalized()
		return 1 if look.dot(flat) >= -0.1 else -1
	return 1 if on else (-1 if back else 0)


func interact_prompt(who: Node) -> String:
	if to == Vector3.ZERO or not who is ForgePlayer:
		return ""
	return Lang.later("Take the zipline") if _on else Lang.later("No power")


func interact(who: Node) -> void:
	if not _on:
		Sfx.play_at("door_locked", global_position)
	elif who is ForgePlayer:
		(who as ForgePlayer).zip.grab(self)


# ------------------------------------------------------------------ what it looks like

func _build() -> void:
	var dark := Elevator._metal(Color("#3a3f4c"))
	var flat := Vector3(dir.x, 0, dir.z).normalized() if to != Vector3.ZERO else Vector3.FORWARD
	_post(-flat * POST, flat, dark)
	if to == Vector3.ZERO:
		return
	_post(to + flat * POST, -flat, dark)
	var cable := Elevator._metal(Color("#22252e"))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(ceili(length / 3.0), 4)
	var was := Vector3.UP * high - flat * (POST - 0.05)
	for i in n + 1:
		var p := _along(length * i / n)
		_tube(st, was, p, 0.035)
		was = p
	_tube(st, was, to + Vector3.UP * high + flat * (POST - 0.05), 0.035)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = cable
	add_child(mi)
	# a handle waits wherever it takes you from
	handle(self, _along(0.25), dir, _lamp())
	if both:
		handle(self, _along(length - 0.25), -dir, _lamp())
	set_power(_on)


func _lamp() -> StandardMaterial3D:
	var m := Elevator._lamp(color, 2.2)
	_lamps.append(m)
	return m


func _post(at: Vector3, inward: Vector3, mat: Material) -> void:
	var top := high + 0.18
	var side := inward.cross(Vector3.UP)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = at
	body.basis = Basis(side, Vector3.UP, side.cross(Vector3.UP))
	add_child(body)
	Elevator._box(body, Vector3(0.16, top, 0.16), Vector3(0, top * 0.5, 0), mat, true)
	Elevator._box(body, Vector3(0.7, 0.08, 0.7), Vector3(0, 0.04, 0), mat)
	Elevator._box(body, Vector3(0.34, 0.2, 0.26), Vector3(0, high, 0), mat)
	Elevator._box(body, Vector3(0.36, 0.05, 0.28), Vector3(0, high + 0.13, 0), _lamp())
	if emblem != "":
		Emblem.plate(body, emblem, 0.1, Vector3(0, high - 0.45, -0.09), Vector3.FORWARD)
		Emblem.plate(body, emblem, 0.1, Vector3(0, high - 0.45, 0.09), Vector3.BACK)
	var stay := Elevator._box(body, Vector3(0.07, 1.1, 0.07), Vector3(0, 0.5, 0.42), mat)
	stay.rotation.x = -0.75


## The grip that runs along the cable: two wheels, a frame and a bar for the hands.
static func handle(on: Node3D, at: Vector3, way: Vector3, lamp: Material) -> Node3D:
	var h := Node3D.new()
	h.position = at
	h.basis = Basis.looking_at(way, Vector3.UP) if absf(way.y) < 0.95 else Basis()
	on.add_child(h)
	var mat := Elevator._metal(Color("#59606e"))
	for z: float in [-0.1, 0.1]:
		Elevator._box(h, Vector3(0.05, 0.1, 0.1), Vector3(0, 0.03, z), mat)
	Elevator._box(h, Vector3(0.09, 0.05, 0.34), Vector3(0, 0.1, 0), lamp)
	Elevator._box(h, Vector3(0.04, 0.34, 0.036), Vector3(0.06, -0.1, 0), mat)
	Elevator._box(h, Vector3(0.42, 0.05, 0.05), Vector3(0, -0.28, 0), lamp)
	return h


static func _tube(st: SurfaceTool, a: Vector3, b: Vector3, r: float) -> void:
	if a.is_equal_approx(b):
		return
	var way := (b - a).normalized()
	var x := way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).normalized() * r
	var y := way.cross(x).normalized() * r
	for i in 4:
		var p: Vector3 = [x, y, -x, -y][i]
		var q: Vector3 = [y, -x, -y, x][i]
		for v: Vector3 in [a + p, b + q, b + p, a + p, a + q, b + q]:
			st.add_vertex(v)
