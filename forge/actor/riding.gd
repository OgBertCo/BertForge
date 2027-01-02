class_name Riding
extends RefCounted
## A ForgePlayer in a vehicle (BERT-FORGE §4.14), at the wheel or beside it. The driver steers with the movement keys, or with
## the stick and the triggers; everybody else has their hands free to shoot. The camera goes behind the vehicle by itself
## unless they look about. Whoever gets out does so at the speed it has.

const SETTLE := 1.1                # seconds without looking about until the camera swings back behind
const HARD := 11.0                 # m/s from which getting out hurts
const SEAT := 0.48                 # metres from somebody's feet to where they sit, as their body counts it
const SOFT := 7.0                  # how soon the camera follows a bump up or down

static var inside := false         # did the player last want to see it from the driver's seat?

var p: ForgePlayer
var on: Vehicle
var seat := 0
var _looked := 0.0
var _view := ""                    # what they looked through before
var _chosen := ""                  # and what we've given them
var _boom := []
var _high := INF                   # how high the camera has them
var _left: Vehicle
var _left_at := -99999
var _in_at := 0


func _init(player: ForgePlayer) -> void:
	p = player


func drives() -> bool:
	return on != null and seat == 0


## Can they use what they have in their hands?
func shoots() -> bool:
	return on != null and on.seat(seat).get("shoots", false) == true


## Nobody can hit them past the bodywork.
func covered() -> bool:
	return on != null and on.seat(seat).get("open", false) != true


## Their own machine has just decided that they get in, or out: what the host says may be older.
func fresh() -> bool:
	return Time.get_ticks_msec() - _in_at < 400


func just_left(v: Vehicle) -> bool:
	return v == _left and Time.get_ticks_msec() - _left_at < 900


## What their own shots go past: it, and whoever else is in it.
func skip() -> Array:
	if on == null:
		return []
	var out: Array = [on.hull]
	for n in on.aboard():
		if n != p:
			out.append(n)
	return out


# ------------------------------------------------------------------ in and out

func take(v: Vehicle, i: int) -> void:
	var moves := on == v
	if on and not moves:
		leave()
	if not moves:
		p.stand_still()
	on = v
	seat = i
	_in_at = Time.get_ticks_msec()
	p.carry.drop()
	p.velocity = Vector3.ZERO
	p.aiming = false
	p.loose = v is Exoframe
	SpaceSuit.wear(p.body_model, false)
	if p.loose:
		p.afloat.on = false
		p.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
		p.head.rotation.x = 0.0
	if p.is_local and not p.puppet and not moves:
		p.yaw = v.heading
		p.pitch = -0.1
		_look_from_outside()
		HUD.toast(Keys.fill(_help()), UiKit.DIM, 6.0)
	carry()


func _help() -> String:
	if on is Exoframe:
		return Lang.t("{key:frame_switch} arms or guns  ·  {key:jump} up  ·  {key:crouch} down  ·  {key:roll_left} {key:roll_right} roll  ·  {key:frame_cold} drift  ·  {key:frame_out} climb out")
	return Lang.t("{key:interact} get out  ·  {key:jump} handbrake  ·  {key:melee} horn  ·  {key:toggle_view} view") if drives() else Lang.t("{key:interact} get out  ·  {key:jump} take the wheel, if nobody has it")


func leave(thrown := false) -> void:
	if on == null:
		return
	var v := on
	var was := seat
	on = null
	_left = v
	_left_at = Time.get_ticks_msec()
	v.let_out(p)
	p.crouch_amt = 0.0
	p._update_crouch(0.0, false)
	p.head.position = Vector3(0, ForgePlayer.HEAD_STAND, 0)
	if p.body_model:
		p.body_model.position = Vector3.ZERO
		p.body_model.rotation = Vector3(0, PI, 0)
		p.body_model.stance = ""
		p.body_model.keep_inside()
		for h: Node3D in p.body_model._held.values():
			h.visible = true
	if p.puppet:
		return
	p.global_position = v.beside(p, was)
	if v is Exoframe:
		p.velocity = v.velocity
		if p.afloat.wanted():
			p.afloat._begin()
			if thrown:
				p.velocity += (p.global_position - v.global_position).normalized() * 7.0
		else:
			p.loose = false
			p.afloat.upright()
		_stepped_out()
		return
	p._stood = Vector3.INF
	p._left_y = p.global_position.y
	p.velocity = v.velocity * 0.8
	if thrown:
		p.velocity += Vector3.UP * 6.0
		p.momentum = true
	elif v.velocity.length() > HARD and not p.dead:
		p.momentum = true
		p.take_damage({"amount": (v.velocity.length() - HARD) * 2.0, "kind": "fall", "point": p.global_position, "dir": Vector3.DOWN})
	_stepped_out()


func _stepped_out() -> void:
	if p.is_local:
		_look_as_before()
	if PlayScene.guest() and PlayScene.here.ref_of(_left) != null:
		PlayScene.here.ask(&"_gets_out", [PlayScene.here.ref_of(_left)])


func _look_from_outside() -> void:
	_view = p.camera_mode
	if p.tp_cam:
		_boom = [p.tp_cam.boom, p.tp_cam.pivot_y, p.tp_cam.shoulder]
		var c: Array = on.row.get("camera", [6.0, 1.9])
		p.tp_cam.boom = float(c[0])
		p.tp_cam.pivot_y = float(c[1])
		p.tp_cam.shoulder = 0.0 if drives() else 0.6
		if p.allowed_views == "toggle":
			p.camera_mode = "fp" if inside else "tp"
	_chosen = p.camera_mode
	p._apply_view()


func _look_as_before() -> void:
	_high = INF
	if p.tp_cam:
		p.tp_cam.rides = Vector3.INF
	if p.tp_cam and _boom.size() == 3:
		p.tp_cam.boom = _boom[0]
		p.tp_cam.pivot_y = _boom[1]
		p.tp_cam.shoulder = _boom[2]
	if p.allowed_views == "toggle" and _view != "":
		p.camera_mode = _view
	_view = ""
	p._apply_view()


# ------------------------------------------------------------------ on the way

## Takes over the frame's movement while it returns true.
func tick(_delta: float, real: float) -> bool:
	if on == null:
		return false
	if not is_instance_valid(on) or on.rider(seat) != p:
		if is_instance_valid(on):
			leave()
		on = null
		return false
	if p.is_local and p.camera_mode != _chosen:              # they've asked for the other view: that's how they like it
		_chosen = p.camera_mode
		inside = _chosen == "fp"
	if on is Exoframe:
		_fly(real)
		return on != null
	if drives():
		_steer(real)
	elif p.input.just_pressed("jump") and on.driver() == null:
		if PlayScene.guest() and PlayScene.here.ref_of(on) != null:
			PlayScene.here.ask(&"_shifts", [PlayScene.here.ref_of(on)])
		else:
			on.put_in(0, p)
	if on == null:                                         # they've had to get out
		return false
	p.yaw += on.turned
	if p.is_local and drives():
		_looked = 0.0 if p.input.look.length() > 0.002 else _looked + real
		if _looked > SETTLE and absf(on.speed) > 3.0:
			var k := 1.0 - exp(-2.6 * real)
			p.yaw = lerp_angle(p.yaw, on.heading, k)
			p.pitch = lerpf(p.pitch, clampf(asin(clampf(-on.basis.z.y, -1.0, 1.0)) * 0.7 - 0.1, -0.6, 0.4), k)
	p.rotation.y = p.yaw
	p.head.rotation.x = p.pitch
	carry()
	_steady(real)
	return true


## The camera goes along with the vehicle, not with the one in the seat: it doesn't lean into the bends, and bumps come out soft.
func _steady(real: float) -> void:
	if p.tp_cam == null:
		return
	if on is Exoframe:
		p.tp_cam.rides = on.global_position
		return
	var at := on.global_position + Vector3.UP * (float(on.seat(seat).at[1]) - SEAT)
	_high = at.y if _high == INF else clampf(lerpf(_high + on.velocity.y * real, at.y, 1.0 - exp(-SOFT * real)), at.y - 0.5, at.y + 0.5)
	p.tp_cam.rides = Vector3(at.x, _high, at.z)


func _steer(real: float) -> void:
	var i := p.input
	var gas := -i.move.y
	if i.is_held("fire"):
		gas = 1.0
	if i.is_held("aim"):
		gas = -1.0
	on.throttle = clampf(gas, -1.0, 1.0)
	on.steering = clampf(signf(i.move.x) * pow(absf(i.move.x), 1.4), -1.0, 1.0)      # a stick is finer round the middle
	on.handbrake = i.is_held("jump")
	if on.throttle != 0.0 or on.steering != 0.0:
		on._wake()
	if i.just_pressed("melee"):
		on.sound_horn()
		if PlayScene.here and PlayScene.here.online:
			PlayScene.here.tell_all(&"_horn", [PlayScene.here.ref_of(on)])
	if on.water() > float(on.row.get("wade", 0.7)) + 0.35:
		_wet += real
		if _wet > 0.8:                              # it's going under
			_wet = 0.0
			leave()
	else:
		_wet = 0.0


var _wet := 0.0


## An Exoframe goes along with the whole of its pilot's hands: the keys push it, the mouse turns it, and its two buttons are its
## two arms, or its guns.
func _fly(real: float) -> void:
	var f := on as Exoframe
	var i := p.input
	var s := float(Game.settings.get("flight_sens", 1.0)) if p.is_local else 1.0
	f.steer(Vector2(i.look.x, -i.look.y) * s)
	var m := i.move.limit_length(1.0)
	f.push = Vector3(m.x, float(i.is_held("jump")) - float(i.is_held("crouch")), m.y)
	f.roll_in = float(i.is_held("roll_right")) - float(i.is_held("roll_left"))
	if i.just_pressed("frame_cold") or f.cold and i.just_pressed("sprint"):          # a sprint that's still held, or latched from before, doesn't start them again
		f.cold = not f.cold
		if p.is_local:
			Sfx.play("frame_cold" if f.cold else "frame_start", -8.0)
	f.boost = p.sprint_on() and f.push != Vector3.ZERO and not f.cold
	if i.just_pressed("frame_level"):
		f.levels = true
	if f.roll_in != 0.0:
		f.levels = false
	var wheel := f.roll_in == 0.0 and (i.just_pressed("weapon_next") or i.just_pressed("weapon_prev"))          # with a controller those are what it rolls with
	if i.just_pressed("frame_switch") or wheel:
		f.switch(not f.armed)
	f._wake()
	var left := i.is_held("fire")
	var right := i.is_held("aim")
	for k in f.arms.size():
		f.arms[k].tick(real, not f.armed and (left if k == 0 else right))
	f.guns.tick(real, f.armed and left, f.armed and right)
	carry()
	_steady(real)
	_angles()


## What the way they're turned would be on the ground, for everything that asks.
func _angles() -> void:
	var fwd := -on.global_basis.z
	p.pitch = asin(clampf(fwd.y, -1.0, 1.0))
	if absf(fwd.y) < 0.99:
		p.yaw = atan2(-fwd.x, -fwd.z)


## Where they are because of where it is.
func carry() -> void:
	var s := on.seat(seat)
	if on is Exoframe:
		var b := on.global_basis.orthonormalized()
		p.global_basis = b
		p.global_position = on.global_transform * (Vehicle.spot(s.at) + Vector3.DOWN * SEAT)
		p.velocity = on.velocity
		p.head.rotation.x = 0.0
		p.head.position = b.inverse() * (on.global_transform * Vehicle.spot(s.eye) - p.global_position)
		return
	var at := on.global_transform * (on.leant(s.at) + Vector3.DOWN * SEAT)
	p.global_position = at
	p.velocity = on.velocity
	var up := on.global_transform * on.leant(s.get("eye", [s.at[0], float(s.at[1]) + 0.7, s.at[2]]))
	p.head.position = Basis(Vector3.UP, p.rotation.y).inverse() * (up - at)


## Seen from the seat of something that lies into its bends, the picture tilts with it: else what's in front of them slides
## away to one side. Less of it for whoever has turned down the bobbing of the camera.
func tilt() -> float:
	if p.camera_mode != "fp" or on is Exoframe or absf(float(on.row.get("lean", 0.0))) < 0.2:
		return 0.0
	return on._lean * lerpf(0.3, 0.7, clampf(float(Game.settings.bob), 0.0, 1.0)) * cos(p.yaw - on.heading)


## How tall they count while they sit.
func tall() -> float:
	return 1.0 if covered() else 1.35


func stance() -> String:
	return "stand" if on == null else str(on.seat(seat).get("pose", "sit"))


## Their body in its seat, facing the way it does, whatever they look at.
func pose(model: VoxelCharacter) -> void:
	var s := on.seat(seat)
	model.stance = stance()
	model.steer = on._turn if drives() else 0.0
	model.airborne = false
	model.move_speed = 0.0
	var ready := shoots() and (model.aiming or model.aim_both)      # what they hold stays out of the driver's view until it's needed
	for h: Node3D in model._held.values():
		h.visible = ready
	var hip := 0.0
	if model._rest.has("leg_r") and model.stance != "stand":
		hip = (model._rest.leg_r as Vector3).y * model.scale.y
	var place := Transform3D(on.art.transform.basis.orthonormalized() if on.art else Basis(Vector3.UP, PI), on.leant(s.at))
	var there := on.global_transform.orthonormalized() * place
	var kept := model.scale
	model.global_transform = there.translated_local(Vector3.DOWN * hip)
	model.scale = kept
	model.keep_inside(on.room(seat, ready))
	var turn := 0.0
	if shoots() and (p.aiming or p.weapons and p.weapons.recently_fired()):
		turn = clampf(wrapf(p.yaw - on.heading, -PI, PI), -1.4, 1.4)
	model.twist = lerp_angle(model.twist, turn, 0.3)
