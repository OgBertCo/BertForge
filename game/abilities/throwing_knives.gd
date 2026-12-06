extends AbilityBase
## Silas: three knives at whoever is within 24 m and 32 degrees of the crosshair, nearest first.
## Organics bleed 5/s for 5 s; synthetics get shocked (stunned) 1.2 s.

const ROW := {"speed": 40.0, "homing": 7.0, "color": "#e8e8ff", "size": 0.06, "life": 1.5, "kind": "bullet", "bleed": 5.0}


func use() -> void:
	if not ready_to_use():
		return
	var t: Transform3D = player.aim_transform()
	var fwd := -t.basis.z
	var origin: Vector3 = player.head.global_position
	var found := []
	for c in player.get_tree().get_nodes_in_group("combatant"):
		if c == player or not c.has_method("is_alive") or not c.is_alive() or not Combat.hostile(player, c):
			continue
		var tp: Vector3 = c.aim_point() if c.has_method("aim_point") else (c as Node3D).global_position
		var to := tp - origin
		if to.length() > 24.0 or rad_to_deg(fwd.angle_to(to)) > 32.0:
			continue
		if not Combat.line_clear(player.get_world_3d().direct_space_state, origin, tp, [player, c]):
			continue
		found.append([to.length(), c])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in 3:
		var dir := fwd
		var target: Node3D = null
		if not found.is_empty():
			target = found[i % found.size()][1]
			dir = ((target.aim_point() if target.has_method("aim_point") else target.global_position) - origin).normalized()
		else:
			dir = fwd.rotated(Vector3.UP, (i - 1) * 0.08)
		var row2 := ROW.duplicate()
		if target and str(target.get("material")) != "organic":
			row2.erase("bleed")
			row2["stun"] = 1.2
		var p := Projectile.spawn(player, origin + dir * 0.5 + Vector3.DOWN * 0.1, dir, row2, player, 18.0)
		p.homing_target = target
	Sfx.play_at("swing", origin)
	start_cooldown()
