class_name Tipsy
extends RefCounted
## How drunk somebody is, 0 to 1 (BERT-FORGE §4.15): drink() adds to it, and time takes it away again. For as long as it lasts
## the picture swims (hud.gd, tipsy.gdshader), they walk in curves, their guns wander and drawn faces show it. What it's good
## for is up to the game's abilities, which read `level`.

const LASTS := 50.0            # seconds from the limit down to sober
const HOLDS := 7.0             # seconds after a drink before it begins to wear off
const AIM := 2.2               # degrees that shots go astray at the limit
const CURVE := 0.17            # radians they stray from where they wanted to walk

var level := 0.0
var seen := 0.0                # what the picture and the body show: it takes a moment to go to the head
var p: Node3D
var _hold := 0.0
var _t := 0.0


func _init(who: Node3D) -> void:
	p = who


func drink(amount: float) -> void:
	level = clampf(level + amount, 0.0, 1.0)
	_hold = maxf(_hold, HOLDS)


## It doesn't wear off for this long.
func keep(sec: float) -> void:
	if level > 0.0:
		_hold = maxf(_hold, sec)


func sober() -> void:
	level = 0.0
	seen = 0.0


func tick(real: float) -> void:
	if level <= 0.0 and seen <= 0.0:
		return
	_t += real
	_hold = maxf(_hold - real, 0.0)
	if _hold <= 0.0 and p.get("puppet") != true:
		level = maxf(level - real / LASTS, 0.0)
	seen = move_toward(seen, level, real * 0.4)


## The way they really go when they want to go this way.
func wander(way: Vector3) -> Vector3:
	return way if seen <= 0.0 else way.rotated(Vector3.UP, (sin(_t * 0.9) * 0.65 + sin(_t * 1.73 + 1.0) * 0.35) * CURVE * seen)


## How far the picture leans, in radians.
func roll() -> float:
	return 0.0 if seen <= 0.0 else (sin(_t * 0.83) * 0.6 + sin(_t * 1.37 + 0.5) * 0.4) * 0.075 * seen * float(Game.settings.tipsy_view)


## How far the body leans.
func lean() -> float:
	return 0.0 if seen <= 0.0 else (sin(_t * 1.6) * 0.7 + sin(_t * 2.9) * 0.3) * 0.13 * seen


## Everything the shader that swims the picture wants to know.
func show_on(m: ShaderMaterial) -> void:
	m.set_shader_parameter("drunk", seen)
	m.set_shader_parameter("sway", float(Game.settings.tipsy_view))
	m.set_shader_parameter("when", _t)
