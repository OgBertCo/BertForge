class_name GroundMark
extends Node3D
## The warning on the floor before something lands there: an outline as big as the danger, filling up until
## it strikes. A circle, or a lane for something coming straight at you.

var time := 1.0
var _t := 0.0
var _fill: MeshInstance3D
var _lane := false


## `at` is the middle, on the floor.
static func circle(world: Node, at: Vector3, radius: float, time_: float, color := UiKit.DANGER) -> GroundMark:
	var m := _new(world, at, time_)
	if m:
		m._parts(_annulus(radius * 0.93, radius), _annulus(0.0, radius), color)
	return m


## A lane from `from`, `length` long and `width` wide, going `dir`.
static func lane(world: Node, from: Vector3, dir: Vector3, length: float, width: float, time_: float, color := UiKit.DANGER) -> GroundMark:
	var m := _new(world, from, time_)
	if m:
		m._lane = true
		m.rotation.y = atan2(-dir.x, -dir.z)
		var e := 0.08
		var w := width * 0.5
		m._parts(_quads([[-w, 0, -w + e, length], [w - e, 0, w, length], [-w, length - e, w, length]]), _quads([[-w, 0, w, length]]), color)
	return m


static func _new(world: Node, at: Vector3, time_: float) -> GroundMark:
	if world == null or not world.is_inside_tree() or world.get_tree().current_scene == null:
		return null
	var m := GroundMark.new()
	m.time = maxf(time_, 0.05)
	world.get_tree().current_scene.add_child(m)
	m.global_position = at + Vector3.UP * 0.06
	return m


func _parts(rim: Mesh, fill: Mesh, color: Color) -> void:
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = rim if i == 0 else fill
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(color, 0.9 if i == 0 else 0.32)
		mi.material_override = Fx.keep(m)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		if i == 1:
			_fill = mi
	_grow(0.0)


func _physics_process(delta: float) -> void:
	_t += delta
	_grow(clampf(_t / time, 0.0, 1.0))
	if _t >= time:
		queue_free()


func _grow(k: float) -> void:
	_fill.scale = Vector3(1, 1, maxf(k, 0.01)) if _lane else Vector3(maxf(k, 0.01), 1, maxf(k, 0.01))


static func _annulus(a: float, b: float) -> ArrayMesh:
	var v := PackedVector3Array()
	for i in 40:
		var p := Vector3(cos(TAU * i / 40.0), 0, sin(TAU * i / 40.0))
		var q := Vector3(cos(TAU * (i + 1) / 40.0), 0, sin(TAU * (i + 1) / 40.0))
		v.append_array([p * a, p * b, q * b, p * a, q * b, q * a])
	return _mesh(v)


## Rectangles [x0, forward from, x1, forward to].
static func _quads(list: Array) -> ArrayMesh:
	var v := PackedVector3Array()
	for r: Array in list:
		var a := Vector3(r[0], 0, -r[1])
		var b := Vector3(r[2], 0, -r[1])
		var c := Vector3(r[2], 0, -r[3])
		var d := Vector3(r[0], 0, -r[3])
		v.append_array([a, b, c, a, c, d])
	return _mesh(v)


static func _mesh(v: PackedVector3Array) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
