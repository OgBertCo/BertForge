class_name MenuNav
extends Node
## Menus with a controller, or with the arrow keys and Enter (BERT-FORGE §13.6). Game owns the one instance
## and passes every event through handle(). It looks after whichever menu was added last: one control is
## picked, a ring shows which, and a line in the corner says what the buttons do.
##
## Every ModalPanel is added by itself. For a menu of another kind: MenuNav.add(its_root_control).
## Buttons, sliders, checkboxes, option buttons and text fields work as they are, and so does a control of
## your own with focus_mode = FOCUS_ALL. A TabRow turns with LB and RB, a second one inside it with LT and RT.
## An action on X for a control, or for a whole menu:  control.set_meta("pad_x", ["Empty", callable])

const WAIT := 0.4                  # a held direction starts to repeat after this, then goes on every AGAIN
const AGAIN := 0.09
const MARGIN := 44.0               # kept in sight above and below the picked control in a scrolling list
const DIRS := {"up": Vector2i.UP, "down": Vector2i.DOWN, "left": Vector2i.LEFT, "right": Vector2i.RIGHT}
const BUTTONS := {JOY_BUTTON_DPAD_UP: "up", JOY_BUTTON_DPAD_DOWN: "down", JOY_BUTTON_DPAD_LEFT: "left", JOY_BUTTON_DPAD_RIGHT: "right",
	JOY_BUTTON_A: "a", JOY_BUTTON_X: "x", JOY_BUTTON_LEFT_SHOULDER: "lb", JOY_BUTTON_RIGHT_SHOULDER: "rb"}
const TRIGGERS := {JOY_AXIS_TRIGGER_LEFT: "lt", JOY_AXIS_TRIGGER_RIGHT: "rt"}

static var on := false             # is the player choosing without a mouse?
static var _menus: Array = []      # {root, back, from, last, rect}: the last one is the one in use

var _held := ""                    # the direction being held, on a controller
var _held_t := 0.0
var _held_n := 0
var _stick := Vector2.ZERO
var _stick_dir := ""
var _pulled := {}                  # triggers that are down
var _unset := 0                    # frames without a picked control
var _ring: Panel
var _hint: PanelContainer
var _hint_text: Label


## Looks after a menu until it leaves the tree. `back`: does B do something here (your menu closes on
## "ui_cancel")? `wait`: seconds before anything is picked, for a menu that appears in the middle of a fight.
static func add(root: Control, back := true, wait := 0.0) -> void:
	_menus.append({"root": root, "back": back, "from": Time.get_ticks_msec() + int(wait * 1000.0), "last": null, "rect": Rect2()})
	root.tree_exiting.connect(func() -> void:
		_menus = _menus.filter(func(m: Dictionary) -> bool: return m.root != root))


## Nothing is picked for a moment: new choices appeared under a thumb that was still pressing.
static func rest(sec: float) -> void:
	var m := top()
	if not m.is_empty():
		m.from = Time.get_ticks_msec() + int(sec * 1000.0)


static func top() -> Dictionary:
	for i in range(_menus.size() - 1, -1, -1):
		var root: Control = _menus[i].root
		if root.is_inside_tree() and root.is_visible_in_tree():
			return _menus[i]
	return {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Godot has the D-pad and the stick on its menu actions, but no button to choose or go back with
	for b: Array in [["ui_accept", "joy:0"], ["ui_cancel", "joy:1"], ["ui_close_dialog", "joy:1"]]:
		if InputMap.has_action(b[0]) and not InputMap.action_has_event(b[0], Keys.event_for(b[1])):
			InputMap.action_add_event(b[0], Keys.event_for(b[1]))
	var layer := CanvasLayer.new()
	layer.layer = 110
	add_child(layer)
	_ring = Panel.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := UiKit.style(Color(UiKit.GOLD, 0.0), UiKit.GOLD, 6, 2, 0)
	s.set_expand_margin_all(3.0)
	_ring.add_theme_stylebox_override("panel", s)
	_ring.visible = false
	layer.add_child(_ring)
	_hint = UiKit.panel()
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_stylebox_override("panel", UiKit.style(UiKit.PANEL, UiKit.LINE, 4, 1, 10))
	_hint.visible = false
	_hint_text = UiKit.label("", 14)
	_hint.add_child(_hint_text)
	layer.add_child(_hint)


# ------------------------------------------------------------------ what is pressed

func handle(e: InputEvent) -> void:
	if e is InputEventMouseButton or (e is InputEventMouseMotion and (e as InputEventMouseMotion).relative.length() > 3.0):
		_use(false)
		return
	var m := top()
	var press := _press(e, not m.is_empty())
	if press == "":
		return
	_use(true)
	if m.is_empty() or press == "other" or Time.get_ticks_msec() < int(m.from):
		return
	var c := picked()
	if DIRS.has(press):
		get_viewport().set_input_as_handled()          # Godot's own way of moving on would come on top
		if c:
			_step(m, c, DIRS[press], e.is_echo())
	elif press in ["lb", "rb", "lt", "rt"]:
		var rows := _tab_rows(m.root)
		var i := 0 if press.ends_with("b") else 1
		if i < rows.size():
			get_viewport().set_input_as_handled()
			(rows[i] as TabRow).step(-1 if press.begins_with("l") else 1)
			_forget(m)
	elif press == "x" and not _extra(m, c).is_empty():
		get_viewport().set_input_as_handled()
		(_extra(m, c)[1] as Callable).call()
	elif press == "a" and (c is LineEdit or c is SpinBox):
		get_viewport().set_input_as_handled()
		TypePad.open((c as SpinBox).get_line_edit() if c is SpinBox else c as LineEdit)


## Names a press: a direction, "a", "x", "lb", "rb", "lt", "rt", "other" for the rest of the controller,
## and "" for what isn't a press or isn't ours. Arrow keys only count in a menu, and not while typing.
func _press(e: InputEvent, in_menu: bool) -> String:
	if e is InputEventJoypadButton:
		var b: String = BUTTONS.get((e as InputEventJoypadButton).button_index, "other")
		if not e.is_pressed():
			if b == _held:
				_held = ""
			return ""
		if DIRS.has(b):
			_hold(b)
		return b
	if e is InputEventJoypadMotion:
		var j := e as InputEventJoypadMotion
		if TRIGGERS.has(j.axis):
			var was: bool = _pulled.get(j.axis, false)
			_pulled[j.axis] = j.axis_value > (0.3 if was else 0.6)
			return TRIGGERS[j.axis] if _pulled[j.axis] and not was else ""
		if j.axis > JOY_AXIS_LEFT_Y:
			return "other" if absf(j.axis_value) > 0.5 else ""
		_stick[j.axis] = j.axis_value
		var d := ""
		if _stick.length() > (0.4 if _stick_dir != "" else 0.6):
			d = ("right" if _stick.x > 0.0 else "left") if absf(_stick.x) > absf(_stick.y) else ("down" if _stick.y > 0.0 else "up")
		if d == _stick_dir:
			return ""
		if _held == _stick_dir:
			_held = ""
		_stick_dir = d
		if d != "":
			_hold(d)
		return d
	if e is InputEventKey and in_menu:
		var f := get_viewport().gui_get_focus_owner()
		var typing := f is TextEdit or (f is LineEdit and (f as LineEdit).is_editing())
		for d: String in DIRS:
			if e.is_action_pressed("ui_" + d, true) and not (typing and (f is TextEdit or DIRS[d].x != 0)):
				return d
	return ""


## Somebody else took this event (a box waiting for a key): only remember what's down, so that letting go
## of a trigger isn't taken for another pull.
func note(e: InputEvent) -> void:
	_press(e, false)
	_held = ""


func _hold(d: String) -> void:
	_held = d
	_held_t = WAIT
	_held_n = 0


func _use(v: bool) -> void:
	if on == v:
		return
	on = v
	var c := picked()
	if not v and c and not (c is LineEdit or c is SpinBox):
		c.release_focus()
	_dress()


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	# over a dialog window of Godot's own the mouse never gets to handle()
	if on and not get_viewport().get_embedded_subwindows().is_empty() and Input.get_last_mouse_velocity().length() > 60.0:
		_use(false)
	_dress()
	var m := top()
	var c: Control = null
	if on and not m.is_empty() and Time.get_ticks_msec() >= int(m.from):
		c = picked()
		_unset = 0 if c else _unset + 1
		if c == null and _unset >= 2:          # a page that was just built needs a frame to find its place
			c = _home(m)
	if c and _held != "":
		if not Input.is_action_pressed("ui_" + _held):
			_held = ""                         # let go while something else was listening
		else:
			_held_t -= Game.real_delta(delta)
			if _held_t <= 0.0:
				_held_t = AGAIN
				_held_n += 1
				_step(m, c, DIRS[_held], true)
				c = picked()
	_ring.visible = c != null
	_hint.visible = c != null and Keys.using_pad
	if c == null:
		return
	m.rect = c.get_global_rect()
	var xf := c.get_global_transform_with_canvas()
	_ring.position = xf.origin
	_ring.size = c.size * xf.get_scale()
	if _hint.visible:
		_hint_text.text = _help(m, c)
		_hint.reset_size()
		_hint.position = Vector2(_hint.get_viewport_rect().size.x - _hint.size.x - 12.0, 8.0)


## No mouse pointer while it isn't used, and nothing lit up under the place where it was left.
func _dress() -> void:
	var hide := on and not _menus.is_empty()
	if hide and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	elif not hide and Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var want := Control.MOUSE_BEHAVIOR_DISABLED if on else Control.MOUSE_BEHAVIOR_INHERITED
	for m: Dictionary in _menus:
		if (m.root as Control).mouse_behavior_recursive != want:
			(m.root as Control).mouse_behavior_recursive = want


func _help(m: Dictionary, c: Control) -> String:
	var name_of := func(code: String) -> String: return Keys.code_label(code)
	var out := PackedStringArray()
	if c is Slider or c is SpinBox:
		out.append("◀ ▶  " + Lang.t("Change"))
	if c is LineEdit or c is SpinBox:
		out.append("%s  %s" % [name_of.call("joy:0"), Lang.t("Type")])
	elif not c is Slider:
		out.append("%s  %s" % [name_of.call("joy:0"), Lang.t("Choose")])
	var x := _extra(m, c)
	if not x.is_empty():
		out.append("%s  %s" % [name_of.call("joy:2"), Lang.t(x[0])])
	if m.back:
		out.append("%s  %s" % [name_of.call("joy:1"), Lang.c("menu", "Back")])
	var rows := _tab_rows(m.root)
	for i in mini(rows.size(), 2):
		out.append("%s %s  %s" % [name_of.call("joy:9" if i == 0 else "jaxis:4+"), name_of.call("joy:10" if i == 0 else "jaxis:5+"), Lang.t((rows[i] as TabRow).what)])
	return "      ".join(out)


func _extra(m: Dictionary, c: Control) -> Array:
	if c and c.has_meta("pad_x"):
		return c.get_meta("pad_x")
	return (m.root as Control).get_meta("pad_x", [])


# ------------------------------------------------------------------ picking a control

## The picked control of the menu in use, null if there is none (or it can't be used any more).
func picked() -> Control:
	var m := top()
	var f := get_viewport().gui_get_focus_owner()
	if m.is_empty() or f == null:
		return null
	if f is LineEdit and f.get_parent() is SpinBox:
		f = f.get_parent()
	return f if (m.root as Control).is_ancestor_of(f) and _usable(f) else null


func pick(c: Control) -> void:
	var t: Control = (c as SpinBox).get_line_edit() if c is SpinBox else c
	if t.focus_mode == Control.FOCUS_NONE:
		# UiKit's buttons don't keep the focus a mouse click would give them: Space is for jumping
		t.focus_mode = Control.FOCUS_ALL
		t.focus_exited.connect(func() -> void: t.focus_mode = Control.FOCUS_NONE, CONNECT_ONE_SHOT)
	t.grab_focus()
	if t is LineEdit and (t as LineEdit).is_editing():
		(t as LineEdit).unedit()
	_reveal(c)
	var m := top()
	if not m.is_empty():
		m.last = c


## Where to begin: where the player was, or the nearest thing left if that's gone, or the first control.
func _home(m: Dictionary) -> Control:
	var list := controls(m.root)
	if list.is_empty():
		return null
	var c: Control = null
	if is_instance_valid(m.last) and list.has(m.last):
		c = m.last
	elif (m.rect as Rect2).has_area():
		var at := (m.rect as Rect2).get_center()
		var best := INF
		for o: Control in list:
			var off := (o.get_global_rect().get_center() - at).abs()
			if off.x + off.y * 3.0 < best:
				best = off.x + off.y * 3.0
				c = o
	else:
		c = _first(list)
	pick(c)
	return c


## The first control of the page: what comes after the (innermost) tabs, if there are any.
static func _first(list: Array) -> Control:
	var tab := func(o: Control) -> bool: return o.get_parent() is TabRow
	var at := list.rfind_custom(tab) + 1
	if at < list.size():
		return list[at]
	var rest_ := list.filter(func(o: Control) -> bool: return not tab.call(o))
	return list[0] if rest_.is_empty() else rest_[0]


## Another page: begin at its top.
func _forget(m: Dictionary) -> void:
	m.last = null
	m.rect = Rect2()
	_unset = 0
	var f := get_viewport().gui_get_focus_owner()
	if f:
		f.release_focus()


## Everything in a menu that can be picked, in tree order.
static func controls(n: Node, out: Array = []) -> Array:
	for c in n.get_children():
		if c is Window or c is Viewport or (c is Control and not (c as Control).visible):
			continue
		if c is Control and _usable(c):
			out.append(c)
		if not c is SpinBox:
			controls(c, out)
	return out


static func _usable(c: Control) -> bool:
	if not c.is_visible_in_tree() or c.is_queued_for_deletion():
		return false
	if c is BaseButton:
		return not (c as BaseButton).disabled
	if c is Slider:
		return (c as Slider).editable
	if c is SpinBox:
		return (c as SpinBox).editable
	if c is LineEdit:
		return (c as LineEdit).editable
	return c.focus_mode == Control.FOCUS_ALL and not c is Container


static func _tab_rows(n: Node, out: Array = []) -> Array:
	for c in n.get_children():
		if c is Control and (c as Control).visible:
			if c is TabRow:
				out.append(c)
			_tab_rows(c, out)
	return out


static func _scroll_of(c: Node) -> ScrollContainer:
	var n := c.get_parent()
	while n and not n is ScrollContainer:
		n = n.get_parent()
	return n as ScrollContainer


static func _panel_of(c: Node) -> PanelContainer:
	var n := c.get_parent()
	while n and not n is PanelContainer:
		n = n.get_parent()
	return n as PanelContainer


# ------------------------------------------------------------------ moving

func _step(m: Dictionary, c: Control, d: Vector2i, again: bool) -> void:
	if d.x != 0 and _nudge(c, d.x, _held_n if again else 0):
		return
	var to := neighbour(m.root, c, d)
	if to == null and d.y != 0 and not again:
		to = _other_end(m.root, c, d)
	if to:
		pick(to)
		Sfx.ui("ui_hover")


## Left and right change a slider or a number. Held down, it goes faster.
func _nudge(c: Control, way: int, n: int) -> bool:
	if not (c is Slider or c is SpinBox):
		return false
	var r := c as Range
	var by := maxf(r.step, 0.0001)
	if c is Slider:
		by = maxf(by, snappedf((r.max_value - r.min_value) / 40.0, by)) * (3.0 if n > 8 else 1.0)
	else:
		by *= 100.0 if n > 40 else (10.0 if n > 15 else 1.0)
	r.value += by * way
	if c is Slider and n == 0:
		(c as Slider).drag_ended.emit(true)            # what a slider does when the mouse lets go of it
	return true


## The next control that way. A game can name one itself (Control.focus_neighbor_*). Inside a scrolling list
## the list comes first, also the part that's out of sight; beyond it only what can be seen counts.
static func neighbour(root: Control, c: Control, d: Vector2i) -> Control:
	var side: Side = {Vector2i.LEFT: SIDE_LEFT, Vector2i.RIGHT: SIDE_RIGHT, Vector2i.UP: SIDE_TOP, Vector2i.DOWN: SIDE_BOTTOM}[d]
	var own := c.get_focus_neighbor(side)
	if not own.is_empty() and c.get_node_or_null(own) is Control:
		return c.get_node(own)
	var all := controls(root).filter(func(o: Control) -> bool: return o != c)
	var from := c.get_global_rect()
	var list := _scroll_of(c)
	if list:
		var near := _nearest(all.filter(func(o: Control) -> bool: return _scroll_of(o) == list), from, d, d.x != 0)
		if near:
			return near
		if d.y != 0:
			from = Rect2(from.position.x, list.global_position.y, from.size.x, list.size.y)
	var seen := all.filter(func(o: Control) -> bool: return (list == null or _scroll_of(o) != list) and _in_sight(o))
	var straight := _nearest(seen, from, d, d.x != 0)
	if straight or d.y != 0:
		return straight
	# nothing beside it: over to the next panel, not up or down in this one
	var here := _panel_of(c)
	return _nearest(seen.filter(func(o: Control) -> bool:
		return not o.get_parent() is TabRow and (here == null or not here.is_ancestor_of(o))), from, d, false)


static func _in_sight(c: Control) -> bool:
	var s := _scroll_of(c)
	return s == null or s.get_global_rect().intersects(c.get_global_rect())


## `level`: only what lies straight ahead.
static func _nearest(list: Array, from: Rect2, d: Vector2i, level: bool) -> Control:
	var a := 0 if d.x != 0 else 1                      # the axis we move along, and the other one
	var b := 1 - a
	var best: Control = null
	var best_score := INF
	for o: Control in list:
		var r := o.get_global_rect()
		var ahead := (r.position[a] - from.end[a]) if d[a] > 0 else (from.position[a] - r.end[a])
		if ahead < -0.5 * minf(r.size[a], from.size[a]):
			continue
		var aside := maxf(maxf(r.position[b] - from.end[b], from.position[b] - r.end[b]), 0.0)
		if level and aside > 0.0:
			continue
		var score := maxf(ahead, 0.0) + aside * 2.0 + absf(r.position[b] - from.position[b]) * 0.05
		if score < best_score:
			best_score = score
			best = o
	return best


## From the last one down to the first, and back.
static func _other_end(root: Control, c: Control, d: Vector2i) -> Control:
	var from := c.get_global_rect()
	var best: Control = null
	var best_score := -INF
	for o: Control in controls(root):
		var r := o.get_global_rect()
		var aside := maxf(maxf(r.position.x - from.end.x, from.position.x - r.end.x), 0.0)
		var score := (from.get_center().y - r.get_center().y) * d.y - aside * 3.0
		if o != c and score > best_score and _in_sight(o):
			best_score = score
			best = o
	for i in 20:                       # there may be more a little to the side of it: on to the very last
		if best == null:
			break
		var at := best.get_global_rect()
		var next := _nearest(controls(root).filter(func(o: Control) -> bool: return o != c and o != best and _in_sight(o)), at, -d, false)
		if next == null or maxf(next.global_position.x - at.end.x, at.position.x - next.get_global_rect().end.x) > 80.0 or (at.get_center().y - next.get_global_rect().get_center().y) * d.y <= 0.0:
			break
		best = next
	return best


static func _reveal(c: Control) -> void:
	var s := _scroll_of(c)
	if s == null:
		return
	var y := c.global_position.y - s.global_position.y + s.scroll_vertical
	var first: Control = controls(s)[0]
	if s.scroll_vertical > y - MARGIN:
		s.scroll_vertical = 0 if c == first else int(y - MARGIN)
	elif y + c.size.y + MARGIN > s.scroll_vertical + s.size.y:
		s.scroll_vertical = int(y + c.size.y + MARGIN - s.size.y)
