class_name HazardCloud
extends Area3D
## Gas and steam clouds (BERT-FORGE §6.11). Gas hurts everyone inside, blinds enemies and blocks
## their sight lines. Steam blinds enemies who walk in (once each) and puts fires out.

var kind := "gas"               # gas | steam
var radius := 4.0
var life := 30.0
var dps := 6.0
var source: Node
var _fx: CPUParticles3D
var _blinded := {}
var _tick := 0.0


func _ready() -> void:
	add_to_group("hazard_cloud")
	if kind == "gas":
		add_to_group("sight_blocker")
	collision_layer = 0
	collision_mask = Layers.PLAYER | Layers.ACTOR
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = radius
	cs.shape = sp
	cs.position.y = radius * 0.5
	add_child(cs)
	_fx = CPUParticles3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.9
	_fx.mesh = bm
	_fx.amount = 60
	_fx.lifetime = 3.0
	_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_fx.emission_sphere_radius = radius * 0.8
	_fx.gravity = Vector3(0, 0.15 if kind == "gas" else 0.8, 0)
	_fx.initial_velocity_max = 0.3
	_fx.scale_amount_min = 0.8
	_fx.scale_amount_max = 2.2
	var grad := Gradient.new()
	var col := Color(0.55, 0.85, 0.3, 0.32) if kind == "gas" else Color(0.9, 0.93, 0.97, 0.28)
	grad.set_color(0, Color(col, 0.0))
	grad.add_point(0.3, col)
	grad.set_color(1, Color(col, 0.0))
	_fx.color_ramp = grad
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_fx.material_override = Fx.keep(m)
	_fx.position.y = radius * 0.4
	add_child(_fx)
	Sfx.play_at("slide", global_position, 2.0)


func _physics_process(delta: float) -> void:
	life -= delta
	if life < 2.0:
		_fx.emitting = false
	if life <= 0.0:
		queue_free()
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.25
	for b in get_overlapping_bodies():
		if not PlayScene.mine(b):
			continue
		if kind == "gas":
			if b.has_method("take_damage") and (not b.has_method("is_alive") or b.is_alive()):
				b.take_damage({"amount": dps * 0.25, "point": (b as Node3D).global_position + Vector3.UP, "dir": Vector3.UP,
					"source": null, "kind": "gas", "headshot_ok": false})
			if b is Enemy:
				(b as Enemy).blind(1.0)
			if b is ForgePlayer and (b as ForgePlayer).is_local:
				(b as ForgePlayer).hurt_flash = maxf((b as ForgePlayer).hurt_flash, 0.25)
		else:
			FireSystem.extinguish(b)
			if b is Enemy and not _blinded.has(b):
				_blinded[b] = true
				(b as Enemy).blind(5.0)
	if kind == "steam":
		for f in get_tree().get_nodes_in_group("burning"):
			if (f as Node3D).global_position.distance_to(global_position) < radius and (f as Burning).copy == false:
				f.queue_free()


## True if the segment a-b passes through any sight-blocking cloud.
static func blocks(tree: SceneTree, a: Vector3, b: Vector3) -> bool:
	for c in tree.get_nodes_in_group("sight_blocker"):
		var cl := c as HazardCloud
		var center := cl.global_position + Vector3.UP * cl.radius * 0.5
		var ab := b - a
		var t := clampf((center - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		if (a + ab * t).distance_to(center) < cl.radius * 0.8:
			return true
	return false
