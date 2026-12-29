class_name WaterFX
extends RefCounted
## Moving water: splashes, pools (a round, eight-sided or square sheet of water), fountains, and streams that
## pour out of something. A prop has them from its row (BERT-FORGE §10.9):
##   "water": {"pool": [x, y, z, radius], "shape": "circle|octagon|square", "lands": metres from the middle,
##             "fountain": {"top": [x, y, z], "bowl": [x, y, z], "rim": radius}, "pour": [x, y, z], "wide": metres,
##             "push": [x, y, z] m/s (its front is -z), and colours as in a level's "water"}
## All in metres from the prop's foot, before it's turned.


static func dress(prop: Node3D, w: Dictionary) -> void:
	var look: Dictionary = WaterMap.look_of(LevelData.blank(1, 1)).merged(w, true)
	if w.has("pool"):
		var a: Array = w.pool
		pool(prop, Vector3(a[0], a[1], a[2]), float(a[3]), str(w.get("shape", "circle")), look)
	if w.has("fountain"):
		var f: Dictionary = w.fountain
		var basin: Array = w.get("pool", [0, 0, 0, 1])
		fountain(prop, _v(f.top), _v(f.bowl), float(f.get("rim", 0.4)), float(w.get("lands", 0.8)), float(basin[1]), look)
	if w.has("pour"):
		var s := Pour.new()
		s.look = look
		s.wide = float(w.get("wide", 0.4))
		s.push = _v(w.get("push", [0, 0, -1.2]))
		s.position = _v(w.pour)
		prop.add_child(s)


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func pool(parent: Node3D, at: Vector3, r: float, shape: String, look: Dictionary) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 8
	var segs := 40
	for k in rings:
		for s in segs:
			for v: Array in [[k, s], [k + 1, s], [k + 1, s + 1], [k, s], [k + 1, s + 1], [k, s + 1]]:
				var a := TAU * float(v[1]) / segs
				var u := float(v[0]) / rings
				var edge := r
				if shape == "square":
					edge = r / maxf(absf(cos(a)), absf(sin(a)))
				elif shape == "octagon":
					edge = r / cos(fposmod(a + PI / 8.0, PI / 4.0) - PI / 8.0)
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(clampf((1.0 - u) * 4.0, 0.0, 1.0), 0.4))
				st.set_uv2(Vector2.ZERO)
				st.add_vertex(Vector3(cos(a), 0, sin(a)) * edge * u)
	var mi := MeshInstance3D.new()
	mi.name = "Pool"
	mi.mesh = st.commit()
	mi.material_override = WaterMap.material(look)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	parent.add_child(mi)
	return mi


static func drops(amount: int, life: float, size: float, color: Color, streak := 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = color
	var bm := BoxMesh.new()
	bm.size = Vector3(size, size * streak, size)
	bm.material = Fx.keep(m)
	p.mesh = bm
	p.particle_flag_align_y = streak > 1.0          # stretched the way they fall: streams, not dots
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.9))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = ramp
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.gravity = Vector3(0, -9.8, 0)
	return p


## A jet up from `top`, water over the rim of the bowl, and splashes where it lands in the basin.
static func fountain(parent: Node3D, top: Vector3, bowl: Vector3, rim: float, lands: float, basin_y: float, look: Dictionary) -> void:
	if Game.no_screen:
		return
	var foam := Color(look.foam)
	var jet := drops(70, 0.7, 0.035, foam, 2.6)
	jet.position = top
	jet.direction = Vector3.UP
	jet.spread = 6.0
	jet.initial_velocity_min = 2.2
	jet.initial_velocity_max = 2.8
	parent.add_child(jet)
	var arc := _ring(drops(320, 0.6, 0.03, foam, 3.0), bowl, rim, rim * 0.92)
	arc.spread = 15.0
	arc.initial_velocity_min = 0.3
	arc.initial_velocity_max = 0.6
	arc.radial_accel_min = 2.6
	arc.radial_accel_max = 3.2
	parent.add_child(arc)
	var hits := _ring(drops(70, 0.35, 0.03, foam), Vector3(bowl.x, basin_y + 0.02, bowl.z), lands + 0.08, maxf(lands - 0.08, 0.0))
	hits.spread = 35.0
	hits.initial_velocity_min = 0.8
	hits.initial_velocity_max = 1.6
	parent.add_child(hits)


static func _ring(p: CPUParticles3D, at: Vector3, outer: float, inner: float) -> CPUParticles3D:
	p.position = at
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_radius = outer
	p.emission_ring_inner_radius = inner
	p.emission_ring_height = 0.01
	p.emission_ring_axis = Vector3.UP
	p.direction = Vector3.UP
	return p


## Something went into the water, or through it: drops, a ring spreading, and the sound. power 0..1.
static func splash(near: Node3D, at: Vector3, cell: Dictionary, power := 0.5) -> void:
	if cell.is_empty() or not near.is_inside_tree():
		return
	var p := Vector3(at.x, float(cell.surface), at.z)
	Sfx.play_at("splash" if power > 0.4 else "wade", p, lerpf(-14.0, 2.0, power))
	if Game.no_screen or (cell.full and not cell.shaft):
		return
	var level := near.get_tree().get_first_node_in_group("level") as GridLevel
	var foam := Color(WaterMap.look_of(level.data).foam) if level else Color.WHITE
	var d := drops(int(lerpf(5, 36, power)), 0.7, lerpf(0.035, 0.07, power), foam, 1.6)
	d.one_shot = true
	d.explosiveness = 0.95
	d.direction = Vector3.UP
	d.spread = lerpf(50.0, 32.0, power)
	d.initial_velocity_min = lerpf(0.8, 2.5, power)
	d.initial_velocity_max = lerpf(1.6, 5.5, power)
	d.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	d.emission_sphere_radius = lerpf(0.12, 0.35, power)
	var holder := Node3D.new()
	near.get_tree().current_scene.add_child(holder)
	holder.global_position = p
	holder.add_child(d)
	d.emitting = true
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.93
	tm.outer_radius = 1.0
	tm.rings = 28
	tm.ring_segments = 4
	ring.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(foam, 0.65)
	ring.material_override = Fx.keep(m)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.scale = Vector3(0.15, 0.08, 0.15)
	ring.position.y = 0.015
	holder.add_child(ring)
	var wide := lerpf(0.5, 1.5, power)
	var tw := holder.create_tween()
	tw.tween_property(ring, "scale", Vector3(wide, 0.08, wide), 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.7)
	tw.tween_interval(0.3)
	tw.tween_callback(holder.queue_free)


## Water pouring out of something, down to whatever is under it: a sheet that arcs over, and spray at the foot.
class Pour:
	extends Node3D
	var look := {}
	var wide := 0.4
	var push := Vector3(0, 0, -1.2)

	func _ready() -> void:
		if Game.no_screen:
			return
		await get_tree().physics_frame              # the level has its floor by now
		if not is_inside_tree():
			return
		var g := 9.8
		var from := global_position
		var v := global_basis * push
		var level := get_tree().get_first_node_in_group("level") as GridLevel
		var t := 0.1
		var end := from
		while t < 3.0:
			end = from + v * t + Vector3.DOWN * 0.5 * g * t * t
			if level and not level.water.at(end).is_empty():
				break
			if not Combat.ray(get_world_3d().direct_space_state, from + v * (t - 0.05) + Vector3.DOWN * 0.5 * g * (t - 0.05) * (t - 0.05), end, [], Layers.WORLD).is_empty():
				break
			t += 0.05
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var across := push.cross(Vector3.UP).normalized() * wide * 0.5
		var n := push.normalized()
		var steps := 10
		for i in steps:
			for q: Vector2 in [Vector2(0, -1), Vector2(1, -1), Vector2(1, 1), Vector2(0, -1), Vector2(1, 1), Vector2(0, 1)]:
				var u := (i + q.x) / steps * t
				st.set_normal(n)
				st.set_uv(Vector2(q.y * 0.5 + 0.5, u))
				st.add_vertex(push * u + global_basis.inverse() * Vector3.DOWN * 0.5 * g * u * u + across * q.y * (1.0 + u * 0.25))
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var m := ShaderMaterial.new()
		m.shader = preload("res://forge/shaders/water_fall.gdshader")
		m.set_shader_parameter("water", Color(look.shallow))
		m.set_shader_parameter("foam", Color(look.foam))
		m.set_shader_parameter("drawn", AmericanoLook.active)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var spray := WaterFX.drops(60, 0.5, 0.05, Color(look.foam))
		spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		spray.emission_sphere_radius = wide * 0.5
		spray.direction = Vector3.UP
		spray.spread = 45.0
		spray.initial_velocity_min = 0.8
		spray.initial_velocity_max = 2.0
		add_child(spray)
		spray.global_position = end
