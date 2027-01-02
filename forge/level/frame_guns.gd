class_name FrameGuns
extends Node3D
## What an Exoframe shoots with (BERT-FORGE §4.16). The laser lives on a charge that comes back by itself. The rockets are
## counted: while their button is down they lock on to whoever is near the middle of the screen, one after another, and when
## it's let go as many leave as have found somebody. A tap sends one straight ahead.
##
## Row "laser": at [x, y, z] of the left barrel, every (s), cost (of a charge of 100), refill (a second), damage, and the keys of a
##   Projectile (speed, size, color, life)
## Row "rockets": at, count (carried), locks (at once), lock_time (s), sight (m), cone (degrees), every (s), damage, and the keys
##   of a Projectile (speed, homing, radius, blast...)

const FULL := 100.0
const WEARY := 12.0                # empty once: it takes this much until it shoots again
const WAIT := 0.55                 # seconds after a shot until it charges

var frame: Exoframe
var charge := FULL
var rockets := 0
var locks: Array[Node3D] = []      # who the next ones are for
var aiming := false
var weary := false
var _next: Node3D                  # who is being locked on to
var _lock_t := 0.0
var _cool := 0.0
var _rest := 0.0
var _rocket_cool := 0.0
var _side := 1
var _queue: Array = []             # rockets on their way out of the rack
var _queue_t := 0.0
var _down_t := 0.0
var _was := false


func _ready() -> void:
	rockets = carried()


func laser() -> Dictionary:
	return frame.row.get("laser", {})


func rocket() -> Dictionary:
	return frame.row.get("rockets", {})


func carried() -> int:
	return int(rocket().get("count", 0))


## Takes some aboard. False: it's full.
func give_rockets(n: int) -> bool:
	if rockets >= carried():
		return false
	rockets = mini(rockets + n, carried())
	return true


func stop() -> void:
	locks.clear()
	_next = null
	aiming = false
	_was = false


## How far it is with the one it's locking on to, 0..1.
func locking() -> float:
	return clampf(_lock_t / maxf(float(rocket().get("lock_time", 0.45)), 0.01), 0.0, 1.0) if _next else 0.0


func next_lock() -> Node3D:
	return _next if is_instance_valid(_next) else null


## One tick at the pilot's machine.
func tick(delta: float, fire: bool, lock: bool) -> void:
	_cool = maxf(_cool - delta, 0.0)
	_rocket_cool = maxf(_rocket_cool - delta, 0.0)
	_rest += delta
	if _rest > WAIT:
		charge = minf(charge + float(laser().get("refill", 24.0)) * delta, FULL)
	if weary and charge > WEARY:
		weary = false
	if not laser().is_empty() and fire and _cool <= 0.0 and not weary:
		_shoot()
	_leave(delta)
	if rocket().is_empty():
		return
	locks = locks.filter(func(n: Variant) -> bool: return is_instance_valid(n) and _can_be_hit(n))
	aiming = lock
	if lock:
		_down_t = _down_t + delta if _was else 0.0
		_seek(delta)
	elif _was:
		_launch()
	_was = lock


## Somebody who lives, or something built on that isn't off yet (TearOff).
static func _can_be_hit(n: Node) -> bool:
	return n.is_alive() if n.has_method("is_alive") else n.is_in_group("lockable")


func _shoot() -> void:
	var r := laser()
	_cool = float(r.get("every", 0.1))
	_rest = 0.0
	charge -= float(r.get("cost", 3.0))
	if charge <= 0.0:
		charge = 0.0
		weary = true
		Sfx.play_at("empty", frame.global_position, 0.0)
	_side = -_side
	var at: Array = r.get("at", [0.5, -0.8, 1.6])
	var from := frame.art.global_transform * Vector3(float(at[0]) * _side, float(at[1]), float(at[2]))
	var dir := frame.aim_from(from)
	var p := frame.driver()
	shot("laser", from, dir, p, null)
	frame.heard(1.3)
	if PlayScene.here and PlayScene.here.online:
		PlayScene.here.tell_all(&"_frame_shot", [PlayScene.here.ref_of(frame), "laser", from, dir, -1])


## One shot, for real or (on the other machines) to look at.
func shot(what: String, from: Vector3, dir: Vector3, by: Node, at: Node3D) -> Projectile:
	var r := laser() if what == "laser" else rocket()
	var pr := Projectile.spawn(frame, from, dir, r, by, float(r.get("damage", 12.0)))
	pr.weapon = "frame"                                # its own message goes to the others
	pr.harmless = by == null
	if what == "laser":
		pr.velocity += frame.velocity * 0.5
	else:
		pr.velocity += frame.velocity * 0.6
		pr.homing_target = at
		Fx.smoke(frame, from, -dir, 4, 0.35, 2.5, Color("#c8ccd4"))
	Sfx.play_at(str(r.get("sound", "frame_laser" if what == "laser" else "frame_rocket")), from, -3.0 if what == "laser" else 0.0, 70.0 if what == "laser" else 90.0)
	return pr


# ------------------------------------------------------------------ rockets

## Everybody it can lock on to: nearly in the middle, near enough, and nothing between.
func in_sight() -> Array:
	var out := []
	var r := rocket()
	var eye := frame.global_position
	var fwd := frame.aim_from(eye)
	var wide := cos(deg_to_rad(float(r.get("cone", 11.0))))
	var far := float(r.get("sight", 220.0))
	var p := frame.driver()
	for n in get_tree().get_nodes_in_group("combatant") + get_tree().get_nodes_in_group("lockable"):
		var t := n as Node3D
		if t == null or t == p or p and not Combat.hostile(p, t) or t.has_method("is_alive") and not t.is_alive() or out.any(func(o: Array) -> bool: return o[1] == t):
			continue
		var to := FrameArm.middle(t) - eye
		var d := to.length()
		var dot := fwd.dot(to / maxf(d, 0.01))
		if d > far or dot < wide:
			continue
		if not Combat.line_clear(frame.get_world_3d().direct_space_state, eye, FrameArm.middle(t), [frame, t, p] + frame.arms.map(func(a: FrameArm) -> Node: return a.thing if is_instance_valid(a.thing) else null)):
			continue
		out.append([dot, t])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return out.map(func(o: Array) -> Node3D: return o[1])


func _seek(delta: float) -> void:
	if locks.size() >= mini(int(rocket().get("locks", 4)), rockets):
		_next = null
		return
	if not is_instance_valid(_next) or Engine.get_physics_frames() % 12 == 0:
		var seen := in_sight()
		if seen.is_empty():
			_next = null
			_lock_t = 0.0
			return
		# one each first, and then round again
		var pick: Node3D = seen[0]
		for n: Node3D in seen:
			if locks.count(n) < locks.count(pick):
				pick = n
		if pick != _next:
			_next = pick
			_lock_t = 0.0
	_lock_t += delta
	if _lock_t >= float(rocket().get("lock_time", 0.45)):
		locks.append(_next)
		_lock_t = 0.0
		_next = null
		Sfx.play("lock_on*%.2f" % (0.9 + locks.size() * 0.12), -6.0, 0.0)
		if Hints.current and frame.driver() and frame.driver().is_local:
			Hints.current.did("lock")


func _launch() -> void:
	_next = null
	_lock_t = 0.0
	if _rocket_cool > 0.0:
		locks.clear()
		return
	if rockets <= 0:
		Sfx.play("empty", -4.0)
		locks.clear()
		return
	if locks.is_empty() and _down_t < 0.25:
		_queue.append(null)
	elif locks.is_empty():                             # it found nobody: they've thought better of it
		return
	else:
		for n in locks:
			_queue.append(n)
	locks.clear()
	_rocket_cool = float(rocket().get("every", 0.9))


func _leave(delta: float) -> void:
	_queue_t -= delta
	if _queue.is_empty() or _queue_t > 0.0:
		return
	_queue_t = 0.13
	var at: Node3D = _queue.pop_front() if is_instance_valid(_queue[0]) else null
	if at == null and not _queue.is_empty() and _queue[0] == null:
		_queue.pop_front()
	if rockets <= 0:
		_queue.clear()
		return
	rockets -= 1
	_side = -_side
	var a: Array = rocket().get("at", [1.1, 0.9, 1.0])
	var from := frame.art.global_transform * Vector3(float(a[0]) * _side, float(a[1]), float(a[2]))
	var dir := frame.aim_from(from)
	if at:
		dir = (dir + frame.global_basis.y * randf_range(0.0, 0.25) - frame.global_basis.x * _side * randf_range(0.05, 0.3)).normalized()
	shot("rocket", from, dir, frame.driver(), at)
	frame.heard(1.7)
	if PlayScene.here and PlayScene.here.online:
		PlayScene.here.tell_all(&"_frame_shot", [PlayScene.here.ref_of(frame), "rocket", from, dir, PlayScene.id_of(at)])
