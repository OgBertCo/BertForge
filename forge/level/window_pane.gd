class_name WindowPane
extends StaticBody3D
## Glass in a window cell: shatters when shot, kicked or crashed through (BERT-FORGE §6.11).

var sill := 0.0
var along_z := true
var broken := false
var _mesh: MeshInstance3D
var _shape: CollisionShape3D


func _ready() -> void:
	add_to_group("window")
	collision_layer = Layers.WORLD | Layers.BARRIER
	collision_mask = 0
	rotation.y = 0.0 if along_z else PI / 2.0
	var h := LevelData.DOOR_H - sill
	_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(LevelData.CELL, h, 0.06)
	_shape.shape = bs
	_shape.position = Vector3(0, sill + h * 0.5, 0)
	add_child(_shape)
	_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = bs.size
	_mesh.mesh = bm
	_mesh.position = _shape.position
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.6, 0.85, 1.0, 0.22)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic = 0.3
	_mesh.material_override = m
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)


func take_damage(info: Dictionary) -> Dictionary:
	shatter(info.get("dir", Vector3.FORWARD))
	return {"killed": false, "dealt": 0.0}


## A guest's own shot: it doesn't wait to be told (§16.2).
func show_hit(info: Dictionary) -> Dictionary:
	shatter(info.get("dir", Vector3.FORWARD))
	return {"killed": false, "dealt": 0.0}


func shatter(dir := Vector3.FORWARD) -> void:
	if broken:
		return
	if PlayScene.guest():
		PlayScene.here.send_touch(self, &"shatter", [dir])
	broken = true
	_fall(dir)
	for lv in get_tree().get_nodes_in_group("level"):
		(lv as GridLevel).alert_near(global_position, 16.0, null)


func _fall(dir: Vector3) -> void:
	Sfx.play_at("glass", global_position + Vector3.UP * 1.5, 2.0)
	Fx.burst(self, _mesh.global_position, dir, Color(0.75, 0.9, 1.0, 0.8), 30, 5.0, 0.06, 0.5, 14.0, 0.9)
	_shape.set_deferred("disabled", true)
	_mesh.visible = false


func save_state() -> Dictionary:
	return {"broken": true} if broken else {}


func net_load(_d: Dictionary) -> void:
	if not broken:
		broken = true
		_fall(Vector3.FORWARD)


func load_state(_d: Dictionary) -> void:
	broken = true
	_shape.disabled = true
	_mesh.visible = false
