class_name WaterMap
extends RefCounted
## Where a level's water is and how deep (BERT-FORGE §10.9), from its ' and / cells and the sidecar's "water".
## Banks slope down from dry floor into shallow water, and shallow into deep; next to a wall, or where deep
## water meets dry floor, the side of the pool drops straight. Everybody who gets wet asks this, and
## LevelMesher builds the pools and the surface from it.
##
## A deep cell with deep water on the storey above has no surface: the water goes on up. The rooms joined to
## it on its own storey are full to the ceiling, which makes tunnels to dive through.

const C := LevelData.CELL
const H := LevelData.STOREY
const N := 4                     # each cell's ground and surface are a grid of N x N
const BANK := 1.5                # how far out from dry floor the ground gets to its full depth
const BELOW := 0.15              # the surface, under the floor around it
const SHALLOW := 0.55            # the ground, under the floor
const DEEP := 2.4
const SIDES := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const FACING := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]      # by a cell's rot

const SHADER := preload("res://forge/shaders/water.gdshader")
const DRAWN := preload("res://forge/shaders/americano_water.gdshader")

var data: LevelData
var below := BELOW
var shallow := SHALLOW
var deep := DEEP
var cells := {}                  # Vector3i -> {deep, full (no surface here), open (goes on down), shaft (full, with an open one above), surface, hi, lo, flow: Vector3, hurts}
var _columns := {}               # Vector2i -> true where there's water on any storey: most places are dry, and at() is asked all the time
var _rounds := {}                # cell -> around() of it, while something is built
var _keep := false


## Colours and numbers for a level: its theme's "water", with the sidecar's on top. Keys: deep, shallow, foam
## (colours), murk (0 clear .. 1 thick), glow; and in a sidecar surface, wade, depth (metres below the floor),
## flow (m/s) and hurts (damage a second) for every cell that doesn't say itself.
static func look_of(d: LevelData, f := 0) -> Dictionary:
	var w: Variant = d.meta.get("water", {})
	return ({"deep": "#1c5c8c", "shallow": "#5fb6cc", "foam": "#eaf6ff", "murk": 0.5, "glow": 0.0} as Dictionary).merged(
		Registry.theme(d.theme_for(f)).get("water", {}), true).merged(w if w is Dictionary else {}, true)


func _init(d: LevelData) -> void:
	data = d
	var own: Variant = d.meta.get("water", {})
	var o: Dictionary = own if own is Dictionary else {}
	below = clampf(float(o.get("surface", BELOW)), 0.05, 1.4)
	shallow = maxf(clampf(float(o.get("wade", SHALLOW)), 0.2, 1.0), below + 0.1)
	deep = clampf(float(o.get("depth", DEEP)), below + 1.5, 3.4)
	for f in d.floors():
		for y in d.height:
			var row: String = d.storeys[f][y]
			if not row.contains("'") and not row.contains("/"):
				continue
			for x in d.width:
				if LevelData.is_water(row[x]):
					var opt := d.opts(x, y, f)
					var way: Vector2i = FACING[d.rot(x, y, f)]
					var y0 := f * H + lift(x, y)
					_columns[Vector2i(x, y)] = true
					cells[Vector3i(x, y, f)] = {"deep": row[x] == "/", "full": false, "open": false, "shaft": false, "surface": y0 - below,
						"hi": y0 - below, "lo": y0 - (deep if row[x] == "/" else shallow),
						"flow": Vector3(way.x, 0, way.y) * float(opt.get("flow", o.get("flow", 0.0))), "hurts": float(opt.get("hurts", o.get("hurts", 0.0)))}
	_fill()


func is_empty() -> bool:
	return cells.is_empty()


## A lake up in the hills: it's level, so any cell of it says how high it lies.
static func lift(x: int, y: int) -> float:
	return LevelData.land.mid(x, y) if LevelData.land else 0.0


## Deep water over deep water: everything joined to the lower one is full.
func _fill() -> void:
	for f in range(data.floors() - 2, -1, -1):
		for c: Vector3i in cells.keys():
			if c.z != f or not cells[c].deep or cells[c].full or not is_deep(c + Vector3i(0, 0, 1)):
				continue
			var top: float = cells[c + Vector3i(0, 0, 1)].surface
			var todo: Array[Vector3i] = [c]
			while not todo.is_empty():
				var cell: Vector3i = todo.pop_back()
				var w: Dictionary = cells[cell]
				if w.full:
					continue
				var above := cell + Vector3i(0, 0, 1)
				w.full = true
				w.surface = top
				var y0 := f * H + lift(cell.x, cell.y)
				w.lo = y0
				w.hi = y0 + H - LevelMesher.SLAB
				if is_deep(above):
					w.hi = y0 + H
					w.shaft = true
					cells[above].open = true
					cells[above].lo = y0
				for s: Vector2i in SIDES:
					var n := cell + Vector3i(s.x, s.y, 0)
					if is_deep(n) and not cells[n].full:
						todo.append(n)


func is_deep(c: Vector3i) -> bool:
	return cells.has(c) and cells[c].deep


## The water this point is in, {} if none.
func at(pos: Vector3) -> Dictionary:
	if cells.is_empty():
		return {}
	var x := floori(pos.x / C)
	var y := floori(pos.z / C)
	if not _columns.has(Vector2i(x, y)):
		return {}
	var f := floori((pos.y - lift(x, y)) / H)
	for g in [f, f + 1]:
		var w: Dictionary = cells.get(Vector3i(x, y, g), {})
		if not w.is_empty() and pos.y <= float(w.hi) and pos.y >= float(w.lo) - 0.4:
			return w
	return {}


## Where a line from a to b goes into the water, INF if it doesn't.
func crossing(a: Vector3, b: Vector3) -> Vector3:
	if cells.is_empty() or b.y >= a.y or not at(a).is_empty():
		return Vector3.INF
	for f in data.floors():
		var level := f * H - below + lift(floori(b.x / C), floori(b.z / C))
		if a.y > level and b.y < level:
			var p := a.lerp(b, (a.y - level) / (a.y - b.y))
			var w: Dictionary = cells.get(Vector3i(floori(p.x / C), floori(p.z / C), f), {})
			if not w.is_empty() and not w.full:
				return p
	return Vector3.INF


## What's next to a pool: 0 floor to walk down from, 1 shallow, 2 deep, 3 a wall or nothing at all.
func _kind(x: int, y: int, f: int) -> int:
	var c := Vector3i(x, y, f)
	if cells.has(c):
		return 2 if cells[c].deep else 1
	var ch := data.ch(x, y, f)
	return 3 if ch == "#" or LevelData.is_window(ch) or LevelData.is_void(ch) or not data.inside(x, y, f) else 0


## How far the ground is under the storey's floor at a point of this cell.
func dig(c: Vector3i, px: float, pz: float) -> float:
	return dig_in(c, px, pz, around(c))


## While something is built nothing changes, so what's around a cell has to be looked at only once.
func remember(on: bool) -> void:
	_keep = on
	_rounds.clear()


## What the nine cells here are (_kind), row by row.
func around(c: Vector3i) -> PackedByteArray:
	if _rounds.has(c):
		return _rounds[c]
	var out := PackedByteArray()
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			out.append(_kind(c.x + dx, c.y + dy, c.z))
	if _keep:
		_rounds[c] = out
	return out


func dig_in(c: Vector3i, px: float, pz: float, kinds: PackedByteArray) -> float:
	var w: Dictionary = cells.get(c, {})
	if w.is_empty() or w.full or w.open:
		return 0.0
	var out := deep if w.deep else shallow
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if kinds[dy * 3 + dx + 4] != (1 if w.deep else 0) or dx == 0 and dy == 0:
				continue
			var near := Vector2(clampf(px, (c.x + dx) * C, (c.x + dx + 1) * C), clampf(pz, (c.y + dy) * C, (c.y + dy + 1) * C))
			var d := near.distance_to(Vector2(px, pz))
			if w.deep:
				out = minf(out, lerpf(dig(c + Vector3i(dx, dy, 0), near.x, near.y), deep, minf(d / C, 1.0)))
			else:
				out = minf(out, shallow * minf(d / BANK, 1.0))
	return out


## 0 at the water's edge .. 1 a little way out, for the foam.
func _rim(c: Vector3i, px: float, pz: float, ground: float, kinds: PackedByteArray) -> float:
	var out := 1.0 if cells[c].open else clampf((ground - below) / 0.3, 0.0, 1.0)
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var kind := kinds[dy * 3 + dx + 4]
			if kind == 3 or (kind == 0 and cells[c].deep):
				var near := Vector2(clampf(px, (c.x + dx) * C, (c.x + dx + 1) * C), clampf(pz, (c.y + dy) * C, (c.y + dy + 1) * C))
				out = minf(out, near.distance_to(Vector2(px, pz)) / (C / N))
	return out


## Which way it flows at a point, blended from cell to cell.
func _flow(c: Vector3i, px: float, pz: float) -> Vector2:
	var sum := Vector2.ZERO
	var weight := 0.0
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var w: Dictionary = cells.get(c + Vector3i(dx, dy, 0), {})
			if w.is_empty() or w.full:
				continue
			var k := maxf(1.0 - absf(px / C - (c.x + dx + 0.5)), 0.0) * maxf(1.0 - absf(pz / C - (c.y + dy + 0.5)), 0.0)
			sum += Vector2(w.flow.x, w.flow.z) * k
			weight += k
	return sum / maxf(weight, 0.001)


## The surface of one storey's water: one mesh, or on a big level one for every piece of it (LevelMesher). None without water.
func surfaces(f: int, only := {}) -> Array[MeshInstance3D]:
	var lots := {}                          # piece -> its cells
	var one := maxi(data.width, data.height) <= LevelMesher.PIECE * 2
	for c: Vector3i in cells:
		if c.z != f or cells[c].full or not only.is_empty() and not only.has(c):
			continue
		var piece := Vector2i.ZERO if one else Vector2i(c.x / LevelMesher.PIECE, c.y / LevelMesher.PIECE)
		if not lots.has(piece):
			lots[piece] = []
		(lots[piece] as Array).append(c)
	remember(true)
	var out: Array[MeshInstance3D] = []
	for those: Array in lots.values():
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _surface(f, those))
		var mi := MeshInstance3D.new()
		mi.name = "Water_%d" % f if out.is_empty() else "Water_%d_%d" % [f, out.size()]
		mi.mesh = mesh
		mi.material_override = material(look_of(data, f))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.append(mi)
	remember(false)
	return out


func _surface(f: int, those: Array) -> Array:
	var points := PackedVector3Array()
	var out := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var step := C / N
	var still := {}                         # deep or not -> what every corner has where there's nothing but the same water around
	for c: Vector3i in those:
		var still_here := calm(c)
		if still_here and not still.has(cells[c].deep):
			still[cells[c].deep] = _corner(c, (c.x + 0.5) * C, (c.y + 0.5) * C)
		var flows := not still_here and _flows(c)
		var pts := PackedVector3Array()
		var how := PackedVector2Array()
		var goes := PackedVector2Array()
		for i in N + 1:
			for j in N + 1:
				var px := c.x * C + i * step
				var pz := c.y * C + j * step
				pts.append(Vector3(px, float(cells[c].surface), pz))
				how.append(still[cells[c].deep] if still_here else _corner(c, px, pz))
				goes.append(_flow(c, px, pz) if flows else Vector2.ZERO)
		for i in N:
			for j in N:
				var a := i * (N + 1) + j
				var b := a + N + 1
				for k: int in [a, b, b + 1, a, b + 1, a + 1]:
					points.append(pts[k])
					out.append(Vector3.UP)
					uv.append(how[k])
					uv2.append(goes[k])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = out
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	return arrays


## For the foam and the colour: how far from the edge, and how deep.
func _corner(c: Vector3i, px: float, pz: float) -> Vector2:
	var kinds := around(c)
	var ground := dig_in(c, px, pz, kinds)
	return Vector2(_rim(c, px, pz, ground, kinds), 1.0 if cells[c].open else ground / deep)


## Does any of it here go anywhere?
func _flows(c: Vector3i) -> bool:
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var w: Dictionary = cells.get(c + Vector3i(dx, dy, 0), {})
			if not w.is_empty() and w.flow != Vector3.ZERO:
				return true
	return false


## The same water all round, and none of it flows.
func calm(c: Vector3i) -> bool:
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var w: Dictionary = cells.get(c + Vector3i(dx, dy, 0), {})
			if w.is_empty() or w.full or w.open or w.deep != cells[c].deep or w.flow != Vector3.ZERO:
				return false
	return true


static func material(look: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = DRAWN if AmericanoLook.active else SHADER
	for k in ["deep", "shallow", "foam"]:
		m.set_shader_parameter(k, Color(look.get(k, "#5fb6cc")))
	m.set_shader_parameter("murk", float(look.get("murk", 0.5)))
	m.set_shader_parameter("glow", float(look.get("glow", 0.0)))
	return m
