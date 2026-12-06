extends AbilityBase
## Juniper: a hard-light barrier 2.5 m ahead that stops bullets for 8 s (or 300 damage).


func use() -> void:
	if not ready_to_use():
		return
	var fwd: Vector3 = -player.global_basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var b := ShieldWall.new()
	b.life = float(row.get("active", 8.0))
	player.get_tree().current_scene.add_child(b)
	b.global_position = player.global_position + fwd * 2.5
	b.rotation.y = player.rotation.y
	Sfx.play_at("shield", b.global_position)
	start_active()
