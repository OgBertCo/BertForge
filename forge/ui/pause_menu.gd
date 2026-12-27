class_name PauseMenu
extends ModalPanel
## The menu key: resume, restart, settings (SettingsMenu), quit to menu.
## Scenes add `extra_buttons` ([label, Callable]) for things like "Back to editor".

var extra_buttons: Array = []
var on_restart: Callable
var on_leave: Callable                   # before going back to the menu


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
	panel.custom_minimum_size = Vector2(380, 0)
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
	body.add_child(UiKit.button("Settings", SettingsMenu.open))
	body.add_child(UiKit.button("Quit to menu", func() -> void:
		close()
		if on_leave.is_valid():
			on_leave.call()
		Game.goto_menu()))
