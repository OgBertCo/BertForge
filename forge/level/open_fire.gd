class_name OpenFire
extends Area3D
## A fire to warm up by (BERT-FORGE §7.15): the "fire" of a prop's row, a campfire or a burning barrel. It gives light and
## warmth while it's lit, heavy rain or a blizzard puts it out where it stands in the open, and anybody can light it again.
##   "fire": {"lit": true, "y": 0.2, "wide": 0.25, "high": 0.7, "color": "#ff8c33", "range": 8, "smoke": true}
## Where one stands, the sidecar's "lit": false leaves it for the player to light.
## What it gives off is the row's "warm" (Survival).

const SOAKED := 14.0             # seconds of a downpour until it's out

var row := {}
var lit := true
var _prop: Prop
var _flames: CPUParticles3D
var _light: OmniLight3D
var _smoke: CPUParticles3D
var _wet := 0.0
var _t := 0.0


static func make(p: Prop, r: Dictionary) -> OpenFire:
	var f := OpenFire.new()
	f._prop = p
	f.row = r
	f.lit = r.get("lit", true) == true
	return f


func _ready() -> void:
	add_to_group("interactable")
	collision_layer = Layers.INTERACT
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 1.6
	cs.shape = sp
	cs.position.y = 0.6
	add_child(cs)
	var wide := float(row.get("wide", 0.25))
	var high := float(row.get("high", 0.7))
	_flames = CPUParticles3D.new()
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * 0.13
	_flames.mesh = cube
	_flames.amount = 36
	_flames.lifetime = 0.55 + high * 0.35
	_flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_flames.emission_box_extents = Vector3(wide, 0.03, wide)
	_flames.direction = Vector3.UP
	_flames.spread = 9.0
	_flames.gravity = Vector3(0, 1.6, 0)
	_flames.initial_velocity_min = high * 0.7
	_flames.initial_velocity_max = high * 1.7
	_flames.scale_amount_min = 0.5
	_flames.scale_amount_max = 1.5
	var thin := Curve.new()
	thin.add_point(Vector2(0, 1))
	thin.add_point(Vector2(1, 0.15))
	_flames.scale_amount_curve = thin
	var col := Color(str(row.get("color", "#ff8c33")))
	var grad := Gradient.new()
	grad.set_color(0, col.lerp(Color(1.0, 0.9, 0.45), 0.6))
	grad.set_color(1, Color(col.darkened(0.25), 0.0))
	_flames.color_ramp = grad
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flames.material_override = m
	_flames.position.y = float(row.get("y", 0.2))
	add_child(_flames)
	if row.get("smoke", false) == true:                    # to be seen from a long way off
		_smoke = CPUParticles3D.new()
		var puff := BoxMesh.new()
		puff.size = Vector3.ONE * 0.32
		_smoke.mesh = puff
		_smoke.amount = 34
		_smoke.lifetime = 11.0
		_smoke.preprocess = 10.0
		_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_smoke.emission_sphere_radius = wide * 0.6
		_smoke.direction = Vector3.UP
		_smoke.spread = 5.0
		_smoke.gravity = Vector3.ZERO
		_smoke.initial_velocity_min = 1.0
		_smoke.initial_velocity_max = 1.5
		var grows := Curve.new()
		grows.max_value = 4.0
		grows.add_point(Vector2(0, 0.6))
		grows.add_point(Vector2(1, 4.0))
		_smoke.scale_amount_curve = grows
		var thins := Gradient.new()
		thins.set_color(0, Color(0.42, 0.42, 0.45, 0.0))
		thins.add_point(0.12, Color(0.42, 0.42, 0.45, 0.34))
		thins.set_color(thins.get_point_count() - 1, Color(0.6, 0.62, 0.66, 0.0))
		_smoke.color_ramp = thins
		_smoke.material_override = m
		_smoke.position.y = float(row.get("y", 0.2)) + high
		add_child(_smoke)
	_light = OmniLight3D.new()
	_light.light_color = col.lerp(Color.WHITE, 0.15)
	_light.omni_range = float(row.get("range", 8.0))
	_light.position.y = float(row.get("y", 0.2)) + 0.7
	add_child(_light)
	_show()


func _show() -> void:
	_flames.emitting = lit
	if _smoke:
		_smoke.emitting = lit
	_light.visible = lit
	_prop.set_meta("cold", not lit)


func set_lit(yes: bool) -> void:
	if yes == lit:
		return
	lit = yes
	_wet = 0.0
	_show()
	Sfx.play_at("fire_lit" if lit else "fire_out", global_position, -4.0)
	if not lit:
		Fx.burst(self, global_position + Vector3.UP * 0.4, Vector3.UP, Color(0.75, 0.77, 0.8), 10, 1.2, 0.18, 0.4, -1.0, 1.4)
	Story.emit_event("fire", {"id": _prop.prop_id, "lit": lit})


func _process(delta: float) -> void:
	if not lit:
		return
	_t += delta
	_light.light_energy = 1.9 + sin(_t * 11.0) * 0.18 + sin(_t * 23.0 + 1.0) * 0.14
	var sky := _prop.sky()
	if _smoke and sky:
		_smoke.gravity = Vector3(sky.wind.x, 0.0, sky.wind.z) * 0.06
	if sky == null or PlayScene.guest():
		return
	var d := sky.douses(global_position)
	_wet = maxf(_wet + delta * (d if d >= 1.0 else -0.5), 0.0)
	if _wet >= SOAKED:
		set_lit(false)


func interact_prompt(_who: Node) -> String:
	return "" if lit else Lang.later("Light the fire")


func interact(who: Node) -> void:
	if PlayScene.guest():
		PlayScene.here.ask_use(_prop)
	else:
		_prop.interact(who)
