class_name LevelAreas
extends Node
## Areas (BERT-FORGE §10.8): named parts of a level, for levels long enough to have a beginning, a
## middle and an end. Whoever stands in an area waits, asleep, until the player gets there; the first
## visit shows its name and is where a mission saves its checkpoint; and it can shut its doors until
## the fight inside is won. Sidecar: areas [{id, name, rect [x0, y0, x1, y1] (cells, inclusive),
## storey (-1 = all), checkpoint (true), sleep (true), seal (false), wave (""), wire ("": what it turns on once
## everybody in it is dead, §10.11)}].
## Where two overlap, the first in the list wins.

## The player has walked into an area for the first time.
signal entered(area: Dictionary)
## Everybody placed in it is dead.
signal cleared(area: Dictionary)

const CHECK := 0.2
const NEAR := 2                 # cells round an area that already wake it, so nobody is caught napping

var level: GridLevel
var list: Array = []
var visited := {}               # id -> true once the player has been in
var current := ""               # where the player is now, "" = in none of them
var _awake := {}
var _cleared := {}
var _sealed := {}               # id -> [Door]
var _waiting := {}              # id -> true: seals as soon as everyone is through the door
var _check := 0.0


func setup(lv: GridLevel) -> void:
	level = lv
	list = lv.data.meta.get("areas", [])
	for a: Dictionary in list:
		if a.get("sleep", true) != true:
			_awake[str(a.id)] = true


static func holds(a: Dictionary, c: Vector3i, margin := 0) -> bool:
	var r: Array = a.get("rect", [0, 0, -1, -1])
	var f := int(a.get("storey", -1))
	return (f < 0 or f == c.z) and c.x >= int(r[0]) - margin and c.x <= int(r[2]) + margin and c.y >= int(r[1]) - margin and c.y <= int(r[3]) + margin


## The area of a level a cell is in, {} if none.
static func of(d: LevelData, c: Vector3i) -> Dictionary:
	for a: Dictionary in d.meta.get("areas", []):
		if holds(a, c):
			return a
	return {}


func find(id: String) -> Dictionary:
	for a: Dictionary in list:
		if str(a.id) == id:
			return a
	return {}


func awake(id: String) -> bool:
	return _awake.has(id)


## Everyone in the area starts to look, listen and walk about.
func wake(id: String) -> void:
	_awake[id] = true


## The enemies of an area who are still alive.
func enemies(id: String) -> Array:
	return get_tree().get_nodes_in_group("enemy").filter(func(e: Node) -> bool: return e.get("area") == id and e.is_alive())


func save_state(without := "") -> Dictionary:
	var v := visited.duplicate()
	v.erase(without)
	return {"visited": v, "awake": _awake.duplicate(), "cleared": _cleared.duplicate()}


func load_state(d: Dictionary) -> void:
	visited = (d.get("visited", {}) as Dictionary).duplicate()
	_awake = (d.get("awake", {}) as Dictionary).duplicate()
	_cleared = (d.get("cleared", {}) as Dictionary).duplicate()


func _process(delta: float) -> void:
	_check -= Game.real_delta(delta)
	if _check > 0.0 or list.is_empty() or Cutscene.active():
		return
	_check = CHECK
	var here := {}
	for p in get_tree().get_nodes_in_group("player"):
		if p.has_method("is_alive") and not p.is_alive() or level.riding(p) != null:
			continue                      # floors they only pass in an elevator don't count
		var c := LevelData.world_to_cell((p as Node3D).global_position)
		for a: Dictionary in list:
			if not awake(str(a.id)) and holds(a, c, NEAR):
				wake(str(a.id))
		if here.is_empty() or p.get("is_local") == true:
			here = of(level.data, c)
		if p.get("is_local") == true or not PlayScene.hosting():
			current = str(here.get("id", ""))
		elif visited.has(str(here.get("id", ""))):
			here = {}                     # somebody else's, and nothing new
	if PlayScene.guest():
		return                           # the host opens and shuts them
	var id := str(here.get("id", ""))
	if id != "" and not visited.has(id):
		visited[id] = true
		if here.get("seal", false) == true:
			_waiting[id] = true
		entered.emit(here)
	for w: String in _waiting.keys():
		_try_seal(w)
	for a: Dictionary in list:
		var aid := str(a.id)
		if visited.has(aid) and not _cleared.has(aid) and not _waiting.has(aid) and not _fighting(a):
			_cleared[aid] = true
			_unseal(aid)
			cleared.emit(a)
			level.wires.turn(str(a.get("wire", "")), true)


## A sealed fight only counts the ones who are in there with you: anyone who ran out to meet you
## earlier can't keep the doors shut.
func _fighting(a: Dictionary) -> bool:
	var id := str(a.id)
	if not _sealed.has(id):
		return not enemies(id).is_empty() or _wave_due.has(id)
	if _wave_due.has(id):
		return true
	return get_tree().get_nodes_in_group("enemy").any(func(e: Node) -> bool:
		return e.is_alive() and holds(a, LevelData.world_to_cell((e as Node3D).global_position)))


# ------------------------------------------------------------------ sealing

var _wave_due := {}             # id -> true while the mission is still sending somebody in


## The mission says a wave for this area is on its way (or, with false, that all of it has arrived).
func expect(id: String, yes: bool) -> void:
	if yes:
		_wave_due[id] = true
	else:
		_wave_due.erase(id)


func sealed(id: String) -> bool:
	return _sealed.has(id)


## Shuts the area's doors once the player, and anyone following them, is clear of the doorways.
func _try_seal(id: String) -> void:
	var a := find(id)
	var doors := _doors_of(a)
	if doors.is_empty() or (enemies(id).is_empty() and not _wave_due.has(id)):
		_waiting.erase(id)
		return
	var crowd := get_tree().get_nodes_in_group("player").filter(func(p: Node) -> bool: return not p.has_method("is_alive") or p.is_alive())
	crowd.append_array(get_tree().get_nodes_in_group("escort").filter(func(n: Node) -> bool: return n.get("following") == true and n.is_alive()))
	for p: Node3D in crowd:
		if not holds(a, LevelData.world_to_cell(p.global_position)):
			return
		for d: Door in doors:
			if d.global_position.distance_to(p.global_position) < 2.6:
				return
	_waiting.erase(id)
	_sealed[id] = doors
	for d: Door in doors:
		d.seal(true)
	HUD.toast("The doors have locked", UiKit.WARN, 2.5)
	Sfx.play("door_locked", 0.0, 0.0)


func _unseal(id: String) -> void:
	if not _sealed.has(id):
		return
	for d: Door in _sealed[id]:
		if is_instance_valid(d):
			d.seal(false)
	_sealed.erase(id)
	HUD.toast("The doors are open", UiKit.OK, 2.5)
	Sfx.play("beep", 0.0, 0.0)


## The unlocked doors on an area's edge: in its outermost cells, or in the wall just outside.
func _doors_of(a: Dictionary) -> Array:
	var out := []
	for k in level.doors:
		var d: Door = level.doors[k]
		if is_instance_valid(d) and d.unlocked and d.worked != "off" and holds(a, d.cell, 1) and _on_edge(a, d):
			out.append(d)
	return out


## A door leads out of the area when the floor on one side of it is inside and on the other isn't.
func _on_edge(a: Dictionary, d: Door) -> bool:
	var step := Vector3i(0, 1, 0) if d.along_z else Vector3i(1, 0, 0)
	return holds(a, d.cell + step) != holds(a, d.cell - step)
