class_name ClosingRing
extends Node3D
## A ring that closes in on one spot, stage by stage (BERT-FORGE §16.5): it waits, draws in to the next, smaller circle,
## and waits again. Every circle lies inside the one before, and the last spot is somewhere people can stand and get to.
## All of it follows from the level, the rules and one number, so machines that share the number see the same ring, and
## where it is depends on nothing but the time.

const WALL := 150.0                # metres high
static var COLOR: Color:
	get: return Palette.of("ring")

var stages: Array[Dictionary] = []        # {from, shut, done (seconds), a, ra, b, rb (circles before and after), hurt}
var now := {}                             # what at() last said
var _wall: MeshInstance3D


## `rows`: {wait, close (seconds), size (share of half the level's longer side), hurt (health a second outside)}.
func plan(level: GridLevel, rows: Array, seed_: int, start := 0.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var size := Vector2(level.data.width, level.data.height) * LevelData.CELL
	var half := maxf(size.x, size.y) * 0.5
	var r := [size.length() * 0.5]
	for row: Dictionary in rows:
		r.append(half * float(row.get("size", 0.0)))
	# from the last spot outwards, so that there's always a way in
	var mid: Array[Vector2] = []
	mid.resize(r.size())
	mid[-1] = _spot(level, rng)
	for i in range(r.size() - 2, 0, -1):
		var slack: float = maxf(float(r[i]) - float(r[i + 1]), 0.0)
		var next_mid := mid[i + 1] + Vector2.from_angle(rng.randf() * TAU) * slack * sqrt(rng.randf()) * 0.9
		var rim := minf(float(r[i]) * 0.7, minf(size.x, size.y) * 0.5)
		next_mid = next_mid.clamp(Vector2.ONE * rim, size - Vector2.ONE * rim)       # as little of it as may be outside the level
		mid[i] = mid[i + 1] + (next_mid - mid[i + 1]).limit_length(slack)
	mid[0] = size * 0.5
	stages.clear()
	var t := start
	for i in rows.size():
		var shut := t + float(rows[i].get("wait", 30.0))
		var done := shut + maxf(float(rows[i].get("close", 30.0)), 0.1)
		stages.append({"from": t, "shut": shut, "done": done, "a": mid[i], "ra": r[i], "b": mid[i + 1], "rb": r[i + 1], "hurt": float(rows[i].get("hurt", 5.0))})
		t = done
	set_time(0.0)


## Somewhere in the open, not at the very edge, that can be walked to.
static func _spot(level: GridLevel, rng: RandomNumberGenerator) -> Vector2:
	var d := level.data
	var home := Vector3.INF
	for c: String in ["O", "S"]:
		for m: Dictionary in level.spawn_points(c):
			home = m.pos if home == Vector3.INF else home
	var best := Vector2(d.width, d.height) * LevelData.CELL * 0.5
	for i in 200:
		var c := Vector2i(int(lerpf(d.width * 0.16, d.width * 0.84, rng.randf())), int(lerpf(d.height * 0.16, d.height * 0.84, rng.randf())))
		var f := d.street()
		if not level.walkable(c.x, c.y, f) or (i < 150 and d.ch(c.x, c.y, f) != ","):
			continue
		var pos := LevelData.cell_center(c.x, c.y, f)
		if home == Vector3.INF or level.reachable(pos, home):
			return Vector2(pos.x, pos.z)
	return best


# ------------------------------------------------------------------ where it is

## {at, r: the ring now; next_at, next_r: the circle it goes to; closing; left: seconds until that changes; done: until it
## stands still again; hurt; stage: from 0; last}
func at(t: float) -> Dictionary:
	if stages.is_empty():
		return {"at": Vector2.ZERO, "r": INF, "next_at": Vector2.ZERO, "next_r": INF, "closing": false, "left": INF, "done": INF, "hurt": 0.0, "stage": 0, "last": false}
	for i in stages.size():
		var s := stages[i]
		if t >= float(s.done):
			continue
		var k := clampf((t - float(s.shut)) / (float(s.done) - float(s.shut)), 0.0, 1.0)
		return {"at": (s.a as Vector2).lerp(s.b, k), "r": lerpf(s.ra, s.rb, k), "next_at": s.b, "next_r": s.rb, "closing": t >= float(s.shut),
			"left": float(s.done if t >= float(s.shut) else s.shut) - t, "done": float(s.done) - t, "hurt": s.hurt, "stage": i, "last": i == stages.size() - 1}
	var z := stages[-1]
	return {"at": z.b, "r": z.rb, "next_at": z.b, "next_r": z.rb, "closing": false, "left": INF, "done": 0.0, "hurt": z.hurt, "stage": stages.size(), "last": true}


## How far outside a circle somebody is, 0 or less: inside.
static func beyond(pos: Vector3, mid: Vector2, r: float) -> float:
	return Vector2(pos.x, pos.z).distance_to(mid) - r


func outside(pos: Vector3) -> bool:
	return not now.is_empty() and beyond(pos, now.at, now.r) > 0.0


func set_time(t: float) -> void:
	now = at(t)
	if stages.is_empty():
		return
	if _wall == null:
		_wall = _make_wall()
		add_child(_wall)
	_wall.visible = t >= float(stages[0].shut) - 12.0 and float(now.r) > 0.05
	_wall.position = Vector3((now.at as Vector2).x, WALL * 0.5 - 12.0, (now.at as Vector2).y)
	_wall.scale = Vector3(maxf(now.r, 0.05), 1.0, maxf(now.r, 0.05))


static func _make_wall() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Wall"
	var c := CylinderMesh.new()
	c.top_radius = 1.0
	c.bottom_radius = 1.0
	c.height = WALL
	c.radial_segments = 128
	c.rings = 1
	c.cap_top = false
	c.cap_bottom = false
	mi.mesh = c
	var m := ShaderMaterial.new()
	m.shader = preload("res://forge/shaders/ring.gdshader")
	m.set_shader_parameter("color", COLOR)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 400.0
	return mi
