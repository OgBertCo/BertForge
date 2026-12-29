extends AbilityBase
## Bert: he goes over like a barrel, and whoever is in the way goes over with him: hurt, thrown up and stunned. The more he has had,
## the further he rolls.

const SPEED := 11.0
var _hit := {}
var _dir := Vector3.FORWARD


func use() -> void:
	if not ready_to_use() or player.hands_busy() or player.rolling:
		return
	var m: Vector2 = player.input.move
	_dir = player.global_basis * (Vector3(m.x, 0, m.y) if m.length() > 0.2 else Vector3.FORWARD)
	_dir.y = 0.0
	_dir = _dir.normalized()
	_hit.clear()
	start_active()
	active_left *= 1.0 + 0.6 * player.tipsy.level
	player.sliding = false
	player.start_roll(_dir, active_left, SPEED, 0.45)


func tick(_real: float) -> void:
	if active_left <= 0.0:
		return
	if not player.rolling:             # something has stopped him
		active_left = 0.0
		_on_active_end()
		return
	for e in player.get_tree().get_nodes_in_group("combatant"):
		if e == player or _hit.has(e) or not Combat.hostile(player, e) or not e.has_method("is_alive") or not e.is_alive():
			continue
		var to: Vector3 = (e as Node3D).global_position - player.global_position - _dir * 0.5
		if absf(to.y) > 1.6 or Vector2(to.x, to.z).length() > 1.5:
			continue
		_hit[e] = true
		var r := Combat.apply(e, {"amount": float(row.get("damage", 32.0)) * float(player.profile.get("melee", 1.0)) * (1.0 + player.tipsy.level),
			"point": (e as Node3D).global_position + Vector3.UP * 0.4, "dir": _dir, "source": player, "kind": "heavy",
			"launch": _dir * 4.0 + Vector3.UP * 7.0, "stun": 1.1})
		player.report_hit(e, r)
		Sfx.play_at("slam", (e as Node3D).global_position, 0.0)
		Game.hitstop(0.04, player)
		Game.shake(0.3, player)
