class_name LevelMesher
extends RefCounted
## Builds a level's static geometry from LevelData (BERT-FORGE §10.6 step 2): floors, ceilings,
## roofs, walls, door frames, window sills / lintels, low walls and ramps, merged with one
## mesh per material, plus a list of collision triangles. Used by the runtime and the editor.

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

	func commit_to_arrays() -> Array:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = at
		a[Mesh.ARRAY_NORMAL] = out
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


func _init(d: LevelData) -> void:
	data = d
	water = WaterMap.new(d)


## Shader material for one theme surface ("wall", "floor", "ground", "ceiling", "roof", "low_wall", "trim").
static func material(theme_id: String, surface: String) -> Material:
	var drawn := AmericanoLook.active
	var k := theme_id + "|" + surface + ("|drawn" if drawn else "")
	if _mat_cache.has(k):
		return _mat_cache[k]
	var th: Dictionary = Registry.theme(theme_id)
	var s: Dictionary = th.get(surface, th.get("wall", {}))
	var m := ShaderMaterial.new()
	m.shader = AmericanoLook.surface_shader() if drawn else SURFACE_SHADER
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
	_mat_cache[k] = m
	return m


static func clear_cache() -> void:
	_mat_cache.clear()


func _st(theme_id: String, surface: String) -> Faces:
	var k := theme_id + "|" + surface + _piece
	if not tools.has(k):
		var st := Faces.new()
		tools[k] = st
		mats[k] = material(theme_id, surface)
	return tools[k]


## Adds a quad (corners counter-clockwise seen from the front, i.e. along -normal).
func quad(st: Faces, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, collide := true) -> void:
	# Godot's front faces are clockwise: a, c, b and a, d, c
	var corners := PackedVector3Array([a, c, b, a, d, c])
	st.at.append_array(corners)
	st.out.append_array(PackedVector3Array([n, n, n, n, n, n]))
	if collide:
		collision.append_array(corners)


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
	for f in range(lo.z, hi.z + 1):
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
	var wall := _st(th, "wall")
	var floor_st := _st(th, "floor")
	var ceil := _st(th, "ceiling")
	var roof := _st(th, "roof")
	var low := _st(th, "low_wall")
	# themes with a "ground" surface use it under the open sky, and "floor" indoors
	var ground := _st(th, "ground") if Registry.theme(th).has("ground") else floor_st
	var y0 := f * H
	# only where there's the same ground just below: strips side by side don't end at the same corners, and that can leave pinholes
	var strips: bool = only.is_empty() and f == data.street() and (data.meta.get("ground", false) is String or data.meta.get("ground", false) == true)
	var fields := {}                    # row -> where the squares are that were laid already
	if strips:
		for y in range(lo.y, hi.y - STRIP + 2, STRIP):
			for x in range(lo.x, hi.x - STRIP + 2, STRIP):
				if _field(x, y, f):
					box(Vector3(x * C, y0 - SLAB, y * C), Vector3((x + STRIP) * C, y0, (y + STRIP) * C), wall, ground, ceil if f > 0 else wall, 4 | 8)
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
				box(Vector3(x * C, y0 - SLAB, y * C), Vector3(done * C, y0, (y + 1) * C), wall, ground, ceil if f > 0 else wall, faces)
				continue
			var k := LevelData.key(f, x, y)
			var mn := Vector3(x * C, y0, y * C)
			var mx := Vector3((x + 1) * C, y0 + H, (y + 1) * C)
			# --- floor slab under every cell that has a floor
			if LevelData.is_water(c) and not water.cells[Vector3i(x, y, f)].full and not data.is_shaft_void(x, y, f):
				_pool(x, y, f, _st(th, "pool") if Registry.theme(th).has("pool") else (floor_st if data.roofed(x, y, f) else ground), wall, ceil)
			elif data.is_pit(x, y, f):
				_pit(x, y, th)
			elif c == "\"" and not data.no_floor(x, y, f) and data.under_platform(x, y, f) == "hollow":
				_hollow(mn, mx, y0, wall, floor_st if data.roofed(x, y, f) else ground, ceil if f > 0 else wall)
			elif not data.no_floor(x, y, f) and not LevelData.is_ramp(c) and c != "#" and not LevelData.is_window(c) and not data.is_shaft_void(x, y, f):
				box(Vector3(mn.x, y0 - SLAB, mn.z), Vector3(mx.x, y0, mx.z), wall, floor_st if data.roofed(x, y, f) else ground, ceil if f > 0 else wall, _slab_faces(x, y, f))
			# --- walls
			if c == "#" and not skip.has(k):
				var faces := 0
				if not _full_wall(x + 1, y, f): faces |= 1
				if not _full_wall(x - 1, y, f): faces |= 2
				if not _full_wall(x, y + 1, f): faces |= 16
				if not _full_wall(x, y - 1, f): faces |= 32
				if f + 1 >= data.floors() or f == max_storey or data.ch(x, y, f + 1) != "#": faces |= 4
				if f == 0 or data.ch(x, y, f - 1) != "#": faces |= 8
				box(Vector3(mn.x, y0 - SLAB, mn.z), mx, wall, roof, wall, faces)
			elif LevelData.is_door(c):
				_door_frame(x, y, f, wall)
			elif LevelData.is_window(c):
				_window_frame(x, y, f, c, wall)
				_window_ceiling(x, y, f, roof, ceil)
			elif c == "=":
				_low_wall(x, y, f, low)
			elif LevelData.is_ramp(c):
				_ramp(x, y, f, c, wall, floor_st)
			# --- ceilings / roofs
			if data.roofed(x, y, f) and not (f == hide_roof_storey):
				var above := data.ch(x, y, f + 1) if f + 1 < data.floors() else "~"
				var above_has_floor := f + 1 < data.floors() and not data.no_floor(x, y, f + 1) and not LevelData.is_ramp(above) and above != "#"
				if not above_has_floor and above != "#":
					box(Vector3(mn.x, y0 + H - SLAB, mn.z), Vector3(mx.x, y0 + H, mx.z), wall, roof, ceil, 4 | 8)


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
func _pool(x: int, y: int, f: int, st: Faces, wall: Faces, ceil: Faces) -> void:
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
		for i in WaterMap.N:
			var a: Vector3
			var b: Vector3
			if s.x != 0:
				a = p[Vector2i(WaterMap.N if s.x > 0 else 0, i)]
				b = p[Vector2i(WaterMap.N if s.x > 0 else 0, i + 1)]
			else:
				a = p[Vector2i(i, WaterMap.N if s.y > 0 else 0)]
				b = p[Vector2i(i + 1, WaterMap.N if s.y > 0 else 0)]
			if minf(a.y, b.y) > y0 - 0.01:
				continue
			var ta := Vector3(a.x, y0, a.z)
			var tb := Vector3(b.x, y0, b.z)
			var normal := Vector3(-s.x, 0, -s.y)
			if (b - a).cross(tb - a).dot(normal) > 0.0:
				quad(st, a, b, tb, ta, normal)
			else:
				quad(st, b, a, ta, tb, normal)
	if f > 0:
		var faces := 8
		var bits := {1: Vector2i(1, 0), 2: Vector2i(-1, 0), 16: Vector2i(0, 1), 32: Vector2i(0, -1)}
		for bit: int in bits:
			var s: Vector2i = bits[bit]
			if not water.cells.has(Vector3i(x + s.x, y + s.y, f)) or water.is_deep(c) != water.is_deep(Vector3i(x + s.x, y + s.y, f)):
				faces |= bit
		box(Vector3(x * C, y0 - low - 0.2, y * C), Vector3((x + 1) * C, y0 - SLAB if _slab_faces(x, y, f) == 12 else y0, (y + 1) * C), wall, null, ceil, faces)


func _tri(st: Faces, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	var corners := PackedVector3Array([a, c, b])
	st.at.append_array(corners)
	st.out.append_array(PackedVector3Array([n, n, n]))
	collision.append_array(corners)


func _door_frame(x: int, y: int, f: int, wall: Faces) -> void:
	var y0 := f * H
	var mn := Vector3(x * C, y0, y * C)
	var mx := Vector3((x + 1) * C, y0 + H, (y + 1) * C)
	var along_z := passage_along_z(x, y, f)
	var half := 0.95       # half door width
	var th := 0.3          # frame depth (wall thickness around the opening)
	# lintel over the opening
	box(Vector3(mn.x, y0 + LevelData.DOOR_H, mn.z), mx, wall)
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
	box(Vector3(lo.x, y0 + LevelData.DOOR_H, lo.z), Vector3(hi.x, y0 + H, hi.z), wall)
	# a floor under the window so the slab has no hole
	box(Vector3(mn.x, y0 - SLAB, mn.z), Vector3(mx.x, y0, mx.z), wall, null, null, 4 | 8)


## Windows stand in the middle of their cell, so the roofed side needs the ceiling carried on up to them.
func _window_ceiling(x: int, y: int, f: int, roof: Faces, ceil: Faces) -> void:
	if f == hide_roof_storey:
		return
	var step := Vector2i(0, 1) if passage_along_z(x, y, f) else Vector2i(1, 0)
	var top := f * H + H
	for s in [-1, 1]:
		if not data.inside(x + step.x * s, y + step.y * s, f) or not data.roofed(x + step.x * s, y + step.y * s, f):
			continue
		var mn := Vector3(x * C, top - SLAB, y * C)
		var mx := Vector3((x + 1) * C, top, (y + 1) * C)
		if step.x != 0:
			if s < 0: mx.x -= C * 0.5
			else: mn.x += C * 0.5
		else:
			if s < 0: mx.z -= C * 0.5
			else: mn.z += C * 0.5
		box(mn, mx, roof, roof, ceil, 4 | 8)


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
	var base := f * H - SLAB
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
	var n := (b - a).cross(d - a).normalized()
	if n.length() < 0.5:
		return
	quad(st, a, b, c, d, n)
	quad(st, a, d, c, b, -n)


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
