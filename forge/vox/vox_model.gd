@tool
class_name VoxModel
extends MeshInstance3D
## Drop-in node that shows a .vox file. Works in the editor, so placed props are visible.
## Pivot is bottom-center by default; set `custom_origin` (voxel units) to override.

@export_file("*.vox") var vox_path := "":
	set(v):
		vox_path = v
		_rebuild()
@export var voxel_size := 0.05:
	set(v):
		voxel_size = v
		_rebuild()
@export var use_custom_origin := false:
	set(v):
		use_custom_origin = v
		_rebuild()
@export var custom_origin := Vector3.ZERO:
	set(v):
		custom_origin = v
		_rebuild()
## Adds a static box collider matching the model bounds.
@export var collide := false


static func make(path: String, size: float, origin: Variant = null) -> VoxModel:
	var m := VoxModel.new()
	m.voxel_size = size
	if origin != null:
		m.use_custom_origin = true
		m.custom_origin = origin
	m.vox_path = path
	return m


func _ready() -> void:
	_rebuild()
	if collide and not Engine.is_editor_hint():
		add_box_collider()


func _rebuild() -> void:
	if vox_path == "":
		mesh = null
		return
	var origin: Variant = null
	if use_custom_origin:
		origin = custom_origin
	mesh = VoxLoader.get_mesh(vox_path, voxel_size, origin)


func add_box_collider(layer := 1) -> StaticBody3D:
	if mesh == null:
		return null
	var aabb := mesh.get_aabb()
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = aabb.size
	cs.shape = shape
	cs.position = aabb.get_center()
	body.add_child(cs)
	add_child(body)
	return body
