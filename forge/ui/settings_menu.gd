class_name SettingsMenu
extends ModalPanel
## The settings as a panel over the game, opened from the pause menu.

var view: SettingsView


## `page`: the one to begin on, "" = the last one.
static func open(page := "") -> SettingsMenu:
	if page != "":
		SettingsView.last_page = page
	var m := SettingsMenu.new()
	var root := ModalPanel.scene_root()
	if root:
		m.pause_game = root.get_tree().paused      # an online match runs on
		root.add_child(m)
	return m


func _build(root: Control) -> void:
	super(root)
	title("Settings")
	view = SettingsView.new(Vector2(620, 470))
	body.add_child(view)
	body.add_child(UiKit.button("Back", close))
