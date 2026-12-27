class_name BodyCarry
extends RefCounted
## A ForgePlayer with a body over the shoulder (BERT-FORGE §7.13): slower, without weapons, and only a crouch or a walk. The
## key for using things puts it down again; so does anything that needs both hands.

const PACE := 0.62               # of the usual speed

var p: ForgePlayer
var rag: Node3D
var _torso: RigidBody3D
var _at := 0.0                   # it takes a moment to get it up there


func _init(player: ForgePlayer) -> void:
	p = player


func can() -> bool:
	return rag == null and not p.dead and not p.hands_busy() and not p.hangs() and p.is_on_floor()


func take(body: Node3D) -> void:
	_torso = Stealth.torso(body)
	if not can() or _torso == null:
		return
	rag = body
	_at = 0.0
	rag.set_meta("carried", true)
	for b in rag.get_children():
		if b is RigidBody3D:
			(b as RigidBody3D).collision_mask = 0            # or its feet catch on every doorpost
			(b as RigidBody3D).sleeping = false
	_torso.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	_torso.freeze = true
	p.sprinting = false
	Sfx.play_at("slide", p.global_position, -8.0, 14.0)


func drop() -> void:
	if rag == null:
		return
	if is_instance_valid(rag):
		rag.remove_meta("carried")
		_torso.freeze = false
		for b in rag.get_children():
			if b is RigidBody3D:
				(b as RigidBody3D).collision_mask = Layers.WORLD
				(b as RigidBody3D).linear_velocity = p.velocity * 0.5 - p.global_basis.z * 0.8
				(b as RigidBody3D).angular_velocity *= 0.2
		Sfx.play_at("land", p.global_position, -8.0, 14.0)
	rag = null


func tick(real: float) -> void:
	if rag == null:
		return
	if not is_instance_valid(rag) or p.dead:
		drop()
		return
	_at = minf(_at + real * 2.6, 1.0)
	var side := p.global_basis.x
	var over := p.head.global_position + side * 0.34 - Vector3.UP * 0.16 + p.global_basis.z * 0.12
	if p.camera_mode == "fp":          # far enough round the corner of the eye that you know it's there
		over += side * 0.26 - Vector3.UP * 0.2 - p.global_basis.z * 0.45
	var lying := Basis(side, Vector3.UP, side.cross(Vector3.UP)).orthonormalized() * Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3.UP, PI)
	var goal := Transform3D(lying, over)
	_torso.global_transform = _torso.global_transform.interpolate_with(goal, clampf(_at * _at, 0.05, 1.0))
	if p.sliding or p.rolling or p.mantling or p.hurdling:
		drop()
