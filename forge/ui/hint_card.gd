class_name HintCard
extends PanelContainer
## The tutorial prompt on the HUD: a line of text with the keys in it drawn as keys (Hints).

const INK := Color("#14161d")

var _text := ""
var _lines: VBoxContainer
var _pad := false
var _on := false
var _tick: Tween


func _init() -> void:
	theme = UiKit.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiKit.style(Color(0.04, 0.05, 0.08, 0.82), Color(1, 1, 1, 0.14), 8, 1, 14))
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	offset_top = 130.0
	offset_bottom = 130.0
	_lines = UiKit.vbox(4)
	add_child(_lines)
	modulate.a = 0.0
	visible = false
	Game.settings_changed.connect(_build)


func say(text: String) -> void:
	if _tick:
		_tick.kill()
	_text = text
	_build()
	modulate = Color(1, 1, 1, 0)
	_on = true


func show_up(on: bool) -> void:
	offset_top = 130.0 if Space.here == null or HUD.current and HUD.current._on_a_floor() else -185.0          # out there the pod is where it would be
	offset_bottom = offset_top
	visible = on or modulate.a > 0.02 and _tick != null and _tick.is_running()
	if _on and on:
		modulate.a = minf(modulate.a + 0.06, 1.0)
	if _pad != Keys.using_pad:
		_build()


## Gone: green for a moment if they did it.
func goodbye(got: bool) -> void:
	_on = false
	_tick = create_tween().set_ignore_time_scale(true)
	if got:
		modulate = Color(0.6, 1.5, 0.7, modulate.a)
		_tick.tween_interval(0.35)
	_tick.tween_property(self, "modulate:a", 0.0, 0.3)


func _build() -> void:
	_pad = Keys.using_pad
	for c in _lines.get_children():
		_lines.remove_child(c)
		c.queue_free()
	var size_ := roundi(19.0 * float(Game.settings.text_scale))
	for line: String in _text.split("\n", false):
		var row := UiKit.hbox(3)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		_lines.add_child(row)
		for part: Array in parts(line):
			if part[0] == "key":
				row.add_child(_cap(part[1], size_))
			else:
				var l := UiKit.label(str(part[1]), size_)
				l.add_theme_color_override("font_outline_color", Color.BLACK)
				l.add_theme_constant_override("outline_size", 4)
				row.add_child(l)


## "Press {key:jump} to jump" -> [["text", "Press "], ["key", "Space"], ["text", " to jump"]]
static func parts(line: String) -> Array:
	var out := []
	var from := 0
	for m in RegEx.create_from_string("\\{key:(\\w+)\\}").search_all(line):
		if m.get_start() > from:
			out.append(["text", line.substr(from, m.get_start() - from)])
		var id := m.get_string(1)
		if id == "move":
			var l := Keys.move_label()
			for c: String in (l.split("") if l.length() == 4 else PackedStringArray([l])):
				out.append(["key", c])
		else:
			out.append(["key", Keys.label(id)])
		from = m.get_end()
	if from < line.length():
		out.append(["text", line.substr(from)])
	return out


func _cap(text: String, size_: int) -> Control:
	var p := PanelContainer.new()
	var s := UiKit.style(Color("#eef1f7"), Color("#9aa3b8"), 5, 0, 8)
	s.border_width_bottom = 3
	s.content_margin_top = 1.0
	s.content_margin_bottom = 3.0
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := UiKit.label(text, size_ - 2, INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = size_ * 0.7
	p.add_child(l)
	return p
