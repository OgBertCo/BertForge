class_name MovingPlatform
extends AnimatableBody3D
## A piece of floor that isn't always where you left it (BERT-FORGE §10.12), in a " cell. There's no other floor in that
## cell. Its option "platform" says which kind:
##   moving     goes round its "stops" ([[dx, dy, up], ...]: cells from its own cell, and metres up), "speed" m/s, with a
##              "wait" at each. "travel": back (there and back, by itself), round (from the last stop straight to the
##              first), switch (to the last stop while its wire is on, home while it's off), step (it goes when somebody
##              steps on, and comes to whoever stands waiting at one of its stops).
##   crumbling  holds for "time" seconds once somebody has stepped on it, and is back after "back" seconds (0: never).
##   blinking   "time" seconds there, "gone" seconds not.
##   still      stays put: for steps up, with "height".
## All: "w" and "d" in cells (1), "height" in metres above the floor (0), "delay" (a head start in seconds), "on" (a wire).
## Nobody is crushed by one: whoever is in its way, it passes through.

signal arrived(stop: int)

const CHAR := "\""
const KINDS := {
	"moving": {"name": "Moving platform", "color": "#dfe8f5", "desc": "Goes to and fro between its stops. Select it and press T to draw its route."},
	"crumbling": {"name": "Crumbling floor", "color": "#c8955a", "desc": "Gives way soon after somebody steps on it, and comes back later."},
	"blinking": {"name": "Blinking platform", "color": "#c78bff", "desc": "There for a while, then gone for a while."},
	"still": {"name": "Floating platform", "color": "#9fb0c8", "desc": "Stays where it is. Give it a height for steps up."},
}
const TRAVEL := ["back", "round", "switch", "step"]
const THICK := 0.24
const PULL := 6.0               # m/s² up to speed and back down
const NEAR := 2.6               # somebody this close to a stop is waiting for it
const FALL := 1.1               # seconds a piece that has given way is still seen falling
const WARN := 0.7               # seconds a blinking one flickers before it goes

var kind := "moving"
var travel := "back"
var speed := 2.6
var wait := 1.0
var time := 0.8
var gone := 2.0
var back := 3.0
var delay := 0.0
var size := Vector2(2.86, 2.86)
var stops: Array[Vector3] = [Vector3.ZERO]        # from its place in the level
var color := Color("#4fd0ff")
var emblem := ""                # the sign of the wire that works it (Wires.emblem_of)
var look := {}                  # the theme's row "platform": color, planks
var level: GridLevel
var at := 0                     # the stop it's at, or has left
var to := 0                     # the one it's on its way to
var here := true                # solid
var _home := Vector3.ZERO
var _s := 0.0                   # metres since `at`
var _v := 0.0
var _rest := 0.0
var _way := 1
var _dest := 0                  # travel "step": where it's wanted
var _boarded := false           # and whether whoever is on it has been taken where they were going
var _waiting := 0.0
var _on := true
var _t := 0.0
var _state := "whole"           # crumbling: whole, giving, falling, gone
var _look := 0.0
var _people: Array = []         # who's anywhere near
var _riders: Array = []
var _passed: Array = []         # those it goes through for now
var _model: Node3D
var _shape: CollisionShape3D
var _mats: Array[StandardMaterial3D] = []
var _hum := 0.0


## As the option table of a cell says.
static func make(o: Dictionary, col: Color) -> MovingPlatform:
	var p := MovingPlatform.new()
	p.kind = str(o.get("platform", "moving"))
	if not KINDS.has(p.kind):
		p.kind = "still"
	p.travel = str(o.get("travel", "back"))
	p.speed = maxf(float(o.get("speed", 2.6)), 0.2)
	p.wait = float(o.get("wait", 1.0))
	p.time = float(o.get("time", 2.0 if p.kind == "blinking" else 0.8))
	p.gone = float(o.get("gone", 2.0))
	p.back = float(o.get("back", 3.0))
	p.delay = float(o.get("delay", 0.0))
	p.size = size_of(o)
	p.stops = stops_of(o)
	if p.kind != "moving":
		p.stops.resize(1)
	p.color = col
	return p


## Its colour: that of the wire that works it, or its kind's.
static func tint(d: LevelData, _c: Vector3i, o: Dictionary) -> Color:
	var by := Wires.heard(o)
	return Wires.color_of(d, by[0]) if not by.is_empty() else Color(KINDS.get(str(o.get("platform", "moving")), KINDS.still).color)


static func size_of(o: Dictionary) -> Vector2:
	return Vector2(maxf(float(o.get("w", 1.0)), 0.3), maxf(float(o.get("d", 1.0)), 0.3)) * LevelData.CELL - Vector2.ONE * 0.14


## Its stops in metres from the middle of its cell, the first one where it starts.
static func stops_of(o: Dictionary) -> Array[Vector3]:
	var up := float(o.get("height", 0.0))
	var out: Array[Vector3] = [Vector3.UP * up]
	for s: Variant in o.get("stops", []):
		if s is Array and s.size() >= 2:
			out.append(Vector3(float(s[0]) * LevelData.CELL, up + (float(s[2]) if s.size() > 2 else 0.0), float(s[1]) * LevelData.CELL))
	return out


## The cells it stops at, for whoever has to know where it leads: the validator, the level report, the map.
static func cells_of(d: LevelData, c: Vector3i) -> Array[Vector3i]:
	var out: Array[Vector3i] = [c]
	var o := d.opts(c.x, c.y, c.z)
	if str(o.get("platform", "moving")) == "moving":
		for s: Vector3 in stops_of(o).slice(1):
			out.append(LevelData.world_to_cell(LevelData.cell_center(c.x, c.y, c.z) + s))
	return out


## Ways over for people on foot who can jump, for the validator and the level report: {cell: [cells]}. From a platform to
## what's in reach of it at any of its stops, along its route, and over a pit no wider than two cells. The cells where
## it stops are part of the way, though there's nothing in them.
static func ways(d: LevelData) -> Dictionary:
	var out := {}
	var link := func(a: Vector3i, b: Vector3i) -> void:
		if a != b:
			if not out.has(a):
				out[a] = []
			if not out[a].has(b):
				out[a].append(b)
	var spots: Array = []                                  # [cell, metres up, cells wide beyond one]
	for c in d.find_all(CHAR):
		var o := d.opts(c.x, c.y, c.z)
		var mine: Array[Vector3i] = []
		var points := stops_of(o)
		if str(o.get("platform", "moving")) != "moving":
			points.resize(1)
		for s in points:
			var p := LevelData.cell_center(c.x, c.y, c.z) + s
			var at_ := LevelData.world_to_cell(p + Vector3.UP * 0.05)
			mine.append(at_)
			spots.append([at_, p.y, maxf(maxf(float(o.get("w", 1.0)), float(o.get("d", 1.0))) - 1.0, 0.0) * 0.5])
		for a in mine:
			for b in mine:
				link.call(a, b)
	for s: Array in spots:
		var c: Vector3i = s[0]
		var reach: float = 3.0 + s[2]
		for t: Array in spots:
			if t != s and _leaps(d, c, s[1], t[0], t[1], reach + t[2]):
				link.call(c, t[0])
		var n := ceili(reach)
		for f in [c.z, c.z - 1, c.z + 1]:
			for dy in range(-n, n + 1):
				for dx in range(-n, n + 1):
					var g := Vector3i(c.x + dx, c.y + dy, f)
					if not d.inside(g.x, g.y, g.z) or d.blocks(g.x, g.y, g.z) or LevelData.is_void(d.ch(g.x, g.y, g.z)):
						continue
					if _leaps(d, c, s[1], g, f * LevelData.STOREY, reach):
						link.call(c, g)
					if _leaps(d, g, f * LevelData.STOREY, c, s[1], reach):
						link.call(g, c)
	for c in d.find_all("`"):                               # over a pit, straight across
		for s: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var a := Vector3i(c.x - s.x, c.y - s.y, c.z)
			if not _firm(d, a):
				continue
			for far in [1, 2]:
				var b := Vector3i(c.x + s.x * far, c.y + s.y * far, c.z)
				if _firm(d, b):
					link.call(a, b)
					link.call(b, a)
				if d.ch(b.x, b.y, b.z) != "`":
					break
	return out


static func _firm(d: LevelData, c: Vector3i) -> bool:
	return d.inside(c.x, c.y, c.z) and not d.blocks(c.x, c.y, c.z) and not LevelData.is_void(d.ch(c.x, c.y, c.z))


## Can somebody jump from one to the other? `up` in metres from the ground, `reach` in cells from middle to middle.
static func _leaps(d: LevelData, a: Vector3i, a_up: float, b: Vector3i, b_up: float, reach: float) -> bool:
	var way := Vector2(b.x - a.x, b.y - a.y)
	if way.length() > reach + 0.01 or b_up - a_up > 2.2 or a_up - b_up > LevelData.STOREY + 0.5:
		return false
	var low := a if a.z < b.z else b
	var top := maxi(a.z, b.z)
	for f in range(low.z + 1, top + 1):                    # nor a floor over the lower one
		if not d.no_floor(low.x, low.y, f):
			return false
	var n := ceili(way.length() * 2.0)
	for i in range(1, n):                                  # nor a wall between them
		var p := Vector2(a.x + 0.5, a.y + 0.5) + way * i / n
		if d.blocks(floori(p.x), floori(p.y), top):
			return false
	return true


func _ready() -> void:
	add_to_group("platform")
	collision_layer = Layers.WORLD
	collision_mask = 0
	sync_to_physics = process_mode != PROCESS_MODE_DISABLED        # one that's only looked at stays where it's put
	rotation = Vector3.ZERO          # it knows no front
	_home = global_position
	_shape = Elevator._shape(self, Vector3(size.x, THICK, size.y), Vector3(0, -THICK * 0.5, 0))
	_model = Node3D.new()
	add_child(_model)
	_build()
	_rest = wait - delay
	_t = delay
	_put(stops[0])
	if stops.size() > 1 and process_mode != PROCESS_MODE_DISABLED:
		_track()


func set_power(yes: bool) -> void:
	_on = yes
	_glow()


# ------------------------------------------------------------------ who's on it

func holds(n: Node3D) -> bool:
	var p := n.global_position - place()
	return here and absf(p.x) < size.x * 0.5 + 0.3 and absf(p.z) < size.y * 0.5 + 0.3 and p.y > -0.2 and p.y < 0.6


## Where the middle of its top is, even between two physics frames.
func place() -> Vector3:
	return _home + _offset()


func _offset() -> Vector3:
	if at == to or at >= stops.size() or to >= stops.size():
		return stops[mini(at, stops.size() - 1)]
	return stops[at] + stops[at].direction_to(stops[to]) * _s


## The one somebody is standing on, null if they're on firm ground.
static func under(n: Node3D) -> MovingPlatform:
	for p: MovingPlatform in n.get_tree().get_nodes_in_group("platform"):
		if p.holds(n):
			return p
	return null


func _watch(delta: float) -> void:
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.1
	_people.clear()
	var reach := maxf(size.x, size.y) * 0.5 + 3.5
	for g: String in ["player", "companion", "enemy", "npc"]:
		for n: Node3D in get_tree().get_nodes_in_group(g):
			if n.has_method("is_alive") and not n.is_alive():
				continue
			var near := kind == "moving" and travel == "step" and stops.any(func(s: Vector3) -> bool: return n.global_position.distance_to(_home + s) < reach)
			if near or n.global_position.distance_to(place()) < reach:
				_people.append(n)
	_riders = _people.filter(_stands_on)


func _stands_on(n: Node3D) -> bool:
	if n.get("puppet") == true:              # somebody on another machine: only their place is known here
		return holds(n) and absf(n.global_position.y - place().y) < 0.15
	return holds(n) and (not n is CharacterBody3D or (n as CharacterBody3D).is_on_floor())


## Whoever it would run into, it passes through until they're out of it again.
func _make_way() -> void:
	var mid := place()
	for n: Variant in _passed.duplicate():
		if not is_instance_valid(n) or not _runs_into(n, mid, 0.12):
			_passed.erase(n)
			if is_instance_valid(n):
				(n as PhysicsBody3D).remove_collision_exception_with(self)
				remove_collision_exception_with(n)
	for n: Variant in _people:
		if is_instance_valid(n) and n is PhysicsBody3D and not _passed.has(n) and _runs_into(n, mid, 0.06):
			_passed.append(n)
			(n as PhysicsBody3D).add_collision_exception_with(self)
			add_collision_exception_with(n)


func _runs_into(n: Node3D, mid: Vector3, extra: float) -> bool:
	var p := n.global_position - mid
	return absf(p.x) < size.x * 0.5 + 0.35 + extra and absf(p.z) < size.y * 0.5 + 0.35 + extra and p.y < -0.3 and p.y + 1.85 > -THICK - extra


# ------------------------------------------------------------------ every tick

func _physics_process(delta: float) -> void:
	match kind:
		"moving":
			_watch(delta)
			_move(delta)
		"crumbling":
			_watch(delta)
			_crumble(delta)
		"blinking":
			_watch(delta)
			_blink(delta)
		_:
			set_physics_process(false)


func _put(p: Vector3) -> void:
	global_position = _home + p


func _move(delta: float) -> void:
	if stops.size() < 2:
		return
	if travel == "step":
		_who_wants_it(delta)
	if at == to:
		_rest -= delta
		if _rest > 0.0:
			return
		to = _next()
		if to == at:
			return
		_s = 0.0
	var far := stops[at].distance_to(stops[to])
	var through := wait <= 0.0 and _on and travel in ["back", "round"] and stops.size() > 2
	var most := speed if through else maxf(sqrt(2.0 * PULL * maxf(far - _s, 0.0)), 0.2)
	_v = minf(minf(_v + PULL * delta, speed), most)
	_s = minf(_s + _v * delta, far)
	_put(_offset())
	_make_way()
	_hum -= delta
	if _hum <= 0.0:
		_hum = 0.6
		Sfx.play_at("lift_hum", global_position, -12.0, 16.0)
	if _s >= far - 0.0005:
		at = to
		_s = 0.0
		_rest = maxf(wait, 0.0)
		if not through:
			_v = 0.0
		_put(stops[at])
		arrived.emit(at)


## Where to from the stop it's at. The same stop: nowhere, for now.
func _next() -> int:
	var last := stops.size() - 1
	match travel:
		"switch":
			return mini(at + 1, last) if _on else maxi(at - 1, 0)
		"step":
			return at + signi(_dest - at) if _on else at
		"round":
			return (at + 1) % stops.size() if _on else at
	if not _on:
		return at
	if at + _way < 0 or at + _way > last:
		_way = -_way
	return at + _way


## "step": it takes whoever steps on to the other end, and fetches whoever stands at a stop without it.
func _who_wants_it(delta: float) -> void:
	if at != to or at != _dest:
		return
	if _riders.is_empty():
		_boarded = false
		var who := -1
		for n: Variant in _people:
			if not is_instance_valid(n) or n.is_in_group("enemy"):
				continue
			for i in stops.size():
				var p: Vector3 = (n as Node3D).global_position - _home - stops[i]
				if i != at and Vector2(p.x, p.z).length() < maxf(size.x, size.y) * 0.5 + NEAR - 1.0 and absf(p.y) < 1.2:
					who = i
		_waiting = _waiting + delta if who >= 0 else 0.0
		if _waiting > 0.7 and _rest <= 0.0:
			_waiting = 0.0
			_dest = who
	elif not _boarded:
		_waiting += delta
		if _waiting > 0.5 and (_waiting > 3.5 or not _followers_coming()):
			_waiting = 0.0
			_boarded = true
			_dest = 0 if at == stops.size() - 1 else stops.size() - 1
			_rest = 0.0


## Is somebody on their way on, after whoever they follow?
func _followers_coming() -> bool:
	for n: Node3D in get_tree().get_nodes_in_group("companion") + get_tree().get_nodes_in_group("npc"):
		if _riders.has(n) or n.get("waiting") == true or n.get("following") == false or n.global_position.distance_to(place()) > 9.0:
			continue
		var lead: Variant = n.get("leader")
		if lead != null and is_instance_valid(lead) and _riders.has(lead):
			return true
	return false


## For somebody who follows `leader`: a place beside them on the platform they're standing on, INF if there's none to go to.
static func place_beside(who: Node3D, leader: Node3D) -> Vector3:
	var p := under(leader)
	if p == null:
		return Vector3.INF
	var mid := p.place()
	var to_me := who.global_position - mid
	if absf(to_me.y) > 0.6 or maxf(absf(to_me.x) - p.size.x * 0.5, absf(to_me.z) - p.size.y * 0.5) > (2.2 if p.at == p.to else -0.2):
		return Vector3.INF
	var lead := leader.global_position - mid
	var best := Vector3.INF
	var most := 0.7
	for x: float in [-0.8, 0.0, 0.8]:
		for z: float in [-0.8, 0.0, 0.8]:
			var s := Vector3(x * maxf(p.size.x * 0.5 - 0.45, 0.0), 0, z * maxf(p.size.y * 0.5 - 0.45, 0.0))
			var room := Vector2(s.x - lead.x, s.z - lead.z).length()
			for o: Variant in p._riders:
				if is_instance_valid(o) and o != who and o != leader:
					room = minf(room, Vector2(s.x + mid.x - o.global_position.x, s.z + mid.z - o.global_position.z).length())
			room -= Vector2(s.x - to_me.x, s.z - to_me.z).length() * 0.1
			if room > most:
				most = room
				best = mid + s
	return best


# ------------------------------------------------------------------ giving way, blinking

func _crumble(delta: float) -> void:
	_t += delta
	match _state:
		"whole":
			if _on and not _riders.is_empty():
				_say("giving")
				Sfx.play_at("impact", global_position, 2.0, 30.0)
		"giving":
			var k := 0.02 + 0.03 * _t / maxf(time, 0.1)
			_model.position = Vector3(randf_range(-k, k), randf_range(-k, 0.0), randf_range(-k, k))
			if _t >= time:
				_say("falling")
				Sfx.play_at("slam", global_position, -8.0, 40.0)
				Fx.burst(self, global_position + Vector3.DOWN * 0.2, Vector3.UP, color.darkened(0.3), 14, 2.0, 0.1, 3.0, 12.0, 0.6)
		"falling":
			_model.position.y = -10.0 * _t * _t
			_model.rotation = Vector3(0.25, 0.0, -0.18) * _t
			if _t >= FALL:
				_say("gone")
		"gone":
			if back > 0.0 and _t >= back and not _somebody_there():
				_say("whole")
				Sfx.play_at("reload_in", global_position, -4.0, 30.0)


func _say(s: String) -> void:
	_state = s
	_t = 0.0
	_solid(s in ["whole", "giving"])
	_model.visible = s != "gone"
	if s == "whole":
		_model.transform = Transform3D()
		_model.scale = Vector3.ONE * 0.6
		create_tween().tween_property(_model, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _solid(yes: bool) -> void:
	here = yes
	_shape.set_deferred("disabled", not yes)


func _somebody_there() -> bool:
	var mid := place()
	return _people.any(func(n: Variant) -> bool:
		if not is_instance_valid(n):
			return false
		var p: Vector3 = (n as Node3D).global_position - mid
		return absf(p.x) < size.x * 0.5 + 0.4 and absf(p.z) < size.y * 0.5 + 0.4 and p.y < 0.05 and p.y > -2.1)


func _blink(delta: float) -> void:
	_t += delta
	var now := fposmod(_t, time + gone)
	var yes := _on and now < time
	if yes and not here and _somebody_there():
		yes = false                      # not in the middle of somebody falling past
	if yes != here:
		_solid(yes)
		Sfx.play_at("cloak" if not yes else "shield", global_position, -14.0, 18.0)
	var k := 1.0 if yes else 0.12
	if yes and time - now < WARN and fmod(now, 0.14) < 0.07:
		k = 0.45
	for m in _mats:
		m.albedo_color.a = k
		m.emission_energy_multiplier = 1.6 * k


# ------------------------------------------------------------------ what it looks like

func _build() -> void:
	var w := size.x
	var d := size.y
	var deck := Elevator._metal(Color(look.get("color", "#59606e")))
	var edge := Elevator._lamp(color, 1.6)
	match kind:
		"crumbling":
			# loose planks of a different length, no two alike
			var n := maxi(roundi(w / 0.48), 2)
			for i in n:
				var tone := 0.12 * ((i * 7) % 5) / 5.0
				var long := d - 0.06 - 0.12 * ((i * 3) % 4) / 4.0
				Elevator._box(_model, Vector3(w / n - 0.05, 0.1, long), Vector3((i + 0.5) * w / n - w * 0.5, -0.05 - 0.015 * (i % 2), 0.03 * ((i % 3) - 1)), Elevator._metal(Color(look.get("planks", "#9a7348")).darkened(tone)))
			for z: float in [-0.32, 0.32]:
				Elevator._box(_model, Vector3(w - 0.1, 0.1, 0.16), Vector3(0, -0.15, d * z), Elevator._metal(Color(look.get("planks", "#9a7348")).darkened(0.45)))
			return
		"blinking":
			for part: Array in [[Vector3(w - 0.12, 0.07, d - 0.12), Vector3(0, -0.055, 0), 0.55], [Vector3(w, 0.1, 0.07), Vector3(0, -0.05, d * 0.5 - 0.035), 1.0],
					[Vector3(w, 0.1, 0.07), Vector3(0, -0.05, 0.035 - d * 0.5), 1.0], [Vector3(0.07, 0.1, d - 0.14), Vector3(w * 0.5 - 0.035, -0.05, 0), 1.0], [Vector3(0.07, 0.1, d - 0.14), Vector3(0.035 - w * 0.5, -0.05, 0), 1.0]]:
				var m := Elevator._lamp(color.darkened(1.0 - float(part[2])), 1.6)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				_mats.append(m)
				Elevator._box(_model, part[0], part[1], m)
			return
	Elevator._box(_model, Vector3(w, THICK, d), Vector3(0, -THICK * 0.5, 0), deck)
	Elevator._box(_model, Vector3(w - 0.5, 0.012, d - 0.5), Vector3(0, 0.004, 0), Elevator._metal(Color(look.get("color", "#59606e")).lightened(0.12)))
	if kind == "still":
		edge = Elevator._metal(color)
	else:
		_mats.append(edge)
	for s: float in [-1.0, 1.0]:
		Elevator._box(_model, Vector3(w, 0.05, 0.08), Vector3(0, -0.02, s * (d * 0.5 - 0.035)), edge)
		Elevator._box(_model, Vector3(0.08, 0.05, d), Vector3(s * (w * 0.5 - 0.035), -0.02, 0), edge)
	if emblem != "":
		Emblem.plate(_model, emblem, minf(minf(w, d) * 0.22, 0.4), Vector3(0, 0.012, 0), Vector3.UP, color, false)
	if kind == "moving":
		Elevator._box(_model, Vector3(w * 0.45, 0.2, d * 0.45), Vector3(0, -THICK - 0.1, 0), Elevator._metal(Color("#2a2d36")))
		Elevator._box(_model, Vector3(w * 0.28, 0.03, d * 0.28), Vector3(0, -THICK - 0.21, 0), edge)
	_glow()


func _glow() -> void:
	if kind == "moving":
		for m in _mats:
			m.emission_energy_multiplier = 1.6 if _on or travel == "switch" else 0.15
			m.albedo_color = color if _on or travel == "switch" else color.darkened(0.55)


## The rail it runs along, so you see where it goes.
func _track() -> void:
	var t := route_model(stops, travel, Elevator._metal(Color("#3a3f4c")), Elevator._lamp(color, 0.9), size.x)
	t.top_level = true
	add_child(t)
	t.global_position = _home


## A rail through `points`, with a lamp at each. Straight up it runs on either side of something `wide`.
static func route_model(points: Array[Vector3], how: String, rail: Material, lamp: Material, wide := 0.0) -> Node3D:
	var root := Node3D.new()
	var low := Vector3.DOWN * 0.52
	for i in points.size():
		var j := i + 1
		if j >= points.size():
			j = 0 if how == "round" and points.size() > 2 else i
		var steep := false
		for k: int in [j, maxi(i - 1, 0)]:
			steep = steep or _steep(points[i], points[k])
		for side in _sides(steep, wide):
			Elevator._box(root, Vector3(0.22, 0.1, 0.22) if side == Vector3.ZERO else Vector3(0.05, 0.1, 0.3), points[i] + (low if side == Vector3.ZERO else Vector3.DOWN * THICK * 0.5) + side, lamp)
		var a := points[i] + low
		var b := points[j] + low
		if a.distance_to(b) < 0.05:
			continue
		var way := (b - a).normalized()
		for side in _sides(_steep(a, b), wide):
			var bar := Elevator._box(root, Vector3(0.09, 0.06, a.distance_to(b)) if side == Vector3.ZERO else Vector3(0.12, 0.04, a.distance_to(b)), (a + b) * 0.5 + side, rail)
			bar.basis = Basis.looking_at(way, Vector3.RIGHT if absf(way.y) > 0.95 else Vector3.UP)
	return root


static func _steep(a: Vector3, b: Vector3) -> bool:
	return Vector2(b.x - a.x, b.z - a.z).length() < 0.1 and absf(a.y - b.y) > 0.1


static func _sides(steep: bool, wide: float) -> Array[Vector3]:
	if steep and wide > 0.0:
		return [Vector3(wide * 0.5 + 0.04, 0, 0), Vector3(-wide * 0.5 - 0.04, 0, 0)]
	return [Vector3.ZERO]


# ------------------------------------------------------------------ checkpoints and other machines

func save_state() -> Dictionary:
	match kind:
		"moving":
			var i := to if travel in ["step", "switch"] else at
			return {"at": i} if i != 0 else {}
		"crumbling":
			return {"gone": true} if back <= 0.0 and _state != "whole" else {}
	return {}


func load_state(d: Dictionary) -> void:
	if d.get("gone", false) == true:
		_say("gone")
	elif d.has("at"):
		at = clampi(int(d.at), 0, stops.size() - 1)
		to = at
		_dest = at
		_put(stops[at])


## Where it is in its round, for the other machines of an online match, and the same the other way.
func net_state() -> Array:
	return [at, to, _s, _rest, _way, _dest, _t]


func set_net_state(a: Array) -> void:
	if a.size() < 7 or int(a[0]) >= stops.size() or int(a[1]) >= stops.size():
		return
	var off := at != int(a[0]) or to != int(a[1]) or absf(_s - float(a[2])) > 0.25
	if kind == "moving" and off:
		at = int(a[0])
		to = int(a[1])
		_s = float(a[2])
		_rest = float(a[3])
		_way = int(a[4])
		_dest = int(a[5])
		_put(_offset())
	elif kind == "blinking" and absf(_t - float(a[6])) > 0.1:
		_t = float(a[6])
