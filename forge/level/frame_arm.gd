class_name FrameArm
extends Node3D
## One of the two arms of an Exoframe (BERT-FORGE §4.16), with a claw that can leave on a cable. A tap of its button punches;
## held down, the claw goes out to whatever is in front of it, as far as its cable goes, and what happens then is up to the thing:
##   it's loose         it comes to the hand and stays in front of the pod, where it stops shots, until the button is let go: then
##                      it's thrown. Somebody held like that is squeezed
##   it's built on      the claw bites and the cable winds the pod up to it. What can come off comes off after a moment, sooner if
##                      the pilot pulls away from it
##   it's a wall        the same, to swing by
## What a claw can take says so itself:
##   grip_kind() -> String     "haul" it comes along, "tear" it can be torn off, "work" something is done to it (a panel), "" no
##   grip_size() -> float      how big it is, from its middle
##   gripped(arm), freed(arm, velocity, thrown)          "haul"
##   grip_to(at, way, velocity)                          "haul": where the hand has it in this tick
##   tear_time() -> float, torn(arm) -> Node3D           "tear": what the claw is left with, or null
##   worked(arm, delta) -> float                         "work": how far it has got, 0..1
## The machine its pilot plays on decides what an arm does; the others are told (Exoframe, PlayScene._arm).
##
## Row "arms": at [x, y, z] of the left shoulder, long [upper, lower], reach (m, of the cable), punch, squeeze (damage, and damage
## a second), throw (m/s), model ("<model>_upper", "_fore", "_palm", "_finger")

const REST := 0
const PUNCH := 1                   # a fist on its way there and back
const OUT := 2                     # the claw on its cable, on its way to something
const HAUL := 3                    # bringing it in
const HOLD := 4
const BITE := 5                    # on something that stays where it is
const BACK := 6

const TAP := 0.17                  # seconds: let go sooner and it was a punch
const FIST := 0.30                 # seconds a punch takes
const FIST_REACH := 4.6
const CLAW_SPEED := 78.0
const WIND := 26.0                 # m/s the cable winds things in, or the pod up to them
const SNAG_CONE := 0.11            # radians the claw helps with the aim
const STAND_OFF := 2.3             # metres from the thing to the middle of the pod, and its own size
const CRUSH_AFTER := 0.3
const WORKS_FROM := 9.0
const NEXT_TO_IT := 1.6

var frame: Exoframe
var side := 1                      # 1 left, -1 right (the table's x)
var row := {}
var state := REST
var thing: Node3D                  # what the claw has, or is on its way home with
var tip := Vector3.ZERO            # where the claw is, in the world
var at_ := Vector3.ZERO            # BITE: where, on the thing or in the world
var way := Vector3.FORWARD
var work := 0.0                    # how far it has got with something: 0..1
var shown := {}                    # on another machine: what it was told last {s, tip}

var _t := 0.0
var _down := 0.0
var _tired := 0.0
var _was := false
var _spent := false
var _missed := false               # it came back with nothing: as long as its button is down it tries again
var _after: Node3D                 # what it has gone out for
var _hit_done := false
var _reach := 0.0
var _upper: Node3D
var _fore: Node3D
var _claw: Node3D
var _fingers: Array[Node3D] = []
var _open := 0.4
var _cable: MeshInstance3D
var _sway := Vector3.ZERO
var _tuck := Vector3.ZERO          # where it rests, on its way from one place to the other
var _lag := Vector3.ZERO           # how far it still is from there
var _rested := false
var _sound_t := 0.0


static func make(f: Exoframe, side_: int) -> FrameArm:
	var a := FrameArm.new()
	a.frame = f
	a.side = side_
	a.row = f.row.get("arms", {})
	a.name = "ArmLeft" if side_ > 0 else "ArmRight"
	return a


func _ready() -> void:
	var at: Array = row.get("at", [1.2, 0.0, 0.0])
	position = Vector3(float(at[0]) * side, float(at[1]), float(at[2]))
	var size := float(frame.row.get("size", 0.05))
	var name_ := str(row.get("model", "exoframe"))
	_upper = _part(name_ + "_upper", size, row.get("upper_joint", [6, 6, 4]))
	_fore = _part(name_ + "_fore", size, row.get("fore_joint", [8, 8, 3.5]))
	_claw = Node3D.new()
	_claw.top_level = true
	add_child(_claw)
	var palm := _part(name_ + "_palm", size, row.get("palm_joint", [7, 7, 0]))
	remove_child(palm)
	_claw.add_child(palm)
	for i in 3:
		var hold := Node3D.new()
		hold.rotation.z = TAU * i / 3.0 + (PI / 6.0 if side > 0 else -PI / 6.0)
		_claw.add_child(hold)
		var f := _part(name_ + "_finger", size, row.get("finger_joint", [2, 6.5, 1]))
		remove_child(f)
		f.position = Vector3(0, 0.27, 0.2)
		hold.add_child(f)
		_fingers.append(f)
	_cable = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.045
	c.bottom_radius = 0.045
	c.height = 1.0
	c.radial_segments = 6
	c.rings = 1
	_cable.mesh = c
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#20232b")
	m.metallic = 0.6
	m.roughness = 0.4
	_cable.material_override = Fx.keep(m)
	_cable.top_level = true
	_cable.visible = false
	add_child(_cable)
	tip = _rest_at()


func _part(model: String, size: float, joint: Array) -> Node3D:
	var path := Registry.vox("props", model)
	var n: Node3D
	if FileAccess.file_exists(path):
		n = VoxModel.make(path, size, Vector3(float(joint[0]), float(joint[1]), float(joint[2])))
	else:
		n = Prop.build_model({"model": model, "box": [0.3, 0.3, 0.8], "color": "#f0b02e"})
	add_child(n)
	Still.make(n)
	return n


# ------------------------------------------------------------------ what it's asked to do

func busy() -> bool:
	return state != REST


## Part of its own weight for what it has in its hand: the pod is that much slower about everything.
func heavy() -> float:
	if state != HOLD and state != HAUL or not is_instance_valid(thing):
		return 0.0
	return clampf(float(thing.get("mass") if thing is RigidBody3D else 80.0) / 1400.0, 0.03, 0.8)


## One tick at the pilot's machine. `down`: its button is.
func tick(delta: float, down: bool) -> void:
	_tired = maxf(_tired - delta, 0.0)
	if state in [HAUL, HOLD, BITE] and (not is_instance_valid(thing) or thing.is_queued_for_deletion()):
		_home()                                              # it's gone: dead, or blown up
	match state:
		REST:
			if down and _missed and _tired <= 0.0 and offer() != null:
				_missed = false
				_send_claw()
			elif down and not _spent:
				_down += delta
				if _down > TAP and _tired <= 0.0:
					_send_claw()
			elif _was and _down <= TAP and _tired <= 0.0:
				_punch()
		PUNCH:
			_t += delta
			tip = frame.global_position + way * lerpf(1.6, FIST_REACH, sin(clampf(_t / FIST, 0.0, 1.0) * PI)) + frame.art.global_basis.x * side * 0.55
			if not _hit_done and _t > FIST * 0.3:
				_hit_done = true
				_strike()
			if _t >= FIST:
				state = REST
				_tired = 0.07
		OUT:
			if not down:
				_home()
			else:
				_fly(delta)
		HAUL:
			if not down:
				if middle(thing).distance_to(_hold_at()) < 3.0:
					_throw()                                 # as good as in the hand
				else:
					drop()
			else:
				var to := _hold_at()
				var on := middle(thing)                # not where its feet are
				var far := to - on
				var step := minf(far.length(), (WIND + maxf(frame.velocity.length(), 4.0)) * delta)
				on += far.normalized() * step
				_carry(on)
				if far.length() < 0.5 or _t > 2.5:
					state = HOLD
					_t = 0.0
					Sfx.play_at("claw_bite", on, -4.0)
				_t += delta
		HOLD:
			_t += delta
			if not down:
				_throw()
			else:
				_carry(_hold_at())
				_squeeze(delta)                       # the last thing here: there may be nobody left afterwards
		BITE:
			_t += delta
			if not down:
				_home()
			else:
				_bite(delta)
		BACK:
			var home := _rest_at()
			tip = tip.move_toward(home, (CLAW_SPEED + frame.velocity.length()) * delta)
			if tip.distance_to(home) < 0.5:
				state = REST
				Sfx.play_at("claw_back", tip, -10.0, 25.0)
	if not down:
		_down = 0.0
		_spent = false
		_missed = false
	_was = down


## Opens the claw: whatever it has is left where it is.
func drop() -> void:
	if state in [HAUL, HOLD] and is_instance_valid(thing):
		_let_go(frame.velocity, false)
	if state != REST:
		_home()
	_down = 0.0


func _home() -> void:
	_spent = true                          # not out again before the button has been let go
	thing = null
	work = 0.0
	state = BACK


# ------------------------------------------------------------------ the punch

func _punch() -> void:
	state = PUNCH
	_t = 0.0
	_hit_done = false
	way = frame.aim_from(frame.global_position)
	Sfx.play_at("frame_punch", frame.global_position, 0.0, 30.0)
	frame.heard(0.5)


func _strike() -> void:
	var from := frame.global_position
	var p := frame.driver()
	var hit := Combat.sweep(frame, from, way, FIST_REACH, 0.95, [frame, frame.hull, p] + _held_by_frame())
	var struck := false
	for who: Node3D in hit:
		if who == p or who is SpaceFoe and (who as SpaceFoe).acts == "mine" or who is Vehicle and (who as Vehicle).wrecked or p and not Combat.hostile(p, who) or who is Drifter:
			continue
		var r := Combat.apply(who, {"amount": float(row.get("punch", 70.0)), "point": from.lerp(middle(who), 0.8), "dir": way, "source": p, "kind": "frame", "launch": way * 15.0, "headshot_ok": false, "stun": 0.5})
		if p and not r.is_empty():
			p.report_hit(who, r)
		struck = true
	if not struck:
		var wall := Combat.ray(frame.get_world_3d().direct_space_state, from, from + way * FIST_REACH, [frame, frame.hull, p] + _held_by_frame(), Layers.WORLD | Layers.BARRIER)
		if wall.is_empty():
			return
		if wall.collider is Drifter:
			(wall.collider as Drifter).shove(way * 2600.0, wall.position)
		else:
			frame.velocity -= way * 5.0                  # off it goes again
		Fx.sparks(frame, wall.position, wall.normal)
	Sfx.play_at("frame_hit", from + way * 3.0, 3.0, 50.0)
	if frame._with_us():
		Game.shake(0.28)
		Rumble.play(0.5, 0.7, 0.12)


func _held_by_frame() -> Array:
	var out := []
	for a in frame.arms:
		if is_instance_valid(a.thing) and a.thing is CollisionObject3D:
			out.append(a.thing)
	return out


# ------------------------------------------------------------------ the claw

func _send_claw() -> void:
	state = OUT
	_reach = 0.0
	tip = palm_at()
	way = frame.aim_from(tip)
	_after = offer()
	if _after:
		way = tip.direction_to(middle(_after))
	Sfx.play_at("claw_out", tip, -2.0, 30.0)


## What the claw would go for, if its button were held down now: nearly straight ahead, and nothing in the way.
func offer() -> Node3D:
	if not frame.is_inside_tree():
		return null
	var from := palm_at()
	var dir := frame.aim_from(from)
	var mid := frame.global_position                  # what's right in front of them is nowhere near the arm's own line
	var ahead := frame.aim_from(mid)
	var best: Node3D = null
	var near := INF
	for n: Node3D in frame.get_tree().get_nodes_in_group("grippable"):
		if not is_instance_valid(n) or frame.holds(n) or n.grip_kind() == "":
			continue
		var to := middle(n) - from
		var d := to.length()
		var size: float = n.grip_size()
		if d - size > float(row.get("reach", 22.0)):
			continue
		var off := minf(dir.angle_to(to), ahead.angle_to(middle(n) - mid)) - atan(size * 0.8 / maxf(d, 0.5))
		if off > SNAG_CONE or off * 30.0 + d * 0.1 >= near:
			continue
		var hit := Combat.ray(frame.get_world_3d().direct_space_state, from, middle(n), [frame, frame.hull, frame.driver()] + _held_by_frame(), Layers.WORLD | Layers.VEHICLE)
		if not hit.is_empty() and of(hit.collider) != n and (hit.position as Vector3).distance_to(middle(n)) > size + 0.3:
			continue
		near = off * 30.0 + d * 0.1
		best = n
	return best


## The thing this piece of a body belongs to, if a claw can do something with it.
static func of(n: Node) -> Node3D:
	for i in 5:
		if n == null:
			return null
		if n.has_method("grip_kind"):
			return n as Node3D if n.grip_kind() != "" else null
		n = n.get_parent()
	return null


## The pod that has it doesn't bump into it, and for a moment after it has let go.
static func pass_by(n: PhysicsBody3D, f: Exoframe, yes: bool) -> void:
	if not is_instance_valid(f):
		return
	for b: PhysicsBody3D in [f, f.hull]:
		if yes:
			n.add_collision_exception_with(b)
			b.add_collision_exception_with(n)
		else:
			n.remove_collision_exception_with(b)
			b.remove_collision_exception_with(n)


static func middle(n: Node3D) -> Vector3:
	return n.grip_middle() if n.has_method("grip_middle") else (n.aim_point() if n.has_method("aim_point") else n.global_position)


func _fly(delta: float) -> void:
	var step := way * (CLAW_SPEED * delta) + frame.velocity * delta
	if is_instance_valid(_after) and not _after.is_queued_for_deletion():       # the pod may drift while it's on its way
		way = tip.direction_to(middle(_after))
		step = way * (CLAW_SPEED + frame.velocity.length()) * delta
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.35
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, tip)
	q.motion = step
	q.collision_mask = Layers.WORLD | Layers.ACTOR | Layers.BARRIER | Layers.VEHICLE
	var not_these: Array[RID] = [frame.get_rid(), frame.hull.get_rid()]
	for n: Node in _held_by_frame():
		not_these.append((n as CollisionObject3D).get_rid())
	q.exclude = not_these
	var space := frame.get_world_3d().direct_space_state
	var r := space.cast_motion(q)
	_reach += CLAW_SPEED * delta
	if r.is_empty() or r[1] >= 1.0:
		tip += step
		if _reach > float(row.get("reach", 22.0)):
			_home()
			_missed = true
		return
	q.transform.origin = tip + step * r[1]
	q.motion = Vector3.ZERO
	s.radius = 0.5
	var on := space.intersect_shape(q, 4)
	tip += step * r[0]
	if on.is_empty():
		_home()
		_missed = true
		return
	var what: Node3D = null
	for h in on:
		what = of(h.collider)
		if what:
			break
	if what == null and is_instance_valid(_after) and tip.distance_to(middle(_after)) < float(_after.grip_size()) + NEXT_TO_IT:
		what = _after                                         # it touched the wall right beside it
	_grab(what if what else on[0].collider as Node3D)


func _grab(what: Node3D) -> void:
	_t = 0.0
	work = 0.0
	var kind: String = what.grip_kind() if what.has_method("grip_kind") else ""
	if what is ForgePlayer or what is Vehicle:
		_home()
		return
	Sfx.play_at("claw_bite", tip, 0.0, 40.0)
	thing = what
	if kind == "haul":
		state = HAUL
		what.gripped(self)
		frame.arm_did(self, "grip")
		return
	state = BITE
	at_ = what.to_local(tip)
	Fx.sparks(frame, tip, -way)


## Where the hand has things: in front of the pod on its own side, further off the bigger they are.
func _hold_at() -> Vector3:
	var size: float = thing.grip_size() if is_instance_valid(thing) else 0.5
	var two := 1
	for a in frame.arms:
		if a != self and a.state in [HOLD, HAUL]:
			two = 2
	return frame.art.global_transform * Vector3(side * (1.0 + size * (0.35 if two == 1 else 0.6)), -0.15, float(row.get("hold", 2.2)) + size)


func _carry(on: Vector3) -> void:
	thing.grip_to(on, frame.global_basis, frame.velocity)
	var mid := middle(thing)
	tip = mid + mid.direction_to(palm_from()) * thing.grip_size() * 0.82


func _squeeze(delta: float) -> void:
	if not thing is Enemy or _t < CRUSH_AFTER or not (thing as Enemy).can_be_squeezed():
		return
	work = minf(work + delta, 1.0)
	_sound_t -= delta
	if _sound_t <= 0.0:
		_sound_t = 0.22
		var e := thing as Enemy
		Sfx.play_at("squeeze", tip, -2.0, 30.0)
		var r := Combat.apply(e, {"amount": float(row.get("squeeze", 110.0)) * 0.22, "point": e.aim_point(), "dir": -way, "source": frame.driver(), "kind": "frame", "headshot_ok": false})
		if frame.driver() and not r.is_empty():
			frame.driver().report_hit(e, r)


func _throw() -> void:
	way = frame.aim_from(thing.global_position)
	var fast := float(row.get("throw", 36.0)) / (1.0 + heavy() * 0.8)
	frame.velocity -= way * heavy() * 4.0
	Sfx.play_at("frame_punch", tip, 1.0, 40.0)
	_let_go(frame.velocity + way * fast, true)
	state = PUNCH                                         # the arm goes after it
	_t = FIST * 0.35
	_hit_done = true


func _let_go(v: Vector3, thrown: bool) -> void:
	var t := thing
	thing = null
	if is_instance_valid(t):
		t.freed(self, v, thrown)
		frame.arm_did(self, "throw" if thrown else "drop", t, v)


func _bite(delta: float) -> void:
	tip = thing.to_global(at_)
	var kind: String = thing.grip_kind() if thing.has_method("grip_kind") else ""
	var near := frame.global_position.distance_to(tip) < STAND_OFF + 1.6
	if kind == "work":
		if near or frame.global_position.distance_to(tip) < WORKS_FROM:       # a taut cable will do
			work = thing.worked(self, delta)
			if work >= 1.0:
				_home()
		return
	if kind != "tear":
		if thing.has_method("grip_kind"):                  # it has come off already, in the other hand
			_home()
		return
	var hard := (frame.basis * frame.push).dot(tip.direction_to(frame.global_position))      # a good pull helps
	if not near and hard < 0.3:
		return
	var two := frame.arms.any(func(a: FrameArm) -> bool: return a != self and a.state == BITE and a.thing == thing)
	work += delta / maxf(thing.tear_time(), 0.1) * (1.0 + maxf(hard, 0.0) * 0.5) * (2.0 if two else 1.0)
	_sound_t -= delta
	if _sound_t <= 0.0:
		_sound_t = 0.16
		Sfx.play_at("tear", tip, -2.0, 50.0)
		Fx.sparks(frame, tip, tip.direction_to(frame.global_position))
		if frame._with_us():
			Game.shake(0.12)
	if work >= 1.0:
		work = 0.0
		var what := thing
		thing = null
		for a in frame.arms:
			if a != self and a.thing == what:
				a._home()
		frame.arm_did(self, "tear", what)
		var left: Node3D = what.torn(self) if PlayScene.mine(what) else null
		if is_instance_valid(left):
			thing = left
			state = HAUL
			_t = 0.0
			left.gripped(self)
			frame.arm_did(self, "grip")
		else:
			_home()


## Something has thrown the pod off: what it was biting into is out of its claw.
func let_go() -> void:
	if state in [BITE, OUT, PUNCH]:
		thing = null
		work = 0.0
		_home()
		_tired = maxf(_tired, 0.5)


## What a bite does to the pod: the cable winds it up to the thing, and then it's held there.
func pull(delta: float) -> void:
	if state != BITE or not is_instance_valid(thing):
		return
	var to := tip - frame.global_position
	var d := to.length()
	var off := d - STAND_OFF - 0.6
	if off > 0.3:
		var want := to / d * clampf(off * 5.0, 4.0, WIND)
		frame.velocity += (want - frame.velocity) * (1.0 - exp(-4.0 * delta))
	else:
		frame.velocity *= exp(-9.0 * delta)


# ------------------------------------------------------------------ what it looks like

func shoulder() -> Vector3:
	return global_position


## The end of the lower arm, where the claw belongs.
func palm_at() -> Vector3:
	return _fore.global_transform * Vector3(0, 0, _long(1)) if _fore else global_position


func palm_from() -> Vector3:
	return shoulder()


func _long(i: int) -> float:
	return float((row.get("long", [0.95, 1.05]) as Array)[i])


func _rest_at() -> Vector3:
	return frame.art.global_transform * _rest_l()


## Out in front of it, or tucked away under the pod while the guns are out: from the middle of what it looks like.
func _rest_l() -> Vector3:
	var at := Vector3(side * 2.1, -0.35, 1.45) if not frame.armed else Vector3(side * 1.12, -0.95, 0.45)
	if frame.driver() == null:
		at = Vector3(side * 1.1, -1.0, 0.7)
	_tuck = _tuck.lerp(at, 0.06) if _tuck != Vector3.ZERO else at
	return _tuck + _sway


func _process(delta: float) -> void:
	if frame == null or frame.art == null or not frame.is_inside_tree() or not is_visible_in_tree():
		return
	if not frame.runs_here():
		_as_told(delta)
	# loose ends trail a little behind what the pod does
	var local := frame.art.global_basis.inverse() * frame.velocity
	var want := Vector3(-local.x, -local.y, -local.z * 0.5).limit_length(30.0) * 0.008 + Vector3(0, sin(Time.get_ticks_msec() * 0.0017 + side) * 0.02, 0)
	_sway = _sway.lerp(want, 1.0 - exp(-5.0 * delta))
	if state == REST:
		_lag = _lag.move_toward(Vector3.ZERO, 9.0 * delta) if _rested else frame.art.global_transform.affine_inverse() * tip - _rest_l()
		tip = frame.art.global_transform * (_rest_l() + _lag)
	_rested = state == REST
	_lay()
	var open := 0.15
	match state:
		OUT: open = 1.0
		HAUL, HOLD: open = clampf((thing.grip_size() if is_instance_valid(thing) else 0.4) * 0.55, 0.25, 0.9) - (0.25 if is_instance_valid(thing) and thing is Enemy else 0.0)
		BITE: open = 0.35
		PUNCH: open = -0.25
		BACK: open = 0.5
		_: open = 0.05 if frame.armed else 0.35
	_open = lerpf(_open, open, 1.0 - exp(-16.0 * delta))
	for f in _fingers:
		f.rotation.x = -_open * 0.9


## Two bones from the shoulder to the claw, its elbow out and down. What's further off than they're long hangs on the cable.
func _lay() -> void:
	var inv := global_transform.affine_inverse()
	var to := inv * tip
	var l1 := _long(0)
	var l2 := _long(1)
	var d := clampf(to.length(), absf(l1 - l2) + 0.12, l1 + l2 - 0.02)
	var dir := to.normalized() if to.length() > 0.01 else Vector3.BACK
	var a := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var pole := Vector3(side * 1.0, -0.55, -0.25)
	var out := (pole - dir * pole.dot(dir)).normalized()
	var elbow := dir * a + out * h
	var hand := dir * d
	_upper.transform = Transform3D(_toward(elbow, out), Vector3.ZERO)
	_fore.transform = Transform3D(_toward(hand - elbow, out), elbow)
	var wrist := global_transform * hand
	var gap := wrist.distance_to(tip)
	var facing := (tip - wrist).normalized() if gap > 0.3 else global_basis * (hand - elbow).normalized()
	var up := global_basis.y if absf(facing.dot(global_basis.y.normalized())) < 0.95 else global_basis.z
	_claw.global_transform = Transform3D(Basis.looking_at(facing, up, true), wrist if gap <= 0.3 else tip - facing * 0.25)
	_cable.visible = gap > 0.45
	if _cable.visible:
		var y := (tip - wrist) / gap
		var x := y.cross(global_basis.z if absf(y.dot(global_basis.z.normalized())) < 0.95 else global_basis.x).normalized()
		_cable.global_transform = Transform3D(Basis(x, y * gap, x.cross(y)), (tip + wrist) * 0.5)


static func _toward(v: Vector3, out: Vector3) -> Basis:
	var n := v.normalized()
	return Basis.looking_at(n, out if absf(n.dot(out)) < 0.97 else Vector3.UP, true)


# ------------------------------------------------------------------ on another machine

## The pilot's machine says that this has happened.
func heard(what: String, n: Node3D, v: Vector3) -> void:
	match what:
		"grip":
			thing = n
			state = HAUL
			n.gripped(self)
		"throw", "drop":
			if thing == n:
				thing = null
				state = BACK
			n.freed(self, v, what == "throw")
		"give":
			thing = null
			if not PlayScene.guest():
				frame.patch_up(float((n as Drifter).drift.give.get("shield", 0.0)) if n is Drifter and (n as Drifter).drift.has("give") else 0.0)
			if n is Drifter:
				(n as Drifter).used = true
			n.queue_free()


## At the pilot's: what they've torn off is theirs, as soon as the host has said what it is.
func get_hold(n: Node3D) -> void:
	if not _was or is_instance_valid(thing) or n.grip_kind() != "haul":
		return
	thing = n
	state = HAUL
	_t = 0.0
	n.gripped(self)
	frame.arm_did(self, "grip")


## For the others: what it's doing, and where its claw is from the pod.
func told() -> Array:
	return [state, (frame.global_transform.affine_inverse() * tip).snapped(Vector3.ONE * 0.05)]


func _as_told(delta: float) -> void:
	if shown.is_empty():
		return
	state = int(shown.s)
	if state in [HAUL, HOLD] and is_instance_valid(thing):
		_carry(middle(thing).lerp(_hold_at(), 1.0 - exp(-12.0 * delta)) if state == HAUL else _hold_at())
	elif state != REST:
		tip = tip.lerp(frame.global_transform * (shown.tip as Vector3), 1.0 - exp(-18.0 * delta))
