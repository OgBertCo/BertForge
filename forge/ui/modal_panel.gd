class_name ModalPanel
extends CanvasLayer
## Base for pop-up panels (dialogue, shops, job board, inventory, quest log): pauses the game,
## frees the mouse, closes on the menu key, works with a controller (MenuNav). Panels can chain (a dialogue choice opening a shop): the game
## stays paused until the last one closes, then everything goes back the way it was.

signal closed

static var open_count := 0
static var _base_paused := false
static var _base_captured := false

var panel: PanelContainer
var body: VBoxContainer
var pause_game := true
var _closed := false


func _init() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if open_count == 0:
		_base_paused = get_tree().paused
		_base_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	open_count += 1
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if pause_game and not Net.is_online():        # nobody stops the game for the others
		get_tree().paused = true
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiKit.theme()
	add_child(root)
	_build(root)
	MenuNav.add(root)


## Default layout: a centred panel. Override for custom layouts.
func _build(root: Control) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	panel = UiKit.panel(Vector2(560, 0))
	center.add_child(panel)
	body = UiKit.vbox(8)
	panel.add_child(body)


func title(text: String, color := UiKit.ACCENT) -> void:
	body.add_child(UiKit.label(text, 24, color))


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	if _closed:
		return
	_closed = true
	open_count = maxi(open_count - 1, 0)
	LocalBrain.let_go_first()         # B closed it: that isn't a crouch
	if open_count == 0:
		get_tree().paused = _base_paused
		if _base_captured:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()
	queue_free()


## Thrown away with its scene instead of closed: it must not count as open for ever.
func _exit_tree() -> void:
	if not _closed:
		_closed = true
		open_count = maxi(open_count - 1, 0)


static func scene_root() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.current_scene if tree else null


static func any_open() -> bool:
	return open_count > 0
