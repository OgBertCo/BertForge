class_name LiquidPuddle
extends Area3D
## A flammable puddle (oil, spilled fuel, a thrown flask): soaks whoever walks through it, and
## catches fire from gunfire, blasts or flames, burning everything standing in it.

var radius := 1.7
var life := 45.0                # seconds; INF for level-placed puddles
var lit := false
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _burn_t := 0.0
var _source: Node


func _ready() -> void:
	add_to_group("puddle")
	collision_layer = 0
	collision_mask = Layers.PLAYER | Layers.ACTOR
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = 1.2
	cs.shape = cyl
	cs.position.y = 0.6
	add_child(cs)
	_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.02
	cm.radial_segments = 12
	_mesh.mesh = cm
	_mesh.position.y = 0.02
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.08, 0.07, 0.05, 0.85)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.roughness = 0.05
	_mat.metallic = 0.6
	_mesh.material_override = Fx.keep(_mat)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	body_entered.connect(_on_body)


## Whoever lit it, if they're still there.
func _by() -> Node:
	return _source if is_instance_valid(_source) else null


func _on_body(b: Node) -> void:
	if lit:
		FireSystem.ignite(b, _by(), global_position)
	elif PlayScene.mine(b) and (b.is_in_group("combatant") or b.is_in_group("npc")):
		FireSystem.soak(b, FireSystem.SOAK_TIME)


func light(source: Node = null) -> void:
	if lit:
		return
	lit = true
	_source = source
	_burn_t = 10.0
	if PlayScene.mine(self):
		FireSystem.ignite(self, source, global_position)
	else:
		FireSystem.light_copy(self)
	Sfx.play_at("explosion", global_position, -10.0)
	for b in get_overlapping_bodies():
		FireSystem.ignite(b, source, global_position)


func flammable() -> bool:
	return true


func _physics_process(delta: float) -> void:
	if lit:
		_burn_t -= delta
		_mat.albedo_color = Color(0.15, 0.08, 0.03, clampf(_burn_t / 10.0, 0.2, 0.85))
		for b in get_overlapping_bodies():
			if not FireSystem.is_burning(b):
				FireSystem.ignite(b, _by(), global_position)
		if _burn_t <= 0.0:
			queue_free()
		return
	if life != INF:
		life -= delta
		if life < 3.0:
			_mat.albedo_color.a = 0.85 * maxf(life / 3.0, 0.0)
		if life <= 0.0:
			queue_free()
