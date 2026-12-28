class_name KeysView
extends VBoxContainer
## The Keys page of the settings (BERT-FORGE §13.5): two keys or mouse buttons and one controller button
## for every action. Click a box and press the new key, right-click a box to empty it; with a controller,
## A on a box and X.

const NAME_W := 176.0
const BOX_W := 118.0
const PATIENCE := 8.0              # a controller has no Esc: its box stops waiting after this

var view: SettingsView
var waiting := ""                  # the action whose box waits for a key
var slot := 0
var _boxes := {}                   # id -> [Button, Button, Button]
var _undo := {}                    # id -> the button that brings the standard keys back
var _skip_frame := -1
var _until := 0                    # when the controller's box stops waiting


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 4)
	for g: Array in Keys.GROUPS + _own_groups():
		var ids := Keys.actions().keys().filter(func(id: String) -> bool:
			var a: Dictionary = Keys.actions()[id]
			return a.get("group", "other") == g[0] and a.get("hidden", false) != true)
		if ids.is_empty():
			continue
		var head := UiKit.hbox(6)
		add_child(head)
		var t := UiKit.label(str(g[1]), 16, UiKit.ACCENT)
		t.custom_minimum_size.x = NAME_W
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		head.add_child(t)
		if _boxes.is_empty():
			for c: String in [Lang.later("Key"), Lang.later("Second key"), Lang.later("Controller")]:
				var l := UiKit.label(c, 13, UiKit.DIM)
				l.custom_minimum_size.x = BOX_W
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				l.size_flags_vertical = Control.SIZE_SHRINK_END
				head.add_child(l)
		for id: String in ids:
			_add_row(id)
	refresh()
	_say(_help())


## Groups only the game's own actions use.
func _own_groups() -> Array:
	return Registry.settings_table.get("GROUPS", [])


func _add_row(id: String) -> void:
	var h := UiKit.hbox(6)
	add_child(h)
	var l := UiKit.label(str(Keys.actions()[id].get("name", id.capitalize())), 15)
	l.custom_minimum_size.x = NAME_W
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(l)
	var list := []
	for i in 3:
		var b := UiKit.button("", func() -> void: ask(id, i))
		b.custom_minimum_size = Vector2(BOX_W, 28)
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 14)
		b.gui_input.connect(func(e: InputEvent) -> void:
			if waiting == "" and e is InputEventMouseButton and e.is_pressed() and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
				empty(id, i))
		b.set_meta("pad_x", [Lang.c("box", "Empty"), func() -> void: empty(id, i)])
		h.add_child(b)
		list.append(b)
	_boxes[id] = list
	var back := UiKit.button("↺", func() -> void: restore(id))
	back.custom_minimum_size = Vector2(30, 28)
	back.tooltip_text = "Standard keys"
	h.add_child(back)
	_undo[id] = back


func refresh() -> void:
	for id: String in _boxes:
		for i in 3:
			var b: Button = _boxes[id][i]
			var code := Keys.in_slot(id, i)
			b.text = Lang.t("press...") if waiting == id and slot == i else Keys.code_label(code)
			b.disabled = Keys.is_fixed(id, i)
			b.add_theme_color_override("font_color", UiKit.GOLD if waiting == id and slot == i else UiKit.TEXT)
		# an action that came with a key and has none now stands out
		var dead := Keys.in_slot(id, 0) == "" and (Keys.actions()[id]["keys"] as Array).any(func(c: String) -> bool: return not Keys.is_pad(c))
		(_boxes[id][0] as Button).add_theme_stylebox_override("normal", UiKit.style(Color(0.14, 0.15, 0.21), UiKit.DANGER if dead else UiKit.LINE, 4, 1))
		(_undo[id] as Button).modulate.a = 1.0 if Keys.is_changed(id) else 0.0
		(_undo[id] as Button).disabled = not Keys.is_changed(id)


func _help() -> String:
	if MenuNav.on and Keys.using_pad:
		return Lang.t("%s on a box, then the new key or button. %s empties a box.", [Keys.code_label("joy:0"), Keys.code_label("joy:2")])
	return Lang.t("Click a box and press the new key. Right-click a box to empty it.")


func _say(text: String, color := UiKit.DIM) -> void:
	if view:
		view.hint(text, color)


# ------------------------------------------------------------------ changing a key

## Waits for the next key (or controller button, in the third column) and puts it in the box.
func ask(id: String, slot_: int) -> void:
	waiting = id
	slot = slot_
	_skip_frame = Engine.get_process_frames()
	_until = Time.get_ticks_msec() + int(PATIENCE * 1000.0)
	refresh()
	_say((Lang.t("Press a controller button for \"%s\".", _name(id)) if slot == Keys.PAD_SLOT else Lang.t("Press a key or mouse button for \"%s\".", _name(id))) + " " + _way_out(), UiKit.GOLD)


func _way_out() -> String:
	if slot == Keys.PAD_SLOT:
		return Lang.t("Esc, or wait: leave it as it is.")
	return Lang.t("%s: leave it as it is.", Keys.code_label("joy:1") if Keys.using_pad else Keys.code_label(Keys.MENU_KEY))


func _process(_d: float) -> void:
	if waiting != "" and slot == Keys.PAD_SLOT and Time.get_ticks_msec() > _until:
		stop()
		_say(_help())


func stop() -> void:
	waiting = ""
	refresh()


func empty(id: String, slot_: int) -> void:
	if Keys.in_slot(id, slot_) == "" or Keys.is_fixed(id, slot_):
		return
	Keys.clear(id, slot_)
	_changed()
	var none := Keys.in_slot(id, slot_ if slot_ == Keys.PAD_SLOT else 0) == ""
	_say(_help() if not none else Lang.t("\"%s\" has no controller button now.", _name(id)) if slot_ == Keys.PAD_SLOT else Lang.t("\"%s\" has no key now.", _name(id)), UiKit.WARN if none else UiKit.DIM)


func restore(id: String) -> void:
	var lost := Keys.restore(id)
	_changed()
	_say(Lang.t("\"%s\" has its standard keys back.", _name(id)) + _taken(lost), UiKit.WARN if not lost.is_empty() else UiKit.OK)


func _changed() -> void:
	Game.touch_settings()
	Game.settings_changed.emit()
	refresh()


## While a box waits, the next press belongs to it and nobody else sees it.
func _input(e: InputEvent) -> void:
	if waiting == "" or Engine.get_process_frames() == _skip_frame:
		return
	if e is InputEventMouseMotion:
		return
	get_viewport().set_input_as_handled()
	Keys.notice(e)
	Game.menu_nav.note(e)
	var code := Keys.code_of(e)
	if code == "":
		return
	if code == Keys.MENU_KEY or (code == "joy:1" and slot != Keys.PAD_SLOT):
		stop()
		_say(_help())
		return
	if Keys.is_pad(code) != (slot == Keys.PAD_SLOT):
		_say((Lang.t("This column is for a controller.") if slot == Keys.PAD_SLOT else Lang.t("Controller buttons go in the third column.")) + " " + _way_out(), UiKit.WARN)
		return
	var no := Keys.refusal(code)
	if no != "":
		_say(no + " " + Lang.t("Press another, or Esc."), UiKit.WARN)
		return
	var id := waiting
	var lost := Keys.bind(id, slot, code)
	waiting = ""
	Sfx.ui()
	_changed()
	_say(Lang.t("\"%s\" is on %s now.", [_name(id), Keys.code_label(code)]) + _taken(lost), UiKit.WARN if not lost.is_empty() else UiKit.OK)


func _taken(lost: Array) -> String:
	var out := ""
	for id: String in lost:
		var left := Keys.in_slot(id, Keys.PAD_SLOT if slot == Keys.PAD_SLOT else 0)
		out += "  " + (Lang.t("\"%s\" lost it and still has %s.", [_name(id), Keys.code_label(left)]) if left != "" else Lang.t("\"%s\" lost it and has no button.", _name(id)) if slot == Keys.PAD_SLOT
			else Lang.t("\"%s\" lost it and has no key.", _name(id)))
	return out


func _name(id: String) -> String:
	return Lang.t(str(Keys.actions()[id].get("name", id.capitalize())))
