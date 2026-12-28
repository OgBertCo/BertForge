class_name HubScene
extends Node3D
## A third-person hub (game/scenes/hub.tscn): a grid level with NPCs, shops, beds, fridges and a
## job board, walked with the exploration controller. The life-sim clock runs here. The hub can
## be any level whose sidecar says "mode": "hub". Params: level, returning.

var level: GridLevel
var player: ExplorePlayer
var hud: HUD
var data: LevelData


func _ready() -> void:
	var path: String = Game.params.get("level", Registry.path("hub_level", "res://game/levels/hub.txt"))
	data = Game.params.level_data if Game.params.has("level_data") else LevelData.load_file(path)
	if data == null:
		data = LevelData.blank(10, 10)
	Progress.in_story = true
	if not Story.started:
		if not Story.load_game():
			Story.new_game()
	level = GridLevel.create(data)
	add_child(level)
	var starts := level.spawn_points("S")
	var start: Dictionary = starts[0] if not starts.is_empty() else {"pos": Vector3(4.5, 0, 4.5), "rot": 0}
	start = Game.start_at(start)
	player = ExplorePlayer.new()
	player.setup(Game.runner if Registry.characters.has(Game.runner) else Registry.character_order[0])
	player.position = start.pos + Vector3.UP * 0.1
	player.rotation.y = -int(start.rot) * PI / 2.0
	add_child(player)
	hud = HUD.new()
	add_child(hud)
	hud.set_mode("hub")
	var hints := Hints.new()
	add_child(hints)
	hints.setup(level, player, hud)
	Life.clock_running = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if bool(Game.params.get("returning", false)):
		HUD.toast(Lang.t("Back at %s. %s", [data.meta.get("name", Lang.later("the hub")), Life.time_string()]), UiKit.ACCENT)
	Story.emit_event("entered", {"scene": data.meta.get("id", "hub")})
	hints._events["start"] = 1.0
	if Game.params.get("returning", false) == true and not _from_editor():
		_keep.call_deferred()


func _from_editor() -> bool:
	return Game.params.get("from_editor", false) == true


## Once whatever coming back sets off has happened.
func _keep() -> void:
	await get_tree().process_frame
	if is_inside_tree():
		Story.autosave()


## Closing the window counts as leaving.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and data and not _from_editor() and not ModalPanel.any_open():
		Story.autosave()


func _exit_tree() -> void:
	Life.clock_running = false
	SaveSlots.touch()


func _process(d: float) -> void:
	if not _from_editor():
		SaveSlots.tick(Game.real_delta(d))
	if hud and player:
		hud._prompt.text = Keys.prompt("interact", player.focus_prompt) if not ModalPanel.any_open() else ""


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).physical_keycode == KEY_F5:
		if bool(Game.params.get("from_editor", false)):
			LevelEditor.back_from_playtest(Game.params)
	elif ModalPanel.any_open():
		return
	elif e.is_action_pressed("pause"):
		var extra := [[Lang.later("Save game"), Story.save_game], [Lang.later("Change operator"), _change_runner]]
		if Progress.on():
			extra.push_front([UpgradesUI.button_text(Game.runner), UpgradesUI.open])
		if bool(Game.params.get("from_editor", false)):
			extra.push_front([Lang.later("Back to editor"), func() -> void: LevelEditor.back_from_playtest(Game.params)])
		PauseMenu.open_menu(extra).on_leave = Callable() if _from_editor() else Story.autosave
	elif e.is_action_pressed("inventory"):
		InventoryUI.open("inventory")
	elif e.is_action_pressed("quest_log"):
		InventoryUI.open("quests")


func _change_runner() -> void:
	var i := Registry.character_order.find(Game.runner)
	Game.runner = Registry.character_order[(i + 1) % Registry.character_order.size()]
	HUD.toast(Lang.t("Operator: %s", Registry.character(Game.runner).get("name", Game.runner)), UiKit.ACCENT)
	Game.goto(scene_file_path, {"level": data.path, "returning": true})
