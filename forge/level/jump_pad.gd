class_name JumpPad
extends Area3D
## Launches whoever steps on it straight up (and keeps their run speed).

var power := 16.0
var _cool := {}
var _off := false                # a switch holds it down (§10.11)
var _plate: StandardMaterial3D


func _ready() -> void:
	collision_layer = Layers.INTERACT
	collision_mask = Layers.PLAYER | Layers.ACTOR
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.2, 0.6, 2.2)
	cs.shape = bs
	cs.position.y = 0.3
	add_child(cs)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.15
	cm.height = 0.12
	mi.mesh = cm
	mi.position.y = 0.06
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 1.0, 0.65)
	m.emission_enabled = true
	m.emission = Color(0.25, 1.0, 0.65)
	m.emission_energy_multiplier = 2.0
	mi.material_override = m
	_plate = m
	add_child(mi)
	body_entered.connect(_on_body)


func set_power(yes: bool) -> void:
	_off = not yes
	_plate.emission_enabled = yes
	_plate.albedo_color = Color(0.25, 1.0, 0.65) if yes else Color(0.16, 0.3, 0.26)
	if yes:
		for b in get_overlapping_bodies():
			_on_body(b)


func _on_body(b: Node) -> void:
	if _off:
		return
	var now := Time.get_ticks_msec()
	if _cool.get(b, 0) > now:
		return
	_cool[b] = now + 400
	if b is CharacterBody3D:
		var cb := b as CharacterBody3D
		cb.velocity.y = power
		if b.has_method("on_launched"):
			b.on_launched()
		Sfx.play_at("dash", global_position)
		Fx.ring(self, global_position, 2.5, Color(0.3, 1.0, 0.7))
