class_name SpaceRocks
extends RefCounted
## Asteroids (BERT-FORGE §10.19), made of blocks like everything else, and out of noise: two shapes of every size a level asks
## for. The bigger one is, the bigger its blocks. What's far away is drawn with coarser ones.

const FAR := 150.0                 # metres from its side from which it's drawn with blocks twice the size
const FARTHER := 520.0             # and four times

static var _meshes := {}           # [size, kind, coarser] -> ArrayMesh
static var _shapes := {}
static var _mats := {}


static func instance(size: float, kind: int, far := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(size, kind)
	mi.material_override = material(size)
	if far and size > 4.0:
		mi.visibility_range_end = FAR + size
		mi.visibility_range_end_margin = 4.0
		for k: Array in [[2, FAR + size, FARTHER + size], [4, FARTHER + size, 0.0]]:
			var o := MeshInstance3D.new()
			o.name = "Far%d" % k[0]
			o.mesh = mesh(size, kind, k[0])
			o.material_override = mi.material_override
			o.visibility_range_begin = k[1]
			o.visibility_range_begin_margin = 4.0
			if float(k[2]) > 0.0:
				o.visibility_range_end = k[2]
				o.visibility_range_end_margin = 4.0
			mi.add_child(o)
	return mi


## How big its blocks are, in metres.
static func block(size: float) -> float:
	return snappedf(size / (11.0 + sqrt(size) * 2.3), 0.01)


static func material(size: float) -> ShaderMaterial:
	var b := block(size)
	if not _mats.has(b):
		var m := ShaderMaterial.new()
		m.shader = preload("res://forge/shaders/space_rock.gdshader")
		m.set_shader_parameter("block", b)
		_mats[b] = m
	return _mats[b]


static func shape(size: float, kind: int) -> ConcavePolygonShape3D:
	var k := [size, kind]
	if not _shapes.has(k):
		var s := ConcavePolygonShape3D.new()
		s.set_faces(mesh(size, kind).get_faces())
		_shapes[k] = s
	return _shapes[k]


static func mesh(size: float, kind: int, coarser := 1) -> ArrayMesh:
	var k := [size, kind, coarser]
	if not _meshes.has(k):
		_meshes[k] = _build(size, kind, block(size) * coarser)
	return _meshes[k]


static func _build(size: float, kind: int, b: float) -> ArrayMesh:
	var n := int(ceil(size * 1.15 / b)) + 2
	var solid := PackedByteArray()
	solid.resize(n * n * n)
	var bumps := FastNoiseLite.new()
	bumps.seed = 31 * kind + int(size * 7.0)
	bumps.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	bumps.frequency = 1.0
	bumps.fractal_octaves = 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + kind * 77 + int(size)
	var long := Vector3(rng.randf_range(0.85, 1.05), rng.randf_range(0.68, 0.9), rng.randf_range(0.75, 1.0))
	var pits: Array = []
	for i in 5:
		pits.append([Space._dir(rng), rng.randf_range(0.16, 0.36)])
	var half := n * 0.5
	for z in n:
		for y in n:
			for x in n:
				var p := Vector3(x + 0.5 - half, y + 0.5 - half, z + 0.5 - half) * b / (size * 0.5)
				var q := p / long
				var d := q.length()
				if d > 1.2:
					continue
				if d > 0.5:
					var u := q / d
					d -= bumps.get_noise_3dv(u * 1.15) * 0.34 + bumps.get_noise_3dv(u * 3.4 + Vector3.ONE * 5.0) * 0.1
					for h: Array in pits:
						var off: float = u.distance_to(h[0]) / float(h[1])
						if off < 1.0:
							d += (1.0 - off * off) * float(h[1]) * 0.55
				if d < 0.9:
					solid[x + n * (y + n * z)] = 1
	var at := PackedVector3Array()
	var out := PackedVector3Array()
	var col := PackedColorArray()
	var step := [1, n, n * n]
	for z in range(1, n - 1):
		for y in range(1, n - 1):
			for x in range(1, n - 1):
				var i := x + n * (y + n * z)
				if solid[i] == 0:
					continue
				var c := Vector3(x + 0.5 - half, y + 0.5 - half, z + 0.5 - half)
				for a in 3:
					for s: int in [-1, 1]:
						var j := i + int(step[a]) * s
						if solid[j] == 1:
							continue
						var nrm := Vector3.ZERO
						nrm[a] = s
						var u := Vector3.ZERO
						u[(a + 1) % 3] = 1.0
						var v := Vector3.ZERO
						v[(a + 2) % 3] = 1.0
						var su := int(step[(a + 1) % 3])
						var sv := int(step[(a + 2) % 3])
						var corner := PackedVector3Array()
						var lit := PackedColorArray()
						for w: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
							corner.append((c + nrm * 0.5 + u * (w.x * 0.5) + v * (w.y * 0.5)) * b)
							var ao := 3 - solid[j + su * w.x] - solid[j + sv * w.y] - solid[j + su * w.x + sv * w.y]
							var g := 0.55 + 0.15 * ao
							lit.append(Color(g, g, g))
						for t: int in ([0, 2, 1, 0, 3, 2] if s > 0 else [0, 1, 2, 0, 2, 3]):
							at.append(corner[t])
							out.append(nrm)
							col.append(lit[t])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = at
	arr[Mesh.ARRAY_NORMAL] = out
	arr[Mesh.ARRAY_COLOR] = col
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func clear_cache() -> void:
	_meshes.clear()
	_shapes.clear()
	_mats.clear()
