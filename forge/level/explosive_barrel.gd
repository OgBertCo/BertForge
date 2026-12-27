class_name ExplosiveBarrel
extends StaticBody3D
## Shoot it and it blows: radial damage, launches people, chains into other barrels (§6.11).

var hp := 30.0
var radius := 5.5
var damage := 130.0
var team := Combat.TEAM_NEUTRAL
var _dead := false
var _last_source: Node


func _ready() -> void:
	add_to_group("damageable")
	collision_layer = Layers.WORLD | Layers.BARRIER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.4
	cyl.height = 1.1
	cs.shape = cyl
	cs.position.y = 0.55
	add_child(cs)
	var path := Registry.vox("props", "explosive_barrel")
	if FileAccess.file_exists(path):
		add_child(VoxModel.make(path, 0.05))
	else:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.4
		cm.bottom_radius = 0.4
		cm.height = 1.1
		mi.mesh = cm
		mi.position.y = 0.55
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.8, 0.15, 0.1)
		mi.material_override = m
		add_child(mi)


func take_damage(info: Dictionary) -> Dictionary:
	if _dead:
		return {}
	hp -= float(info.get("amount", 0.0))
	_last_source = info.get("source", null)
	if hp <= 0.0:
		_dead = true
		# a short fuse so chains ripple outward instead of all on one frame
		get_tree().create_timer(0.12 if info.get("kind", "") == "blast" else 0.02, false).timeout.connect(_explode)
		return {"killed": true, "dealt": info.amount}
	return {"dealt": info.amount}


func net_gone() -> void:
	_explode()


func _explode() -> void:
	var p := global_position + Vector3.UP * 0.6
	Sfx.play_at("explosion", p, 6.0, 90.0)
	Fx.explosion(self, p, radius)
	var src := _last_source if is_instance_valid(_last_source) else null
	collision_layer = 0
	Combat.blast(self, p, radius, damage, src)
	queue_free()
