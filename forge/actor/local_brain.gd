class_name LocalBrain
extends ActorBrain
## The local human: keyboard, mouse and gamepad through the input map (Game.INPUTS).

const PAD_LOOK := 3.2              # radians / second at full stick
var enabled := true
var _mouse := Vector2.ZERO
var _wheel_next := false
var _wheel_prev := false


func _unhandled_input(e: InputEvent) -> void:
	if not enabled:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse += (e as InputEventMouseMotion).relative
	elif e is InputEventMouseButton and e.pressed:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_wheel_next = true
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_wheel_prev = true
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not get_tree().paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func think(input: ActorInput, real: float) -> void:
	if not enabled or get_tree().paused:
		input.clear()
		input.commit()
		_mouse = Vector2.ZERO
		return
	var sens: float = Game.settings.mouse_sens
	var inv := -1.0 if Game.settings.invert_y else 1.0
	# mouse look is in real time already (pixels this frame); scale by the body's look multiplier
	var mult: float = body.get("look_mult") if body and body.get("look_mult") != null else 1.0
	input.look = Vector2(_mouse.x, _mouse.y * inv) * sens * mult
	var pad := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if pad.length() > 0.1:
		input.look += Vector2(pad.x, pad.y * inv) * PAD_LOOK * real * pad.length() * mult
	_mouse = Vector2.ZERO
	input.move = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	for b in ActorInput.BUTTONS:
		if b == "weapon_next" or b == "weapon_prev":
			continue
		if InputMap.has_action(b):
			input.set_held(b, Input.is_action_pressed(b))
	input.commit()
	if _wheel_next or Input.is_action_just_pressed("weapon_next"):
		input.tap("weapon_next")
	if _wheel_prev or Input.is_action_just_pressed("weapon_prev"):
		input.tap("weapon_prev")
	_wheel_next = false
	_wheel_prev = false
