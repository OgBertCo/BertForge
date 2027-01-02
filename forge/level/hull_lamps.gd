class_name HullLamps
extends Node
## The lamps in something big that go by the same wire (BERT-FORGE §10.19): they don't come on all at once, and not at the first try.

const COMES := 1.6                 # seconds until the last of them is steady

var on: Variant = ""
var any := false
var lights: Array = []             # [OmniLight3D, its energy]
var glows: Array = []              # [StandardMaterial3D, its energy]
var _lit := true
var _told := false
var _t := 0.0


func _ready() -> void:
	set_process(false)


func set_power(yes: bool) -> void:
	if _told and yes == _lit:
		return
	_lit = yes
	if not _told or not is_inside_tree():              # as they are when the level begins
		_told = true
		_all_at(1.0 if yes else 0.0)
		return
	_t = 0.0
	set_process(true)


func _all_at(k: float) -> void:
	for l: Array in lights:
		_light(l, k)
	for g: Array in glows:
		_glow(g, k)


static func _light(l: Array, k: float) -> void:
	(l[0] as Light3D).light_energy = float(l[1]) * k
	(l[0] as Light3D).visible = k > 0.0


static func _glow(g: Array, k: float) -> void:
	var m := g[0] as StandardMaterial3D
	m.emission_energy_multiplier = float(g[1]) * k
	m.albedo_color = Color(m.emission.darkened(0.86 * (1.0 - minf(k, 1.0))), m.albedo_color.a)      # glass with nothing behind it


func _process(delta: float) -> void:
	_t += delta
	for list: Array in [lights, glows]:
		for i in list.size():
			var t := _t - 0.9 * fposmod(i * 0.618, 1.0)
			var k := 0.0
			if t > 0.7:
				k = 1.0
			elif t > 0.0:                                  # it tries
				k = 0.8 if sin(t * 43.0 + i) + sin(t * 17.0 + i * 2.0) > 0.3 else 0.05
			if not _lit:
				k = clampf(1.0 - t * 2.5, 0.0, 1.0) if Game.settings.get("flashes", true) == true else 0.0
			elif Game.settings.get("flashes", true) != true:
				k = clampf(t / 0.7, 0.0, 1.0)
			if list == lights:
				_light(list[i], k)
			else:
				_glow(list[i], k)
	if _t > COMES:
		_all_at(1.0 if _lit else 0.0)
		set_process(false)
