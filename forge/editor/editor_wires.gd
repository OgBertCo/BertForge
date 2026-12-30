class_name EditorWires
extends Node3D
## Switches and routes in the level editor (BERT-FORGE §10.11, §11.2). Draws a line from every switch to what it works, in
## the colour both will have in the game, and the route of every moving platform. N on something selected connects it: click
## what it works, or what works it. T on a moving platform draws its route, stop by stop; on an enemy, its patrol.
## What can be connected is either a cell (Vector3i) or something placed freely (its index in the sidecar's props).

const FADED := 0.4
const ROUNDS := Color("#ff8a6a")
const HIGH := {"plate": 0.25, "target": 2.1}

var ed: LevelEditor
var mode := ""                  # "" | "works" (click what it works) | "by" (click what works it) | "route"
var from: Variant = null
var _wires: Node3D
var _next: Node3D               # from the last stop to the cursor
var _next_for: Variant = null


func _ready() -> void:
	_wires = Node3D.new()
	add_child(_wires)
	_next = Node3D.new()
	add_child(_next)


func busy() -> bool:
	return mode != ""


# ------------------------------------------------------------------ what's there

func opts_of(t: Variant) -> Dictionary:
	if t is int:
		var props: Array = ed.data.meta.get("props", [])
		return props[t] if t >= 0 and t < props.size() else {}
	return ed.data.opts(t.x, t.y, t.z) if t is Vector3i else {}


func put(t: Variant, opt: String, v: Variant) -> void:
	var none: bool = v is String and v == "" or v is Array and v.is_empty()
	if t is int:
		if none:
			opts_of(t).erase(opt)
		else:
			opts_of(t)[opt] = v
	else:
		ed._set_opt(t, opt, "" if none else v)


func turns(t: Variant) -> bool:
	if t is int:
		return opts_of(t).has("camera") or opts_of(t).has("alarm") or opts_of(t).get("sell", "") in ["wire", "trap"]
	return t is Vector3i and Wires.can_turn(ed.data.ch(t.x, t.y, t.z))


func is_workable(t: Variant) -> bool:
	if t is int:
		var p := opts_of(t)
		return p.has("light") or p.has("grapple") or p.has("camera") or p.has("alarm") or p.has("arc") or Registry.prop(str(p.get("prop", ""))).has("light")
	return t is Vector3i and Wires.can_be_worked(ed.data.ch(t.x, t.y, t.z))


func title(t: Variant) -> String:
	if t is int and opts_of(t).has("grapple"):
		return str(GrapplePoint.KINDS.get(str(opts_of(t).grapple), {}).get("name", "Grapple point"))
	if t is int and Stands.is_one(opts_of(t)):
		return Stands.title(opts_of(t))
	if t is int and turns(t):
		return "Alarm" if opts_of(t).has("alarm") else str(WatchCamera.KINDS.get(str(opts_of(t).camera), {}).get("name", "Camera"))
	if t is int:
		return "Light" if opts_of(t).has("light") else str(Registry.prop(str(opts_of(t).get("prop", ""))).get("name", "Prop"))
	var c: Vector3i = t
	return "%s (%d, %d%s)" % [EditorCatalog.for_cell(ed.data.ch(c.x, c.y, c.z), opts_of(c)).get("label", "Cell"), c.x, c.y, ", storey %d" % (c.z + 1) if c.z != ed.storey else ""]


## The one that's selected, if it's something to connect.
func chosen() -> Variant:
	match ed.selection.get("type", ""):
		"cell":
			return ed.selection.cell
		"prop":
			return int(ed.selection.index)
	return null


## All ends of a wire: cells, and things placed freely.
func ends(wire: String) -> Dictionary:
	var out := {"from": [], "to": []}
	for k: String in ed.data.meta.get("opts", {}):
		var o: Dictionary = ed.data.meta.opts[k]
		if str(o.get("wire", "")) == wire:
			out.from.append(LevelData.parse_key(k))
		if Wires.heard(o).has(wire):
			out.to.append(LevelData.parse_key(k))
	var props: Array = ed.data.meta.get("props", [])
	for i in props.size():
		if Wires.heard(props[i]).has(wire) or str(props[i].get("needs", "")) == wire:
			out.to.append(i)
		if str(props[i].get("wire", "")) == wire:
			out.from.append(i)
	return out


# ------------------------------------------------------------------ connecting

func begin(how: String) -> bool:
	var t: Variant = chosen()
	if t == null or how == "route" and not _goes(t):
		ed.message("Select a moving platform, a zipline or an enemy first (Q)" if how == "route" else "Select a switch, or something it could work, first (Q)")
		return false
	if how == "":
		how = "works" if turns(t) and (t is int or ed.data.ch(t.x, t.y, t.z) == Switch.CHAR or not is_workable(t)) else ("by" if is_workable(t) else "")
		if how == "":
			ed.message("That can't be worked by a switch, and it's none itself")
			return false
	mode = how
	from = t
	ed.set_tool("select", true)
	_next_for = null
	rebuild()
	return true


## Done. What it started from is selected again, whatever storey that was on.
func stop() -> void:
	if mode == "":
		return
	var t: Variant = from
	leave()
	if t is Vector3i:
		if t.z != ed.storey:
			ed.set_storey(t.z)
		ed.selection = {"type": "cell", "cell": t}
	ed._update_selection_box()
	ed._refresh_inspector()
	rebuild()


func leave() -> void:
	mode = ""
	from = null
	_next_for = null
	for c in _next.get_children():
		c.queue_free()


func _goes(t: Variant) -> bool:
	return _is_line(t) or _walks(t) or t is Vector3i and ed.data.ch(t.x, t.y, t.z) == MovingPlatform.CHAR and str(opts_of(t).get("platform", "moving")) == "moving"


## An enemy that can go its rounds.
func _walks(t: Variant) -> bool:
	return t is Vector3i and Registry.level_char(ed.data.ch(t.x, t.y, t.z)).get("kind", "") == "enemy"


func _tint(c: Vector3i) -> Color:
	return ROUNDS if _walks(c) else MovingPlatform.tint(ed.data, c, opts_of(c))


## A zipline has only one place to go to.
func _is_line(t: Variant) -> bool:
	return t is Vector3i and ed.data.ch(t.x, t.y, t.z) == Zipline.CHAR


## Connects a switch with something it works, or lets go of it if it did.
func connect_to(source: Variant, target: Variant) -> void:
	ed.snapshot()
	var w := str(opts_of(source).get("wire", ""))
	if w == "":
		var stem := ("hook" if opts_of(target).has("grapple") else ("alarm" if turns(target) else "light")) if target is int else str({Zipline.CHAR: "zipline", "D": "gate" if opts_of(target).get("door", "") == "gate" else "door", MovingPlatform.CHAR: "platform", Hazards.CHAR: "trap", "E": "elevator",
			"X": "exit", "l": "light", "J": "pad", "%": "terminal"}.get(ed.data.ch(target.x, target.y, target.z), "wire"))
		w = Wires.free_name(ed.data, stem)
		put(source, "wire", w)
	var on: Array = _list(opts_of(target).get("on", []))
	var had := on.filter(func(x: Variant) -> bool: return str(x).trim_prefix("!") == w)
	if had.is_empty():
		on.append(w)
	else:
		on = on.filter(func(x: Variant) -> bool: return str(x).trim_prefix("!") != w)
	_say_on(target, on)
	ed.message(("%s works %s" if had.is_empty() else "%s doesn't work %s any more") % [title(source), title(target)])
	ed.mark_dirty(false)


static func _list(on: Variant) -> Array:
	return (on as Array).duplicate() if on is Array else ([on] if str(on) != "" else [])


func _say_on(t: Variant, on: Array) -> void:
	put(t, "on", on[0] if on.size() == 1 else on)
	if on.size() < 2:
		put(t, "any", "")


## Something in the level was clicked.
func click(cell: Vector3i, prop: int) -> void:
	if mode == "route":
		if cell.x >= 0:
			add_stop(cell)
		return
	var t: Variant = null
	if prop >= 0 and (is_workable(prop) if mode == "works" else turns(prop)):
		t = prop
	elif cell.x >= 0:
		t = cell
	if t == null:
		return
	if mode == "works":
		if not is_workable(t):
			ed.message("A switch can't work that. Doors, platforms, ziplines, lights, traps, jump pads, terminals, elevators and the exit it can")
		elif _same(t, from):
			ed.message("That's the switch itself")
		else:
			connect_to(from, t)
	elif not turns(t):
		ed.message("That's no switch. Levers, buttons, plates and targets are; terminals, triggers, pickups and enemies can be")
	elif _same(t, from):
		ed.message("It can't work itself")
	else:
		connect_to(t, from)


# ------------------------------------------------------------------ routes

func stops() -> Array:
	return opts_of(from).get("stops", []) if from != null else []


## One more stop, where the cursor is. The last one again takes it away.
func add_stop(c: Vector3i) -> void:
	var home: Vector3i = from
	if _is_line(from):
		_run_to(home, c)
		return
	var all := stops().duplicate(true)
	var up := (c.z - home.z) * LevelData.STOREY
	ed.snapshot()
	if not all.is_empty() and int(all[-1][0]) == c.x - home.x and int(all[-1][1]) == c.y - home.y and is_equal_approx(_up(all[-1]), up):
		all.pop_back()
	elif c == home and all.is_empty():
		ed.message("That's where it starts. Click where it goes next, on another storey too (PgUp / PgDn)")
		ed.drop_snapshot()
		return
	else:
		if _walks(home) and not Ladder.stands(ed.data, c):
			ed.message("Nobody can stand there")
			ed.drop_snapshot()
			return
		all.append([c.x - home.x, c.y - home.y] + ([up] if up != 0.0 else []))
	set_stops(home, all)


## Where a zipline ends: one click and it's done.
func _run_to(home: Vector3i, c: Vector3i) -> void:
	if c.x == home.x and c.y == home.y:
		ed.message("That's where it starts. Click where it ends, on another storey too (PgUp / PgDn)")
		return
	var up := (c.z - home.z) * LevelData.STOREY
	ed.snapshot()
	put(home, "to", [c.x - home.x, c.y - home.y] + ([up] if up != 0.0 else []))
	ed.mark_dirty(false)
	stop()
	var bad := Zipline.problem(ed.data, home)
	ed.message(bad if bad != "" else "It runs to %s" % _where(opts_of(home).to))


static func _up(s: Array) -> float:
	return float(s[2]) if s.size() > 2 else 0.0


func set_stops(c: Vector3i, all: Array) -> void:
	put(c, "stops", all)
	_next_for = null
	ed.mark_dirty(false)
	ed._refresh_inspector()


func undo_stop() -> void:
	if not stops().is_empty():
		ed.snapshot()
		set_stops(from, stops().slice(0, -1))


# ------------------------------------------------------------------ input

func mouse(b: InputEventMouseButton) -> void:
	if not b.pressed:
		return
	if b.button_index == MOUSE_BUTTON_LEFT:
		click(ed._hover, ed._hover_prop)
	elif mode == "route" and not stops().is_empty():
		undo_stop()
	else:
		stop()


## True if the key was for this.
func key(k: InputEventKey) -> bool:
	if k.ctrl_pressed or k.meta_pressed:
		return false
	match k.physical_keycode:
		KEY_N:
			if busy():
				stop()
			else:
				begin("")
			return true
		KEY_T:
			if busy():
				stop()
			else:
				begin("route")
			return true
		KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER:
			if busy():
				stop()
				return true
		KEY_BACKSPACE, KEY_DELETE:
			if mode == "route":
				undo_stop()
				return true
	return false


func status() -> String:
	match mode:
		"works":
			return "Click what %s works; click it again to let go. PgUp / PgDn for other storeys.   Enter, Esc or right-click: done" % title(from)
		"by":
			return "Click the switch that works %s; click it again to let go.   Enter, Esc or right-click: done" % title(from)
		"route" when _is_line(from):
			return "Click where the zipline ends. PgUp / PgDn: on another storey.   Enter, Esc or right-click: leave it as it is"
		"route" when _walks(from):
			return "Click where they go next (%d so far); between stops they find their own way. Right-click: take back the last.   Enter or Esc: done" % stops().size()
		"route":
			return "Click where the platform goes next (%d so far). PgUp / PgDn: a stop on another storey. Right-click: take back the last.   Enter or Esc: done" % stops().size()
	return ""


# ------------------------------------------------------------------ drawing

## The end of a line at one of them.
func at(t: Variant) -> Vector3:
	if t is int:
		var p: Array = opts_of(t).get("pos", [0, 0, 0])
		return Vector3(float(p[0]), float(p[1]) + 0.1, float(p[2]))
	var c: Vector3i = t
	var o := opts_of(c)
	var up := 1.2
	match ed.data.ch(c.x, c.y, c.z):
		Switch.CHAR:
			up = float(HIGH.get(str(o.get("switch", "lever")), 1.3))
		MovingPlatform.CHAR:
			up = float(o.get("height", 0.0)) + 0.15
		"D", "1", "2", "3", "E":
			up = 1.9
		"l":
			up = 3.6
		":", "J":
			up = 0.3
		Zipline.CHAR:
			up = Zipline.height_of(o)
	return LevelData.cell_center(c.x, c.y, c.z) + Vector3.UP * up


func rebuild() -> void:
	for c in _wires.get_children():
		_wires.remove_child(c)
		c.queue_free()
	var top := ed.data.floors() - 1 if ed.show_upper else ed.storey
	var mine: Variant = from if from != null else chosen()
	var storey_of := func(t: Variant) -> int: return t.z if t is Vector3i else LevelPiece.cell_of(ed.data, opts_of(t)).z
	for w: String in Wires.of(ed.data):
		var e := ends(w)
		var col := Wires.color_of(ed.data, w)
		for a: Variant in e.from:
			for b: Variant in e.to:
				var bright: bool = mine != null and (_same(a, mine) or _same(b, mine))
				if (ed.labels or bright) and (storey_of.call(a) <= top or storey_of.call(b) <= top):
					_line(at(a), at(b), Color(col, 0.95 if bright else FADED), 0.07 if bright else 0.045)
	for c in ed.data.find_all(MovingPlatform.CHAR):
		var o := opts_of(c)
		if c.z > top or str(o.get("platform", "moving")) != "moving":
			continue
		var points := MovingPlatform.stops_of(o)
		var tint := MovingPlatform.tint(ed.data, c, o)
		var here: bool = mine != null and _same(c, mine)
		if points.size() < 2 or not (ed.labels or here):
			continue
		var route := MovingPlatform.route_model(points, str(o.get("travel", "back")), _mat(tint.darkened(0.2), 0.9 if here else 0.6), _mat(tint, 1.0))
		route.position = LevelData.cell_center(c.x, c.y, c.z)
		_wires.add_child(route)
		var size := MovingPlatform.size_of(o)
		for i in range(1, points.size()):
			_deck(route, points[i], size, Color(tint, 0.4 if here else 0.22))
			if here:
				_number(route, points[i], str(i), tint)
	for k: String in ed.data.meta.get("opts", {}):            # who goes their rounds
		var c := LevelData.parse_key(k)
		var here: bool = mine != null and _same(c, mine)
		if c.z > top or not (ed.labels or here) or not _walks(c):
			continue
		var points := MovingPlatform.stops_of(opts_of(c))
		var home := LevelData.cell_center(c.x, c.y, c.z)
		for i in range(1, points.size()):
			_line(home + points[i - 1] + Vector3.UP * 0.25, home + points[i] + Vector3.UP * 0.25, Color(ROUNDS, 0.9 if here else FADED), 0.06, false)
			_deck(_wires, home + points[i] + Vector3.UP * 0.12, Vector2(0.8, 0.8), Color(ROUNDS, 0.6 if here else 0.3))
			if here:
				_number(_wires, home + points[i], str(i), ROUNDS)
		if points.size() > 2 and str(opts_of(c).get("travel", "back")) == "round":
			_line(home + points[-1] + Vector3.UP * 0.25, home + Vector3.UP * 0.25, Color(ROUNDS, 0.9 if here else FADED), 0.04, false)
	for c in ed.data.find_all(Zipline.CHAR):                # its cable shows by itself; this says where it goes, and that it can't
		var way := Zipline.to_of(opts_of(c))
		var here: bool = mine != null and _same(c, mine)
		var bad := Zipline.problem(ed.data, c) != ""
		if way == Vector3.ZERO or c.z > top or not (ed.labels or here or bad):
			continue
		var tint := Color("#ff5a4a") if bad else Zipline.tint(ed.data, opts_of(c))
		var a := at(c)
		_line(a, a + way, Color(tint, 0.9 if here or bad else 0.35), 0.06 if here or bad else 0.04, false)
		_deck(_wires, a + way - Vector3.UP * (Zipline.height_of(opts_of(c)) - 0.12), Vector2(1.6, 1.6), Color(tint, 0.5 if here else 0.25))
	if mine is int and opts_of(mine).has("grapple") and str(opts_of(mine).grapple) != "swing":
		var pos := GrapplePoint.at(opts_of(mine))
		var on := GrapplePoint.ledge(ed.data, pos)
		if on.x >= 0:
			var land := LevelData.cell_center(on.x, on.y, on.z)
			_line(pos, land, Color("#ffb24a"), 0.05, false)
			_deck(_wires, land + Vector3.UP * 0.12, Vector2(1.6, 1.6), Color("#ffb24a", 0.45))


static func _same(a: Variant, b: Variant) -> bool:
	return typeof(a) == typeof(b) and a == b


## The way to the cursor, while something is being connected or a route is drawn.
func refresh() -> void:
	var to: Variant = null
	if busy():
		if ed._hover_prop >= 0 and (mode == "works" or mode == "by" and turns(ed._hover_prop)):
			to = ed._hover_prop
		elif ed._hover.x >= 0:
			to = ed._hover
	if typeof(to) == typeof(_next_for) and to == _next_for:
		return
	_next_for = to
	for c in _next.get_children():
		c.queue_free()
	if to == null or from == null or _same(to, from) and mode != "route":
		return
	if mode == "route" and _is_line(from):
		var home: Vector3i = from
		var c: Vector3i = to
		var trial := ed.data.duplicate_data()
		trial.set_opts(home.x, home.y, home.z, opts_of(home).merged({"to": [c.x - home.x, c.y - home.y, (c.z - home.z) * LevelData.STOREY]}, true))
		var tint := Color("#ff5a4a") if Zipline.problem(trial, home) != "" else Zipline.tint(ed.data, opts_of(home))
		var high := Vector3.UP * Zipline.height_of(opts_of(home))
		_line(at(home), LevelData.cell_center(c.x, c.y, c.z) + high, tint, 0.07, false, _next)
		_deck(_next, LevelData.cell_center(c.x, c.y, c.z) + Vector3.UP * 0.12, Vector2(1.6, 1.6), Color(tint, 0.5))
	elif mode == "route":
		var home: Vector3i = from
		var o := opts_of(home)
		var last: Vector3 = LevelData.cell_center(home.x, home.y, home.z) + MovingPlatform.stops_of(o)[-1]
		var c: Vector3i = to
		var here := LevelData.cell_center(c.x, c.y, c.z) + Vector3.UP * float(o.get("height", 0.0))
		var tint := _tint(home)
		if _walks(home):
			_line(last + Vector3.UP * 0.25, here + Vector3.UP * 0.25, tint if Ladder.stands(ed.data, c) else Color("#ff3a3a"), 0.06, false, _next)
			_deck(_next, here + Vector3.UP * 0.12, Vector2(0.8, 0.8), Color(tint, 0.5))
			return
		_line(last + Vector3.DOWN * 0.3, here + Vector3.DOWN * 0.3, tint, 0.08, false, _next)
		_deck(_next, here, MovingPlatform.size_of(o), Color(tint, 0.5))
	else:
		var fits: bool = is_workable(to) if mode == "works" else turns(to)
		_line(at(from), at(to), Color("#ffe45c") if fits else Color("#ff6a5a"), 0.07, true, _next)


static func _mat(c: Color, a: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c, a)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _deck(on: Node3D, where: Vector3, size: Vector2, col: Color) -> void:
	Elevator._box(on, Vector3(size.x, 0.1, size.y), where + Vector3.DOWN * 0.05, _mat(col, col.a))


func _number(on: Node3D, where: Vector3, text: String, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.008
	l.font_size = 44
	l.outline_size = 12
	l.no_depth_test = true
	l.modulate = col.lightened(0.4)
	l.position = where + Vector3.UP * 0.5
	on.add_child(l)


## A line from one to the other, in an arc so that many of them can be told apart, with a bead where it ends.
func _line(a: Vector3, b: Vector3, col: Color, thick: float, arc := true, on: Node3D = null) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 12 if arc else 1
	var up := Vector3.UP * minf(a.distance_to(b) * 0.12 + 0.3, 2.2) if arc else Vector3.ZERO
	var was := a
	for i in range(1, n + 1):
		var k := float(i) / n
		var p := a.lerp(b, k) + up * 4.0 * k * (1.0 - k)
		_tube(st, was, p, thick)
		was = p
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat(col, col.a)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var root: Node3D = on if on else _wires
	root.add_child(mi)
	if arc:
		var bead := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = thick * 3.0
		sm.height = thick * 6.0
		sm.radial_segments = 10
		sm.rings = 5
		bead.mesh = sm
		bead.position = b
		bead.material_override = _mat(col, col.a)
		root.add_child(bead)


static func _tube(st: SurfaceTool, a: Vector3, b: Vector3, r: float) -> void:
	if a.is_equal_approx(b):
		return
	var way := (b - a).normalized()
	var x := way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).normalized() * r
	var y := way.cross(x).normalized() * r
	for i in 4:
		var p: Vector3 = [x, y, -x, -y][i]
		var q: Vector3 = [y, -x, -y, x][i]
		for v: Vector3 in [a + p, b + p, b + q, a + p, b + q, a + q]:
			st.add_vertex(v)


# ------------------------------------------------------------------ inspector

func inspect(t: Variant, box: VBoxContainer) -> void:
	if _goes(t):
		_route_box(t, box)
	var w := str(opts_of(t).get("wire", ""))
	if turns(t):
		_heading(box, "Works" + ("" if w != "" else ": nothing yet"))
		if w != "":
			_wire_row(w, box)
			for b: Variant in ends(w).to:
				_end_row(box, title(b), func() -> void: connect_to(t, b))
			for said in _others(w):
				box.add_child(UiKit.label("   " + said, 13, UiKit.DIM))
		box.add_child(UiKit.button("Connect: click what it works (N)" if w == "" else "Connect more (N)", begin.bind("works")))
	if is_workable(t):
		var on := _list(opts_of(t).get("on", []))
		_heading(box, "Worked by" + ("" if not on.is_empty() else ": nobody, it just works"))
		for i in on.size():
			_heard_row(t, on, i, box)
		if on.size() > 1:
			var both := OptionButton.new()
			both.add_item("All of them together")
			both.add_item("Any one of them")
			both.selected = 1 if opts_of(t).get("any", false) == true else 0
			both.item_selected.connect(func(i: int) -> void:
				ed.snapshot()
				var any: Variant = true
				put(t, "any", any if i == 1 else "")
				ed.mark_dirty(false))
			box.add_child(both)
		var row := HFlowContainer.new()
		box.add_child(row)
		row.add_child(UiKit.button("Connect: click a switch" + ("" if turns(t) else " (N)"), begin.bind("by")))
		row.add_child(UiKit.button("Give it a clock", func() -> void:
			ed.snapshot()
			var name_ := Wires.free_name(ed.data, "clock")
			if not ed.data.meta.has("clocks"):
				ed.data.meta["clocks"] = {}
			ed.data.meta.clocks[name_] = [2.0, 2.0]
			_say_on(t, _list(opts_of(t).get("on", [])) + [name_])
			_changed()))


func _changed() -> void:
	ed.mark_dirty(false)
	ed._refresh_inspector()


func _heading(box: VBoxContainer, text: String) -> void:
	box.add_child(HSeparator.new())
	box.add_child(UiKit.label(text, 15, UiKit.TEXT))


func _end_row(box: VBoxContainer, text: String, off: Callable) -> void:
	var row := UiKit.hbox(6)
	var l := UiKit.label("   " + text, 14)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	row.add_child(l)
	row.add_child(UiKit.button("x", func() -> void:
		off.call()
		ed._refresh_inspector()))
	box.add_child(row)


## A wire's colour and its name, which can be changed: everything that speaks of it learns the new one.
func _wire_row(w: String, box: VBoxContainer) -> void:
	var row := UiKit.hbox(6)
	var cp := ColorPickerButton.new()
	cp.color = Wires.color_of(ed.data, w)
	cp.custom_minimum_size = Vector2(34, 26)
	cp.popup_closed.connect(func() -> void:
		ed.snapshot()
		if not ed.data.meta.has("wires"):
			ed.data.meta["wires"] = {}
		ed.data.meta.wires[w] = "#" + cp.color.to_html(false)
		_changed())
	row.add_child(cp)
	var le := LineEdit.new()
	le.text = w
	le.custom_minimum_size.x = 170
	le.tooltip_text = "The wire's name. Radio rows and objectives use it too: \"on\": \"switch:%s\"" % w
	var set_name_ := func(t: String) -> void:
		var s := t.strip_edges().replace(" ", "_").trim_prefix("!")
		if s == "" or s == w:
			le.text = w
			return
		if Wires.of(ed.data).has(s):
			ed.message("There's already a wire called %s" % s)
			le.text = w
			return
		ed.snapshot()
		Wires.rename(ed.data, w, s)
		_changed()
	le.text_submitted.connect(set_name_)
	le.focus_exited.connect(func() -> void: set_name_.call(le.text))
	row.add_child(le)
	box.add_child(row)


## Who else speaks of a wire.
func _others(w: String) -> Array:
	var out := []
	for r: Dictionary in ed.data.meta.get("radio", []):
		if str(r.get("on", "")) == "switch:" + w:
			out.append("a radio row (switch:%s)" % w)
	for o: Dictionary in ed.data.meta.get("objectives", []):
		if str(o.get("type", "")) == "switch" and (str(o.get("wire", "")) == w or (o.get("wires", []) as Array).has(w)):
			out.append("the objective '%s'" % o.get("text", o.get("id", "")))
	return out


func _heard_row(t: Variant, on: Array, i: int, box: VBoxContainer) -> void:
	var said := str(on[i])
	var w := said.trim_prefix("!")
	_wire_row(w, box)
	var row := UiKit.hbox(6)
	var how := OptionButton.new()
	how.add_item("works while it's on")
	how.add_item("works while it's off")
	how.selected = 1 if said.begins_with("!") else 0
	how.item_selected.connect(func(k: int) -> void:
		ed.snapshot()
		var now := on.duplicate()
		now[i] = ("!" if k == 1 else "") + w
		_say_on(t, now)
		ed.mark_dirty(false))
	row.add_child(how)
	row.add_child(UiKit.button("Disconnect", func() -> void:
		ed.snapshot()
		var now := on.duplicate()
		now.remove_at(i)
		_say_on(t, now)
		if (ends(w).to as Array).is_empty() and (ends(w).from as Array).is_empty():
			(ed.data.meta.get("clocks", {}) as Dictionary).erase(w)
		_changed()))
	box.add_child(row)
	var by: Array = ends(w).from
	for s: Variant in by:
		box.add_child(UiKit.label("   " + title(s), 14))
	if (ed.data.meta.get("clocks", {}) as Dictionary).has(w):
		_clock_row(w, box)
	elif by.is_empty():
		box.add_child(UiKit.label("   " + ("something other than a cell turns it" if Wires.turned_elsewhere(ed.data, w) else "nothing turns it yet"), 13, UiKit.DIM if Wires.turned_elsewhere(ed.data, w) else UiKit.WARN))


func _clock_row(w: String, box: VBoxContainer) -> void:
	var g := GridContainer.new()
	g.columns = 6
	var now := Wires.clock_of(ed.data, w)
	for k: Array in [["on s", 0], ["off s", 1], ["start", 2]]:
		var i: int = k[1]
		g.add_child(UiKit.label(k[0], 13, UiKit.DIM))
		var sp := SpinBox.new()
		sp.min_value = 0.0 if i == 2 else 0.1
		sp.max_value = 120.0
		sp.step = 0.1
		sp.value = float(now[i])
		sp.custom_minimum_size.x = 70
		sp.value_changed.connect(func(v: float) -> void:
			ed.snapshot()
			var c := Wires.clock_of(ed.data, w)
			c[i] = snappedf(v, 0.1)
			ed.data.meta.clocks[w] = c
			ed.mark_dirty(false))
		g.add_child(sp)
	box.add_child(g)


func _route_box(c: Vector3i, box: VBoxContainer) -> void:
	if _is_line(c):
		var way := Zipline.to_of(opts_of(c))
		_heading(box, "Goes nowhere yet" if way == Vector3.ZERO else "Runs %.0f m: %s%s" % [way.length(), _where(opts_of(c).to), "" if absf(way.y) < 0.1 else ", %.1f m %s" % [absf(way.y), "up" if way.y > 0.0 else "down"]])
		var bad := Zipline.problem(ed.data, c)
		if bad != "" and way != Vector3.ZERO:
			var l := UiKit.label(bad, 14, UiKit.WARN)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 260
			box.add_child(l)
		box.add_child(UiKit.button("Click where it ends (T)" if way == Vector3.ZERO else "Another end (T)", begin.bind("route")))
		return
	var all: Array = opts_of(c).get("stops", [])
	_heading(box, ("Patrol" if _walks(c) else "Route") + ((": none, they stay about here" if _walks(c) else ": it doesn't go anywhere yet") if all.is_empty() else ""))
	for i in all.size():
		var s: Array = all[i]
		var row := UiKit.hbox(6)
		var l := UiKit.label("%d.  %s" % [i + 1, _where(s)], 14)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(UiKit.label("up" if not _walks(c) else "", 13, UiKit.DIM))
		var sp := SpinBox.new()
		sp.min_value = -30.0
		sp.max_value = 60.0
		sp.step = 0.1
		sp.value = _up(s)
		sp.suffix = "m"
		sp.value_changed.connect(func(v: float) -> void:
			ed.snapshot()
			var now := all.duplicate(true)
			now[i] = [s[0], s[1]] + ([snappedf(v, 0.1)] if absf(v) > 0.01 else [])
			put(c, "stops", now)
			ed.mark_dirty(false))
		sp.visible = not _walks(c)
		row.add_child(sp)
		row.add_child(UiKit.button("x", func() -> void:
			ed.snapshot()
			var now := all.duplicate(true)
			now.remove_at(i)
			set_stops(c, now)))
		box.add_child(row)
	box.add_child(UiKit.button("Draw its route: click where it goes (T)" if all.is_empty() else "Draw on (T)", begin.bind("route")))


static func _where(s: Array) -> String:
	var bits := []
	if float(s[0]) != 0.0:
		bits.append("%s %s" % [str(absf(float(s[0]))).trim_suffix(".0"), "east" if float(s[0]) > 0.0 else "west"])
	if float(s[1]) != 0.0:
		bits.append("%s %s" % [str(absf(float(s[1]))).trim_suffix(".0"), "south" if float(s[1]) > 0.0 else "north"])
	return ", ".join(bits) if not bits.is_empty() else "right here"


# ------------------------------------------------------------------ self-test

## Cameras, alarms and patrols.
## Flags and buying points: where they go, and what's said about them.
func _test_games(check: Callable) -> void:
	var was := ed.data
	ed.load_data(LevelData.parse("##########\n#........#\n#.S......#\n#........#\n##########"), "")
	ed.set_storey(0)
	var place := func(id: String, x: float, z: float) -> void:
		ed.select_brush(EditorCatalog.by_id(id))
		ed._hover_point = Vector3(x, 0, z)
		ed._begin_paint()
	place.call("flag:red", 5.0, 8.0)
	place.call("flag:red", 7.0, 5.2)
	var rows: Array = ed.data.meta.get("props", [])
	check.call("a flag stands in the middle of its cell, and there's one for each team", rows.size() == 1 and rows[0].flag == "red" and Vector2(rows[0].pos[0], rows[0].pos[2]) == Vector2(7.5, 4.5))
	var says := func(what: String) -> bool: return LevelValidator.check(ed.data).any(func(i: Dictionary) -> bool: return str(i.text).contains(what))
	check.call("the validator misses the other one", says.call("Only one team"))
	place.call("sell:wire", 16.0, 3.6)
	place.call("sell:ammo", 26.4, 7.5)
	rows = ed.data.meta.props
	check.call("a buying point has its back to the wall", is_equal_approx(float(rows[1].yaw), 180.0) and is_equal_approx(float(rows[1].pos[2]), 3.42) and is_equal_approx(float(rows[2].yaw), 90.0))
	check.call("and is no use without waves", says.call("needs a level with a \"waves\" objective"))
	ed.data.meta["objectives"] = [{"type": "waves"}]
	check.call("waves have to come from somewhere", says.call("no place for them to come from"))
	ed.data.set_ch(4, 2, 0, "D")
	connect_to(1, Vector3i(4, 2, 0))
	check.call("one can open a door", str(rows[1].get("wire", "")) != "" and str(ed.data.opts(4, 2, 0).get("on", "")) == str(rows[1].wire) and BuySpot.problem(ed.data, rows[1]) == "")
	for i in 3:
		ed.selection = {"type": "prop", "index": i}
		ed._refresh_inspector()
	ed.load_data(was, "")


func _test_guards(check: Callable, press: Callable) -> void:
	var was := ed.data
	var foe := str(Registry.enemy_for.keys()[0]) if not Registry.enemy_for.is_empty() else ""
	var d := LevelData.parse("##########\n#........#\n#.S......#\n#........#\n##########")
	ed.load_data(d, "")
	ed.set_storey(0)
	ed.select_brush(EditorCatalog.by_id("watch:sweep"))
	ed._hover_point = Vector3(16.0, 0, 3.5)
	ed._begin_paint()
	ed.select_brush(EditorCatalog.by_id("watch:alarm"))
	ed._hover_point = Vector3(26.5, 0, 7.5)
	ed._begin_paint()
	var rows: Array = ed.data.meta.get("props", [])
	check.call("cameras and alarms go on the wall beside them", rows.size() == 2 and rows[0].get("camera", "") == "sweep" and is_equal_approx(float(rows[0].yaw), 180.0) and WatchCamera.problem(ed.data, rows[0]) == ""
		and rows[1].get("alarm", "") == "panel" and is_equal_approx(float(rows[1].yaw), 90.0) and AlarmPanel.problem(ed.data, rows[1]) == "")
	connect_to(0, 1)
	check.call("and can be connected", str(rows[0].get("wire", "")) != "" and rows[1].get("on", "") == rows[0].wire and ends(rows[0].wire).from == [0] and not (Wires.of(ed.data)[rows[0].wire].from as Array).is_empty())
	ed.selection = {"type": "prop", "index": 0}
	ed._refresh_inspector()
	if foe != "":
		ed.data.set_ch(4, 2, 0, foe)
		ed.selection = {"type": "cell", "cell": Vector3i(4, 2, 0)}
		press.call(KEY_T)
		click(Vector3i(7, 2, 0), -1)
		click(Vector3i(7, 0, 0), -1)
		press.call(KEY_ENTER)
		check.call("T draws somebody's patrol, not through walls: " + str(ed.data.opts(4, 2, 0).get("stops", [])), ed.data.opts(4, 2, 0).get("stops", []) == [[3, 0]])
		ed._refresh_inspector()
	ed.data.meta.props[1].pos = [15.0, 1.4, 7.5]
	check.call("the validator says when an alarm isn't on a wall", LevelValidator.check(ed.data).any(func(i: Dictionary) -> bool: return str(i.text).contains("alarm")))
	ed.load_data(was, "")



func self_test() -> bool:
	var wrong := []
	var check := func(what: String, ok: bool) -> void:
		if not ok:
			wrong.append(what)
	var press := func(k: Key) -> void:
		var e := InputEventKey.new()
		e.pressed = true
		e.physical_keycode = k
		ed._key(e)
	var d := LevelData.blank(16, 10, 2)
	d.set_ch(1, 1, 0, "S")
	for x in range(6, 11):
		for y in range(1, 9):
			d.set_ch(x, y, 0, "`")
	d.set_ch(12, 5, 0, "D")
	ed.load_data(d, "")
	ed.set_storey(0)
	var brush := func(id: String, c: Vector3i, rot := 0) -> void:
		ed.select_brush(EditorCatalog.by_id(id))
		ed.brush_rot = rot
		ed.snapshot()
		ed._paint_at(c)
	brush.call("switch:lever", Vector3i(3, 3, 0), 1)
	brush.call("switch:plate", Vector3i(4, 6, 0))
	brush.call("platform:moving", Vector3i(6, 5, 0), 2)
	brush.call("door:gate", Vector3i(12, 5, 0))
	d = ed.data
	check.call("the palette has them all", ["switch:lever", "switch:button", "switch:plate", "switch:target", "platform:moving", "platform:crumbling", "platform:blinking", "platform:still", "door:gate", "core:`"].all(func(id: String) -> bool: return not EditorCatalog.by_id(id).is_empty()))
	check.call("and knows them again", EditorCatalog.for_cell(")", d.opts(4, 6, 0)).get("id", "") == "switch:plate" and EditorCatalog.for_cell(")", {}).get("id", "") == "switch:lever"
		and EditorCatalog.for_cell("\"", d.opts(6, 5, 0)).get("id", "") == "platform:moving" and EditorCatalog.for_cell("D", d.opts(12, 5, 0)).get("id", "") == "door:gate")
	check.call("a lever keeps its way, a platform has none", d.rot(3, 3, 0) == 1 and d.rot(6, 5, 0) == 0)
	# connecting
	ed.set_tool("select")
	ed.selection = {"type": "cell", "cell": Vector3i(3, 3, 0)}
	press.call(KEY_N)
	check.call("N starts it", mode == "works" and not ed.wires.status().is_empty())
	click(Vector3i(12, 5, 0), -1)
	var w := str(d.opts(3, 3, 0).get("wire", ""))
	check.call("a click connects them, and the wire gets a name", w == "gate_1" and str(d.opts(12, 5, 0).get("on", "")) == w)
	click(Vector3i(2, 2, 0), -1)
	check.call("not to a bare floor", ends(w).to.size() == 1)
	click(Vector3i(6, 5, 0), -1)
	check.call("one switch, two things", ends(w).to.size() == 2)
	click(Vector3i(6, 5, 0), -1)
	check.call("again lets go", ends(w).to.size() == 1 and not d.opts(6, 5, 0).has("on"))
	press.call(KEY_ESCAPE)
	check.call("Esc ends it, and the switch stays selected", mode == "" and ed.selection.get("type", "") == "cell")
	ed.selection = {"type": "cell", "cell": Vector3i(12, 5, 0)}
	press.call(KEY_N)
	check.call("from the other end", mode == "by")
	click(Vector3i(4, 6, 0), -1)
	stop()
	check.call("two switches for one gate", d.opts(12, 5, 0).get("on", []) is Array and (d.opts(12, 5, 0).on as Array).size() == 2)
	ed.undo()
	d = ed.data
	check.call("undo takes one away", str(d.opts(12, 5, 0).get("on", "")) == w and not d.opts(4, 6, 0).has("wire"))
	# a new name goes everywhere
	d.meta["radio"] = [{"on": "switch:" + w, "lines": [["A", "b"]]}, {"on": "start", "wire": "!" + w}]
	d.meta["objectives"] = [{"type": "switch", "wire": w}, {"type": "switch", "wires": [w, "other"]}]
	d.meta["clocks"] = {"other": [1, 1]}
	Wires.rename(d, w, "way")
	check.call("a new name goes everywhere", str(d.opts(3, 3, 0).wire) == "way" and str(d.opts(12, 5, 0).on) == "way" and d.meta.radio[0].on == "switch:way" and d.meta.radio[1].wire == "!way"
		and d.meta.objectives[0].wire == "way" and d.meta.objectives[1].wires == ["way", "other"])
	# a route
	ed.selection = {"type": "cell", "cell": Vector3i(6, 5, 0)}
	press.call(KEY_T)
	click(Vector3i(10, 5, 0), -1)
	ed.set_storey(1)
	click(Vector3i(10, 5, 1), -1)
	check.call("a route is drawn with clicks, upstairs too: " + str(stops()), stops() == [[4, 0], [4, 0, 4.5]])
	press.call(KEY_BACKSPACE)
	check.call("the last stop goes again", stops() == [[4, 0]])
	press.call(KEY_ENTER)
	ed.set_storey(0)
	ed._refresh_inspector()
	check.call("none of it shows up as text to edit", not ed._inspector.find_children("*", "LineEdit", true, false).any(func(l: LineEdit) -> bool: return l.text.contains("[")))
	# pieces: a room brings its own wires, a lever by itself another end of the same one
	var p := LevelPiece.take(d, Vector3i(2, 2, 0), Vector3i(12, 8, 0))
	check.call("a turned route", LevelPiece.turned(p).opts(3, 4, 0).get("stops", []) == [[0, 4]] and LevelPiece.mirrored(p).opts(6, 3, 0).get("stops", []) == [[-4, 0]])
	var big := LevelData.blank(40, 30)
	LevelPiece.place(big, p, Vector3i(1, 1, 0))
	LevelPiece.place(big, p, Vector3i(20, 15, 0))
	check.call("a room put down twice has two wires: " + str(Wires.of(big).keys()), Wires.of(big).size() == 2 and Wires.of(big).values().all(func(e: Dictionary) -> bool: return e.from.size() == 1 and e.to.size() == 1))
	LevelPiece.place(big, LevelPiece.take(d, Vector3i(3, 3, 0), Vector3i(3, 3, 0)), Vector3i(3, 25, 0))
	check.call("a lever by itself works the same as the first", (Wires.of(big)["way"].from as Array).size() == 2)
	# a zipline: T, one click, and that's it
	brush.call("zipline", Vector3i(4, 8, 0))
	check.call("ziplines and grapple points are in the palette", ["zipline", "zipline:both", "hook:pull", "hook:swing"].all(func(id: String) -> bool: return not EditorCatalog.by_id(id).is_empty()) and EditorCatalog.for_cell(Zipline.CHAR, {}).get("id", "") == "zipline")
	ed.set_tool("select")
	ed.selection = {"type": "cell", "cell": Vector3i(4, 8, 0)}
	press.call(KEY_T)
	click(Vector3i(14, 8, 0), -1)
	check.call("T and a click say where a zipline ends", mode == "" and ed.data.opts(4, 8, 0).get("to", []) == [10, 0] and Zipline.problem(ed.data, Vector3i(4, 8, 0)) == "")
	ed.select_brush(EditorCatalog.by_id("hook:swing"))
	ed._hover_point = LevelData.cell_center(8, 3, 0)
	ed._begin_paint()
	var hung: Dictionary = ed.data.meta.get("props", [{}])[-1]
	check.call("a swing point is hung up high", str(hung.get("grapple", "")) == "swing" and float(hung.pos[1]) == 7.5)
	ed._rebuild_props()
	check.call("and seen from the floor below it", (ed._props.get_child(-1) as Node3D).visible)
	ed.selection = {"type": "prop", "index": ed.data.meta.props.size() - 1}
	ed._refresh_inspector()
	check.call("and can have a switch", is_workable(ed.data.meta.props.size() - 1) and title(ed.data.meta.props.size() - 1) == "Swing point")
	ed.undo()
	ed.undo()
	ed.undo()
	d = ed.data
	# what the checks say
	var says := func(q: LevelData, text: String) -> bool: return LevelValidator.check(q).any(func(i: Dictionary) -> bool: return str(i.text).contains(text))
	d.meta.erase("radio")
	d.meta.erase("objectives")
	d.meta.erase("clocks")
	check.call("a plate that works nothing is mentioned", says.call(d, "works nothing"))
	d.set_opts(4, 6, 0, {"switch": "plate", "wire": "nobody"})
	check.call("so is a wire nobody listens to", says.call(d, "'nobody'"))
	d.set_opts(6, 5, 0, {"platform": "moving"})
	check.call("and a platform without a route", says.call(d, "no route"))
	_test_guards(check, press)
	_test_games(check)
	d.set_opts(6, 5, 0, {"platform": "moving", "stops": [[40, 0]], "on": "ghost"})
	check.call("a route off the map, and a switch that isn't there", says.call(d, "outside") and says.call(d, "'ghost'"))
	d.set_opts(6, 5, 0, {"platform": "moving", "stops": [[4, 0]]})
	d.set_opts(4, 6, 0, {})
	d.set_ch(4, 6, 0, ".")
	d.set_ch(14, 5, 0, "X")
	for y in d.height:
		if y != 5:
			d.set_ch(12, y, 0, "#")
	check.call("a platform is a way over", not says.call(d, "can't be reached"))
	d.set_ch(6, 5, 0, "`")
	check.call("a pit isn't", says.call(d, "can't be reached"))
	for m: String in wrong:
		print("   wires: ", m)
	return wrong.is_empty()
