class_name Elevator
extends Node3D
## An elevator in a column of "E" cells (BERT-FORGE §10.2): a platform that stops on every storey
## of the column. Stand on it and press E to ride to the next stop (it reverses at the ends), or
## press E at the shaft on another storey to call it. Riders are carried by the moving body.

const SPEED := 3.2
const SIZE := 2.8

var cell := Vector2i.ZERO
var stops: Array = []           # storey numbers, bottom to top
var at := 0                     # index into stops
var target := 0
var direction := 1
var moving := false
var _platform: AnimatableBody3D
var _console: Node3D
var _hum := 0.0


func _ready() -> void:
	add_to_group("elevator")
	_platform = AnimatableBody3D.new()
	_platform.collision_layer = Layers.WORLD
	_platform.collision_mask = 0
	_platform.sync_to_physics = true
	add_child(_platform)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(SIZE, 0.25, SIZE)
	cs.shape = bs
	cs.position.y = -0.125
	_platform.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = bs.size
	mi.mesh = bm
	mi.position.y = -0.125
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.32, 0.38)
	m.metallic = 0.7
	m.roughness = 0.4
	mi.material_override = m
	_platform.add_child(mi)
	# a light strip round the edge and a console post in one corner
	for side in 4:
		var strip := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(SIZE, 0.04, 0.06) if side < 2 else Vector3(0.06, 0.04, SIZE)
		strip.mesh = sb
		strip.position = [Vector3(0, 0.02, SIZE * 0.5), Vector3(0, 0.02, -SIZE * 0.5), Vector3(SIZE * 0.5, 0.02, 0), Vector3(-SIZE * 0.5, 0.02, 0)][side]
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.75, 0.6, 1.0)
		sm.emission_enabled = true
		sm.emission = Color(0.75, 0.6, 1.0)
		sm.emission_energy_multiplier = 2.0
		strip.material_override = sm
		_platform.add_child(strip)
	_console = ElevatorButton.new()
	_console.elevator = self
	_console.position = Vector3(SIZE * 0.35, 0.0, -SIZE * 0.35)
	_platform.add_child(_console)
	var post := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.18, 1.1, 0.18)
	post.mesh = pm
	post.position = _console.position + Vector3.UP * 0.55
	post.material_override = m
	_platform.add_child(post)
	# call buttons at every stop
	for i in stops.size():
		var b := ElevatorButton.new()
		b.elevator = self
		b.stop_index = i
		b.position = Vector3(0, stops[i] * LevelData.STOREY - stops[0] * LevelData.STOREY, 0)
		add_child(b)
	_platform.position.y = 0.0


func stop_y(i: int) -> float:
	return (stops[i] - stops[0]) * LevelData.STOREY


func next_stop() -> int:
	var n := at + direction
	if n < 0 or n >= stops.size():
		direction *= -1
		n = at + direction
	return clampi(n, 0, stops.size() - 1)


func go_to(i: int) -> void:
	if i == at and not moving:
		return
	target = i
	moving = true
	Sfx.play_at("door", global_position + Vector3.UP * stop_y(at), 2.0)


func _physics_process(delta: float) -> void:
	if not moving:
		return
	var want := stop_y(target)
	var y := move_toward(_platform.position.y, want, SPEED * delta)
	_platform.position.y = y
	_hum -= delta
	if _hum <= 0.0:
		_hum = 0.6
		Sfx.play_at("footstep", _platform.global_position, -6.0)
	if is_equal_approx(y, want):
		moving = false
		direction = 1 if target > at else -1
		at = target
		Sfx.play_at("beep", _platform.global_position + Vector3.UP, -2.0)


## A press point on the platform (rides) or at a stop (calls).
class ElevatorButton:
	extends Node3D
	var elevator: Elevator
	var stop_index := -1        # -1 = the console on the platform

	func _ready() -> void:
		add_to_group("interactable")

	func interact_prompt(_actor: Node) -> String:
		if elevator.moving:
			return ""
		if stop_index < 0:
			return "Elevator: to storey %d" % (elevator.stops[elevator.next_stop()] + 1)
		if elevator.at == stop_index:
			return ""
		return "Call elevator"

	func interact(_actor: Node) -> void:
		if stop_index < 0:
			elevator.go_to(elevator.next_stop())
		else:
			elevator.go_to(stop_index)
