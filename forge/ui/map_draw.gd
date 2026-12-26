class_name MapDraw
extends RefCounted
## Draws a map of what the player has seen (SeenMap) with what they may know on it (Wayfinder): for the
## minimap in the corner and the big map (BERT-FORGE §13.8).

const GOAL := Color("#ffc94a")
const EXTRA := Color("#9fd6ff")           # an optional one
const ME := Color("#3de0ff")


## `at`: from cells to pixels on `on`. Everything else is drawn upright, however the map is turned.
static func level(on: CanvasItem, m: SeenMap, f: int, at: Transform2D) -> void:
	on.draw_set_transform_matrix(at)
	on.draw_texture(m.picture(f), Vector2.ZERO)
	on.draw_set_transform_matrix(Transform2D.IDENTITY)


static func cell_of(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z) / LevelData.CELL


## The people and places of storey `f`. `edge`: exact goals and rings outside this rectangle stick to its rim.
static func marks(on: CanvasItem, m: SeenMap, f: int, at: Transform2D, way: Wayfinder, me: Node3D, k: float, edge := Rect2()) -> void:
	for c: Vector2i in m.level.elevators:
		var el: Elevator = m.level.elevators[c]
		if el.stops.has(f) and m.seen(Vector3i(c.x, c.y, f)):
			_lift(on, at * (Vector2(c) + Vector2(0.5, 0.5)), k)
	if way:
		for g: Dictionary in way.shown():
			_goal(on, g, f, at, k, edge)
	var show := str(Game.settings.get("map_enemies", "seen"))
	if show != "off":
		for e: Node3D in _foes(me):
			if LevelData.world_to_cell(e.global_position).z != f or (show != "all" and not m.spotted.has(e.get_instance_id())):
				continue
			var st: Variant = e.get("state")
			var col := Color(1, 0.3, 0.3) if st == null or st == "chase" else (Color(1, 0.8, 0.3) if st == "search" else Color(0.85, 0.85, 0.85))
			_dot(on, at * cell_of(e.global_position), 2.6 * k, col, edge)
	for n: Node3D in _friends(me):
		if LevelData.world_to_cell(n.global_position).z == f:
			_dot(on, at * cell_of(n.global_position), 2.6 * k, UiKit.WARN if n.get("dead") == true else Color(0.4, 1.0, 0.5), edge)
	if LevelData.world_to_cell(me.global_position).z == f:
		var fwd := -me.global_basis.z
		var dir := at.basis_xform(Vector2(fwd.x, fwd.z)).normalized()
		var p := at * cell_of(me.global_position)
		var side := Vector2(-dir.y, dir.x)
		var tip := PackedVector2Array([p + dir * 7.0 * k, p - dir * 4.0 * k + side * 4.5 * k, p - dir * 2.0 * k, p - dir * 4.0 * k - side * 4.5 * k])
		on.draw_colored_polygon(tip, ME)
		tip.append(tip[0])
		on.draw_polyline(tip, Color(0, 0, 0, 0.8), 1.0, true)


static func _foes(me: Node3D) -> Array:
	return me.get_tree().get_nodes_in_group("combatant").filter(func(n: Node) -> bool: return n != me and n.is_alive() and Combat.hostile(me, n))


static func _friends(me: Node3D) -> Array:
	var t := me.get_tree()
	var out := t.get_nodes_in_group("companion") + t.get_nodes_in_group("escort").filter(func(n: Node) -> bool: return n.following and not n.arrived_exit)
	for n in t.get_nodes_in_group("combatant"):
		if n != me and n is ForgePlayer and not out.has(n) and not Combat.hostile(me, n) and n.is_alive():
			out.append(n)
	return out


static func _dot(on: CanvasItem, p: Vector2, r: float, c: Color, edge: Rect2) -> void:
	if edge.has_area() and not edge.has_point(p):
		return
	on.draw_circle(p, r + 1.0, Color(0, 0, 0, 0.7))
	on.draw_circle(p, r, c)


static func _lift(on: CanvasItem, p: Vector2, k: float) -> void:
	for s: float in [-1.0, 1.0]:
		on.draw_colored_polygon(PackedVector2Array([p + Vector2(0, 4.5 * s) * k, p + Vector2(-3, 1.0 * s) * k, p + Vector2(3, 1.0 * s) * k]), Color.WHITE)


## A diamond where it is; a ring if it's only roughly there. An arrow beside it: on a floor above or below.
static func _goal(on: CanvasItem, g: Dictionary, f: int, at: Transform2D, k: float, edge: Rect2) -> void:
	var p := at * cell_of(g.pos)
	var col := EXTRA if g.optional else GOAL
	var far := edge.has_area() and not edge.has_point(p)
	if far:
		var mid := edge.get_center()
		var d := p - mid
		var half := edge.size * 0.5 - Vector2.ONE * 5.0 * k
		p = mid + d * minf(half.x / maxf(absf(d.x), 0.01), half.y / maxf(absf(d.y), 0.01))
	var up := LevelData.world_to_cell(g.pos).z - f
	if not g.exact:
		col.a = g.strength
		if far:
			on.draw_circle(p, 5.0 * k, Color(col, 0.45 * col.a))
			return
		var r := at.basis_xform(Vector2(float(g.radius) / LevelData.CELL, 0)).length()
		on.draw_circle(p, r, Color(col, 0.16 * col.a))
		on.draw_arc(p, r, 0.0, TAU, 40, Color(col, 0.75 * col.a), 1.5, true)
	else:
		var s := 5.0 * k
		var pts := PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0)])
		on.draw_colored_polygon(pts, Color(col, 1.0 if up == 0 else 0.55))
		pts.append(pts[0])
		on.draw_polyline(pts, Color(0, 0, 0, 0.85), 1.5, true)
	if up != 0:
		var way := -1.0 if up > 0 else 1.0
		var q := p + Vector2(9.0 * k, 0) if g.exact else p
		on.draw_colored_polygon(PackedVector2Array([q + Vector2(0, 4.0 * way) * k, q + Vector2(-3.5, -2.5 * way) * k, q + Vector2(3.5, -2.5 * way) * k]), col)
