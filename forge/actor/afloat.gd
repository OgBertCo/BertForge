class_name Afloat
extends RefCounted
## Where nothing falls (BERT-FORGE §4.17): a ForgePlayer in a suit with small jets. They can turn any way up, drift on when they
## let go until they push the other way, and use their own weapons and abilities as ever. It begins and ends by itself, where
## the level says that things have no weight (Space). Which way they look is the way their whole body is turned, so `yaw` and
## `pitch` only say what that would be on the ground.
##
## Manifest or character MOVEMENT: float (m/s, 7.5), float_fast (12), false = they can't steer: no jets

const TOP := 7.5
const FAST := 12.0
const EAGER := 2.6                 # how soon they have the speed they want
const DRIFT := 0.9                 # and how soon they stop when they want nothing, if the jets do that for them ("flight_brake")
const SETTLES := 1.6               # m/s: slower than that, they always do
const ROLL := 2.1                  # rad/s
const LEVEL := 0.5
const KICK := 3.2                  # m/s off a wall they push against

var p: ForgePlayer
var on := false
var top := TOP
var fast := FAST
var jets := true
var _rolls := 0.0
var _pitch := 0.0
var _puff := 0.0
var _hiss: AudioStreamPlayer
var levels := false


func _init(player: ForgePlayer) -> void:
	p = player


## How much faster than usual they are where the ways are long (Space's "suit"): steady, and in a hurry.
static func pace() -> Vector2:
	return Space.here.suit if Space.here else Vector2.ONE


func wanted() -> bool:
	return Space.here != null and p.ride.on == null and not p.dead and Space.adrift(p.global_position + p.global_basis.y * 0.9)


## Takes over the frame's movement while it returns true.
func tick(_delta: float, real: float) -> bool:
	if not wanted():
		if on:
			stop()
		return false
	if not on:
		_begin()
	_turn(real)
	_go(real)
	return true


func _begin() -> void:
	on = true
	p.loose = true
	p.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	p.sliding = false
	p.rolling = false
	p.momentum = false
	p.crouch_amt = 0.0
	var was := p.global_basis.orthonormalized()
	if was.y.y > 0.999:                        # off the ground: their body goes the way they were looking
		_turn_to(was * Basis(Vector3.RIGHT, p.pitch))
	p.head.rotation.x = 0.0
	_rolls = 0.0
	_tell_angles()


## There's weight again, or a seat: on their feet, looking where they looked.
func stop() -> void:
	on = false
	p.loose = false
	p.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	if _hiss:
		_hiss.stop()
	if p.ride.on:
		return
	upright()


func upright() -> void:
	var b := p.global_basis.orthonormalized()
	var f := -b.z
	p.pitch = clampf(asin(clampf(f.y, -1.0, 1.0)), -1.4, 1.4)
	p.yaw = atan2(-f.x, -f.z) if absf(f.y) < 0.98 else atan2(-b.y.x * -signf(f.y), -b.y.z * -signf(f.y))
	var level := Basis(Vector3.UP, p.yaw) * Basis(Vector3.RIGHT, p.pitch)
	p.cam_roll = clampf((level.inverse() * b).get_euler().z, -1.5, 1.5)
	var mid := p.global_position + b.y * 0.9
	p.global_basis = Basis(Vector3.UP, p.yaw)
	p.global_position = mid - Vector3.UP * 0.9
	p.head.rotation.x = p.pitch
	p._air_t = 0.0


## Round their head, so that what they see only turns.
func _turn_to(b: Basis) -> void:
	var eye := p.head.global_position
	p.global_basis = b.orthonormalized()
	p.global_position = eye - p.global_basis * p.head.position


func _turn(real: float) -> void:
	var i := p.input
	var kicked := p.pitch - _pitch                       # a gun's recoil goes into the whole of them
	var b := p.global_basis.orthonormalized()
	var roll := 0.0
	if jets:
		roll = float(i.is_held("roll_right") and p.focus == null) - float(i.is_held("roll_left"))
	_rolls = lerpf(_rolls, -roll * ROLL, 1.0 - exp(-8.0 * real))
	var r := _rolls * real
	if i.just_pressed("frame_level"):
		levels = true
	if roll != 0.0:
		levels = false
	else:
		if levels and absf(b.z.y) > 0.78:
			b = Space.to_horizon(b, 2.6 * real)
		r += _level(b, real)
	_turn_to(b * Basis(Vector3.UP, -i.look.x) * Basis(Vector3.RIGHT, -i.look.y + (kicked if absf(kicked) < 0.3 else 0.0)) * Basis(Vector3.BACK, r))
	p.head.rotation.x = 0.0
	_tell_angles()


func _tell_angles() -> void:
	var f := -p.global_basis.z.normalized()
	p.pitch = asin(clampf(f.y, -1.0, 1.0))
	if absf(f.y) < 0.99:
		p.yaw = atan2(-f.x, -f.z)
	_pitch = p.pitch


func _level(b: Basis, real: float) -> float:
	var f := -b.z
	if absf(f.y) > 0.86:
		return 0.0
	var up := (Vector3.UP - f * f.y).normalized()
	var off := atan2(b.x.dot(up), b.y.dot(up))
	if levels:
		if absf(off) < 0.02 and absf(f.y) < 0.8:
			levels = false
		return clampf(-off * 6.0, -2.6, 2.6) * real
	if Game.settings.get("frame_level", true) != true or absf(off) > 1.25 or p.velocity.length() < 1.5:
		return 0.0
	return clampf(-off * 1.2, -LEVEL, LEVEL) * real


func _go(real: float) -> void:
	var i := p.input
	var m := i.move.limit_length(1.0)
	var up := float(i.is_held("jump")) - float(i.is_held("crouch"))
	var way := (p.global_basis * Vector3(m.x, up, m.y)).limit_length(1.0)
	if not jets:
		way = Vector3.ZERO
	var quick := p.sprint_on() and not p.aiming
	var v := p.velocity
	if way != Vector3.ZERO:
		if i.just_pressed("jump") and _wall():             # off it with both feet
			v += p.get_slide_collision(0).get_normal() * KICK
		v += (way * (fast * pace().y if quick else top * pace().x) - v) * (1.0 - exp(-EAGER * real))
	elif jets and (v.length() < SETTLES or not p.is_local or Game.settings.get("flight_brake", false) == true):
		v *= exp(-DRIFT * real)
	if Space.here:
		v += Space.here.back_in(p.global_position) * real
	p.velocity = v
	p.move_and_slide()
	_hear(way.length(), quick, real)


func _wall() -> bool:
	return p.get_slide_collision_count() > 0


func _hear(hard: float, quick: bool, real: float) -> void:
	_puff -= real
	if hard > 0.1 and _puff <= 0.0 and p.body_model and (p.camera_mode == "tp" or not p.is_local):
		_puff = 0.06
		var b := p.global_basis
		var out := -p.velocity.normalized() if p.velocity.length() > 0.5 else -b.y
		Fx.burst(p, p.global_position + b.y * 1.15 + b.z * 0.3, out, Color(0.75, 0.88, 1.0, 0.7), 2, 4.0, 0.07, 1.5, 0.0, 0.25)
	if not p.is_local:
		return
	if _hiss == null:
		_hiss = AudioStreamPlayer.new()
		_hiss.bus = "World"
		_hiss.volume_db = -60.0
		p.add_child(_hiss)
	if _hiss.stream == null:
		_hiss.stream = Sfx.loop("suit_jets")
		if _hiss.stream == null:
			return
	if not _hiss.playing:
		_hiss.play()
	_hiss.volume_db = lerpf(_hiss.volume_db, (-16.0 if quick else -21.0) if hard > 0.1 else -60.0, 1.0 - exp(-(12.0 if hard > 0.1 else 4.0) * real))
