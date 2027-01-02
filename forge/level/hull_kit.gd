class_name HullKit
extends Node3D
## Something big that has been built, out in space (BERT-FORGE §10.19): a station, a wreck, a ship. A row of the game's `hulls`
## table, {"name", "theme", "parts": [...]}, painted with the surfaces of a theme ("look") and solid. All in metres, `at` is
## always a middle. A part is one of these:
##   {"box": [at, size], "look"}
##   {"room": [at, size], "walls": 0.8, "look", "inside", "holes": [{"side": "-z", "at": [across, up], "size": [wide, high],
##       "ragged": true}]}       six walls round nothing, with ways in. across and up count from the middle of that side
##       With "teeth": 4 the torn metal is four times as big
##   {"taper": [at, size], "along": "x", "end": [high, wide], "shift": [up, across]}     a box whose far end (the one towards +x)
##       has another size, and sits somewhere else. `end` and `shift` leave out the axis it's along: [y, z], [x, z] or [x, y]
##   {"ring": [at, size], "along": "x", "thick": 1.0}        a rib round something: four beams, size is measured outside
##   {"tube": [at, radius, long], "along": "x", "sides": 12, "end": radius of the far end, "hollow": inner radius (open at both ends then)}
##   {"stack": [at, [how many along x, y, z]], "of": [14, 6, 6], "gap": 0.5, "looks": [...], "missing": 0.1, "seed"}      containers
##   {"decks": [at, size], "side": "+z", "every": 7, "strip": 9, "torn": 0.6, "seed", "clear": [at, size]}      the floors inside
##       something that has been torn open from that side, each broken off somewhere else; none in the way of `clear`
##   {"windows": [at, size], "sides": ["-z"], "rows": 3, "every": 5, "pane": [1.6, 1.0], "lit": 0.3, "color", "seed"}
##   {"text": "NAME", "at", "side": "-z", "high": 18, "look"}      painted on: capitals, digits and hyphens; `at` is its middle
##   {"glow": [at, size], "color", "energy", "blink": seconds}        strips of light: nothing solid
##   {"light": at, "color", "energy", "range"}
##   {"model": a prop, "at", "yaw", "pitch", "size"}
##   {"bits": how many, "on": [at, size], "seed", "look" or "looks", "sides": ["+y", "-z"], "wide": [1, 4.5], "deep": [0.3, 1.1]}
##       pipes, hatches and boxes all over it, never in front of a hole
## and any of them with "copies": [[dx, dy, dz], how many] stands there several times. "on": "a wire" on a glow or a light: it's lit by that.
## "halls": [...] is what has been carved out of all that: rooms and tunnels to fly through (Halls). Where they run into each other
## it goes on, where there's no box they're open to the outside. One of them:
##   {"hall": [at, size], "id", "name": what the map calls it, "look", "floor", "ceiling", "like": a row of "kinds" it takes the rest from,
##    "bevel": 3 (m: its long edges are cut off), "ribs": {"every": 12, "thick": 0.6, "look"},
##    "strips": {"color", "energy", "on", "up": 0..1} along its walls, "lamps": {"every": 30, "color", "energy", "range", "on"}, or lists of them,
##    "open": true: it's there already, a "room" say, and only belongs to the map and to the way through, "hollow": true: the other way round,
##    for the middle of a room where something big stands, "decks": true: only carved out, because the level's own floors (§10.1) are in there}
## "inside": [...] are parts like any others for what stands in the halls: nothing is carved out of those.
## Keep it along the axes (or turned by 90 degrees): the surfaces are painted by where they are in the world.
## What makes something look huge is what one knows the size of: windows, containers, floors. A kilometre of it builds in a second.

const KINDS := ["box", "room", "taper", "ring", "tube", "stack", "decks", "windows", "text", "glow", "light", "model", "bits"]
const CHUNK := 170.0               # metres: so much of it is drawn as one piece
const CELL := 32.0                 # and it's kept in cells this big, to find what's near a place
const SEEN := 750.0                # how far off its bits can be made out
const LOW := 0.7                   # a bit lower than this stops nobody

var id := ""
var row := {}
var _looks := {}                   # look -> LevelMesher.Faces
var clear: Array[Vector3] = []     # where none of its bits may grow: the level puts something there
var _small := {}                   # the bits: look -> their transforms, as a MultiMesh wants them
var _panes := {}                   # windows: [colour, lit] -> likewise
var _solid: StaticBody3D
var _boxes: Array[AABB] = []
var _whole := AABB()
var _grid := {}                    # Vector3i -> which of the boxes are there
var _shapes := {}                  # size -> BoxShape3D
var _piece := Vector3i.ZERO        # which piece it's working on
var halls: Array[Dictionary] = []  # {"row", "box"}: what's carved out of it, and the rooms it has anyway
var _holes: Array[AABB] = []       # the boxes of those that are carved
var _holes_of: Array[int] = []     # and which hall each of them is
var _carves := true                # false while it works on what stands in them
var _lamps := {}                   # what a lamp goes by -> HullLamps


static func make(hull_id: String) -> HullKit:
	var h := HullKit.new()
	h.id = hull_id
	h.row = Registry.hulls.get(hull_id, {})
	h.name = "Hull_" + hull_id
	return h


static func problems(hull_id: String) -> Array:
	var r: Dictionary = Registry.hulls.get(hull_id, {})
	if r.is_empty():
		return ["There's no hull \"%s\"." % hull_id]
	var out := []
	for p: Dictionary in r.get("parts", []):
		if not KINDS.any(func(k: String) -> bool: return p.has(k)):
			out.append("Hull \"%s\" has a part that's nothing it knows: %s" % [hull_id, p])
		elif p.has("model") and not Registry.props.has(str(p.model)):
			out.append("Hull \"%s\": there's no prop \"%s\"." % [hull_id, p.model])
		elif p.has("text") and Array(str(p.text).split("")).any(func(c: String) -> bool: return not LETTERS.has(c)):
			out.append("Hull \"%s\": \"%s\" has letters in it that can't be painted." % [hull_id, p.text])
	for h: Dictionary in r.get("halls", []):
		if not h.get("hall") is Array:
			out.append("Hull \"%s\" has a hall with no place: %s" % [hull_id, h])
		elif h.has("like") and not (r.get("kinds", {}) as Dictionary).has(str(h.like)):
			out.append("Hull \"%s\" has a hall like \"%s\", and no such kind." % [hull_id, h.like])
	return out


func _ready() -> void:
	add_to_group("hull")
	for h: Dictionary in row.get("halls", []):
		var r: Dictionary = h.merged((row.get("kinds", {}) as Dictionary).get(str(h.get("like", "")), {}))
		var size := Space.vec(r.hall[1])
		var box := AABB(Space.vec(r.hall[0]) - size * 0.5, size)
		if r.get("open", false) != true:
			_holes_of.append(halls.size())
			_holes.append(box)
		halls.append({"row": r, "box": box})
	_solid = StaticBody3D.new()
	_solid.name = "Solid"
	_solid.collision_layer = Layers.WORLD
	_solid.collision_mask = 0
	add_child(_solid)
	for list: String in ["parts", "inside"]:
		_carves = list == "parts"
		for p: Dictionary in row.get(list, []):
			var n := 1
			var step := Vector3.ZERO
			if p.has("copies"):
				step = Space.vec(p.copies[0])
				n = int(p.copies[1])
			for i in n:
				_part(p, step * i, i)
	for i in halls.size():
		_fit_out(i)
	for k: Variant in _lamps:
		add_child(_lamps[k])
	var theme := str(row.get("theme", Registry.default_theme))
	for k: Array in _looks:
		var mi := MeshInstance3D.new()
		mi.name = str(k[0]).to_pascal_case()
		mi.mesh = (_looks[k] as LevelMesher.Faces).commit()
		mi.material_override = LevelMesher.material(theme, k[0])
		add_child(mi)
	_looks.clear()
	for k: Array in _small:
		var mi := _many(_small[k])
		mi.name = str(k[0]).to_pascal_case() + "Bits"
		mi.material_override = LevelMesher.material(theme, k[0])
		mi.visibility_range_end = SEEN
		mi.visibility_range_end_margin = 20.0
		add_child(mi)
	_small.clear()
	for k: Array in _panes:
		var mi := _many(_panes[k])
		mi.name = "Windows"
		mi.material_override = _pane(Color(k[0]), k[1])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_panes.clear()
	_shapes.clear()


## Is this place in it, or closer to it than this?
func near(at: Vector3, room := 0.0) -> bool:
	var l := transform.affine_inverse() * at
	if not _whole.grow(room).has_point(l):
		return false
	for i: int in _about(AABB(l, Vector3.ZERO).grow(room)):
		if _boxes[i].grow(room).has_point(l):
			return true
	return false


## Is it in one of the rooms in it?
func within(at: Vector3) -> bool:
	var l := transform.affine_inverse() * at
	return halls.any(func(h: Dictionary) -> bool: return (h.box as AABB).has_point(l))


## What the wires have to know about.
func lamps() -> Array:
	return _lamps.values()


## How big it is, where it stands.
func bounds() -> AABB:
	return transform * _whole


# ------------------------------------------------------------------ what it's put together from

func _remember(b: AABB) -> void:
	_whole = b if _boxes.is_empty() else _whole.merge(b)
	var i := _boxes.size()
	_boxes.append(b)
	var a := Vector3i((b.position / CELL).floor())
	var z := Vector3i((b.end / CELL).floor())
	for x in range(a.x, z.x + 1):
		for y in range(a.y, z.y + 1):
			for c in range(a.z, z.z + 1):
				var k := Vector3i(x, y, c)
				if not _grid.has(k):
					_grid[k] = []
				(_grid[k] as Array).append(i)


## Which of its boxes might touch this one.
func _about(b: AABB) -> Array:
	var a := Vector3i((b.position / CELL).floor())
	var z := Vector3i((b.end / CELL).floor())
	if a == z:
		return _grid.get(a, [])
	var out := {}
	for x in range(a.x, z.x + 1):
		for y in range(a.y, z.y + 1):
			for c in range(a.z, z.z + 1):
				for i: int in _grid.get(Vector3i(x, y, c), []):
					out[i] = true
	return out.keys()


func _full(at: Vector3) -> bool:
	return _about(AABB(at, Vector3.ZERO)).any(func(i: int) -> bool: return _boxes[i].has_point(at))


## Something flat on one of its sides, `z` big with its middle at `o`: nothing else is in the way, and there's hull behind all of it.
func _lies_well(o: Vector3, z: Vector3, a: int, s: float) -> bool:
	var me := AABB(o - z * 0.5, z).grow(-0.1)
	if _about(me).any(func(i: int) -> bool: return _boxes[i].intersects(me)):
		return false
	if clear.any(func(p: Vector3) -> bool: return me.grow(4.0).has_point(p)):
		return false
	var back := o
	back[a] -= s * (z[a] * 0.5 + 0.35)
	var b := (a + 1) % 3
	var c := (a + 2) % 3
	for k: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2.ZERO, Vector2(-0.25, 0.25), Vector2(0.25, -0.25)]:
		var q := back
		q[b] += k.x * z[b]
		q[c] += k.y * z[c]
		if not _full(q):
			return false
	return true


func _here(at: Vector3) -> void:
	_piece = Vector3i((at / CHUNK).floor())


func _faces(look: String) -> LevelMesher.Faces:
	var k := [look, _piece]
	if not _looks.has(k):
		_looks[k] = LevelMesher.Faces.new()
	return _looks[k]


## One more of something there are hundreds of: a box, drawn with all the others of its kind.
func _one_of(all: Dictionary, k: Array, at: Vector3, size: Vector3) -> void:
	if not all.has(k):
		all[k] = []
	(all[k] as Array).append_array([size.x, 0.0, 0.0, at.x, 0.0, size.y, 0.0, at.y, 0.0, 0.0, size.z, at.z])


static func _many(numbers: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	mm.instance_count = numbers.size() / 12
	mm.buffer = PackedFloat32Array(numbers)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	return mi


static func _pane(c: Color, lit: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c if lit else Color("#10151d")
	m.roughness = 0.25
	m.metallic_specular = 0.8
	if lit:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 1.6
	return Fx.keep(m)


func _part(p: Dictionary, by: Vector3, i: int) -> void:
	var look := str(p.get("look", "wall"))
	for k: String in ["room", "taper", "tube"]:
		if p.has(k):
			_here(Space.vec(p[k][0]) + by)
	if p.has("box"):
		_box(Space.vec(p.box[0]) + by, Space.vec(p.box[1]), look)
	elif p.has("room"):
		_room(p, by, look)
	elif p.has("taper"):
		_taper(p, by, look)
	elif p.has("stack"):
		_stack(p, by, i)
	elif p.has("decks"):
		_decks(p, by, look, i)
	elif p.has("windows"):
		_windows(p, by, i)
	elif p.has("text"):
		_text(p, by, look)
	elif p.has("ring"):
		_ring(p, by, look)
	elif p.has("tube"):
		_tube(p, by, look)
	elif p.has("glow"):
		_glow(p, by)
	elif p.has("light"):
		var l := OmniLight3D.new()
		l.position = Space.vec(p.light) + by
		l.light_color = Color(p.get("color", "#ffd9a0"))
		l.light_energy = float(p.get("energy", 3.0))
		l.omni_range = float(p.get("range", 20.0))
		l.shadow_enabled = p.get("shadow", false) == true
		l.distance_fade_enabled = true
		l.distance_fade_begin = float(p.get("seen", 260.0)) + l.omni_range
		l.distance_fade_length = 60.0
		add_child(l)
		if p.has("on"):
			_lamps_by(p.on).lights.append([l, l.light_energy])
	elif p.has("model"):
		var m := Prop.build_model(Registry.prop(str(p.model)).merged({"size": p.size} if p.has("size") else {}, true))
		Still.make(m)
		var hold := Node3D.new()
		hold.position = Space.vec(p.at) + by
		hold.rotation = Vector3(-deg_to_rad(float(p.get("pitch", 0.0))), deg_to_rad(float(p.get("yaw", 0.0))), 0)
		hold.add_child(m)
		add_child(hold)
	elif p.has("bits"):
		_bits(p, by, look, i)


# ------------------------------------------------------------------ parts

func _box(at: Vector3, size: Vector3, look: String, solid := true, only := "") -> void:
	if solid and only == "" and _carved(at, size, func(_side: String) -> String: return look):
		return
	_here(at)
	_quads(_faces(look), at, size, only)
	if solid:
		_collide(Transform3D(Basis.IDENTITY, at), size)


func _collide(t: Transform3D, size: Vector3) -> void:
	if not _shapes.has(size):
		var b := BoxShape3D.new()
		b.size = size
		_shapes[size] = b
	_stops(_shapes[size], t)
	_remember(t * AABB(-size * 0.5, size))


func _stops(shape: Shape3D, t: Transform3D) -> void:
	var o := _solid.create_shape_owner(_solid)
	_solid.shape_owner_set_transform(o, t)
	_solid.shape_owner_add_shape(o, shape)


## Anything without a dent in it, by its corners.
func _collide_round(corners: PackedVector3Array) -> void:
	var s := ConvexPolygonShape3D.new()
	s.points = corners
	_stops(s, Transform3D.IDENTITY)
	var b := AABB(corners[0], Vector3.ZERO)
	for c in corners:
		b = b.expand(c)
	_remember(b)


const SIDES: Array[String] = ["+x", "-x", "+y", "-y", "+z", "-z"]

static func _quads(f: LevelMesher.Faces, at: Vector3, size: Vector3, only := "") -> void:
	var h := size * 0.5
	for i in 6:
		if only != "" and only != SIDES[i]:
			continue
		var a := i / 2
		var s := 1.0 if i % 2 == 0 else -1.0
		var n := Vector3.ZERO
		n[a] = s
		var u := Vector3.ZERO
		u[(a + 1) % 3] = h[(a + 1) % 3]
		var v := Vector3.ZERO
		v[(a + 2) % 3] = h[(a + 2) % 3]
		var c := at + n * h[a]
		_quad(f, c - u - v, c + u - v, c + u + v, c - u + v, n)


## Four corners, in whichever order: they end up facing `n`.
static func _quad(f: LevelMesher.Faces, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	var all := [a, c, b, a, d, c] if (b - a).cross(c - a).dot(n) > 0.0 else [a, b, c, a, c, d]
	for p: Vector3 in all:
		f.at.append(p)
		f.out.append(n)


func _ring(p: Dictionary, by: Vector3, look: String) -> void:
	var at := Space.vec(p.ring[0]) + by
	var size := Space.vec(p.ring[1])
	var t := float(p.get("thick", 1.0))
	var a := {"x": 0, "y": 1, "z": 2}[str(p.get("along", "x"))] as int
	var b := (a + 1) % 3
	var c := (a + 2) % 3
	for s: float in [-1.0, 1.0]:
		var to := at
		to[b] += s * (size[b] - t) * 0.5
		var z := size
		z[b] = t
		_box(to, z, look)
		to = at
		to[c] += s * (size[c] - t) * 0.5
		z = size
		z[c] = t
		z[b] = size[b] - t * 2.0
		_box(to, z, look)


func _room(p: Dictionary, by: Vector3, look: String) -> void:
	var at := Space.vec(p.room[0]) + by
	var size := Space.vec(p.room[1])
	var t := float(p.get("walls", 0.8))
	var inside := str(p.get("inside", look))
	for i in 6:
		var side := SIDES[i]
		var a := i / 2
		var s := 1.0 if i % 2 == 0 else -1.0
		# its own two directions: across (x, or z for the ends) and up (y, or z for the top and the bottom)
		var ax := 2 if a == 0 else 0
		var up := 2 if a == 1 else 1
		var full := Vector2(size[ax], size[up])
		if a == 0:                                          # the long sides have the corners
			full = Vector2(size.z - t * 2.0, size.y - t * 2.0)
		elif a == 2:
			full = Vector2(size.x, size.y - t * 2.0)
		var holes: Array[Rect2] = []
		var ragged: Array[Rect2] = []
		var teeth: Array[float] = []
		for h: Dictionary in p.get("holes", []):
			if str(h.side) == side:
				var r := Rect2(Vector2(float(h.at[0]), float(h.at[1])) - Vector2(float(h.size[0]), float(h.size[1])) * 0.5, Vector2(float(h.size[0]), float(h.size[1])))
				holes.append(r)
				if h.get("ragged", false) == true:
					ragged.append(r)
					teeth.append(float(h.get("teeth", 1.0)))
		var mid := at
		mid[a] += s * (size[a] - t) * 0.5
		for r in _around(Rect2(-full * 0.5, full), holes):
			var c := mid
			c[ax] += r.get_center().x
			c[up] += r.get_center().y
			var z := Vector3.ONE * t
			z[ax] = r.size.x
			z[up] = r.size.y
			_wall(c, z, look, inside, a, s)
		for j in ragged.size():
			_teeth(mid, ragged[j], ax, up, a, t, look, teeth[j])


## What's left of a wall with holes in it, in as few pieces as will do.
static func _around(all: Rect2, holes: Array[Rect2]) -> Array[Rect2]:
	var xs: Array[float] = [all.position.x, all.end.x]
	for h in holes:
		for x: float in [h.position.x, h.end.x]:
			if x > all.position.x and x < all.end.x and not xs.has(x):
				xs.append(x)
	xs.sort()
	var out: Array[Rect2] = []
	for i in xs.size() - 1:
		var x0 := xs[i]
		var x1 := xs[i + 1]
		var mid := (x0 + x1) * 0.5
		var cuts: Array = []
		for h in holes:
			if mid > h.position.x and mid < h.end.x:
				cuts.append(h)
		cuts.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.y < b.position.y)
		var y := all.position.y
		for h: Rect2 in cuts:
			if h.position.y > y + 0.01:
				out.append(Rect2(x0, y, x1 - x0, h.position.y - y))
			y = maxf(y, h.end.y)
		if y < all.end.y - 0.01:
			out.append(Rect2(x0, y, x1 - x0, all.end.y - y))
	return out


## One piece of a wall: one paint outside, another inside, and the edges like the outside.
func _wall(at: Vector3, size: Vector3, look: String, inside: String, a: int, s: float) -> void:
	var inner := SIDES[a * 2 + (1 if s > 0.0 else 0)]
	if _carved(at, size, func(side: String) -> String: return inside if side == inner else look):
		return
	for side in SIDES:
		_quads(_faces(inside if side == inner else look), at, size, side)
	_collide(Transform3D(Basis.IDENTITY, at), size)


## Torn metal round a hole.
func _teeth(mid: Vector3, r: Rect2, ax: int, up: int, a: int, t: float, look: String, big := 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(mid.x * 7.0 + mid.y * 3.0 + r.size.x * 11.0)
	for edge in 4:
		var along := r.size.x if edge < 2 else r.size.y
		var x := 0.0
		while x < along:
			var wide := rng.randf_range(0.5, 1.3) * big
			var long := rng.randf_range(0.2, 1.7) * big
			var c := Vector2(r.position.x + x + wide * 0.5, (r.position.y + long * 0.5) if edge == 0 else r.end.y - long * 0.5) if edge < 2 else Vector2((r.position.x + long * 0.5) if edge == 2 else r.end.x - long * 0.5, r.position.y + x + wide * 0.5)
			var at := mid
			at[ax] += c.x
			at[up] += c.y
			at[a] += rng.randf_range(-0.35, 0.35) * big
			var z := Vector3.ONE * t * 0.5
			z[ax] = wide if edge < 2 else long
			z[up] = long if edge < 2 else wide
			_box(at, z, look, big > 1.0)
			x += wide * 0.9


func _tube(p: Dictionary, by: Vector3, look: String) -> void:
	var at := Space.vec(p.tube[0]) + by
	var r := float(p.tube[1])
	var r2 := float(p.get("end", r))                         # a cone: how wide its far end is
	var long := float(p.tube[2])
	var n := int(p.get("sides", 12))
	var a := {"x": 0, "y": 1, "z": 2}[str(p.get("along", "x"))] as int
	var hollow := float(p.get("hollow", 0.0))
	var hollow2 := hollow + (r2 - r)
	var inside := str(p.get("inside", look))
	var dir := Vector3.ZERO
	dir[a] = 1.0
	var u := Vector3.ZERO
	u[(a + 1) % 3] = 1.0
	var v := Vector3.ZERO
	v[(a + 2) % 3] = 1.0
	var half := dir * long * 0.5
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		var out := (d0 + d1).normalized()
		_quad(_faces(look), at - half + d0 * r, at - half + d1 * r, at + half + d1 * r2, at + half + d0 * r2, out)
		if hollow > 0.0:
			_quad(_faces(inside), at - half + d0 * hollow, at - half + d1 * hollow, at + half + d1 * hollow2, at + half + d0 * hollow2, -out)
			_quad(_faces(look), at - half + d0 * hollow, at - half + d1 * hollow, at - half + d1 * r, at - half + d0 * r, -dir)
			_quad(_faces(look), at + half + d0 * hollow2, at + half + d1 * hollow2, at + half + d1 * r2, at + half + d0 * r2, dir)
			_collide_round(PackedVector3Array([at - half + d0 * r, at - half + d1 * r, at + half + d1 * r2, at + half + d0 * r2,
				at - half + d0 * hollow, at - half + d1 * hollow, at + half + d1 * hollow2, at + half + d0 * hollow2]))
		else:
			for s: float in [-1.0, 1.0]:
				var e := at + half * s
				var w := r if s < 0.0 else r2
				var f := _faces(str(p.get("caps", look)))
				_quad(f, e, e + d0 * w, e + d1 * w, e, dir * s)
	if hollow <= 0.0:
		if is_equal_approx(r, r2):
			var c := CylinderShape3D.new()
			c.radius = r * 0.97
			c.height = long
			_stops(c, Transform3D(Basis(u, dir, u.cross(dir)).orthonormalized(), at))
			var z := Vector3.ONE * r * 2.0
			z[a] = long
			_remember(AABB(at - z * 0.5, z))
		else:
			var all := PackedVector3Array()
			for i in n:
				var d := u * cos(TAU * i / n) + v * sin(TAU * i / n)
				all.append_array([at - half + d * r, at + half + d * r2])
			_collide_round(all)


func _glow(p: Dictionary, by: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Space.vec(p.glow[1])
	mi.mesh = b
	mi.position = Space.vec(p.glow[0]) + by
	var m := StandardMaterial3D.new()
	var c := Color(p.get("color", "#ffd9a0"))
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = float(p.get("energy", 2.0))
	mi.material_override = Fx.keep(m) if not p.has("on") else m
	if p.has("on"):
		_lamps_by(p.on).glows.append([m, m.emission_energy_multiplier])
	if p.has("blink"):
		var lamp := ShaderMaterial.new()
		lamp.shader = preload("res://forge/shaders/beacon.gdshader")
		lamp.set_shader_parameter("color", c)
		lamp.set_shader_parameter("energy", m.emission_energy_multiplier)
		lamp.set_shader_parameter("every", float(p.blink))
		lamp.set_shader_parameter("ahead", fposmod(mi.position.x * 0.013 + mi.position.y * 0.007, 1.0))
		mi.material_override = lamp
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _bits(p: Dictionary, by: Vector3, look: String, i: int) -> void:
	var at := Space.vec(p.on[0]) + by
	var size := Space.vec(p.on[1])
	var sides: Array = p.get("sides", SIDES)
	var looks: Array = p.get("looks", [look])
	var wide: Array = p.get("wide", [1.0, 4.5])
	var deep: Array = p.get("deep", [0.3, 1.1])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.get("seed", 1)) + i * 97
	for n in int(p.bits):
		var k := SIDES.find(str(sides[rng.randi() % sides.size()]))
		var a := k / 2
		var s := 1.0 if k % 2 == 0 else -1.0
		var z := Vector3.ONE
		z[a] = rng.randf_range(deep[0], deep[1])
		var b := (a + 1) % 3
		var c := (a + 2) % 3
		if rng.randf() < 0.35:                              # a pipe
			var long := b if size[b] > size[c] else c
			z = Vector3.ONE * maxf(0.5, float(wide[1]) * 0.1)
			z[long] = minf(rng.randf_range(0.2, 0.5) * size[long], float(wide[1]) * 12.0)
		else:
			z[b] = rng.randf_range(wide[0], wide[1])
			z[c] = rng.randf_range(wide[0], wide[1])
		z[b] = minf(z[b], size[b] * 0.8)
		z[c] = minf(z[c], size[c] * 0.8)
		var o := at
		o[a] += s * (size[a] * 0.5 + z[a] * 0.5 - 0.06)
		o[b] += rng.randf_range(-0.5, 0.5) * (size[b] - z[b])
		o[c] += rng.randf_range(-0.5, 0.5) * (size[c] - z[c])
		if not _lies_well(o, z, a, s):
			continue
		_here(o)
		_one_of(_small, [str(looks[rng.randi() % looks.size()]), _piece], o, z)
		if z[a] >= LOW:
			_collide(Transform3D(Basis.IDENTITY, o), z)
		else:
			_remember(AABB(o - z * 0.5, z))


func _windows(p: Dictionary, by: Vector3, i: int) -> void:
	var at := Space.vec(p.windows[0]) + by
	var size := Space.vec(p.windows[1])
	var pane: Array = p.get("pane", [1.6, 1.0])
	var every := float(p.get("every", 5.0))
	var rows := int(p.get("rows", 1))
	var lit := float(p.get("lit", 0.3))
	var c := str(p.get("color", "#ffcf80"))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.get("seed", 1)) + i * 131
	for side: String in p.get("sides", ["-z"]):
		var k := SIDES.find(side)
		var a := k / 2
		var s := 1.0 if k % 2 == 0 else -1.0
		var ax := 2 if a == 0 else 0                        # along the row, and from row to row
		var up := 2 if a == 1 else 1
		var n := int(size[ax] / every)
		for y in rows:
			for x in n:
				var on := rng.randf() < lit
				if rng.randf() < 0.07:                      # one that was never there, or has a plate over it
					continue
				var z := Vector3.ONE * 0.24
				z[ax] = float(pane[0])
				z[up] = float(pane[1])
				var o := at
				o[a] += s * (size[a] * 0.5 + 0.06)
				o[ax] += (x + 0.5 - n * 0.5) * every
				o[up] += ((y + 0.5) / rows - 0.5) * size[up]
				if not _lies_well(o, z, a, s):
					continue
				_here(o)
				_one_of(_panes, [c, on, _piece], o, z)
				_remember(AABB(o - z * 0.5, z))


func _taper(p: Dictionary, by: Vector3, look: String) -> void:
	var at := Space.vec(p.taper[0]) + by
	var size := Space.vec(p.taper[1])
	var a := {"x": 0, "y": 1, "z": 2}[str(p.get("along", "x"))] as int
	var b := 1 if a == 0 else 0
	var c := 1 if a == 2 else 2
	var end: Array = p.get("end", [size[b], size[c]])
	var shift: Array = p.get("shift", [0.0, 0.0])
	var near_: Array[Vector3] = []
	var far_: Array[Vector3] = []
	for k: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		var q := at
		q[a] -= size[a] * 0.5
		q[b] += k.x * size[b]
		q[c] += k.y * size[c]
		near_.append(q)
		q = at
		q[a] += size[a] * 0.5
		q[b] += k.x * float(end[0]) + float(shift[0])
		q[c] += k.y * float(end[1]) + float(shift[1])
		far_.append(q)
	var mid := Vector3.ZERO
	for q: Vector3 in near_ + far_:
		mid += q / 8.0
	var f := _faces(look)
	for q: Array in [near_, far_] + range(4).map(func(k: int) -> Array: return [near_[k], near_[(k + 1) % 4], far_[(k + 1) % 4], far_[k]]):
		var n: Vector3 = ((q[2] as Vector3) - q[0]).cross((q[3] as Vector3) - q[1]).normalized()
		if n.dot(((q[0] as Vector3) + q[1] + q[2] + q[3]) * 0.25 - mid) < 0.0:
			n = -n
		if n != Vector3.ZERO:
			_quad(f, q[0], q[1], q[2], q[3], n)
	_collide_round(PackedVector3Array(near_ + far_))


## Containers, one on top of the other: only those on the outside are there, the rest is one lump.
func _stack(p: Dictionary, by: Vector3, i: int) -> void:
	var mid := Space.vec(p.stack[0]) + by
	var n := Vector3i(Space.vec(p.stack[1]))
	var of := Space.vec(p.get("of", [14, 6, 6]))
	var step := of + Vector3.ONE * float(p.get("gap", 0.5))
	var looks: Array = p.get("looks", ["cargo_a"])
	var missing := float(p.get("missing", 0.1))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.get("seed", 1)) + i * 53
	var gone := {}
	var outside := func(c: Vector3i) -> bool:
		return c.x == 0 or c.y == 0 or c.z == 0 or c.x == n.x - 1 or c.y == n.y - 1 or c.z == n.z - 1
	for x in n.x:
		for y in n.y:
			for z in n.z:
				if outside.call(Vector3i(x, y, z)) and rng.randf() < missing:
					gone[Vector3i(x, y, z)] = true
	var first := mid - Vector3(n - Vector3i.ONE) * step * 0.5
	for x in n.x:
		for y in n.y:
			for z in n.z:
				var c := Vector3i(x, y, z)
				if gone.has(c):
					continue
				var edge: bool = outside.call(c)
				if not edge and not [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD].any(func(d: Vector3i) -> bool: return gone.has(c + d)):
					continue
				var look := str(looks[rng.randi() % looks.size()])
				_box(first + Vector3(c) * step, of, look, edge)
	var core := (n - Vector3i.ONE * 2).max(Vector3i.ZERO)
	if core.x > 0 and core.y > 0 and core.z > 0:
		_collide(Transform3D(Basis.IDENTITY, mid), Vector3(core) * step)


## The floors inside something that has been torn open: each strip of each of them broken off somewhere else.
func _decks(p: Dictionary, by: Vector3, look: String, i: int) -> void:
	var at := Space.vec(p.decks[0]) + by
	var size := Space.vec(p.decks[1])
	var k := SIDES.find(str(p.get("side", "+z")))
	var a := k / 2
	var s := 1.0 if k % 2 == 0 else -1.0
	var ax := 2 if a == 0 else 0
	var every := float(p.get("every", 7.0))
	var strip := float(p.get("strip", 9.0))
	var torn := float(p.get("torn", 0.6))
	var thick := float(p.get("thick", 0.8))
	var free := AABB()
	if p.has("clear"):
		free = AABB(Space.vec(p.clear[0]) - Space.vec(p.clear[1]) * 0.5, Space.vec(p.clear[1]))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.get("seed", 1)) + i * 71
	var bar := func(off_along: float, y: float, long: float, z: Vector3, paint: String) -> void:
		var o := at
		o[ax] += off_along
		o.y = y
		o[a] += s * (long - size[a]) * 0.5                  # all of them begin at the back
		z[a] = long
		if not (free.has_volume() and free.intersects(AABB(o - z * 0.5, z))):
			_box(o, z, paint)
	var floors := int(size.y / every)
	for f in range(1, floors + 1):
		var y := at.y - size.y * 0.5 + every * f
		if y > at.y + size.y * 0.5 - 0.5:
			break
		var n := maxi(int(size[ax] / strip), 1)
		var was := size[a] * (1.0 - torn * rng.randf())
		for x in n:
			was = clampf(was + size[a] * rng.randf_range(-0.28, 0.28), size[a] * (1.0 - torn), size[a])
			var z := Vector3.ONE * thick
			z[ax] = size[ax] / n
			var along := (x + 0.5) * size[ax] / n - size[ax] * 0.5
			bar.call(along, y, was, z, look)
			if rng.randf() < 0.7:                           # a beam that held it, sticking out
				var beam := Vector3.ONE * thick * 0.7
				bar.call(along + z[ax] * 0.3, y - thick, minf(was + rng.randf_range(0.5, 5.0), size[a] * 1.06), beam, str(p.get("beams", look)))
			if rng.randf() < 0.3:                           # and a wall between two floors
				var wall := Vector3.ONE * thick * 0.6
				wall.y = every - thick
				bar.call(along - z[ax] * 0.5, y - every * 0.5, was * rng.randf_range(0.4, 0.9), wall, str(p.get("walls", look)))


# ------------------------------------------------------------------ halls

## A block with halls through it: what's left of it, and their walls wherever it's what's behind them. False if there are none.
func _carved(at: Vector3, size: Vector3, look: Callable) -> bool:
	if not _carves or _holes.is_empty():
		return false
	var me := AABB(at - size * 0.5, size)
	var through: Array[int] = []
	var holes: Array[AABB] = []
	for i in _holes.size():
		if Halls.crosses(me, _holes[i]):
			through.append(i)
			holes.append(_holes[i])
	if through.is_empty():
		return false
	for b in Halls.cut(me, holes):
		_collide(Transform3D(Basis.IDENTITY, b.get_center()), b.size)
	for i in 6:
		var a := i / 2
		var s := 1.0 if i % 2 == 0 else -1.0
		# the outside of it, but for where they come out
		var on := me.end[a] if s > 0.0 else me.position[a]
		_here(at)
		_panel(_faces(look.call(SIDES[i])), a, on, s, Halls.flat(me, a), _past(holes, a, on - s * Halls.EPS * 2.0))
		# and the walls of each of them
		for k in holes.size():
			var h := holes[k]
			on = h.end[a] if s > 0.0 else h.position[a]
			if on <= me.position[a] + Halls.EPS or on >= me.end[a] - Halls.EPS:
				continue
			var gone := _past(holes, a, on + s * Halls.EPS * 2.0)
			for j in k:                                       # two that end at the same wall: it's only painted once
				if absf((holes[j].end[a] if s > 0.0 else holes[j].position[a]) - on) < Halls.EPS:
					gone.append(Halls.flat(holes[j], a))
			var r: Dictionary = halls[_holes_of[through[k]]].row
			_in_hall(_holes_of[through[k]])
			var paint := str(r.get("look", "inside"))
			if a == 1:
				paint = str(r.get("ceiling" if s > 0.0 else "floor", paint))
			_panel(_faces(paint), a, on, -s, Halls.flat(h, a).intersection(Halls.flat(me, a)), gone)
	return true


## Each hall is drawn as a piece of its own.
func _in_hall(i: int) -> void:
	_piece = Vector3i(i, 9999, 0)


## Those of them that are still there at this height of an axis, seen along it.
static func _past(holes: Array[AABB], a: int, on: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for h in holes:
		if h.position[a] < on and h.end[a] > on:
			out.append(Halls.flat(h, a))
	return out


func _panel(f: LevelMesher.Faces, a: int, on: float, s: float, all: Rect2, holes: Array[Rect2]) -> void:
	if all.size.x < Halls.EPS or all.size.y < Halls.EPS:
		return
	var n := Vector3.ZERO
	n[a] = s
	for r in _around(all, holes):
		var at: Array[Vector3] = []
		for q: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			var c := Vector3.ZERO
			c[a] = on
			c[(a + 1) % 3] = q.x
			c[(a + 2) % 3] = q.y
			at.append(c)
		_quad(f, at[0], at[1], at[2], at[3], n)


func _lamps_by(on: Variant) -> HullLamps:
	if not _lamps.has(on):
		var l := HullLamps.new()
		l.on = on
		l.name = "Lamps_%d" % _lamps.size()
		_lamps[on] = l
	return _lamps[on]


static func _list(v: Variant) -> Array:
	return v if v is Array else ([v] if v is Dictionary else [])


## Ribs, cut-off edges, strips of light and lamps: what makes a room out of a hole.
func _fit_out(i: int) -> void:
	var r: Dictionary = halls[i].row
	var box: AABB = halls[i].box
	var a := box.get_longest_axis_index()
	if r.has("along"):
		a = {"x": 0, "y": 1, "z": 2}[str(r.along)] as int
	var others: Array[AABB] = []
	for k in halls.size():
		if k != i and Halls.crosses(box.grow(0.5), halls[k].box):
			others.append(halls[k].box)
	_in_hall(i)
	var bevel := float(r.get("bevel", 0.0))
	if bevel > 0.0:
		_bevel(box, a, bevel, str(r.get("edge", r.get("look", "inside"))), others)
	for rib: Dictionary in _list(r.get("ribs")):
		_ribs(box, a, rib, bevel, others)
	for st: Dictionary in _list(r.get("strips")):
		_strips(box, a, st, bevel, others)
	for l: Dictionary in _list(r.get("lamps")):
		_lamps_along(box, a, l, others)


## The long edges of a hall cut off, except where another one opens there.
func _bevel(box: AABB, a: int, wide: float, look: String, others: Array[AABB]) -> void:
	var b := (a + 1) % 3
	var c := (a + 2) % 3
	for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var corner := box.get_center()
		corner[b] += k.x * box.size[b] * 0.5
		corner[c] += k.y * box.size[c] * 0.5
		var bar := AABB(corner, Vector3.ZERO)
		bar.position[a] = box.position[a]
		bar.size[a] = box.size[a]
		var in_b := corner
		in_b[b] -= k.x * wide
		var in_c := corner
		in_c[c] -= k.y * wide
		for q: Vector3 in [in_b, in_c]:
			q[a] = box.position[a]
			bar = bar.expand(q)
		for piece in Halls.cut(bar.grow(0.0), _grown(others, a, 0.4)):
			if piece.size[b] < bar.size[b] - 0.1 or piece.size[c] < bar.size[c] - 0.1 or piece.size[a] < 1.0:
				continue
			var at: Array[Vector3] = []
			for end: float in [piece.position[a], piece.end[a]]:
				for q: Vector3 in [corner, in_b, in_c]:
					q[a] = end
					at.append(q)
			var n := Vector3.ZERO
			n[b] = -k.x
			n[c] = -k.y
			_quad(_faces(look), at[1], at[2], at[5], at[4], n.normalized())
			for e in 2:                                       # its two ends
				var to := Vector3.ZERO
				to[a] = -1.0 if e == 0 else 1.0
				_quad(_faces(look), at[e * 3], at[e * 3 + 1], at[e * 3 + 2], at[e * 3], to)
			_collide_round(PackedVector3Array(at))


## The same boxes, longer one way and across it as wide as anything: what's beside them is gone altogether.
static func _grown(all: Array[AABB], a: int, by: float) -> Array[AABB]:
	var out: Array[AABB] = []
	for b in all:
		var g := b.grow(0.05)
		g.position[a] -= by
		g.size[a] += by * 2.0
		out.append(g)
	return out


func _ribs(box: AABB, a: int, rib: Dictionary, bevel: float, others: Array[AABB]) -> void:
	var every := maxf(float(rib.get("every", 12.0)), 2.0)
	var thick := float(rib.get("thick", 0.6))
	var wide := float(rib.get("wide", thick * 1.6))
	var look := str(rib.get("look", "dark"))
	var b := (a + 1) % 3
	var c := (a + 2) % 3
	var n := maxi(int(box.size[a] / every), 1)
	for i in n:
		var x := box.position[a] + (i + 0.5) * box.size[a] / n
		for side: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
			var at := box.get_center()
			at[a] = x
			var size := Vector3.ONE * thick
			size[a] = wide
			if side.x != 0.0:
				at[b] += side.x * (box.size[b] - thick) * 0.5
				size[c] = box.size[c] - bevel * 2.0
			else:
				at[c] += side.y * (box.size[c] - thick) * 0.5
				size[b] = box.size[b] - bevel * 2.0
			for piece in Halls.cut(AABB(at - size * 0.5, size), others):
				_quads(_faces(look), piece.get_center(), piece.size)
				if thick > LOW:
					_collide(Transform3D(Basis.IDENTITY, piece.get_center()), piece.size)
		if bevel > 0.0:                                       # and over the cut-off edges
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				_rib_corner(box, a, b, c, k, x, wide, thick, bevel, look, others)


func _rib_corner(box: AABB, a: int, b: int, c: int, k: Vector2, x: float, wide: float, thick: float, bevel: float, look: String, others: Array[AABB]) -> void:
	var out: Array[Vector3] = []
	for end: float in [x - wide * 0.5, x + wide * 0.5]:
		for q: Vector2 in [Vector2(bevel, 0.0), Vector2(0.0, bevel), Vector2(thick, bevel), Vector2(bevel, thick)]:
			var p := box.get_center()
			p[a] = end
			p[b] += k.x * (box.size[b] * 0.5 - q.x)
			p[c] += k.y * (box.size[c] * 0.5 - q.y)
			out.append(p)
	var mid := (out[0] + out[1] + out[4] + out[5]) * 0.25
	if others.any(func(o: AABB) -> bool: return o.grow(0.3).has_point(mid) or o.grow(0.3).has_point(out[0]) or o.grow(0.3).has_point(out[1])):
		return
	var n := Vector3.ZERO
	n[b] = -k.x
	n[c] = -k.y
	var f := _faces(look)
	_quad(f, out[2], out[3], out[7], out[6], n.normalized())
	for e in 2:
		var to := Vector3.ZERO
		to[a] = -1.0 if e == 0 else 1.0
		_quad(f, out[e * 4], out[e * 4 + 1], out[e * 4 + 2], out[e * 4 + 3], to)


## Lines of light along both of its walls, `up` of the way from its floor to its ceiling.
func _strips(box: AABB, a: int, st: Dictionary, bevel: float, others: Array[AABB]) -> void:
	var up := float(st.get("up", 0.8))
	var v := 1 if a != 1 else 0                            # up, or for a shaft along x
	var w := 3 - a - v
	var pieces: Array[AABB] = []
	for s: float in [-1.0, 1.0]:
		var at := box.get_center()
		at[w] += s * (box.size[w] * 0.5 - 0.1)
		at[v] = lerpf(box.position[v] + bevel + 0.5, box.end[v] - bevel - 0.5, up)
		var size := Vector3.ONE * 0.2
		size[v] = float(st.get("high", 0.4))
		size[a] = box.size[a]
		pieces.append_array(Halls.cut(AABB(at - size * 0.5, size), _grown(others, a, 0.5)))
	_shine(pieces.filter(func(b: AABB) -> bool: return b.size[a] > 1.0), st)


func _lamps_along(box: AABB, a: int, l: Dictionary, others: Array[AABB]) -> void:
	var n := maxi(roundi(box.size[a] / maxf(float(l.get("every", 30.0)), 4.0)), 1)
	var panes: Array[AABB] = []
	for i in n:
		var at := box.get_center()
		at[a] = box.position[a] + (i + 0.5) * box.size[a] / n
		if a != 1:
			at.y = box.end.y - 0.15
			var size := Vector3(2.6, 0.3, 2.6)
			size[a] = 7.0
			var pane := AABB(at - size * 0.5, size)
			if not others.any(func(o: AABB) -> bool: return Halls.crosses(o.grow(0.3), pane)):
				panes.append(pane)
			at.y = lerpf(box.get_center().y, box.end.y, float(l.get("up", 0.45)))
		_part({"light": [at.x, at.y, at.z], "color": l.get("color", "#ffe2b8"), "energy": l.get("energy", 12.0), "range": l.get("range", maxf(box.size[(a + 1) % 3], box.size[(a + 2) % 3]) * 1.5), "seen": 110.0}.merged({"on": l.on} if l.has("on") else {}), Vector3.ZERO, 0)
	if l.get("panes", true) == true:
		_shine(panes, {"color": l.get("color", "#ffe2b8"), "energy": float(l.get("shine", 2.4))}.merged({"on": l.on} if l.has("on") else {}))


## Boxes that glow, drawn as one.
func _shine(pieces: Array, look: Dictionary) -> void:
	if pieces.is_empty():
		return
	var f := LevelMesher.Faces.new()
	for b: AABB in pieces:
		_quads(f, b.get_center(), b.size)
	var mi := MeshInstance3D.new()
	mi.mesh = f.commit()
	mi.name = "Strips"
	var m := StandardMaterial3D.new()
	var c := Color(look.get("color", "#ffd9a0"))
	m.albedo_color = c.darkened(0.6)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = float(look.get("energy", 2.0))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if look.has("on"):
		_lamps_by(look.on).glows.append([m, m.emission_energy_multiplier])


# ------------------------------------------------------------------ letters

const LETTERS := {
	"A": [14, 17, 17, 31, 17, 17, 17], "B": [30, 17, 17, 30, 17, 17, 30], "C": [14, 17, 16, 16, 16, 17, 14], "D": [30, 17, 17, 17, 17, 17, 30],
	"E": [31, 16, 16, 30, 16, 16, 31], "F": [31, 16, 16, 30, 16, 16, 16], "G": [14, 17, 16, 23, 17, 17, 14], "H": [17, 17, 17, 31, 17, 17, 17],
	"I": [14, 4, 4, 4, 4, 4, 14], "J": [7, 2, 2, 2, 2, 18, 12], "K": [17, 18, 20, 24, 20, 18, 17], "L": [16, 16, 16, 16, 16, 16, 31],
	"M": [17, 27, 21, 21, 17, 17, 17], "N": [17, 25, 25, 21, 19, 19, 17], "O": [14, 17, 17, 17, 17, 17, 14], "P": [30, 17, 17, 30, 16, 16, 16],
	"Q": [14, 17, 17, 17, 21, 18, 13], "R": [30, 17, 17, 30, 20, 18, 17], "S": [15, 16, 16, 14, 1, 1, 30], "T": [31, 4, 4, 4, 4, 4, 4],
	"U": [17, 17, 17, 17, 17, 17, 14], "V": [17, 17, 17, 17, 17, 10, 4], "W": [17, 17, 17, 21, 21, 27, 17], "X": [17, 17, 10, 4, 10, 17, 17],
	"Y": [17, 17, 10, 4, 4, 4, 4], "Z": [31, 1, 2, 4, 8, 16, 31], "0": [14, 17, 19, 21, 25, 17, 14], "1": [4, 12, 4, 4, 4, 4, 14],
	"2": [14, 17, 1, 6, 8, 16, 31], "3": [30, 1, 1, 14, 1, 1, 30], "4": [2, 6, 10, 18, 31, 2, 2], "5": [31, 16, 30, 1, 1, 17, 14],
	"6": [14, 16, 16, 30, 17, 17, 14], "7": [31, 1, 2, 4, 8, 8, 8], "8": [14, 17, 17, 14, 17, 17, 14], "9": [14, 17, 17, 15, 1, 1, 14],
	"-": [0, 0, 0, 14, 0, 0, 0], ">": [16, 24, 28, 30, 28, 24, 16], "<": [1, 3, 7, 15, 7, 3, 1], " ": [0, 0, 0, 0, 0, 0, 0]}          # seven rows from the top, five dots each

func _text(p: Dictionary, by: Vector3, look: String) -> void:
	var s := str(p.text)
	var k := SIDES.find(str(p.get("side", "-z")))
	var out := Vector3.ZERO
	out[k / 2] = 1.0 if k % 2 == 0 else -1.0
	var up := Vector3.UP if k / 2 != 1 else Vector3.BACK          # lying flat it's read from where z is low
	var right := up.cross(out)
	var dot := float(p.get("high", 14.0)) / 7.0
	var mid := Space.vec(p.at) + by
	var all := (right * s.length() * 6.0 * dot + up * 7.0 * dot + out * 0.5).abs()
	_remember(AABB(mid - all * 0.5, all))                     # nothing grows over it
	for i in s.length():
		var rows: Array = LETTERS.get(s[i], LETTERS[" "])
		for y in 7:
			var x := 0
			while x < 5:
				var run := 0
				while x + run < 5 and int(rows[y]) >> (4 - x - run) & 1 == 1:
					run += 1
				if run > 0:
					var at := mid + right * ((i * 6 + x + run * 0.5 - (s.length() * 6 - 1) * 0.5) * dot) + up * ((3.0 - y) * dot) + out * 0.08
					_box(at, (right * run * dot + up * dot + out * 0.4).abs(), look, false)
				x += maxi(run, 1)
