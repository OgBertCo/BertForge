class_name Trap
extends Area3D
## Floor traps that hurt players and enemies alike (BERT-FORGE §6.11):
## spike plate (step on: 28 damage and a slow, re-arms), caltrops (slow and bleed while inside),
## tripwire (a laser across the cell: crossing it sets off a 4 m blast, once).
## Worked by a switch or a clock (§10.11), the spikes are up while it's on and gone while it's off, and the laser is lit
## while it's on.

var kind := "spike_trap"        # spike_trap | caltrops | tripwire
var armed := true
var along_z := false
var _rearm := 0.0
var _spikes: MeshInstance3D
var _beam: MeshInstance3D
var _inside: Array = []
var _tick := 0.0
var _wired := false
var _up := false                 # wired spikes are out
var _spent := false


func _ready() -> void:
	add_to_group("trap")
	collision_layer = 0
	collision_mask = Layers.PLAYER | Layers.ACTOR
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	if kind == "tripwire":
		bs.size = Vector3(0.3, 0.6, LevelData.CELL) if along_z else Vector3(LevelData.CELL, 0.6, 0.3)
		cs.position.y = 0.35
	else:
		bs.size = Vector3(2.4, 0.5, 2.4)
		cs.position.y = 0.25
	cs.shape = bs
	add_child(cs)
	match kind:
		"spike_trap":
			var plate := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(2.4, 0.06, 2.4)
			plate.mesh = pm
			plate.position.y = 0.03
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.35, 0.33, 0.3)
			m.metallic = 0.6
			plate.material_override = m
			add_child(plate)
			_spikes = MeshInstance3D.new()
			var sm := PrismMesh.new()
			sm.size = Vector3(2.0, 0.5, 2.0)
			_spikes.mesh = sm
			_spikes.position.y = -0.3
			var smat := StandardMaterial3D.new()
			smat.albedo_color = Color(0.75, 0.75, 0.8)
			smat.metallic = 0.9
			_spikes.material_override = smat
			add_child(_spikes)
		"caltrops":
			for i in 14:
				var c := MeshInstance3D.new()
				var tm := PrismMesh.new()
				tm.size = Vector3(0.12, 0.1, 0.12)
				c.mesh = tm
				c.position = Vector3(randf_range(-1.1, 1.1), 0.05, randf_range(-1.1, 1.1))
				c.rotation.y = randf() * TAU
				add_child(c)
		"tripwire":
			_beam = MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.02, 0.02, LevelData.CELL) if along_z else Vector3(LevelData.CELL, 0.02, 0.02)
			_beam.mesh = bm
			_beam.position.y = 0.35
			var lm := StandardMaterial3D.new()
			lm.albedo_color = Color(1, 0.15, 0.1)
			lm.emission_enabled = true
			lm.emission = Color(1, 0.15, 0.1)
			lm.emission_energy_multiplier = 3.0
			lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_beam.material_override = lm
			add_child(_beam)
	body_entered.connect(_on_enter)
	body_exited.connect(func(b: Node) -> void: _inside.erase(b))


func set_power(yes: bool) -> void:
	_wired = true
	match kind:
		"spike_trap":
			armed = false
			if yes == _up:
				return
			_up = yes
			_tick = 0.0
			create_tween().tween_property(_spikes, "position:y", 0.25 if yes else -0.3, 0.06 if yes else 0.3)
			if yes:
				Sfx.play_at("blade_hit", global_position, -4.0, 30.0)
		"tripwire":
			armed = yes and not _spent
			_beam.visible = armed
			if armed and not _inside.is_empty():
				_set_off()


func _on_enter(b: Node) -> void:
	if not (b.is_in_group("combatant") or b.is_in_group("npc")):
		return
	_inside.append(b)
	if armed:
		_set_off()


func _set_off() -> void:
	match kind:
		"spike_trap":
			armed = false
			_rearm = 3.0
			var tw := create_tween()
			tw.tween_property(_spikes, "position:y", 0.25, 0.06)
			tw.tween_interval(1.0)
			tw.tween_property(_spikes, "position:y", -0.3, 0.4)
			Sfx.play_at("blade_hit", global_position, 2.0)
			for t in _inside:
				_hurt(t, 28.0)
				if t.has_method("slow") and PlayScene.mine(t):
					t.slow(2.0, 0.5)
		"tripwire":
			if _spent:
				return
			armed = false
			_spent = true
			_beam.visible = false
			Sfx.play_at("beep", global_position, 2.0)
			await get_tree().create_timer(0.35, false).timeout
			Sfx.play_at("explosion", global_position, 6.0)
			Fx.explosion(self, global_position + Vector3.UP * 0.4, 4.0)
			Combat.blast(self, global_position + Vector3.UP * 0.4, 4.0, 70.0, null)
			FireSystem.on_blast(self, global_position, 4.0)


func _hurt(t: Node, amount: float) -> void:
	if not is_instance_valid(t) or not PlayScene.mine(t):
		return
	Combat.apply(t, {"amount": amount, "point": (t as Node3D).global_position + Vector3.UP * 0.3, "dir": Vector3.UP,
		"source": null, "kind": "melee", "headshot_ok": false, "trap": self})


func net_state() -> Dictionary:
	return {"spent": true} if _spent else {}


func net_load(d: Dictionary) -> void:
	if d.has("spent"):
		_set_off()


func _physics_process(delta: float) -> void:
	if _rearm > 0.0:
		_rearm -= delta
		if _rearm <= 0.0:
			armed = true
	if _up:
		_tick -= delta
		if _tick <= 0.0 and not _inside.is_empty():
			_tick = 0.8
			for t in _inside:
				_hurt(t, 24.0)
	if kind == "caltrops":
		_tick -= delta
		if _tick <= 0.0:
			_tick = 0.5
			for t in _inside:
				if is_instance_valid(t) and PlayScene.mine(t):
					if t.has_method("slow"):
						t.slow(1.0, 0.4)
					_hurt(t, 1.5)
