class_name TPCamera
extends Node3D
## Third-person shoulder camera add-on (BERT-FORGE §12.2). Never goes through walls: it pushes in
## toward the character (snap in, hold, ease out) and the body dithers see-through up close.
## Works for ForgePlayer (combat) and ExplorePlayer (hubs): the target needs yaw, pitch, body_model.

const BOOM := 3.7
const BOOM_ADS := 1.6
const SHOULDER := 0.75
const PIVOT_Y := 1.72
const PROBE := 0.24

var target: Node3D
var camera: Camera3D
var shoulder_side := 1.0
var roll := 0.0
var ads := 0.0
var boom := BOOM
var shoulder := SHOULDER
var pivot_y := PIVOT_Y
var rides := Vector3.INF         # where a vehicle has them (Riding): it looks at that, and doesn't lean and shake along with them
var _yaw_node: Node3D
var _pitch_node: Node3D
var _dist := BOOM
var _hold := 0.0
var _active := false


func _ready() -> void:
	top_level = true
	global_basis = Basis.IDENTITY      # going top-level keeps the target's turn, and yaw would add it again
	_yaw_node = Node3D.new()
	add_child(_yaw_node)
	_pitch_node = Node3D.new()
	_yaw_node.add_child(_pitch_node)
	camera = Camera3D.new()
	camera.fov = float(Game.settings.fov)
	camera.near = 0.05
	camera.far = GridLevel.sight(get_tree())
	camera.cull_mask = 0xFFFFF & ~Layers.R_VIEWMODEL
	add_child(camera)
	camera.top_level = true


func set_active(on: bool) -> void:
	_active = on
	if camera:
		camera.current = on
	if not on and target and target.get("body_model"):
		var bm: VoxelCharacter = target.body_model
		if bm:
			bm.set_fade(0.0)


func _physics_process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var real := Game.real_delta(delta)
	var loose: bool = target.get("loose") == true                # any way up (Exoframe, Afloat): then it's turned as their body is
	var stands := target.global_basis.orthonormalized() if loose else Basis.IDENTITY
	global_position = (target.global_position if rides == Vector3.INF else rides) + stands.y * pivot_y
	_yaw_node.basis = stands if loose else Basis(Vector3.UP, float(target.get("yaw")))
	_pitch_node.rotation.x = 0.0 if loose else float(target.get("pitch"))
	if not _active:
		return
	var b := _pitch_node.global_basis
	var pivot := _yaw_node.global_position
	var want_boom := lerpf(boom, BOOM_ADS, ads)
	var side := b.x * shoulder * shoulder_side
	var shoulder_pos := pivot + side * _sweep(pivot, side)
	var want := _sweep(shoulder_pos, b.z * want_boom) * want_boom
	if want < _dist - 0.02:
		_dist = want
		_hold = 0.45                                   # snap in
	elif _hold > 0.0:
		_hold -= real                                  # hold: stops pumping past shelf ends
	else:
		_dist = lerpf(_dist, want, 1.0 - exp(-2.5 * real * 2.0))
	var t := Transform3D(b, shoulder_pos + b.z * _dist)
	t.basis = t.basis.rotated(t.basis.z, roll)
	var sh := Game.shake_amount
	if sh > 0.0:
		t.origin += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * sh * 0.08
	camera.global_transform = t
	var ads_fov: float = target.weapons.ads_fov() if target.get("weapons") else 58.0
	camera.fov = lerpf(float(Game.settings.fov), ads_fov + 10.0, ads)
	var close := minf(camera.global_position.distance_to(pivot), camera.global_position.distance_to(target.global_position + stands.y * 0.9))
	var bm: Variant = target.get("body_model")
	if bm and is_instance_valid(bm):
		(bm as VoxelCharacter).set_fade(clampf((1.35 - close) / 0.7, 0.0, 0.75) if camera.current else 0.0)


## Fraction (0..1) of `motion` a probe sphere can travel from `from` before touching the world.
func _sweep(from: Vector3, motion: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var sp := SphereShape3D.new()
	sp.radius = PROBE
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sp
	q.transform = Transform3D(Basis(), from)
	q.motion = motion
	q.collision_mask = Layers.WORLD
	var r := space.cast_motion(q)
	return r[0] if r.size() > 0 else 1.0


## World point under the crosshair (for muzzle-to-aim-point shots).
func aim_point(max_dist := 200.0, exclude: Array = []) -> Vector3:
	var t := camera.global_transform
	var hit := Combat.ray(get_world_3d().direct_space_state, t.origin, t.origin - t.basis.z * max_dist, exclude)
	return hit.position if not hit.is_empty() else t.origin - t.basis.z * max_dist
