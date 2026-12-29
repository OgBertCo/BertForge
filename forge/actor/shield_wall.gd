class_name ShieldWall
extends StaticBody3D
## A hard-light barrier that blocks shots and movement until its time or health runs out.

var life := 8.0
var hp := 300.0
var size := Vector3(3.2, 2.3, 0.15)
var color := Color(0.35, 0.65, 1.0, 0.35)
var copy := false                # somebody at another machine has put it up (§16.2)
var _mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("damageable")
	collision_layer = Layers.BARRIER | Layers.WORLD
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position.y = size.y * 0.5
	add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position.y = size.y * 0.5
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = color
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.emission_enabled = true
	_mat.emission = Color(color, 1.0)
	_mat.emission_energy_multiplier = 1.5
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = Fx.keep(_mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	scale = Vector3(0.05, 1, 1)
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.15)
	if not copy and PlayScene.here:
		_tell.call_deferred()


func _tell() -> void:
	PlayScene.here.send_built("wall", [global_position, rotation.y, life, hp, size, color])


func _physics_process(delta: float) -> void:
	life -= delta
	_mat.albedo_color.a = color.a * (0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.01)) if life < 1.5 else color.a
	if life <= 0.0 or hp <= 0.0:
		Sfx.play_at("glass", global_position + Vector3.UP, -4.0)
		queue_free()


func take_damage(info: Dictionary) -> Dictionary:
	hp -= float(info.get("amount", 0.0))
	Fx.burst(self, info.get("point", global_position + Vector3.UP), -info.get("dir", Vector3.FORWARD), Color(0.5, 0.8, 1.0), 4, 2.0, 0.04, 3.0, 0.0, 0.3)
	return {"dealt": 0.0}
