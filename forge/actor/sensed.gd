class_name Sensed
extends Node
## Shows someone through walls for a while: a coloured figure that appears only while they're out of
## sight (BERT-FORGE §8). Sense abilities call mark(); it ends by itself, and with whoever wears it.

const FADE := 0.35
const LOOK_EVERY := 0.1

var left := 0.0
var _mat: ShaderMaterial
var _meshes: Array[MeshInstance3D] = []
var _strength := 0.0
var _look_t := 0.0
var _hidden := false


static func mark(who: Node3D, seconds: float, color := Color(1.0, 0.30, 0.20)) -> Sensed:
	var s := on(who)
	if s == null:
		s = Sensed.new()
		s.name = "Sensed"
		who.add_child(s)
		s._wear(who)
	s.left = maxf(s.left, seconds)
	s._mat.set_shader_parameter("color", color)
	return s


## The mark somebody wears now, or null.
static func on(who: Node) -> Sensed:
	return who.get_node_or_null("Sensed") as Sensed


## Is it on screen at the moment? Not in plain view, and never during a cutscene.
func showing() -> bool:
	return _strength > 0.05


func _wear(who: Node3D) -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://forge/shaders/sensed.gdshader")
	_mat.render_priority = 10
	for m: MeshInstance3D in who.find_children("*", "MeshInstance3D", true, false):
		if m.name != "Ink":
			m.material_overlay = _mat
			_meshes.append(m)


func _process(delta: float) -> void:
	if Cutscene.active():
		_strength = 0.0            # the clock waits for the scene to end as well
	else:
		left -= delta
		_look_t -= delta
		if _look_t <= 0.0:
			_look_t = LOOK_EVERY
			_hidden = _out_of_sight()
		_strength = move_toward(_strength, 1.0 if _hidden and left > FADE else 0.0, delta / FADE)
	_mat.set_shader_parameter("strength", _strength)
	_mat.set_shader_parameter("middle", (get_parent() as Node3D).global_position + Vector3.UP * 0.9)
	if left <= 0.0 and _strength <= 0.0:
		queue_free()


func _out_of_sight() -> bool:
	var who := get_parent() as Node3D
	var cam := who.get_viewport().get_camera_3d()
	if cam == null:
		return false
	var space := who.get_world_3d().direct_space_state
	for h: float in [1.6, 0.9]:
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, who.global_position + Vector3.UP * h, Layers.WORLD)
		if space.intersect_ray(q).is_empty():
			return false
	return true


func _exit_tree() -> void:
	_mat.set_shader_parameter("strength", 0.0)
	for m in _meshes:
		if is_instance_valid(m) and m.material_overlay == _mat:
			m.material_overlay = null
