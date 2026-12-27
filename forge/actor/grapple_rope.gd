class_name GrappleRope
extends Node3D
## The rope of a grapple hook, from the left hand to what it holds (Grapple). It only shows; it moves nobody.

const FLIES := Grapple.FLIES
const THICK := 0.035

var who: ForgePlayer
var _end := Vector3.ZERO
var _after: Node3D               # somebody it has hold of
var _far := 0.0                  # metres of it that are out
var _state := ""                 # "" | out | back
var _t := 0.0
var _line: MeshInstance3D
var _hook: Node3D


func _ready() -> void:
	top_level = true
	process_priority = 10
	global_transform = Transform3D()
	_line = Elevator._box(self, Vector3.ONE, Vector3.ZERO, Elevator._metal(Color("#1d1f26")))
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hook = Node3D.new()
	add_child(_hook)
	var steel := Elevator._metal(Color("#c8ccd6"))
	Elevator._box(_hook, Vector3(0.07, 0.07, 0.24), Vector3(0, 0, 0.1), steel)
	for s: float in [-1.0, 1.0]:
		var claw := Elevator._box(_hook, Vector3(0.05, 0.05, 0.18), Vector3(s * 0.08, 0, 0.0), steel)
		claw.rotation.y = s * 0.7
	visible = _state != ""


func out(to: Vector3) -> void:
	_end = to
	_after = null
	_far = 0.0
	_state = "out"
	visible = true


## There and straight back, with somebody on it.
func flick(whom: Node3D) -> void:
	out(whom.global_position + Vector3.UP * 1.1)
	_after = whom
	_t = 0.45


func away() -> void:
	if _state == "out":
		_state = "back"
		_far = minf(_far, _hand().distance_to(_end))


func _process(delta: float) -> void:
	if _state == "":
		return
	if not is_instance_valid(who):
		queue_free()
		return
	if _after:
		_t -= delta
		if is_instance_valid(_after):
			_end = _after.global_position + Vector3.UP * 1.1
		if _t <= 0.0:
			_after = null
			away()
	var hand := _hand()
	var long := hand.distance_to(_end)
	_far = minf(_far + FLIES * delta, long) if _state == "out" else _far - FLIES * 1.3 * delta
	if _far <= 0.1 and _state == "back":
		_state = ""
		visible = false
		return
	var way := hand.direction_to(_end)
	if way == Vector3.ZERO or _far < 0.05:
		return
	var tip := hand + way * _far
	var b := Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT)
	_line.global_transform = Transform3D(b * Basis.from_scale(Vector3(THICK, THICK, _far)), (hand + tip) * 0.5)
	_hook.global_transform = Transform3D(b, tip)


## In first person it comes from under the left edge of the picture, else from the hand of the body.
func _hand() -> Vector3:
	if who.is_local and not who.puppet and who.camera_mode == "fp" and who.cam:
		var c := who.cam.global_transform
		return c.origin + c.basis * Vector3(-0.34, -0.3, -0.45)
	if who.body_model and who.body_model.parts.has("forearm_l"):
		var arm: Node3D = who.body_model.parts.forearm_l
		return arm.global_position + arm.global_basis.y.normalized() * -0.22
	return who.global_position + Vector3.UP * 1.3
