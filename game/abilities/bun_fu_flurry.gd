extends AbilityBase
## Orbit: Bun-Fu Fury Flurry. For five seconds there's nothing in front of him but fists, and everybody in the cone gets ten of them a
## second. He can walk and turn meanwhile, but not hold anything. The last one is bigger. The key again ends it early.

const WIDE := 0.82             # cosine of half the cone
const BEAT := 0.1

var _beat := 0.0
var _n := 0
var _storm: FistStorm


func use() -> void:
	if active_left > 0.0:
		if active_left < float(row.get("active", 5.0)) - 0.5:
			active_left = 0.0
			_on_active_end()
		return
	if not ready_to_use() or player.hands_busy() or player.rolling or player.weapons.holding > 0.0:
		return
	start_active()
	_beat = 0.0
	_n = 0
	player.weapons.box(active_left)
	_storm = FistStorm.start(player, reach(), active_left)
	Sfx.play_at("kiai", player.global_position + Vector3.UP * 1.5, 0.0)
	if PlayScene.here:
		PlayScene.here.send_built("fists", [PlayScene.id_of(player), reach(), active_left])


func reach() -> float:
	return float(row.get("reach", 3.4))


func tick(real: float) -> void:
	if active_left <= 0.0:
		return
	if player.hands_busy():
		active_left = 0.0
		_on_active_end()
		return
	_beat -= real
	if _beat > 0.0:
		return
	_beat += BEAT
	_n += 1
	if player.weapons.viewmodel:
		player.weapons.viewmodel.melee_anim("jab" if _n % 2 == 0 else "cross", _n % 2, BEAT * 1.1)
	if _strike(float(row.get("damage", 7.0)), reach(), {"kind": "melee", "stun": 0.2, "light": true}) > 0:
		Sfx.play_at("punch", player.global_position + Vector3.UP - player.global_basis.z, -5.0)
	Game.shake(0.05, player)


## Everybody in the cone. Returns how many that was.
func _strike(amount: float, far: float, how: Dictionary, shove := 0.0) -> int:
	var from: Vector3 = player.head.global_position + Vector3.DOWN * 0.25
	var dir: Vector3 = -player.aim_transform().basis.z
	var hit := 0
	for e in player.get_tree().get_nodes_in_group("combatant"):
		if e == player or not Combat.hostile(player, e) or not e.has_method("is_alive") or not e.is_alive():
			continue
		var at: Vector3 = (e as Node3D).global_position + Vector3.UP * 1.0
		var to := at - from
		if to.length() > far or to.length() > 1.0 and to.normalized().dot(dir) < WIDE:
			continue
		if not Combat.line_clear(player.get_world_3d().direct_space_state, from, at, [player, e]):
			continue
		var flat := Vector3(to.x, 0, to.z).normalized()
		var point := at + Vector3(randf_range(-0.25, 0.25), randf_range(-0.4, 0.5), randf_range(-0.25, 0.25)) - flat * 0.3
		var r := Combat.apply(e, how.merged({"amount": amount * float(player.profile.get("melee", 1.0)), "point": point, "dir": flat, "source": player,
			"launch": flat * shove + Vector3.UP * shove * 0.4, "headshot_ok": false}))
		player.report_hit(e, r)
		hit += 1
	return hit


func _on_active_end() -> void:
	start_cooldown()
	player.weapons.let_go()
	if is_instance_valid(_storm):
		_storm.left = 0.0
	if player.dead:
		return
	FistStorm.finish(player, reach() + 0.4)
	if PlayScene.here:
		PlayScene.here.send_built("last_fist", [PlayScene.id_of(player), reach() + 0.4])
	if player.weapons.viewmodel:
		player.weapons.viewmodel.melee_anim("cross", 1, 0.3)
	var n := _strike(float(row.get("last", 45.0)), reach() + 0.8, {"kind": "heavy", "stun": 1.0}, 13.0)
	Sfx.play_at("slam", player.global_position, 2.0 if n > 0 else -6.0)
	Game.shake(0.5 if n > 0 else 0.2, player)
	if n > 0:
		Game.hitstop(0.07, player)


func bot_would(far: float) -> bool:
	return active_left <= 0.0 and far < reach() + 1.0


func move_mult() -> float:
	return 0.75 if active_left > 0.0 else 1.0
