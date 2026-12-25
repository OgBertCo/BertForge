class_name Fx
extends RefCounted
## World-space feedback helpers (BERT-FORGE §6.9). Everything frees itself.

const MAX_DECALS := 2400

static var _decals: Array = []
static var _unshaded := {}
static var _splat_tex: Array[Texture2D] = []
static var _cube: BoxMesh
static var _drop: SphereMesh
static var _stars := {}


static func _mat(color: Color, glow := 2.0) -> StandardMaterial3D:
	var key := "%s|%.2f" % [color.to_html(), glow]
	if _unshaded.has(key):
		return _unshaded[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if color.a < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	m.vertex_color_use_as_albedo = true
	_unshaded[key] = m
	return m


static func _scene(n: Node) -> Node:
	if n == null or not n.is_inside_tree():
		return null
	return n.get_tree().current_scene


## A fading line from `from` to `to`.
static func tracer(world: Node, from: Vector3, to: Vector3, color := Color(1, 0.85, 0.5), width := 0.025, fade := 0.07) -> void:
	var root := _scene(world)
	if root == null or from.distance_to(to) < 0.05:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var len := from.distance_to(to)
	bm.size = Vector3(width, width, len)
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := _mat(color, 3.0).duplicate() as StandardMaterial3D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	root.add_child(mi)
	mi.global_position = (from + to) * 0.5
	mi.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	var tw := mi.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, fade)
	tw.tween_callback(mi.queue_free)


## A thick, slower-fading beam (energy weapons, rails).
static func beam(world: Node, from: Vector3, to: Vector3, color: Color, width := 0.07, fade := 0.35) -> void:
	tracer(world, from, to, color, width, fade)
	tracer(world, from, to, Color(1, 1, 1, 0.9), width * 0.35, fade * 0.6)


static func muzzle_flash(parent: Node3D, color := Color(1, 0.75, 0.35), size := 0.18, light := true, layer := 1) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var mi := MeshInstance3D.new()
	var m: StandardMaterial3D
	if AmericanoLook.active:
		mi.mesh = _star(color)
		mi.scale = Vector3.ONE * size
		m = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.billboard_keep_scale = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	else:
		var q := QuadMesh.new()
		q.size = Vector2(size, size)
		mi.mesh = q
		m = _mat(color, 4.0).duplicate() as StandardMaterial3D
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = layer
	parent.add_child(mi)
	mi.rotation.z = randf() * TAU
	var tw := mi.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.05)
	tw.tween_callback(mi.queue_free)
	if light:
		var l := OmniLight3D.new()
		l.light_color = color
		l.light_energy = 2.5
		l.omni_range = 4.0
		l.shadow_enabled = false
		parent.add_child(l)
		var tl := l.create_tween()
		tl.tween_property(l, "light_energy", 0.0, 0.06)
		tl.tween_callback(l.queue_free)


## A drawn flash: an inked star with a pale middle, 1 m across.
static func _star(color: Color) -> ArrayMesh:
	if _stars.has(color):
		return _stars[color]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var layers := [[0.58, 0.30, Color("#1d1216")], [0.50, 0.23, color], [0.28, 0.13, color.lerp(Color.WHITE, 0.75)]]
	for l in layers.size():
		st.set_color(layers[l][2])
		var pts := []
		for i in 14:
			var a := TAU * i / 14.0
			var far: float = layers[l][0] * (1.0 if i % 4 == 0 else 0.78) if i % 2 == 0 else layers[l][1]
			pts.append(Vector3(cos(a) * far, sin(a) * far, l * 0.02))
		for i in 14:
			st.add_vertex(Vector3(0, 0, l * 0.02))
			st.add_vertex(pts[i])
			st.add_vertex(pts[(i + 1) % 14])
	_stars[color] = st.commit()
	return _stars[color]


## Voxel particles. Call restart() after emitting = true, or one-shot particles never draw.
static func burst(world: Node, pos: Vector3, normal: Vector3, color: Color, amount := 12, speed := 4.0,
		size := 0.05, energy := 0.0, gravity := 14.0, life := 0.6) -> void:
	var root := _scene(world)
	if root == null:
		return
	if _cube == null:
		_cube = BoxMesh.new()
		_cube.size = Vector3.ONE
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = life
	p.mesh = _cube
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size * 1.3
	p.direction = normal if normal.length() > 0.1 else Vector3.UP
	p.spread = 55.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -gravity, 0)
	p.damping_min = 1.0
	p.damping_max = 3.0
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = energy
	p.material_override = m
	root.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.restart()
	root.get_tree().create_timer(life + 0.3, false).timeout.connect(p.queue_free)


static func sparks(world: Node, pos: Vector3, normal: Vector3) -> void:
	burst(world, pos, normal, Color(1.0, 0.8, 0.35), 8, 6.0, 0.03, 4.0, 18.0, 0.35)


static func dust(world: Node, pos: Vector3, normal: Vector3, color := Color(0.55, 0.53, 0.5)) -> void:
	burst(world, pos, normal, color, 6, 2.5, 0.05, 0.0, 6.0, 0.5)


static func blood(world: Node, pos: Vector3, dir: Vector3, heavy := false, color := Blood.RED) -> void:
	Blood.spray(world as Node3D, pos, dir, heavy, color)


## Round drops with an ink line, for levels drawn in Chibi no Americano.
static func droplets(world: Node, pos: Vector3, dir: Vector3, color: Color, amount := 8, speed := 4.0, size := 0.08) -> void:
	var root := _scene(world)
	if root == null:
		return
	if _drop == null:
		_drop = SphereMesh.new()
		_drop.radius = 0.5
		_drop.height = 1.0
		_drop.radial_segments = 10
		_drop.rings = 5
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = 0.8
	p.mesh = _drop
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size * 1.5
	p.direction = dir if dir.length() > 0.1 else Vector3.UP
	p.spread = 55.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -14.0, 0)
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.7, 0.9))
	shrink.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = shrink
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color("#1d1216")
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_FRONT
	ink.grow = true
	ink.grow_amount = 0.11
	m.next_pass = ink
	p.material_override = m
	root.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.restart()
	root.get_tree().create_timer(1.1, false).timeout.connect(p.queue_free)


## Coolant / oil for synthetic targets.
static func coolant(world: Node, pos: Vector3, dir: Vector3, heavy := false) -> void:
	burst(world, pos, dir.normalized() + Vector3.UP * 0.3, Color(0.2, 0.95, 0.85), 14 if heavy else 6, 4.0, 0.05, 1.5, 16.0, 0.6)
	sparks(world, pos, -dir)


static func explosion(world: Node, pos: Vector3, radius := 5.0) -> void:
	burst(world, pos, Vector3.UP, Color(1.0, 0.55, 0.15), 40, radius * 2.2, 0.18, 5.0, 4.0, 0.7)
	burst(world, pos, Vector3.UP, Color(0.25, 0.22, 0.2), 24, radius * 1.2, 0.3, 0.0, -1.0, 1.4)
	var root := _scene(world)
	if root == null:
		return
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.3)
	l.light_energy = 8.0
	l.omni_range = radius * 2.5
	root.add_child(l)
	l.global_position = pos + Vector3.UP * 0.5
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.5)
	tw.tween_callback(l.queue_free)
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 8
	sm.rings = 4
	ball.mesh = sm
	var m := _mat(Color(1.0, 0.7, 0.3, 0.9), 4.0).duplicate() as StandardMaterial3D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ball.material_override = m
	root.add_child(ball)
	ball.global_position = pos
	var tb := ball.create_tween()
	tb.tween_property(ball, "scale", Vector3.ONE * radius * 1.6, 0.18)
	tb.parallel().tween_property(m, "albedo_color:a", 0.0, 0.3)
	tb.tween_callback(ball.queue_free)
	_scorch(world, pos, radius)


## A ring that expands along the floor (ground slams, shockwaves).
static func ring(world: Node, pos: Vector3, radius: float, color: Color, time := 0.35) -> void:
	var root := _scene(world)
	if root == null:
		return
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	tm.rings = 24
	tm.ring_segments = 6
	mi.mesh = tm
	var m := _mat(Color(color, 0.85), 3.0).duplicate() as StandardMaterial3D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	root.add_child(mi)
	mi.global_position = pos + Vector3.UP * 0.1
	mi.scale = Vector3(0.3, 0.3, 0.3)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(radius, 0.4, radius), time)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, time)
	tw.tween_callback(mi.queue_free)


static func damage_number(world: Node, pos: Vector3, amount: float, crit := false) -> void:
	var root := _scene(world)
	if root == null:
		return
	var l := Label3D.new()
	l.text = str(int(round(amount)))
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 48 if crit else 34
	l.pixel_size = 0.004
	l.outline_size = 8
	l.modulate = Color(1, 0.85, 0.2) if crit else Color(1, 1, 1)
	root.add_child(l)
	l.global_position = pos + Vector3(randf_range(-0.2, 0.2), 0.3, randf_range(-0.2, 0.2))
	var tw := l.create_tween()
	tw.tween_property(l, "global_position:y", l.global_position.y + 0.9, 0.7)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.25)
	tw.tween_callback(l.queue_free)


# ------------------------------------------------------------------ persistent decals (§6.9)

static func _splat_textures() -> Array[Texture2D]:
	if not _splat_tex.is_empty():
		return _splat_tex
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 4:
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for i in 26 + k * 6:
			var a := rng.randf() * TAU
			var r := rng.randf() * (3.0 + k)
			var x := int(8 + cos(a) * r)
			var y := int(8 + sin(a) * r)
			if x >= 0 and y >= 0 and x < 16 and y < 16:
				img.set_pixel(x, y, Color(1, 1, 1, 1))
		_splat_tex.append(ImageTexture.create_from_image(img))
	return _splat_tex


static func splat(world: Node, pos: Vector3, normal: Vector3, color: Color, size := 0.6) -> void:
	var root := _scene(world)
	if root == null:
		return
	for i in range(_decals.size() - 1, -1, -1):
		if not is_instance_valid(_decals[i]):
			_decals.remove_at(i)
	for d in _decals:
		if (d as Node3D).global_position.distance_squared_to(pos) < 0.06:
			return
	if _decals.size() >= MAX_DECALS:
		var old: Node = _decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var dec := Decal.new()
	var texs := _splat_textures()
	dec.texture_albedo = texs[randi() % texs.size()]
	dec.modulate = color
	dec.size = Vector3(size, 0.4, size)
	dec.cull_mask = Layers.R_WORLD
	root.add_child(dec)
	dec.global_position = pos
	var up := normal.normalized()
	if absf(up.dot(Vector3.FORWARD)) > 0.98:
		dec.look_at(pos + Vector3.UP, up)
		dec.rotate_object_local(Vector3.RIGHT, PI / 2.0)
	else:
		dec.global_basis = Basis.looking_at(Vector3.FORWARD.slide(up).normalized(), up)
	dec.rotate_object_local(Vector3.UP, randf() * TAU)
	_decals.append(dec)


static func _scorch(world: Node, pos: Vector3, radius: float) -> void:
	var space := (world as Node3D).get_world_3d().direct_space_state if world is Node3D else null
	if space == null:
		return
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.5, pos + Vector3.DOWN * 2.0, Layers.WORLD)
	var hit := space.intersect_ray(q)
	if hit:
		splat(world, hit.position, hit.normal, Color(0.05, 0.04, 0.04, 0.85), radius * 0.8)


static func clear_decals() -> void:
	Blood.clear()
	_decals.clear()
