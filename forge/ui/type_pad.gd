class_name TypePad
extends ModalPanel
## Letters to pick with a controller, for a text field (§13.6). A number field gets digits only.

const ROWS := ["1234567890", "qwertyuiop", "asdfghjkl_", "zxcvbnm.-:"]
const KEY := Vector2(46, 38)

var edit: LineEdit
var _shown: LineEdit
var _letters: Array[Button] = []
var _big := false


static func open(edit_: LineEdit) -> void:
	var t := TypePad.new()
	t.edit = edit_
	var root := ModalPanel.scene_root()
	if root:
		t.pause_game = root.get_tree().paused
		root.add_child(t)


func _build(root: Control) -> void:
	super(root)
	panel.custom_minimum_size = Vector2(0, 0)
	root.set_meta("pad_x", [Lang.later("Delete"), _delete])
	_shown = LineEdit.new()
	_shown.editable = false
	_shown.text = edit.text
	_shown.placeholder_text = edit.placeholder_text
	_shown.max_length = edit.max_length
	_shown.custom_minimum_size.y = 40
	_shown.add_theme_color_override("font_uneditable_color", UiKit.TEXT)
	body.add_child(_shown)
	for r: String in (ROWS.slice(0, 1) if edit.get_parent() is SpinBox else ROWS):
		var row := UiKit.hbox(4)
		body.add_child(row)
		for ch in r:
			var b := UiKit.button(ch, func() -> void: pass, KEY.x)
			b.custom_minimum_size = KEY
			b.pressed.connect(func() -> void: _type(b.text))
			row.add_child(b)
			_letters.append(b)
	var last := UiKit.hbox(4)
	body.add_child(last)
	if not edit.get_parent() is SpinBox:
		last.add_child(UiKit.button("Capitals", _shift, 100))
		last.add_child(UiKit.button("Space", func() -> void: _type(" "), 100))
	last.add_child(UiKit.button("Delete", _delete, 100))
	var done := UiKit.button("Done", _done)
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	last.add_child(done)


func _type(s: String) -> void:
	if _shown.max_length == 0 or _shown.text.length() < _shown.max_length:
		_shown.text += s


func _delete() -> void:
	_shown.text = _shown.text.left(-1)


func _shift() -> void:
	_big = not _big
	for b in _letters:
		b.text = b.text.to_upper() if _big else b.text.to_lower()


func _done() -> void:
	if is_instance_valid(edit):
		edit.text = _shown.text
		edit.text_changed.emit(edit.text)
		edit.text_submitted.emit(edit.text)
	close()
