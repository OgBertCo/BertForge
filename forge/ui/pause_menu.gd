class_name PauseMenu
extends ModalPanel
## Esc menu: resume, settings (camera mode, sensitivity, FOV, volume), restart, quit to menu.
## Scenes add `extra_buttons` ([label, Callable]) for things like "Back to editor".

var extra_buttons: Array = []
var on_restart: Callable


static func open_menu(extra := [], restart := Callable()) -> PauseMenu:
	var m := PauseMenu.new()
	m.extra_buttons = extra
	m.on_restart = restart
	var root := ModalPanel.scene_root()
	if root:
		root.add_child(m)
	return m


func _build(root: Control) -> void:
	super(root)
	panel.custom_minimum_size = Vector2(440, 0)
	title("Paused")
	body.add_child(UiKit.button("Resume", close))
	for b in extra_buttons:
		var cb: Callable = b[1]
		body.add_child(UiKit.button(str(b[0]), func() -> void:
			close()
			cb.call()))
	if on_restart.is_valid():
		body.add_child(UiKit.button("Restart", func() -> void:
			close()
			on_restart.call()))
	body.add_child(UiKit.label("Settings", 18, UiKit.ACCENT))
	body.add_child(settings_widgets())
	body.add_child(UiKit.button("Quit to menu", func() -> void:
		close()
		Game.goto_menu()))


## Shared settings controls (also used by the main menu).
static func settings_widgets() -> Control:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_child(UiKit.label("Camera", 15))
	var cam := OptionButton.new()
	for m in ["fp", "tp", "toggle"]:
		cam.add_item({"fp": "First person", "tp": "Third person", "toggle": "Toggle (V)"}[m])
	cam.selected = ["fp", "tp", "toggle"].find(Game.settings.camera_mode)
	cam.item_selected.connect(func(i: int) -> void:
		Game.settings.camera_mode = ["fp", "tp", "toggle"][i]
		Game.save_settings())
	g.add_child(cam)
	var sens := _slider_row("Mouse sensitivity", 0.0005, 0.006, float(Game.settings.mouse_sens), func(v: float) -> void: Game.settings.mouse_sens = v)
	g.add_child(sens[0])
	g.add_child(sens[1])
	g.add_child(UiKit.label("Field of view", 15))
	g.add_child(_slider(60.0, 110.0, float(Game.settings.fov), func(v: float) -> void: Game.settings.fov = v))
	g.add_child(UiKit.label("Master volume", 15))
	g.add_child(_slider(-40.0, 6.0, float(Game.settings.master_db), func(v: float) -> void: Game.settings.master_db = v))
	g.add_child(UiKit.label("Invert Y", 15))
	var inv := CheckBox.new()
	inv.button_pressed = bool(Game.settings.invert_y)
	inv.toggled.connect(func(on: bool) -> void:
		Game.settings.invert_y = on
		Game.save_settings())
	g.add_child(inv)
	g.add_child(UiKit.label("Reflex Time (single player)", 15))
	var rf := CheckBox.new()
	rf.button_pressed = bool(Game.settings.reflex)
	rf.toggled.connect(func(on: bool) -> void:
		Game.settings.reflex = on
		Game.save_settings())
	g.add_child(rf)
	if Registry.blood:
		g.add_child(UiKit.label("Blood", 15))
		var bl := CheckBox.new()
		bl.button_pressed = Blood.on()
		bl.toggled.connect(func(on: bool) -> void:
			Blood.set_on(on)
			Game.save_settings())
		g.add_child(bl)
	return g


static func _slider_row(label: String, lo: float, hi: float, v: float, cb: Callable) -> Array:
	return [UiKit.label(label, 15), _slider(lo, hi, v, cb)]


static func _slider(lo: float, hi: float, v: float, cb: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = (hi - lo) / 200.0
	s.value = v
	s.custom_minimum_size = Vector2(200, 20)
	s.value_changed.connect(func(x: float) -> void:
		cb.call(x)
		Game.save_settings())
	return s
