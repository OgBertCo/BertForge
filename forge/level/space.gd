class_name Space
extends Node3D
## A level out in space (BERT-FORGE §10.19): nothing falls, there are stars instead of a sky, and rocks and wrecks instead of
## ground. The grid (§10.1) is only there for decks somebody can walk on; the cells round it are `~`, open. Everything else
## comes from the sidecar's "space", in metres, like the props:
##   middle [x, y, z], radius     how far out there's anything; beyond it everybody is pushed back, gently
##   weight                       where things fall: true for everywhere, or boxes [[middle, size], ...], and what light there is in one:
##                                [middle, size, {"ambient": "#fff4e4", "energy": 0.9}]
##   weightless                   and boxes in there where they don't: a shaft to float up
##   sky {stars, glow [colour, colour], sun (colour), planet {at [x, y, z], size (degrees), color, rings}}
##   dust                         how much drifts past the window: 1 is usual, 0 none
##   rocks {seed, count, sizes [metres across, ...], clear [[x, y, z, radius], ...], from, to (how far from the middle),
##          box [middle, size] (in there instead)}, or a list of such fields
##                                (they keep off the hulls, the props and the guards by themselves)
##   suit [steady, hurrying]      so many times as fast as usual somebody floats here in nothing but their suit: for long ways
##   loose {count, near [[x, y, z, radius], ...]}      small ones that an arm can pick up
##   foes [{kind, at, up, yaw, patrol, tag}]            SpaceFoe; a mission puts them there
##   aboard                       true: everybody begins in an Exoframe of their own, out of the level's props ("crew": 2 on one
##                                means that it's only there for a second player)
##   hulls [{hull, pos, yaw}]     what's built out there, rows of the game's `hulls` table (HullKit)
##   ways [{id, name, at, size, mark}]  ways in: volumes that finish a "way_in" objective (§7.4). mark: where one begins, if that's
##                                elsewhere: what the player is shown from outside
##   zones [{trigger, at, size, once, checkpoint}]     trigger volumes (§10.3), for radio lines and checkpoints
## Space.here is the one that's running; null in any other level, and then Space.adrift() is false everywhere.

const PUSH := 0.35                 # m/s² back for each metre too far
const DUST := 260
const DUST_BOX := 46.0

static var here: Space

var level: GridLevel
var meta := {}
var middle := Vector3.ZERO
var radius := 500.0
var _weight: Array[AABB] = []
var _not: Array[AABB] = []
var _rooms: Array[Dictionary] = []                # {box, color, energy}: where the light is another than out there
var _air := {}                     # what it was out there: {color, energy}
var _looked := Vector3.INF
var _all := false                  # things fall everywhere: a level that only looks like space
var suit := Vector2.ONE
var hulls: Array[HullKit] = []
var halls: Halls                   # the rooms in them, and how one gets from one to another
var ways: Array[Dictionary] = []   # {id, name, box}
var rocks: Array[Dictionary] = []  # {at, r}: for those that have to find a way round them
var _dust: MultiMeshInstance3D
var _dust_mat: ShaderMaterial
var _gravity := 9.8
var _eye_was := Vector3.INF
var _blow := Vector3.ZERO
var _made := 0
var _spots: Array[Vector3] = []


static func wanted(d: LevelData) -> bool:
	return d != null and d.meta.get("space") is Dictionary


func setup(lv: GridLevel) -> void:
	level = lv
	name = "Space"
	meta = lv.data.meta.space
	middle = vec(meta.get("middle", [lv.data.width * 1.5, 0, lv.data.height * 1.5]))
	radius = float(meta.get("radius", 500.0))
	var quick: Array = meta.get("suit", [1.0, 1.0])
	suit = Vector2(float(quick[0]), float(quick[1]))
	var w: Variant = meta.get("weight", [])
	if w is Array:
		for b: Array in w:
			var box := AABB(vec(b[0]) - vec(b[1]) * 0.5, vec(b[1]))
			_weight.append(box)
			if b.size() > 2:
				_rooms.append({"box": box, "color": Color(b[2].get("ambient", "#ffffff")), "energy": float(b[2].get("energy", 0.6))})
	else:
		_all = w == true
	for b: Array in meta.get("weightless", []):
		_not.append(AABB(vec(b[0]) - vec(b[1]) * 0.5, vec(b[1])))
	here = self


## A basis whose nose points straight up or down, turned a little towards the horizon: the way its belly lies.
static func to_horizon(b: Basis, by: float) -> Basis:
	var f := -b.z
	var flat := Vector3(f.x, 0, f.z)
	if flat.length() < 0.12:
		flat = -b.y * signf(f.y)
		flat.y = 0.0
	var axis := f.cross(flat)
	return b if axis.length() < 0.001 else (Basis(axis.normalized(), by) * b).orthonormalized()


static func vec(a: Variant) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _ready() -> void:
	for h: Dictionary in meta.get("hulls", []):
		var k := HullKit.make(str(h.get("hull", "")))
		k.position = vec(h.get("pos", [0, 0, 0]))
		k.rotation.y = deg_to_rad(float(h.get("yaw", 0.0)))
		for at in _taken():
			k.clear.append(k.transform.affine_inverse() * at)
		hulls.append(k)
		add_child(k)
		for l: HullLamps in k.lamps():
			level.wires.link(l, l.on, l.any)
	_join_halls()
	for v: Dictionary in meta.get("ways", []):
		var box := AABB(vec(v.at) - vec(v.size) * 0.5, vec(v.size))
		ways.append({"id": str(v.id), "name": str(v.get("name", v.id)), "box": box, "mark": vec(v.mark) if v.has("mark") else box.get_center()})
	var fields: Variant = meta.get("rocks", {})
	for r: Dictionary in (fields if fields is Array else [fields]):
		_lay_rocks(r)
	_lay_loose()
	if not level.preview:
		_lay_zones()
		var world := get_world_3d().space
		_gravity = float(PhysicsServer3D.area_get_param(world, PhysicsServer3D.AREA_PARAM_GRAVITY))
		if not _all:
			PhysicsServer3D.area_set_param(world, PhysicsServer3D.AREA_PARAM_GRAVITY, 0.0)
			for b in _weight:
				_pulls(b)
			for b in _not:
				_pulls(b, 0.0)
	if not Game.no_screen and float(meta.get("dust", 1.0)) > 0.0:
		_make_dust()


func _join_halls() -> void:
	halls = Halls.new()
	for k in hulls:
		for h in k.halls.filter(func(x: Dictionary) -> bool: return x.row.get("hollow", false) != true and x.row.get("decks", false) != true):
			halls.add(h.row, k.transform * (h.box as AABB))
	halls.join()
	for n in level.entities.get_children():
		if n is SpaceDoor:
			halls.hang(n)


func _exit_tree() -> void:
	if here == self:
		here = null
	if level and not level.preview and get_world_3d():
		PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, _gravity)


## In there ragdolls, shells and everything else the physics engine moves do fall.
func _pulls(b: AABB, share := 1.0) -> void:
	var a := Area3D.new()
	a.name = "Weight"
	a.collision_layer = 0
	a.collision_mask = 0xFFFF
	a.monitorable = false
	a.gravity_space_override = Area3D.SPACE_OVERRIDE_REPLACE
	a.gravity = _gravity * share
	a.priority = 0 if share > 0.0 else 1
	a.gravity_direction = Vector3.DOWN
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = b.size
	cs.shape = s
	a.add_child(cs)
	a.position = b.get_center()
	add_child(a)


# ------------------------------------------------------------------ what it's like somewhere

## Does nothing fall here?
static func adrift(at: Vector3) -> bool:
	return here != null and not here.weighs(at)


## How much of their weight things have here: 1 or 0.
static func pull(at: Vector3) -> float:
	return 0.0 if adrift(at) else 1.0


## Is this a place with floors, where "one floor up" means something? Everywhere but out there.
static func on_deck(at: Vector3) -> bool:
	return here == null or here.weighs(at)


func weighs(at: Vector3) -> bool:
	for b in _not:
		if b.has_point(at):
			return false
	if _all:
		return true
	for b in _weight:
		if b.has_point(at):
			return true
	return false


## m/s² towards the middle for whoever has gone too far.
func back_in(at: Vector3) -> Vector3:
	var out := at - middle
	var over := out.length() - radius
	return Vector3.ZERO if over <= 0.0 else -out.normalized() * minf(over * PUSH, 30.0)


## How far past the edge somebody is, 0..1, for what the screen says about it.
func beyond(at: Vector3) -> float:
	return clampf((at.distance_to(middle) - radius) / 60.0, 0.0, 1.0)


## The way in that somebody is in just now, {} for none.
func way_at(at: Vector3) -> Dictionary:
	for w in ways:
		if (w.box as AABB).has_point(at):
			return w
	return {}


## Where to fly to get from here to there without hitting a rock: straight at it, or past the side of what's in the way.
func round_rocks(from: Vector3, to: Vector3, room := 3.0) -> Vector3:
	var way := to - from
	var far := way.length()
	if far < 1.0:
		return to
	way /= far
	var look := minf(far, 90.0)
	var from_mid := from + way * look * 0.5
	var best := {}
	var near := INF
	for r in rocks:
		if (r.at as Vector3).distance_squared_to(from_mid) > pow(look * 0.5 + float(r.r) + room, 2.0):
			continue
		var to_it: Vector3 = (r.at as Vector3) - from
		var t := to_it.dot(way)
		var need := float(r.r) + room
		if t < 0.0 or t > far or t > 90.0 or t >= near:
			continue
		if (to_it - way * t).length() < need:
			near = t
			best = r
	if best.is_empty():
		return to
	var c: Vector3 = best.at
	var off := from + way * near - c
	if off.length() < 0.5:
		off = way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT)
	return c + off.normalized() * (float(best.r) + room * 1.6)


# ------------------------------------------------------------------ rocks

func _lay_zones() -> void:
	for z: Dictionary in meta.get("zones", []):
		var t := TriggerZone.new()
		t.trigger_id = str(z.trigger)
		t.size = vec(z.size)
		t.once = z.get("once", true) == true
		t.checkpoint = z.get("checkpoint", false) == true
		t.position = vec(z.at) - Vector3.UP * t.size.y * 0.5
		t.set_meta("key", "zone:" + t.trigger_id)
		level.placed["zone:" + t.trigger_id] = t
		add_child(t)


## Where the sidecar puts something: no rock goes there, and nothing on a hull grows over it.
func _taken() -> Array[Vector3]:
	if _spots.is_empty():
		for f: Dictionary in meta.get("foes", []):
			_spots.append(vec(f.at))
		for q: Dictionary in level.data.meta.get("props", []):
			if q.get("pos") is Array and (q.pos as Array).size() == 3:
				_spots.append(vec(q.pos))
	return _spots


func _lay_rocks(r: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(r.get("seed", 1))
	var clear: Array = r.get("clear", [])
	var sizes: Array = r.get("sizes", [6.0, 14.0, 30.0, 58.0])
	var from := float(r.get("from", 60.0))
	var to := float(r.get("to", radius * 0.95))
	var box: Array = r.get("box", [])
	var body := StaticBody3D.new()
	body.name = "Rocks"
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	add_child(body)
	# the big ones first, they need the room: one of those, and a good many of the small
	var todo: Array[float] = []
	var n := int(r.get("count", 0))
	for i in n:
		var u := pow((i + 0.5) / n, 0.55)                         # 0 the biggest
		todo.append(float(sizes[clampi(sizes.size() - 1 - int(u * sizes.size()), 0, sizes.size() - 1)]))
	for s in todo:
		for go in 30:
			var at := middle + _dir(rng) * lerpf(from, to, pow(rng.randf(), 0.6))
			at.y = middle.y + (at.y - middle.y) * float(r.get("flat", 0.6))
			if not box.is_empty():
				at = vec(box[0]) + (Vector3(rng.randf(), rng.randf(), rng.randf()) - Vector3.ONE * 0.5) * vec(box[1])
			if not _free(at, s * 0.5, clear):
				continue
			var kind := rng.randi() % 2
			var mi := SpaceRocks.instance(s, kind)
			mi.basis = Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf() * TAU)
			mi.position = at
			add_child(mi)
			if not level.preview:
				var cs := CollisionShape3D.new()
				cs.shape = SpaceRocks.shape(s, kind)
				cs.transform = mi.transform
				body.add_child(cs)
			rocks.append({"at": at, "r": s * 0.55})
			break


func _lay_loose() -> void:
	if level.preview:
		return
	var l: Dictionary = meta.get("loose", {})
	var rng := RandomNumberGenerator.new()
	rng.seed = int(l.get("seed", 7))
	var clear: Array = l.get("clear", [])
	var near: Array = l.get("near", [[middle.x, middle.y, middle.z, radius * 0.7]])
	for i in int(l.get("count", 0)):
		var a: Array = near[i % near.size()]
		for go in 20:
			var at := vec(a) + _dir(rng) * float(a[3]) * pow(rng.randf(), 0.5)
			if _free(at, 2.0, clear if l.get("anywhere", false) != true else []):
				var d := Drifter.make("space_rock", {"size": rng.randf_range(1.2, 2.4), "kind": i % 2})
				if d == null:
					return
				d.position = at
				d.name = "Loose_%d" % i
				level.placed["rock:%d" % i] = d
				d.set_meta("key", "rock:%d" % i)
				level.entities.add_child(d)
				break


## Something new that drifts about, with a name everybody knows it by. The host's, or the only machine.
func loosen(prop: String, more: Dictionary, at: Transform3D) -> Drifter:
	_made += 1
	var key := "loose:%d" % _made
	var d := add_loose(key, prop, more, at)
	if PlayScene.hosting():
		PlayScene.here.tell(&"_loosened", [key, prop, more, at])
	return d


func add_loose(key: String, prop: String, more: Dictionary, at: Transform3D) -> Drifter:
	var d := Drifter.make(prop, more)
	d.transform = at.orthonormalized()
	d.set_meta("key", key)
	d.set_meta("made", [prop, more])
	level.placed[key] = d
	level.entities.add_child(d)
	return d


static func _dir(rng: RandomNumberGenerator) -> Vector3:
	var v := Vector3(rng.randfn(), rng.randfn(), rng.randfn())
	return v.normalized() if v.length() > 0.01 else Vector3.RIGHT


func _free(at: Vector3, r: float, clear: Array) -> bool:
	for c: Array in clear:
		if at.distance_to(vec(c)) < float(c[3]) + r:
			return false
	for h in hulls:
		if h.near(at, r + 6.0) or h.within(at):
			return false
	for p in _taken():
		if at.distance_to(p) < r * 1.15 + 5.0:
			return false
	for o in rocks:
		if at.distance_to(o.at) < float(o.r) + r * 1.15 + 5.0:
			return false
	return true


# ------------------------------------------------------------------ what it looks like

## Stars, and whatever else hangs out there, in place of the sky of the theme.
static func sky(d: LevelData) -> Material:
	var s: Dictionary = (d.meta.space as Dictionary).get("sky", {})
	var m := ShaderMaterial.new()
	m.shader = preload("res://forge/shaders/space_sky.gdshader")
	m.set_shader_parameter("stars", float(s.get("stars", 1.0)))
	var g: Array = s.get("glow", ["#3a1f6a", "#0f4a6a"])
	m.set_shader_parameter("glow_a", Color(g[0]))
	m.set_shader_parameter("glow_b", Color(g[1]))
	m.set_shader_parameter("glow", float(s.get("glow_amount", 1.0)))
	m.set_shader_parameter("sun_color", Color(s.get("sun", "#fff2d8")))
	var p: Dictionary = s.get("planet", {})
	if not p.is_empty():
		m.set_shader_parameter("planet_at", vec(p.get("at", [0, -0.3, -1])).normalized())
		m.set_shader_parameter("planet_size", deg_to_rad(float(p.get("size", 20.0))))
		m.set_shader_parameter("planet_color", Color(p.get("color", "#c98a52")))
		m.set_shader_parameter("planet_color_b", Color(p.get("color_b", "#7a4a3a")))
		m.set_shader_parameter("rings", 1.0 if p.get("rings", true) == true else 0.0)
	return m


func _make_dust() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = int(DUST * float(meta.get("dust", 1.0)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf(), rng.randf(), rng.randf()) * DUST_BOX))
	_dust_mat = ShaderMaterial.new()
	_dust_mat.shader = preload("res://forge/shaders/space_dust.gdshader")
	_dust_mat.set_shader_parameter("box", DUST_BOX)
	_dust = MultiMeshInstance3D.new()
	_dust.name = "Dust"
	_dust.multimesh = mm
	_dust.material_override = _dust_mat
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.custom_aabb = AABB(-Vector3.ONE * 100000.0, Vector3.ONE * 200000.0)
	add_child(_dust)


## Motes of dust that streak past: without them nobody could tell how fast they are.
## Behind a bulkhead there's another light than the stars'.
func _air_in(at: Vector3, delta: float) -> void:
	var en := level.env.environment if level.env else null
	if en == null or en.ambient_light_source != Environment.AMBIENT_SOURCE_COLOR:
		return
	if _air.is_empty():
		_air = {"color": en.ambient_light_color, "energy": en.ambient_light_energy}
	var to := _air
	for r in _rooms:
		if (r.box as AABB).has_point(at):
			to = r
			break
	var k := 1.0 - exp(-6.0 * delta) if at.distance_to(_looked) < 8.0 else 1.0      # somewhere else altogether: at once
	_looked = at
	en.ambient_light_color = en.ambient_light_color.lerp(to.color, k)
	en.ambient_light_energy = lerpf(en.ambient_light_energy, to.energy, k)


func _process(delta: float) -> void:
	var c := get_viewport().get_camera_3d()
	if c == null:
		return
	var at := c.global_position
	if not _rooms.is_empty():
		_air_in(at, delta)
	if _dust == null:
		return
	if _eye_was != Vector3.INF and delta > 0.0:
		var v := (at - _eye_was) / delta
		_blow = _blow.lerp(v if v.length() < 140.0 else Vector3.ZERO, 1.0 - exp(-10.0 * delta))
	_eye_was = at
	_dust.visible = not weighs(at)
	_dust_mat.set_shader_parameter("blow", _blow)
