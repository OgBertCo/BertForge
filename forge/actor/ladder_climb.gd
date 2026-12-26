class_name LadderClimb
extends RefCounted
## A ForgePlayer on a ladder (BERT-FORGE §4.11). Walking into one, or falling past it and holding on, grabs it;
## so does walking off the floor it leads to. Forward climbs and back goes down (looking at your feet turns it
## round), crouch slides, sideways steps off at a floor on the way, jump lets go. The top is stepped over by itself.

const REACH := 0.5               # how far in front of the rungs they still catch you
const TURN := 0.35               # s to turn to it when you come from above

var p: ForgePlayer
var on: Ladder
var speed := 3.6                 # m/s
var _rest := 0.0                 # s before it can be grabbed again
var _keep_down := false          # still holding the key they walked off the edge with
var _turn := 0.0
var _rung := 0.0
var _off := 0.0                  # metres to the side


func _init(player: ForgePlayer) -> void:
	p = player


## Takes over the frame's movement while it returns true.
func tick(delta: float, real: float) -> bool:
	_rest = maxf(_rest - real, 0.0)
	if on == null:
		on = _reach()
		if on == null:
			return false
		_grab()
	if p.velocity.length() > 5.0:            # something hit them hard
		let_go(p.velocity)
		return false
	return _climb(delta * p.reflex_move_boost(), real)


func _reach() -> Ladder:
	if p.level == null or p.level.ladders.is_empty() or _rest > 0.0:
		return null
	var wish := p._wish_dir()
	for l in p.level.ladders:
		var at := l.local(p.global_position)
		if absf(at.x) > 0.6 or at.y < -0.3 or at.y > l.top - l.foot.y + 0.2 or at.z > 0.75 or at.z < -1.1:
			continue
		if l.ride and is_instance_valid(l.ride.body) and l.ride.body.global_position.distance_to(p.global_position) < 1.2:
			continue
		if at.y > l.top - l.foot.y - 0.75:
			# off the floor above, backwards or forwards: over the edge and on the way down
			if not p.is_on_floor() and p.velocity.y <= 0.5 and wish.dot(l.dir) < 0.3:
				_keep_down = p.input.move.length() > 0.1
				_turn = TURN
				return l
		elif at.z > -REACH and wish.dot(l.dir) > 0.5:
			_keep_down = false
			_turn = 0.0
			return l
	return null


func _grab() -> void:
	p.sliding = false
	p.rolling = false
	p.momentum = false
	p.charging = false
	p.sprinting = false
	p.aiming = false
	p.kicks = 0
	p.velocity = Vector3.ZERO
	_off = clampf(on.local(p.global_position).x, -0.25, 0.25)
	_rung = 0.0
	Sfx.play_at("rung", p.global_position, 2.0)


func let_go(push := Vector3.ZERO) -> void:
	on = null
	_rest = 0.4
	p.velocity = push
	p._was_floor = false


func _climb(delta: float, real: float) -> bool:
	var m := p.input.move
	if p.input.just_pressed("jump"):
		var away := -p.global_basis.z
		away.y = 0.0
		if away.normalized().dot(on.dir) < 0.2:          # looking away from it: a real leap
			let_go(away.normalized() * p.walk * 0.8 + Vector3.UP * p.jump_velocity * 0.85)
			p.momentum = true
		else:
			let_go(-on.dir * 2.5)
		Sfx.play_at("jump", p.global_position, -6.0)
		return false
	var up := -m.y
	if _keep_down:
		if m.length() < 0.1:
			_keep_down = false
		up = -1.0 if _keep_down else 0.0
	elif p.pitch < -1.0:
		up = -up
	var v := up * speed * (1.3 if p.sprint_on() else 1.0)
	if p.input.is_held("crouch"):
		v = -9.0
	var was := p.global_position.y
	var y := was + v * delta
	# to the side: off at a floor beside it, or just off
	var aside := (p.global_basis.x * m.x).dot(on.side()) if not _keep_down else 0.0
	if absf(aside) > 0.5:
		var to := _beside(signf(aside), y)
		if to != Vector3.INF:
			return _step(to)
		_off += signf(aside) * 1.6 * delta
		if absf(_off) > 0.5:
			let_go(on.side() * signf(aside) * 2.0)
			return false
	else:
		_off = move_toward(_off, 0.0, delta)
	if y >= on.top - 0.02 and v > 0.0:
		return _step(_landing())
	if y <= on.foot.y + 0.03 and v < 0.0:
		p.global_position.y = on.foot.y + 0.03
		let_go()
		return false
	y = minf(y, on.top - 0.02)
	var goal := on.point(y) + on.side() * _off
	var flat := Vector3(p.global_position.x, y, p.global_position.z)
	p.global_position = flat.move_toward(goal, 5.0 * delta)
	p.velocity = Vector3.ZERO
	if _turn > 0.0:
		_turn -= real
		p.yaw = lerp_angle(p.yaw, atan2(-on.dir.x, -on.dir.z), minf(real * 12.0, 1.0))
		p.rotation.y = p.yaw
	_rung += absf(y - was)
	if _rung > (0.6 if v > -8.0 else 2.0):
		_rung = 0.0
		Sfx.play_at("rung" if v > -8.0 else "slide", p.global_position, -3.0)
	return true


## The floor on that side, if they're level with one.
func _beside(way: float, y: float) -> Vector3:
	for e in on.exits:
		var at := LevelData.cell_center(e.x, e.y, e.z)
		var out := (at - on.point(at.y))
		out.y = 0.0
		if absf(at.y - y) < 0.7 and out.normalized().dot(on.side() * way) > 0.8:
			return at - out.normalized() * 0.9
	return Vector3.INF


func _landing() -> Vector3:
	if on.exits.is_empty():
		return on.point(on.top)
	var e := on.exits[0]
	var at := LevelData.cell_center(e.x, e.y, e.z)
	var out := at - on.point(at.y)
	out.y = 0.0
	return at - out.normalized() * 0.9


## Off it, onto the floor there.
func _step(to: Vector3) -> bool:
	var at := p.global_position
	on = null
	_rest = 0.4
	p._start_scripted(at, Vector3(at.x, to.y + 0.06, at.z), to + Vector3.UP * 0.05, 0.4)
	p.mantling = true
	return true


## For the body: how far up it is, and which way the rungs are.
func pose(model: VoxelCharacter) -> void:
	model.stance = "climb"
	model.climb_step = p.global_position.y - on.foot.y
	model.rotation.y = PI + wrapf(atan2(-on.dir.x, -on.dir.z) - p.rotation.y, -PI, PI)
