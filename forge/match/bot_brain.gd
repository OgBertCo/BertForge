class_name BotBrain
extends ActorBrain
## Arena bot: drives a ForgePlayer through the same ActorInput a human uses. Picks the nearest
## visible hostile, paths along the level graph (to enemies, pickups when hurt, or roaming
## between spawns), strafes and jumps in fights, aims with reaction time and error by skill,
## reloads, swaps between melee and guns by range, and fires abilities now and then.

## reaction: s before the first shot at a newly seen target. aim_error: rad of wobble.
## lag: s the aim trails a moving target (strafing beats it). turn: rad/s. taps: trigger pulls
## per second (semi-auto and melee). burst / pause: chance to fire an auto burst / s between
## bursts. ability: use rate. damage: scales everything the bot deals (ForgePlayer.damage_scale).
const SKILL := [
	{"reaction": 0.85, "aim_error": 0.14, "lag": 0.35, "turn": 2.4, "taps": 1.8, "burst": 0.4, "pause": 0.9, "ability": 0.02, "damage": 0.45},
	{"reaction": 0.5, "aim_error": 0.08, "lag": 0.15, "turn": 4.2, "taps": 3.0, "burst": 0.65, "pause": 0.45, "ability": 0.05, "damage": 0.75},
	{"reaction": 0.3, "aim_error": 0.055, "lag": 0.11, "turn": 6.0, "taps": 4.5, "burst": 0.75, "pause": 0.35, "ability": 0.1, "damage": 0.65},
]

const WAYS := GridLevel.CLIMB | GridLevel.SWIM | GridLevel.RIDE | GridLevel.ZIP      # what they can get along by

var difficulty := 1
var enabled := true
var repath_every := 0.8
var eager := 0.4                  # with a gun in a fight: how much it goes for its goal rather than dodging about
var target: Node3D
var driver := BotDriver.new(self) # what it does with a vehicle (§4.14)
var _seen_t := 0.0
var _react := 0.0
var _path := PackedVector3Array()
var _path_i := 0


## The next few points of its way.
func way_ahead() -> PackedVector3Array:
	return _path.slice(_path_i, mini(_path_i + 3, _path.size())) if _path_i < _path.size() else PackedVector3Array()


var _repath := 0.0
var _goal := Vector3.ZERO
var waves: WaveBot               # in a game of waves: what it does with its points and between two fights
var _strafe := 1.0
var _strafe_t := 0.0
var _jump_t := 0.0
var _stuck_t := 0.0
var _last_pos := Vector3.ZERO
var _since := Vector3.INF        # where they've wanted to get away from for...
var _want_t := 0.0               # ...so long
var _tries := 0
var _round := 1.0                # on which side they try to get round what's in the way
var _round_t := 0.0
var _err := Vector2.ZERO
var _err_t := 0.0
var _scan := 0.0
var _fire_hold := 0.0
var _pause := 0.0
var _swap_t := 0.0               # not another weapon again before that has passed
var _down := Vector3.INF         # on a roof: where to go to get off it
var _aim := Vector3.INF          # where the bot thinks the target is (trails the real one)


func _init() -> void:
	dives = false


func skill() -> Dictionary:
	return SKILL[clampi(difficulty, 0, 2)]


func _skill() -> Dictionary:
	return skill()


func think(input: ActorInput, real: float) -> void:
	var p := body as ForgePlayer
	input.let_go()
	if not enabled or p == null or p.dead or p.level == null:
		input.commit()
		return
	if p.dive.how != SkyDive.NONE:
		if _royale():
			_royale().bots.steer(p, input, real)
		input.commit()
		return
	var sk := _skill()
	_scan -= real
	if _scan <= 0.0:
		_scan = 0.2
		_pick_target(p)
	if not is_instance_valid(target):          # it can be gone altogether (Decoy), and nobody should be handed that
		target = null
	var fighting := target != null and _seen_t > 0.0
	_seen_t -= real
	if waves:
		waves.use(p)
	var rides := p.ride.on != null
	if rides:
		_path = PackedVector3Array()
		_tries = 0
		if driver.tick(p, input, real):
			return
	elif driver.want and not fighting and p.is_on_floor() and driver.board(p):
		input.commit()
		return
	# --- where to go
	_repath -= real
	if (_repath <= 0.0 or (_path.is_empty() and _goal != Vector3.INF and _repath < repath_every - 0.25)) and not p.hangs() and not rides:      # no way there: not every tick, it looks everywhere for one
		_repath = repath_every * randf_range(0.85, 1.15)        # not all of them in the same tick
		_goal = _choose_goal(p, fighting)
		if not fighting:
			_goal = driver.toward(p, _goal)
		_path = p.level.find_path(p.global_position, p.level.leg(p.global_position, _goal), WAYS | (GridLevel.HOOK if p.grapple.how != "none" else 0)) if _goal != Vector3.INF else PackedVector3Array()
		_path_i = 0
		_down = p.level.open_near(p.global_position) if _royale() and p.is_on_floor() and p.level.on_roof(p.global_position) else Vector3.INF
	var lift := Elevator.on_path(p.level, _path, _path_i)
	if not lift.is_empty() and (lift.el as Elevator).done(p, lift.to):
		_path_i = lift.after
		lift = {}
	var close := 0.5 if p.level.elevator_at(p.global_position) else 1.0      # in an elevator they go by the door, not the wall beside it
	while lift.is_empty() and _path_i < _path.size() and Vector2(_path[_path_i].x - p.global_position.x, _path[_path_i].z - p.global_position.z).length() < close:
		_path_i += 1
	_take_line(p)
	var move_dir := Vector3.ZERO
	if _down != Vector3.INF and not p.level.on_roof(p.global_position):
		_down = Vector3.INF
		_repath = 0.0
	var straight := _down if _down != Vector3.INF else _straight(p)
	if straight != Vector3.INF:
		move_dir = straight - p.global_position
		move_dir.y = 0
		move_dir = move_dir.normalized() if move_dir.length() > 0.35 else Vector3.ZERO
	elif not lift.is_empty():
		var to := (lift.el as Elevator).lead(p, lift.from, lift.to)
		if to != Vector3.INF:
			move_dir = to - p.global_position
			move_dir.y = 0
			move_dir = move_dir.normalized()
	elif _path_i < _path.size():
		move_dir = _path[_path_i] - p.global_position
		move_dir.y = 0
		move_dir = move_dir.normalized()
	# --- aim
	var want_yaw := p.yaw
	var want_pitch := 0.0
	if fighting:
		_react -= real
		var tp: Vector3 = target.aim_point() if target.has_method("aim_point") else target.global_position + Vector3.UP
		if _aim == Vector3.INF or _aim.distance_to(tp) > 6.0:
			_aim = tp
		_aim = _aim.lerp(tp, 1.0 - exp(-real / maxf(float(sk.lag), 0.01)))
		var to := _aim - p.head.global_position
		_err_t -= real
		if _err_t <= 0.0:
			_err_t = randf_range(0.3, 0.8)
			_err = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * float(sk.aim_error)
		want_yaw = atan2(-to.x, -to.z) + _err.x
		want_pitch = atan2(to.y, Vector2(to.x, to.z).length()) + _err.y
		_strafe_t -= real
		if _strafe_t <= 0.0:
			_strafe_t = randf_range(0.5, 1.6)
			_strafe = [-1.0, 1.0, 0.0][randi() % 3]
		var dist := to.length()
		var melee := p.weapons.is_melee()
		_swap_t -= real
		var fits := melee or suits(p, p.weapons.right, dist)
		if p.weapons.belt:                          # it takes what's best for this distance, not the next one along
			if _swap_t <= 0.0 or not fits or p.weapons.is_aid():
				_swap_t = randf_range(1.5, 2.5)
				var best := FarPlay.best_gun(p, dist)
				if best != "" and best != p.weapons.right:
					p.weapons.to_hand(best)
		elif melee and dist > 10.0 and _has_gun(p):
			input.tap("weapon_next")
		elif not fits and _swap_t <= 0.0 and p.weapons.owned.keys().any(func(k: String) -> bool: return not p.weapons.is_melee_key(k) and suits(p, k, dist)):
			_swap_t = 0.25
			input.tap("weapon_next")
		elif not melee and dist < 3.0 and p.weapons.owned.has(p.weapons.signature) and p.weapons.is_melee_key(p.weapons.signature):
			input.tap("weapon_prev")
		var right := p.global_basis.x
		var fwd := -p.global_basis.z
		var desired := move_dir * (eager * _hurry(p) if not melee else 1.0) + right * _strafe * 0.8
		if not melee and dist < 6.0:
			desired -= fwd * 0.6
		move_dir = desired.normalized() if desired.length() > 0.1 else Vector3.ZERO
		if _react <= 0.0 and fits and absf(wrapf(want_yaw - p.yaw, -PI, PI)) < 0.25:
			var d := p.weapons.wr()
			if melee:
				if dist < 2.6:
					input.set_held("fire", randf() < float(sk.taps) * 1.5 * real)
			elif bool(d.get("auto", false)):
				# burst, then pause, then maybe another burst
				if _fire_hold > 0.0:
					_fire_hold -= real
					if _fire_hold <= 0.0:
						_pause = float(sk.pause) * randf_range(0.7, 1.3)
				elif _pause > 0.0:
					_pause -= real
				elif randf() < float(sk.burst):
					_fire_hold = randf_range(0.15, 0.5)
				else:
					_pause = float(sk.pause) * 0.5
				input.set_held("fire", _fire_hold > 0.0)
			else:
				input.set_held("fire", randf() < float(sk.taps) * real)
		if randf() < float(sk.ability) * real * 5.0:
			var slot := randi() % 3
			var a: AbilityBase = p.kit.slots[slot]
			if a and a.bot_would(p.global_position.distance_to(target.global_position)):
				input.set_held("ability_%d" % (slot + 1), true)
		_jump_t -= real
		if _jump_t <= 0.0 and not p.level.drops and randf() < 0.02:
			_jump_t = 1.2
			input.set_held("jump", true)
	else:
		_react = float(sk.reaction)
		_aim = Vector3.INF
		want_yaw = _calm(p, input, move_dir.length() > 0.1)
		if move_dir.length() > 0.1:
			want_yaw = atan2(-move_dir.x, -move_dir.z)
		else:
			move_dir = _aside(p)
	if _royale() and _royale().bots.tend(p, fighting):
		move_dir = Vector3.ZERO
	if p.climb.on:
		_on_ladder(p, input)
		return
	if p.hangs() or p.grapple.on or rides:       # along they go; nothing to do but look and shoot
		move_dir = Vector3.ZERO
		_stuck_t = 0.0
		input.set_held("jump", false)
		input.set_held("crouch", false)
	if p.swim.active:
		_in_water(p, input)
	if p.weapons.mag("r") <= 0 and not p.weapons.is_melee() and not p.weapons.is_aid():
		input.set_held("reload", true)
	# --- turn toward want (limited turn rate)
	var dy := wrapf(want_yaw - p.yaw, -PI, PI)
	var dp := want_pitch - p.pitch
	var turn := float(sk.turn) * real
	input.look = Vector2(-clampf(dy, -turn, turn), -clampf(dp, -turn, turn))
	move_dir = _round_it(p, move_dir, real, fighting)
	# --- not over an edge with nothing below
	if p.level.drops and straight == Vector3.INF and move_dir != Vector3.ZERO and p.is_on_floor() and Falls.edge_ahead(p, move_dir, 0.7 + p.hspeed() * 0.07):
		move_dir = Vector3.ZERO
	# --- move in body space
	var local := p.global_basis.inverse() * move_dir
	input.move = Vector2(local.x, local.z)
	# --- unstick: jump when blocked
	var moved := p.global_position.distance_to(_last_pos)
	_last_pos = p.global_position
	if move_dir.length() > 0.1 and moved < 0.02:
		_stuck_t += real
		if _stuck_t > 0.4:
			input.set_held("jump", true)
			_repath = 0.0
			_stuck_t = 0.0
	else:
		_stuck_t = 0.0
	input.commit()


## They want to go somewhere and don't get there: round whatever is in the way, now on one side of it and now on the other.
## And if nothing helps, they're put where they were going: nobody has anything from a bot that stands in a corner.
func _round_it(p: ForgePlayer, way: Vector3, real: float, fighting: bool) -> Vector3:
	_round_t -= real
	if _since == Vector3.INF or _since.distance_to(p.global_position) > 1.2:
		_since = p.global_position
		_want_t = 0.0
		_tries = 0 if _round_t <= 0.0 else _tries
	elif way != Vector3.ZERO and p.is_on_floor() or _tries > 0:
		_want_t += real
	if _want_t > 1.6:
		_want_t = 0.0
		_tries += 1
		_round = -_round
		_round_t = minf(0.4 + 0.2 * _tries, 1.2)
		_repath = 0.0
		if _tries > 6 and not fighting and _path_i < _path.size() and not p.puppet:
			p.global_position = _path[_path_i] + Vector3.UP * 0.05
			p.settle()
			_tries = 0
	return way.rotated(Vector3.UP, _round * 1.35) if _round_t > 0.0 else way


## Somewhere to go to as the crow flies, whatever the path graph knows. INF: nowhere like that.
func _straight(p: ForgePlayer) -> Vector3:
	if p.ride.on:
		return Vector3.INF
	if driver.want:
		return driver.last_steps(p)
	if _royale():
		return _royale().bots.last_steps(p)
	var f := _flags()                 # the last steps to a flag, or home with one
	if f == null:
		return Vector3.INF
	var to := f.goal_for(p)
	return to if to != Vector3.INF and Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length() < 3.6 and absf(to.y - p.global_position.y) < 1.0 \
		and Combat.line_clear(p.get_world_3d().direct_space_state, p.global_position + Vector3.UP * 0.5, to + Vector3.UP * 0.5, [p]) else Vector3.INF


## The game of flags being played, if it is one (§16.3).
static func _flags() -> FlagGame:
	return ArenaMatch.current.flags if ArenaMatch.current else null


## The last one standing, if that's what is being played (§16.5).
static func _royale() -> RoyaleGame:
	return ArenaMatch.current.royale if ArenaMatch.current else null


## How much more it wants to get on than to dodge about, in a fight.
func _hurry(p: ForgePlayer) -> float:
	return _flags().hurry(p) if _flags() else _royale().bots.hurry(p) if _royale() else 1.0


## Takes the zipline, or the grapple point, that the path goes by from here.
func _take_line(p: ForgePlayer) -> void:
	if _path_i >= _path.size() or p.hangs() or p.grapple.on or not p.is_on_floor() or p.hands_busy():
		return
	if _path_i + 1 < _path.size():                  # not quite there, but in reach: whoever comes from behind has the post in their way
		var next := p.level.zip_between(_path[_path_i], _path[_path_i + 1])
		if next and next.in_reach(p.global_position):
			_path_i += 1
			p.zip.grab(next)
			return
	if _path_i < 1:
		return
	var z := p.level.zip_between(_path[_path_i - 1], _path[_path_i])
	if z and z.in_reach(p.global_position):
		p.zip.grab(z)
		return
	var g := p.level.hook_between(_path[_path_i - 1], _path[_path_i]) if p.grapple.how != "none" else null
	if g and Combat.line_clear(p.get_world_3d().direct_space_state, p.head.global_position, g.global_position, [p]):
		p.grapple.hook(g)


## Up or down, whichever way the path goes on.
func _on_ladder(p: ForgePlayer, input: ActorInput) -> void:
	input.let_go()
	var i := _path_i
	if i + 1 < _path.size() and p.level.ladder_between(_path[i], _path[i + 1]) == p.climb.on:
		i += 1                      # it starts from the end of the ladder they've just left
	var next := _path[i].y if i < _path.size() else p.climb.on.top
	input.move = Vector2(0, -1.0 if next > p.global_position.y + 0.05 else 1.0)
	input.look = Vector2(0, p.pitch * 0.2)
	_stuck_t = 0.0
	input.commit()


## At the surface, or to the depth the path is at.
func _in_water(p: ForgePlayer, input: ActorInput) -> void:
	if _path_i >= _path.size():
		return
	var up := _path[_path_i].y - p.global_position.y
	if up > 0.5 and p.swim.under:
		input.set_held("jump", true)
	elif up < -0.7:
		input.set_held("crouch", true)


## Nobody to fight: how fast to go. Returns which way to look while standing still.
func _calm(p: ForgePlayer, input: ActorInput, _going: bool) -> float:
	input.set_held("sprint", true)
	return p.yaw


## Standing about: a step out of somebody's way, if need be.
func _aside(_p: ForgePlayer) -> Vector3:
	return Vector3.ZERO


## How much it wants this hostile in sight for a target, `d` away: the lowest wins, INF means not at all.
func _wants(p: ForgePlayer, n: Node3D, d: float) -> float:
	if _royale():
		return _royale().bots.wants(p, n, d)
	return d if d < 60.0 else INF


func _has_gun(p: ForgePlayer) -> bool:
	for k in p.weapons.owned:
		if not p.weapons.is_melee_key(k):
			return true
	return false


## Forgets where it was going and whom it was after: it's been somewhere else in the meantime (FarPlay).
func start_over() -> void:
	target = null
	_seen_t = 0.0
	_aim = Vector3.INF
	_path = PackedVector3Array()
	_path_i = 0
	_goal = Vector3.INF
	_repath = 0.0
	_scan = 0.0
	_stuck_t = 0.0
	_since = Vector3.INF
	_tries = 0
	_round_t = 0.0
	_down = Vector3.INF
	if body is Node3D:
		_last_pos = (body as Node3D).global_position


## A gun with something in it, and that wouldn't blow them up themselves at this distance.
func suits(p: ForgePlayer, key: String, dist: float) -> bool:
	var d := p.weapons.def_of(key)
	var shot: Dictionary = d.get("projectile", {})
	if float(shot.get("blast", 0.0)) > 0.0 and dist < float(shot.get("radius", 0.0)) + 1.0:
		return false
	return str(d.get("ammo", "")) == "" or int(p.weapons.mags.get(key + "|r", 0)) > 0 or int(p.weapons.reserve.get(str(d.ammo), 0)) > 0


func _pick_target(p: ForgePlayer) -> void:
	var best: Node3D = null
	var all := []
	var space := p.get_world_3d().direct_space_state
	var sky := Weather.here(p.get_tree())
	var foe := p.last_foe()
	for c in p.get_tree().get_nodes_in_group("combatant"):
		var n := c as Node3D
		if n == p or n != foe and n.global_position.distance_squared_to(p.global_position) > 4100.0:      # they'd have to be within 60 m
			continue
		if n is ForgePlayer and (n as ForgePlayer).away or not c.has_method("is_alive") or not c.is_alive() or not Combat.hostile(p, c):
			continue
		var tp: Vector3 = c.aim_point() if c.has_method("aim_point") else n.global_position + Vector3.UP
		var d := tp.distance_to(p.head.global_position)
		if sky and d > 60.0 * sky.sees(p.global_position, n.global_position):
			continue
		var want := _wants(p, n, d)
		if want < INF and not (d > 1.3 and c.get("kit") != null and c.kit.hides_player()):
			all.append([want, n, tp])
	# the one it wants most first, so that in a crowd it doesn't look for a clear line to everybody
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for x: Array in all:
		if Combat.line_clear(space, p.head.global_position, x[2], [p, x[1]]):
			best = x[1]
			break
	if best:
		if best != target:
			_react = float(_skill().reaction)
			_aim = Vector3.INF
		target = best
		_seen_t = 1.5


## Where to walk. Vector3.INF: nowhere.
func _choose_goal(p: ForgePlayer, fighting: bool) -> Vector3:
	var f := _flags()
	if f and (p.hp > p.max_hp * 0.35 or f.carried_by(PlayScene.id_of(p)) >= 0):
		return f.goal_for(p)
	if _royale():
		return _royale().bots.goal_for(p, self, fighting)
	if waves:
		var at := waves.goal_for(p, fighting)
		if at != Vector3.INF:
			return at
	if fighting:
		return target.global_position
	# hurt or out of ammo: go for a pickup
	var want := ""
	if p.hp < p.max_hp * 0.5:
		want = "health"
	elif not p.weapons.is_melee() and p.weapons.reserve_for("r") < 10:
		want = "ammo"
	var best := Vector3.INF
	var bd := INF
	for pk in p.get_tree().get_nodes_in_group("pickup"):
		var pu := pk as Pickup
		if not pu.visible or (want != "" and pu.kind != want and not (want == "ammo" and pu.kind == "weapon")):
			continue
		var d := pu.global_position.distance_to(p.global_position) * (0.6 if pu.kind == "weapon" else 1.0)
		if d < bd:
			bd = d
			best = pu.global_position
	if best != Vector3.INF and (want != "" or randf() < 0.5):
		return best
	# in missions (autoplay tests), head for the nearest hostile
	if p.level.data.mode() == "mission":
		var near := Vector3.INF
		for c in p.get_tree().get_nodes_in_group("enemy"):
			if c.is_alive() and (near == Vector3.INF or (c as Node3D).global_position.distance_to(p.global_position) < near.distance_to(p.global_position)):
				near = (c as Node3D).global_position
		if near != Vector3.INF:
			return near
		for x in p.get_tree().get_nodes_in_group("exit"):
			return (x as Node3D).global_position
	# otherwise roam toward a random spawn point / last known hostile
	var pts := p.level.spawn_points("SRB")
	if not pts.is_empty():
		return (pts[randi() % pts.size()] as Dictionary).pos
	return p.level.random_point_near(p.global_position, 12.0)
