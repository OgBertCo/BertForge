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
					cells[Vector3i(x, y, f)] = {"deep": row[x] == "/", "full": false, "open": false, "shaft": false, "surface": f * H - below,
						"hi": f * H - below, "lo": f * H - (deep if row[x] == "/" else shallow),
						"flow": Vector3(way.x, 0, way.y) * float(opt.get("flow", o.get("flow", 0.0))), "hurts": float(opt.get("hurts", o.get("hurts", 0.0)))}
	_fill()


func is_empty() -> bool:
	return cells.is_empty()


## Deep water over deep water: everything joined to the lower one is full.
func _fill() -> void:
	for f in range(data.floors() - 2, -1, -1):
		for c: Vector3i in cells.keys():
			if c.z != f or not cells[c].deep or cells[c].full or not is_deep(c + Vector3i(0, 0, 1)):
				continue
			var top: float = cells[c + Vector3i(0, 0, 1)].surface
			var todo: Array[Vector3i] = [c]
			while not todo.is_empty():
				var at: Vector3i = todo.pop_back()
				var w: Dictionary = cells[at]
				if w.full:
					continue
				var above := at + Vector3i(0, 0, 1)
				w.full = true
				w.surface = top
				w.lo = f * H
				w.hi = (f + 1) * H - LevelMesher.SLAB
				if is_deep(above):
					w.hi = (f + 1) * H
					w.shaft = true
					cells[above].open = true
					cells[above].lo = f * H
				for s: Vector2i in SIDES:
					var n := at + Vector3i(s.x, s.y, 0)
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
	var f := floori(pos.y / H)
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
		var level := f * H - below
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
	var w: Dictionary = cells.get(c, {})
	if w.is_empty() or w.full or w.open:
		return 0.0
	var out := deep if w.deep else shallow
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var kind := _kind(c.x + dx, c.y + dy, c.z) if dx != 0 or dy != 0 else 3
			if kind != (1 if w.deep else 0):
				continue
			var near := Vector2(clampf(px, (c.x + dx) * C, (c.x + dx + 1) * C), clampf(pz, (c.y + dy) * C, (c.y + dy + 1) * C))
			var d := near.distance_to(Vector2(px, pz))
			if w.deep:
				out = minf(out, lerpf(dig(c + Vector3i(dx, dy, 0), near.x, near.y), deep, minf(d / C, 1.0)))
			else:
				out = minf(out, shallow * minf(d / BANK, 1.0))
	return out


## 0 at the water's edge .. 1 a little way out, for the foam.
func _rim(c: Vector3i, px: float, pz: float) -> float:
	var out := 1.0 if cells[c].open else clampf((dig(c, px, pz) - below) / 0.3, 0.0, 1.0)
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var kind := _kind(c.x + dx, c.y + dy, c.z)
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


## The surface of one storey's water, null if it has none.
func surface(f: int, only := {}) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	var step := C / N
	for c: Vector3i in cells:
		if c.z != f or cells[c].full or not only.is_empty() and not only.has(c):
			continue
		any = true
		var at_ := {}
		for i in N + 1:
			for j in N + 1:
				var px := c.x * C + i * step
				var pz := c.y * C + j * step
				at_[Vector2i(i, j)] = [Vector3(px, f * H - below, pz), Vector2(_rim(c, px, pz), 1.0 if cells[c].open else dig(c, px, pz) / deep), _flow(c, px, pz)]
		for i in N:
			for j in N:
				for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var v: Array = at_[Vector2i(i, j) + k]
					st.set_normal(Vector3.UP)
					st.set_uv(v[1])
					st.set_uv2(v[2])
					st.add_vertex(v[0])
	if not any:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "Water_%d" % f
	mi.mesh = st.commit()
	mi.material_override = material(look_of(data, f))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func material(look: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = DRAWN if AmericanoLook.active else SHADER
	for k in ["deep", "shallow", "foam"]:
		m.set_shader_parameter(k, Color(look.get(k, "#5fb6cc")))
	m.set_shader_parameter("murk", float(look.get("murk", 0.5)))
	m.set_shader_parameter("glow", float(look.get("glow", 0.0)))
	return m
