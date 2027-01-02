class_name HallMap
extends ModalPanel
## The map of the inside of something big out in space (BERT-FORGE §13.8): every hall somebody has been in, as a cage of lines
## that can be turned about, with the ones next to them hinted at. Drag it with the mouse or the right stick, the wheel makes it larger.

const ROOM := Vector2(1000, 540)
const KNOWN := Color("#7fd8ff")
const HERE := Color("#ffffff")
const GUESS := Color("#8792a8")
const SHUT := Color("#ff7a5a")

var halls: Halls
var way: Wayfinder
var me: Node3D
var _view: View


static func open_for(h: Halls, w: Wayfinder, who: Node3D) -> HallMap:
	var p := HallMap.new()
	p.halls = h
	p.way = w
	p.me = who
	var root := ModalPanel.scene_root()
	if root:
		root.add_child(p)
	return p


func _build(root: Control) -> void:
	super(root)
	title(str(way.level.data.meta.get("name", "Map")) if way else "Map")
	_view = View.new()
	_view.panel = self
	_view.custom_minimum_size = ROOM
	body.add_child(_view)
	_view.look_over()
	var foot := UiKit.hbox(18)
	body.add_child(foot)
	for k: Array in [[Lang.later("You"), "you"], [Lang.later("Goal"), "goal"], [Lang.later("Door"), "door"], [Lang.later("Locked door"), "shut"]]:
		var pair := UiKit.hbox(6)
		var dot := Control.new()
		dot.custom_minimum_size = Vector2(16, 16)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.draw.connect(func() -> void: View.sign_(dot, k[1], dot.size * 0.5, 7.0))
		pair.add_child(dot)
		pair.add_child(UiKit.label(k[0], 14, UiKit.DIM))
		foot.add_child(pair)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(gap)
	foot.add_child(UiKit.label(Lang.t("Drag to turn it") if not Keys.using_pad else Lang.t("Right stick to turn it"), 14, UiKit.DIM))
	foot.add_child(UiKit.button(Lang.t("Close  [%s]", Keys.label("map" if not Keys.using_pad else "pause")), close))


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("map"):
		get_viewport().set_input_as_handled()
		close()
		return
	super(e)


class View:
	extends Control
	var panel: HallMap
	var yaw := 0.45
	var pitch := 0.5
	var px := 1.0                  # pixels a metre
	var mid := Vector3.ZERO
	var _lines: Array = []         # [from, to, 0 guessed at | 1 known | 2 where you are]
	var _drag := false

	func _init() -> void:
		clip_contents = true
		focus_mode = Control.FOCUS_NONE

	## All of it that's known, in the middle.
	func look_over() -> void:
		_cage()
		var box := AABB()
		for l: Array in _lines:
			for p: Vector3 in [l[0], l[1]]:
				box = AABB(p, Vector3.ZERO) if box == AABB() else box.expand(p)
		for s: Dictionary in _goals():
			box = box.expand(s.pos)
		mid = box.get_center()
		var most := Vector2.ONE
		for i in 8:
			var q := _flat(box.get_endpoint(i) - mid)
			most = most.max(q.abs())
		px = clampf(minf(ROOM.x * 0.5 / (most.x + 12.0), ROOM.y * 0.5 / (most.y + 12.0)), 0.4, 8.0)
		queue_redraw()

	## Where to go, without what nobody has to do out there.
	func _goals() -> Array:
		return panel.way.shown().filter(func(s: Dictionary) -> bool: return s.optional != true or panel.halls.has(s.pos)) if panel.way else []

	func _turned() -> Basis:
		return Basis(Vector3.RIGHT, pitch) * Basis(Vector3.UP, yaw)

	func _flat(v: Vector3) -> Vector2:
		var q := _turned() * v
		return Vector2(q.x, -q.y)

	func at(p: Vector3) -> Vector2:
		return ROOM * 0.5 + _flat(p - mid) * px

	## The edges of the halls that are on the map, without the pieces that run through another one of them.
	func _cage() -> void:
		_lines = []
		var h := panel.halls
		var shown := {}
		for i: int in h.known:
			shown[i] = 1
			for j in h.beside(i):
				if not h.known.has(j):
					shown[j] = maxi(int(shown.get(j, 0)), 0)
		var here := h.at(panel.me.global_position) if is_instance_valid(panel.me) else -1
		for i: int in shown:
			var b: AABB = h.all[i].box
			for axis in 3:
				var u := (axis + 1) % 3
				var v := (axis + 2) % 3
				for c in 4:
					var from := b.position
					from[u] += b.size[u] * float(c & 1)
					from[v] += b.size[v] * float(c >> 1)
					var bits: Array = [[from[axis], from[axis] + b.size[axis]]]
					for j: int in shown:
						if j == i or not h.known.has(j) and h.known.has(i):
							continue
						var o: AABB = h.all[j].box
						if from[u] < o.position[u] + 0.01 or from[u] > o.end[u] - 0.01 or from[v] < o.position[v] + 0.01 or from[v] > o.end[v] - 0.01:
							continue
						var next: Array = []
						for s: Array in bits:
							if o.position[axis] > s[0]:
								next.append([s[0], minf(s[1], o.position[axis])])
							if o.end[axis] < s[1]:
								next.append([maxf(s[0], o.end[axis]), s[1]])
						bits = next
					for s: Array in bits:
						if s[1] - s[0] > 0.3:
							var p := from
							var q := from
							p[axis] = s[0]
							q[axis] = s[1]
							_lines.append([p, q, 2 if i == here else 1 if h.known.has(i) else 0])

	func _gui_input(e: InputEvent) -> void:
		var b := e as InputEventMouseButton
		if b and b.button_index == MOUSE_BUTTON_LEFT:
			_drag = b.pressed
			accept_event()
		elif b and b.pressed and b.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_larger(1.15 if b.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15)
			accept_event()
		var m := e as InputEventMouseMotion
		if m and _drag:
			turn(Vector2(m.relative.x, m.relative.y) * 0.007)
			accept_event()

	func turn(by: Vector2) -> void:
		yaw = wrapf(yaw + by.x, -PI, PI)
		pitch = clampf(pitch + by.y, -PI * 0.5, PI * 0.5)
		queue_redraw()

	func _larger(k: float) -> void:
		px = clampf(px * k, 0.3, 14.0)
		queue_redraw()

	func _process(delta: float) -> void:
		var by := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		if by.length() > 0.15:
			turn(by * delta * 2.2)
		queue_redraw()                         # whoever is on it may be moving: nobody stops the game for the others

	static func sign_(on: CanvasItem, what: String, p: Vector2, r: float) -> void:
		match what:
			"door":
				on.draw_rect(Rect2(p - Vector2(r * 0.55, r * 0.55), Vector2(r, r) * 1.1), Color("#ffd27a"), false, maxf(r * 0.24, 1.2))
			"shut":
				on.draw_rect(Rect2(p - Vector2(r * 0.75, r * 0.75), Vector2(r, r) * 1.5), SHUT)
				for s: float in [-1.0, 1.0]:
					on.draw_line(p + Vector2(-r, -r * s) * 0.45, p + Vector2(r, r * s) * 0.45, Color(0.05, 0.05, 0.08), maxf(r * 0.28, 1.4))
			_:
				MapDraw.symbol(on, what, p, r)

	func _draw() -> void:
		var h := panel.halls
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.02, 0.04, 0.72))
		for i: int in h.known:
			_fill(h.all[i].box, Color(HERE if is_instance_valid(panel.me) and (h.all[i].box as AABB).has_point(panel.me.global_position) else KNOWN, 0.045))
		for l: Array in _lines:
			var c: Color = [Color(GUESS, 0.32), Color(KNOWN, 0.8), HERE][l[2]]
			if l[2] == 0:
				draw_dashed_line(at(l[0]), at(l[1]), c, 1.0, 5.0)
			else:
				draw_line(at(l[0]), at(l[1]), c, 1.3 if l[2] == 1 else 1.8, true)
		for g in h.gaps:
			if is_instance_valid(g.door) and (h.known.has(g.a) or h.known.has(g.b)):
				View.sign_(self, "shut" if Halls.shut(g) else "door", at((g.door as Node3D).global_position), 6.0)
		var taken: Array[Rect2] = []
		var font := get_theme_default_font()
		for i: int in h.known:
			if str(h.all[i].name) != "":
				_name(font, Lang.t(str(h.all[i].name)), at((h.all[i].box as AABB).get_center()), taken)
		for s: Dictionary in _goals():
			var p := at(s.pos)
			if s.exact:
				View.sign_(self, "goal", p, 8.0)
			else:
				draw_arc(p, maxf(float(s.radius) * px, 10.0), 0.0, TAU, 40, Color(MapDraw.GOAL, 0.9 * float(s.strength)), 1.8, true)
		for p: Node in panel.get_tree().get_nodes_in_group("player"):
			var who := p as ForgePlayer
			if who and who.is_alive():
				_me(who, who == panel.me)

	func _fill(b: AABB, c: Color) -> void:
		var look := _turned().inverse() * Vector3.BACK
		for axis in 3:
			var u := (axis + 1) % 3
			var v := (axis + 2) % 3
			var p := b.position
			if look[axis] > 0.0:
				p[axis] += b.size[axis]
			var q := PackedVector2Array()
			for k: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var w := p
				w[u] += b.size[u] * k.x
				w[v] += b.size[v] * k.y
				q.append(at(w))
			if absf((q[1] - q[0]).cross(q[3] - q[0])) > 1.0:
				draw_colored_polygon(q, c)

	func _name(font: Font, text: String, p: Vector2, taken: Array[Rect2]) -> void:
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var spot := Rect2(p - Vector2(w * 0.5, 9), Vector2(w, 18))
		for step: float in [0.0, 18.0, -18.0, 36.0, -36.0]:
			var s := Rect2(spot.position + Vector2(0, step), spot.size)
			if not taken.any(func(o: Rect2) -> bool: return o.intersects(s)):
				spot = s
				break
		taken.append(spot)
		draw_string_outline(font, spot.position + Vector2(0, 14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color(0, 0, 0, 0.85))
		draw_string(font, spot.position + Vector2(0, 14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.9))

	## An arrow the way they look.
	func _me(who: ForgePlayer, mine: bool) -> void:
		var body := SpaceFoe.body_of(who)
		var p := at(body.global_position)
		var to := _flat(-body.global_basis.z)
		var a := to.angle() + PI * 0.5 if to.length() > 0.05 else 0.0
		draw_circle(p, 9.0, Color(0, 0, 0, 0.6))
		draw_set_transform(p, a, Vector2.ONE)
		if mine:
			MapDraw.symbol(self, "you", Vector2.ZERO, 8.0)
		else:
			draw_colored_polygon(PackedVector2Array([Vector2(0, -7), Vector2(5, 6), Vector2(-5, 6)]), Color("#7dff8a"))
		draw_set_transform(Vector2.ZERO)
