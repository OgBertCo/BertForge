extends AbilityBase
## Juniper (passive): jumping at an enemy throws a stun punch instead of the kick: 30 damage,
## stuns organics 1 s, synthetics 5 s (bosses included). Wall kicks still work.


func on_enemy_kick(enemy: Node) -> bool:
	var e := enemy as Node3D
	var dir := (e.global_position - player.global_position)
	dir.y = 0
	dir = dir.normalized()
	var synth := str(enemy.get("material")) != "organic"
	var r := Combat.apply(enemy, {"amount": 30.0 * float(player.profile.get("melee", 1.0)), "point": e.global_position + Vector3.UP * 1.4,
		"dir": dir, "source": player, "kind": "melee", "launch": dir * 4.0, "stun": 5.0 if synth else 1.0})
	player.report_hit(enemy, r)
	player.velocity = -dir * 4.0 + Vector3.UP * 3.0
	Sfx.play_at("punch", e.global_position + Vector3.UP, 4.0)
	Game.hitstop(0.08, player)
	Game.shake(0.4, player)
	return true


func info() -> Dictionary:
	return {"ready": true}
