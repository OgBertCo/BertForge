class_name ZipGlide
extends RefCounted
## A ForgePlayer on a zipline (BERT-FORGE §4.12). One hand holds on, the other can shoot, and aiming slows time as in a
## slide. Jump leaps off with all the speed there is, crouch lets go. Whoever's in the way gets both feet.

const PULL := 11.0               # m/s² up to speed
const BRAKE := 14.0              # and before the end
const TAKE := 0.22               # s until they hang where they should
const KICK := 1.15               # reach of the feet
const THROWN := 4.5              # a blow that changes their speed by this much makes them let go

var p: ForgePlayer
var on: Zipline
var s := 0.0                     # metres along it
var v := 0.0
var way := 1
var _t := 0.0
var _from := Vector3.ZERO
var _said := Vector3.ZERO        # the velocity they had after the last tick
var _whirr := 0.0
var _hit: Array = []
var _grip: Node3D
var _stuck := 0.0


func _init(player: ForgePlayer) -> void:
	p = player


## One they could take hold of now, null if there's none.
func offer() -> Zipline:
	if on or p.level == null:
		return null
	var best: Zipline = null
	var near := INF
	for z in p.level.ziplines:
		if not is_instance_valid(z) or not z.in_reach(p.global_position):
			continue
		if z._on and z.way_for(p.global_position, p._facing()) == 0:
			continue
		var d := z.point(z.nearest(p.global_position)).distance_to(p.global_position + Vector3.UP * Zipline.HANG)
		if d < near:
			near = d
			best = z
	return best


func grab(z: Zipline) -> bool:
	way = z.way_for(p.global_position, p._facing())
	if way == 0 or p.dead or p.hands_busy() and p.climb.on == null:
		return false
	var had := p.velocity.dot(z.dir) * way
	p.stand_still()
	on = z
	s = z.nearest(p.global_position)
	v = clampf(had, 2.5, z.speed)
	_t = 0.0
	_from = p.global_position
	_said = Vector3.ZERO
	_whirr = 0.0
	_stuck = 0.0
	_hit = []
	p.kicks = 0
	p.kick_bonus = 0
	_grip = Zipline.handle(z, Vector3.ZERO, z.dir * way, Elevator._lamp(z.color, 2.2))
	_grip.visible = false
	Sfx.play_at("rung", p.global_position, 3.0)
	return true


func let_go(push := Vector3.ZERO, flying := false) -> void:
	if on == null:
		return
	on = null
	if is_instance_valid(_grip):
		_grip.queue_free()
	for e: Variant in _hit:
		if is_instance_valid(e) and e is PhysicsBody3D:
			p.remove_collision_exception_with(e)
	_hit = []
	p.velocity = push
	p.momentum = flying
	p._was_floor = false
	p._left_y = p.global_position.y
	p._carried = Vector3.ZERO


## Takes over the frame's movement while it returns true.
func tick(delta: float, _real: float) -> bool:
	if on == null:
		return false
	if not is_instance_valid(on):
		let_go()
		return false
	if p.velocity.distance_to(_said) > THROWN:
		let_go(p.velocity, true)
		return false
	var line := on.dir * way
	if p.input.just_pressed("jump"):
		let_go(line * v + Vector3.UP * (p.jump_velocity * 0.85), true)
		Sfx.play_at("jump", p.global_position, -4.0)
		return false
	if p.input.just_pressed("crouch"):
		let_go(line * v * 0.6)
		return false
	var left := on.length - s if way > 0 else s
	var most := on.speed * (1.0 + maxf(-line.y, 0.0) * 1.2)
	most = minf(most, sqrt(2.0 * BRAKE * left + 16.0))
	v = move_toward(v, most, (PULL if v < most else 40.0) * delta)
	s = clampf(s + v * delta * way, 0.0, on.length)
	_t += delta
	var goal := on.point(s) + Vector3.DOWN * Zipline.HANG
	var k := smoothstep(0.0, 1.0, _t / TAKE)
	if k < 1.0:
		_from += line * v * delta
		goal = _from.lerp(goal, k)
	_kick(line)
	var hit := p.move_and_collide(goal - p.global_position)
	if hit and p.global_position.distance_to(goal) > 0.12:
		_stuck += delta
		if _stuck > 0.12:                      # something solid is in the way
			let_go(-line * 2.0)
			return false
	else:
		_stuck = 0.0
	p.velocity = line * v
	_said = p.velocity
	_grip.visible = true
	_grip.position = on._along(s)
	_whirr -= delta
	if _whirr <= 0.0:
		_whirr = 0.16
		Sfx.play_at("zip", p.global_position + Vector3.UP * 2.0, lerpf(-14.0, -5.0, clampf(v / 16.0, 0.0, 1.0)), 40.0)
	if left - v * delta < 0.06:
		let_go(line * minf(v, 4.0))
		Sfx.play_at("rung", p.global_position, 1.0)
		return false
	return true


## Feet first into whoever hangs about on the way. They're thrown, and it hardly slows anybody down.
func _kick(line: Vector3) -> void:
	if not p.can_kick or v < 5.0 or _hit.size() > 12:
		return
	for e: Node3D in p._kick_targets():
		var to := e.global_position - p.global_position
		if _hit.has(e) or absf(to.y) > 1.9 or Vector2(to.x, to.z).length() > KICK or to.dot(line) < -0.3:
			continue
		_hit.append(e)
		if e.get("armored") == true:
			continue                             # like running into a wall
		if e is PhysicsBody3D:
			p.add_collision_exception_with(e)
		var r := Combat.apply(e, {"amount": float(p.profile.get("kick", 16.0)) * 1.5, "point": e.global_position + Vector3.UP,
			"dir": line, "source": p, "kind": "kick", "launch": line * 14.0 + Vector3.UP * 4.0})
		p._on_hit_result(e, r)
		Game.hitstop(0.05, p)
		Game.shake(0.35, p)
		Sfx.play_at("kick", p.global_position, 4.0)
