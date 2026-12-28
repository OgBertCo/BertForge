class_name ElevatorPanel
extends ModalPanel
## The buttons in an elevator with more than two stops (BERT-FORGE §10.10): top floor first, with the storeys'
## names, and what's locked. A number key picks the floor of that number.

var elevator: Elevator
var who: Node3D


static func open(el: Elevator, by: Node3D) -> ElevatorPanel:
	var p := ElevatorPanel.new()
	p.elevator = el
	p.who = by
	p.pause_game = not Net.is_online()
	var root := ModalPanel.scene_root()
	if root:
		root.add_child(p)
	return p


func _build(root: Control) -> void:
	super(root)
	panel.custom_minimum_size = Vector2(320, 0)
	title("Elevator")
	var d := elevator.level.data
	for i in range(elevator.stops.size() - 1, -1, -1):
		var here := i == elevator.at
		var needs := elevator.needs(i, who)
		var b := UiKit.button("%s%s" % [d.storey_title(elevator.stops[i]), "   " + Lang.t("(you're here)") if here else "   " + Lang.t("(%s keycard)", Lang.c("keycard", needs)) if needs != "" else ""],
			_pick.bind(i))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = here
		if elevator.locks.has(i):
			b.add_theme_color_override("font_color", (Door.LOCK_COLORS.get(elevator.locks[i], UiKit.WARN) as Color).lightened(0.25))
		body.add_child(b)
	body.add_child(UiKit.button(Lang.t("Stay  [%s]", Keys.label("pause")), close))


func _pick(i: int) -> void:
	close()
	if is_instance_valid(elevator) and is_instance_valid(who):
		elevator.ask(i, who)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.is_pressed() and not e.is_echo():
		var said := (e as InputEventKey).as_text_physical_keycode().trim_prefix("Kp ")
		for i in elevator.stops.size():
			if said == elevator.level.data.storey_label(elevator.stops[i]) and i != elevator.at:
				get_viewport().set_input_as_handled()
				_pick(i)
				return
	super(e)
