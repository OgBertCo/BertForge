class_name SpaceFoe
extends Enemy
## What guards something out in space (BERT-FORGE §10.19): a row of the game's `enemies` table with "space". Its place is its
## middle, and it can be any way up. Somebody in an Exoframe is noticed from as far off as their engines are loud, somebody who
## floats in a suit from nearer, and a rock in between hides them both. In the sidecar: "space": {"foes": [{"kind", "at", "up",
## "yaw", "patrol": [[x, y, z], ...], "tag", "wire"}]}, `up` being the way out of the hull for what's mounted on one.
## "on": "a wire" in there: until that's on it hangs there with no power. "hunts": true: once it's awake it knows where everybody is.
## Inside a hull with halls (§10.19) it finds its way from one of them to the next, and doors open for it.
##
## "space": {"acts": "drone" (it flies) | "gun" (it's mounted, and an arm can tear it off) | "mine" (it waits, and then it comes)
##           | "cutter" (it comes close and saws: SpaceCutter) | "keeper" (a big one, with a shell: SpaceKeeper)}
##   model, size (m a voxel), mount (model of what it stands on), muzzle [x, y, z]
##   speed, near, far (m it keeps away)         drone            turn (rad/s)
##   range (m: a mine wakes)   chase (s it comes for)   blast, radius       mine
##   burst, gap, rest, aims (s of warning before it shoots)   shot {speed, size, color, life, ...}: a Projectile
##   tells (m: how far off the others hear of it)   torn (the prop that's left of it in the claw)   tear (s it takes)
##   plate {model, size, at [x, y, z], hp, cone}      what covers its front: only rockets do much to that, and an arm pulls it off.
##                                                    `cone` is the cosine of how far to the side it still covers it. Without it,
##                                                    it's the thing itself that's torn apart

const SUIT := 0.24                 # how far off somebody in a suit is noticed, of what a pod with its engines on is
const SUIT_FAST := 0.4
const WALKS := 0.7
const FORGET := 9.0                # seconds without seeing anybody until it goes looking
const SEARCH := 7.0
const PACE := 0.6                  # seconds between two of them starting on the same one: a crowd takes turns. Longer on Easy

static var _went := {}             # whom -> the physics frame the last of them started in
var how := {}
var acts := "drone"
var aim := Vector3.FORWARD         # where it's pointing, in the world
var told := false                  # it has only heard of somebody: that isn't passed on
var _up := Vector3.UP
var _turret: Node3D
var _at := Vector3.ZERO            # where it's flying to
var _at_t := 0.0
var _feel_t := 0.0
var _push := Vector3.ZERO
var _windup := 0.0
var _left := 0
var _shot_t := 0.0
var _fuse := 0.0                   # mine: seconds it still comes after somebody
var _beep := 0.0
var _seen_t := 99.0
var _want := Vector3.FORWARD
var _side := 1
var dormant := false               # no power: it hangs there
var _plate: Node3D
var _plate_hp := 0.0
var _way := PackedVector3Array()   # from hall to hall, to where it wants to be
var _way_to := Vector3.INF
var _way_t := 0.0


## The one that does what the row says.
static func of(r: Dictionary) -> SpaceFoe:
	match str((r.get("space", {}) as Dictionary).get("acts", "")):
		"cutter":
			return SpaceCutter.new()
		"keeper":
			return SpaceKeeper.new()
	return SpaceFoe.new()


func _ready() -> void:
	how = def.get("space", {})
	acts = str(how.get("acts", "drone"))
	if opts.has("up"):
		_up = Space.vec(opts.up).normalized()
	super()
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_mask = Layers.WORLD | Layers.ACTOR | Layers.BARRIER | Layers.PLAYER | Layers.VEHICLE
	add_to_group("space_foe")
	aim = -global_basis.z
	if acts == "gun":
		global_basis = _stand_on(_up, float(opts.get("yaw", 0.0)))
		aim = -global_basis.z
	if acts == "drone" or acts == "cutter":
		aim = Basis(Vector3.UP, deg_to_rad(float(opts.get("yaw", 0.0)))) * Vector3.FORWARD
	_want = aim
	_at = post
	if opts.has("on") and level:
		dormant = not level.wires.test(opts.on)
		_shine(not dormant)
		level.wires.link(self, opts.on)


## Its power is there, or gone.
func set_power(yes: bool) -> void:
	if dormant != yes:
		return
	dormant = not yes
	_shine(yes)
	if yes and is_inside_tree() and state != "dead" and not puppet:
		Sfx.play_at("lock_on*0.7", global_position, 0.0, 80.0)
		if opts.get("hunts", false) == true:
			_hunt()


func _shine(yes: bool) -> void:
	for g: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if g != _laser:
			g.set_instance_shader_parameter("glow", 1.0 if yes else 0.05)


## Whoever is nearest, wherever they are.
func _hunt() -> void:
	var best: Node3D = null
	var near := INF
	for t: Node3D in _targets():
		var d := t.global_position.distance_squared_to(global_position)
		if d < near:
			near = d
			best = t
	if best == null:
		return
	target = best
	last_seen = best.global_position
	told = true
	if state != "chase":
		_become_alert()


## What a shot is after: the pod somebody is in, or them.
static func body_of(n: Node) -> Node3D:
	var p := n as ForgePlayer
	return p.ride.on if p and p.ride.on else n as Node3D


static func _stand_on(up: Vector3, yaw: float) -> Basis:
	var f := Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.UP
	var b := Basis.looking_at((f - up * f.dot(up)).normalized(), up)
	return b * Basis(Vector3.UP, deg_to_rad(yaw))


func _body_shape() -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = float(def.get("radius", 1.0))
	cs.shape = s
	return cs


func _build_model() -> void:
	_model_root = Node3D.new()
	_model_root.rotation.y = PI
	var size := float(how.get("size", 0.05))
	var m := _look_of(str(how.get("model", kind)), size)
	if acts == "gun":
		var foot := _look_of(str(how.get("mount", "hull_gun_mount")), size)
		foot.position = Vector3(0, -float(def.get("radius", 1.0)), 0)
		add_child(foot)
		_turret = Node3D.new()
		_turret.top_level = true
		add_child(_turret)
		_turret.add_child(_model_root)
	else:
		add_child(_model_root)
	var box := Drifter._bounds(m)
	m.position = -box.get_center()
	_model_root.add_child(m)
	if how.get("plate") is Dictionary:
		var pl: Dictionary = how.plate
		_plate = _look_of(str(pl.get("model", "warden_plate")), float(pl.get("size", size)))
		var pb := Drifter._bounds(_plate)
		var hold := Node3D.new()
		hold.position = Space.vec(pl.get("at", [0, 0, 1.5]))
		_plate.position = -pb.get_center()
		hold.add_child(_plate)
		_model_root.add_child(hold)
		_plate = hold
		_plate_hp = float(pl.get("hp", 250.0)) * _toughness()


func _look_of(model: String, size: float) -> Node3D:
	return Prop.build_model({"model": model, "size": size, "box": [1.4, 1.2, 1.4], "color": def.get("color", "#7c8594")})


func aim_point() -> Vector3:
	return global_position


func grip_middle() -> Vector3:
	return global_position


func eye() -> Vector3:
	return global_position


func facing() -> float:
	return atan2(-aim.x, -aim.z)


func _is_head(_info: Dictionary, _p: Vector3) -> bool:
	return false


# ------------------------------------------------------------------ per tick

func _physics_process(delta: float) -> void:
	if state == "dead":
		return
	if puppet:
		_puppet(delta)
		_lay()
		return
	if in_claw != null or _flung > 0.0:
		_laser.visible = false
		_carried(delta)
		_lay()
		return
	if frozen:
		_lay()
		return
	_timers(delta)
	if dormant:
		_hang(delta)
		_lay()
		return
	if not is_instance_valid(target):
		target = null
	if _dozes(delta):
		return
	if _stun > 0.0:
		_laser.visible = false
		_windup = 0.0
		velocity *= exp(-2.0 * delta)
		move_and_slide()
		_lay()
		return
	_look_out(delta)
	match acts:
		"gun":
			_guard_post(delta)
		"mine":
			_lurk(delta)
		_:
			_fly_about(delta)
	_lay()


## No power: a gun hangs its barrels, and whatever flies stays where it is.
func _hang(delta: float) -> void:
	_laser.visible = false
	state = "idle"
	aware = 0.0
	if acts == "gun":
		var b := _stand_on(_up, float(opts.get("yaw", 0.0)))
		_turn_to((-b.z - _up * 0.45).normalized(), 1.0, delta)
	elif velocity.length() > 0.01:
		velocity *= exp(-1.5 * delta)
		move_and_slide()


## Far from everybody it costs nothing.
func _dozes(delta: float) -> bool:
	if state != "idle" or _bleed_t > 0.0:
		asleep = false
		return false
	_nap_t -= delta
	if _nap_t > 0.0:
		return asleep
	_nap_t = randf_range(0.25, 0.35)
	var d := INF
	for p in _all_hunted():
		if is_instance_valid(p):
			d = minf(d, (p as Node3D).global_position.distance_to(global_position))
	asleep = d > float(def.get("sight", 150.0)) * 1.8 + 30.0
	return asleep


## How far off `who` is noticed, of this one's sight.
static func loud(who: Node3D) -> float:
	var p := who as ForgePlayer
	if p == null:
		return WALKS
	if p.ride.on is Exoframe:
		return maxf((p.ride.on as Exoframe).loud, 0.05)
	if p.afloat.on:
		return SUIT_FAST if p.velocity.length() > Afloat.TOP * Afloat.pace().x * 1.1 else SUIT
	return WALKS


func _sees(who: Node3D) -> float:
	var far := float(def.get("sight", 150.0)) * (loud(who) if state != "chase" else maxf(loud(who), 0.5) * 1.2)
	var at := FrameArm.middle(who)
	var d := at.distance_to(global_position)
	if d > far or _blind > 0.0:
		return -1.0
	if acts == "gun" and (at - global_position).normalized().dot(_up) < -0.15:
		return -1.0
	var p := who as ForgePlayer
	return d if Combat.line_clear(get_world_3d().direct_space_state, global_position + aim * 0.2, at, [self, who, p.ride.on if p else null]) else -1.0


func _look_out(delta: float) -> void:
	_seen_t += delta
	_looked += delta
	_sight_t -= delta
	if _sight_t > 0.0:
		return
	_sight_t = randf_range(0.10, 0.14)
	var since := _looked
	_looked = 0.0
	var best: Node3D = null
	var near := INF
	for t: Node3D in _targets():
		var d := _sees(t)
		if d >= 0.0 and d < near:
			near = d
			best = t
	_seen_cache = best != null
	if best == null:
		aware = maxf(aware - since * 0.25, 0.0)
		if state == "chase" and opts.get("hunts", false) == true and is_instance_valid(target):
			last_seen = target.global_position                  # it knows
			_seen_t = minf(_seen_t, FORGET - 1.0)
		return
	if state != "chase":
		var far := float(def.get("sight", 150.0)) * loud(best)
		aware += since * lerpf(0.45, 2.2, 1.0 - clampf(near / far, 0.0, 1.0)) / Difficulty.of("foe_notice") * (1.7 if state == "search" else 1.0)
		last_seen = best.global_position
		if aware < 1.0:
			return
	target = best
	last_seen = best.global_position
	_seen_t = 0.0
	if state != "chase":
		_become_alert()


func _become_alert() -> void:
	var was := state
	state = "chase"
	aware = 0.0
	_calm = CALM_TIME
	_seen_t = 0.0
	_react_t = reaction_time()
	_shot_t = maxf(_shot_t, _react_t)
	if was == "chase":
		return
	Sfx.play_at("enemy_alert", global_position, 2.0, 160.0)
	alerted.emit(self)
	if MissionDirector.current:
		MissionDirector.current.radio_event("noticed")
	if not told:
		_shout = 0.7


## Metres from here to there for a call or a noise. Inside a hull that's the way round, not through the decks.
func _far_to(at: Vector3) -> float:
	return Space.here.halls.heard(at, global_position) if Space.here and Space.here.halls else at.distance_to(global_position)


## The others nearby hear of it.
func _tell_others() -> void:
	var far := float(how.get("tells", 70.0))
	for n in get_tree().get_nodes_in_group("space_foe"):
		var e := n as SpaceFoe
		if e != self and e.acts != "mine" and not e.dormant and e.is_alive() and not e.puppet and e.state != "chase" and e.global_position.distance_to(global_position) < far and e._far_to(global_position) < far:
			e.told = true
			e.target = target
			e.last_seen = last_seen
			e._become_alert()


func _on_noise(pos: Vector3, radius: float, _source: Node) -> void:
	if state == "idle" and acts != "mine" and not dormant and pos.distance_to(global_position) < radius and _far_to(pos) < radius:
		_wonder_about(pos)


func _wonder_about(pos: Vector3) -> void:
	state = "search"
	last_seen = pos
	_search = SEARCH


func _calm_down(delta: float) -> void:
	if state == "chase" and _seen_t > FORGET:
		_wonder_about(last_seen)
		told = false
		_windup = 0.0
		_left = 0
	elif state == "search":
		_search -= delta
		if _search <= 0.0:
			state = "idle"
			target = null


func _turn_to(dir: Vector3, rate: float, delta: float) -> float:
	var off := aim.angle_to(dir)
	if off > 0.001:
		var axis := aim.cross(dir)
		if axis.length_squared() < 0.00001:
			axis = aim.cross(Vector3.UP if absf(aim.y) < 0.9 else Vector3.RIGHT)
		aim = aim.rotated(axis.normalized(), minf(off, rate * delta)).normalized()
	return off


# ------------------------------------------------------------------ a gun on a hull

func _guard_post(delta: float) -> void:
	_calm_down(delta)
	_laser.visible = false
	match state:
		"chase":
			if target and is_instance_valid(target):
				var to := _lead(FrameArm.middle(target)) if _seen_t < 0.6 else (last_seen - global_position).normalized()
				if to.dot(_up) < -0.05:
					to = (to - _up * (to.dot(_up) + 0.05)).normalized()
				var off := _turn_to(to, float(how.get("turn", 1.5)) * (0.45 if _windup > 0.0 or _left > 0 else 1.0), delta)
				_shooting(delta, off)
		"search":
			_turn_to((last_seen - global_position).normalized(), 0.6, delta)
		_:
			_glance += delta * 0.35                          # sweeps its part of the sky
			var b := _stand_on(_up, rad_to_deg(sin(_glance) * 1.1) + float(opts.get("yaw", 0.0)))
			_turn_to((-b.z + _up * 0.25).normalized(), 0.5, delta)


# ------------------------------------------------------------------ a drone

func _fly_about(delta: float) -> void:
	_calm_down(delta)
	_laser.visible = false
	var top := float(how.get("speed", 15.0))
	match state:
		"chase":
			_at_t -= delta
			if _at_t <= 0.0 or global_position.distance_to(_at) < 3.0:
				_at_t = randf_range(1.6, 3.2)
				_at = _spot_near(last_seen)
			_fly_to(_at if _seen_t < 1.0 else _toward(last_seen, delta), top, delta)
			var seen := is_instance_valid(target) and _seen_t < 0.5
			var off := _turn_to(_lead(FrameArm.middle(target)) if seen else (last_seen - global_position).normalized(), float(how.get("turn", 3.0)), delta)
			if seen:
				_shooting(delta, off)
			else:
				_windup = 0.0
		"search":
			var on := _toward(last_seen, delta)
			_fly_to(on, top * 0.7, delta)
			_turn_to((on - global_position).normalized() if global_position.distance_to(on) > 4.0 else aim.rotated(Vector3.UP, 1.0), 1.5, delta)
		_:
			var to := post + Vector3(sin(_glance * 0.5) * 4.0, sin(_glance * 0.8) * 1.5, cos(_glance * 0.5) * 4.0)
			_glance += delta
			if not _round.is_empty():
				to = post if _leg == 0 else _round[_leg - 1]
				if global_position.distance_to(to) < 3.0:
					_leg = (_leg + 1) % (_round.size() + 1)
			_fly_to(_toward(to, delta), top * 0.35, delta)
			if velocity.length() > 0.5:
				_turn_to(velocity.normalized(), 1.5, delta)
	move_and_slide()
	if get_slide_collision_count() > 0:
		velocity += get_slide_collision(0).get_normal() * 3.0
		_at_t = 0.0


## Where to fly to next to get to a place in another hall: the gap on the way there.
func _toward(to: Vector3, delta: float) -> Vector3:
	if Space.here == null or Space.here.halls == null or Space.here.halls.gaps.is_empty():
		return to
	_way_t -= delta
	if _way_t <= 0.0 or _way_to.distance_squared_to(to) > 36.0:
		_way_t = randf_range(0.5, 0.8)
		_way_to = to
		_way = PackedVector3Array()
		if global_position.distance_to(to) > 3.0 and not _free_to(to):
			_way = Space.here.halls.route(global_position, to)
	while _way.size() > 1 and (global_position.distance_to(_way[0]) < 4.0 or _free_to(_way[1])):
		_way.remove_at(0)
	return _way[0] if not _way.is_empty() else to


## Nothing in the way, for all of it.
func _free_to(to: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = float(def.get("radius", 1.0)) * 0.9
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, global_position)
	q.motion = to - global_position
	q.collision_mask = Layers.WORLD
	var r := get_world_3d().direct_space_state.cast_motion(q)
	return r.is_empty() or r[1] >= 1.0


## Somewhere round them that it can see them from.
func _spot_near(at: Vector3) -> Vector3:
	var near := float(how.get("near", 16.0))
	var far := float(how.get("far", 30.0))
	var from := (global_position - at).normalized()
	for i in 6:
		var dir := (from + Vector3(randf_range(-1, 1), randf_range(-0.7, 0.7), randf_range(-1, 1)) * 1.1).normalized()
		var to := at + dir * randf_range(near, far)
		if Combat.line_clear(get_world_3d().direct_space_state, to, at, [self]) and (Space.here == null or not Space.here.hulls.any(func(h: HullKit) -> bool: return h.near(to, 2.0))):
			return to
	return at + from * far


func _fly_to(to: Vector3, top: float, delta: float) -> void:
	var goal := Space.here.round_rocks(global_position, to, float(def.get("radius", 1.0)) + 2.0) if Space.here else to
	_feel_t -= delta
	if _feel_t <= 0.0:
		_feel_t = 0.14
		_push = Vector3.ZERO
		var ahead := velocity if velocity.length() > 2.0 else goal - global_position
		var hit := Combat.ray(get_world_3d().direct_space_state, global_position, global_position + ahead.normalized() * (4.0 + velocity.length() * 0.7), [self], Layers.WORLD | Layers.VEHICLE)
		if not hit.is_empty():
			_push = (hit.normal as Vector3) * top * 1.2 + (hit.normal as Vector3).cross(Vector3.UP) * top * 0.5
	var far := goal - global_position
	var want := far.normalized() * minf(far.length() * 1.4, top) + _push
	velocity += (want.limit_length(top * 1.2) - velocity) * (1.0 - exp(-2.4 * delta))
	if Space.here:
		velocity += Space.here.back_in(global_position) * delta


# ------------------------------------------------------------------ shooting

## Where to point to hit somebody who goes on like this.
func _lead(at: Vector3) -> Vector3:
	return _lead_by(at, float((how.get("shot", {}) as Dictionary).get("speed", 60.0)))


func _lead_by(at: Vector3, speed: float) -> Vector3:
	var v: Vector3 = target.get("velocity") if target.get("velocity") is Vector3 else Vector3.ZERO
	var k := clampf(float(def.get("accuracy", 0.7)) * Difficulty.of("foe_aim"), 0.0, 1.0)
	return (at + v * (global_position.distance_to(at) / maxf(speed, 1.0)) * k - global_position).normalized()


func _shooting(delta: float, off: float) -> void:
	_shot_t -= delta
	if _left > 0:
		if _shot_t <= 0.0:
			_shot_t = float(how.get("gap", 0.16))
			_left -= 1
			_fire()
			if _left == 0:
				_shot_t = float(how.get("rest", 2.0)) * randf_range(0.85, 1.25)
		return
	if _windup > 0.0:
		_windup -= delta
		_lay_line()
		if _windup <= 0.0:
			_left = int(how.get("burst", 3))
			_shot_t = 0.0
		return
	if _shot_t <= 0.0 and off < 0.16 and _seen_t < 0.3:
		if not _my_turn():
			_shot_t = randf_range(0.1, 0.35)
			return
		_windup = float(how.get("aims", 0.5))
		if acts == "gun":
			Sfx.play_at("charge", global_position, 0.0, 140.0)


## Nobody else has just started on them.
func _my_turn() -> bool:
	var who := target.get_instance_id() if is_instance_valid(target) else 0
	var now := Engine.get_physics_frames()
	var last: int = _went.get(who, -100000)
	if now >= last and float(now - last) / Engine.physics_ticks_per_second < PACE * Difficulty.of("foe_react"):
		return false
	_went[who] = now
	return true


func muzzle() -> Vector3:
	var m: Array = how.get("muzzle", [0.0, 0.0, 1.2])
	var b := _face_to()
	return global_position + b.x * float(m[0]) * _side + b.y * float(m[1]) - b.z * float(m[2])


func _fire() -> void:
	_side = -_side
	var shot: Dictionary = how.get("shot", {})
	var spread := (1.0 - clampf(float(def.get("accuracy", 0.7)) * Difficulty.of("foe_aim"), 0.0, 0.97)) * 0.07
	var dir := (aim + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))).normalized()
	var from := muzzle()
	var pr := Projectile.spawn(self, from, dir, shot, self, float(def.get("damage", 10.0)))
	var after: Array = []
	if pr.homing > 0.0 and is_instance_valid(target):
		pr.homing_target = body_of(target)
		after = [PlayScene.id_of(target)]
	show_shot(from, PackedVector3Array())
	if PlayScene.hosting():
		PlayScene.here.foe_shot(self, from, PackedVector3Array())
		PlayScene.here.show_all("flies", [from, PackedVector3Array([dir]), shot, 0.0] + after)


func show_shot(from: Vector3, _ends: PackedVector3Array) -> void:
	Sfx.play_at(str(how.get("sound", "drone_shot" if acts == "drone" else "hull_gun")), from, 0.0 if acts == "drone" else 4.0, 110.0 if acts == "drone" else 200.0)
	Fx.burst(self, from, aim, Color((how.get("shot", {}) as Dictionary).get("color", "#ff8a5c")), 5, 6.0, 0.12, 3.0, 0.0, 0.16)


func _lay_line() -> void:
	var a := muzzle()
	var hit := Combat.ray(get_world_3d().direct_space_state, a, a + aim * 260.0, [self])
	_laser.visible = true
	_lay_laser(a, hit.position if not hit.is_empty() else a + aim * 260.0)


func _lay_laser(a: Vector3, b: Vector3) -> void:
	var far := a.distance_to(b)
	if far < 0.1:
		return
	var dir := (b - a) / far
	_laser.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).scaled_local(Vector3(4, 4, far)), (a + b) * 0.5)


# ------------------------------------------------------------------ a mine

func _lurk(delta: float) -> void:
	_laser.visible = false
	if _fuse <= 0.0:
		_glance += delta
		velocity = velocity.lerp((post - global_position).limit_length(1.0) * 0.8, 1.0 - exp(-1.5 * delta))
		aim = aim.rotated(Vector3.UP, 0.25 * delta)
		var near := _nearest(float(how.get("range", 26.0)))
		if near:
			target = near
			_fuse = float(how.get("chase", 5.0))
			state = "chase"
			aware = 0.0
			Sfx.play_at("enemy_alert", global_position, 2.0, 90.0)
	else:
		_fuse -= delta
		_beep -= delta
		if not is_instance_valid(target) or not target.is_alive():
			go_off()
			return
		var at := FrameArm.middle(target)
		var d := at.distance_to(global_position)
		if _beep <= 0.0:
			_beep = clampf(d * 0.02, 0.07, 0.4)
			Sfx.play_at("seeker*1.1", global_position, 0.0, 60.0)
			if body_light:
				body_light.light_energy = 3.0
		velocity += ((at - global_position).normalized() * float(how.get("speed", 15.0)) - velocity) * (1.0 - exp(-1.6 * delta))
		if d < float(how.get("sets_off", 3.6)) or _fuse <= 0.0:
			go_off()
			return
	if body_light:
		body_light.light_energy = lerpf(body_light.light_energy, 0.5, 1.0 - exp(-8.0 * delta))
	move_and_slide()


var body_light: OmniLight3D

func _enter_tree() -> void:
	if body_light == null and str((def.get("space", {}) as Dictionary).get("acts", "")) == "mine":
		body_light = OmniLight3D.new()
		body_light.light_color = Color("#ff3a2c")
		body_light.omni_range = 6.0
		add_child(body_light)


func _nearest(far: float) -> Node3D:
	var best: Node3D = null
	var bd := INF
	for t: Node3D in _targets():
		var d := FrameArm.middle(t).distance_to(global_position)
		if d < bd and d < far * clampf(loud(t), 0.3, 1.2) and Combat.line_clear(get_world_3d().direct_space_state, global_position, FrameArm.middle(t), [self, t, (t as ForgePlayer).ride.on if t is ForgePlayer else null]):
			bd = d
			best = t
	return best


## It bursts, whoever set it off.
func go_off() -> void:
	if state == "dead":
		return
	_apply_raw(99999.0, _pushed_by if is_instance_valid(_pushed_by) else null, Vector3.ZERO)


# ------------------------------------------------------------------ claws

func grip_kind() -> String:
	if state == "dead" or in_claw != null:
		return ""
	return "tear" if acts == "gun" or how.has("plate") else "haul"


func grip_size() -> float:
	return float(def.get("radius", 1.0)) * 0.9


func can_be_squeezed() -> bool:
	return acts != "mine"


func tear_time() -> float:
	return float(how.get("tear", 1.1)) * (0.7 if _plate_hp > 0.0 else 1.0)


## What covers its front is gone.
func _lose_plate(by: Node) -> void:
	_plate_hp = 0.0
	_pushed_by = by
	show_bare()
	_stun = maxf(_stun, 1.1)
	_windup = 0.0
	_left = 0
	if PlayScene.hosting():
		PlayScene.here.show_all("bare", [PlayScene.id_of(self)])


func show_bare() -> void:
	if _plate == null or not _plate.visible:
		return
	_plate.visible = false
	_plate_hp = 0.0
	Sfx.play_at("tear_off", global_position, 3.0, 90.0)
	Fx.burst(self, _plate.global_position, aim, Color("#ffb25a"), 26, 9.0, 0.08, 3.0, 0.0, 0.7)


func take_damage(info: Dictionary) -> Dictionary:
	var dir: Vector3 = info.get("dir", Vector3.ZERO)
	if state == "dead" or puppet or _plate_hp <= 0.0 or dir.length_squared() < 0.1 or (-dir.normalized()).dot(aim) < float((how.plate as Dictionary).get("cone", 0.3)):
		return super(info)
	var blast: bool = info.get("kind", "") in ["blast", "frame", "thrown"]
	var at: Vector3 = info.get("point", global_position)
	_plate_hp -= float(info.get("amount", 0.0)) * (1.5 if blast else 0.3)
	Fx.sparks(self, at, -dir)
	Sfx.play_at("ricochet" if not blast else "hit_metal", at, -4.0, 50.0)
	var src: Variant = info.get("source")
	if state != "chase" and not dormant and is_instance_valid(src) and src is ForgePlayer:
		target = src
		last_seen = (src as Node3D).global_position
		_become_alert()
	if _plate_hp <= 0.0:
		var d := level.space.loosen(str((how.plate as Dictionary).get("torn", "warden_plate")), {}, _plate.global_transform) if level and level.space else null
		if d:
			d.linear_velocity = dir.normalized() * 4.0 + aim * 6.0
		_lose_plate(src if is_instance_valid(src) else null)
	return {"dealt": float(info.get("amount", 0.0)) * (1.0 if blast else 0.2)}


## Out by the roots: what's left of it is a thing to throw.
func torn(arm: FrameArm) -> Node3D:
	if state == "dead" or level == null or level.space == null:
		return null
	if _plate_hp > 0.0:
		var off := level.space.loosen(str((how.plate as Dictionary).get("torn", "warden_plate")), {}, _plate.global_transform)
		_lose_plate(arm.frame.driver() if arm else null)
		return off
	var left := level.space.loosen(str(how.get("torn", "hull_gun")), {"size": how.get("size", 0.05)}, _turret.global_transform if _turret else global_transform)
	_lost = true                          # nothing bursts
	if arm:
		_pushed_by = arm.frame.driver()
	Sfx.play_at("tear_off", global_position, 3.0, 90.0)
	Fx.burst(self, global_position, _up, Color("#ffb25a"), 26, 9.0, 0.08, 3.0, 0.0, 0.7)
	_apply_raw(99999.0, _pushed_by if is_instance_valid(_pushed_by) else null, Vector3.ZERO)
	return left


func _smashed(hard: float) -> void:
	if acts == "mine":
		go_off()
	else:
		super(hard)


func _die(killer: Node, launch: Vector3) -> void:
	var at := global_position
	var blast := float(how.get("blast", 0.0))
	var burst := not _lost
	super(killer, launch)
	if burst:
		Fx.explosion(self, at, float(how.get("radius", 3.0)))
		Sfx.play_at("explosion", at, 4.0, 160.0)
		Fx.burst(self, at, Vector3.UP, Color(def.get("color", "#7c8594")), 16, 9.0, 0.22, 0.0, 0.0, 1.6)
		if blast > 0.0 and not puppet:
			Combat.blast(self, at, float(how.get("radius", 6.0)), blast, killer if is_instance_valid(killer) else self)


func _gone_up() -> void:
	pass


# ------------------------------------------------------------------ what it looks like

func _face_to() -> Basis:
	var up := _up if acts == "gun" else Vector3.UP
	if absf(aim.dot(up)) > 0.985:
		up = global_basis.z if acts == "gun" else Vector3.RIGHT
	return Basis.looking_at(aim, up)


func _lay() -> void:
	if acts == "gun":
		if _turret:
			_turret.global_transform = Transform3D(_face_to(), global_position)
	elif in_claw == null:
		global_basis = _face_to()


# ------------------------------------------------------------------ on several machines

func net_yaw() -> float:
	return atan2(-aim.x, -aim.z)


func aim_pitch() -> float:
	return asin(clampf(aim.y, -1.0, 1.0))


func net_speed() -> float:
	return aware


func set_net_state(at: Vector3, yaw: float, speed: float, flags: int, health: float, pitch: float) -> void:
	super(at, yaw, 0.0, flags, health, pitch)
	aware = speed
	_want = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD


func _puppet(delta: float) -> void:
	if _net.is_empty():
		return
	if in_claw == null:
		var was := global_position
		global_position = was.lerp(_net[0], minf(delta * 10.0, 1.0))
		velocity = (global_position - was) / maxf(delta, 0.001)
	_turn_to(_want, 9.0, delta)
	_laser.visible = int(_net[3]) >> 7 & 1 == 1
	if _laser.visible:
		_lay_line()
