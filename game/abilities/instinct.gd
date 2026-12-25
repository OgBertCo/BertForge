extends AbilityBase
## Pip (passive): every 12 s a pulse marks every enemy within 40 m through walls for 3 s.


func tick(_real: float) -> void:
	if cooldown_left > 0.0 or not player.is_inside_tree():
		return
	start_cooldown()
	var n := 0
	for e in player.get_tree().get_nodes_in_group("enemy"):
		var en := e as Node3D
		if en.global_position.distance_to(player.global_position) > 40.0:
			continue
		var l := Label3D.new()
		l.text = "<>"
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.fixed_size = true
		l.pixel_size = 0.0025
		l.font_size = 40
		l.outline_size = 8
		l.modulate = Color(1, 0.35, 0.25)
		l.position = Vector3.UP * 2.3
		en.add_child(l)
		var tw := l.create_tween()           # the label's own, so it ends with the enemy
		tw.tween_interval(3.0)
		tw.tween_callback(l.queue_free)
		n += 1
	if n > 0:
		Sfx.play("beep", -8.0)


func info() -> Dictionary:
	return {"ready": cooldown_left <= 0.5}
