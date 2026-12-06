extends AbilityBase
## Silas (passive): with the blade out, rounds from the front 70 degrees may be deflected:
## 35% at rest, every round while guarding (4 gauge each), halved on the move.


func on_damaged(amount: float, from_pos: Vector3) -> float:
	if player.weapons == null or player.weapons.right != "blade":
		return amount
	var to := from_pos - player.global_position
	to.y = 0
	var fwd: Vector3 = -player.global_basis.z
	if to.length() < 0.1 or rad_to_deg(fwd.angle_to(to.normalized())) > 35.0:
		return amount
	var chance := 0.35
	if player.weapons.blocking and player.gauge >= 4.0:
		chance = 1.0
		player.gauge -= 4.0
	if player.hspeed() > 6.0:
		chance *= 0.5
	if randf() < chance:
		Sfx.play_at("blade_hit", player.global_position + Vector3.UP * 1.4)
		Fx.sparks(player, player.head.global_position + fwd * 0.6, fwd)
		return 0.0
	return amount


func info() -> Dictionary:
	var out: bool = player.weapons != null and player.weapons.right == "blade"
	return {"ready": out}
