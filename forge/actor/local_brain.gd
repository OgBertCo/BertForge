class_name LocalBrain
extends ActorBrain
## The local human: keyboard, mouse and controller through the input map (Keys), with the player's
## settings for speed, and for buttons that are pressed once instead of held.

const PAD_LOOK := 3.2              # radians / second at full stick
const PAD_BOOST := 0.6             # and this much more once it's been held there
const ONCE := {"aim": "aim_mode", "crouch": "crouch_mode"}      # button -> the setting that makes it "Press once"
var enabled := true
var _mouse := Vector2.ZERO
var _on := {}                      # ONCE buttons now switched on
var _slid := false
var _help := AimHelp.new()
var _full_t := 0.0                 # how long the stick has been all the way over
static var _spent := {}           # buttons that did something in a menu: nothing more until they're let go


func _unhandled_input(e: InputEvent) -> void:
	if not enabled:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse += (e as InputEventMouseMotion).relative
	elif e is InputEventMouseButton and e.pressed and not (e as InputEventMouseButton).button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not get_tree().paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func think(input: ActorInput, real: float) -> void:
	if not enabled or get_tree().paused or ModalPanel.any_open():
		input.clear()
		input.commit()
		_mouse = Vector2.ZERO
		_on.clear()
		return
	var s: Dictionary = Game.settings
	var inv := -1.0 if s.invert_y == true else 1.0
	var mult: float = body.get("look_mult") if body and body.get("look_mult") != null else 1.0
	if body and body.get("aiming") == true:
		mult *= float(s.aim_sens)
	# mouse look is in real time already (pixels this frame); scale by the body's look multiplier
	input.look = Vector2(_mouse.x, _mouse.y * inv) * float(s.mouse_sens) * mult
	var pad := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	_full_t = _full_t + real if pad.length() > 0.92 and body and body.get("aiming") != true else 0.0
	if pad.length() > 0.01:
		var boost := 1.0 + PAD_BOOST * smoothstep(0.15, 0.6, _full_t) if s.pad_boost == true else 1.0
		input.look += Vector2(pad.x, pad.y * inv) * PAD_LOOK * float(s.pad_look) * real * pad.length() * mult * boost
	_mouse = Vector2.ZERO
	input.move = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	input.latch_sprint = s.sprint_mode != "hold"
	for b: String in _spent.keys():
		if not Input.is_action_pressed(b) and not Input.is_action_just_pressed(b):
			_spent.erase(b)
	for b in ActorInput.BUTTONS:
		if InputMap.has_action(b):
			input.set_held(b, _once(b) if ONCE.has(b) and s[ONCE[b]] == "toggle" and not body.get("loose") == true else _down(b))
	if Keys.using_pad and body is ForgePlayer and not (body as ForgePlayer).loose:
		input.look = _help.steer(body, input.look, Vector2(pad.x, pad.y * inv), input, real)
	input.commit()


## The press that closed a menu belongs to the menu.
static func let_go_first() -> void:
	for b: String in ActorInput.BUTTONS:
		if Input.is_action_just_pressed(b):
			_spent[b] = true


## A turn of the wheel, or a very quick tap, is over before the next tick: it still counts as one.
func _down(b: String) -> bool:
	return not _spent.has(b) and (Input.is_action_pressed(b) or Input.is_action_just_pressed(b))


## "Press once" buttons: on with one press, off with the next.
func _once(b: String) -> bool:
	if b == "aim" and body and body.get("weapons") and body.weapons.is_melee():
		_on.erase(b)
		return _down(b)                # blocking
	if Input.is_action_just_pressed(b) and not _spent.has(b):
		_on[b] = not _on.get(b, false)
	if b == "crouch":
		var sliding: bool = body != null and body.get("sliding") == true
		if (_slid and not sliding) or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("sprint"):
			_on[b] = false             # up again after a slide, a jump or a sprint
		_slid = sliding
	return _on.get(b, false)
