class_name LevelMesher
extends RefCounted
## Builds a level's static geometry from LevelData (BERT-FORGE §10.6 step 2): floors, ceilings,
## roofs, walls, door frames, window sills / lintels, low walls and ramps, merged with one
## mesh per material, plus a list of collision triangles. Used by the runtime and the editor.
##
## Where two cells meet, one of them makes the surface and the other leaves it out: two in the same place flicker.
## Between storeys that's the upper one, if it has a floor there (_floor_on). LevelMesher.doubled() looks for mistakes.

const SURFACE_SHADER := preload("res://forge/shaders/pixel_surface.gdshader")
const SLAB := 0.3
const STRIP := 16              # open ground is laid in strips of up to this many cells, and in the middle of a field in squares of them
const PIECE := 48              # a level more than twice as wide as this is drawn in pieces, so that only what's in sight has to be
const BLOCK := 12              # editor: the level is drawn in blocks of this many cells a side
const C := LevelData.CELL
const H := LevelData.STOREY

static var _mat_cache := {}


## The triangles of one material: corners, and which way each of them faces.
class Faces:
	var at := PackedVector3Array()
	var out := PackedVector3Array()
	var lift := PackedVector2Array()           # on hilly land: how high its cell lies, so that a wall's bricks begin at its foot
	var mix := PackedColorArray()              # where one kind of ground goes over into another: how much of the second; which of the two this is

	func commit_to_arrays() -> Array:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = at
		a[Mesh.ARRAY_NORMAL] = out
		if lift.size() == at.size():
			a[Mesh.ARRAY_TEX_UV] = lift
		if mix.size() == at.size():
			a[Mesh.ARRAY_COLOR] = mix
		return a

	func commit() -> ArrayMesh:
		var m := ArrayMesh.new()
		if not at.is_empty():
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, commit_to_arrays())
		return m


var data: LevelData
var tools := {}                # material key -> Faces
var mats := {}                 # material key -> Material
var collision := PackedVector3Array()
var hide_roof_storey := -1     # editor: leave ceilings off this storey
var max_storey := 999          # editor: build only up to this storey
var water: WaterMap
var skip := {}                 # "f:x:y" -> true for cells something else builds (broken walls)
var only := {}                 # editor: Vector3i(x, y, storey) -> true, build these cells and no others
var _hung: Array = []          # every ladder, once somebody asked
var _piece := ""               # the one it's working on, as the end of a key of `tools`
var land: Land                 # the hills it's building (§10.16), null on level ground
var _lift := 0.0               # how high the cell it's working on lies
var _bent := false             # and that isn't the same all over it: a low wall going uphill


var _walls: Array = []         # the themes of the sidecar's "walls", "" first; none of them: []
var _wall_at := PackedByteArray()          # cell -> which


func _init(d: LevelData) -> void:
	data = d
	water = WaterMap.new(d)
	for r: Dictionary in d.meta.get("walls", []):
		if _walls.is_empty():
			_walls = [""]
			_wall_at.resize(d.width * d.height * d.floors())
		if not _walls.has(str(r.theme)):
			_walls.append(str(r.theme))
		for y in range(maxi(int(r.rect[1]), 0), mini(int(r.rect[3]) + 1, d.height)):
			for x in range(maxi(int(r.rect[0]), 0), mini(int(r.rect[2]) + 1, d.width)):
				for f in d.floors():
					if not r.has("storey") or int(r.storey) == f:
						_wall_at[(f * d.height + y) * d.width + x] = _walls.find(str(r.theme))
	if LevelData.land and LevelData.land.data == d:
		land = LevelData.land


## Shader material for one theme surface ("wall", "floor", "ground", "ceiling", "roof", "low_wall", "trim").
static func material(theme_id: String, surface: String) -> Material:
	var drawn := AmericanoLook.active
	var k := theme_id + "|" + surface + ("|drawn" if drawn else "")
	if _mat_cache.has(k):
		return _mat_cache[k]
	var s: Dictionary
	var m := ShaderMaterial.new()
	m.shader = AmericanoLook.surface_shader() if drawn else SURFACE_SHADER
	if theme_id.begins_with("land:"):                # "land:sand", and "ground", "cliff" or "edge"
		s = Land.ground(theme_id.substr(5))
		if surface == "cliff":
			s = s.get("cliff", s)
		elif surface in ["edge", "road"]:
			m.shader = _edge_shader(m.shader, surface == "road")
	else:
		var th: Dictionary = Registry.theme(theme_id)
		s = th.get(surface, th.get("wall", {}))
	m.set_shader_parameter("pattern", int(s.get("pattern", 0)))
	m.set_shader_parameter("color_a", Color(s.get("a", "#8c909a")))
	m.set_shader_parameter("color_b", Color(s.get("b", "#6a6e78")))
	m.set_shader_parameter("accent", Color(s.get("accent", "#3de0ff")))
	m.set_shader_parameter("grime", float(s.get("grime", 0.3)))
	m.set_shader_parameter("rough", float(s.get("rough", 0.85)))
	m.set_shader_parameter("metal", float(s.get("metal", 0.0)))
	m.set_shader_parameter("accent_glow", float(s.get("glow", 0.0)))
	m.set_shader_parameter("band_h", float(s.get("band_h", 0.0)))
	m.set_shader_parameter("stripes", float(s.get("stripes", 0.0)))
	m.set_shader_parameter("scale", float(s.get("scale", 1.0)))
	m.set_shader_parameter("plates", float(s.get("plates", 0.0)))
	_mat_cache[k] = m
	return m


static func clear_cache() -> void:
	_mat_cache.clear()


static var _edges := {}

## The same shader, but it leaves out what belongs to the other kind of ground.
static func _edge_shader(of: Shader, neat: bool) -> Shader:
	var k := [of, neat]
	if not _edges.has(k):
		var s := Shader.new()
		s.code = of.code.replace("shader_type spatial;", "shader_type spatial;\n#define EDGE" + ("\n#define NEAT" if neat else ""))
		_edges[k] = s
	return _edges[k]


func _st(theme_id: String, surface: String) -> Faces:
	var k := theme_id + "|" + surface + _piece
	if not tools.has(k):
		var st := Faces.new()
		tools[k] = st
		mats[k] = material(theme_id, surface)
	return tools[k]


## Adds a quad (corners counter-clockwise seen from the front, i.e. along -normal).
func quad(st: Faces, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, collide := true) -> void:
	if land:
		a = _up(a)
		b = _up(b)
		c = _up(c)
		d = _up(d)
		if _bent and absf(n.y) > 0.5:
			n = (b - a).cross(d - a).normalized() * signf(n.y) * signf((b - a).cross(d - a).y)
		for i in 6:
			st.lift.append(Vector2(0.0, _lift))
	# Godot's front faces are clockwise: a, c, b and a, d, c
	var corners := PackedVector3Array([a, c, b, a, d, c])
	st.at.append_array(corners)
	st.out.append_array(PackedVector3Array([n, n, n, n, n, n]))
	if collide and a != c:
		# a quad with two corners in one place is a triangle, and its other half has no surface: nothing for physics
		if a != b and b != c:
			collision.append_array(corners.slice(0, 3))
		if a != d and d != c:
			collision.append_array(corners.slice(3))


func _up(p: Vector3) -> Vector3:
	p.y += land.at(p.x, p.z) if _bent else _lift
	return p


## Open ground, the way the land lies: four corners, and as many kinds of ground as meet there (two at the most).
func _ground(x: int, y: int) -> void:
	var i := y * land.row + x
	var ids := [i, i + 1, i + land.row, i + land.row + 1]
	var p := []
	var n := []
	for k in 4:
		var cx := x + k % 2
		var cy := y + k / 2
		p.append(Vector3(cx * C, land.high[ids[k]], cy * C))
		n.append(land.up_at(cx, cy))
	var one := land.look[ids[0]]
	var other := one
	var most := 0.0
	var least := 1.0
	for id: int in ids:
		one = mini(one, land.look[id])
		other = maxi(other, land.look[id])
		most = maxf(most, land.paved[id])
		least = minf(least, land.paved[id])
	var up := land.rise_in(x, y)
	var road := most > 0.45 and up <= Land.CLIFF
	if road:                                             # which goes over whatever is here
		one = land.look[ids[0]]
		other = one
		for id: int in ids:
			if land.paved[id] == most:
				other = land.paving[id]
		if least > 0.55:
			one = other
			road = false
	if up > Land.CLIFF:
		one = land.look[ids[0]]
		other = one
	var order := [0, 1, 3, 0, 3, 2]                      # clockwise from above, along the same diagonal as Land.at()
	for pass_ in (1 if one == other else 2):
		var id: String = land.looks[one if pass_ == 0 else other]
		var st := _st("land:" + id, "cliff" if up > Land.CLIFF else "ground" if one == other else "road" if road else "edge")
		if up > Land.CLIFF:                               # every face for itself
			var a: Vector3 = (p[3] - p[0]).cross(p[1] - p[0]).normalized()
			var b: Vector3 = (p[2] - p[0]).cross(p[3] - p[0]).normalized()
			st.out.append_array(PackedVector3Array([a, a, a, b, b, b]))
		for k: int in order:
			st.at.append(p[k])
			st.lift.append(Vector2.ZERO)
			if up <= Land.CLIFF:
				st.out.append(n[k])
			if one != other:
				st.mix.append(Color(land.paved[ids[k]] if road else 1.0 if land.look[ids[k]] == other else 0.0, float(pass_), 0.0))
	for k: int in order:
		collision.append(p[k])


## Axis-aligned box. `faces` bits: 1 +x, 2 -x, 4 +y, 8 -y, 16 +z, 32 -z.
## `side_st` / `top_st` / `bottom_st` let the faces use different materials.
func box(mn: Vector3, mx: Vector3, side_st: Faces, top_st: Faces = null, bottom_st: Faces = null, faces := 63, collide := true) -> void:
	var t := top_st if top_st else side_st
	var b := bottom_st if bottom_st else side_st
	if faces & 4:
		quad(t, Vector3(mn.x, mx.y, mn.z), Vector3(mn.x, mx.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mx.x, mx.y, mn.z), Vector3.UP, collide)
	if faces & 8:
		quad(b, Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3(mn.x, mn.y, mx.z), Vector3.DOWN, collide)
	if faces & 1:
		quad(side_st, Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mx.x, mx.y, mx.z), Vector3(mx.x, mn.y, mx.z), Vector3.RIGHT, collide)
	if faces & 2:
		quad(side_st, Vector3(mn.x, mn.y, mn.z), Vector3(mn.x, mn.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3(mn.x, mx.y, mn.z), Vector3.LEFT, collide)
	if faces & 16:
		quad(side_st, Vector3(mn.x, mn.y, mx.z), Vector3(mx.x, mn.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3.BACK, collide)
	if faces & 32:
		quad(side_st, Vector3(mn.x, mn.y, mn.z), Vector3(mn.x, mx.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3.FORWARD, collide)


func _full_wall(x: int, y: int, f: int) -> bool:
	var c := data.ch(x, y, f)
	return c == "#" and not skip.has(LevelData.key(f, x, y))


## Does this storey lay a floor on all of this cell? Then that's also what closes the cell below.
func _floor_on(x: int, y: int, f: int) -> bool:
	if f < 0 or f >= data.floors() or f > max_storey:
		return false
	var c := data.ch(x, y, f)
	if c == "~" or c == "#" or LevelData.is_ramp(c) or data.is_shaft_void(x, y, f):
		return false
	if LevelData.is_water(c):
		return bool(water.cells[Vector3i(x, y, f)].full)
	return not data.no_floor(x, y, f) and not (c == "\"" and data.under_platform(x, y, f) == "hollow")


## Does the cell below fill its place right up to this storey? A wall does, and so does what's over a door.
func _on_wall(x: int, y: int, f: int) -> bool:
	return f > 0 and (_full_wall(x, y, f - 1) or LevelData.is_door(data.ch(x, y, f - 1)))


## Does this cell get a roof of its own? Not if there's a floor or a wall on top of it.
func _roof_on(x: int, y: int, f: int) -> bool:
	if f == hide_roof_storey or not data.roofed(x, y, f):
		return false
	var above := data.ch(x, y, f + 1) if f + 1 < data.floors() else "~"
	return above != "#" and (above == "~" or data.no_floor(x, y, f + 1) or LevelData.is_ramp(above))


## Passage axis of a door / window cell: true when the opening runs along z (walls at x +- 1).
func passage_along_z(x: int, y: int, f: int) -> bool:
	return opening_along_z(data, x, y, f)


static func opening_along_z(d: LevelData, x: int, y: int, f: int) -> bool:
	var wx := int(LevelData.is_solid(d.ch(x - 1, y, f))) + int(LevelData.is_solid(d.ch(x + 1, y, f)))
	var wz := int(LevelData.is_solid(d.ch(x, y - 1, f))) + int(LevelData.is_solid(d.ch(x, y + 1, f)))
	return wx >= wz


static func block_of(c: Vector3i) -> Vector3i:
	return Vector3i(floori(float(c.x) / BLOCK), floori(float(c.y) / BLOCK), c.z)


## Editor: one block of the level by itself, without the cells in `without`.
func block(b: Vector3i, without := {}) -> Node3D:
	only = {}
	tools = {}
	mats = {}
	collision = PackedVector3Array()
	if _nothing(b):
		return Node3D.new()
	for y in range(b.y * BLOCK, mini((b.y + 1) * BLOCK, data.height)):
		for x in range(b.x * BLOCK, mini((b.x + 1) * BLOCK, data.width)):
			if not without.has(Vector3i(x, y, b.z)):
				only[Vector3i(x, y, b.z)] = true
	var n := Node3D.new()
	if not only.is_empty():
		build()
		commit(n)
	return n


## Only air in this block? Most of the upper storeys of a big level are.
func _nothing(b: Vector3i) -> bool:
	for y in range(b.y * BLOCK, mini((b.y + 1) * BLOCK, data.height)):
		var row := (data.storeys[b.z][y] as String).substr(b.x * BLOCK, BLOCK)
		if row.count("~") != row.length():
			return false
	return true


func build() -> void:
	var lo := Vector3i.ZERO
	var hi := Vector3i(data.width - 1, data.height - 1, mini(data.floors() - 1, max_storey))
	if not only.is_empty():
		var first: Vector3i = only.keys()[0]
		var a := first
		var b := first
		for c: Vector3i in only:
			a = a.min(c)
			b = b.max(c)
		lo = a
		hi = hi.min(b)
	var big := only.is_empty() and maxi(data.width, data.height) > PIECE * 2
	water.remember(true)
	var air := data.used()
	for f in range(lo.z, hi.z + 1):
		if not air.has(f):
			continue
		if not big:
			_cells(f, lo, hi)
			continue
		for y in range(0, data.height, PIECE):
			for x in range(0, data.width, PIECE):
				_piece = "|%d_%d" % [x / PIECE, y / PIECE]
				_cells(f, Vector3i(x, y, f), Vector3i(mini(x + PIECE - 1, hi.x), mini(y + PIECE - 1, hi.y), f))
		_piece = ""
	water.remember(false)


func _cells(f: int, lo: Vector3i, hi: Vector3i) -> void:
	var th := data.theme_for(f)
	var plain := th
	var wall := _st(th, "wall")
	var floor_st := _st(th, "floor")
	var ceiling := _st(th, "ceiling")
	var roof := _st(th, "roof")
	var low := _st(th, "low_wall")
	# themes with a "ground" surface use it under the open sky, and "floor" indoors
	var ground := _st(th, "ground") if Registry.theme(th).has("ground") else floor_st
	var y0 := f * H
	# only where there's the same ground just below: strips side by side don't end at the same corners, and that can leave pinholes
	var strips: bool = land == null and only.is_empty() and f == data.street() and (data.meta.get("ground", false) is String or data.meta.get("ground", false) == true)
	var fields := {}                    # row -> where the squares are that were laid already
	if strips:
		for y in range(lo.y, hi.y - STRIP + 2, STRIP):
			for x in range(lo.x, hi.x - STRIP + 2, STRIP):
				if _field(x, y, f):
					box(Vector3(x * C, y0 - SLAB, y * C), Vector3((x + STRIP) * C, y0, (y + STRIP) * C), wall, ground, ceiling if f > 0 else wall, 4 | 8)
					for i in STRIP:
						fields[Vector2i(x, y + i)] = true
	for y in range(lo.y, hi.y + 1):
		var done := lo.x
		for x in range(lo.x, hi.x + 1):
			if x < done:
				continue
			if strips and fields.has(Vector2i(x, y)):
				done = x + STRIP
				continue
			if not only.is_empty() and not only.has(Vector3i(x, y, f)):
				continue
			var c := data.ch(x, y, f)
			if c == "~":                     # nothing but air: most of the upper storeys of a big level
				continue
			if strips and c == ",":
				var faces := _slab_faces(x, y, f)
				done = x + 1
				while faces & 3 == 0 and done <= hi.x and done - x < STRIP and data.ch(done, y, f) == "," and not fields.has(Vector2i(done, y)) and _slab_faces(done, y, f) == faces:
					done += 1
				box(Vector3(x * C, y0 - SLAB, y * C), Vector3(done * C, y0, (y + 1) * C), wall, ground, ceiling if f > 0 else wall, faces)
				continue
			if not _walls.is_empty():
				var own: String = _walls[_wall_at[(f * data.height + y) * data.width + x]]
				own = own if own != "" else plain
				if own != th:
					th = own
					wall = _st(th, "wall")
					floor_st = _st(th, "floor")
					ceiling = _st(th, "ceiling")
					roof = _st(th, "roof")
					low = _st(th, "low_wall")
					ground = _st(th, "ground") if Registry.theme(th).has("ground") else floor_st
			if land:
				if f == 0 and c == ",":
					_ground(x, y)
					continue
				ground = _st("land:" + land.looks[land.look[y * land.row + x]], "ground")
				_lift = land.mid(x, y)
				_bent = land.level[y * data.width + x] == 0
			var k := LevelData.key(f, x, y)
			var mn := Vector3(x * C, y0, y * C)
			var mx := Vector3((x + 1) * C, y0 + H, (y + 1) * C)
			# --- floor slab under every cell that has a floor
			if LevelData.is_water(c) and not water.cells[Vector3i(x, y, f)].full and not data.is_shaft_void(x, y, f):
				_pool(x, y, f, _st(th, "pool") if Registry.theme(th).has("pool") else (floor_st if data.roofed(x, y, f) else ground), wall, ceiling)
			elif data.is_pit(x, y, f):
				_pit(x, y, th)
			elif c == "\"" and not data.no_floor(x, y, f) and data.under_platform(x, y, f) == "hollow":
				_hollow(mn, mx, y0, wall, floor_st if data.roofed(x, y, f) else ground, ceiling if f > 0 else wall)
			elif land and f == 0 and not data.roofed(x, y, f) and not data.no_floor(x, y, f) and not LevelData.is_ramp(c) and not LevelData.is_solid(c) and not data.is_shaft_void(x, y, f):
				_ground(x, y)
			elif not data.no_floor(x, y, f) and not LevelData.is_ramp(c) and c != "#" and not LevelData.is_window(c) and not data.is_shaft_void(x, y, f):
				box(Vector3(mn.x, y0 - SLAB, mn.z), Vector3(mx.x, y0, mx.z), wall, floor_st if data.roofed(x, y, f) else ground, ceiling if f > 0 else wall, 4 if _on_wall(x, y, f) else _slab_faces(x, y, f))
			# --- walls
			if c == "#" and not skip.has(k):
				var faces := 0
				if not _full_wall(x + 1, y, f): faces |= 1
				if not _full_wall(x - 1, y, f): faces |= 2
				if not _full_wall(x, y + 1, f): faces |= 16
				if not _full_wall(x, y - 1, f): faces |= 32
				if f == max_storey or data.ch(x, y, f + 1) != "#" and not _floor_on(x, y, f + 1) and not LevelData.is_water(data.ch(x, y, f + 1)): faces |= 4
				var stands := _on_wall(x, y, f)
				if not stands and not (f > 0 and LevelData.is_window(data.ch(x, y, f - 1))): faces |= 8
				box(Vector3(mn.x, y0 if stands else y0 - SLAB, mn.z), mx, wall, roof, ceiling if f > 0 else wall, faces)
			elif LevelData.is_door(c):
				_door_frame(x, y, f, wall)
			elif LevelData.is_window(c):
				_window_frame(x, y, f, c, wall)
				_window_floor(x, y, f, wall, floor_st, ground, ceiling)
				_window_ceiling(x, y, f, wall, roof, ceiling)
			elif c == "=":
				_low_wall(x, y, f, low)
			elif LevelData.is_ramp(c):
				_ramp(x, y, f, c, wall, floor_st)
			# --- ceilings / roofs
			if _roof_on(x, y, f):
				box(Vector3(mn.x, y0 + H - SLAB, mn.z), Vector3(mx.x, y0 + H, mx.z), wall, roof, ceiling, 4 | 8)


## Is this square and what's around it nothing but open ground?
func _field(x: int, y: int, f: int) -> bool:
	if x < 1 or y < 1 or x + STRIP >= data.width or y + STRIP >= data.height:
		return false
	var row := ",".repeat(STRIP + 2)
	for i in range(y - 1, y + STRIP + 1):
		if (data.storeys[f][i] as String).substr(x - 1, STRIP + 2) != row:
			return false
	return true


func _slab_faces(x: int, y: int, f: int) -> int:
	var faces := 4 | 8
	if data.ch(x + 1, y, f) == "," and data.ch(x - 1, y, f) == "," and data.ch(x, y + 1, f) == "," and data.ch(x, y - 1, f) == "," and data.inside(x + 1, y + 1, f) and data.inside(x - 1, y - 1, f):
		return faces                              # the middle of a field
	var dirs := {1: Vector2i(1, 0), 2: Vector2i(-1, 0), 16: Vector2i(0, 1), 32: Vector2i(0, -1)}
	for bit: int in dirs:
		var d: Vector2i = dirs[bit]
		var n := data.ch(x + d.x, y + d.y, f)
		if data.no_floor(x + d.x, y + d.y, f) or n == "\"" or LevelData.is_ramp(n) or data.is_shaft_void(x + d.x, y + d.y, f) or not data.inside(x + d.x, y + d.y, f):
			faces |= bit
	return faces


## A pit: walls going down into the dark, and nothing to land on.
func _pit(x: int, y: int, th: String) -> void:
	var st := _pit_st(th)
	var low := -Falls.DEPTH
	var mn := Vector3(x * C, low, y * C)
	var mx := Vector3((x + 1) * C, 0.0, (y + 1) * C)
	quad(st, Vector3(mn.x, low, mn.z), Vector3(mn.x, low, mx.z), Vector3(mx.x, low, mx.z), Vector3(mx.x, low, mn.z), Vector3.UP, false)
	for s: Vector2i in WaterMap.SIDES:
		var n := Vector2i(x + s.x, y + s.y)
		if data.is_pit(n.x, n.y, 0):
			continue
		var c := data.ch(n.x, n.y, 0)
		var top := 0.0 if not data.inside(n.x, n.y, 0) or LevelData.is_water(c) or LevelData.is_window(c) else -SLAB
		var a := Vector3(mx.x if s.x > 0 else mn.x, low, mx.z if s.y > 0 else mn.z)       # along that side, from corner to corner
		var b := Vector3(a.x, low, mx.z) if s.x != 0 else Vector3(mx.x, low, a.z)
		var up := Vector3.UP * (top - low)
		var normal := Vector3(-s.x, 0, -s.y)
		if (b - a).cross(up).dot(normal) > 0.0:
			quad(st, a, b, b + up, a + up, normal)
		else:
			quad(st, b, a, a + up, b + up, normal)


## The dip in the floor that a platform lies in while it's at home.
func _hollow(mn: Vector3, mx: Vector3, y0: float, wall: Faces, top: Faces, bottom: Faces) -> void:
	box(Vector3(mn.x, y0 - SLAB, mn.z), Vector3(mx.x, y0 - MovingPlatform.THICK - 0.02, mx.z), wall, top, bottom, 4 | 8)


## Pits have walls of their own: the theme's "pit" row, or its walls, and they fade into the deep. The sidecar's "pit"
## {"deep": colour, "glow": strength} says into what: black without it.
func _pit_st(th: String) -> Faces:
	var row: Dictionary = (Registry.theme(th).get("pit", {}) as Dictionary).merged(data.meta.get("pit", {}), true)
	var look := "%s|pit|%s|%s" % [th, row.get("deep", ""), row.get("glow", 0.0)]
	var k := look + _piece
	if not tools.has(k):
		var st := Faces.new()
		tools[k] = st
		var key := look + ("|drawn" if AmericanoLook.active else "")
		if not _mat_cache.has(key):
			var m: ShaderMaterial = material(th, "pit").duplicate()
			m.set_shader_parameter("band_h", 0.0)
			m.set_shader_parameter("sink", Falls.DEPTH - 2.0)
			m.set_shader_parameter("deep", Color(row.get("deep", "#050508")))
			m.set_shader_parameter("deep_glow", float(row.get("glow", 0.0)))
			_mat_cache[key] = m
		mats[k] = _mat_cache[key]
	return tools[k]


## The bottom and sides of one cell of water (WaterMap.dig says how deep), and on the upper storeys the tank
## it hangs in, seen from the room below.
func _pool(x: int, y: int, f: int, st: Faces, wall: Faces, ceiling: Faces) -> void:
	var c := Vector3i(x, y, f)
	var y0 := f * H
	if f == 0 and water.calm(c):                # out in the middle: flat
		var at := y0 - water.dig(c, (x + 0.5) * C, (y + 0.5) * C)
		quad(st, Vector3(x * C, at, y * C), Vector3(x * C, at, (y + 1) * C), Vector3((x + 1) * C, at, (y + 1) * C), Vector3((x + 1) * C, at, y * C), Vector3.UP)
		return
	var kinds := water.around(c)
	var step := C / WaterMap.N
	var p := {}
	var low := 0.0
	for i in WaterMap.N + 1:
		for j in WaterMap.N + 1:
			var px := x * C + i * step
			var pz := y * C + j * step
			var dig := water.dig_in(c, px, pz, kinds)
			low = maxf(low, dig)
			p[Vector2i(i, j)] = Vector3(px, y0 - dig, pz)
	for i in WaterMap.N:
		for j in WaterMap.N:
			var a: Vector3 = p[Vector2i(i, j)]
			var b: Vector3 = p[Vector2i(i, j + 1)]
			var d: Vector3 = p[Vector2i(i + 1, j + 1)]
			var e: Vector3 = p[Vector2i(i + 1, j)]
			_tri(st, a, b, d)
			_tri(st, a, d, e)
	# straight sides where there's a wall, or dry floor beside deep water
	for s: Vector2i in WaterMap.SIDES:
		var n := Vector3i(x + s.x, y + s.y, f)
		if water.cells.has(n):
			continue
		var top := y0                                  # a wall on an upper storey goes down past the floor by itself
		if data.ch(n.x, n.y, f) == "#" and data.inside(n.x, n.y, f) and not _on_wall(n.x, n.y, f):
			top -= SLAB
		for i in WaterMap.N:
			var a: Vector3
			var b: Vector3
			if s.x != 0:
				a = p[Vector2i(WaterMap.N if s.x > 0 else 0, i)]
				b = p[Vector2i(WaterMap.N if s.x > 0 else 0, i + 1)]
			else:
				a = p[Vector2i(i, WaterMap.N if s.y > 0 else 0)]
				b = p[Vector2i(i + 1, WaterMap.N if s.y > 0 else 0)]
			if minf(a.y, b.y) > top - 0.01:
				continue
			if a.y > top:
				a = a.lerp(b, (a.y - top) / (a.y - b.y))
			elif b.y > top:
				b = b.lerp(a, (b.y - top) / (b.y - a.y))
			var ta := Vector3(a.x, top, a.z)
			var tb := Vector3(b.x, top, b.z)
			var normal := Vector3(-s.x, 0, -s.y)
			if (b - a).cross(tb - a).dot(normal) > 0.0:
				quad(st, a, b, tb, ta, normal)
			else:
				quad(st, b, a, ta, tb, normal)
	if f > 0 and not _full_wall(x, y, f - 1):          # in a wall there's nothing of it to see
		var faces := 8
		var bits := {1: Vector2i(1, 0), 2: Vector2i(-1, 0), 16: Vector2i(0, 1), 32: Vector2i(0, -1)}
		for bit: int in bits:
			var s: Vector2i = bits[bit]
			if not water.cells.has(Vector3i(x + s.x, y + s.y, f)) or water.is_deep(c) != water.is_deep(Vector3i(x + s.x, y + s.y, f)):
				faces |= bit
		box(Vector3(x * C, y0 - low - 0.2, y * C), Vector3((x + 1) * C, y0 - SLAB if _slab_faces(x, y, f) == 12 else y0, (y + 1) * C), wall, null, ceiling, faces)


func _tri(st: Faces, a: Vector3, b: Vector3, c: Vector3) -> void:
	if land:
		a = _up(a)
		b = _up(b)
		c = _up(c)
		for i in 3:
			st.lift.append(Vector2(0.0, _lift))
	var n := (b - a).cross(c - a).normalized()
	var corners := PackedVector3Array([a, c, b])
	st.at.append_array(corners)
	st.out.append_array(PackedVector3Array([n, n, n]))
	if n != Vector3.ZERO:
		collision.append_array(corners)


func _door_frame(x: int, y: int, f: int, wall: Faces) -> void:
	var y0 := f * H
	var mn := Vector3(x * C, y0, y * C)
	var mx := Vector3((x + 1) * C, y0 + H, (y + 1) * C)
	var along_z := passage_along_z(x, y, f)
	var half := 0.95       # half door width
	var th := 0.3          # frame depth (wall thickness around the opening)
	# lintel over the opening
	var shut := _floor_on(x, y, f + 1) or _roof_on(x, y, f) or f < max_storey and data.ch(x, y, f + 1) == "#"
	box(Vector3(mn.x, y0 + LevelData.DOOR_H, mn.z), mx, wall, null, null, 63 & ~4 if shut else 63)
	if along_z:
		# walls fill the cell either side of the 1.9 m opening, thin in z
		var cz := (mn.z + mx.z) * 0.5
		box(Vector3(mn.x, y0, cz - th), Vector3(mn.x + C * 0.5 - half, y0 + LevelData.DOOR_H, cz + th), wall)
		box(Vector3(mn.x + C * 0.5 + half, y0, cz - th), Vector3(mx.x, y0 + LevelData.DOOR_H, cz + th), wall)
	else:
		var cx := (mn.x + mx.x) * 0.5
		box(Vector3(cx - th, y0, mn.z), Vector3(cx + th, y0 + LevelData.DOOR_H, mn.z + C * 0.5 - half), wall)
		box(Vector3(cx - th, y0, mn.z + C * 0.5 + half), Vector3(cx + th, y0 + LevelData.DOOR_H, mx.z), wall)


func _window_frame(x: int, y: int, f: int, c: String, wall: Faces) -> void:
	var y0 := f * H
	var mn := Vector3(x * C, y0, y * C)
	var mx := Vector3((x + 1) * C, y0 + H, (y + 1) * C)
	var sill: float = LevelData.WINDOW_SILL[c]
	var along_z := passage_along_z(x, y, f)
	var th := 0.3
	var lo := Vector3(mn.x, y0, mn.z)
	var hi := Vector3(mx.x, y0, mx.z)
	if along_z:
		var cz := (mn.z + mx.z) * 0.5
		lo.z = cz - th
		hi.z = cz + th
	else:
		var cx := (mn.x + mx.x) * 0.5
		lo.x = cx - th
		hi.x = cx + th
	if sill > 0.0:
		box(lo, Vector3(hi.x, y0 + sill, hi.z), wall)
	box(Vector3(lo.x, y0 + LevelData.DOOR_H, lo.z), Vector3(hi.x, y0 + H, hi.z), wall, null, null, 63 & ~4)


## The halves of a window's cell, one on either side of the glass: which cell each belongs to, and where it is at this height.
func _window_halves(x: int, y: int, f: int, top: float) -> Array:
	var step := Vector2i(0, 1) if passage_along_z(x, y, f) else Vector2i(1, 0)
	var out := []
	for s: int in [-1, 1]:
		var mn := Vector3(x * C, top - SLAB, y * C)
		var mx := Vector3((x + 1) * C, top, (y + 1) * C)
		var axis := 0 if step.x != 0 else 2
		if s < 0: mx[axis] -= C * 0.5
		else: mn[axis] += C * 0.5
		out.append([Vector2i(x, y) + step * s, mn, mx])
	return out


## Windows stand in the middle of their cell, so the floor on either side is carried on up to them.
func _window_floor(x: int, y: int, f: int, wall: Faces, floor_st: Faces, ground: Faces, ceiling: Faces) -> void:
	for h: Array in _window_halves(x, y, f, f * H):
		var n: Vector2i = h[0]
		var c := data.ch(n.x, n.y, f)
		var st := wall
		if data.inside(n.x, n.y, f) and not data.no_floor(n.x, n.y, f) and c != "#" and not LevelData.is_window(c):
			st = floor_st if data.roofed(n.x, n.y, f) else ground
		box(h[1], h[2], wall, st, null, 4)
	if _on_wall(x, y, f):
		return
	var faces := 0 if f > 0 and LevelData.is_window(data.ch(x, y, f - 1)) else 8          # a window sees to its own ceiling
	if f > 0:
		faces |= _slab_faces(x, y, f) & ~12                                                 # a ledge, where nothing goes on beside it
	box(Vector3(x * C, f * H - SLAB, y * C), Vector3((x + 1) * C, f * H, (y + 1) * C), wall, null, ceiling if f > 0 and data.roofed(x, y, f - 1) else wall, faces)


## And so is the ceiling on a side that has one. A floor on top has an underside of its own.
func _window_ceiling(x: int, y: int, f: int, wall: Faces, roof: Faces, ceiling: Faces) -> void:
	var above := data.ch(x, y, f + 1) if f < max_storey else "~"
	var under := above == "#" or LevelData.is_window(above)
	if not under and _floor_on(x, y, f + 1):
		return
	for h: Array in _window_halves(x, y, f, f * H + H):
		var n: Vector2i = h[0]
		var mn: Vector3 = h[1]
		var mx: Vector3 = h[2]
		var indoors := data.inside(n.x, n.y, f) and data.roofed(n.x, n.y, f)
		if under:
			box(mn, mx, wall, null, ceiling if indoors else wall, 8)
		elif indoors and f != hide_roof_storey:
			box(mn, mx, roof, roof, ceiling, 4 | 8)
		else:                                        # open to the sky: only the frame has a top
			var axis := 0 if n.x != x else 2
			var mid := (Vector3(x, 0, y)[axis] + 0.5) * C
			mn[axis] = maxf(mn[axis], mid - 0.3)
			mx[axis] = minf(mx[axis], mid + 0.3)
			box(mn, mx, wall, null, null, 4)


func _low_wall(x: int, y: int, f: int, st: Faces) -> void:
	var y0 := f * H
	var r := data.rot(x, y, f)
	var cx := (x + 0.5) * C
	var cz := (y + 0.5) * C
	var hw := C * 0.5
	var hd := 0.3
	if r % 2 == 0:
		box(Vector3(cx - hw, y0, cz - hd), Vector3(cx + hw, y0 + LevelData.LOW_WALL_H, cz + hd), st)
	else:
		box(Vector3(cx - hd, y0, cz - hw), Vector3(cx + hd, y0 + LevelData.LOW_WALL_H, cz + hw), st)


## A ramp is two cells of the same char rising one storey over 6 m in its direction.
func _ramp(x: int, y: int, f: int, c: String, wall: Faces, top: Faces) -> void:
	var d: Vector2i = LevelData.RAMP_DIR[c]
	var prev := data.ch(x - d.x, y - d.y, f)
	var part := 1 if prev == c else 0          # 0 = low half, 1 = high half
	var y0 := f * H + part * H * 0.5
	var y1 := y0 + H * 0.5
	var mn := Vector3(x * C, f * H, y * C)
	var mx := Vector3((x + 1) * C, f * H, (y + 1) * C)
	# corners of the sloped top, ordered so the low edge is first
	var p00: Vector3
	var p01: Vector3
	var p10: Vector3
	var p11: Vector3
	match c:
		">":
			p00 = Vector3(mn.x, y0, mn.z); p01 = Vector3(mn.x, y0, mx.z); p10 = Vector3(mx.x, y1, mn.z); p11 = Vector3(mx.x, y1, mx.z)
		"<":
			p00 = Vector3(mx.x, y0, mx.z); p01 = Vector3(mx.x, y0, mn.z); p10 = Vector3(mn.x, y1, mx.z); p11 = Vector3(mn.x, y1, mn.z)
		"V":
			p00 = Vector3(mx.x, y0, mn.z); p01 = Vector3(mn.x, y0, mn.z); p10 = Vector3(mx.x, y1, mx.z); p11 = Vector3(mn.x, y1, mx.z)
		"^":
			p00 = Vector3(mn.x, y0, mx.z); p01 = Vector3(mx.x, y0, mx.z); p10 = Vector3(mn.x, y1, mn.z); p11 = Vector3(mx.x, y1, mn.z)
	var n := (p10 - p00).cross(p01 - p00).normalized()
	if n.y < 0.0:
		n = -n
	# top slope (wind so the normal points up)
	if (p01 - p00).cross(p10 - p00).dot(n) > 0.0:
		quad(top, p00, p01, p11, p10, n)
	else:
		quad(top, p00, p10, p11, p01, n)
	# solid underneath: two side walls and the back, down to the storey floor
	var base := f * H - (0.0 if _on_wall(x, y, f) else SLAB)
	var b00 := Vector3(p00.x, base, p00.z)
	var b01 := Vector3(p01.x, base, p01.z)
	var b10 := Vector3(p10.x, base, p10.z)
	var b11 := Vector3(p11.x, base, p11.z)
	_side(wall, b00, b10, p10, p00)
	_side(wall, b01, b11, p11, p01)
	if part == 1:
		_side(wall, b10, b11, p11, p10)
	else:
		_side(wall, b00, b01, p01, p00)


## A vertical quad facing away from the ramp's centre.
func _side(st: Faces, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var n := (c - a).cross(d - b).normalized()          # by its diagonals: two corners may be in one place, where a ramp starts
	if n.length() < 0.5:
		return
	quad(st, a, b, c, d, n)
	quad(st, a, d, c, b, -n)


## Where two different surfaces lie in the same place and face the same way, which flickers: [cell, one, the other].
## For tests, after build(). Only flat ones, and none that nobody can see (_buried).
func doubled() -> Array:
	var out := []
	var seen := {}                      # way and height, and the square of the grid -> [[outline, surface]]
	for k: String in tools:
		var st: Faces = tools[k]
		var what := k.get_slice("|", 0) + "|" + k.get_slice("|", 1)
		for i in range(0, st.at.size() - 5, 6):
			var n := st.out[i]
			var ax := n.abs().max_axis_index()
			if absf(n[ax]) < 0.999 or st.out[i + 3] != n:
				continue
			var lo := st.at[i]
			var hi := st.at[i]
			for j in range(1, 6):
				lo = lo.min(st.at[i + j])
				hi = hi.max(st.at[i + j])
			var u := (ax + 1) % 3
			var v := (ax + 2) % 3
			var r := Rect2(lo[u], lo[v], hi[u] - lo[u], hi[v] - lo[v])
			var line := PackedVector2Array()            # the side of a ramp is no rectangle
			for j: int in [0, 2, 1, 4]:
				line.append(Vector2(st.at[i + j][u], st.at[i + j][v]))
			for cu in range(floori((r.position.x + 0.01) / C), floori((r.end.x - 0.01) / C) + 1):
				for cv in range(floori((r.position.y + 0.01) / C), floori((r.end.y - 0.01) / C) + 1):
					var key := Vector4i(ax * 2 + int(n[ax] > 0.0), roundi(lo[ax] * 1000.0), cu, cv)
					var there: Array = seen.get_or_add(key, [])
					for o: Array in there:
						if o[1] == what:
							continue
						var square := Rect2(cu * C, cv * C, C, C)
						for both: PackedVector2Array in Geometry2D.intersect_polygons(o[0], line):
							var b := Rect2(both[0], Vector2.ZERO)
							var mid := Vector2.ZERO
							for q in both:
								b = b.expand(q)
								mid += q / both.size()
							b = b.intersection(square)
							if b.size.x < 0.02 or b.size.y < 0.02:
								continue
							var p := Vector3.ZERO
							p[ax] = lo[ax] + n[ax] * 0.05
							p[u] = clampf(mid.x, b.position.x, b.end.x)
							p[v] = clampf(mid.y, b.position.y, b.end.y)
							if not _buried(p):
								out.append([Vector3i(floori(p.x / C), floori(p.z / C), floori(p.y / H)), o[1], what])
					there.append([line, what])
	return out


## Is this place inside a wall, a door or window frame, or a ramp?
func _buried(p: Vector3) -> bool:
	var x := floori(p.x / C)
	var y := floori(p.z / C)
	var f := floori(p.y / H)
	var c := data.ch(x, y, f)
	if f < 0 or c == "#":
		return true
	var up := p.y - f * H
	var in_cell := Vector2(p.x / C - x, p.z / C - y)
	if LevelData.is_door(c):
		return up > LevelData.DOOR_H
	if LevelData.is_window(c):
		var off := absf((in_cell.y if passage_along_z(x, y, f) else in_cell.x) - 0.5) * C
		return off < 0.3 and (up > LevelData.DOOR_H or up < float(LevelData.WINDOW_SILL[c]))
	if LevelData.is_ramp(c):
		var d: Vector2i = LevelData.RAMP_DIR[c]
		var along := (in_cell - Vector2(0.5, 0.5)).dot(Vector2(d)) + 0.5
		return up < (along + (1.0 if data.ch(x - d.x, y - d.y, f) == c else 0.0)) * H * 0.5
	return false


## Makes everything into one MeshInstance3D per material under `parent`.
func commit(parent: Node3D) -> void:
	for k in tools:
		var st: Faces = tools[k]
		var mesh := st.commit()
		if mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, mats[k])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.name = "Geo_" + k.replace("|", "_")
		parent.add_child(mi)
	for f in mini(data.floors(), max_storey + 1):
		for w in water.surfaces(f, only):
			parent.add_child(w)
	_ladders(parent)


func _ladders(parent: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	if _hung.is_empty():
		_hung = Ladder.all(data)
	for l: Ladder in _hung:
		if l.cell.z <= max_storey and (only.is_empty() or only.has(l.cell)):
			l.build(st)
			any = true
	if not any:
		return
	var mi := MeshInstance3D.new()
	mi.name = "Ladders"
	mi.mesh = st.commit()
	var th := Registry.theme(data.theme_for(0))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(th.get("ladder", "#d8a83a"))
	m.metallic = 0.3
	m.roughness = 0.55
	mi.material_override = m
	if AmericanoLook.active:
		AmericanoLook.dress(mi)
	parent.add_child(mi)


func collision_body(parent: Node3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "WorldCollision"
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(collision)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	return body
