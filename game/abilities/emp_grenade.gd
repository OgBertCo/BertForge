extends AbilityBase
## Juniper: a lobbed EMP that bursts ~1 s after landing (7 m). Synthetics shut down 10 s,
## organics are flash-blinded. Never hits the thrower.


func use() -> void:
	if not ready_to_use():
		return
	var t: Transform3D = player.aim_transform()
	var dir := (-t.basis.z + Vector3.UP * 0.25).normalized()
	var p := Projectile.spawn(player, player.head.global_position + dir * 0.6, dir,
		{"speed": 19.0, "gravity": 14.0, "color": "#60e0ff", "size": 0.14, "life": 5.0}, player, 0.0)
	p.velocity += player.velocity * 0.4
	var me := player
	p.on_impact = func(pos: Vector3, n: Vector3, _target: Node) -> bool:
		me.get_tree().create_timer(0.9, false).timeout.connect(func() -> void: _burst(me, pos + n * 0.2))
		Fx.burst(me, pos, n, Color(0.4, 0.9, 1.0), 6, 1.5, 0.05, 3.0, 4.0, 0.9)
		return true
	start_cooldown()
	Sfx.play_at("grenade_launch", player.global_position, -2.0)


static func _burst(me: Node3D, pos: Vector3) -> void:
	if not is_instance_valid(me):
		return
	Fx.ring(me, pos, 7.0, Color(0.4, 0.9, 1.0))
	Sfx.play_at("emp", pos, 4.0)
	for e in me.get_tree().get_nodes_in_group("combatant") + me.get_tree().get_nodes_in_group("electric"):
		if e == me or not Combat.hostile(me, e):
			continue
		if (e as Node3D).global_position.distance_to(pos) > 7.0:
			continue
		if e.has_method("emp"):
			e.emp(10.0)
		elif e.has_method("stun"):
			e.stun(2.0)
		if e.has_method("flashbang"):
			e.flashbang(1.5)
