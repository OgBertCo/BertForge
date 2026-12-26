class_name TabRow
extends HBoxContainer
## A row of buttons that turns pages, with the current one lit. MenuNav turns it with LB and RB (§13.6).

signal turned(id: String)

var current := ""
var what := "Page"                 # what the corner line calls it: "LB RB  Page"


func _init(what_ := "Page", gap := 4) -> void:
	what = what_
	add_theme_constant_override("separation", gap)


func add(id: String, text: String) -> void:
	var b := UiKit.button(text, func() -> void: turn(id))
	b.toggle_mode = true
	b.set_meta("page", id)
	add_child(b)


func ids() -> Array:
	return get_children().map(func(b: Button) -> String: return b.get_meta("page"))


## Lights a tab without telling anybody.
func mark(id: String) -> void:
	current = id
	for b: Button in get_children():
		b.set_pressed_no_signal(b.get_meta("page") == id)


func turn(id: String) -> void:
	mark(id)
	turned.emit(id)


## The next tab (1) or the one before (-1), round and round.
func step(by: int) -> void:
	var list := ids()
	if not list.is_empty():
		Sfx.ui()
		turn(list[posmod(list.find(current) + by, list.size())])
