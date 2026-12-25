class_name ExplorePlayer
extends CharacterBody3D
## The slower hub / exploration controller from the third-person add-on (BERT-FORGE §12.5):
## walk 2.8 m/s, run 6.2 m/s, step-up 0.36 m, E-to-interact on the nearest interactable,
## seated and scripted-walk states for cutscenes (await walk_to(...)).

signal interact_pressed
signal arrived

const WALK := 2.8
const RUN := 6.2
const STEP_UP := 0.36
const GRAVITY := 20.0
const WALK_TIMEOUT := 8.0

var char_id := ""
var profile := {}
var yaw := 0.0
var pitch := -0.2
var look_mult := 1.0
var body_model: VoxelCharacter
var tp_cam: TPCamera
var brain: LocalBrain
var input := ActorInput.new()
var focus: Node
var focus_prompt := ""
var team := Combat.TEAM_PLAYER
var hp := 100.0
var max_hp := 100.0
var scripted := false
var seated := false
var _walk_target := Vector3.ZERO
var _walk_speed := WALK
var _walking := false
var _walk_t := 0.0
var _face_yaw := 0.0


func setup(id: String) -> void:
	char_id = id
	profile = Registry.character(id)


func _ready() -> void:
	add_to_group("player")
	collision_layer = Layers.PLAYER
	collision_mask = Layers.MOVE_MASK
	floor_snap_length = STEP_UP + 0.1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.875
	add_child(cs)
	var root := Node3D.new()
	root.name = "BodyRoot"
	add_child(root)
	body_model = BodyUtil.make_body("characters", profile.get("body", char_id), profile.get("rig", ""))
	if body_model:
		root.add_child(body_model)
	else:
		root.add_child(BodyUtil.placeholder(Color(profile.get("color", "#3de0ff"))))
	brain = LocalBrain.new()
	brain.body = self
	add_child(brain)
	tp_cam = TPCamera.new()
	tp_cam.target = self
	tp_cam.boom = 4.2
	tp_cam.shoulder = 0.45
	add_child(tp_cam)
	tp_cam.call_deferred("set_active", true)
	yaw = rotation.y
	_face_yaw = yaw
	rotation.y = 0.0


func _physics_process(delta: float) -> void:
	var real := Game.real_delta(delta)
	brain.think(input, real)
	yaw -= input.look.x
	pitch = clampf(pitch - input.look.y, -1.2, 0.6)
	var dir := Vector3.ZERO
	var speed := WALK
	if _walking:
		var to := _walk_target - global_position
		to.y = 0
		_walk_t += real
		if to.length() < 0.25 or _walk_t > WALK_TIMEOUT:     # never waits forever on a blocked walk
			_walking = false
			arrived.emit()
		else:
			dir = to.normalized()
			speed = _walk_speed
	elif not scripted and not seated:
		var m := input.move
		dir = Basis(Vector3.UP, yaw) * Vector3(m.x, 0, m.y)
		if dir.length() > 1.0:
			dir = dir.normalized()
		speed = RUN if input.is_held("sprint") else WALK
	velocity.x = move_toward(velocity.x, dir.x * speed, 30.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, 30.0 * delta)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif input.just_pressed("jump") and not scripted and not seated:
		velocity.y = 5.0
	var pre := velocity
	move_and_slide()
	_step_up(pre, delta)
	var hv := Vector2(velocity.x, velocity.z)
	if hv.length() > 0.3:
		_face_yaw = lerp_angle(_face_yaw, atan2(-velocity.x, -velocity.z), minf(real * 10.0, 1.0))
	var root: Node3D = get_node("BodyRoot")
	root.rotation.y = _face_yaw + PI
	if body_model:
		body_model.move_speed = hv.length()
		body_model.airborne = not is_on_floor()
		body_model.sitting = seated
	if not scripted:
		_update_interact()


## Steps up onto curbs and stairs no taller than STEP_UP.
func _step_up(pre: Vector3, delta: float) -> void:
	if not is_on_floor() or not is_on_wall():
		return
	var hv := Vector3(pre.x, 0, pre.z)
	if hv.length() < 0.5:
		return
	var motion := hv.normalized() * 0.3
	var up := Transform3D(global_basis, global_position + Vector3.UP * STEP_UP)
	if test_move(global_transform, Vector3.UP * STEP_UP):
		return
	if test_move(up, motion):
		return
	global_position += Vector3.UP * STEP_UP + motion
	apply_floor_snap()


func _update_interact() -> void:
	var best: Node = null
	var bs := -INF
	var fwd := -Basis(Vector3.UP, _face_yaw).z
	var cam_fwd := -Basis(Vector3.UP, yaw).z
	for n in get_tree().get_nodes_in_group("interactable"):
		var n3 := n as Node3D
		if n3 == null or not n3.is_visible_in_tree():
			continue
		var to := n3.global_position - global_position
		to.y = 0
		var d := to.length()
		if d > 2.4:
			continue
		var s := maxf(fwd.dot(to.normalized()), cam_fwd.dot(to.normalized())) * 2.0 - d
		if s > bs and n.has_method("interact_prompt") and n.interact_prompt(self) != "":
			bs = s
			best = n
	focus = best
	focus_prompt = best.interact_prompt(self) if best else ""
	if input.just_pressed("interact") and focus:
		interact_pressed.emit()
		focus.interact(self)


## Scripted walk for cutscenes:  await player.walk_to(pos)
func walk_to(target: Vector3, speed := WALK) -> Signal:
	_walk_target = target
	_walk_speed = speed
	_walking = true
	_walk_t = 0.0
	return arrived


## Which way the body faces (radians, 0 = -z).
func facing() -> float:
	return _face_yaw


func set_facing(y: float) -> void:
	_face_yaw = y
	(get_node("BodyRoot") as Node3D).rotation.y = y + PI


## A cutscene takes over: no input, no camera, no movement of our own until leave_cutscene().
func enter_cutscene() -> void:
	velocity = Vector3.ZERO
	_walking = false
	focus = null
	focus_prompt = ""
	tp_cam.set_active(false)
	set_physics_process(false)
	if body_model:
		body_model.move_speed = 0.0


## Back to the player, camera behind wherever the scene left them.
func leave_cutscene() -> void:
	set_physics_process(true)
	yaw = _face_yaw
	pitch = -0.2
	input.clear()
	tp_cam.set_active(true)


func sit(on: bool) -> void:
	seated = on


func heal(amount: float, _over := false) -> bool:
	hp = minf(hp + amount, max_hp)
	return true


func is_alive() -> bool:
	return true


func aim_point() -> Vector3:
	return global_position + Vector3.UP * 1.2
