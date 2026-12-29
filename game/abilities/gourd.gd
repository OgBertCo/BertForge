extends AbilityBase
## Bert: a pull from the gourd. Every one heals a little and makes him drunker (Tipsy), five cups at the most. Being drunk does
## nothing for his aim or his walk, but his other moves live off it, and his fists most of all (drunken_fist.gd).


static func cups(who: Node3D) -> float:
	return who.tipsy.level * 5.0


func use() -> void:
	if not ready_to_use() or player.hands_busy() or player.rolling or player.weapons.holding > 0.0:
		return
	start_active()
	player.weapons.take(row, active_left)
	Sfx.play_at("drink", player.global_position + Vector3.UP * 1.5, 1.0)


func _on_active_end() -> void:
	start_cooldown()
	if player.dead:
		return
	player.tipsy.drink(float(row.get("drink", 0.2)))
	player.hp = minf(player.hp + float(row.get("heal", 8.0)), player.max_hp)
	if cups(player) > 2.5:
		Sfx.play_at("burp", player.global_position + Vector3.UP * 1.5, 0.0)


func move_mult() -> float:
	return 0.7 if active_left > 0.0 else 1.0


func info() -> Dictionary:
	return {"stacks": ceili(cups(player) - 0.05)}
