extends AbilityBase
## Orbit: a quick smoke. He lights one, and is a good deal better by the time he has breathed out. His hands are busy for as long as it takes.


func use() -> void:
	if not ready_to_use() or player.hands_busy() or player.rolling or player.weapons.holding > 0.0:
		return
	start_active()
	player.weapons.take(row, active_left)
	Sfx.play_at("lighter", player.global_position + Vector3.UP * 1.5, 0.0)


func tick(real: float) -> void:
	if active_left > 0.0 and not player.dead:
		player.heal(float(row.get("heal", 45.0)) * minf(real, active_left) / float(row.get("active", 1.7)))


func _on_active_end() -> void:
	start_cooldown()
	if player.dead:
		return
	var from: Vector3 = player.head.global_transform * Vector3(0.0, -0.12, -0.35)
	var dir: Vector3 = -player.head.global_basis.z
	var lips := from                       # everybody else sees it come out of his mouth
	if player.body_model and player.body_model.parts.has("head"):
		lips = (player.body_model.parts.head as Node3D).global_transform * player.body_model.mouth()
	Fx.smoke(player, from if player.is_local and player.camera_mode == "fp" else lips, dir, 9, 0.24, 1.5)
	Sfx.play_at("exhale", from, 0.0)
	if PlayScene.here:
		PlayScene.here.send_built("smoke", [lips, dir, 9, 0.24, 1.5])


func bot_would(_far: float) -> bool:
	return player.hp < player.max_hp * 0.7


func move_mult() -> float:
	return 0.8 if active_left > 0.0 else 1.0
