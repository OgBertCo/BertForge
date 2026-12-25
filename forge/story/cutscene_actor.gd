class_name CutsceneActor
extends RefCounted
## One performer in a cutscene: wraps the player, an NPC, an enemy or a stand-in the scene spawned
## and moves it directly while the scene runs (its own controller is switched off, so nothing
## fights the script). Released actors go straight back to their normal behaviour.

const WALK := 2.2
const RUN := 5.2
const ARRIVE_GAP := 1.4          # walking to another actor stops this far short

## Named poses: part -> [x, y, z] in degrees, laid over whatever the legs are doing. Bodies face +z
## with the right arm on -x: x < 0 swings a limb forward, forearm x < 0 bends the elbow, forearm y
## turns a bent forearm across the chest, right-arm z < 0 lifts it out sideways (left: z > 0).
## "sway" parts rock by that many degrees, "hz" times a second. Games add their own in a POSES
## constant in their cutscenes table.
const POSES := {
	"arms_crossed": {"arm_r": [-30, 0, -6], "forearm_r": [-92, 78, 0], "arm_l": [-38, 0, 6], "forearm_l": [-82, -78, 0]},
	"hips": {"arm_r": [18, 0, -42], "forearm_r": [-38, 0, 74], "arm_l": [18, 0, 42], "forearm_l": [-38, 0, -74]},
	"point": {"arm_r": [-88, 0, 0], "forearm_r": [-2, 0, 0]},
	"point_left": {"arm_l": [-88, 0, 0], "forearm_l": [-2, 0, 0]},
	"wave": {"arm_r": [-8, 0, -128], "forearm_r": [0, 0, -30], "sway": {"forearm_r": [0, 0, 28]}, "hz": 2.2},
	"hands_up": {"arm_r": [-158, 0, -22], "forearm_r": [-14, 0, 0], "arm_l": [-158, 0, 22], "forearm_l": [-14, 0, 0]},
	"cheer": {"arm_r": [-164, 0, -20], "arm_l": [-164, 0, 20], "forearm_r": [-18, 0, 0], "forearm_l": [-18, 0, 0],
		"sway": {"arm_r": [16, 0, 0], "arm_l": [16, 0, 0], "torso": [4, 0, 0]}, "hz": 2.4},
	"think": {"arm_r": [-52, 14, 0], "forearm_r": [-122, 24, 0], "arm_l": [-32, 0, 6], "forearm_l": [-88, -72, 0], "head": [8, -10, 0]},
	"facepalm": {"arm_r": [-66, 24, 0], "forearm_r": [-128, 6, 0], "arm_l": [4, 0, 6], "forearm_l": [-10, 0, 0], "head": [22, 0, 0]},
	"shrug": {"arm_r": [-14, 0, -26], "forearm_r": [-86, -46, 0], "arm_l": [-14, 0, 26], "forearm_l": [-86, 46, 0], "head": [4, 0, 9]},
	"salute": {"arm_r": [-68, 0, -58], "forearm_r": [-126, 40, 0]},
	"present": {"arm_r": [-38, 0, -34], "forearm_r": [-42, -34, 0]},
	"bow": {"torso": [38, 0, 0], "head": [18, 0, 0], "arm_r": [-34, 0, 0], "arm_l": [-34, 0, 0]},
	"slump": {"torso": [16, 0, 0], "head": [30, 0, 0], "arm_r": [-14, 0, 0], "arm_l": [-14, 0, 0], "forearm_r": [-8, 0, 0], "forearm_l": [-8, 0, 0]},
	"look_up": {"head": [-30, 0, 0]},
	"look_down": {"head": [26, 0, 0]},
	"nod": {"sway": {"head": [11, 0, 0]}, "head": [4, 0, 0], "hz": 1.8},
	"shake_head": {"sway": {"head": [0, 22, 0]}, "head": [4, 0, 0], "hz": 1.5},
	"laugh": {"torso": [-5, 0, 0], "head": [-14, 0, 0], "arm_l": [-34, 0, 6], "forearm_l": [-84, -66, 0], "sway": {"torso": [5, 0, 0], "head": [4, 0, 0]}, "hz": 3.4},
	"brace": {"torso": [14, 0, 0], "arm_r": [-62, 0, -16], "forearm_r": [-78, 20, 0], "arm_l": [-62, 0, 16], "forearm_l": [-78, -20, 0]},
}

var scene: Cutscene
var id := ""
var node: Node3D
var body: VoxelCharacter
var yaw := 0.0
var spawned := false
var taken := false
var look: CutsceneActor           # keeps the head turned to them
var _phys := true
var _sitting := false
var _home := Transform3D()
var _props: Array[Node3D] = []


func _init(s: Cutscene, name: String, n: Node3D) -> void:
	scene = s
	id = name
	node = n
	var b: Variant = n.get("body_model")
	if b is VoxelCharacter and is_instance_valid(b):
		body = b
	yaw = _read_yaw()


func alive() -> bool:
	return node != null and is_instance_valid(node) and not node.is_queued_for_deletion()


func _read_yaw() -> float:
	return node.facing() if node.has_method("facing") else node.rotation.y


## Takes the actor off its own controller the first time a step uses it.
func take() -> void:
	if taken or not alive():
		return
	taken = true
	_home = Transform3D(Basis(Vector3.UP, _read_yaw()), node.global_position)
	_phys = node.is_physics_processing()
	node.set_physics_process(false)
	if node.get("velocity") != null:
		node.set("velocity", Vector3.ZERO)
	yaw = _read_yaw()
	if body:
		_sitting = body.sitting
		body.move_speed = 0.0
		body.airborne = false
		body.aiming = false
		body.aim_both = false
		body.crouching = false


## Hands the actor back. `put_back` returns it to where the scene found it.
func release(put_back := false) -> void:
	if not alive():
		return
	for p in _props:
		if is_instance_valid(p):
			p.queue_free()
	_props.clear()
	if not taken:
		return
	taken = false
	if put_back:
		node.global_position = _home.origin
		set_yaw(_home.basis.get_euler().y)
	if body:
		clear_pose()
		body.looking = false
		body.talking = false
		body.crouching = false
		body.move_speed = 0.0
		body.sitting = _sitting
		body.set_mood("")
	if node.has_method("cutscene_moved"):
		node.cutscene_moved()
	node.set_physics_process(_phys)


func display_name() -> String:
	if node.has_method("speaker_name"):
		return node.speaker_name()
	var pr: Variant = node.get("profile")
	if pr is Dictionary and pr.has("name"):
		return pr.name
	return id.capitalize()


func color() -> Color:
	if node.has_method("speaker_color"):
		return node.speaker_color()
	var pr: Variant = node.get("profile")
	if pr is Dictionary and pr.has("color"):
		return Color(pr.color)
	return UiKit.TEXT


# ------------------------------------------------------------------ where they are

func pos() -> Vector3:
	return node.global_position if alive() else Vector3.ZERO


func forward() -> Vector3:
	var y := yaw if taken else _read_yaw()
	return Vector3(-sin(y), 0, -cos(y))


## The middle of the head in world space, and its height in metres (chibi heads are much bigger,
## so framing works from this instead of a fixed distance).
func head() -> Vector3:
	if body and body.part_mesh.has("head") and is_instance_valid(body.part_mesh.head):
		var mi: MeshInstance3D = body.part_mesh.head
		if mi.mesh:
			var c := mi.mesh.get_aabb().get_center()
			return mi.global_transform * c
	return pos() + Vector3.UP * 1.6


func head_height() -> float:
	if body and body.part_mesh.has("head") and is_instance_valid(body.part_mesh.head):
		var mi: MeshInstance3D = body.part_mesh.head
		if mi.mesh:
			return clampf(mi.mesh.get_aabb().size.y * mi.global_basis.get_scale().y, 0.2, 1.4)
	return 0.3


func head_width() -> float:
	if body and body.part_mesh.has("head") and is_instance_valid(body.part_mesh.head):
		var mi: MeshInstance3D = body.part_mesh.head
		if mi.mesh:
			return clampf(mi.mesh.get_aabb().size.x * mi.global_basis.get_scale().x, 0.18, 1.4)
	return 0.26


func set_yaw(y: float) -> void:
	yaw = y
	if node.has_method("set_facing"):
		node.set_facing(y)
	else:
		node.rotation.y = y


func place(p: Vector3, y: float) -> void:
	take()
	node.global_position = scene.ground(p)
	set_yaw(y)
	if node is PhysicsBody3D or node is Node3D:
		node.reset_physics_interpolation()


# ------------------------------------------------------------------ actions (await these)

## Turns on the spot. The feet shuffle on bigger turns.
func turn(to_yaw: float, time := 0.35) -> void:
	take()
	var from := yaw
	var d := wrapf(to_yaw - from, -PI, PI)
	var t := 0.0
	while t < time and not scene.skipping() and alive():
		if body:
			body.move_speed = 0.9 if absf(d) > 0.6 else 0.0
		await scene.tick
		t += scene.dt
		set_yaw(from + d * smoothstep(0.0, 1.0, minf(t / time, 1.0)))
	if alive():
		set_yaw(to_yaw)
		if body:
			body.move_speed = 0.0


func turn_to(p: Vector3, time := 0.35) -> void:
	var to := p - pos()
	if Vector2(to.x, to.z).length() > 0.05:
		await turn(atan2(-to.x, -to.z), time)


## Walks along the level's paths (straight across open floor), then stops at `dest`.
func walk(dest: Vector3, speed := WALK, direct := false) -> void:
	take()
	var pts := PackedVector3Array([dest]) if direct else scene.route(pos(), dest)
	var i := 0
	while i < pts.size() and not scene.skipping() and alive():
		await scene.tick
		var here := node.global_position
		var to := pts[i] - here
		to.y = 0
		var step := speed * scene.dt
		if to.length() <= maxf(step, 0.04):
			i += 1
			if i < pts.size():
				continue
			break
		var dir := to.normalized()
		var p := here + dir * step
		p.y = here.y + clampf(pts[i].y - here.y, -step * 1.6, step * 1.6)
		node.global_position = scene.ground(p)
		set_yaw(lerp_angle(yaw, atan2(-dir.x, -dir.z), 1.0 - exp(-10.0 * scene.dt)))
		if body:
			body.move_speed = speed
			body.sitting = false
	if alive():
		node.global_position = scene.ground(dest)
		if body:
			body.move_speed = 0.0
			body.sitting = false


## A named pose, or a dictionary in the same format. "" or an empty one lets the arms go.
func pose(p: Variant) -> void:
	take()
	if body == null:
		return
	var d: Dictionary = p if p is Dictionary else scene.pose_def(str(p))
	body.pose_over = _to_radians(d)
	body.pose_sway = _to_radians(d.get("sway", {}))
	body.pose_hz = float(d.get("hz", 1.5))


func clear_pose() -> void:
	if body:
		body.pose_over = {}
		body.pose_sway = {}


static func _to_radians(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		var v: Variant = d[k]
		if v is Array and (v as Array).size() == 3:
			out[k] = Vector3(deg_to_rad(float(v[0])), deg_to_rad(float(v[1])), deg_to_rad(float(v[2])))
		elif v is Vector3:
			out[k] = v
	return out


## Body switches: {"sitting": true, "crouching": false, "aiming": true, "combat": true, ...}.
func flags(d: Dictionary) -> void:
	take()
	if body == null:
		return
	for k in d:
		if k in ["sitting", "crouching", "aiming", "aim_both", "combat", "talking", "blade_guard", "airborne"]:
			body.set(k, d[k] == true)


## Puts a model in a hand until the scene ends: {"weapon": id} | {"prop": id} | {"vox": path, "size": m}.
func hold(o: Dictionary, socket := "hand_r") -> void:
	take()
	if body == null:
		return
	var m: Node3D
	if o.has("weapon"):
		m = BodyUtil.weapon_model(Registry.weapon(str(o.weapon)), 0.012)
	elif o.has("prop"):
		m = Prop.build_model(Registry.prop(str(o.prop)))
		m.scale = Vector3.ONE * float(o.get("scale", 0.3))
	elif o.has("vox") and FileAccess.file_exists(str(o.vox)):
		m = VoxModel.make(str(o.vox), float(o.get("size", 0.02)))
	if m == null:
		return
	var holder := Node3D.new()
	holder.add_child(m)
	body.attach(socket, holder)
	_props.append(holder)


func drop() -> void:
	take()
	if body:
		body.detach_all()
	_props.clear()


## A symbol that pops up over the head: "!", "?", "...".
func emote(text: String, col := UiKit.GOLD, time := 1.2) -> void:
	if scene.skipping() or not alive():
		return
	var l := Label3D.new()
	l.text = text
	l.font_size = 160
	l.pixel_size = 0.0024
	l.outline_size = 36
	l.outline_modulate = Color(0.05, 0.04, 0.06)
	l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	scene.stage().add_child(l)
	l.global_position = head() + Vector3.UP * (head_height() * 0.5 + 0.26)
	l.scale = Vector3.ONE * 0.2
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(maxf(time - 0.4, 0.1))
	tw.tween_property(l, "scale", Vector3.ONE * 0.01, 0.2)
	tw.tween_callback(l.queue_free)


## Per frame: keeps the head turned toward whoever they are looking at.
func update() -> void:
	if body == null or not alive() or not taken:
		return
	if look == null or not look.alive():
		body.looking = false
		return
	var to := look.head() - head()
	var flat := Vector2(to.x, to.z).length()
	var side := wrapf(atan2(-to.x, -to.z) - yaw, -PI, PI)
	body.looking = true
	body.look_dir = Vector2(clampf(-atan2(to.y, maxf(flat, 0.1)), -0.5, 0.5), clampf(side, -1.1, 1.1))
