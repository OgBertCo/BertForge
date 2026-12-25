class_name BodyUtil
extends RefCounted
## Builds bodies from registry rows, in whichever style they're made: a Chibi no Americano recipe
## (the `bodies` table) if there is one by that name, else a voxel model file.


static func rig_path(kind: String, model: String, rig := "") -> String:
	if rig != "":
		if rig.begins_with("res://"):
			return rig
		return "%s/%s" % [Registry.vox_dirs.get(kind, "res://game/assets/vox/" + kind), rig]
	return Registry.rig_for(kind, model)


static func has_body(kind: String, model: String, rig := "") -> bool:
	return Registry.bodies.has(model) or (FileAccess.file_exists(Registry.vox(kind, model)) and FileAccess.file_exists(rig_path(kind, model, rig)))


## The rig a character model is used with somewhere in the game's tables, "" if nobody says.
static func rig_used_by(model: String) -> String:
	for t: Array in [[Registry.characters, "body"], [Registry.npcs, "model"], [Registry.enemies, "model"]]:
		for id in t[0]:
			if str(t[0][id].get(t[1], id)) == model and t[0][id].has("rig"):
				return t[0][id].rig
	return ""


## The body for a model name, or null when there's nothing by that name.
static func make_body(kind: String, model: String, rig := "") -> VoxelCharacter:
	if Registry.bodies.has(model):
		return AmericanoCharacter.create(model)
	var vc := VoxelCharacter.new()
	vc.vox_path = Registry.vox(kind, model)
	vc.rig_path = rig_path(kind, model, rig)
	if not FileAccess.file_exists(vc.vox_path) or not FileAccess.file_exists(vc.rig_path):
		vc.free()
		return null
	return vc


## The forearms on their own for the first-person view: {r, l: Mesh, hand_r, hand_l: where the hand
## is from the elbow}. Empty when there's no such body.
static func arm_parts(model: String, rig := "") -> Dictionary:
	if Registry.bodies.has(model):
		return AmericanoBody.arm_parts(model)
	if not has_body("characters", model, rig):
		return {}
	var f := FileAccess.open(rig_path("characters", model, rig), FileAccess.READ)
	var rd: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	var path := Registry.vox("characters", model)
	var vc := VoxelCharacter.new()
	vc._voxel = float(rd.voxel_size)
	vc._rig = rd
	var pm := vc._part_meshes(path, VoxLoader.load_data(path), rd.parts)
	vc.free()
	var out := {"r": pm.get("forearm_r"), "l": pm.get("forearm_l")}
	for side in ["r", "l"]:
		var piv := Vector3.ZERO
		for p: Dictionary in rd.parts:
			if p.name == "forearm_" + side:
				piv = Vector3(p.pivot[0], p.pivot[1], p.pivot[2])
		var sp: Array = rd.get("sockets", {}).get("hand_" + side, {}).get("pos", [piv.x, piv.y - 10, piv.z])
		out["hand_" + side] = (Vector3(sp[0], sp[1], sp[2]) - piv) * float(rd.voxel_size)
	return out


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
