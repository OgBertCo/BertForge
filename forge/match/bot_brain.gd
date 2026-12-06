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

var difficulty := 1
var enabled := true
var target: Node3D
var _seen_t := 0.0
var _react := 0.0
var _path := PackedVector3Array()
var _path_i := 0
var _repath := 0.0
var _goal := Vector3.ZERO
var _strafe := 1.0
var _strafe_t := 0.0
var _jump_t := 0.0
var _stuck_t := 0.0
var _last_pos := Vector3.ZERO
var _err := Vector2.ZERO
var _err_t := 0.0
var _scan := 0.0
var _fire_hold := 0.0
var _pause := 0.0
var _aim := Vector3.INF          # where the bot thinks the target is (trails the real one)


func skill() -> Dictionary:
	return SKILL[clampi(difficulty, 0, 2)]


func _skill() -> Dictionary:
	return skill()


func think(input: ActorInput, real: float) -> void:
	var p := body as ForgePlayer
	for b in ActorInput.BUTTONS:
		input.set_held(b, false)
	input.move = Vector2.ZERO
	input.look = Vector2.ZERO
	if not enabled or p == null or p.dead or p.level == null:
		input.commit()
		return
	var sk := _skill()
	_scan -= real
	if _scan <= 0.0:
		_scan = 0.2
		_pick_target(p)
	var fighting := target != null and is_instance_valid(target) and _seen_t > 0.0
	_seen_t -= real
	# --- where to go
	_repath -= real
	if _repath <= 0.0 or _path.is_empty():
		_repath = 0.8
		_goal = _choose_goal(p, fighting)
		_path = p.level.find_path(p.global_position, _goal)
		_path_i = 0
	while _path_i < _path.size() and Vector2(_path[_path_i].x - p.global_position.x, _path[_path_i].z - p.global_position.z).length() < 1.0:
		_path_i += 1
	var move_dir := Vector3.ZERO
	if _path_i < _path.size():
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
		if melee and dist > 10.0 and _has_gun(p):
			input.tap("weapon_next")
		elif not melee and dist < 3.0 and p.weapons.owned.has(p.weapons.signature) and p.weapons.is_melee_key(p.weapons.signature):
			input.tap("weapon_prev")
		var right := p.global_basis.x
		var fwd := -p.global_basis.z
		var desired := move_dir * (0.4 if not melee else 1.0) + right * _strafe * 0.8
		if not melee and dist < 6.0:
			desired -= fwd * 0.6
		move_dir = desired.normalized() if desired.length() > 0.1 else Vector3.ZERO
		if _react <= 0.0 and absf(wrapf(want_yaw - p.yaw, -PI, PI)) < 0.25:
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
			input.set_held("ability_%d" % (slot + 1), true)
		_jump_t -= real
		if _jump_t <= 0.0 and randf() < 0.02:
			_jump_t = 1.2
			input.set_held("jump", true)
	else:
		_react = float(sk.reaction)
		_aim = Vector3.INF
		if move_dir.length() > 0.1:
			want_yaw = atan2(-move_dir.x, -move_dir.z)
		input.set_held("sprint", true)
	if p.weapons.mag("r") <= 0 and not p.weapons.is_melee():
		input.set_held("reload", true)
	# --- turn toward want (limited turn rate)
	var dy := wrapf(want_yaw - p.yaw, -PI, PI)
	var dp := want_pitch - p.pitch
	var turn := float(sk.turn) * real
	input.look = Vector2(-clampf(dy, -turn, turn), -clampf(dp, -turn, turn))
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


func _has_gun(p: ForgePlayer) -> bool:
	for k in p.weapons.owned:
		if not p.weapons.is_melee_key(k):
			return true
	return false


func _pick_target(p: ForgePlayer) -> void:
	var best: Node3D = null
	var bd := 60.0
	var space := p.get_world_3d().direct_space_state
	for c in p.get_tree().get_nodes_in_group("combatant"):
		if c == p or not c.has_method("is_alive") or not c.is_alive() or not Combat.hostile(p, c):
			continue
		var n := c as Node3D
		var tp: Vector3 = c.aim_point() if c.has_method("aim_point") else n.global_position + Vector3.UP
		var d := tp.distance_to(p.head.global_position)
		if d < bd and Combat.line_clear(space, p.head.global_position, tp, [p, c]):
			if c.get("kit") != null and c.kit.hides_player() and d > 1.3:
				continue
			bd = d
			best = n
	if best:
		if best != target:
			_react = float(_skill().reaction)
			_aim = Vector3.INF
		target = best
		_seen_t = 1.5


func _choose_goal(p: ForgePlayer, fighting: bool) -> Vector3:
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
