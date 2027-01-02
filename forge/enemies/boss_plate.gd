class_name BossPlate
extends StaticBody3D
## A plate on an enemy's body (BERT-FORGE §7.12, "plates" in its row): it has health of its own, whatever hits it doesn't hit the one behind
## it, and when it's through it falls off. The enemy counts them (Enemy.plates_left) and decides what that means.

var on: Enemy
var which := 0
var hp := 100.0
var gone := false
var team := Combat.TEAM_ENEMY
var _model: Node3D
var _box := AABB()
var _shake := 0.0


## `at`: [x, y, z, yaw in degrees (0 faces the way it faces), times as big]
static func make(e: Enemy, n: int, row: Dictionary, at: Array, tough: float) -> BossPlate:
	var p := BossPlate.new()
	p.on = e
	p.which = n
	p.hp = float(row.get("hp", 100.0)) * tough
	p.name = "Plate_%d" % n
	p.position = Vector3(float(at[0]), float(at[1]), float(at[2]))
	p.rotation.y = deg_to_rad(float(at[3]) if at.size() > 3 else 0.0) + PI
	p.collision_layer = Layers.ACTOR
	p.collision_mask = 0
	var big := float(at[4]) if at.size() > 4 else 1.0
	if row.has("prop"):
		var look := Registry.prop(str(row.prop))
		look["size"] = float(row.get("size", look.get("size", 0.05))) * big
		p._model = Prop.build_model(look)
		Still.make(p._model)
	else:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Space.vec(row.get("box", [0.9, 0.9, 0.12])) * big
		m.mesh = b
		m.material_override = Fx.plain(Color(row.get("color", "#8a93a4")))
		p._model = m
	return p


func _ready() -> void:
	add_to_group("damageable")
	_box = Drifter._bounds(_model)
	_model.position = -_box.get_center()
	add_child(_model)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = _box.size
	cs.shape = b
	add_child(cs)
	on.add_collision_exception_with(self)
	set_process(false)


## The one it's on hears of it, on whichever machine that is.
func take_damage(info: Dictionary) -> Dictionary:
	if gone or not is_instance_valid(on) or not on.is_alive():
		return {"dealt": 0.0}
	_shake = 0.12
	set_process(true)
	return on.take_damage(info.merged({"plate": which}, true))


## Enough? (The host's machine, or the only one.)
func wear(amount: float) -> bool:
	hp -= amount
	return hp <= 0.0


func _process(delta: float) -> void:
	_shake = maxf(_shake - delta, 0.0)
	_model.position = -_box.get_center() + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.16 * _shake
	set_process(_shake > 0.0)


## Off it comes: what was screwed on lies about for a while. `quietly`: it was off before we came.
func drop(quietly := false) -> void:
	if gone:
		return
	gone = true
	collision_layer = 0
	visible = false
	if quietly or not is_inside_tree():
		return
	Sfx.play_at("tear_off", global_position, 3.0, 70.0)
	var out := -(on.global_basis.z if absf(position.x) < 0.2 and position.z < 0.0 else -on.global_basis.z if absf(position.x) < 0.2 else -on.global_basis.x * signf(position.x))
	Fx.burst(self, global_position, out, Color("#ffb25a"), 24, 8.0, 0.07, 3.0, 0.0, 0.6)
	var bit := RigidBody3D.new()
	bit.collision_layer = Layers.CORPSE
	bit.collision_mask = Layers.WORLD
	bit.mass = 30.0
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = _box.size
	cs.shape = b
	bit.add_child(cs)
	var m := _model.duplicate() as Node3D
	m.position = -_box.get_center()
	bit.add_child(m)
	on.get_parent().add_child(bit)
	bit.global_transform = global_transform
	bit.linear_velocity = out * 4.5 + Vector3.UP * 3.5
	bit.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	bit.create_tween().tween_callback(bit.queue_free).set_delay(14.0)
