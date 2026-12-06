class_name BeatPulse
extends Node
## Pulses its parent light (and an optional mesh's emission) on the music's beat (§13.2 beat sync).

var base_energy := 2.0
var depth := 0.7
var _light: Light3D


func _ready() -> void:
	_light = get_parent() as Light3D
	if _light:
		base_energy = _light.light_energy


func _process(_d: float) -> void:
	if _light == null:
		return
	var ph := Sfx.beat_phase()
	if ph < 0.0:
		_light.light_energy = base_energy
		return
	var k := pow(1.0 - ph, 3.0)
	_light.light_energy = base_energy * (1.0 - depth + depth * (0.4 + k * 1.2))
