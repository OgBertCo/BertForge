class_name FitScroll
extends ScrollContainer
## As high as what's in it, but only as long as the panel it's in still fits the window: then it scrolls, and what's under it
## (the buttons of an end screen) stays in sight. One child, which may change its size.
##   var s := FitScroll.new(panel)   s.add_child(content)   box.add_child(s)
## The wheel, Page up and Page down, and the right stick move it.

const EDGE := 24.0                 # kept free above and below the panel
const LEAST := 90.0
const SPEED := 900.0               # pixels a second with the stick or a key held down

var _outer: Control


func _init(outer: Control = null) -> void:
	_outer = outer
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	get_viewport().size_changed.connect(fit)
	resized.connect(fit)
	for c in get_children():
		if c is Control:
			(c as Control).minimum_size_changed.connect(fit)
	if _outer:
		_outer.minimum_size_changed.connect(fit)
	fit()


func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(fit)


func fit() -> void:
	var need := 0.0
	for c in get_children():
		if c is Control:
			need = maxf(need, (c as Control).get_combined_minimum_size().y)
	var others := _outer.get_combined_minimum_size().y - get_combined_minimum_size().y if _outer else 0.0
	var high := ceilf(minf(need, maxf(get_viewport_rect().size.y - others - EDGE * 2.0, LEAST)))
	if absf(high - custom_minimum_size.y) > 0.5:
		custom_minimum_size.y = high


func _process(delta: float) -> void:
	if not is_visible_in_tree() or get_v_scroll_bar().max_value <= get_v_scroll_bar().page:
		return
	var way := Input.get_axis("ui_page_up", "ui_page_down") + Input.get_axis("look_up", "look_down")
	if absf(way) > 0.2:
		scroll_vertical += int(way * SPEED * Game.real_delta(delta))
