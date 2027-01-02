@tool
class_name AmericanoCharacter
extends VoxelCharacter
## A Chibi no Americano body (BERT-FORGE §9.7): smooth, inked and cel-shaded, built by AmericanoBody
## from a recipe in the game's `bodies` table. It stands in for a VoxelCharacter anywhere, with the
## same animations, sockets, fades, flashes and ragdoll, and adds a face (moods, blinking, talking),
## feet that stay level, and hair and cloth that trail behind.

## Expressions. open: eyes, arc: smiling eyes (1 = on), up / tilt / quirk: brows (metres, radians),
## blush, mouth: how open, smile, wide: mouth width, skew, look [x, y].
const MOODS := {
	"": {},
	"happy": {"smile": 0.8, "wide": 0.5, "up": 0.006, "blush": 0.35},
	"laugh": {"arc": 1.0, "mouth": 0.85, "smile": 0.6, "wide": 0.45, "up": 0.010, "blush": 0.5},
	"smug": {"open": 0.62, "smile": 0.7, "skew": 0.25, "wide": 0.25, "quirk": 0.012, "tilt": 0.05},
	"angry": {"open": 0.86, "tilt": 0.34, "up": -0.010, "smile": -0.6, "wide": 0.15},
	"determined": {"open": 0.92, "tilt": 0.22, "up": -0.006, "smile": -0.15, "wide": 0.1},
	"sad": {"open": 0.80, "tilt": -0.32, "up": 0.006, "smile": -0.75, "look": [0, -0.6]},
	"worried": {"tilt": -0.26, "up": 0.010, "smile": -0.4, "wide": -0.2, "skew": 0.10},
	"surprised": {"open": 1.18, "up": 0.020, "mouth": 0.55, "wide": -0.35},
	"scared": {"open": 1.14, "tilt": -0.24, "up": 0.014, "mouth": 0.45, "smile": -0.5, "wide": 0.2},
	"hurt": {"open": 0.05, "tilt": 0.25, "up": -0.004, "mouth": 0.35, "smile": -0.6, "wide": 0.3},
	"tired": {"open": 0.42, "tilt": -0.10, "up": -0.002, "smile": -0.2},
	"asleep": {"open": 0.0, "smile": 0.1},
	"bored": {"open": 0.55, "smile": -0.1, "look": [0.7, 0.1]},
	"tipsy": {"open": 0.66, "blush": 0.9, "smile": 0.7, "wide": 0.2, "skew": 0.14, "tilt": -0.22, "up": 0.006, "quirk": 0.010},
}
const FACE_KEYS := ["open", "arc", "up", "tilt", "quirk", "blush", "mouth", "smile", "wide", "skew", "lx", "ly"]
const BONES := AmericanoBody.BONES

@export var body_id := ""
var recipe := {}                   # set instead of body_id for a body that's in no table
var arm_out := 0.17                # how far the arms rest from the body, radians

var mood := ""                   # "" = neutral, or determined while fighting
var skeleton: Skeleton3D
var info := {}                     # what AmericanoBody.model returned
var _face_now := {}
var _blink_t := 2.0
var _blink := 0.0
var _hair := Vector3.ZERO          # spring state, world space: where the hair has trailed to
var _hair_v := Vector3.ZERO
var _cloth := Vector3.ZERO
var _cloth_v := Vector3.ZERO
var _last_head := Vector3.INF
var _last_hip := Vector3.INF
var _face_sent := []

static var _materials := {}


static func create(id: String, r := {}) -> AmericanoCharacter:
	var c := AmericanoCharacter.new()
	c.body_id = id
	c.recipe = r
	return c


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
	var r: Dictionary = recipe if not recipe.is_empty() else Registry.body(body_id)
	if r.is_empty():
		push_warning("Chibi no Americano: no body '%s'" % body_id)
		return
	info = AmericanoBody.model(body_id if recipe.is_empty() else "", r)
	arm_out = float(r.get("arm_out", 0.17))
	var pv: Dictionary = info.pivots
	# the same shape of rig a .vox body has, in metres
	_voxel = 1.0
	var list := []
	for n in BONES:
		var p: Vector3 = pv[n]
		list.append({"name": n, "parent": AmericanoBody.PARENT.get(n, ""), "pivot": [p.x, p.y, p.z]})
	var socks := {}
	for k: String in info.sockets:
		var sp: Vector3 = info.sockets[k].pos
		socks[k] = {"part": info.sockets[k].part, "pos": [sp.x, sp.y, sp.z]}
	_rig = {"voxel_size": 1.0, "root": [0, 0, 0], "parts": list, "sockets": socks}
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton"
	skeleton.set_meta("rig_part", true)
	for n in BONES:
		var b := skeleton.add_bone(n)
		skeleton.set_bone_rest(b, Transform3D(Basis(), pv[n]))
	skeleton.reset_bone_poses()
	add_child(skeleton)
	var skin := skeleton.create_skin_from_rest_transforms()
	for k in ["mesh", "ink"]:
		var mi := MeshInstance3D.new()
		mi.name = "Body" if k == "mesh" else "Ink"
		mi.mesh = info[k]
		mi.layers = Layers.R_ACTOR
		mi.skin = skin
		mi.material_override = material(info) if k == "mesh" else ink_material(float(r.get("ink_width", 1.0)))
		if k == "ink":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 0.4
		skeleton.add_child(mi)
		mi.skeleton = mi.get_path_to(skeleton)
		meshes.append(mi)
	for n in BONES:
		var pivot := Node3D.new()
		pivot.name = n
		var parent: String = AmericanoBody.PARENT.get(n, "")
		var holder: Node3D = parts[parent] if parent != "" else self
		pivot.position = (pv[n] as Vector3) - (pv[parent] as Vector3 if parent != "" else Vector3.ZERO)
		if parent == "":
			pivot.set_meta("rig_part", true)
		holder.add_child(pivot)
		parts[n] = pivot
		_rest[n] = pivot.position
		part_parent[n] = parent
	_face_now = {}
	for k in FACE_KEYS:
		_face_now[k] = 1.0 if k == "open" else 0.0
	_face_sent = []
	_last_head = Vector3.INF
	_sync()


## One material per face; everything else about a body is in its mesh.
static func material(inf: Dictionary) -> ShaderMaterial:
	var f: Dictionary = inf.face
	var key := str(f) + str(inf.head_scale) + str(inf.ink_color)
	if _materials.has(key):
		return _materials[key]
	var m := ShaderMaterial.new()
	m.shader = preload("res://forge/shaders/americano.gdshader")
	m.set_shader_parameter("ink_color", inf.ink_color)
	m.set_shader_parameter("head_scale", inf.head_scale)
	m.set_shader_parameter("eye", Vector4(f.eye_x, f.eye_y, f.eye_w, f.eye_h))
	m.set_shader_parameter("brow", Vector4(f.brow_len, f.brow_thick, f.brow_gap, float(f.brow_tilt)))
	m.set_shader_parameter("mouth", Vector4(f.mouth_x, f.mouth_y, f.mouth_w, f.mouth_thick))
	m.set_shader_parameter("nose", Vector2(f.nose, f.nose_y))
	for k in ["lash", "blush", "stubble", "freckles", "lid", "pupil", "lid_tilt"]:
		m.set_shader_parameter(k, float(f[k]))
	for k in ["iris", "brow_color"]:
		if str(f[k]) != "":
			m.set_shader_parameter(k, Color(str(f[k])))
	_materials[key] = m
	return m


static func ink_material(width := 1.0) -> ShaderMaterial:
	var key := "ink%.2f" % width
	if not _materials.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://forge/shaders/americano_ink.gdshader")
		m.set_shader_parameter("width", 0.0130 * width)
		_materials[key] = m
	return _materials[key]


static func clear_cache() -> void:
	AmericanoBody.clear_cache()
	_materials.clear()


## The ink line would give the hidden body away, so it goes as well.
func show_body(on: bool) -> void:
	super(on)
	if meshes.size() > 1 and is_instance_valid(meshes[1]):
		meshes[1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		meshes[1].visible = on


func set_mood(m: String) -> void:
	mood = m if MOODS.has(m) else ""


func head_box() -> AABB:
	var b: AABB = info.get("boxes", {}).get("head", AABB(Vector3(-0.3, 1.2, -0.3), Vector3(0.6, 0.6, 0.6)))
	return AABB(b.position - (info.pivots.head as Vector3), b.size)


func torso_box() -> AABB:
	var b: AABB = info.get("boxes", {}).get("torso", AABB(Vector3(-0.2, 0.8, -0.14), Vector3(0.4, 0.5, 0.28)))
	return AABB(b.position - (info.pivots.torso as Vector3), b.size)


func mouth() -> Vector3:
	return (info.mouth as Vector3) - (info.pivots.head as Vector3)


func animate(delta: float) -> void:
	super(delta)
	if parts.is_empty() or skeleton == null:
		return
	if not scripted and not dead:
		_level_feet()
	_animate_face(delta)
	_trail(delta)
	_sync()


## Arms rest away from the sides, so sleeves never sink into the coat; raised arms aim true.
func _pose(n: String, r: Vector3) -> void:
	if (n == "arm_r" or n == "arm_l") and not (pose_over.has(n)):
		var k := clampf(1.0 - absf(r.x) / 1.3, 0.0, 1.0) * arm_out
		r.z += -k if n == "arm_r" else k
	super(n, r)


## Sitting and kneeling lower the hips by the length of this body's own thigh.
func _root_offset(o: Vector3) -> void:
	if crouching or sitting:
		o.y *= (info.pivots.leg_r.y - info.pivots.shin_r.y) / 0.40
	super(o)


## Soles stay flat on the floor whatever the leg does, except for the push off behind.
func _level_feet() -> void:
	for sd in ["r", "l"]:
		var leg: Node3D = parts["leg_" + sd]
		var shin: Node3D = parts["shin_" + sd]
		var foot: Node3D = parts["foot_" + sd]
		var lean := leg.rotation.x + shin.rotation.x
		var want := clampf(-lean, -0.9, 0.9)
		if airborne or ragdoll:
			want = 0.45
		elif lean > 0.0 and not crouching and not sitting:
			want *= 0.45           # behind: the heel lifts and the toe trails
		foot.rotation.x = lerpf(foot.rotation.x, want, _ease)


# ------------------------------------------------------------------ face

func _animate_face(delta: float) -> void:
	var m: Dictionary = MOODS.get(mood if mood != "" else "tipsy" if tipsy > 0.3 else "determined" if combat or aiming or aim_both else "", {})
	if dead:
		m = {"open": 0.0, "smile": -0.3}
	elif _flinch > 0.15:
		m = MOODS.hurt
	var look: Array = m.get("look", [0, 0])
	var k := 1.0 - exp(-delta * 14.0)
	for key: String in FACE_KEYS:
		var want := float(m.get(key, 1.0 if key == "open" else 0.0))
		if key == "lx":
			want = float(look[0])
		elif key == "ly":
			want = float(look[1])
		elif key == "arc":
			_face_now.arc = want
			continue
		elif key == "mouth" and talking:
			# syllables: quick, uneven, and shut now and then
			var s := sin(_t * 17.0) * 0.5 + sin(_t * 11.3 + 1.7) * 0.5
			want = clampf(0.30 + s * 0.55, 0.0, 0.85)
		_face_now[key] = lerpf(_face_now[key], want, 1.0 - exp(-delta * 30.0) if key == "mouth" and talking else k)
	_blink_t -= delta
	if _blink_t <= 0.0:
		_blink_t = randf_range(1.8, 5.0) if randf() > 0.15 else 0.22
		_blink = 0.13
	_blink = maxf(_blink - delta, 0.0)
	var open := float(_face_now.open) * (0.0 if _blink > 0.03 and not dead else 1.0)
	var send := [Vector4(open, _face_now.arc, _face_now.lx, _face_now.ly), Vector4(_face_now.up, _face_now.tilt, _face_now.quirk, _face_now.blush),
		Vector4(_face_now.mouth, _face_now.smile, _face_now.wide, _face_now.skew)]
	if send != _face_sent and is_instance_valid(meshes[0]):
		_face_sent = send
		meshes[0].set_instance_shader_parameter("eyes_now", send[0])
		meshes[0].set_instance_shader_parameter("brows_now", send[1])
		meshes[0].set_instance_shader_parameter("mouth_now", send[2])


# ------------------------------------------------------------------ hair and cloth

## Two springs, one hung from the head and one from the hips. Stepped in even slices, so they move
## the same at any frame rate.
func _trail(delta: float) -> void:
	if not is_inside_tree() or delta <= 0.0:
		return
	var head: Vector3 = (parts.head as Node3D).global_transform * Vector3(0, 0.25, 0)
	var hip: Vector3 = (parts.torso as Node3D).global_position
	if _last_head == Vector3.INF or head.distance_to(_last_head) > 1.5:      # first frame, or teleported
		_last_head = head
		_last_hip = hip
	var hv := (head - _last_head) / delta
	var cv := (hip - _last_hip) / delta
	_last_head = head
	_last_hip = hip
	var wind := Vector3(sin(_t * 1.3), 0, cos(_t * 1.7)) * 0.010
	var hair_to := (-hv * 0.034).limit_length(0.17) + wind
	var cloth_to := (-cv * 0.026).limit_length(0.13) + wind
	hair_to.y = clampf(hair_to.y, -0.05, 0.12)
	cloth_to.y = clampf(cloth_to.y, -0.04, 0.10)
	var steps := clampi(ceili(delta * 240.0), 1, 24)
	var h := minf(delta, 0.1) / steps
	for i in steps:
		_hair_v += ((hair_to - _hair) * 190.0 - _hair_v * 13.0) * h
		_hair += _hair_v * h
		_cloth_v += ((cloth_to - _cloth) * 150.0 - _cloth_v * 13.0) * h
		_cloth += _cloth_v * h
	var inv := skeleton.global_basis.inverse()
	var a := inv * _hair
	var b := inv * _cloth
	for m in meshes:
		if is_instance_valid(m):
			m.set_instance_shader_parameter("sway", a)
			m.set_instance_shader_parameter("sway_cloth", b)


func _sync() -> void:
	var at := {}
	for i in BONES.size():
		var n := BONES[i]
		var t: Transform3D = (parts[n] as Node3D).transform
		var p: String = part_parent[n]
		if p != "":
			t = (at[p] as Transform3D) * t
		at[n] = t
		skeleton.set_bone_pose(i, t)


# ------------------------------------------------------------------ ragdoll

func _ragdoll_box(n: String) -> AABB:
	var b: AABB = info.boxes.get(n, AABB())
	return AABB(b.position - (info.pivots[n] as Vector3), b.size * Vector3(0.86, 0.94, 0.86))


func _ragdoll_take(_n: String, _body: RigidBody3D) -> void:
	pass


## The whole skin goes along in one piece, its bones following the falling limbs.
func _ragdoll_done(root: Node3D, bodies: Dictionary) -> void:
	set_mood("asleep")
	meshes[0].set_instance_shader_parameter("eyes_now", Vector4(0, 0, 0, 0))
	var c := AmericanoCorpse.new()
	c.bodies = bodies
	c.skeleton = skeleton
	root.add_child(c)
	skeleton.reparent(c, true)
	skeleton = null
