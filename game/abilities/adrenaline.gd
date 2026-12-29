extends AbilityBase
## Nova: six seconds of speed and damage, with a quick heal.


func use() -> void:
	if not ready_to_use():
		return
	start_active()
	player.heal(20.0)
	Sfx.by(player, "heal")
	Game.shake(0.1, player)


func move_mult() -> float:
	return 1.25 if active_left > 0.0 else 1.0


func damage_mult_vs(_t: Node) -> float:
	return 1.3 if active_left > 0.0 else 1.0
