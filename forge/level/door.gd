class_name Door
extends Node3D
## A door in a "D" / "1" / "2" / "3" cell (BERT-FORGE §6.11): swings (kickable) or slides, opens
## for anyone who walks up to it, locked doors open only for a carrier of the matching keycard. A gate is bars that lift:
## people are stopped, sight and bullets aren't. A door with the option "on" is worked by a switch (§10.11): open for as
## long as that is on, and otherwise shut to everybody.

signal opened
signal unlocked_now

const WIDTH := 1.9
const HEIGHT := 3.0
const THICK := 0.12
const LOOK := 0.1                # seconds between looks while nobody is about
const NEAR := 3.2                # metres: who is closer than this matters to it
const WHO := ["player", "companion", "enemy", "npc"]      # the groups of those it opens for

## By keycard: red, blue and gold as the player sees them (Palette).
static var LOCK_COLORS: Dictionary:
	get: return Palette.keys()

var lock_color := ""           # "" | red | blue | gold
var emblem := ""               # the sign of the wire that works it (Wires.emblem_of)
var style := "swing"           # swing | slide | gate
var paint := {}                # the theme's "door" row: color, strip, glow (locked doors keep their key's colour)
var along_z := true            # passage runs along z (panel spans x)
var cell := Vector3i.ZERO
var unlocked := false
var is_open := false
var _hinge: Node3D
var _body: AnimatableBody3D
var _target := 0.0:
	set(v):
		_target = v
		wake()
var _amount := 0.0
var _close_t := 0.0
var _kick_speed := 0.0
var _panel: CollisionShape3D
var _probe: BoxShape3D           # the panel inflated a little, to find actors touching it
var sealed := false              # held shut by an area until its fight is over (§10.8)
var worked := ""                 # "" = by hand | "on" | "off": by a switch
var _strip: StandardMaterial3D
var _leaf: StandardMaterial3D    # the panel, or a gate's bars
var _layer := Layers.WORLD
var solid := true                # false while moving or while an actor overlaps the panel
var _look_t := randf() * LOOK    # a shut door looks around now and then, each on its own beat
var _busy := false               # somebody is close enough to matter


func _ready() -> void:
	add_to_group("door")
	add_to_group("interactable")
	rotation.y = 0.0 if along_z else PI / 2.0
	_hinge = Node3D.new()
	_hinge.position = Vector3(-WIDTH * 0.5, 0, 0)
	add_child(_hinge)
	_body = AnimatableBody3D.new()
	_body.collision_layer = Layers.WORLD
	_body.collision_mask = 0
	_body.sync_to_physics = false
	_hinge.add_child(_body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(WIDTH - 0.04, HEIGHT - 0.02, THICK)
	cs.shape = bs
	cs.position = Vector3(WIDTH * 0.5, HEIGHT * 0.5, 0)
	_body.add_child(cs)
	_panel = cs
	_probe = BoxShape3D.new()
	_probe.size = bs.size + Vector3(0.1, -0.1, 0.25)
	unlocked = lock_color == ""
	_layer = Layers.WORLD
	if style == "gate":
		_layer = Layers.SNAG
		_body.collision_layer = _layer
		_bars()
		_dress()
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = bs.size
	mi.mesh = bm
	mi.position = cs.position
	var m := StandardMaterial3D.new()
	_leaf = m
	m.roughness = 0.5
	m.metallic = 0.4
	mi.material_override = m
	_body.add_child(mi)
	# a light strip / lock panel so the colour reads from a distance
	var strip := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(WIDTH * 0.8, 0.12, THICK + 0.03)
	strip.mesh = sm
	strip.position = Vector3(WIDTH * 0.5, HEIGHT * 0.62, 0)
	var smat := StandardMaterial3D.new()
	smat.emission_enabled = true
	smat.emission_energy_multiplier = float(paint.get("glow", 2.5)) if lock_color == "" else 2.5
	strip.material_override = smat
	_strip = smat
	_body.add_child(strip)
	_dress()


## The colours of its lock, and on both sides the sign that says the same (Emblem).
func _dress() -> void:
	_colours()
	Game.colors_changed.connect(_colours)
	var says: String = Emblem.KEYS.get(lock_color, emblem)
	if says != "":
		for s: float in [-1.0, 1.0]:
			Emblem.plate(_body, says, 0.13, Vector3(WIDTH * 0.5, HEIGHT * 0.62, s * (THICK * 0.5 + 0.016)), Vector3(0, 0, s))


func _colours() -> void:
	_leaf.albedo_color = Color(paint.get("color", Color(0.32, 0.34, 0.4))) if lock_color == "" else LOCK_COLORS[lock_color].darkened(0.35)
	var c: Color = LOCK_COLORS.get(lock_color, Color(paint.get("strip", Color(0.3, 0.9, 1.0))))
	_strip.albedo_color = c
	_strip.emission = c
	if sealed or worked != "":
		_stand()


## A gate: upright bars with the lock's (or the theme's) colour across them.
func _bars() -> void:
	var iron := Elevator._metal(Color.WHITE)
	_leaf = iron
	for i in 7:
		Elevator._box(_body, Vector3(0.07, HEIGHT - 0.04, 0.07), Vector3(0.13 + i * (WIDTH - 0.26) / 6.0, HEIGHT * 0.5, 0), iron)
	for y: float in [0.5, HEIGHT - 0.3]:
		Elevator._box(_body, Vector3(WIDTH - 0.06, 0.09, 0.1), Vector3(WIDTH * 0.5, y, 0), iron)
	_strip = Elevator._lamp(Color.WHITE, 2.0)
	Elevator._box(_body, Vector3(WIDTH - 0.06, 0.12, 0.12), Vector3(WIDTH * 0.5, HEIGHT * 0.62, 0), _strip)


func _physics_process(delta: float) -> void:
	var real := Game.real_delta(delta)
	_look_t -= real
	if _look_t <= 0.0:
		_look_t = LOOK
		_busy = _someone_near(NEAR)
	if not _busy and not is_open and solid and is_equal_approx(_amount, _target):
		Watch.over(self)            # shut, and nobody near: nothing to do until somebody comes
		set_physics_process(false)
		return
	if is_open:
		_close_t -= real
		if worked != "on" and _close_t <= 0.0 and not _someone_near(2.2):
			close()
	elif unlocked and not shut_off() and _someone_near(1.7, true):
		open_for(_nearest_actor())
	elif not unlocked and worked == "":
		# a keycard carrier walking up unlocks it
		for p in get_tree().get_nodes_in_group("player"):
			var keys: Variant = p.get("keys")
			if keys is Dictionary and keys.get(lock_color, false) and (p as Node3D).global_position.distance_to(global_position) < 2.2:
				unlock()
				open_for(p)
				HUD.toast(Lang.t("The %s door is unlocked", Lang.c("door", lock_color)), Door.LOCK_COLORS[lock_color])
	var speed := (3.2 if style != "gate" else (1.6 if is_open else 3.0)) if _kick_speed <= 0.0 else _kick_speed
	_amount = move_toward(_amount, _target, speed * real)
	if _kick_speed > 0.0 and is_equal_approx(_amount, _target):
		_kick_speed = 0.0
	if style == "gate":
		_hinge.position.y = absf(_amount) * (HEIGHT - 0.12)
	elif style == "slide":
		_hinge.position.x = -WIDTH * 0.5 + absf(_amount) * (WIDTH - 0.1)
		_hinge.rotation.y = 0.0
	else:
		_hinge.rotation.y = _amount * deg_to_rad(100.0)
	# Never trap anyone: a moving door passes through people, and only goes solid again once they step
	# clear. An open one gives way to a touch, so nobody is caught behind it. A shut one holds.
	var gives := is_open or not solid
	var want := is_equal_approx(_amount, _target) and not (gives and _busy and _actor_in_panel())
	if want != solid:
		solid = want
		_body.collision_layer = _layer if solid else 0


func wake() -> void:
	_look_t = 0.0
	set_physics_process(true)


## Looks out for somebody coming near, for all the shut doors beside each other in the tree, so that a town full of doors
## doesn't have each of them ask after everybody.
class Watch:
	extends Node
	var doors := {}                  # cell -> the doors in reach of whoever stands in it
	var _known := {}
	var _t := 0.0

	static func over(d: Door) -> void:
		var home := d.get_parent()
		var w := home.get_node_or_null("DoorWatch") as Watch
		if w == null:
			w = Watch.new()
			w.name = "DoorWatch"
			home.add_child(w)
		var c := w.cell_of(d.global_position)
		if w._known.get(d) == c:
			return
		w._known[d] = c
		for y in range(-2, 3):
			for x in range(-2, 3):
				w.doors.get_or_add(c + Vector2i(x, y), []).append(d)

	func cell_of(p: Vector3) -> Vector2i:
		return Vector2i(floori(p.x / LevelData.CELL), floori(p.z / LevelData.CELL))

	func _physics_process(delta: float) -> void:
		_t -= Game.real_delta(delta)
		if _t > 0.0:
			return
		_t = LOOK
		for g: String in Door.WHO:
			for a in get_tree().get_nodes_in_group(g):
				var n := a as Node3D
				if n == null or n is ForgePlayer and (n as ForgePlayer).away:
					continue
				for d: Variant in doors.get(cell_of(n.global_position), []):
					if is_instance_valid(d) and not (d as Door).is_physics_processing() and (d as Door).beside(n, NEAR):
						(d as Door).wake()


func _actor_in_panel() -> bool:
	if not is_inside_tree():
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform = _panel.global_transform
	q.collision_mask = Layers.PLAYER | Layers.ACTOR
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _actors() -> Array:
	var out := []
	for g: String in WHO:
		out.append_array(get_tree().get_nodes_in_group(g))
	return out


func beside(n: Node3D, r: float) -> bool:
	return n.global_position.distance_to(global_position + Vector3.UP * 0.9) < r + 0.9


func _someone_near(r: float, only_living := false) -> bool:
	for a in _actors():
		var n := a as Node3D
		if n and beside(n, r):
			if only_living and n.has_method("is_alive") and not n.is_alive():
				continue
			return true
	return false


func _nearest_actor() -> Node3D:
	var best: Node3D = null
	var bd := INF
	for a in _actors():
		var n := a as Node3D
		var d := n.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = n
	return best


## Opens away from `who` (swing doors).
func open_for(who: Node3D, kicked := false) -> void:
	if not unlocked or shut_off():
		return
	# A positive swing turns the panel toward local -z, so an opener on the +z side gets +1.
	var side := 1.0
	if who:
		var local := to_local(who.global_position)
		side = 1.0 if local.z > 0.0 else -1.0
	if style != "swing":
		side = 1.0
	if not is_open:
		Sfx.play_at("door", global_position + Vector3.UP * 1.5)
		opened.emit()
	is_open = true
	_target = side
	_close_t = 4.0
	if kicked:
		_kick_speed = 14.0


func close() -> void:
	is_open = false
	_target = 0.0


## Shuts the door and keeps it shut, whoever pushes, kicks or has a key; false gives it back.
func seal(on: bool) -> void:
	if sealed == on:
		return
	sealed = on
	_stand()


## A switch opens it and keeps it open, or shuts it.
func set_power(yes: bool) -> void:
	worked = "on" if yes else "off"
	if yes:
		unlocked = true
	_stand()


## Will nobody get it open now?
func shut_off() -> bool:
	return sealed or worked == "off"


func _stand() -> void:
	if shut_off():
		close()
	elif worked == "on" and not is_open:
		open_for(null)
	var c: Color = LOCK_COLORS.red if sealed else Color(paint.get("strip", Color(0.3, 0.9, 1.0)))
	_strip.albedo_color = c.darkened(0.5) if worked == "off" and not sealed else c
	_strip.emission = c
	_strip.emission_energy_multiplier = 0.3 if worked == "off" and not sealed else 2.0
	for lv in get_tree().get_nodes_in_group("level"):
		(lv as GridLevel).set_cell_blocked(cell, shut_off())


## A kick from the player (§4.8): bursts open and flattens anyone right behind.
func kick(who: Node3D) -> bool:
	if not unlocked or shut_off() or style != "swing" or is_open:
		return false
	open_for(who, true)
	Sfx.play_at("kick", global_position + Vector3.UP, 3.0)
	Game.shake(0.35, who)
	var fwd := (global_position - who.global_position)
	fwd.y = 0
	fwd = fwd.normalized()
	for e in get_tree().get_nodes_in_group("enemy"):
		var n := e as Node3D
		var to := n.global_position - global_position
		if to.length() < 2.4 and to.normalized().dot(fwd) > 0.2:
			Combat.apply(n, {"amount": 25.0, "point": n.global_position + Vector3.UP, "dir": fwd,
				"source": who, "kind": "kick", "launch": fwd * 12.0 + Vector3.UP * 3.0})
	return true


func try_unlock(keys: Dictionary) -> bool:
	if unlocked:
		return true
	if keys.get(lock_color, false):
		unlock()
		return true
	return false


func unlock() -> void:
	if unlocked:
		return
	unlocked = true
	Sfx.play_at("beep", global_position + Vector3.UP * 1.5)
	for lv in get_tree().get_nodes_in_group("level"):
		(lv as GridLevel).set_cell_blocked(cell, false)
	unlocked_now.emit()


func save_state() -> Dictionary:
	return {"unlocked": true} if unlocked and lock_color != "" and worked == "" else {}


func load_state(_d: Dictionary) -> void:
	unlocked = true
	for lv in get_tree().get_nodes_in_group("level"):
		(lv as GridLevel).set_cell_blocked(cell, false)


func net_state() -> Dictionary:
	var d := {}
	if unlocked and lock_color != "" and worked == "":
		d["unlocked"] = true
	if sealed:
		d["sealed"] = true
	return d


func net_load(d: Dictionary) -> void:
	if d.get("unlocked", false) == true:
		unlock()
	seal(d.get("sealed", false) == true)


# interactable
func interact_prompt(actor: Node) -> String:
	if sealed:
		return Lang.later("Locked until the fight is over")
	if worked != "":
		return "" if worked == "on" else Lang.later("Something else opens this")
	if not unlocked:
		var keys: Dictionary = actor.get("keys") if actor.get("keys") != null else {}
		return Lang.t("Unlock (%s keycard)", Lang.c("keycard", lock_color)) if keys.get(lock_color, false) else Lang.t("Locked: needs the %s keycard", Lang.c("keycard", lock_color))
	return Lang.later("Close door") if is_open else Lang.later("Open door")


func interact(actor: Node) -> void:
	if worked == "on":
		return
	if shut_off():
		Sfx.play_at("door_locked", global_position + Vector3.UP * 1.5)
		return
	if not unlocked:
		var keys: Dictionary = actor.get("keys") if actor.get("keys") != null else {}
		if not try_unlock(keys):
			Sfx.play_at("door_locked", global_position + Vector3.UP * 1.5)
			return
	if is_open:
		close()
	else:
		open_for(actor as Node3D)
