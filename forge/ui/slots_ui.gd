class_name SlotsUI
extends ModalPanel
## The save slots (BERT-FORGE §13.11), from the main menu: what's in each, and to play with one, copy, rename or empty it.

var _list: VBoxContainer


static func open() -> SlotsUI:
	var m := SlotsUI.new()
	var root := ModalPanel.scene_root()
	if root:
		root.add_child(m)
	return m


func _build(root: Control) -> void:
	super(root)
	panel.custom_minimum_size = Vector2(660, 0)
	title("Save slots")
	body.add_child(UiKit.label("Each has its own story, missions, experience and checkpoint. Settings are the same in all of them.", 14, UiKit.DIM))
	_list = UiKit.vbox(8)
	body.add_child(_list)
	body.add_child(UiKit.button("Back", close))
	_fill()


func _fill(hold := 0) -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	for n in range(1, SaveSlots.count() + 1):
		_list.add_child(_card(n, n == hold))


## `sure`: it asks whether to empty it, instead of offering everything else.
func _card(n: int, sure: bool) -> Control:
	var mine := n == SaveSlots.current
	var empty := SaveSlots.is_empty(n)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.style(Color(1, 1, 1, 0.045), UiKit.ACCENT if mine else Color(1, 1, 1, 0.12), 4, 2 if mine else 1, 10))
	var v := UiKit.vbox(4)
	card.add_child(v)
	v.add_child(UiKit.label(SaveSlots.name_of(n) + ("   ·   " + Lang.t("playing with this one") if mine else ""), 18, UiKit.ACCENT if mine else UiKit.TEXT))
	for line: String in SaveSlots.words(n):
		v.add_child(UiKit.label(line, 14, UiKit.DANGER if line.contains("damaged") else UiKit.DIM))
	var row := UiKit.hbox(6)
	v.add_child(row)
	if sure:
		row.add_child(UiKit.label("Everything in it will be gone for good.", 15, UiKit.DANGER))
		row.add_child(UiKit.button("Empty it", func() -> void:
			SaveSlots.wipe(n)
			_fill()
			_look_at(n)))
		var keep := UiKit.button("Keep it", func() -> void:
			_fill()
			_look_at(n))
		row.add_child(keep)
		keep.grab_focus.call_deferred()
		return card
	var use := UiKit.button("Play with this one", func() -> void:
		SaveSlots.use(n)
		close())
	use.disabled = mine
	row.add_child(use)
	if not empty:
		var to := SaveSlots.first_empty()
		var twin := UiKit.button("Copy", func() -> void:
			SaveSlots.copy(n, to)
			_fill()
			_look_at(to))
		twin.disabled = to == 0
		twin.tooltip_text = Lang.later("Into the first empty slot") if to > 0 else Lang.later("There's no empty slot to copy it to")
		row.add_child(twin)
	row.add_child(UiKit.button("Rename", _rename.bind(n, row)))
	if not empty:
		row.add_child(UiKit.button(Lang.c("empty it", "Empty"), func() -> void: _fill(n)))
	return card


func _rename(n: int, row: HBoxContainer) -> void:
	for c in row.get_children():
		row.remove_child(c)
		c.queue_free()
	var edit := LineEdit.new()
	edit.text = SaveSlots.name_of(n)
	edit.max_length = 24
	edit.custom_minimum_size.x = 260
	row.add_child(edit)
	var done := func() -> void:
		SaveSlots.rename(n, edit.text)
		_fill()
		_look_at(n)
	edit.text_submitted.connect(func(_t: String) -> void: done.call())
	row.add_child(UiKit.button("OK", done))
	edit.grab_focus()
	edit.select_all()


## A controller goes on from the slot it was at.
func _look_at(n: int) -> void:
	if not MenuNav.on:
		return
	for b: Button in _list.get_child(n - 1).find_children("*", "Button", true, false):
		if not b.disabled:
			b.grab_focus()
			return
