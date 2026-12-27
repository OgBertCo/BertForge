class_name ActorInput
extends RefCounted
## One tick of intent for an actor body. Filled by a brain: LocalBrain (keyboard / mouse / pad),
## BotBrain (arena AI) or a network brain. The body never reads Input directly, so bots and remote
## players drive exactly the same movement and combat code as the local player.

const BUTTONS := ["jump", "crouch", "sprint", "fire", "aim", "reload", "interact", "command", "pair", "melee",
	"toggle_view", "swap_shoulder", "weapon_next", "weapon_prev",
	"ability_1", "ability_2", "ability_3", "ability_4", "ability_5", "grapple", "throw"]

var move := Vector2.ZERO          # x right, y back (Input.get_vector convention)
var look := Vector2.ZERO          # radians to turn this tick: x yaw (right +), y pitch (down +)
var held := {}
var latch_sprint := true          # one press of sprint keeps running; false: only while it's held
var _prev := {}
var _taps := {}                    # button -> the tick it was tapped in
var pressed := {}
var released := {}


func set_held(button: String, down: bool) -> void:
	held[button] = down


## Call after the brain has set `held` for this tick: computes press / release edges.
func commit() -> void:
	pressed.clear()
	released.clear()
	for b in _taps:
		if _taps[b] == Engine.get_physics_frames():
			pressed[b] = true
	_taps.clear()
	for b in held:
		var now: bool = held[b]
		var was: bool = _prev.get(b, false)
		if now and not was:
			pressed[b] = true
		elif was and not now:
			released[b] = true
		_prev[b] = now


## A one-tick press that has no "held" phase (mouse wheel, network events).
func tap(button: String) -> void:
	pressed[button] = true
	_taps[button] = Engine.get_physics_frames()        # it counts whether it comes before or after commit()


func is_held(b: String) -> bool:
	return held.get(b, false)


func just_pressed(b: String) -> bool:
	return pressed.get(b, false)


func just_released(b: String) -> bool:
	return released.get(b, false)


func clear() -> void:
	move = Vector2.ZERO
	look = Vector2.ZERO
	for b in held:
		held[b] = false


func to_dict() -> Dictionary:
	return {"m": move, "l": look, "h": held.duplicate()}


func from_dict(d: Dictionary) -> void:
	move = d.get("m", Vector2.ZERO)
	look = d.get("l", Vector2.ZERO)
	held = d.get("h", {})
