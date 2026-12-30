class_name Burning
extends Node3D
## Fire on something (a child node of whatever burns): flames, damage over time, spreading.
## See FireSystem for the rules.

var source: Node
var origin := Vector3.ZERO
var duration := 6.0
var copy := false                # what burns is on another machine: only the flames are here
var _t := 0.0
var _tick := 0.0
var _spread := 0.0
var _flames: CPUParticles3D
var _light: OmniLight3D
var _host: Node3D
var _height := 1.6
var _width := 0.6


func _ready() -> void:
	add_to_group("burning")
	_host = get_parent() as Node3D
	var actor := _host is ForgePlayer or _host is Enemy or _host is ForgeNPC
	duration = FireSystem.ACTOR_BURN if actor else FireSystem.PROP_BURN
	if _host is LiquidPuddle:
		duration = 10.0
	if _host is Prop:
		var aabb := (_host as Prop)._model_aabb()
		_height = clampf(aabb.size.y, 0.4, 3.0)
		_width = clampf(maxf(aabb.size.x, aabb.size.z) * 0.5, 0.3, 1.6)
	elif _host is LiquidPuddle:
		_height = 0.6
		_width = (_host as LiquidPuddle).radius * 0.8
	_build_fx()
	if actor and not copy and _host.has_method("panic") and not _no_panic():
		_host.panic(FireSystem.ACTOR_BURN)
	Sfx.play_at("slowmo_out", _host.global_position, -8.0)
	if _host.is_in_group("player") and _host.get("is_local"):
		HUD.toast("You're on fire! Roll, slide or find water", UiKit.DANGER, 2.0)


func refresh() -> void:
	_t = 0.0


func _no_panic() -> bool:
	return (_host.get("boss") == true) or str(_host.get("material")) == "machine"


func _build_fx() -> void:
	_flames = CPUParticles3D.new()
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * 0.16
	_flames.mesh = cube
	_flames.amount = 44
	_flames.lifetime = 0.6
	_flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_flames.emission_box_extents = Vector3(_width, _height * 0.35, _width)
	_flames.direction = Vector3.UP
	_flames.spread = 15.0
	_flames.gravity = Vector3(0, 3.0, 0)
	_flames.initial_velocity_min = 0.8
	_flames.initial_velocity_max = 2.0
	_flames.scale_amount_min = 0.6
	_flames.scale_amount_max = 1.4
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.85, 0.3))
	grad.set_color(1, Color(0.9, 0.2, 0.05, 0.0))
	_flames.color_ramp = grad
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(1.0, 0.5, 0.15)
	m.emission_energy_multiplier = 2.0
	_flames.material_override = Fx.keep(m)
	_flames.position.y = _height * 0.45
	add_child(_flames)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.2)
	_light.omni_range = 4.0 + _width * 2.0
	_light.position.y = _height * 0.6
	add_child(_light)


func _physics_process(delta: float) -> void:
	if _host == null or not is_instance_valid(_host):
		queue_free()
		return
	if not is_instance_valid(source):          # whoever lit it can be gone by now
		source = null
	_t += delta
	_spread += delta
	_light.light_energy = 1.6 + sin(_t * 23.0) * 0.4 + randf() * 0.3
	if _host.has_method("is_alive") and not _host.is_alive():
		queue_free()
		return
	if copy:
		if _t > duration * 3.0:
			queue_free()
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.25
		_burn(0.25)
	if _spread >= FireSystem.SPREAD_DELAY:
		_spread = FireSystem.SPREAD_DELAY - 0.5
		_spread_fire()
	var sky := Weather.here(get_tree())
	if sky:                             # rain puts fires out, but oil burns on
		_t += delta * sky.douses(_host.global_position) * (0.4 if _host is LiquidPuddle else 1.0)
	# a player can put themselves out by sliding or rolling
	if _host is ForgePlayer and ((_host as ForgePlayer).sliding or (_host as ForgePlayer).rolling) and _t > 0.5:
		_t += delta * 3.0
	if _t >= duration:
		queue_free()


func _burn(dt: float) -> void:
	if _host is LiquidPuddle:
		return
	var dps := FireSystem.PROP_DPS if _host is Prop else FireSystem.ACTOR_DPS
	if _no_panic() and _host.get("max_hp") != null:
		dps = float(_host.get("max_hp")) * 0.02
	var src: Node = source if is_instance_valid(source) else null
	var info := {"amount": dps * dt, "point": _host.global_position + Vector3.UP * _height * 0.5, "dir": Vector3.UP,
		"source": src, "kind": "fire", "headshot_ok": false}
	if _host.has_method("take_damage"):
		if src != null and src.is_in_group("player") and _host != src:
			var r: Variant = _host.take_damage(info)
			if r is Dictionary and src.has_method("report_hit") and (r as Dictionary).get("killed", false):
				src.report_hit(_host, r)
		else:
			info.source = null
			_host.take_damage(info)


func _spread_fire() -> void:
	var here := _host.global_position
	if here.distance_to(origin) > FireSystem.MAX_SPREAD:
		return
	var tree := get_tree()
	for n in tree.get_nodes_in_group("prop"):
		var p := n as Prop
		if p != _host and p.flammable() and not FireSystem.is_burning(p) and p.global_position.distance_to(here) < FireSystem.SPREAD_RANGE + _width:
			if p.global_position.distance_to(origin) <= FireSystem.MAX_SPREAD:
				FireSystem.ignite(p, source, origin)
	for n in tree.get_nodes_in_group("puddle"):
		var pu := n as LiquidPuddle
		if pu != _host and not pu.lit and pu.global_position.distance_to(here) < pu.radius + _width + 0.6:
			pu.light(source)
	for c in tree.get_nodes_in_group("combatant") + tree.get_nodes_in_group("npc"):
		var a := c as Node3D
		if a != _host and not FireSystem.is_burning(a) and a.global_position.distance_to(here) < _width + 0.9:
			FireSystem.ignite(a, source, origin)
