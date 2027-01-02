class_name BotDriver
extends RefCounted
## What a bot does with a vehicle (BERT-FORGE §4.14): takes one when it has far to go and one stands near, waits a moment
## for its mates, drives by the level's DriveMap, and gets out where it wanted to be, or when the thing is about to go up.
## BotBrain asks it on foot (toward, board) and in a seat (tick); FarPlay lets those nobody sees get along with far().

const FAR := 90.0                  # metres to go from which it's worth it
const REACH := 40.0                # and how far off one may stand
const ON_FOOT := 5.6               # m/s
const PACE := 14.0                 # m/s by numbers, bends and all
const FAST := 24.0                 # never faster than this, whatever it can do
const THERE := 15.0                # metres from the goal at which they get out
const WAIT := 5.0                  # seconds for mates to get in
const WORRY := 0.24                # share of a vehicle's health at which they'd rather walk

var brain: BotBrain
var want: Vehicle                  # the one it's on its way to
var goal := Vector3.INF
var path := PackedVector3Array()
var at := 0
var _skip := {}                    # vehicle -> until when (ms) it leaves it alone
var _t := 0.0
var _wait := 0.0
var _alone := 0.0
var _slow := 0.0
var _back := 0.0
var _tries := 0
var _since := Vector3.INF
var _hp := 0.0


func _init(b: BotBrain) -> void:
	brain = b


static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# ------------------------------------------------------------------ on foot

## Where to walk when it wants to get to `to`: there, or to something that takes it there.
func toward(p: ForgePlayer, to: Vector3) -> Vector3:
	want = null if p.level == null or p.level.vehicles.is_empty() or to == Vector3.INF or brain is CompanionBrain else _best(p, to)
	if want == null:
		var ride := _mates(p)
		if ride == null:
			return to
		want = ride
	goal = to
	return want.interact_at(p)


## The nearest one that saves some time, and that nobody else is nearer to.
func _best(p: ForgePlayer, to: Vector3) -> Vehicle:
	var metres := flat(p.global_position, to)
	if metres < FAR * (0.6 if want else 1.0):
		return null
	var best: Vehicle = null
	var bd := REACH
	var now := Time.get_ticks_msec()
	for v in p.level.vehicles:
		if not is_instance_valid(v) or v is Exoframe or v.wrecked or v.driver() or v.hp < v.max_hp() * WORRY * 1.5 or v.velocity.length() > 1.5 or now < int(_skip.get(v, 0)) or v.free_seat(p) != 0:
			continue
		var d := flat(v.global_position, p.global_position) * (0.7 if v == want else 1.0)
		if d > bd or d / ON_FOOT + flat(v.global_position, to) / PACE + 4.0 > metres / ON_FOOT or v.water() > 0.3:
			continue
		if is_instance_valid(v.booked) and v.booked != p and _still_wants(v.booked, v) and flat(v.booked.global_position, v.global_position) < d:
			continue
		bd = d
		best = v
	if best:
		best.booked = p
	return best


static func _still_wants(p: ForgePlayer, v: Vehicle) -> bool:
	return not p.dead and p.brain is BotBrain and (p.brain as BotBrain).driver.want == v


## A friend has one with a place in it, and stands there: it comes along.
func _mates(p: ForgePlayer) -> Vehicle:
	if p.level == null or not (brain is CompanionBrain or BotBrain._royale()):
		return null
	for v in p.level.vehicles:
		if is_instance_valid(v) and not v.wrecked and v.driver() and v.driver() != p and not Combat.hostile(v.driver(), p) \
				and v.velocity.length() < 4.0 and v.global_position.distance_to(p.global_position) < REACH and v.free_seat(p) > 0 and Time.get_ticks_msec() >= int(_skip.get(v, 0)):
			return v
	return null


## In reach of it: in they get.
func board(p: ForgePlayer) -> bool:
	if not is_instance_valid(want) or p.ride.on or want.free_seat(p) < 0:
		want = null
		return false
	var by := want.interact_at(p)
	if flat(by, p.global_position) > 2.2 or absf(by.y - p.global_position.y) > 1.8 or want.velocity.length() > 5.0:
		return false
	want.interact(p)
	want = null
	if p.ride.on == null:
		return false
	path = PackedVector3Array()
	at = 0
	_t = 0.0
	_tries = 0
	_alone = 0.0
	_slow = 0.0
	_back = 0.0
	_since = Vector3.INF
	_hp = p.hp
	_wait = WAIT if p.ride.drives() and _waits_for(p) else 0.0
	return true


## The last steps to it, as the crow flies. INF: not yet.
func last_steps(p: ForgePlayer) -> Vector3:
	if not is_instance_valid(want):
		return Vector3.INF
	var by := want.interact_at(p)
	return by if flat(by, p.global_position) < 5.0 and Combat.line_clear(p.get_world_3d().direct_space_state, p.global_position + Vector3.UP * 0.7, by + Vector3.UP * 0.7, [p]) else Vector3.INF


func _waits_for(p: ForgePlayer) -> bool:
	var v := p.ride.on
	if v == null or not v.riders.has(null):
		return false
	for q: Node in p.get_tree().get_nodes_in_group("combatant"):
		var n := q as ForgePlayer
		if n and n != p and not n.dead and not n.down and n.team == p.team and n.ride.on == null and not Combat.hostile(p, n) and n.global_position.distance_to(p.global_position) < REACH:
			return true
	return false


# ------------------------------------------------------------------ in a seat

## true: that's all it does this time. false: it has its hands free, and BotBrain shoots.
func tick(p: ForgePlayer, input: ActorInput, real: float) -> bool:
	var v := p.ride.on
	want = null
	if not p.ride.drives():
		return _beside_the_driver(p, v, input, real)
	_t -= real
	_wait -= real
	if _wait > 0.0 and _waits_for(p) and p.hp >= _hp - 5.0:
		input.set_held("jump", true)
		input.commit()
		return true
	if _t <= 0.0:
		_t = randf_range(3.0, 4.0)
		_plan(p, v)
	var gets_out := _had_enough(p, v)
	if gets_out or path.size() - at < 2 or flat(v.global_position, path[path.size() - 1]) < THERE:
		if absf(v.speed) < 4.0:
			_out(p, v, 60.0 if gets_out else 7.0)
		else:
			input.move = Vector2(0, 1.0 if v.speed > 0.0 else -1.0)
		input.commit()
		return true
	_steer(p, v, input, real)
	input.commit()
	return true


func _beside_the_driver(p: ForgePlayer, v: Vehicle, input: ActorInput, real: float) -> bool:
	_alone = _alone + real if v.driver() == null else 0.0
	if (_alone > 1.2 or v.hp < v.max_hp() * Vehicle.BURNS * 1.2) and v.velocity.length() < 7.0:
		_out(p, v, 12.0)
	elif p.ride.shoots():
		return false
	input.commit()
	return true


func _out(p: ForgePlayer, v: Vehicle, secs: float) -> void:
	_skip[v] = Time.get_ticks_msec() + int(secs * 1000.0)
	p.ride.leave()
	path = PackedVector3Array()
	goal = Vector3.INF
	brain.start_over()


## It's about to go up, or somebody who can be fought has hit them.
func _had_enough(p: ForgePlayer, v: Vehicle) -> bool:
	if v.hp < v.max_hp() * WORRY:
		return true
	var g := BotBrain._royale()
	var foe := brain.target                                        # no cast: they can be gone altogether (Decoy)
	return p.hp < _hp - 20.0 and is_instance_valid(foe) and brain._seen_t > 0.0 and foe.global_position.distance_to(p.global_position) < 45.0 and RoyaleBots.armed(p) and not (g and g.bots.late(p))


func _plan(p: ForgePlayer, v: Vehicle) -> void:
	var g := BotBrain._royale()
	if g:
		goal = g.bots.on_wheels(p, goal)
	path = v.level.drive_map().way(v.global_position, goal) if goal != Vector3.INF else PackedVector3Array()
	at = 0


func _steer(p: ForgePlayer, v: Vehicle, input: ActorInput, real: float) -> void:
	var map := v.level.drive_map()
	var here := v.global_position
	while at < path.size() - 1 and flat(path[at + 1], here) <= flat(path[at], here):
		at += 1
	var ahead := clampf(absf(v.speed) * 0.7, 5.0, 18.0)
	var k := at
	while k < path.size() - 1 and flat(path[k], here) < ahead:
		k += 1
	while k > at + 1 and not map.clear(here, path[k]):
		k -= 1
	var to := path[k] - here
	var err := wrapf(atan2(-to.x, -to.z) - v.heading, -PI, PI)            # more than nothing is left
	var bend := absf(err)
	for j in range(k, mini(k + 7, path.size() - 2), 2):                   # and what comes after that
		var on := path[j + 2] - path[j]
		bend = maxf(bend, absf(wrapf(atan2(-on.x, -on.z) - atan2(-to.x, -to.z), -PI, PI)) * 0.75)
	var most := lerpf(minf(float(v.row.get("top", 25.0)) * 0.8, FAST), 6.5, clampf(bend / 1.1, 0.0, 1.0))
	if map.cost_at(path[k]) > 3.0:
		most = minf(most, 11.0)
	most = minf(most, 4.0 + sqrt(12.0 * maxf(flat(here, path[path.size() - 1]) - THERE, 0.0)))
	var foe := brain.target                                                 # somebody in the way, and nothing between: over them
	if brain.difficulty > 0 and is_instance_valid(foe) and brain._seen_t > 0.0:
		var t := foe.global_position - here
		var off := wrapf(atan2(-t.x, -t.z) - v.heading, -PI, PI)
		if absf(off) < 0.4 and flat(foe.global_position, here) < 26.0 and absf(t.y) < 2.5 and map.clear(here, foe.global_position):
			err = off
			most = FAST
	var x := -err / 0.42
	# whatever isn't on the map: trees, wrecks, others
	var side := Vector3(cos(v.heading), 0, -sin(v.heading))
	var fwd := v.forward()
	var half := v.size() * 0.5
	var reach := maxf(absf(v.speed) * 0.8, 4.5)
	var shut := [0.0, 0.0]
	var space := v.get_world_3d().direct_space_state
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var from := here + v.basis.y * 0.75 + fwd * half.z * 0.8 + side * s * half.x
		var hit := Combat.ray(space, from, from + (fwd + side * s * 0.1).normalized() * reach + Vector3.UP * reach * maxf(v.basis.z.y * -1.0, 0.0), [v, v.hull, p], Layers.WORLD | Layers.VEHICLE)
		if not hit.is_empty() and (hit.normal as Vector3).y < 0.55:
			shut[i] = 1.0 - from.distance_to(hit.position) / reach
	x += (shut[0] - shut[1]) * 2.4 + (signf(x) * 0.8 if shut[0] > 0.3 and shut[1] > 0.3 else 0.0)
	if maxf(shut[0], shut[1]) > 0.35:
		most = minf(most, 7.0)
	# --- it doesn't get on: back a bit, the other way round
	if _since == Vector3.INF or flat(_since, here) > 9.0:
		_since = here
		_tries = 0
	_slow = _slow + real if absf(v.speed) < 1.2 and _back <= 0.0 else 0.0
	if _slow > 1.0:
		_slow = 0.0
		_back = 1.0 + 0.25 * _tries
		_tries += 1
		if _tries > 5:
			_out(p, v, 90.0)
			return
	_back -= real
	if _back > 0.0:
		input.move = Vector2(signf(err) if absf(err) > 0.1 else (-1.0 if shut[0] > shut[1] else 1.0), 1.0)
		return
	input.move = Vector2(clampf(x, -1.0, 1.0), -1.0 if v.speed < most else (0.7 if v.speed > most + 2.5 else 0.0))


# ------------------------------------------------------------------ out of sight (FarPlay)

## So many seconds further on, by numbers. The driver moves all of them.
func far(p: ForgePlayer, dt: float) -> void:
	var v := p.ride.on
	if not p.ride.drives():
		if v.driver() == null:
			_out(p, v, 12.0)
		return
	_wait -= dt
	if _wait > 0.0 and _waits_for(p):
		return
	_t -= dt
	if _t <= 0.0:
		_t = randf_range(4.0, 6.0)
		_plan(p, v)
	if path.is_empty() or v.hp < v.max_hp() * WORRY or flat(v.global_position, path[path.size() - 1]) < THERE:
		_out(p, v, 7.0)
		return
	var metres := minf(PACE, float(v.row.get("top", 25.0)) * 0.6) * dt
	var here := v.global_position
	while metres > 0.0 and at < path.size():
		var to := path[at] - here
		var d := to.length()
		if d > 0.3:
			v.heading = atan2(-to.x, -to.z)
		if d > metres:
			here += to / d * metres
			break
		here = path[at]
		metres -= d
		at += 1
	v.slide_to(here)
	if at >= path.size():
		_out(p, v, 7.0)
