class_name Wading
extends RefCounted
## What water does to a body in it (BERT-FORGE §10.9), the same for everybody: how deep they are, splashes going
## in, out and along, fire put out, water that hurts. Swimming is up to them (Swimmer, Enemy).

const FLOAT := 1.34              # how far under the surface the feet hang with the head out
const OVER := 1.25               # deeper than this there's no standing

var body: CharacterBody3D
var level: GridLevel
var cell := {}                   # the water they're in (WaterMap), {} if none
var depth := 0.0                 # of their feet under the surface
var _step := 0.0
var _hurt := 0.0


func _init(b: CharacterBody3D, l: GridLevel) -> void:
	body = b
	level = l


func tick(real: float) -> void:
	if level == null or level.water == null or level.water.is_empty():
		return
	var feet := body.global_position
	var was := depth
	cell = level.water.at(feet + Vector3.UP * 0.03)
	depth = maxf(float(cell.surface) - feet.y, 0.0) if not cell.is_empty() else 0.0
	if depth > 0.12 and was <= 0.12:
		WaterFX.splash(body, feet, cell, clampf(absf(body.velocity.y) / 9.0, 0.15, 1.0))
	if depth <= 0.12:
		return
	if depth > 0.3:
		if FireSystem.is_burning(body):
			FireSystem.extinguish(body)
			Sfx.play_at("splash", feet, -4.0)
		FireSystem.clear_soak(body)
	var going := Vector2(body.velocity.x, body.velocity.z).length()
	_step += going * real
	if _step > 1.5 and depth < OVER:
		_step = 0.0
		WaterFX.splash(body, feet, cell, 0.12 if going < 6.0 else 0.25)
	if float(cell.hurts) > 0.0:
		_hurt -= real
		if _hurt <= 0.0:
			_hurt = 0.5
			body.call("take_damage", {"amount": float(cell.hurts) * 0.5, "kind": "acid", "point": feet, "dir": Vector3.UP, "source": null})


## How fast they get through it on foot.
func mult() -> float:
	return lerpf(1.0, 0.5, clampf(depth / OVER, 0.0, 1.0))


## Holds a body that isn't steering up and down itself at the surface.
func float_up(delta: float) -> void:
	body.velocity.y = move_toward(body.velocity.y, clampf((depth - FLOAT) * 4.0, -2.0, 2.0), 30.0 * delta)
	body.velocity += (cell.flow as Vector3) * delta * 2.0
