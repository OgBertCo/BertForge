class_name LevelMesher
extends RefCounted
## Builds a level's static geometry from LevelData (BERT-FORGE §10.6 step 2): floors, ceilings,
## roofs, walls, door frames, window sills / lintels, low walls and ramps, merged with one
## SurfaceTool per material, plus a list of collision triangles. Used by the runtime and the editor.

const SURFACE_SHADER := preload("res://forge/shaders/pixel_surface.gdshader")
const SLAB := 0.3
const C := LevelData.CELL
const H := LevelData.STOREY

static var _mat_cache := {}

var data: LevelData
var tools := {}                # material key -> SurfaceTool
var mats := {}                 # material key -> Material
var collision := PackedVector3Array()
var hide_roof_storey := -1     # editor: leave ceilings off this storey
var max_storey := 999          # editor: build only up to this storey
var skip := {}                 # "f:x:y" -> true for cells something else builds (broken walls)


func _init(d: LevelData) -> void:
	data = d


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


func _st(theme_id: String, surface: String) -> SurfaceTool:
	var k := theme_id + "|" + surface
	if not tools.has(k):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[k] = st
		mats[k] = material(theme_id, surface)
	return tools[k]


## Adds a quad (corners counter-clockwise seen from the front, i.e. along -normal).
func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, collide := true) -> void:
	st.set_normal(n)
	# Godot's front faces are clockwise: emit a, c, b and a, d, c
	for p in [a, c, b, a, d, c]:
		st.set_normal(n)
		st.add_vertex(p)
	if collide:
		collision.append_array(PackedVector3Array([a, c, b, a, d, c]))


## Axis-aligned box. `faces` bits: 1 +x, 2 -x, 4 +y, 8 -y, 16 +z, 32 -z.
## `side_st` / `top_st` / `bottom_st` let the faces use different materials.
func box(mn: Vector3, mx: Vector3, side_st: SurfaceTool, top_st: SurfaceTool = null, bottom_st: SurfaceTool = null, faces := 63, collide := true) -> void:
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
	var wx := int(LevelData.is_solid(data.ch(x - 1, y, f))) + int(LevelData.is_solid(data.ch(x + 1, y, f)))
	var wz := int(LevelData.is_solid(data.ch(x, y - 1, f))) + int(LevelData.is_solid(data.ch(x, y + 1, f)))
	return wx >= wz


func build() -> void:
	for f in mini(data.floors(), max_storey + 1):
		var th := data.theme_for(f)
		var wall := _st(th, "wall")
		var floor_st := _st(th, "floor")
		var ceil := _st(th, "ceiling")
		var roof := _st(th, "roof")
		var low := _st(th, "low_wall")
		# themes with a "ground" surface use it under the open sky, and "floor" indoors
		var ground := _st(th, "ground") if Registry.theme(th).has("ground") else floor_st
		var y0 := f * H
		for y in data.height:
			for x in data.width:
				var c := data.ch(x, y, f)
				var k := LevelData.key(f, x, y)
				var mn := Vector3(x * C, y0, y * C)
				var mx := Vector3((x + 1) * C, y0 + H, (y + 1) * C)
				# --- floor slab under every cell that has a floor
				if not LevelData.is_void(c) and not LevelData.is_ramp(c) and c != "#" and not LevelData.is_window(c) and not data.is_shaft_void(x, y, f):
					box(Vector3(mn.x, y0 - SLAB, mn.z), Vector3(mx.x, y0, mx.z), wall, floor_st if data.roofed(x, y, f) else ground, ceil if f > 0 else wall, _slab_faces(x, y, f))
				# --- walls
				if c == "#" and not skip.has(k):
					var faces := 0
					if not _full_wall(x + 1, y, f): faces |= 1
					if not _full_wall(x - 1, y, f): faces |= 2
					if not _full_wall(x, y + 1, f): faces |= 16
					if not _full_wall(x, y - 1, f): faces |= 32
					if f + 1 >= data.floors() or data.ch(x, y, f + 1) != "#": faces |= 4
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
					var above_has_floor := f + 1 < data.floors() and not LevelData.is_void(above) and not LevelData.is_ramp(above) and above != "#"
					if not above_has_floor and above != "#":
						box(Vector3(mn.x, y0 + H - SLAB, mn.z), Vector3(mx.x, y0 + H, mx.z), wall, roof, ceil, 4 | 8)


func _slab_faces(x: int, y: int, f: int) -> int:
	var faces := 4 | 8
	var dirs := {1: Vector2i(1, 0), 2: Vector2i(-1, 0), 16: Vector2i(0, 1), 32: Vector2i(0, -1)}
	for bit: int in dirs:
		var d: Vector2i = dirs[bit]
		var n := data.ch(x + d.x, y + d.y, f)
		if LevelData.is_void(n) or LevelData.is_ramp(n) or not data.inside(x + d.x, y + d.y, f):
			faces |= bit
	return faces


func _door_frame(x: int, y: int, f: int, wall: SurfaceTool) -> void:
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


func _window_frame(x: int, y: int, f: int, c: String, wall: SurfaceTool) -> void:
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
func _window_ceiling(x: int, y: int, f: int, roof: SurfaceTool, ceil: SurfaceTool) -> void:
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


func _low_wall(x: int, y: int, f: int, st: SurfaceTool) -> void:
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
func _ramp(x: int, y: int, f: int, c: String, wall: SurfaceTool, top: SurfaceTool) -> void:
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
func _side(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var n := (b - a).cross(d - a).normalized()
	if n.length() < 0.5:
		return
	quad(st, a, b, c, d, n)
	quad(st, a, d, c, b, -n)


## Commits every SurfaceTool into one MeshInstance3D per material under `parent`.
func commit(parent: Node3D) -> void:
	for k in tools:
		var st: SurfaceTool = tools[k]
		var mesh := st.commit()
		if mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, mats[k])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.name = "Geo_" + k.replace("|", "_")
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
