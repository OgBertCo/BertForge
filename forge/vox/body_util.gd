class_name BodyUtil
extends RefCounted
## Small helpers for building VoxelCharacter bodies from registry rows.


static func rig_path(kind: String, model: String, rig := "") -> String:
	if rig != "":
		if rig.begins_with("res://"):
			return rig
		return "%s/%s" % [Registry.vox_dirs.get(kind, "res://game/assets/vox/" + kind), rig]
	return Registry.rig_for(kind, model)


## A VoxelCharacter for a model, or null when its files are missing.
static func make_body(kind: String, model: String, rig := "") -> VoxelCharacter:
	var vc := VoxelCharacter.new()
	vc.vox_path = Registry.vox(kind, model)
	vc.rig_path = rig_path(kind, model, rig)
	if not FileAccess.file_exists(vc.vox_path) or not FileAccess.file_exists(vc.rig_path):
		vc.free()
		return null
	return vc


## A plain capsule stand-in when a model is missing.
static func placeholder(color := Color(0.6, 0.6, 0.65), height := 1.8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.35
	cm.height = height
	mi.mesh = cm
	mi.position.y = height * 0.5
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	mi.material_override = m
	return mi


## Weapon model node for a weapon row (voxel), or a box stand-in.
static func weapon_model(w: Dictionary, voxel := 0.012) -> Node3D:
	var path := Registry.vox("weapons", w.get("model", w.get("key", "")))
	if FileAccess.file_exists(path):
		var origin: Variant = w.get("model_origin", null)
		return VoxModel.make(path, voxel, origin)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, 0.1, 0.4)
	mi.mesh = bm
	mi.position.z = -0.15
	return mi
