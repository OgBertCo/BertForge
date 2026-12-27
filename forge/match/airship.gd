class_name Airship
extends Node3D
## Brings everybody to a battle royale and flies straight across the level while they pick their moment to jump
## (BERT-FORGE §16.5). Its way follows from the level and one number, and where it is from the time alone.

const EARLY := 25.0                # metres outside the level where it starts

var from := Vector3.ZERO
var way := Vector3.FORWARD
var velocity := Vector3.ZERO
var closed := true                 # nobody can jump: there's no ground under it yet
var over := 0.0                    # seconds: by then everybody has to be out
var seats := 16
var _bounds := Rect2()
var _props: Array[Node3D] = []


## `many`: how many it has to carry. More than sixteen need a bigger one.
static func cross(level: GridLevel, height: float, secs: float, seed_: int, many := 16) -> Airship:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ + 77
	var a := Airship.new()
	a.name = "Airship"
	a.seats = maxi(many, 16)
	var size := Vector2(level.data.width, level.data.height) * LevelData.CELL
	a._bounds = Rect2(Vector2.ZERO, size)
	var dir := Vector2.from_angle(rng.randf() * TAU)
	var mid := size * 0.5 + Vector2(rng.randf_range(-0.2, 0.2) * size.x, rng.randf_range(-0.2, 0.2) * size.y)
	var ins := _edge(mid, -dir, size)
	var out := _edge(mid, dir, size)
	var start := ins - dir * EARLY
	a.from = Vector3(start.x, height, start.y)
	a.way = Vector3(dir.x, 0, dir.y)
	var speed := (out - ins).length() / maxf(secs, 1.0)
	a.velocity = a.way * speed
	a.over = (EARLY + (out - ins).length() - 8.0) / speed
	a.basis = Basis.looking_at(a.way, Vector3.UP)
	a._build()
	a.set_time(0.0)
	return a


## Where a line from `p` leaves the rectangle.
static func _edge(p: Vector2, dir: Vector2, size: Vector2) -> Vector2:
	var k := INF
	if absf(dir.x) > 0.0001:
		k = minf(k, ((size.x if dir.x > 0.0 else 0.0) - p.x) / dir.x)
	if absf(dir.y) > 0.0001:
		k = minf(k, ((size.y if dir.y > 0.0 else 0.0) - p.y) / dir.y)
	return p + dir * k


func at(t: float) -> Vector3:
	return from + velocity * t


func set_time(t: float) -> void:
	position = at(t)
	closed = not _bounds.grow(-6.0).has_point(Vector2(position.x, position.z))
	visible = t < over + 14.0
	for p in _props:
		p.rotation.z = t * 16.0


## Seconds from the start until it's nearest to somewhere, and how near that is.
func nearest(p: Vector3) -> Vector2:
	var d := p - from
	d.y = 0.0
	var along := d.dot(way)
	return Vector2(clampf(along / velocity.length(), 0.0, over), (d - way * along).length())


## Where somebody hangs: in two rows under the keel, the first ones in front. From the seventeenth seat on there are four.
func place(i: int) -> Vector3:
	if seats <= 16:
		return Vector3(-0.8 if i % 2 == 0 else 0.8, -1.4, -5.4 + float(i / 2) * 1.35)
	var rows := ceili(seats / 4.0)
	return Vector3([-0.8, 0.8, -2.4, 2.4][i % 4], -1.4 * _size(), (float(i / 4 % rows) - (rows - 1) * 0.5) * 1.35)


## How much bigger than the one for sixteen.
func _size() -> float:
	return maxf(ceili(seats / 4.0) * 1.35 / 10.8, 1.0) if seats > 16 else 1.0


func _build() -> void:
	var k := _size()
	var ship := Node3D.new()
	ship.scale = Vector3.ONE * k
	add_child(ship)
	var hull := Elevator._metal(Color("#c8493c"))
	var pale := Elevator._metal(Color("#efe3c8"))
	var dark := Elevator._metal(Color("#3a3f4c"))
	for r: Array in [[Vector3(4.4, 4.0, 12.0), Vector3(0, 5.2, 0), hull], [Vector3(4.52, 1.1, 12.1), Vector3(0, 5.2, 0), pale]]:
		var mi := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 28
		s.rings = 14
		mi.mesh = s
		mi.scale = r[0]
		mi.position = r[1]
		mi.material_override = r[2]
		ship.add_child(mi)
	Elevator._box(ship, Vector3(2.4, 1.5, 9.0), Vector3(0, 0.2, 0.2), dark)
	for i in 5:
		for x: float in [-1.22, 1.22]:
			Elevator._box(ship, Vector3(0.06, 0.6, 1.0), Vector3(x, 0.35, -3.2 + i * 1.6), Elevator._lamp(Color("#ffe2a0"), 1.6))
	for x: float in ([-0.8, 0.8] if seats <= 16 else [-0.8, 0.8, -2.4, 2.4]):
		Elevator._box(self, Vector3(0.1, 0.1, 11.4 * k), Vector3(x, -1.4 * k + 0.1, 0), dark)
		var up := 0.8 if absf(x) < 1.0 else 1.8                # the outer rails hang from the arms of the engines
		for z: float in [-4.4, 0.0, 4.4]:
			Elevator._box(self, Vector3(0.08, up * k, 0.08), Vector3(x, (-1.3 + up * 0.5) * k, z * k), dark)
			if absf(x) > 1.0:
				Elevator._box(self, Vector3(2.4, 0.1, 0.12) * Vector3(1.0, k, k), Vector3(signf(x) * 1.25, 0.5 * k, z * k), dark)
	for i in seats:                        # something to hold on to
		var hold := place(i) + Vector3.DOWN * (SkyDive.HANG - 2.02)
		Elevator._box(self, Vector3(0.05, place(i).y - hold.y + 0.06, 0.05), Vector3(hold.x, (place(i).y + hold.y + 0.06) * 0.5, hold.z), pale)
		Elevator._box(self, Vector3(0.62, 0.07, 0.07), hold, pale)
	for side: Array in [[Vector3(0.25, 4.2, 3.0), Vector3(0, 7.9, 9.6)], [Vector3(0.25, 3.4, 3.0), Vector3(0, 2.6, 9.6)], [Vector3(4.6, 0.25, 3.0), Vector3(3.4, 5.2, 9.6)], [Vector3(4.6, 0.25, 3.0), Vector3(-3.4, 5.2, 9.6)]]:
		Elevator._box(ship, side[0], side[1], pale)
	for x: float in [-2.6, 2.6]:
		Elevator._box(ship, Vector3(0.9, 0.9, 2.0), Vector3(x, 0.6, 2.4), dark)
		Elevator._box(ship, Vector3(1.4, 0.15, 0.3), Vector3(x * 0.72, 0.6, 2.4), dark)
		var prop := Node3D.new()
		prop.position = Vector3(x, 0.6, 3.5)
		ship.add_child(prop)
		Elevator._box(prop, Vector3(2.4, 0.2, 0.08), Vector3.ZERO, pale)
		_props.append(prop)
