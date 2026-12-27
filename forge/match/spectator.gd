class_name Spectator
extends Node3D
## Looks over the shoulder of whoever is still in the game (BERT-FORGE §16.5). The mouse or the right stick turns the view,
## fire goes to the next one and aim to the one before. When they fall, it goes on to whoever got them.

const FAR := 4.2
const PAD := 2.6                   # radians a second at full stick

var scene: ArenaMatch
var who: ForgePlayer
var cam: Camera3D
var yaw := 0.0
var pitch := -0.18
var _at := Vector3.INF
var _lost := 0.0


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = float(Game.settings.fov)
	cam.near = 0.05
	cam.far = maxf(GridLevel.sight(get_tree()), 500.0)
	add_child(cam)
	cam.make_current()


func _exit_tree() -> void:
	if scene and is_instance_valid(scene.hud):
		scene.hud.watching = null


func _those() -> Array:
	return scene.entries.keys().filter(func(id: int) -> bool:
		var n := scene.body_of(id)
		return n != null and n.is_alive() and not scene.entries[id].has("out"))


## Our own side first, then the one we're told, then anybody.
func look_at_one(p: ForgePlayer = null) -> void:
	var ours := _those().filter(func(id: int) -> bool: return scene.entries.has(scene.local_id) and scene.entries[id].team == scene.entries[scene.local_id].team)
	if not ours.is_empty():
		p = scene.body_of(ours[0])
	elif p == null or not is_instance_valid(p) or not p.is_alive():
		p = scene.body_of(_those()[0]) if not _those().is_empty() else null
	_take(p)


func next(by: int) -> void:
	var all := _those()
	if all.is_empty():
		return
	var i := all.find(PlayScene.id_of(who)) if is_instance_valid(who) else -1
	_take(scene.body_of(all[posmod(i + by, all.size())]))


func _take(p: ForgePlayer) -> void:
	who = p
	scene.watch_over(PlayScene.id_of(p))
	_lost = 0.0
	if p:
		yaw = p.yaw
		pitch = -0.18
		_at = Vector3.INF
	if is_instance_valid(scene.hud):
		scene.hud.watching = p


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_turn((e as InputEventMouseMotion).relative * float(Game.settings.mouse_sens))
	elif scene.over or ModalPanel.any_open() or scene.hud.ended != "":
		return
	elif e.is_action_pressed("fire"):
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		next(1)
	elif e.is_action_pressed("aim"):
		next(-1)


func _turn(by: Vector2) -> void:
	yaw -= by.x
	pitch = clampf(pitch - by.y * (-1.0 if Game.settings.invert_y == true else 1.0), -1.3, 0.9)


func _process(delta: float) -> void:
	var real := Game.real_delta(delta)
	if not ModalPanel.any_open():
		_turn(Input.get_vector("look_left", "look_right", "look_up", "look_down") * PAD * real)
	if not is_instance_valid(who) or not who.is_alive():
		_lost += real
		if _lost > 1.6 and not scene.over and not _those().is_empty():
			look_at_one(who.last_foe() as ForgePlayer if is_instance_valid(who) and who.last_foe() is ForgePlayer else null)
		if not is_instance_valid(who):
			return
	var head := who.global_position + Vector3.UP * 1.65
	_at = head if _at == Vector3.INF or _at.distance_to(head) > 12.0 else _at.lerp(head, 1.0 - exp(-real * 14.0))
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var want := _at + turn * Vector3(0.45, 0.25, FAR if who.dive.how == SkyDive.NONE else FAR * 2.0)
	var hit := Combat.ray(get_world_3d().direct_space_state, _at, want, [who], Layers.WORLD)
	cam.global_position = want if hit.is_empty() else (hit.position as Vector3).lerp(_at, 0.12)
	cam.global_basis = turn
