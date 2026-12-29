class_name ItemIcon
extends RefCounted
## Small pictures of guns and of what can be carried (BERT-FORGE §13.1), taken of their own models the first time somebody
## asks, from the side with the barrel to the right. Nothing to paint for a new gun.

const SIZE := Vector2i(168, 120)

static var _cache := {}                 # model and style -> Texture2D, null while it's being taken


static func texture(key: String, drawn := false) -> Texture2D:
	var row := Registry.weapon(key)
	if row.is_empty() or str(row.get("model", "")) == "" or DisplayServer.get_name() == "headless":
		return null
	var id := "%s %s" % [row.model, drawn]
	if not _cache.has(id):
		_cache[id] = null
		_take(id, row, drawn)
	return _cache[id]


static func _take(id: String, row: Dictionary, drawn: bool) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var model := BodyUtil.weapon_model(row, 0.012, drawn)
	vp.add_child(model)
	var box := AABB()
	for n: Node in [model] + model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi and mi.mesh:
			var b := (mi.transform if mi != model else Transform3D()) * mi.mesh.get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = maxf(maxf(box.size.y, box.size.z * SIZE.y / SIZE.x), 0.05) * 1.12
	cam.near = 0.01
	cam.far = 6.0
	vp.add_child(cam)
	var mid := box.get_center()
	if row.type == "aid":                    # those show their face to whoever holds them, or their broad side
		cam.size = maxf(maxf(box.size.y, maxf(box.size.x, box.size.z) * SIZE.y / SIZE.x), 0.05) * 1.25
		cam.look_at_from_position(mid + (Vector3(-2.0, 0.5, -0.7) if box.size.z > box.size.x * 1.3 else Vector3(-0.7, 0.5, -2.0)), mid)
	else:
		cam.look_at_from_position(mid + Vector3(-2.0, 0.45, 0.25), mid)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, -PI * 0.5 - 0.5, 0)
	sun.light_energy = 1.3
	vp.add_child(sun)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_CLEAR_COLOR
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.85, 0.88, 1.0)
	we.environment.ambient_light_energy = 0.75
	vp.add_child(we)
	tree.root.add_child.call_deferred(vp)
	for i in 4:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp):
		return
	var img := vp.get_texture().get_image()
	if img and not img.is_empty():
		_cache[id] = ImageTexture.create_from_image(img)
	vp.queue_free()
