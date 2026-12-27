class_name DestroyTarget
extends StaticBody3D
## An objective to blow up ("K" cells): a reactor / generator / relay with a health bar.

signal destroyed(target: DestroyTarget)

var hp := 300.0
var max_hp := 300.0
var tag := ""
var team := Combat.TEAM_ENEMY
var dead := false
var material := "machine"
var _mesh: Node3D
var _core: MeshInstance3D
var _bar: Label3D


func _ready() -> void:
	add_to_group("destroy_target")
	add_to_group("damageable")
	max_hp = hp
	collision_layer = Layers.WORLD | Layers.BARRIER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.6, 2.4, 1.6)
	cs.shape = bs
	cs.position.y = 1.2
	add_child(cs)
	var path := Registry.vox("props", "reactor_core")
	if FileAccess.file_exists(path):
		_mesh = VoxModel.make(path, 0.05)
		add_child(_mesh)
	else:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = bs.size
		mi.mesh = bm
		mi.position.y = 1.2
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.3, 0.32, 0.36)
		m.metallic = 0.6
		mi.material_override = m
		add_child(mi)
		_mesh = mi
	_core = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.7
	_core.mesh = sm
	_core.position.y = 2.7
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(1, 0.45, 0.15)
	cm.emission_enabled = true
	cm.emission = Color(1, 0.45, 0.15)
	cm.emission_energy_multiplier = 3.0
	_core.material_override = cm
	add_child(_core)
	_bar = Label3D.new()
	_bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bar.position.y = 3.4
	_bar.pixel_size = 0.006
	_bar.font_size = 28
	_bar.outline_size = 6
	_bar.no_depth_test = true
	add_child(_bar)
	_update_bar()


func _process(delta: float) -> void:
	if _core:
		_core.position.y = 2.7 + sin(Time.get_ticks_msec() * 0.003) * 0.1


func _update_bar() -> void:
	var n := int(ceil(10.0 * hp / max_hp))
	_bar.text = "[" + "|".repeat(n) + " ".repeat(10 - n) + "]"
	_bar.modulate = Color(1, 0.4, 0.3).lerp(Color(0.4, 1, 0.5), hp / max_hp)


func take_damage(info: Dictionary) -> Dictionary:
	if dead:
		return {}
	var amt := float(info.get("amount", 0.0))
	var kind: String = info.get("kind", "")
	if kind == "blast":
		amt *= 2.0
	elif kind == "bullet" or kind == "pellet":
		amt *= 0.6
	hp -= amt
	Fx.sparks(self, info.get("point", global_position + Vector3.UP), -info.get("dir", Vector3.FORWARD))
	if hp <= 0.0:
		dead = true
		Sfx.play_at("explosion", global_position + Vector3.UP, 8.0, 100.0)
		Fx.explosion(self, global_position + Vector3.UP * 1.5, 6.0)
		Combat.blast(self, global_position + Vector3.UP * 1.2, 5.0, 60.0, null)
		destroyed.emit(self)
		_burn_out()
		return {"killed": true, "dealt": amt}
	_update_bar()
	return {"dealt": amt}


func net_load(d: Dictionary) -> void:
	if d.is_empty():
		return
	if d.dead == true and not dead:
		Sfx.play_at("explosion", global_position + Vector3.UP, 8.0, 100.0)
		Fx.explosion(self, global_position + Vector3.UP * 1.5, 6.0)
	load_state(d)


func _burn_out() -> void:
	_core.visible = false
	_bar.visible = false
	if _mesh is GeometryInstance3D:
		(_mesh as GeometryInstance3D).set_instance_shader_parameter("tint", Color(0.25, 0.22, 0.2))


func save_state() -> Dictionary:
	return {"hp": hp, "dead": dead} if hp < max_hp else {}


func load_state(d: Dictionary) -> void:
	hp = float(d.hp)
	dead = d.dead == true
	if dead:
		_burn_out()
	else:
		_update_bar()
