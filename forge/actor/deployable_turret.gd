class_name DeployableTurret
extends StaticBody3D
## A deployable sentry owned by an actor: tracks the nearest hostile combatant with line of
## sight, fires hitscan bursts, reports hits to its owner, expires after `life` seconds.

var owner_actor: Node3D
var team := Combat.TEAM_PLAYER
var life := 20.0
var hp := 100.0
var damage := 6.0
var rate := 0.14
var reach := 30.0
var material := "machine"
var copy := false                # somebody at another machine has put it up: it only looks as if it fired (§16.2)
var _head: Node3D
var _cool := 0.0
var _target: Node3D
var _scan := 0.0


func _ready() -> void:
	add_to_group("damageable")
	collision_layer = Layers.WORLD | Layers.BARRIER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.7, 1.1, 0.7)
	cs.shape = bs
	cs.position.y = 0.55
	add_child(cs)
	var path := Registry.vox("props", "turret")
	_head = Node3D.new()
	add_child(_head)
	if FileAccess.file_exists(path):
		var m := VoxModel.make(path, 0.04)
		m.set_instance_shader_parameter("tint", Color(0.6, 1.0, 0.6))
		_head.add_child(m)
	else:
		_head.add_child(BodyUtil.placeholder(Color(0.5, 0.9, 0.5), 1.0))
	if not copy and PlayScene.here:
		_tell.call_deferred()


func _tell() -> void:
	PlayScene.here.send_built("turret", [global_position, rotation.y, life, team, PlayScene.id_of(owner_actor)])


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0 or hp <= 0.0:
		Fx.burst(self, global_position + Vector3.UP * 0.6, Vector3.UP, Color(0.5, 0.9, 0.5), 16, 3.0, 0.08, 1.0, 14.0, 0.6)
		queue_free()
		return
	_cool -= delta
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.25
		_target = _find()
	if _target == null or not is_instance_valid(_target):
		_head.rotation.y += delta * 0.8
		return
	var tp: Vector3 = _target.aim_point() if _target.has_method("aim_point") else _target.global_position + Vector3.UP
	var to := tp - global_position
	_head.rotation.y = lerp_angle(_head.rotation.y, atan2(to.x, to.z), minf(delta * 8.0, 1.0))
	if _cool <= 0.0:
		_cool = rate
		var muzzle := global_position + Vector3.UP * 0.8
		var dir := (tp - muzzle).normalized() + Vector3(randf_range(-0.03, 0.03), randf_range(-0.03, 0.03), randf_range(-0.03, 0.03))
		var hit := Combat.ray(get_world_3d().direct_space_state, muzzle, muzzle + dir * reach, [self])
		var end: Vector3 = hit.position if not hit.is_empty() else muzzle + dir * reach
		Fx.tracer(self, muzzle, end, Color(0.6, 1.0, 0.6))
		Sfx.play_at("turret", muzzle, -6.0)
		if not hit.is_empty() and not copy:
			var t := Combat.damageable_of(hit.collider)
			if t and t != owner_actor:
				var src: Node = owner_actor if is_instance_valid(owner_actor) else self
				var r := Combat.apply(t, {"amount": damage, "point": hit.position, "dir": dir, "source": src, "kind": "bullet"})
				if is_instance_valid(owner_actor) and owner_actor.has_method("report_hit"):
					owner_actor.report_hit(t, r)


func _find() -> Node3D:
	var best: Node3D = null
	var bd := reach
	var src: Node = owner_actor if is_instance_valid(owner_actor) else self
	var sky := Weather.here(get_tree())
	for c in get_tree().get_nodes_in_group("combatant"):
		if c == owner_actor or not c.has_method("is_alive") or not c.is_alive() or not Combat.hostile(src, c):
			continue
		var n := c as Node3D
		var d := n.global_position.distance_to(global_position)
		if sky and d > reach * sky.sees(global_position, n.global_position):
			continue
		if d < bd and Combat.line_clear(get_world_3d().direct_space_state, global_position + Vector3.UP * 0.8, n.global_position + Vector3.UP, [self, n]):
			bd = d
			best = n
	return best


func take_damage(info: Dictionary) -> Dictionary:
	var src: Node = info.get("source", null)
	if src and Combat.team_of(src) == team:
		return {}
	hp -= float(info.get("amount", 0.0))
	Fx.sparks(self, info.get("point", global_position), Vector3.UP)
	return {"dealt": info.amount, "killed": hp <= 0.0}
