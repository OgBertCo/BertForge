extends AbilityBase
## Pip: in the air, drive straight down and slam on landing; on the ground, slam right away.
## Everyone hostile within 5.5 m (8 m from the air) is hurt, thrown up and stunned.

var slamming := false


func use() -> void:
	if not ready_to_use() or slamming:
		return
	if player.is_on_floor():
		_slam(5.5)
	else:
		slamming = true
		player.velocity = Vector3(player.velocity.x * 0.2, -30.0, player.velocity.z * 0.2)
		Sfx.play_at("dash", player.global_position)
	start_cooldown()


func tick(_real: float) -> void:
	if slamming and player.is_on_floor():
		slamming = false
		_slam(8.0)


func _slam(radius: float) -> void:
	var c: Vector3 = player.global_position
	for e in player.get_tree().get_nodes_in_group("combatant"):
		if e == player or not Combat.hostile(player, e) or not e.has_method("is_alive") or not e.is_alive():
			continue
		var to: Vector3 = (e as Node3D).global_position - c
		if to.length() > radius:
			continue
		var k := 1.0 - to.length() / radius * 0.6
		var out := Vector3(to.x, 0, to.z).normalized()
		var r := Combat.apply(e, {"amount": 90.0 * k * float(player.profile.get("melee", 1.0)), "point": (e as Node3D).global_position + Vector3.UP,
			"dir": out, "source": player, "kind": "heavy", "launch": out * 7.0 + Vector3.UP * 10.0, "stun": 1.0})
		player.report_hit(e, r)
	for t in player.get_tree().get_nodes_in_group("damageable"):
		if t is Node3D and (t as Node3D).global_position.distance_to(c) < radius:
			Combat.apply(t, {"amount": 50.0, "point": (t as Node3D).global_position, "dir": Vector3.UP, "source": player, "kind": "heavy"})
	Fx.ring(player, c, radius, Color(1.0, 0.65, 0.25))
	Fx.dust(player, c, Vector3.UP)
	Sfx.play_at("slam", c, 4.0)
	Game.shake(0.7, player)
	Game.hitstop(0.07, player)
