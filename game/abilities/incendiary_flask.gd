extends AbilityBase
## Nova: a thrown flask (§6.11 liquid -> fire). It soaks everyone within 2.5 m for 15 s and leaves
## a 1.7 m puddle for 45 s; gunfire into a soaked target or the puddle sets it alight. Shoot the
## flask in the air for a 4 m fireball (up to 45 damage, knockback, ignites).

const ROW := {"speed": 17.0, "gravity": 13.0, "color": "#ff8a30", "size": 0.12, "life": 4.0, "shootable": true}


func use() -> void:
	if not ready_to_use():
		return
	var t: Transform3D = player.aim_transform()
	var dir := (-t.basis.z + Vector3.UP * 0.2).normalized()
	var p := Projectile.spawn(player, player.head.global_position + dir * 0.7, dir, ROW, player, 0.0)
	p.velocity += player.velocity * 0.4
	var me: Node3D = player
	p.on_impact = func(pos: Vector3, n: Vector3, target: Node) -> bool:
		_splash(me, pos + n * 0.05, target)
		return true
	p.on_shot = func(pos: Vector3) -> void: _fireball(me, pos)
	Sfx.play_at("swing", player.global_position)
	start_cooldown()


static func _splash(me: Node3D, pos: Vector3, direct: Node) -> void:
	Sfx.play_at("glass", pos, 2.0)
	Fx.burst(me, pos, Vector3.UP, Color(0.35, 0.28, 0.15), 18, 3.0, 0.06, 0.0, 12.0, 0.6)
	for c in me.get_tree().get_nodes_in_group("combatant") + me.get_tree().get_nodes_in_group("npc"):
		if (c as Node3D).global_position.distance_to(pos) < 2.5 and c != me:
			FireSystem.soak(c)
	if direct and direct != me:
		FireSystem.soak(direct)
	var floor_hit := Combat.ray(me.get_world_3d().direct_space_state, pos + Vector3.UP * 0.5, pos + Vector3.DOWN * 3.0, [], Layers.WORLD)
	if not floor_hit.is_empty():
		FireSystem.spawn_puddle(me, floor_hit.position + Vector3.UP * 0.02)


static func _fireball(me: Node3D, pos: Vector3) -> void:
	Sfx.play_at("explosion", pos, 4.0)
	Fx.explosion(me, pos, 4.0)
	for c in me.get_tree().get_nodes_in_group("combatant") + me.get_tree().get_nodes_in_group("npc") + me.get_tree().get_nodes_in_group("prop"):
		var n := c as Node3D
		var d := n.global_position.distance_to(pos)
		if d < 4.0 and n != me:
			var dir := (n.global_position - pos).normalized()
			var r := Combat.apply(n, {"amount": 45.0 * (1.0 - d / 5.0), "point": n.global_position + Vector3.UP, "dir": dir,
				"source": me, "kind": "fire", "launch": dir * 8.0 + Vector3.UP * 3.0})
			if me.has_method("report_hit") and not r.is_empty():
				me.report_hit(n, r)
			FireSystem.ignite(n, me, pos)
	FireSystem.on_blast(me, pos, 4.0, me)
