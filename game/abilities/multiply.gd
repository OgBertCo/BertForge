extends AbilityBase
## Orbit: it's what rabbits do. A puff of smoke, and there are three more of him, hopping round the place. Whoever is after him goes for
## them as well, and each goes off in the face of the first one to touch it. While the smoke hangs there nobody can tell which is the real one.


func use() -> void:
	if not ready_to_use() or player.hands_busy():
		return
	start_active()
	Decoy.put(player, int(row.get("count", 3)), float(row.get("life", 8.0)), float(row.get("damage", 25.0)) * float(player.profile.get("melee", 1.0)))
	var at: Vector3 = player.global_position + Vector3.UP * 0.7
	Fx.smoke(player, at, Vector3.UP, 20, 0.7, 3.2)
	Sfx.play_at("poof", at, 3.0)
	if PlayScene.here:
		PlayScene.here.send_built("smoke", [at, Vector3.UP, 20, 0.7, 3.2])


func hides_player() -> bool:
	return active_left > 0.0
