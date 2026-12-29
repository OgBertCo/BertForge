class_name SkyDive
extends RefCounted
## A ForgePlayer on their way down from high up (BERT-FORGE §4.13): they hang under something that flies until they let go
## (jump), fall and steer, and come down under a canopy. It opens with another jump, or by itself when the ground is near.
## No hand is free for anything else until they stand.

enum {NONE, ABOARD, FALLING, GLIDING}

const FALL := 26.0               # m/s down
const STEER := 18.0              # and across, meanwhile
const GLIDE := 5.5               # under the canopy
const DRIFT := 12.0
const SINK := 11.0               # with crouch held: down in a hurry
const OPEN_AT := 30.0            # metres above whatever is below them: it opens by itself
const HANG := 2.7                # metres under what carries them

var p: ForgePlayer
var how: int = NONE
var ride: Node3D                 # what they hang from
var place := Vector3.ZERO        # where under it
var _canopy: Node3D
var _whirr := 0.0


func _init(player: ForgePlayer) -> void:
	p = player


## Takes hold of something that flies.
func board(what: Node3D, at := Vector3.ZERO) -> void:
	p.stand_still()
	ride = what
	place = at
	_be(ABOARD)
	p.shape.disabled = true
	p.global_position = _hold()


## Lets go of it, or starts to fall from where they are.
func fall() -> void:
	var with: Vector3 = ride.get("velocity") if is_instance_valid(ride) and ride.get("velocity") is Vector3 else Vector3.ZERO
	p.shape.disabled = false
	ride = null
	_be(FALLING)
	p.velocity = with * 0.7
	Sfx.play_at("slide", p.global_position, 2.0)


func open() -> void:
	if how == FALLING:
		_be(GLIDING)
		Sfx.play_at("swing", p.global_position, 6.0)


## On the ground, in the water, or put somewhere else.
func stop() -> void:
	if how == NONE:
		return
	if how == ABOARD:
		p.shape.disabled = false
	ride = null
	_be(NONE)


## On another machine's copy: what it's told.
func show(what: int) -> void:
	if what != how:
		_be(clampi(what, NONE, GLIDING))


func _be(what: int) -> void:
	how = what
	if is_instance_valid(_canopy):
		_canopy.queue_free()
	_canopy = canopy(p, Color(p.profile.get("color", "#3de0ff"))) if how == GLIDING else null


func _hold() -> Vector3:
	return ride.global_transform * place + Vector3.DOWN * HANG


## Takes over the frame's movement while it returns true.
func tick(delta: float, real: float) -> bool:
	if how == NONE:
		return false
	if how == ABOARD:
		if is_instance_valid(ride) and (ride.get("closed") == true or not p.input.just_pressed("jump")):
			p.global_position = _hold()
			p.velocity = Vector3.ZERO
			return true
		fall()
	elif how == FALLING and (p.input.just_pressed("jump") or height() < OPEN_AT):
		open()
	var under := how == GLIDING
	var way := p._wish_dir() * (DRIFT if under else STEER)
	var flat := Vector2(p.velocity.x, p.velocity.z).move_toward(Vector2(way.x, way.z), 26.0 * delta)
	var down := FALL if not under else SINK if p.input.is_held("crouch") else GLIDE
	p.velocity = Vector3(flat.x, move_toward(p.velocity.y, -down, (70.0 if under else 22.0) * delta), flat.y)
	p.move_and_slide()
	_whirr -= real
	if _whirr <= 0.0:
		_whirr = 0.34
		if p.is_local:
			Sfx.play("slide", -16.0 if under else -9.0, 0.1)
	if p.is_on_floor() or p.wading.depth > 0.4:
		_land()
	return how != NONE


func _land() -> void:
	stop()
	p.velocity = Vector3(p.velocity.x * 0.4, -1.0, p.velocity.z * 0.4)
	p._was_floor = true               # the canopy took the fall
	p._left_y = p.global_position.y
	p._air_t = 0.0
	p._carried = Vector3.ZERO
	Sfx.play_at("land", p.global_position, 3.0)


## Metres down to whatever is below.
func height() -> float:
	var hit := Combat.ray(p.get_world_3d().direct_space_state, p.global_position, p.global_position + Vector3.DOWN * 300.0, [p], Layers.WORLD)
	return p.global_position.y - (hit.position as Vector3).y if not hit.is_empty() else INF


## A wing of cloth in five pieces, with cords down to the hands.
static func canopy(on: Node3D, c: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Canopy"
	on.add_child(root)
	var cloth := [Elevator._metal(c), Elevator._metal(c.lerp(Color.WHITE, 0.75))]
	var cord := Elevator._metal(Color("#2a2d36"))
	for i in 5:
		var a := (i - 2) * 0.36
		var at := Vector3(sin(a) * 2.6, 2.2 + cos(a) * 2.2, 0.0)
		var piece := Elevator._box(root, Vector3(1.0, 0.09, 1.7), at, cloth[i % 2])
		piece.rotation.z = -a
		var lip := Elevator._box(root, Vector3(1.0, 0.22, 0.12), at + Vector3(0, -0.07, -0.82), cloth[(i + 1) % 2])
		lip.rotation.z = -a
		if i % 4 == 0:
			for z: float in [-0.7, 0.7]:
				_cord(root, at + Vector3(0, 0, z), Vector3(signf(a) * 0.28, 1.95, -0.12), cord)
	return root


static func _cord(on: Node3D, a: Vector3, b: Vector3, mat: Material) -> void:
	var m := Elevator._box(on, Vector3(0.025, 0.025, a.distance_to(b)), (a + b) * 0.5, mat)
	m.basis = Basis.looking_at((b - a).normalized(), Vector3.FORWARD)
