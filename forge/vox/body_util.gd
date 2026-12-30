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
## is from the elbow}, and for drawn bodies their outlines, ink_r and ink_l. Empty when there's no such body.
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


## A weapon's model, barrel towards +z with the grip at the origin. Where `drawn` asks for it that's a
## Chibi no Americano sculpt called "gun_" + the model's name, if the game has one; else the voxel
## file; else a plain box.
static func weapon_model(w: Dictionary, voxel := 0.012, drawn := AmericanoLook.active) -> Node3D:
	var n := _plain_weapon(w, voxel, drawn)
	if n and w.has("glow"):                        # somebody has worked on it (Tiers.MARKS)
		var m := _sheen(Color(str(w.glow)))
		for g: Node in ([n] as Array[Node]) + n.find_children("*", "GeometryInstance3D", true, false):
			if g is GeometryInstance3D:
				(g as GeometryInstance3D).material_overlay = m
	return n


static var _sheens := {}

## Edges that glow in this colour, and a band that runs along the gun now and then.
static func _sheen(c: Color) -> ShaderMaterial:
	if _sheens.has(c):
		return _sheens[c]
	var s := Shader.new()
	s.code = """shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled;
uniform vec3 tone;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	float band = smoothstep(0.03, 0.0, abs(at.z - mix(-0.5, 0.9, fract(TIME * 0.28))));
	ALBEDO = tone * (0.025 + rim * 0.22 + band * 0.3);
}"""
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("tone", Vector3(c.r, c.g, c.b))
	_sheens[c] = m
	return m


static func _plain_weapon(w: Dictionary, voxel: float, drawn: bool) -> Node3D:
	var sculpt := "gun_" + str(w.get("model", w.get("key", "")))
	if (drawn or not FileAccess.file_exists(Registry.vox("weapons", w.get("model", w.get("key", ""))))) and AmericanoProp.has(sculpt):
		var g := AmericanoProp.make(sculpt)
		g.scale = Vector3.ONE * voxel / 0.012
		return g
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


## Builds these guns' models once while a level loads. The first of a kind takes up to 25 ms, too long in the middle of a fight.
static func warm_guns(ids: Array) -> void:
	for id: String in ids:
		weapon_model(Registry.weapon(id), 0.012, AmericanoLook.active).free()


## The gun a body should hold: a drawn character carries drawn guns wherever they go, and a big fist one that's big enough
## for it, held so that the fist doesn't swallow it.
static func gun_for(body: Node, w: Dictionary) -> Node3D:
	var g := weapon_model(w, 0.012, AmericanoLook.active or body is AmericanoCharacter)
	if g and body is AmericanoCharacter and w.get("type", "melee") != "melee":
		var big := AmericanoBody.hand_of((body as AmericanoCharacter).body_id) - 1.2
		if big > 0.0:
			g.scale *= 1.0 + big * 0.6
			g.position += Vector3(0, 0.045, 0.135) * big
	return g


## Where a weapon model's shots leave it, and the point the eye looks along to aim it: {muzzle:
## Vector3, sight: Vector2 (x, y), exact: bool}, in the model's own space. A gun says where its sight
## is with "sight" (in voxels on the weapon row, in metres in a sculpt). Without one the eye goes just
## over the top of the model, whatever its shape, so nothing can block the view.
static func gun_points(model: Node3D, w: Dictionary) -> Dictionary:
	var box := AABB()
	if model is MeshInstance3D and (model as MeshInstance3D).mesh:
		box = (model as MeshInstance3D).mesh.get_aabb()
	var mid := box.get_center().x
	var out := {"muzzle": Vector3(mid, box.position.y + box.size.y * 0.72, box.end.z), "sight": Vector2(mid, box.end.y + 0.008), "exact": false}
	var r: Dictionary = model.get_meta("recipe", {})
	if r.has("muzzle"):
		out.muzzle = Vector3(r.muzzle[0], r.muzzle[1], r.muzzle[2])
	if r.has("sight"):
		out.sight = Vector2(0.0, float(r.sight))
		out.exact = true
	elif r.is_empty() and w.has("sight"):
		var grip: Vector3 = w.get("model_origin", Vector3.ZERO)
		out.sight.y = (float(w.sight) - grip.y) * 0.012
		out.exact = true
	return out
