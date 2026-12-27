class_name HazardFixture
extends StaticBody3D
## Shoot-to-trigger fixtures (BERT-FORGE §6.11): a gas pipe (30 s of choking gas), a
## steam valve (60 s of blinding steam that also puts fires out) and an electrical box (arcs to
## everyone within ~5 m for damage, knockback and a stun; re-arms after a while).

var kind := "gas_pipe"          # gas_pipe | steam_valve | shock_box
var used := false
var rearm := 0.0
var _mesh: MeshInstance3D
var _glow: MeshInstance3D

const COLORS := {"gas_pipe": Color(0.5, 0.85, 0.3), "steam_valve": Color(0.85, 0.9, 1.0), "shock_box": Color(0.4, 0.8, 1.0)}


func _ready() -> void:
	add_to_group("damageable")
	add_to_group("hazard")
	collision_layer = Layers.WORLD | Layers.BARRIER
	collision_mask = 0
	var size := Vector3(0.7, 1.0, 0.45) if kind == "shock_box" else Vector3(0.5, 2.4, 0.5)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position.y = size.y * 0.5 + (0.8 if kind == "shock_box" else 0.0)
	add_child(cs)
	_mesh = MeshInstance3D.new()
	if kind == "shock_box":
		var bm := BoxMesh.new()
		bm.size = size
		_mesh.mesh = bm
	else:
		var cm := CylinderMesh.new()
		cm.top_radius = 0.22
		cm.bottom_radius = 0.22
		cm.height = size.y
		_mesh.mesh = cm
	_mesh.position = cs.position
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.45, 0.47, 0.5) if kind != "gas_pipe" else Color(0.75, 0.7, 0.2)
	m.metallic = 0.7
	m.roughness = 0.35
	_mesh.material_override = m
	add_child(_mesh)
	_glow = MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.3, 0.12, 0.06) if kind == "shock_box" else Vector3(0.5, 0.18, 0.5)
	_glow.mesh = gm
	_glow.position = cs.position + (Vector3(0, 0.25, size.z * 0.5 + 0.02) if kind == "shock_box" else Vector3(0, 0.3, 0))
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = COLORS[kind]
	gmat.emission_enabled = true
	gmat.emission = COLORS[kind]
	gmat.emission_energy_multiplier = 2.0
	_glow.material_override = gmat
	add_child(_glow)


func _physics_process(delta: float) -> void:
	if rearm > 0.0:
		rearm -= delta
		if rearm <= 0.0:
			used = false
			_glow.visible = true


## Worked by a switch (§10.11) it goes off when that is on, as if somebody had shot it.
func set_power(yes: bool) -> void:
	if yes and not used:
		trigger()


func take_damage(info: Dictionary) -> Dictionary:
	if used:
		Fx.sparks(self, info.get("point", global_position), Vector3.UP)
		return {}
	trigger(info.get("source", null))
	return {"dealt": 0.0}


func trigger(source: Node = null) -> void:
	used = true
	_glow.visible = false
	var root := get_tree().current_scene
	match kind:
		"gas_pipe", "steam_valve":
			var c := HazardCloud.new()
			c.kind = "gas" if kind == "gas_pipe" else "steam"
			c.life = 30.0 if kind == "gas_pipe" else 60.0
			c.source = source
			root.add_child(c)
			c.global_position = global_position + Vector3.UP * 0.2
			Sfx.play_at("dash", global_position, 4.0)
			Fx.burst(self, global_position + Vector3.UP * 1.6, Vector3.UP, COLORS[kind], 20, 4.0, 0.2, 0.5, -1.0, 1.0)
		"shock_box":
			rearm = 12.0
			_shock(source)
	for lv in get_tree().get_nodes_in_group("level"):
		(lv as GridLevel).alert_near(global_position, 18.0, null)


func _shock(source: Node) -> void:
	var c := global_position + Vector3.UP * 1.2
	var sky := Weather.here(get_tree())
	var reach := 8.0 if sky and sky.plays and sky.wet > 0.5 and sky.open_at(global_position) else 5.0       # wet ground carries it further
	Sfx.play_at("emp", c, 4.0)
	Fx.burst(self, c, Vector3.UP, Color(0.5, 0.85, 1.0), 30, 6.0, 0.05, 4.0, 10.0, 0.5)
	for t in get_tree().get_nodes_in_group("combatant") + get_tree().get_nodes_in_group("npc"):
		var n := t as Node3D
		var to := n.global_position + Vector3.UP - c
		if to.length() > reach:
			continue
		if not Combat.line_clear(get_world_3d().direct_space_state, c, n.global_position + Vector3.UP, [self, n]):
			continue
		_arc(c, n.global_position + Vector3.UP * 1.1)
		var dir := Vector3(to.x, 0, to.z).normalized()
		Combat.apply(n, {"amount": 25.0, "point": n.global_position + Vector3.UP, "dir": dir, "source": null,
			"kind": "energy", "launch": dir * 9.0 + Vector3.UP * 3.0, "stun": 1.5})
		if n.has_method("emp") and PlayScene.mine(n):
			n.emp(3.0)
	for p in get_tree().get_nodes_in_group("puddle"):
		if (p as Node3D).global_position.distance_to(global_position) < 5.0:
			(p as LiquidPuddle).light(source)


func net_state() -> Dictionary:
	return {"used": true} if used else {}


func net_load(d: Dictionary) -> void:
	if d.has("used") and not used:
		trigger()


## A jagged lightning line between two points.
func _arc(a: Vector3, b: Vector3) -> void:
	var pts: Array[Vector3] = [a]
	for i in range(1, 6):
		pts.append(a.lerp(b, i / 6.0) + Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3)))
	pts.append(b)
	for i in pts.size() - 1:
		Fx.beam(self, pts[i], pts[i + 1], Color(0.55, 0.85, 1.0), 0.05, 0.25)
