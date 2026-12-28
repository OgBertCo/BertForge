class_name MapDraw
extends RefCounted
## Draws a map of what the player has seen (SeenMap) with what they may know on it (Wayfinder): for the
## minimap in the corner and the big map (BERT-FORGE §13.8).

static var GOAL: Color:
	get: return Palette.of("goal")
static var EXTRA: Color:                  # an optional one
	get: return Palette.of("goal_extra")
static var ME: Color:
	get: return Palette.of("you")


## `at`: from cells to pixels on `on`. Everything else is drawn upright, however the map is turned.
static func level(on: CanvasItem, m: SeenMap, f: int, at: Transform2D) -> void:
	on.draw_set_transform_matrix(at)
	on.draw_texture(m.picture(f), Vector2.ZERO)
	on.draw_set_transform_matrix(Transform2D.IDENTITY)


## What stands in the cells, for whoever can't go by their colours. Only where a cell is big enough to show it.
static func places(on: CanvasItem, m: SeenMap, f: int, at: Transform2D) -> void:
	var px := at.basis_xform(Vector2.RIGHT).length()
	if px < 7.0:
		return
	for y in m.data.height:
		for x in m.data.width:
			var what := m.kind(x, y, f)
			if what != "" and m.seen(Vector3i(x, y, f)):
				symbol(on, what, at * (Vector2(x, y) + Vector2(0.5, 0.5)), px * 0.5)


## One of them round `p`, `r` pixels to each side. The legend shows the same.
static func symbol(on: CanvasItem, what: String, p: Vector2, r: float) -> void:
	var ink := Color(0.04, 0.05, 0.08, 0.85)
	var thick := maxf(r * 0.24, 1.0)
	match what:
		"stairs":
			for i in 3:
				var y := (i - 1) * r * 0.6
				on.draw_line(p + Vector2(-r * 0.7, y), p + Vector2(r * 0.7, y), ink, thick)
		"ladder":
			for s: float in [-1.0, 1.0]:
				on.draw_line(p + Vector2(s * r * 0.5, -r * 0.85), p + Vector2(s * r * 0.5, r * 0.85), ink, thick)
				on.draw_line(p + Vector2(-r * 0.5, s * r * 0.35), p + Vector2(r * 0.5, s * r * 0.35), ink, thick)
		"switch":
			on.draw_circle(p, r * 0.5, ink)
		"platform":
			on.draw_rect(Rect2(p - Vector2.ONE * r * 0.6, Vector2.ONE * r * 1.2), ink, false, thick)
		"lift":
			_lift(on, p, r / 5.5)
		"rope":
			on.draw_line(p + Vector2(-r, r * 0.6), p + Vector2(r, -r * 0.6), SeenMap.ROPE, thick * 1.3, true)
		"hook":
			on.draw_arc(p, r * 0.6, 0.0, TAU, 14, SeenMap.ROPE, thick * 1.2, true)
		"goal":
			Emblem.draw(on, "diamond", p, r * 0.95, GOAL, 0.6)
		"you":
			on.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r * 0.75, r * 0.85), p + Vector2(0, r * 0.4), p + Vector2(-r * 0.75, r * 0.85)]), ME)


## Circles {at (metres), r, color, shade: true = darkens what lies outside} and ways {from, to, color}.
static func shapes(on: CanvasItem, rows: Array, at: Transform2D, k: float, box: Rect2) -> void:
	for r: Dictionary in rows:
		if r.has("to"):
			on.draw_dashed_line(at * (r.from / LevelData.CELL), at * (r.to / LevelData.CELL), r.color, 1.6 * k, 7.0 * k, true, true)
			continue
		var mid := at * (r.at / LevelData.CELL) as Vector2
		var px := maxf(at.basis_xform(Vector2(float(r.r) / LevelData.CELL, 0)).length(), 1.5)
		if r.get("shade", false) == true and box.has_area():
			_outside(on, mid, px, box, Color(r.color, 0.22))
		on.draw_arc(mid, px, 0.0, TAU, 96, r.color, 1.7 * k, true)


## Everything in the box but the circle: a strip for every few pixels of height.
static func _outside(on: CanvasItem, mid: Vector2, r: float, box: Rect2, c: Color) -> void:
	const STEP := 2.0
	var y := box.position.y
	while y < box.end.y:
		var h := minf(STEP, box.end.y - y)
		var dy := y + h * 0.5 - mid.y
		var half := sqrt(maxf(r * r - dy * dy, 0.0))
		var a := clampf(mid.x - half, box.position.x, box.end.x)
		var b := clampf(mid.x + half, box.position.x, box.end.x)
		if half <= 0.0:
			on.draw_rect(Rect2(box.position.x, y, box.size.x, h), c)
		else:
			if a > box.position.x:
				on.draw_rect(Rect2(box.position.x, y, a - box.position.x, h), c)
			if b < box.end.x:
				on.draw_rect(Rect2(b, y, box.end.x - b, h), c)
		y += STEP


static func cell_of(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z) / LevelData.CELL


## The people and places of storey `f`. `edge`: exact goals and rings outside this rectangle stick to its rim.
static func marks(on: CanvasItem, m: SeenMap, f: int, at: Transform2D, way: Wayfinder, me: Node3D, k: float, edge := Rect2()) -> void:
	for c: Vector2i in m.level.elevators:
		var el: Elevator = m.level.elevators[c]
		if el.stops.has(f) and m.seen(Vector3i(c.x, c.y, f)):
			_lift(on, at * (Vector2(c) + Vector2(0.5, 0.5)), k)
	for z in m.level.ziplines:
		_cable(on, m, z, f, at, k)
	for g in m.level.grapples:
		var c := GrapplePoint.node_of(m.data, g.global_position)
		if m.seen(c) and (c.z == f or g.lands and LevelData.world_to_cell(g.land + Vector3.UP * 0.05).z == f) and (me.get("grapple") == null or me.grapple.how != "none"):
			on.draw_arc(at * cell_of(g.global_position), 2.6 * k, 0.0, TAU, 14, SeenMap.ROPE if g.runs() else Color(SeenMap.ROPE, 0.4), 1.4 * k, true)
	for d: Door in m.level.get_tree().get_nodes_in_group("door"):         # the sign of the keycard a door still wants
		if d.lock_color != "" and not d.unlocked and d.cell.z == f and m.seen(d.cell):
			Emblem.draw(on, Emblem.KEYS[d.lock_color], at * cell_of(d.global_position), 3.4 * k, (Door.LOCK_COLORS[d.lock_color] as Color).lightened(0.25), 1.0 * k)
	if way:
		for g: Dictionary in way.shown():
			_goal(on, g, f, at, k, edge)
	for r: Dictionary in (HUD.current.marks if HUD.current else []):
		if LevelData.world_to_cell((r.pos as Vector3) + Vector3.DOWN * 0.8).z == f:
			var p := at * cell_of(r.pos)
			if edge.has_area() and not edge.has_point(p):
				p = p.clamp(edge.position + Vector2.ONE * 6.0 * k, edge.end - Vector2.ONE * 6.0 * k)
			MarksView.sign_at(on, str(r.get("shape", "spot")), p, r.color, 0.8 * k, str(r.get("sign", "")))
	var show := str(Game.settings.get("map_enemies", "seen"))
	if show == "all" and ArenaMatch.current and ArenaMatch.current.royale:
		show = "seen"                    # finding them is the game
	if show != "off":
		for e: Node3D in _foes(me):
			if LevelData.world_to_cell(e.global_position).z != f or (show != "all" and not m.spotted.has(e.get_instance_id())):
				continue
			var st: Variant = e.get("state")
			_foe(on, at * cell_of(e.global_position), 3.3 * k, st == null or st == "chase", st == "search", edge)
	for n: Node3D in _friends(me):
		if LevelData.world_to_cell(n.global_position).z == f:
			_dot(on, at * cell_of(n.global_position), 2.6 * k, UiKit.WARN if n.get("dead") == true else Palette.of("friend"), edge)
	if m.data.plan_at(me.global_position) == f:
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


## An enemy is a triangle: full once they're after somebody, with a dark middle while they only look about, hollow when they don't know.
static func _foe(on: CanvasItem, p: Vector2, r: float, after: bool, looking: bool, edge: Rect2) -> void:
	if edge.has_area() and not edge.has_point(p):
		return
	Emblem.draw(on, "triangle", p, r, Palette.of("foe" if after else "foe_search" if looking else "foe_calm"), 1.0)
	if not after:
		Emblem.draw(on, "triangle", p + Vector2(0, r * 0.06), r * (0.36 if looking else 0.56), Color(0.05, 0.05, 0.08), 0.0)


## A zipline on the storeys it touches, as far as its start or its end has been seen; an arrow for where it takes you.
static func _cable(on: CanvasItem, m: SeenMap, z: Zipline, f: int, at: Transform2D, k: float) -> void:
	if not is_instance_valid(z) or z.links().is_empty():
		return
	var a: Vector3i = z.links()[0][0]
	var b: Vector3i = z.links()[0][1]
	if f < mini(a.z, b.z) or f > maxi(a.z, b.z) or not (m.seen(a) or m.seen(b)):
		return
	var from := at * cell_of(z.global_position)
	var to := at * cell_of(z.global_position + z.to)
	var col := SeenMap.ROPE if z.runs() else Color(SeenMap.ROPE, 0.35)
	on.draw_line(from, to, col, 1.4 * k, true)
	for end: Array in [[to, (to - from).normalized()]] + ([[from, (from - to).normalized()]] if z.both else []):
		var way: Vector2 = end[1]
		var side := Vector2(-way.y, way.x)
		on.draw_colored_polygon(PackedVector2Array([end[0], end[0] - way * 6.0 * k + side * 3.0 * k, end[0] - way * 6.0 * k - side * 3.0 * k]), col)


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
