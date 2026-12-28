class_name Emblem
extends RefCounted
## A sign beside every colour that means something (BERT-FORGE §13.13), so that nobody has to tell the colours apart: the red
## keycard and what it opens wear a triangle, the blue ones a disc, the gold ones a star. A wire's switch and what it works
## share one too. The same shapes are drawn on the screen (draw) and built into the level (plate).

const KEYS := {"red": "triangle", "blue": "disc", "gold": "star"}
const TEAMS := ["triangle", "disc"]                     # red, blue
const WIRES := ["diamond", "hourglass", "ring", "chevron", "bars", "cross", "moon", "corner"]

static var _parts := {}


## The shape as polygons with a radius of about 1, up is up. A few shapes need more than one.
static func parts(shape: String) -> Array:
	if not _parts.has(shape):
		_parts[shape] = _make(shape)
	return _parts[shape]


static func _make(shape: String) -> Array:
	match shape:
		"triangle":
			return [_p([0, -1.0, 1.0, 0.75, -1.0, 0.75])]
		"corner":
			return [_p([-0.85, -0.95, -0.2, -0.95, -0.2, 0.25, 0.9, 0.25, 0.9, 0.9, -0.85, 0.9])]
		"diamond":
			return [_p([0, -1.05, 0.8, 0, 0, 1.05, -0.8, 0])]
		"star":
			var s := PackedVector2Array()
			for i in 10:
				s.append(Vector2.from_angle(-PI / 2.0 + TAU * i / 10.0) * (1.08 if i % 2 == 0 else 0.46))
			return [s]
		"cross":
			return [_p([-0.32, -1, 0.32, -1, 0.32, -0.32, 1, -0.32, 1, 0.32, 0.32, 0.32, 0.32, 1, -0.32, 1, -0.32, 0.32, -1, 0.32, -1, -0.32, -0.32, -0.32])]
		"hourglass":
			return [_p([-0.85, -1, 0.85, -1, 0.1, 0, -0.1, 0]), _p([-0.1, 0, 0.1, 0, 0.85, 1, -0.85, 1])]
		"chevron":
			return [_p([0, -0.95, 1, 0.05, 1, 0.85, 0, -0.15, -1, 0.85, -1, 0.05])]
		"bars":
			return [_p([-0.95, -0.85, 0.95, -0.85, 0.95, -0.25, -0.95, -0.25]), _p([-0.95, 0.25, 0.95, 0.25, 0.95, 0.85, -0.95, 0.85])]
		"ring":
			var out := []
			for i in 16:
				var a := Vector2.from_angle(TAU * i / 16.0)
				var b := Vector2.from_angle(TAU * (i + 1) / 16.0)
				out.append(PackedVector2Array([a, b, b * 0.55, a * 0.55]))
			return out
		"moon":
			var strips := []                              # between two arcs that meet at the tips
			for i in 12:
				var at := func(k: float) -> Array: return [Vector2.from_angle(deg_to_rad(lerpf(50.0, 310.0, k))) - Vector2(0.15, 0),
					Vector2(0.4, 0) + Vector2.from_angle(deg_to_rad(lerpf(83.0, 277.0, k))) * 0.772]
				var a: Array = at.call(i / 12.0)
				var b: Array = at.call((i + 1) / 12.0)
				strips.append(PackedVector2Array([a[0], b[0], b[1]] if i == 0 else [a[0], b[0], a[1]] if i == 11 else [a[0], b[0], b[1], a[1]]))
			return strips
	var d := PackedVector2Array()
	for i in 20:
		d.append(Vector2.from_angle(TAU * i / 20.0) * 0.92)
	return [d]


static func _p(n: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n.size() / 2:
		out.append(Vector2(n[i * 2], n[i * 2 + 1]))
	return out


## On the screen, `r` pixels big, with a dark rim unless `rim` is 0.
static func draw(on: CanvasItem, shape: String, at: Vector2, r: float, c: Color, rim := 1.2) -> void:
	var t := Transform2D(0.0, Vector2.ONE * r, 0.0, at)
	if rim > 0.0:
		for poly: PackedVector2Array in parts(shape):
			var line := t * poly
			line.append(line[0])
			on.draw_polyline(line, Color(0, 0, 0, 0.85 * c.a), rim * 2.0, true)
	for poly: PackedVector2Array in parts(shape):
		on.draw_colored_polygon(t * poly, c)


## In the level: a dark plate with the shape on it, facing `out`, `r` metres big. Without a plate only the shape.
static func plate(on: Node3D, shape: String, r: float, at: Vector3, out: Vector3, c := Color("#f4f6fb"), with_plate := true) -> Node3D:
	var root := Node3D.new()
	root.position = at
	root.basis = Basis.looking_at(-out, Vector3.UP if absf(out.y) < 0.9 else Vector3.FORWARD)
	root.set_meta("emblem", shape)
	on.add_child(root)
	if with_plate:
		Elevator._box(root, Vector3(r * 2.9, r * 2.9, 0.02), Vector3(0, 0, 0.01), Elevator._metal(Color("#14161d")))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(shape)
	mi.scale = Vector3(r, r, 1.0)
	mi.position.z = 0.024 if with_plate else 0.004
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root


## The shape as a flat mesh in the xy plane, seen from +z.
static func mesh(shape: String) -> ArrayMesh:
	var v := PackedVector3Array()
	for poly: PackedVector2Array in parts(shape):
		var tri := Geometry2D.triangulate_polygon(poly)
		for i in tri:
			v.append(Vector3(poly[i].x, -poly[i].y, 0.0))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(Vector3.BACK)
	a[Mesh.ARRAY_NORMAL] = n
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


## Keycards a character carries, on the HUD: a card for each, with its sign.
class Cards:
	extends Control
	const W := 30.0
	const H := 20.0
	var who: Node
	var _had := []

	func _init() -> void:
		custom_minimum_size = Vector2(0, H)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func look() -> void:
		var keys: Variant = who.get("keys") if is_instance_valid(who) else null
		var have := KEYS.keys().filter(func(k: String) -> bool: return keys is Dictionary and keys.get(k, false) == true)
		if have != _had:
			_had = have
			visible = not have.is_empty()
			queue_redraw()

	func _draw() -> void:
		for i in _had.size():
			var r := Rect2(i * (W + 6.0), 0, W, H)
			draw_rect(r.grow(1.5), Color(0, 0, 0, 0.75))
			draw_rect(r, Palette.of("key_" + _had[i]))
			Emblem.draw(self, KEYS[_had[i]], r.get_center(), 6.0, Color("#f4f6fb"), 1.4)
