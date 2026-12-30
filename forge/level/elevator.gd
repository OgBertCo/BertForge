class_name Elevator
extends Node3D
## An elevator in a column of "E" cells (BERT-FORGE §10.10): a car with doors, and a landing with doors of its
## own on every storey it stops at, so nobody walks into an empty shaft. Press E in the car to pick a floor, or
## at a landing to call it. The doors open for whoever comes near, wait for anybody standing in them, and
## whoever follows the player steps in with them. Enemies, companions and bots ride it by lead().
## "elevator": "platform" makes it a bare platform without walls or doors instead.

signal arrived(stop: int)

const SPEED := 3.2
const PULL := 4.0                 # m/s² up to speed and back down
const DOOR := 0.6                 # seconds to open or shut
const HOLD := 2.5                 # seconds it stands with its doors open before it answers the next call
const NEAR := 3.3                 # the doors open for anybody this close to the middle of the car: the next cell
const PATIENCE := 3.5             # seconds it waits for companions who are on their way in
const SIZE := 2.8                 # the bare platform
const WIDE := 1.8                 # the doorway
const TALL := 2.6
const ROOM := 2.85                # the car, floor to ceiling
const H := LevelData.STOREY
const DARK := Color("#4a5058")

var cell := Vector2i.ZERO
var stops: Array = []             # storey numbers, bottom to top
var at := 0                       # index into stops: where it is, or left from
var target := 0
var direction := 1
var moving := false               # from the moment the doors begin to shut until it's there
var speed := SPEED
var locks := {}                   # stop index -> keycard colour, until somebody opens it
var dark := {}                    # stop index -> true while its wire is off (§10.11): it neither comes nor goes there
var level: GridLevel
var landings: Array[Landing] = []
var car: Car
var _platform: AnimatableBody3D
var _y := 0.0
var _v := 0.0
var _open := 0.0                  # the car's doors, and those of the landing it stands at: 0 shut, 1 open
var _calls: Array[int] = []
var _rest := 0.0
var _late := 0.0                  # how long people have been keeping the doors from shutting
var _coming: Array = []           # [who, their place in the car]
var _hum := 0.0
var _look := 0.0
var _wanted := false


static func create(lv: GridLevel, x: int, y: int, f: int) -> Elevator:
	var el := Elevator.new()
	el.level = lv
	el.cell = Vector2i(x, y)
	el.stops = lv.data.elevator_stops(x, y, f)
	for i in el.stops.size():
		var o := lv.data.opts(x, y, el.stops[i])
		if str(o.get("lock", "")) != "":
			el.locks[i] = str(o.lock)
		if o.has("speed"):
			el.speed = maxf(float(o.speed), 0.5)
	el.position = LevelData.cell_center(x, y, el.stops[0])
	return el


func _ready() -> void:
	add_to_group("elevator")
	if level.data.elevator_is_platform(cell.x, cell.y, stops[0]):
		_build_platform()
	else:
		car = Car.new()
		car.build(level.data, Vector3i(cell.x, cell.y, stops[0]))
		_platform = car
		add_child(car)
		var top: int = level.data.elevator_foot(cell.x, cell.y, stops[0])
		while level.data.ch(cell.x, cell.y, top) == "E":
			var l := Landing.new()
			l.build(level.data, Vector3i(cell.x, cell.y, top))
			l.position.y = (top - stops[0]) * H
			add_child(l)
			var i := stops.find(top)
			if i >= 0:
				landings.append(l)
				for n in l.sides:
					_button(self, l.position + n * 1.62 + Landing.across(n) * 1.12, i)
			top += 1
	_button(_platform, Vector3.ZERO if car else Vector3(SIZE * 0.35, 0.0, -SIZE * 0.35), -1)
	if car == null:
		for i in stops.size():
			_button(self, Vector3(0, stop_y(i), 0), i)
	_show()


func _button(on: Node3D, where: Vector3, stop: int) -> void:
	var b := ElevatorButton.new()
	b.elevator = self
	b.stop_index = stop
	b.position = where
	on.add_child(b)


# ------------------------------------------------------------------ asking for it

func stop_y(i: int) -> float:
	return (stops[i] - stops[0]) * H


func next_stop() -> int:
	var n := at + direction
	if n < 0 or n >= stops.size():
		direction *= -1
		n = at + direction
	return clampi(n, 0, stops.size() - 1)


## Sends it to a stop, or notes the call if it's busy. Online the host decides, so it's in the same place for everybody.
func go_to(i: int) -> void:
	if i < 0 or i >= stops.size() or held(i) or held(at):
		return
	if PlayScene.guest():
		PlayScene.here.ask_elevator(cell, i)
		return
	if moving:
		if i != target and not _calls.has(i):
			_calls.append(i)
	elif i != at:
		_calls.erase(i)
		if PlayScene.hosting():
			PlayScene.here.send_elevator(cell, at, i)
		else:
			depart(at, i)


## Somebody outside wants it. It comes at once if it's idle, but whoever is in it gets the time to step out.
func call_to(i: int) -> void:
	if not moving and _rest < HOLD and i != at and _people().any(holds):
		if not _calls.has(i):
			_calls.append(i)
	else:
		go_to(i)


## Off it goes. `from` puts it right first if it stands somewhere else here than at the host's.
func depart(from: int, to: int) -> void:
	if from != at or from == to:
		put_at(from)
	if from == to:
		return
	target = to
	moving = true
	_late = 0.0
	_v = 0.0
	_show()
	if car == null:
		Sfx.play_at("door", global_position + Vector3.UP * stop_y(at), 2.0)


## Stands it at a stop, there and then.
func put_at(i: int) -> void:
	at = i
	target = i
	moving = false
	_y = stop_y(i)
	_platform.position.y = _y
	_coming.clear()
	_show()


## The colour of the keycard somebody still needs for a stop, "" for none.
func needs(i: int, who: Node) -> String:
	var c := str(locks.get(i, ""))
	if c == "":
		return ""
	var keys: Variant = who.get("keys")
	return "" if keys is Dictionary and keys.get(c, false) == true else c


## Somebody in the car presses the button for a stop. False if they may not go there.
func ask(i: int, who: Node3D) -> bool:
	var c := needs(i, who)
	if c != "":
		Sfx.play_at("door_locked", who.global_position + Vector3.UP)
		HUD.toast(Lang.t("That floor needs the %s keycard", Lang.c("keycard", c)), Door.LOCK_COLORS.get(c, UiKit.WARN))
		return false
	if held(at) or held(i):
		Sfx.play_at("door_locked", who.global_position + Vector3.UP)
		HUD.toast(Lang.later("It has no power") if dark.has(at) else Lang.later("That floor has no power") if dark.has(i) else Lang.later("Locked until the fight is over"), UiKit.WARN)
		return false
	if locks.has(i):
		HUD.toast(Lang.t("That floor is unlocked now"), Door.LOCK_COLORS.get(locks[i], UiKit.OK))
		unlock(str(locks[i]))
	_gather(who)
	go_to(i)
	return true


## A keycard, a terminal or a script opens every floor locked in this colour.
func unlock(color: String) -> void:
	var any := false
	for i: int in locks.keys():
		if locks[i] == color:
			locks.erase(i)
			any = true
	if any:
		_show()
		if level:
			level.forget_rides()


## What works this stop has been switched on or off.
func give_power(yes: bool, i: int) -> void:
	if yes:
		dark.erase(i)
	else:
		dark[i] = true
	_show()
	if level:
		level.forget_rides()


## Is this stop out of use: without power, or shut in with a fight (an area with "seal", §10.8)?
func held(i: int) -> bool:
	if dark.has(i):
		return true
	if level == null or level.areas == null:
		return false
	for a: Dictionary in level.areas.list:
		if level.areas.sealed(str(a.id)) and LevelAreas.holds(a, Vector3i(cell.x, cell.y, stops[i])):
			return true
	return false


# ------------------------------------------------------------------ who's in it

## Is somebody (or something) in the car, or on the platform?
func holds(n: Node3D) -> bool:
	var p := n.global_position - global_position
	return absf(p.x) < 1.36 and absf(p.z) < 1.36 and p.y > _y - 0.6 and p.y < _y + ROOM


func _people() -> Array:
	var out: Array = []
	for g: String in ["player", "companion", "enemy", "npc"]:
		for n in get_tree().get_nodes_in_group(g):
			if not n.has_method("is_alive") or n.is_alive():
				out.append(n)
	return out


func _somebody_near() -> bool:
	return _people().any(func(n: Node3D) -> bool:
		var p := n.global_position - global_position
		return absf(p.y - _y) < 1.6 and Vector2(p.x, p.z).length() < NEAR)


func _in_the_door() -> Node3D:
	for n: Node3D in _people():
		var p := n.global_position - global_position
		if absf(p.y - _y) > 1.6:
			continue
		for side: Vector3 in landings[at].sides:
			var out := p.dot(side)
			if out > 0.92 and out < 1.85 and absf(p.dot(Landing.across(side))) < WIDE * 0.5 + 0.3:
				return n
	return null


## Those who follow `who` get a place in the car, and it waits a moment for them.
func _gather(who: Node3D) -> void:
	_coming.clear()
	if car == null:
		return
	var free := _corners(who.global_position - global_position)
	for n: Node3D in _people():
		if n.get("leader") != who or n.get("waiting") == true or n.get("following") == false or free.is_empty():
			continue
		if n.global_position.distance_to(who.global_position) < 14.0 and absf(n.global_position.y - who.global_position.y) < 2.0:
			_coming.append([n, free.pop_front()])


## Where somebody who has been waited for should stand, INF if nobody waits for them.
func place_for(n: Node3D) -> Vector3:
	for c: Array in _coming:
		if is_instance_valid(c[0]) and c[0] == n:
			return global_position + (c[1] as Vector3) + Vector3.UP * _y
	return Vector3.INF


## The elevator that's keeping its doors open for somebody, if there is one.
static func waiting_for(lv: GridLevel, n: Node3D) -> Elevator:
	if lv:
		for el: Elevator in lv.elevators.values():
			if el.moving and el.place_for(n) != Vector3.INF:
				return el
	return null


# ------------------------------------------------------------------ riding it by yourself

## If the path goes into an elevator at waypoint i: {el, from, to, after}, with `after` the waypoint after the
## ride. `from` and `to` are the same stop for somebody who only walks in, or through it to its other door.
static func on_path(lv: GridLevel, path: PackedVector3Array, i: int) -> Dictionary:
	if lv == null or lv.elevators.is_empty() or i < 0 or i >= path.size():
		return {}
	var a := path[i]
	var el := lv.elevator_at(a)
	if el == null:
		return {}
	var e := i
	while e + 1 < path.size() and absf(path[e + 1].y - path[e].y) > 2.0 and Vector2(path[e + 1].x - a.x, path[e + 1].z - a.z).length() < 0.3:
		e += 1
	if e == i and el.car == null:
		return {}
	var from := el.stops.find(LevelData.world_to_cell(a).z)
	var to := el.stops.find(LevelData.world_to_cell(path[e]).z)
	return {} if from < 0 or to < 0 else {"el": el, "from": from, "to": to, "after": e + 1}


## For somebody on their way from one stop to another: where to walk now, INF for standing still. They go up to
## the doors, call the car, let it come, get in and press the button. done() says when they're there.
func lead(who: Node3D, from: int, to: int) -> Vector3:
	var me := who.global_position
	if holds(who):
		if moving or at == to:
			return Vector3.INF
		var spot := _free_spot(who)
		var going: Vector3 = who.get("velocity") if who is CharacterBody3D else Vector3.ZERO
		if Vector2(me.x - spot.x, me.z - spot.z).length() > 0.4 and (Vector2(going.x, going.z).length() > 0.4 or _in_the_door() == who):
			return spot
		go_to(to)
		return Vector3.INF
	if at == from and not moving and (car == null or _open > 0.9):
		var spot := _free_spot(who)
		return spot if spot != Vector3.INF else _before_the_doors(me, from)
	if (at != from or moving) and (not moving or target != from):
		call_to(from)                 # and don't step into an empty shaft
	return _before_the_doors(me, from)


## Where in the car `who` can stand: in the back first, so there's room for the next. INF when it's full.
func _free_spot(who: Node3D) -> Vector3:
	var mid := global_position + Vector3.UP * _y
	if car == null:
		return mid
	var others := _people().filter(func(n: Node3D) -> bool: return n != who and holds(n))
	var spots := _corners(landings[at].sides[0] * 3.0 if not landings[at].sides.is_empty() else Vector3.ZERO)
	for s: Vector3 in spots:
		if not others.any(func(n: Node3D) -> bool: return Vector2(n.global_position.x - mid.x - s.x, n.global_position.z - mid.z - s.z).length() < 0.7):
			return mid + s
	return mid if holds(who) else Vector3.INF


## The four places in the car, the one furthest from `p` first.
static func _corners(p: Vector3) -> Array:
	var out := [Vector3(-0.7, 0, -0.7), Vector3(0.7, 0, -0.7), Vector3(-0.7, 0, 0.7), Vector3(0.7, 0, 0.7)]
	out.sort_custom(func(a: Vector3, b: Vector3) -> bool: return Vector2(a.x - p.x, a.z - p.z).length() > Vector2(b.x - p.x, b.z - p.z).length() + 0.01)
	return out


## Beside the doorway, so whoever comes out can get past. INF once they're there.
func _before_the_doors(me: Vector3, stop: int) -> Vector3:
	if car == null or landings[stop].sides.is_empty():
		return Vector3.INF
	var p := me - global_position
	var side := landings[stop].sides[0]
	for s in landings[stop].sides:
		if p.dot(s) > p.dot(side):
			side = s
	var t := Landing.across(side)
	if p.dot(side) > 1.7 and p.dot(side) < 2.9 and absf(p.dot(t)) < 1.5:
		return Vector3.INF
	return global_position + side * 2.3 + t * (0.8 if p.dot(t) > 0.0 else -0.8) + Vector3.UP * stop_y(stop)


func done(who: Node3D, to: int) -> bool:
	return at == to and not moving and holds(who)


# ------------------------------------------------------------------ moving

func _physics_process(delta: float) -> void:
	if moving:
		if car and _open > 0.0:
			_shut_doors(delta)
		else:
			_travel(delta)
		return
	_look -= delta
	if _look <= 0.0:
		_look = 0.1
		_wanted = car != null and _somebody_near()
	if car:
		_swing(1.0 if _wanted else 0.0, delta)
	_rest += delta
	if _calls.is_empty() or not Net.is_host():
		return
	if _rest > (HOLD * 2.0 if _people().any(holds) else HOLD):
		go_to(_calls.pop_front())


## Shuts the doors once everybody who's coming is in and nobody stands in the way.
func _shut_doors(delta: float) -> void:
	_coming = _coming.filter(func(c: Array) -> bool: return is_instance_valid(c[0]) and c[0].is_alive())
	var out := _coming.filter(func(c: Array) -> bool: return not holds(c[0]))
	var stuck := _in_the_door()
	if not out.is_empty() or stuck != null:
		_late += delta
		if _late < PATIENCE:
			_swing(1.0, delta)
			return
		for c: Array in out:           # they won't make it in time: they're in
			_set_down(c[0], global_position + (c[1] as Vector3) + Vector3.UP * (_y + 0.05))
		if stuck != null and not out.any(func(c: Array) -> bool: return c[0] == stuck):
			var p := stuck.global_position - global_position
			_set_down(stuck, global_position + Vector3(clampf(p.x, -0.8, 0.8), maxf(p.y, _y + 0.05), clampf(p.z, -0.8, 0.8)))
	_swing(0.0, delta)


static func _set_down(who: Node3D, where: Vector3) -> void:
	who.global_position = where
	if who is CharacterBody3D:
		(who as CharacterBody3D).velocity = Vector3.ZERO


func _swing(to: float, delta: float) -> void:
	if _open == to:
		return
	if (_open <= 0.0 and to > 0.0) or (_open >= 1.0 and to < 1.0):
		Sfx.play_at("lift_door", global_position + Vector3.UP * (_y + 1.4), -4.0, 24.0)
	_open = move_toward(_open, to, delta / DOOR)
	landings[at].set_open(_open)
	car.set_open(landings[at].sides, _open)


func _travel(delta: float) -> void:
	var want := stop_y(target)
	var left := absf(want - _y)
	_v = minf(minf(_v + PULL * delta, speed), maxf(sqrt(2.0 * PULL * left), 0.25)) if car else speed
	_y = move_toward(_y, want, _v * delta)
	_platform.position.y = _y
	_hum -= delta
	if _hum <= 0.0:
		_hum = 0.6
		Sfx.play_at("lift_hum" if car else "step_metal", _platform.global_position + Vector3.UP * 2.0, -6.0, 24.0)
	if car:
		_show_floor()
	if is_equal_approx(_y, want):
		moving = false
		direction = 1 if target > at else -1
		at = target
		_rest = 0.0
		_look = 0.0
		_coming.clear()
		Sfx.play_at("lift_ding" if car else "beep", _platform.global_position + Vector3.UP * 2.0, -2.0, 30.0)
		_show()
		arrived.emit(at)
		if get_tree().get_nodes_in_group("player").any(func(p: Node3D) -> bool: return p.get("is_local") != false and holds(p)):
			Story.emit_event("elevator", {"storey": level.data.storey_label(stops[at])})


# ------------------------------------------------------------------ what it shows

var _shown := -1


func _show() -> void:
	_shown = -1
	for i in landings.size():
		landings[i].glow(DARK if dark.has(i) else Door.LOCK_COLORS.get(locks[i], UiKit.WARN) if locks.has(i) else (Landing.HERE if i == at and not moving else Landing.AWAY))
	_show_floor()


func _show_floor() -> void:
	if car == null:
		return
	var f := clampi(roundi(_y / H) + int(stops[0]), 0, level.data.floors() - 1)          # _y counts from its lowest stop
	var arrow := 0 if not moving else (1 if target > at else -1)
	if f * 3 + arrow == _shown:
		return
	_shown = f * 3 + arrow
	for l: Landing in landings:
		l.sign_says(level.data.storey_label(f), arrow)
	car.sign_says(level.data.storey_label(f), arrow)
	car.light_button(target if moving else at)


# ------------------------------------------------------------------ checkpoints (§7.8)

func save_state() -> Dictionary:
	var open := []
	for i in stops.size():
		var c := str(level.data.opts(cell.x, cell.y, stops[i]).get("lock", ""))
		if c != "" and not locks.has(i):
			open.append(c)
	var i := target if moving else at
	return {"at": i, "open": open} if i != 0 or not open.is_empty() else {}


func load_state(d: Dictionary) -> void:
	for c: String in d.get("open", []):
		unlock(c)
	put_at(clampi(int(d.get("at", 0)), 0, stops.size() - 1))


# ------------------------------------------------------------------ the bare platform

func _build_platform() -> void:
	_platform = AnimatableBody3D.new()
	_platform.collision_layer = Layers.WORLD
	_platform.collision_mask = 0
	_platform.sync_to_physics = true
	add_child(_platform)
	_platform_model(_platform, true)


static func _platform_model(on: Node3D, solid: bool) -> void:
	var steel := _metal(Color(0.3, 0.32, 0.38))
	var strips := _lamp(Color(0.75, 0.6, 1.0), 2.0)
	_box(on, Vector3(SIZE, 0.25, SIZE), Vector3(0, -0.125, 0), steel, solid)
	for side in 4:
		_box(on, Vector3(SIZE, 0.04, 0.06) if side < 2 else Vector3(0.06, 0.04, SIZE),
			[Vector3(0, 0.02, SIZE * 0.5), Vector3(0, 0.02, -SIZE * 0.5), Vector3(SIZE * 0.5, 0.02, 0), Vector3(-SIZE * 0.5, 0.02, 0)][side], strips)
	_box(on, Vector3(0.18, 1.1, 0.18), Vector3(SIZE * 0.35, 0.55, -SIZE * 0.35), steel)


## An elevator as the editor shows it, from the foot of its column up to storey `top`, with the car at the stop
## nearest to storey `car_at` and its doors open there. Nothing in it moves or stops anybody.
static func model(d: LevelData, x: int, y: int, f: int, top := 99, car_at := 0) -> Node3D:
	var root := Node3D.new()
	var foot := d.elevator_foot(x, y, f)
	var here := foot
	for s: int in d.elevator_stops(x, y, foot):
		if s <= top and absi(s - car_at) < absi(here - car_at) or here == foot and d.opts(x, y, foot).get("stop", true) == false:
			here = s
	if d.elevator_is_platform(x, y, f):
		var p := Node3D.new()
		p.position.y = (here - foot) * H
		_platform_model(p, false)
		root.add_child(p)
		return root
	var c := Car.new()
	c.build(d, Vector3i(x, y, foot), false)
	c.position.y = (here - foot) * H
	root.add_child(c)
	var g := foot
	while g <= top and d.ch(x, y, g) == "E":
		var l := Landing.new()
		l.build(d, Vector3i(x, y, g), false)
		l.position.y = (g - foot) * H
		if g == here:
			l.glow(Landing.HERE)
			l.set_open(1.0)
			c.set_open(l.sides, 1.0)
		elif str(d.opts(x, y, g).get("lock", "")) != "":
			l.glow(Door.LOCK_COLORS.get(str(d.opts(x, y, g).lock), UiKit.WARN))
		root.add_child(l)
		g += 1
	c.sign_says(d.storey_label(here), 0)
	return root


static func _box(on: Node3D, size: Vector3, where: Vector3, mat: Material, solid := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = where
	mi.material_override = mat
	on.add_child(mi)
	if solid:
		_shape(on, size, where)
	return mi


static func _shape(on: Node3D, size: Vector3, where: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = where
	on.add_child(cs)
	return cs


static func _metal(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = 0.35
	m.roughness = 0.45
	if AmericanoLook.active:
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		m.metallic = 0.0
		m.roughness = 1.0
	return m


static func _lamp(c: Color, strength: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = strength
	return m


# ------------------------------------------------------------------ doors, landings and the car

## A pair of leaves that slide apart into the wall either side of a doorway.
class Leaves:
	extends RefCounted
	const HID := 0.34                 # what's left of a leaf in the doorway's wall when it's open
	var normal: Vector3
	var leaves: Array[MeshInstance3D] = []
	var shape: CollisionShape3D

	static func make(on: Node3D, n: Vector3, depth: float, mat: Material, solid: bool) -> Leaves:
		var l := Leaves.new()
		l.normal = n
		var t := Landing.across(n)
		for s in 2:
			l.leaves.append(Elevator._box(on, (t * WIDE * 0.5).abs() + (n * 0.05).abs() + Vector3.UP * TALL, n * depth + Vector3.UP * TALL * 0.5, mat))
		if solid:
			l.shape = Elevator._shape(on, (t * WIDE).abs() + (n * 0.08).abs() + Vector3.UP * TALL, n * depth + Vector3.UP * TALL * 0.5)
		l.set_open(0.0)
		return l

	func set_open(k: float) -> void:
		var e := smoothstep(0.0, 1.0, k)
		var t := Landing.across(normal)
		var w := lerpf(1.0, HID * 2.0 / WIDE, e)      # the panels slide into each other as they go
		for i in 2:
			var s := -1.0 if i == 0 else 1.0
			var m := leaves[i]
			m.scale = Vector3.ONE - t.abs() * (1.0 - w)
			var mid := lerpf(WIDE * 0.25, WIDE * 0.5 + HID * 0.5, e)
			m.position = m.position - t * m.position.dot(t) + t * s * mid
		if shape:
			shape.set_deferred("disabled", k > 0.45)


## What an elevator has on one storey: walls round the shaft where there are none, a doorway with doors, a sign
## and a call button on each side it opens to. The editor builds these too, for its view and its preview.
class Landing:
	extends Node3D
	static var HERE: Color:
		get: return Palette.of("here")
	static var AWAY: Color:
		get: return Palette.of("away")
	var sides: Array[Vector3] = []
	var _doors: Array[Leaves] = []
	var _signs: Array[Label3D] = []
	var _glow: StandardMaterial3D

	## Along the wall, seen from inside: to the right.
	static func across(n: Vector3) -> Vector3:
		return Vector3(-n.z, 0, n.x)

	func build(d: LevelData, c: Vector3i, solid := true) -> void:
		var look: Dictionary = Registry.theme(d.theme_for(c.z)).get("elevator", {})
		var body: Node3D = self
		if solid:
			body = StaticBody3D.new()
			(body as StaticBody3D).collision_layer = Layers.WORLD
			(body as StaticBody3D).collision_mask = 0
			add_child(body)
		var wall := LevelMesher.material(d.theme_for(c.z), "wall")
		var steel := Elevator._metal(Color(look.get("frame", "#4a4f5c")))
		var leaf := Elevator._metal(Color(look.get("color", "#9aa2b4")))
		_glow = Elevator._lamp(AWAY, 2.0)
		for s in d.elevator_doors(c.x, c.y, c.z):
			sides.append(Vector3(s.x, 0, s.y))
		var low := 0.0 if d.ch(c.x, c.y, c.z - 1) != "E" else -LevelMesher.SLAB
		var high := H - LevelMesher.SLAB
		for s: Vector2i in LevelData.SIDES.values():
			var n := Vector3(s.x, 0, s.y)
			var t := across(n)
			var put := func(a0: float, a1: float, y0: float, y1: float, d0: float, d1: float, mat: Material) -> void:
				Elevator._box(body, (t * (a1 - a0)).abs() + (n * (d1 - d0)).abs() + Vector3.UP * (y1 - y0),
					t * (a0 + a1) * 0.5 + n * (d0 + d1) * 0.5 + Vector3.UP * (y0 + y1) * 0.5, mat, solid)
			if not sides.has(n):
				if d.ch(c.x + s.x, c.y + s.y, c.z) != "#":
					put.call(-1.5, 1.5, low, high, 1.4, 1.5, wall)
				continue
			var half := WIDE * 0.5
			var in_ := half + 0.03                                             # the wall ends inside the frame: level with it, the two would flicker
			put.call(-1.5, -in_, low, high, 1.4, 1.5, wall)
			put.call(in_, 1.5, low, high, 1.4, 1.5, wall)
			put.call(-in_, in_, TALL + 0.03, high, 1.4, 1.5, wall)
			put.call(-in_, in_, -0.12, 0.0, 1.3, 1.5, steel)                   # the sill
			if low < 0.0:
				put.call(-in_, in_, low, -0.12, 1.4, 1.5, wall)
			# a frame that stands out from the wall, and the strip that says whether the car is here
			put.call(-half - 0.14, -half, 0.0, TALL + 0.14, 1.36, 1.55, steel)
			put.call(half, half + 0.14, 0.0, TALL + 0.14, 1.36, 1.55, steel)
			put.call(-half, half, TALL, TALL + 0.14, 1.36, 1.55, steel)
			Elevator._box(self, (t * 1.0).abs() + (n * 0.03).abs() + Vector3.UP * 0.06, n * 1.565 + Vector3.UP * (TALL + 0.07), _glow)
			_doors.append(Leaves.make(body, n, 1.33, leaf, solid))
			_signs.append(Elevator.sign(self, n * 1.56 + Vector3.UP * (TALL + 0.42), n))
			# the call button
			Elevator._box(self, (t * 0.2).abs() + (n * 0.04).abs() + Vector3.UP * 0.34, n * 1.52 + t * 1.24 + Vector3.UP * 1.25, steel)
			Elevator._box(self, (t * 0.09).abs() + (n * 0.03).abs() + Vector3.UP * 0.09, n * 1.55 + t * 1.24 + Vector3.UP * 1.27, _glow)
		sign_says(d.storey_label(c.z), 0)

	func set_open(k: float) -> void:
		for l in _doors:
			l.set_open(k)

	func glow(c: Color) -> void:
		_glow.albedo_color = c
		_glow.emission = c

	func sign_says(floor_: String, arrow: int) -> void:
		for s in _signs:
			s.text = Elevator.sign_text(floor_, arrow)


class Car:
	extends AnimatableBody3D
	var sides: Array[Vector3] = []       # every side it has a door on
	var _doors := {}                     # side -> Leaves
	var _signs: Array[Label3D] = []
	var _buttons: Array[StandardMaterial3D] = []

	func build(d: LevelData, c: Vector3i, solid := true) -> void:
		collision_layer = Layers.WORLD if solid else 0
		collision_mask = 0
		sync_to_physics = solid
		var look: Dictionary = Registry.theme(d.theme_for(c.z)).get("elevator", {})
		var stops := d.elevator_stops(c.x, c.y, d.elevator_foot(c.x, c.y, c.z))
		for f: int in stops:
			for s in d.elevator_doors(c.x, c.y, f):
				if not sides.has(Vector3(s.x, 0, s.y)):
					sides.append(Vector3(s.x, 0, s.y))
		var panel := Elevator._metal(Color(look.get("inside", "#6b7284")))
		var steel := Elevator._metal(Color(look.get("frame", "#4a4f5c")))
		var leaf := Elevator._metal(Color(look.get("color", "#9aa2b4")))
		if solid:
			Elevator._shape(self, Vector3(2.66, 0.12, 2.66), Vector3(0, -0.06, 0))
		Elevator._box(self, Vector3(2.66, 0.12, 2.66), Vector3(0, -0.045, 0), steel)      # a hair above the storey's own floor
		Elevator._box(self, Vector3(2.66, 0.1, 2.66), Vector3(0, ROOM + 0.05, 0), steel, solid)
		Elevator._box(self, Vector3(1.5, 0.04, 1.5), Vector3(0, ROOM - 0.02, 0), Elevator._lamp(Color(look.get("lamp", "#fff2dc")), 1.6))
		for s: Vector2i in LevelData.SIDES.values():
			var n := Vector3(s.x, 0, s.y)
			var t := Landing.across(n)
			var put := func(a0: float, a1: float, y0: float, y1: float, d0: float, d1: float, mat: Material, hard: bool) -> void:
				Elevator._box(self, (t * (a1 - a0)).abs() + (n * (d1 - d0)).abs() + Vector3.UP * (y1 - y0),
					t * (a0 + a1) * 0.5 + n * (d0 + d1) * 0.5 + Vector3.UP * (y0 + y1) * 0.5, mat, hard)
			if not sides.has(n):
				put.call(-1.3, 1.3, 0.0, ROOM, 1.26, 1.32, panel, solid)
				put.call(-1.1, 1.1, 0.95, 1.02, 1.2, 1.26, steel, false)       # a rail
				continue
			var half := WIDE * 0.5
			put.call(-1.3, -half, 0.0, ROOM, 1.15, 1.2, panel, solid)
			put.call(half, 1.3, 0.0, ROOM, 1.15, 1.2, panel, solid)
			put.call(-half, half, TALL, ROOM, 1.15, 1.2, panel, solid)
			_doors[n] = Leaves.make(self, n, 1.25, leaf, solid)
			_signs.append(Elevator.sign(self, n * 1.14 + Vector3.UP * (TALL + 0.12), -n, 0.6))
			# the panel with a button for every stop, beside the door
			var tall := 0.13 * stops.size() + 0.1
			Elevator._box(self, (t * 0.2).abs() + (n * 0.03).abs() + Vector3.UP * tall, n * 1.14 + t * 1.09 + Vector3.UP * 1.3, steel)
			for i in stops.size():
				if _buttons.size() <= i:
					_buttons.append(Elevator._lamp(Landing.AWAY, 1.0))
				Elevator._box(self, (t * 0.08).abs() + (n * 0.03).abs() + Vector3.UP * 0.08,
					n * 1.125 + t * 1.09 + Vector3.UP * (1.3 - tall * 0.5 + 0.115 + 0.13 * i), _buttons[i])
		var l := OmniLight3D.new()
		l.light_color = Color(look.get("lamp", "#fff2dc"))
		l.light_energy = 1.3
		l.light_specular = 0.15
		l.omni_range = 3.6
		l.position.y = ROOM - 0.5
		add_child(l)
		sign_says(d.storey_label(stops[0] if not stops.is_empty() else c.z), 0)

	func set_open(at_: Array[Vector3], k: float) -> void:
		for n in at_:
			if _doors.has(n):
				(_doors[n] as Leaves).set_open(k)

	func sign_says(floor_: String, arrow: int) -> void:
		for s in _signs:
			s.text = Elevator.sign_text(floor_, arrow)

	func light_button(i: int) -> void:
		for b in _buttons.size():
			_buttons[b].emission_energy_multiplier = 3.0 if b == i else 0.5
			_buttons[b].emission = Landing.HERE if b == i else Landing.AWAY


static func sign(on: Node3D, where: Vector3, n: Vector3, size := 1.0) -> Label3D:
	var l := Label3D.new()
	l.font_size = 64
	l.pixel_size = 0.0052 * size
	l.outline_size = 10
	l.modulate = Color(1.0, 0.72, 0.4)
	l.double_sided = false
	l.shaded = false
	l.position = where
	l.rotation.y = atan2(n.x, n.z)
	on.add_child(l)
	return l


static func sign_text(floor_: String, arrow: int) -> String:
	return floor_ if arrow == 0 else ("▲ " if arrow > 0 else "▼ ") + floor_


## A press point in the car (rides) or at a landing (calls).
class ElevatorButton:
	extends Node3D
	var elevator: Elevator
	var stop_index := -1        # -1 = the one in the car

	func _ready() -> void:
		add_to_group("interactable")

	func _floor(i: int) -> String:
		return elevator.level.data.storey_title(elevator.stops[i])

	func interact_prompt(actor: Node) -> String:
		var el := elevator
		if stop_index >= 0:
			return "" if el.at == stop_index and not el.moving or el.moving and el.target == stop_index else Lang.later("Call the elevator")
		if el.moving or not el.holds(actor as Node3D):
			return ""
		if el.held(el.at):
			return Lang.later("It has no power") if el.dark.has(el.at) else Lang.later("Locked until the fight is over")
		if el.stops.size() > 2:
			return Lang.later("Pick a floor")
		var to := el.next_stop()
		var c := el.needs(to, actor)
		var way := Lang.t("Up to %s", _floor(to)) if to > el.at else Lang.t("Down to %s", _floor(to))
		return Lang.t("%s: needs the %s keycard", [way, Lang.c("keycard", c)]) if c != "" else way

	func interact(actor: Node) -> void:
		var el := elevator
		if stop_index >= 0:
			Sfx.play_at("beep", global_position + Vector3.UP, -4.0)
			el.call_to(stop_index)
		elif el.stops.size() > 2:
			ElevatorPanel.open(el, actor as Node3D)
		else:
			el.ask(el.next_stop(), actor as Node3D)
