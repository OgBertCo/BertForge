class_name Blackout
extends Node
## The lights of a level go out for a while (BERT-FORGE §10.18): its lamps, and most of what the sky gives. One lamp in four turns to a
## dim red, so there's something to go by, places that sell something keep their glow, and everybody who plays has a lamp on
## them. level.blackout(true) and level.blackout(false); the level has none of this until somebody asks for it.

const DARK := 0.16               # what's left of the sky's light
const RED := Color(1.0, 0.16, 0.1)
const TIME := 1.3                # seconds until it's out, with a flicker

var level: GridLevel
var out := false
var _k := 1.0                    # 1: all lit, 0: dark
var _lamps: Array = []           # [light, energy, colour, is it one of the red ones, [the glass around it, its glow]]
var _env := {}
var _torches := {}               # player -> their lamp


func setup(lv: GridLevel) -> void:
	level = lv
	name = "Blackout"
	var i := 0
	for l: Light3D in lv.entities.find_children("*", "Light3D", true, false):
		if _keeps(l):
			continue
		var glass := []
		for m: Node in l.get_parent().get_children():
			if m is MeshInstance3D and l.get_parent().has_meta("hanging") and (m as MeshInstance3D).material_override is StandardMaterial3D and ((m as MeshInstance3D).material_override as StandardMaterial3D).emission_enabled:
				var mat: StandardMaterial3D = (m as MeshInstance3D).material_override
				glass = [mat, mat.emission_energy_multiplier, mat.emission]
		_lamps.append([l, l.light_energy, l.light_color, i % 4 == 0, glass])
		i += 1
	var en := lv.env.environment
	_env = {"ambient": en.ambient_light_energy, "sun": lv.sun.light_energy, "sky": en.background_energy_multiplier}


## A light that has nothing to do with the mains.
static func _keeps(l: Light3D) -> bool:
	var n: Node = l
	while n and not n is GridLevel:
		if n is BuySpot or n is Boon or n is ForgePlayer or n is Enemy or n is Projectile or n is OpenFire:
			return true
		n = n.get_parent()
	return not l.find_children("*", "BeatPulse", false, false).is_empty()


func turn(yes: bool) -> void:
	if yes == out:
		return
	out = yes
	set_process(true)
	Sfx.play("power_down" if yes else "power_up", -2.0, 0.0)


func _process(delta: float) -> void:
	_k = move_toward(_k, 0.0 if out else 1.0, delta / TIME)
	var k := _k
	if out and _k > 0.05 or not out and _k < 0.95:                    # they don't go without a fight
		k *= 1.0 if fmod(_k * 9.0, 1.0) > 0.35 else 0.25
	for l: Array in _lamps:
		if not is_instance_valid(l[0]):
			continue
		var red: bool = l[3] and k < 0.5
		(l[0] as Light3D).light_energy = float(l[1]) * maxf(k, 0.4 if l[3] else 0.0)
		(l[0] as Light3D).light_color = RED if red else l[2]
		if not (l[4] as Array).is_empty():
			var m: StandardMaterial3D = l[4][0]
			m.emission_energy_multiplier = float(l[4][1]) * maxf(k, 0.5 if l[3] else 0.02)
			m.emission = RED if red else l[4][2]
	level.shine = lerpf(DARK, 1.0, k)
	var en := level.env.environment
	en.background_energy_multiplier = float(_env.sky) * level.shine
	if not level.weather.on:                                          # it sets them itself, with `shine` in it
		en.ambient_light_energy = float(_env.ambient) * level.shine
		level.sun.light_energy = float(_env.sun) * level.shine
	_light_them()
	if not out and _k >= 1.0:
		set_process(false)


## Everybody's own lamp.
func _light_them() -> void:
	for p: ForgePlayer in get_tree().get_nodes_in_group("player"):
		if not _torches.has(p) or not is_instance_valid(_torches[p]):
			if not out:
				continue
			var s := SpotLight3D.new()
			s.spot_range = 26.0
			s.spot_angle = 40.0
			s.spot_attenuation = 0.8
			s.light_color = Color(1.0, 0.95, 0.84)
			s.shadow_enabled = p.is_local
			s.position = Vector3(0.2, 0.0, -0.55)             # out in front of whoever carries it, or they stand in their own light
			s.set_meta("no_shine", true)
			p.head.add_child(s)
			_torches[p] = s
		(_torches[p] as SpotLight3D).light_energy = (1.0 - _k) * 4.5 if p.is_alive() else 0.0
		(_torches[p] as SpotLight3D).visible = _k < 0.98
