class_name DialogueBox
extends ModalPanel
## The dialogue box: speaker plate and portrait on the left, the player's portrait on the right
## while choosing, typewriter text, numbered choices (keys 1-9, Space / E / click to continue).

var tree_data := {}
var dialogue_id := ""
var speaker_node: Node
var _name: Label
var _text: RichTextLabel
var _choices: VBoxContainer
var _portrait: ColorRect
var _initial: Label
var _me: ColorRect
var _node := {}
var _shown := 0.0
var _full := 0
var _typing := false


func _build(root: Control) -> void:
	var box := UiKit.panel(Vector2(0, 230))
	box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_left = 220
	box.offset_right = -220
	box.offset_top = -270
	box.offset_bottom = -30
	root.add_child(box)
	var row := UiKit.hbox(14)
	box.add_child(row)
	_portrait = ColorRect.new()
	_portrait.custom_minimum_size = Vector2(150, 150)
	row.add_child(_portrait)
	_initial = UiKit.label("", 72, Color(0, 0, 0, 0.55))
	_initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_initial.set_anchors_preset(Control.PRESET_FULL_RECT)
	_portrait.add_child(_initial)
	var col := UiKit.vbox(6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	_name = UiKit.label("", 22, UiKit.ACCENT2)
	col.add_child(_name)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.custom_minimum_size = Vector2(0, 70)
	_text.add_theme_font_size_override("normal_font_size", 19)
	col.add_child(_text)
	_choices = UiKit.vbox(3)
	col.add_child(_choices)
	_me = ColorRect.new()
	_me.custom_minimum_size = Vector2(110, 110)
	_me.color = Color(Registry.character(Game.runner).get("color", "#3de0ff"))
	var ml := UiKit.label(str(Registry.character(Game.runner).get("name", "?")).substr(0, 1), 56, Color(0, 0, 0, 0.5))
	ml.set_anchors_preset(Control.PRESET_FULL_RECT)
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ml.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_me.add_child(ml)
	row.add_child(_me)
	_goto("start")


func _goto(id: String) -> void:
	if id == "" or id == "end" or not tree_data.has(id):
		close()
		return
	var n: Dictionary = tree_data[id]
	if n.has("if") and not DialogueRunner.check(n["if"]):
		_goto(n.get("else", ""))
		return
	_node = n
	if n.has("do") and not DialogueRunner.run(n["do"]):
		close()
		return
	var spk: String = n.get("speaker", "")
	if spk == "" and speaker_node and speaker_node.has_method("speaker_name"):
		spk = speaker_node.speaker_name()
	var col := Color(n.get("color", "#ff9ad0"))
	if speaker_node and speaker_node.has_method("speaker_color") and not n.has("color"):
		col = speaker_node.speaker_color()
	spk = Lang.t(spk)
	_name.text = spk
	_name.add_theme_color_override("font_color", col.lightened(0.2))
	_portrait.color = col
	_initial.text = spk.substr(0, 1)
	_portrait.visible = spk != ""
	_text.text = DialogueRunner.fill(str(n.get("text", "")))
	_full = _text.get_total_character_count()
	_shown = 0.0
	_text.visible_characters = 0
	_typing = true
	for c in _choices.get_children():
		c.queue_free()
	_me.visible = false


func _show_choices() -> void:
	_typing = false
	_text.visible_characters = -1
	for c in _choices.get_children():
		c.queue_free()
	var choices: Array = (_node.get("choices", []) as Array).filter(func(c: Dictionary) -> bool: return not c.has("if") or DialogueRunner.check(c["if"]))
	_me.visible = not choices.is_empty()
	if choices.is_empty():
		var b := UiKit.button(Lang.t("Continue  [%s]", Keys.label("jump")), _continue)
		_choices.add_child(b)
		return
	MenuNav.rest(0.3)                  # whoever was hurrying the text along hasn't read them yet
	var i := 1
	for c: Dictionary in choices:
		var ch := c
		var b := UiKit.button("%d.  %s" % [i, DialogueRunner.fill(str(c.get("text", "...")))], func() -> void: _choose(ch))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_choices.add_child(b)
		i += 1


func _continue() -> void:
	_goto(_node.get("next", ""))


func _choose(c: Dictionary) -> void:
	Sfx.ui()
	if c.has("do") and not DialogueRunner.run(c["do"]):
		close()
		return
	_goto(c.get("next", ""))


func _process(delta: float) -> void:
	if not _typing:
		return
	_shown += Game.real_delta(delta) * 60.0
	_text.visible_characters = int(_shown)
	if int(_shown) % 3 == 0:
		pass
	if _shown >= _full:
		_show_choices()


func _unhandled_input(e: InputEvent) -> void:
	super(e)
	if e is InputEventKey and e.pressed and not e.echo:
		var k := (e as InputEventKey).physical_keycode
		if k >= KEY_1 and k <= KEY_9:
			var idx := k - KEY_1
			var buttons := _choices.get_children()
			if idx < buttons.size() and buttons[idx] is Button:
				(buttons[idx] as Button).pressed.emit()
			return
	if e.is_action_pressed("jump") or e.is_action_pressed("interact") or e.is_action_pressed("ui_accept"):
		if _typing:
			_show_choices()
		elif not _node.has("choices") or (_node.choices as Array).is_empty():
			_continue()
