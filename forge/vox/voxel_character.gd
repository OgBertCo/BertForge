@tool
class_name VoxelCharacter
extends Node3D
## A humanoid built from one .vox file, split into parts by a rig's region boxes (BERT-FORGE §9.5).
## Animations are procedural: idle, walk/run (driven by `move_speed`), jump, aim, cast, slash,
## guard, crouch, sit, talk, flinch, death, ragdoll. The model faces +Z.

@export_file("*.vox") var vox_path := ""
@export_file("*.json") var rig_path := ""

var move_speed := 0.0          # m/s, set by the controller
var airborne := false          # legs tucked, arms out
var aiming := false            # right arm raised forward
var aim_both := false          # both arms raised
var talking := false
var dead := false
var crouching := false
var combat := false            # fighting stance: knees bent, weight forward
var blade_guard := false       # a blade held up and across (block)
var tipsy := 0.0                  # how drunk they look, 0 to 1 (Tipsy)
var drinks := false               # something raised to the mouth
var punches := false              # both fists going as fast as they can (FistStorm)
var sitting := false
var stance := ""               # the whole body busy with something: raise (about to strike) | climb | swim | hang | float | down | sit | ride
var climb_step := 0.0          # metres up the ladder, which moves the hands and feet (climb)
var steer := 0.0               # how far over they hold the wheel or the handlebars, -1..1 (sit, ride)
var twist := 0.0               # the upper body turned round while the legs stay, in radians (in a vehicle)
var ragdoll := false
var scripted := false          # something else drives the limbs through set_pose()
var pose_over := {}            # part -> Vector3 rotation held over the normal animation (cutscene poses)
var pose_sway := {}            # part -> Vector3 amount it rocks by
var pose_hz := 1.5
var looking := false           # the head follows look_dir (pitch, yaw) instead of idling
var look_dir := Vector2.ZERO

var parts := {}                # name -> pivot Node3D
var part_mesh := {}            # name -> MeshInstance3D
var part_parent := {}          # name -> parent part name ("" = root)
var meshes: Array[MeshInstance3D] = []

const CAST_TIME := 0.28
const SLASH_TIME := 0.32
const SHARP := 22.0            # metres from the camera up to which every picture shows them anew

var _slash_t := 0.0
var _slash_kind := ""
var _cast_t := 0.0
var _cast_right := true
var _rest := {}                # name -> rest position
var _phase := 0.0
var _t := 0.0
var _due := 0.0                # since the limbs last moved
var _every := 0.0
var _flash := 0.0
var _flinch := 0.0
var _fade := 0.0
var _kept_in := false              # keep_inside() has a box
var _voxel := 0.03
var _rig := {}
var _held := {}                # socket -> Node3D
var _worn: Array[Node3D] = []
var _offset := Vector3.ZERO
var _flail_t := 0.0
var _flail := {}
var _ease := 0.35              # how far joints move toward their pose this frame

static var _mesh_cache := {}


func _ready() -> void:
	build()


func build() -> void:
	for c in get_children():
		if c.has_meta("rig_part"):
			remove_child(c)
			c.queue_free()
	parts.clear()
	part_mesh.clear()
	part_parent.clear()
	meshes.clear()
	_rest.clear()
	_held.clear()
	if vox_path == "" or rig_path == "":
		return
	var f := FileAccess.open(rig_path, FileAccess.READ)
	if f == null:
		push_error("VoxelCharacter: missing rig %s" % rig_path)
		return
	_rig = JSON.parse_string(f.get_as_text())
	_voxel = _rig.voxel_size
	var d := VoxLoader.load_data(vox_path)
	if d == null:
		return
	var part_list: Array = _rig.parts
	var part_meshes := _part_meshes(vox_path, d, part_list)
	var root_v := _vec(_rig.root)
	# create pivots (parents first: torso and thighs have no parent)
	var pending := part_list.duplicate()
	var guard := 0
	while not pending.is_empty() and guard < 20:
		guard += 1
		for p in pending.duplicate():
			var parent_name: String = p.parent
			if parent_name != "" and not parts.has(parent_name):
				continue
			var pivot := Node3D.new()
			pivot.name = p.name
			var pv := _vec(p.pivot)
			var parent_node: Node3D = self
			var parent_pivot := root_v
			if parent_name != "":
				parent_node = parts[parent_name]
				parent_pivot = _part_pivot(parent_name)
			pivot.position = (pv - parent_pivot) * _voxel
			if parent_name == "":
				pivot.set_meta("rig_part", true)
			parent_node.add_child(pivot)
			parts[p.name] = pivot
			_rest[p.name] = pivot.position
			var mi := MeshInstance3D.new()
			mi.mesh = part_meshes[p.name]
			mi.layers = Layers.R_ACTOR
			pivot.add_child(mi)
			meshes.append(mi)
			part_mesh[p.name] = mi
			part_parent[p.name] = parent_name
			pending.erase(p)


func _part_pivot(n: String) -> Vector3:
	for p in _rig.parts:
		if p.name == n:
			return _vec(p.pivot)
	return Vector3.ZERO


static func _vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## Splits the model into per-part meshes (first matching region wins). Cached.
func _part_meshes(path: String, d: VoxLoader.VoxData, part_list: Array) -> Dictionary:
	var key := "%s|%f" % [path, _voxel]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var mask := PackedByteArray()
	mask.resize(d.grid.size())
	for z in d.size.z:
		for y in d.size.y:
			for x in d.size.x:
				var i := (z * d.size.y + y) * d.size.x + x
				if d.grid[i] == 0:
					continue
				for pi in part_list.size():
					var p: Dictionary = part_list[pi]
					var mn: Array = p.min
					var mx: Array = p.max
					if x >= mn[0] and x <= mx[0] and y >= mn[1] and y <= mx[1] and z >= mn[2] and z <= mx[2]:
						mask[i] = pi + 1
						break
	var out := {}
	for pi in part_list.size():
		var p: Dictionary = part_list[pi]
		out[p.name] = VoxLoader.build_mesh(d, _voxel, _vec(p.pivot), mask, pi + 1)
	_mesh_cache[key] = out
	return out


static func clear_cache() -> void:
	_mesh_cache.clear()


## Attaches a node (a focus model) to a rig socket such as "hand_r".
func attach(socket: String, node: Node3D) -> void:
	if not _rig.has("sockets") or not _rig.sockets.has(socket):
		return
	var s: Dictionary = _rig.sockets[socket]
	var pivot: Node3D = parts[s.part]
	var holder := Node3D.new()
	holder.position = (_vec(s.pos) - _part_pivot(s.part)) * _voxel
	holder.rotation.x = PI / 2.0     # forward when the arm is raised
	pivot.add_child(holder)
	holder.add_child(node)
	_held[socket] = holder


func detach_all() -> void:
	for k in _held:
		_held[k].queue_free()
	_held.clear()


## Something they wear on a part of their body, until they take it all off.
func put_on(part: String, node: Node3D, at: Vector3) -> void:
	if not parts.has(part):
		node.free()
		return
	node.position = at
	(parts[part] as Node3D).add_child(node)
	_worn.append(node)


func take_off() -> void:
	for n in _worn:
		if is_instance_valid(n):
			n.queue_free()
	_worn.clear()


func socket_position(socket: String) -> Vector3:
	if _held.has(socket):
		return _held[socket].global_position
	return global_position + Vector3.UP * 1.3


func cast(right := true) -> void:
	_cast_t = CAST_TIME
	_cast_right = right


## A cut: "slash_r" (high right to low left), "slash_l" (the way back) or "stab".
func slash(kind: String) -> void:
	_slash_t = SLASH_TIME
	_slash_kind = kind


func flash(k := 1.0) -> void:
	_flash = maxf(_flash, k)


func flinch() -> void:
	_flinch = 1.0


## See-through amount (0 opaque .. 1 invisible), dithered in the voxel shader.
func set_fade(a: float) -> void:
	if absf(a - _fade) < 0.01:
		return
	_fade = a
	for m in meshes:
		if is_instance_valid(m):
			m.set_instance_shader_parameter("fade", a)
	for k in _held:
		for g in _held[k].find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).set_instance_shader_parameter("fade", a)


## Nothing of the body is drawn outside this box: its middle, and the way from there to three of its sides. An empty
## transform (the default) lets everything be seen again.
func keep_inside(box := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)) -> void:
	var on := box.basis.determinant() != 0.0
	if not on and not _kept_in:
		return
	_kept_in = on
	var i := box.affine_inverse() if on else box
	for m in meshes:
		if is_instance_valid(m):
			m.set_instance_shader_parameter("cabin_x", Vector4(i.basis.x.x, i.basis.y.x, i.basis.z.x, i.origin.x))
			m.set_instance_shader_parameter("cabin_y", Vector4(i.basis.x.y, i.basis.y.y, i.basis.z.y, i.origin.y))
			m.set_instance_shader_parameter("cabin_z", Vector4(i.basis.x.z, i.basis.y.z, i.basis.z.z, i.origin.z))


## Recolours the whole body through the voxel shader's tint (frozen look, team colours).
func set_tint(c: Color) -> void:
	for m in meshes:
		if is_instance_valid(m):
			m.set_instance_shader_parameter("tint", c)


## The head's box round its pivot, in metres before the node's own scale.
func head_box() -> AABB:
	if part_mesh.has("head") and is_instance_valid(part_mesh.head) and (part_mesh.head as MeshInstance3D).mesh:
		return (part_mesh.head as MeshInstance3D).mesh.get_aabb()
	return AABB(Vector3(-0.13, 0, -0.13), Vector3(0.26, 0.3, 0.26))


## Their chest, the same way.
func torso_box() -> AABB:
	if part_mesh.has("torso") and is_instance_valid(part_mesh.torso) and (part_mesh.torso as MeshInstance3D).mesh:
		return (part_mesh.torso as MeshInstance3D).mesh.get_aabb()
	return AABB(Vector3(-0.2, 0, -0.12), Vector3(0.4, 0.5, 0.24))


## Where the mouth is, in the space of the head.
func mouth() -> Vector3:
	var b := head_box()
	return Vector3(b.get_center().x, b.position.y + b.size.y * 0.24, b.end.z)


## Something between their lips, pointing away from them. It goes with everything else they hold (detach_all).
func put_in_mouth(node: Node3D) -> void:
	if not parts.has("head"):
		return
	var holder := Node3D.new()
	holder.position = mouth()
	(parts.head as Node3D).add_child(holder)
	holder.add_child(node)
	_held["mouth"] = holder


## Off: only the shadow stays (your own body in first person).
func show_body(on: bool) -> void:
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for m in meshes:
		if is_instance_valid(m):
			m.cast_shadow = mode
	for h in _held.values():
		for g in (h as Node).find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = mode
	for n in _worn:
		if is_instance_valid(n):
			n.visible = on


## A facial expression by name, for bodies that have a face to move ("" = neutral).
func set_mood(_mood: String) -> void:
	pass


func set_pose(rots: Dictionary, offset := Vector3.ZERO) -> void:
	_offset = offset
	for n in ["leg_r", "leg_l", "torso"]:
		if parts.has(n):
			parts[n].position = _rest[n] + offset
	for n in rots:
		if parts.has(n):
			parts[n].rotation = rots[n]


func play_death(backward := true) -> void:
	if dead:
		return
	dead = true
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "rotation:x", -PI / 2.0 if backward else PI / 2.0, 0.45)
	tw.parallel().tween_property(self, "position:y", position.y + 0.15, 0.45)


func _process(delta: float) -> void:
	_due += delta
	if _due < _every:
		return
	delta = _due
	_due = 0.0
	_every = _pace()
	animate(delta)


## Seconds from one movement of the limbs to the next: 0 is every picture. Whoever is too far off for anybody to see the
## difference, or behind the camera with only a shadow to show, moves them less often.
func _pace() -> float:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null or scripted:
		return 0.0
	var to := global_position - cam.global_position
	var d := to.length() * minf(cam.fov / 60.0, 1.0)            # a scope brings them closer
	if d < SHARP:
		return 0.0
	return (0.066 if to.dot(-cam.global_basis.z) < 0.0 else 0.022 if d < SHARP * 3.0 else 0.04) * randf_range(0.85, 1.15)


func animate(delta: float) -> void:
	if parts.is_empty():
		return
	_t += delta
	if dead:
		if _flash > 0.0:             # later on there may be nothing left of them to light up
			_set_flash(maxf(_flash - delta * 4.0, 0.0))
		return
	_flinch = maxf(_flinch - delta * 5.0, 0.0)
	_slash_t = maxf(_slash_t - delta, 0.0)
	_cast_t = maxf(_cast_t - delta, 0.0)
	if _flash > 0.0:
		_set_flash(maxf(_flash - delta * 6.0, 0.0))
	if scripted:
		return
	_ease = 1.0 - pow(0.65, delta * 60.0)      # the same speed at any frame rate
	if ragdoll:
		_pose_ragdoll(delta)
		return
	if stance == "climb":
		_pose_climb()
		return
	if stance == "swim":
		_pose_swim(delta)
	elif stance == "float":
		_pose_float(delta)
	elif stance == "hang":
		_pose_hang()
	elif stance == "down":
		_pose_down()
		return
	elif stance == "ball":
		_pose_ball()
		return
	elif stance == "sit" or stance == "ride":
		_pose_seated(stance == "ride")
	elif crouching:
		_pose_crouch()
	elif sitting:
		_pose_sit()
	else:
		_pose_locomotion(delta)
	_pose_actions()


## Walk / run / idle / aim / talk / jump, with knees and elbows.
## Rotation signs (model faces +Z): leg/arm x < 0 swings forward, shin x > 0 bends the knee,
## forearm x < 0 bends the elbow.
func _pose_locomotion(delta: float) -> void:
	var ratio := clampf(move_speed / 5.0, 0.0, 1.0)
	var run := clampf((move_speed - 3.0) / 3.0, 0.0, 1.0)
	_phase += delta * (4.0 + move_speed * 1.6) * (1.0 if move_speed > 0.2 else 0.0)
	var swing := sin(_phase) * lerpf(0.0, 0.8, ratio)
	var bob := absf(sin(_phase)) * 0.04 * ratio
	var breathe := sin(_t * 1.8) * 0.012
	var knee := lerpf(0.55, 1.25, run) * ratio
	if airborne:
		_root_offset(Vector3.ZERO)
		_pose("leg_r", Vector3(-0.7, 0, 0.05))
		_pose("leg_l", Vector3(0.25, 0, -0.05))
		_pose("shin_r", Vector3(1.1, 0, 0))
		_pose("shin_l", Vector3(0.6, 0, 0))
	elif not combat:
		_root_offset(Vector3(0, -absf(sin(_phase)) * 0.03 * run, 0))
		_pose("leg_r", Vector3(-swing, 0, 0))
		_pose("leg_l", Vector3(swing, 0, 0))
		_pose("shin_r", Vector3(maxf(0.0, sin(_phase + 1.3)) * knee + 0.04, 0, 0))
		_pose("shin_l", Vector3(maxf(0.0, sin(_phase + 1.3 + PI)) * knee + 0.04, 0, 0))
	else:
		var sink := 0.06 + 0.03 * ratio
		_root_offset(Vector3(0, -sink - absf(sin(_phase)) * 0.025 * ratio, 0))
		_pose("leg_r", Vector3(-swing * 0.75 - 0.22, 0, 0.05))
		_pose("leg_l", Vector3(swing * 0.75 - 0.22, 0, -0.05))
		_pose("shin_r", Vector3(maxf(0.0, sin(_phase + 1.3)) * knee * 0.8 + 0.42, 0, 0))
		_pose("shin_l", Vector3(maxf(0.0, sin(_phase + 1.3 + PI)) * knee * 0.8 + 0.42, 0, 0))
	_pose("torso", Vector3(breathe - _flinch * 0.35 + ratio * 0.06 + run * 0.08 + (0.1 if combat else 0.0), sin(_phase) * 0.05 * ratio, 0))
	if parts.has("torso"):
		parts.torso.position = _rest.torso + _offset + Vector3(0, bob, 0)
	var arm_swing := swing * 0.75
	var elbow := 0.18 + ratio * 0.35 + run * 0.65
	if airborne:
		_pose("arm_r", Vector3(-0.4, 0, -0.6))
		_pose("arm_l", Vector3(-0.4, 0, 0.6))
		_pose("forearm_r", Vector3(-0.5, 0, 0))
		_pose("forearm_l", Vector3(-0.5, 0, 0))
	elif aim_both:
		_pose("arm_r", Vector3(-PI / 2.0 + 0.05, 0.12, 0))
		_pose("arm_l", Vector3(-PI / 2.0 + 0.05, -0.12, 0))
		_pose("forearm_r", Vector3(-0.05, 0, 0))
		_pose("forearm_l", Vector3(-0.05, 0, 0))
	elif aiming:
		_pose("arm_r", Vector3(-PI / 2.0 + 0.05, 0.1, 0))
		_pose("forearm_r", Vector3(-0.05, 0, 0))
		_pose("arm_l", Vector3(swing * 0.3 - 0.2, 0, -0.15))
		_pose("forearm_l", Vector3(-0.6, 0, 0))
	elif combat:
		_pose("arm_r", Vector3(-0.55, 0.15, 0.08))
		_pose("forearm_r", Vector3(-0.75, 0, 0))
		_pose("arm_l", Vector3(-0.45, -0.35, -0.1))
		_pose("forearm_l", Vector3(-1.1, 0, 0))
	elif talking:
		_pose("arm_r", Vector3(-0.35 + sin(_t * 2.3) * 0.15, 0, 0.1))
		_pose("forearm_r", Vector3(-0.9 + sin(_t * 3.1) * 0.25, 0, 0))
		_pose("arm_l", Vector3(0.05, 0, -0.06))
		_pose("forearm_l", Vector3(-0.2, 0, 0))
	else:
		_pose("arm_r", Vector3(arm_swing, 0, -0.04 - breathe))
		_pose("arm_l", Vector3(-arm_swing, 0, 0.04 + breathe))
		_pose("forearm_r", Vector3(-elbow - maxf(0.0, -sin(_phase)) * 0.4 * ratio, 0, 0))
		_pose("forearm_l", Vector3(-elbow - maxf(0.0, sin(_phase)) * 0.4 * ratio, 0, 0))
	var look := sin(_t * 0.6) * 0.15 * (1.0 - ratio) if not aiming else 0.0
	if talking:
		look = sin(_t * 3.0) * 0.06
	_pose("head", Vector3(sin(_t * 2.1) * 0.02 + (sin(_t * 9.0) * 0.04 if talking else 0.0), look, 0))


## Hands over hands up a ladder in front of the chest, the opposite foot following each hand.
func _pose_climb() -> void:
	var u := sin(climb_step * PI / 0.6)
	_root_offset(Vector3(0, 0, -0.06))
	_pose("torso", Vector3(0.08, u * 0.08, 0))
	if parts.has("torso"):
		parts.torso.position = _rest.torso + _offset
	_pose("arm_r", Vector3(-2.35 - u * 0.4, 0.1, 0))
	_pose("arm_l", Vector3(-2.35 + u * 0.4, -0.1, 0))
	_pose("forearm_r", Vector3(-0.55 + u * 0.35, 0, 0))
	_pose("forearm_l", Vector3(-0.55 - u * 0.35, 0, 0))
	_pose("leg_r", Vector3(-0.75 + u * 0.45, 0, 0.04))
	_pose("leg_l", Vector3(-0.75 - u * 0.45, 0, -0.04))
	_pose("shin_r", Vector3(1.1 - u * 0.5, 0, 0))
	_pose("shin_l", Vector3(1.1 + u * 0.5, 0, 0))
	_pose("head", Vector3(-0.25, 0, 0))


## A breast stroke, or treading water when not going anywhere.
func _pose_swim(delta: float) -> void:
	var go := clampf(move_speed / 3.0, 0.0, 1.0)
	_phase += delta * lerpf(3.0, 5.5, go)
	var k := sin(_phase)
	_root_offset(Vector3(0, sin(_phase * 0.5) * 0.03, 0))
	_pose("torso", Vector3(lerpf(0.1, 0.9, go), 0, 0))
	if parts.has("torso"):
		parts.torso.position = _rest.torso + _offset
	_pose("head", Vector3(lerpf(0.0, -0.75, go), 0, 0))
	_pose("arm_r", Vector3(lerpf(-0.9, -2.0 - k * 0.5, go), 0, -0.55 - k * 0.45))
	_pose("arm_l", Vector3(lerpf(-0.9, -2.0 - k * 0.5, go), 0, 0.55 + k * 0.45))
	_pose("forearm_r", Vector3(-0.6 - k * 0.3, 0, 0))
	_pose("forearm_l", Vector3(-0.6 - k * 0.3, 0, 0))
	_pose("leg_r", Vector3(lerpf(-0.35, 0.7, go) + k * 0.35, 0, 0.1))
	_pose("leg_l", Vector3(lerpf(-0.35, 0.7, go) - k * 0.35, 0, -0.1))
	_pose("shin_r", Vector3(0.5 - k * 0.35, 0, 0))
	_pose("shin_l", Vector3(0.5 + k * 0.35, 0, 0))


## Nothing under their feet, and nothing that pulls them down: loose at the joints, and the legs trail.
func _pose_float(delta: float) -> void:
	var go := clampf(move_speed / 7.0, 0.0, 1.0)
	_phase += delta * 1.1
	var k := sin(_phase)
	var c := cos(_phase * 0.8)
	_root_offset(Vector3.ZERO)
	_pose("torso", Vector3(lerpf(0.05, 0.3, go) + k * 0.03, 0, c * 0.04))
	if parts.has("torso"):
		parts.torso.position = _rest.torso + _offset
	_pose("head", Vector3(lerpf(0.0, -0.3, go), 0, 0))
	_pose("arm_r", Vector3(-0.35 - k * 0.1, 0, -0.5 - c * 0.08))
	_pose("arm_l", Vector3(-0.35 + c * 0.1, 0, 0.5 + k * 0.08))
	_pose("forearm_r", Vector3(-0.7, 0, 0))
	_pose("forearm_l", Vector3(-0.7, 0, 0))
	_pose("leg_r", Vector3(lerpf(-0.5, 0.35, go) + k * 0.1, 0, 0.08))
	_pose("leg_l", Vector3(lerpf(-0.15, 0.55, go) - k * 0.1, 0, -0.08))
	_pose("shin_r", Vector3(lerpf(0.9, 0.6, go), 0, 0))
	_pose("shin_l", Vector3(lerpf(0.5, 0.9, go), 0, 0))


## From a handle or a rope: up on the left arm, legs trailing. The other hand is for a gun.
func _pose_hang() -> void:
	var go := clampf(move_speed / 12.0, 0.0, 1.0)
	var k := sin(_t * 3.2)
	_root_offset(Vector3.ZERO)
	_pose("torso", Vector3(0.12 + go * 0.2, k * 0.04, 0.06))
	if parts.has("torso"):
		parts.torso.position = _rest.torso + _offset
	_pose("arm_l", Vector3(-2.95 - go * 0.1, 0, -0.12))
	_pose("forearm_l", Vector3(-0.12, 0, 0))
	if aiming or aim_both:
		_pose("arm_r", Vector3(-PI / 2.0 + 0.05, 0.1, 0))
		_pose("forearm_r", Vector3(-0.05, 0, 0))
	else:
		_pose("arm_r", Vector3(-2.75 - go * 0.1, 0, 0.1))
		_pose("forearm_r", Vector3(-0.3, 0, 0))
	_pose("leg_r", Vector3(0.15 + go * 0.5 + k * 0.08, 0, 0.04))
	_pose("leg_l", Vector3(-0.35 + go * 0.55 - k * 0.08, 0, -0.04))
	_pose("shin_r", Vector3(0.7, 0, 0))
	_pose("shin_l", Vector3(0.95, 0, 0))
	_pose("head", Vector3(-0.1, 0, 0))


## On both knees, holding on.
func _pose_down() -> void:
	_root_offset(Vector3(0, -0.4, 0))
	_pose("leg_r", Vector3(-0.25, 0, 0.1))
	_pose("leg_l", Vector3(-0.1, 0, -0.1))
	_pose("shin_r", Vector3(1.8, 0, 0))
	_pose("shin_l", Vector3(1.65, 0, 0))
	_pose("torso", Vector3(0.6 + sin(_t * 2.6) * 0.04, 0, 0.08))
	if parts.has("torso"):
		parts.torso.position = _rest.torso + _offset
	_pose("arm_r", Vector3(-0.35, 0.3, 0.1))
	_pose("forearm_r", Vector3(-1.5, 0, 0))
	_pose("arm_l", Vector3(-0.75, 0, -0.05))
	_pose("forearm_l", Vector3(-0.2, 0, 0))
	_pose("head", Vector3(0.35, 0, 0))


## Casting, slashing and guarding sit on top of whatever the legs are doing.
func _pose_actions() -> void:
	if not parts.has("arm_r"):
		return
	if stance == "raise":           # both arms going up, trembling at the top
		var up := Vector3(-2.7 + sin(_t * 40.0) * 0.05, 0, 0)
		_pose("arm_r", up)
		_pose("arm_l", up)
		_pose("forearm_r", Vector3(-0.35, 0, 0))
		_pose("forearm_l", Vector3(-0.35, 0, 0))
		return
	if drinks:                      # hand to the mouth, head back
		_pose("arm_r", Vector3(-1.65, 0.62, 0.0))
		_pose("forearm_r", Vector3(-0.85, 0.45, 0))
		_pose("head", Vector3(-0.32 if not _held.has("mouth") else 0.06, -0.12, 0))
		return
	if punches:
		for x: float in [-1.0, 1.0]:
			var u := 0.5 + 0.5 * sin(_t * 46.0 + (PI if x < 0.0 else 0.0))
			var k := "r" if x < 0.0 else "l"
			parts["arm_" + k].rotation = Vector3(lerpf(-0.75, -1.62, u), lerpf(0.10, -0.24, u) * x, 0.0)
			parts["forearm_" + k].rotation = Vector3(lerpf(-1.75, -0.05, u), 0, 0)
		return
	if blade_guard:
		_pose("arm_r", Vector3(-1.2, 0.6, 0.1))
		_pose("forearm_r", Vector3(-1.1, 0, 0))
		_pose("arm_l", Vector3(-1.0, -0.5, -0.05))
		_pose("forearm_l", Vector3(-1.2, 0, 0))
	if _slash_t > 0.0:
		var u := 1.0 - _slash_t / SLASH_TIME
		var e := u * u * (3.0 - 2.0 * u)
		match _slash_kind:
			"slash_r":
				parts.arm_r.rotation = Vector3(lerpf(-2.5, -0.55, e), lerpf(0.7, -0.55, e), 0.1)
				parts.forearm_r.rotation = Vector3(lerpf(-0.6, -0.2, e), 0, 0)
			"slash_l":
				parts.arm_r.rotation = Vector3(lerpf(-1.6, -1.3, e), lerpf(-0.9, 0.9, e), 0.1)
				parts.forearm_r.rotation = Vector3(lerpf(-0.9, -0.1, e), 0, 0)
			_:
				var k := sin(u * PI)
				parts.arm_r.rotation = Vector3(-0.9 - k * 0.7, 0.2, 0.05)
				parts.forearm_r.rotation = Vector3(-0.9 + k * 0.85, 0, 0)
		if parts.has("torso"):
			var side := 1.0 if _slash_kind == "slash_r" else (-1.0 if _slash_kind == "slash_l" else 0.0)
			parts.torso.rotation.y = (0.35 - e * 0.7) * side
	if _cast_t > 0.0:
		var k := sin((1.0 - _cast_t / CAST_TIME) * PI)
		var arm := "arm_r" if _cast_right else "arm_l"
		var fore := "forearm_r" if _cast_right else "forearm_l"
		parts[arm].rotation = Vector3(-PI / 2.0 + 0.1 - k * 0.15, 0.15 * (1 if _cast_right else -1), 0)
		parts[fore].rotation = Vector3(-0.5 + k * 0.45, 0, 0)


## Knees to the chest, chin down: going over in a roll (ForgePlayer._tuck turns them).
func _pose_ball() -> void:
	_root_offset(Vector3(0, -0.32, 0))
	for s: Array in [["_r", 1.0], ["_l", -1.0]]:
		_pose("leg" + s[0], Vector3(-2.1, 0, 0.12 * s[1]))
		_pose("shin" + s[0], Vector3(2.2, 0, 0))
		_pose("arm" + s[0], Vector3(-1.1, -0.25 * s[1], 0.1 * s[1]))
		_pose("forearm" + s[0], Vector3(-1.2, 0, 0))
	_pose("torso", Vector3(0.55, 0, 0))
	if parts.has("torso"):
		parts.torso.position = _rest.torso + _offset
	_pose("head", Vector3(0.5, 0, 0))


func _pose_crouch() -> void:
	_root_offset(Vector3(0, -0.36, 0))
	_pose("leg_r", Vector3(-1.35, 0, 0.1))
	_pose("shin_r", Vector3(1.4, 0, 0))
	_pose("leg_l", Vector3(0.05, 0, -0.08))
	_pose("shin_l", Vector3(PI / 2.0 + 0.05, 0, 0))
	_pose("torso", Vector3(0.28 + sin(_t * 2.2) * 0.02 - _flinch * 0.3, 0, 0))
	if parts.has("torso"):
		parts.torso.position = _rest.torso + _offset
	if aiming:
		_pose("arm_r", Vector3(-PI / 2.0 + 0.12, 0.18, 0))
		_pose("forearm_r", Vector3(-0.18, 0, 0))
		_pose("head", Vector3(-0.2, 0, 0))
	else:
		_pose("arm_r", Vector3(-0.7, 0.2, 0.1))
		_pose("forearm_r", Vector3(-1.2, 0, 0))
		_pose("arm_l", Vector3(-0.5, -0.3, -0.1))
		_pose("forearm_l", Vector3(-1.3, 0, 0))
		_pose("head", Vector3(0.1, sin(_t * 1.3) * 0.35, 0))


## In a vehicle, with the hips where the seat is: at a wheel with the legs out in front, or astride something with
## handlebars. With a gun up they turn from the waist.
func _pose_seated(astride: bool) -> void:
	_root_offset(Vector3.ZERO)
	var shake := sin(_t * 31.0) * 0.006
	_pose("torso", Vector3((0.42 if astride else -0.12) + shake - _flinch * 0.3, twist, 0))
	if parts.has("torso"):
		parts.torso.position = _rest.torso + _offset
	_pose("leg_r", Vector3(-1.2 if astride else -1.42, 0.0, 0.42 if astride else 0.1))
	_pose("leg_l", Vector3(-1.2 if astride else -1.42, 0.0, -0.42 if astride else -0.1))
	_pose("shin_r", Vector3(1.55 if astride else 0.85, 0, 0))
	_pose("shin_l", Vector3(1.55 if astride else 0.85, 0, 0))
	if aiming or aim_both:
		_pose("arm_r", Vector3(-PI / 2.0 + 0.05 - (0.42 if astride else -0.12), 0.1, 0))
		_pose("forearm_r", Vector3(-0.05, 0, 0))
		_pose("arm_l", Vector3(-PI / 2.0 + 0.05 - (0.42 if astride else -0.12) if aim_both else -0.6, -0.1, 0))
		_pose("forearm_l", Vector3(-0.05 if aim_both else -0.9, 0, 0))
	else:
		_pose("arm_r", Vector3((-1.45 if astride else -1.02) - steer * 0.22, 0.16, 0.12))
		_pose("arm_l", Vector3((-1.45 if astride else -1.02) + steer * 0.22, -0.16, -0.12))
		_pose("forearm_r", Vector3(-0.25 if astride else -0.55, 0.1, 0))
		_pose("forearm_l", Vector3(-0.25 if astride else -0.55, -0.1, 0))
	_pose("head", Vector3(-0.36 if astride else 0.06, -steer * 0.3, 0))


func _pose_sit() -> void:
	_root_offset(Vector3(0, -0.38, 0.05))
	_pose("leg_r", Vector3(-PI / 2.0 + 0.1, 0, 0.08))
	_pose("leg_l", Vector3(-PI / 2.0 + 0.1, 0, -0.08))
	_pose("shin_r", Vector3(PI / 2.0 - 0.1, 0, 0))
	_pose("shin_l", Vector3(PI / 2.0 - 0.1, 0, 0))
	_pose("torso", Vector3(-0.08 + sin(_t * 1.6) * 0.015, 0, 0))
	if parts.has("torso"):
		parts.torso.position = _rest.torso + _offset
	var gesture := sin(_t * 2.1) * 0.15 if talking else 0.0
	_pose("arm_r", Vector3(-0.55 + gesture, 0, 0.12))
	_pose("forearm_r", Vector3(-1.1 - gesture, 0, 0))
	_pose("arm_l", Vector3(-0.2, 0, -0.15))
	_pose("forearm_l", Vector3(-0.5, 0, 0))
	_pose("head", Vector3(sin(_t * 0.9) * 0.05, sin(_t * 0.7) * 0.25, 0))


func _pose_ragdoll(delta: float) -> void:
	_root_offset(Vector3.ZERO)
	_flail_t -= delta
	if _flail_t <= 0.0:
		_flail_t = randf_range(0.12, 0.3)
		for n in ["arm_r", "arm_l", "leg_r", "leg_l"]:
			_flail[n] = Vector3(randf_range(-2.6, 0.8), 0, randf_range(-0.9, 0.9))
		for n in ["forearm_r", "forearm_l"]:
			_flail[n] = Vector3(randf_range(-1.6, 0.0), 0, 0)
		for n in ["shin_r", "shin_l"]:
			_flail[n] = Vector3(randf_range(0.0, 1.8), 0, 0)
		_flail["head"] = Vector3(randf_range(-0.5, 0.5), randf_range(-0.6, 0.6), 0)
	for n in _flail:
		_pose(n, _flail[n])


## Moves the hip-level parts (torso + thighs) together, e.g. to crouch or bounce.
func _root_offset(o: Vector3) -> void:
	_offset = _offset.lerp(o, _ease * 0.86)
	for n in ["leg_r", "leg_l"]:
		if parts.has(n):
			parts[n].position = _rest[n] + _offset


func _pose(n: String, r: Vector3) -> void:
	if not parts.has(n):
		return
	var k := _ease
	if pose_over.has(n) or pose_sway.has(n):
		r = pose_over.get(n, r)
		if pose_sway.has(n):
			r += (pose_sway[n] as Vector3) * sin(_t * TAU * pose_hz)
		k *= 0.55                  # poses settle a little slower than steps
	if looking and n == "head":
		r = Vector3(look_dir.x, look_dir.y, r.z)
		k *= 0.4
	var p: Node3D = parts[n]
	p.rotation = p.rotation.lerp(r, k)


func _set_flash(v: float) -> void:
	_flash = v
	for m in meshes:
		m.set_instance_shader_parameter("hit_flash", v)


# ------------------------------------------------------------ physics ragdoll

## Joint limits per part, in the part's rest frame (radians): [x_lo, x_hi, y, z].
const JOINT_LIMITS := {
	"head": [-0.6, 0.7, 0.6, 0.35],
	"arm_r": [-2.6, 0.9, 0.6, 1.3], "arm_l": [-2.6, 0.9, 0.6, 1.3],
	"forearm_r": [-2.4, 0.0, 0.15, 0.1], "forearm_l": [-2.4, 0.0, 0.15, 0.1],
	"leg_r": [-1.7, 0.5, 0.3, 0.6], "leg_l": [-1.7, 0.5, 0.3, 0.6],
	"shin_r": [0.0, 2.3, 0.1, 0.1], "shin_l": [0.0, 2.3, 0.1, 0.1],
	"foot_r": [-0.5, 0.6, 0.1, 0.1], "foot_l": [-0.5, 0.6, 0.1, 0.1],
}
const PART_MASS := {"torso": 28.0, "head": 6.0, "arm_r": 3.0, "arm_l": 3.0, "forearm_r": 2.0,
	"forearm_l": 2.0, "leg_r": 8.0, "leg_l": 8.0, "shin_r": 5.0, "shin_l": 5.0, "foot_r": 1.5, "foot_l": 1.5}


## The box a part falls as, round its own pivot (empty = no such part).
func _ragdoll_box(n: String) -> AABB:
	var mi: MeshInstance3D = part_mesh[n]
	return mi.mesh.get_aabb() if mi.mesh else AABB()


func _ragdoll_take(n: String, body: RigidBody3D) -> void:
	(part_mesh[n] as MeshInstance3D).reparent(body, true)


func _ragdoll_done(_root: Node3D, _bodies: Dictionary) -> void:
	pass


## Turns this character into a jointed physics ragdoll in the current scene and drops what
## it was holding. The VoxelCharacter is left empty, so the caller can free it.
func make_ragdoll(velocity: Vector3, spin := 3.0, hit_part := "torso", hit_velocity := Vector3.ZERO) -> Node3D:
	var scene := get_tree().current_scene
	_set_flash(0.0)
	var root := Node3D.new()
	root.name = "Ragdoll"
	scene.add_child(root)
	var bodies := {}
	for n in parts:
		var pivot: Node3D = parts[n]
		var aabb := _ragdoll_box(n)
		if aabb.size == Vector3.ZERO:
			continue
		var body := RigidBody3D.new()
		body.collision_layer = Layers.CORPSE
		body.collision_mask = Layers.WORLD
		body.mass = PART_MASS.get(n, 3.0)
		body.linear_damp = 0.4
		body.angular_damp = 2.5
		body.continuous_cd = true
		root.add_child(body)
		body.global_transform = pivot.global_transform
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = (aabb.size * 0.97).max(Vector3(0.06, 0.06, 0.06))
		cs.shape = box
		cs.position = aabb.get_center()
		body.add_child(cs)
		_ragdoll_take(n, body)
		bodies[n] = body
	for n in bodies:
		var parent_name: String = part_parent.get(n, "")
		if parent_name == "" and n != "torso":
			parent_name = "torso"
		if parent_name == "" or not bodies.has(parent_name):
			continue
		var j := Generic6DOFJoint3D.new()
		root.add_child(j)
		j.global_transform = parts[n].global_transform
		var lim: Array = JOINT_LIMITS.get(n, [-0.5, 0.5, 0.3, 0.3])
		j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, lim[0])
		j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, lim[1])
		j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -lim[2])
		j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, lim[2])
		j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -lim[3])
		j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, lim[3])
		j.node_a = j.get_path_to(bodies[parent_name])
		j.node_b = j.get_path_to(bodies[n])
	for n in bodies:
		var b: RigidBody3D = bodies[n]
		b.linear_velocity = velocity + Vector3(randf_range(-0.4, 0.4), randf_range(-0.2, 0.3), randf_range(-0.4, 0.4))
		b.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spin
	if bodies.has(hit_part):
		bodies[hit_part].linear_velocity += hit_velocity
	for k in _held:
		var holder: Node3D = _held[k]
		for child in holder.get_children():
			var item := child as GeometryInstance3D
			if item == null:
				continue
			var gb := RigidBody3D.new()
			gb.collision_layer = Layers.CORPSE
			gb.collision_mask = Layers.WORLD
			gb.mass = 2.0
			root.add_child(gb)
			gb.global_transform = item.global_transform
			var gcs := CollisionShape3D.new()
			var gbox := BoxShape3D.new()
			var gaabb := item.get_aabb()
			gbox.size = gaabb.size.max(Vector3(0.04, 0.04, 0.04))
			gcs.shape = gbox
			gcs.position = gaabb.get_center()
			gb.add_child(gcs)
			item.reparent(gb, true)
			gb.linear_velocity = velocity * 0.6 + Vector3(randf_range(-1.5, 1.5), 2.5, randf_range(-1.5, 1.5))
			gb.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	_held.clear()
	dead = true
	_ragdoll_done(root, bodies)
	var root_ref: WeakRef = weakref(root)
	scene.get_tree().create_timer(6.0, false).timeout.connect(func() -> void:
		var r: Node = root_ref.get_ref()
		if r and not r.has_meta("stays"):                 # somebody still has to find it (Stealth)
			r.queue_free())
	return root
