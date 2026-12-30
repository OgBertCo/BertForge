class_name AmericanoLook
extends RefCounted
## The Chibi no Americano look for a whole level (BERT-FORGE §9.7): flat two-tone walls and props, ink
## on every edge. A level asks for it with "look": "americano" in its sidecar, or gets it from a
## theme that has the same key. Levels that don't ask are drawn exactly as before.

const NAME := "americano"

static var active := false         # is the level on screen drawn this way?


static func wanted(data: LevelData) -> bool:
	return str(data.meta.get("look", Registry.theme(data.theme_for(0)).get("look", ""))) == NAME


## Switches the shared world materials over. Call before the geometry is built; every level calls it,
## so walking from a drawn level into a plain one switches back.
static func begin(data: LevelData) -> void:
	var on := wanted(data)
	active = on
	VoxLoader.material().shader = preload("res://forge/shaders/americano_voxel.gdshader") if on else VoxLoader.VOXEL_SHADER


static func surface_shader() -> Shader:
	return preload("res://forge/shaders/americano_surface.gdshader")


## Colours arrive on screen as they were picked: no filmic curve, no soft contact shadows.
static func environment(en: Environment, e: Dictionary) -> void:
	en.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	en.ssao_enabled = bool(e.get("ssao", false))
	en.adjustment_contrast = 1.0
	en.glow_bloom = 0.0
	en.glow_hdr_threshold = 1.0
	en.fog_sky_affect = 0.0
	if e.get("drawn_sky", true) == true:
		var m := ShaderMaterial.new()
		m.shader = preload("res://forge/shaders/americano_sky.gdshader")
		m.set_shader_parameter("top", Color(e.get("sky_top", "#6f7fc0")))
		m.set_shader_parameter("horizon", Color(e.get("sky_horizon", "#ffbf82")))
		m.set_shader_parameter("ground", Color(e.get("ground", "#d89a70")))
		m.set_shader_parameter("clouds", float(e.get("clouds", 0.5)))
		m.set_shader_parameter("stars", float(e.get("stars", 0.0)))
		if e.has("cloud_color"):
			m.set_shader_parameter("cloud_color", Color(str(e.cloud_color)))
		if en.sky == null:
			en.sky = Sky.new()
		en.sky.sky_material = m


## The screen-wide ink. Needs the Forward+ renderer; elsewhere models still have their own outlines.
static func ink_pass() -> MeshInstance3D:
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		return null
	var mi := MeshInstance3D.new()
	mi.name = "InkPass"
	mi.mesh = QuadMesh.new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://forge/shaders/americano_edges.gdshader")
	m.render_priority = -100           # under sparks, smoke and glass
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Doors, lamps, pickups and the like use plain materials: give the solid ones hard-edged light.
static func dress(n: Node) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).material_override is StandardMaterial3D:
		var m: StandardMaterial3D = n.material_override
		if m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and m.diffuse_mode != BaseMaterial3D.DIFFUSE_TOON:
			# in place: some of these are recoloured later by whoever made them
			m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			m.metallic = 0.0
			m.roughness = 1.0
	for c in n.get_children():
		dress(c)
