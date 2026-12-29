class_name SettingsView
extends VBoxContainer
## The settings screen (BERT-FORGE §13.4): a page per tab, built from SettingsTable's rows, and the Keys
## page (KeysView). The main menu shows it as a tab, SettingsMenu as a panel over the game.

const NAME_W := 210.0
const VALUE_W := 74.0

static var last_page := "game"
static var _back_to := ""          # the setting that had the page built again: whoever changed it is still there afterwards

var size_wanted := Vector2(600, 380)
var page := ""
var controls := {}                 # id -> its Control, on the page that's showing
var _tabs: TabRow
var _scroll: ScrollContainer
var _hint: Label
var _reset: Button


func _init(size_ := Vector2(600, 380)) -> void:
	size_wanted = size_


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	_tabs = TabRow.new()
	_tabs.most = size_wanted.x
	add_child(_tabs)
	for p: Array in SettingsTable.pages():
		if p[0] != "keys" and SettingsTable.on_page(p[0]).is_empty():
			continue
		_tabs.add(p[0], str(p[1]))
	_tabs.turned.connect(open)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = size_wanted
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	var foot := UiKit.hbox(12)
	add_child(foot)
	_hint = UiKit.label("", 14, UiKit.DIM)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.custom_minimum_size.y = 40
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.add_child(_hint)
	_reset = UiKit.button("Reset page", _reset_page)
	_reset.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(_reset)
	open(str(Game.args.get("settings", last_page)))      # --settings=keys etc. for screenshots
	Game.settings_changed.connect(_sync)


## One setting can change others (the difficulty and its parts): the page shows what is.
func _sync() -> void:
	for id: String in controls:
		var c: Control = controls[id]
		var r := SettingsTable.row(id)
		var v: Variant = Game.settings[id]
		if c is CheckBox:
			(c as CheckBox).set_pressed_no_signal(v == true)
			(c as CheckBox).text = SettingsTable.text(r, v)
		elif c is OptionButton:
			var options: Array = r.options
			for i in options.size():
				if typeof(options[i][0]) == typeof(v) and options[i][0] == v and (c as OptionButton).selected != i:
					(c as OptionButton).select(i)
		elif c is HSlider:
			(c as HSlider).set_value_no_signal(float(SettingsTable.percent(float(v))) if str(r.get("kind", "")) == "volume" else float(v))
			(c.get_meta("shown") as Label).text = SettingsTable.text(r, v)


func open(id: String) -> void:
	if not _tabs.ids().has(id):
		id = "game"
	page = id
	last_page = id
	_tabs.mark(id)
	controls.clear()
	for c in _scroll.get_children():
		_scroll.remove_child(c)
		c.queue_free()
	hint(_page_note())
	if id == "keys":
		var keys := KeysView.new()
		keys.view = self
		_scroll.add_child(keys)
	else:
		var v := UiKit.vbox(8)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for s: String in SettingsTable.on_page(id):
			v.add_child(_row(s))
		_scroll.add_child(v)
	_scroll.scroll_vertical = 0
	if controls.has(_back_to):
		_return.call_deferred(controls[_back_to])
	_back_to = ""


func _return(c: Control) -> void:
	if not is_instance_valid(c) or not c.is_inside_tree():
		return
	await get_tree().process_frame               # the rows have their places by then
	if is_instance_valid(c) and c.is_inside_tree():
		_scroll.ensure_control_visible(c)
		if MenuNav.on:
			Game.menu_nav.pick(c)


func _open_again() -> void:
	if is_inside_tree():               # the main menu has made itself a new one by now
		open(page)


func hint(text: String, color := UiKit.DIM) -> void:
	_hint.text = Keys.fill(text)
	_hint.add_theme_color_override("font_color", color)


func _page_note() -> String:
	if page == "display" and Engine.is_embedded_in_editor():
		return Lang.later("The window, VSync and the frame rate limit wait until the game runs outside the Godot editor.")
	return ""


func _reset_page() -> void:
	Game.reset_settings(page)
	open(page)
	hint(Lang.later("Back to the standard keys.") if page == "keys" else Lang.later("Back to the standard settings on this page."), UiKit.OK)


# ------------------------------------------------------------------ rows

func _row(id: String) -> Control:
	var r := SettingsTable.row(id)
	var h := UiKit.hbox(12)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	h.custom_minimum_size.y = 30
	var l := UiKit.label(str(r.get("name", id)), 16)
	l.custom_minimum_size.x = NAME_W
	h.add_child(l)
	var c := _control(id, r, h)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	controls[id] = c
	var about := func() -> void: hint(str(r.get("hint", "")))
	h.mouse_entered.connect(about)
	c.mouse_entered.connect(about)
	c.focus_entered.connect(about)
	return h


func _control(id: String, r: Dictionary, row: HBoxContainer) -> Control:
	var v: Variant = Game.settings[id]
	match str(r.get("kind", "")):
		"toggle":
			var box := CheckBox.new()
			box.button_pressed = v == true
			box.text = SettingsTable.text(r, v)
			box.toggled.connect(func(on: bool) -> void:
				Sfx.ui()
				Game.set_setting(id, on)
				box.text = SettingsTable.text(r, on))
			row.add_child(box)
			return box
		"choice":
			var pick := OptionButton.new()
			pick.custom_minimum_size.x = 230
			var options: Array = r.options
			for i in options.size():
				pick.add_item(SettingsTable.text(r, options[i][0]))
				if typeof(options[i][0]) == typeof(v) and options[i][0] == v:
					pick.select(i)
			pick.item_selected.connect(func(i: int) -> void:
				_back_to = id if id in ["language", "color_vision"] else ""
				Game.set_setting(id, options[i][0])
				if _back_to != "":
					_open_again.call_deferred()    # what's on it was put together before
				if (options[i] as Array).size() > 2:
					hint(str(options[i][2])))
			row.add_child(pick)
			return pick
	var s := HSlider.new()
	var loud := str(r.get("kind", "")) == "volume"
	s.min_value = 0.0 if loud else float(r.min)
	s.max_value = 100.0 if loud else float(r.max)
	s.step = 1.0 if loud else float(r.get("step", 0.01))
	s.value = float(SettingsTable.percent(float(v))) if loud else float(v)
	s.custom_minimum_size = Vector2(230, 20)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(s)
	var shown := UiKit.label(SettingsTable.text(r, v), 15, UiKit.DIM)
	shown.custom_minimum_size.x = VALUE_W
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(shown)
	s.set_meta("shown", shown)
	s.value_changed.connect(func(x: float) -> void:
		Game.set_setting(id, SettingsTable.from_percent(x) if loud else x)
		shown.text = SettingsTable.text(r, Game.settings[id]))
	# the wheel scrolls the page; it shouldn't change whatever slider it passes over
	s.scrollable = false
	s.drag_ended.connect(func(_c: bool) -> void:
		if loud:
			Sfx.ui())
	return s
