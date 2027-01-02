class_name SpaceSuit
extends RefCounted
## What somebody who floats about outside has on (BERT-FORGE §4.17), whoever they are: a helmet of glass round all of their head,
## and a pack with small jets on their back.

static var _glass: ShaderMaterial
static var _shell: StandardMaterial3D
static var _dark: StandardMaterial3D
static var _glow: StandardMaterial3D


static func wear(body: VoxelCharacter, yes: bool) -> void:
	if body == null or body.has_meta("suited") == yes:
		return
	if not yes:
		body.remove_meta("suited")
		body.take_off()
		return
	body.set_meta("suited", true)
	_paint()
	var head := body.head_box()
	var r := maxf(maxf(head.size.x, head.size.z) * 0.5, head.size.y * 0.52) * 1.12
	var helmet := Node3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 24
	s.rings = 12
	helmet.add_child(_mesh(s, _glass, Vector3.ZERO, false))
	var collar := TorusMesh.new()
	collar.inner_radius = r * 0.52
	collar.outer_radius = r * 0.72
	collar.rings = 18
	collar.ring_segments = 8
	helmet.add_child(_mesh(collar, _shell, Vector3(0, -r * 0.82, 0)))
	body.put_on("head", helmet, head.get_center())
	var wide := clampf(r, 0.24, 0.5)
	var pack := Node3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(wide * 1.25, wide * 1.35, wide * 0.5)
	pack.add_child(_mesh(b, _shell, Vector3.ZERO))
	var t := BoxMesh.new()
	t.size = Vector3(wide * 1.3, wide * 0.18, wide * 0.52)
	pack.add_child(_mesh(t, _dark, Vector3(0, wide * 0.2, 0)))
	for side: float in [-1.0, 1.0]:
		var c := CylinderMesh.new()
		c.top_radius = wide * 0.16
		c.bottom_radius = wide * 0.22
		c.height = wide * 0.5
		c.radial_segments = 10
		pack.add_child(_mesh(c, _dark, Vector3(side * wide * 0.5, -wide * 0.72, 0)))
		var l := CylinderMesh.new()
		l.top_radius = wide * 0.15
		l.bottom_radius = wide * 0.15
		l.height = 0.02
		l.radial_segments = 10
		pack.add_child(_mesh(l, _glow, Vector3(side * wide * 0.5, -wide * 0.975, 0), false))
	body.put_on("torso", pack, _back_of(body, wide))


## Behind their shoulders, in the space of their chest.
static func _back_of(body: VoxelCharacter, wide: float) -> Vector3:
	var box := body.torso_box()
	return Vector3(box.get_center().x, box.position.y + box.size.y * 0.62, box.position.z - wide * 0.2)


static func _mesh(m: Mesh, mat: Material, at: Vector3, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = at
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _paint() -> void:
	if _glass:
		return
	_glass = ShaderMaterial.new()
	_glass.shader = preload("res://forge/shaders/canopy.gdshader")
	_glass.set_shader_parameter("tint", Color("#bfefff"))
	_shell = StandardMaterial3D.new()
	_shell.albedo_color = Color("#e6e2d6")
	_shell.roughness = 0.5
	_dark = StandardMaterial3D.new()
	_dark.albedo_color = Color("#2b2e37")
	_dark.roughness = 0.6
	_glow = StandardMaterial3D.new()
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.albedo_color = Color("#7fe9ff")
