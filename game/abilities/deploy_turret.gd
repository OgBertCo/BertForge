extends AbilityBase
## Juniper: drops a friendly sentry 1.5 m ahead that guns down hostiles for 20 s.


func use() -> void:
	if not ready_to_use():
		return
	var fwd: Vector3 = -player.global_basis.z
	fwd.y = 0
	var at: Vector3 = player.global_position + fwd.normalized() * 1.6 + Vector3.UP
	var hit := Combat.ray(player.get_world_3d().direct_space_state, at, at + Vector3.DOWN * 4.0, [player], Layers.WORLD)
	if not hit.is_empty():
		at = hit.position
	var t := DeployableTurret.new()
	t.owner_actor = player
	t.team = player.team
	t.life = float(row.get("active", 20.0))
	player.get_tree().current_scene.add_child(t)
	t.global_position = at
	t.rotation.y = player.rotation.y
	Sfx.play_at("spawn", at)
	start_active()
