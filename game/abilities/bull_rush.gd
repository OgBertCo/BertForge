extends AbilityBase
## Pip: a shoulder charge along the way you face. Anyone hostile in the path is hit once,
## hurled ahead and stunned; Pip takes half damage while charging. The cooldown starts when it ends.

const SPEED := 24.0
var _hit := {}
var _dir := Vector3.FORWARD


func use() -> void:
	if not ready_to_use():
		return
	_dir = -player.global_basis.z
	_dir.y = 0.0
	_dir = _dir.normalized()
	_hit.clear()
	start_active()
	player.momentum = true
	player.sliding = false
	Sfx.play_at("dash", player.global_position, 3.0)
	Game.shake(0.2, player)


func tick(_real: float) -> void:
	if active_left <= 0.0:
		return
	player.velocity.x = _dir.x * SPEED
	player.velocity.z = _dir.z * SPEED
	var c: Vector3 = player.global_position + _dir * 0.9
	for e in player.get_tree().get_nodes_in_group("combatant"):
		if e == player or _hit.has(e) or not Combat.hostile(player, e):
			continue
		if not e.has_method("is_alive") or not e.is_alive():
			continue
		var to: Vector3 = (e as Node3D).global_position - c
		to.y = 0.0
		if to.length() > 1.7:
			continue
		_hit[e] = true
		var r := Combat.apply(e, {"amount": float(row.get("damage", 45.0)) * float(player.profile.get("melee", 1.0)),
			"point": (e as Node3D).global_position + Vector3.UP, "dir": _dir, "source": player, "kind": "heavy",
			"launch": _dir * 14.0 + Vector3.UP * 6.0, "stun": 0.9})
		player.report_hit(e, r)
		Sfx.play_at("slam", (e as Node3D).global_position, 2.0)
		Game.hitstop(0.05, player)
		Game.shake(0.35, player)


func damage_taken_mult() -> float:
	return 0.5 if active_left > 0.0 else 1.0


func _on_active_end() -> void:
	player.velocity.x *= 0.35
	player.velocity.z *= 0.35
	start_cooldown()
