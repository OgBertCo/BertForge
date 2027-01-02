class_name ActorInput
extends RefCounted
## One tick of intent for an actor body. Filled by a brain: LocalBrain (keyboard / mouse / pad),
## BotBrain (arena AI) or a network brain. The body never reads Input directly, so bots and remote
## players drive exactly the same movement and combat code as the local player.

const BUTTONS := ["jump", "crouch", "sprint", "fire", "aim", "reload", "interact", "command", "pair", "melee",
	"toggle_view", "swap_shoulder", "weapon_next", "weapon_prev",
	"ability_1", "ability_2", "ability_3", "ability_4", "ability_5", "grapple", "throw", "drop",
	"roll_left", "roll_right", "frame_switch", "frame_out", "frame_cold", "frame_level"]

var move := Vector2.ZERO          # x right, y back (Input.get_vector convention)
var look := Vector2.ZERO          # radians to turn this tick: x yaw (right +), y pitch (down +)
var held := {}                    # the buttons that are down
var latch_sprint := true          # one press of sprint keeps running; false: only while it's held
var _prev := {}                   # and those that were at the last commit
var _taps := {}                    # button -> the tick it was tapped in
var pressed := {}
var released := {}


func set_held(button: String, down: bool) -> void:
	if down:
		held[button] = true
	else:
		held.erase(button)


## Hands off everything: what a brain begins its tick with.
func let_go() -> void:
	held.clear()
	move = Vector2.ZERO
	look = Vector2.ZERO


## Call after the brain has set `held` for this tick: computes press / release edges.
func commit() -> void:
	pressed.clear()
	released.clear()
	for b in _taps:
		if _taps[b] == Engine.get_physics_frames():
			pressed[b] = true
	_taps.clear()
	if held.is_empty() and _prev.is_empty():
		return
	for b: String in held:
		if held[b] and not _prev.has(b):
			pressed[b] = true
	for b: String in _prev:
		if not held.get(b, false):
			released[b] = true
	_prev.clear()
	for b: String in held:
		if held[b]:
			_prev[b] = true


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
	let_go()


func to_dict() -> Dictionary:
	return {"m": move, "l": look, "h": held.duplicate()}


func from_dict(d: Dictionary) -> void:
	move = d.get("m", Vector2.ZERO)
	look = d.get("l", Vector2.ZERO)
	held = d.get("h", {})
