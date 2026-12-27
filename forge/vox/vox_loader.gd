@tool
class_name VoxLoader
extends RefCounted
## Reads MagicaVoxel .vox files (first model) and builds face-culled meshes with
## baked per-vertex ambient occlusion. Emission / roughness / metal come from the
## file's MATL chunks, so materials set in MagicaVoxel carry over.
## Meshes are cached per (path, voxel size, origin, region).

const VOXEL_SHADER := preload("res://forge/shaders/voxel.gdshader")


class VoxData:
	var size := Vector3i.ZERO          # Godot frame: x right, y up, z front
	var grid := PackedByteArray()
	var colors := PackedColorArray()   # index -> color (index 0 unused)
	var emit := PackedFloat32Array()
	var rough := PackedFloat32Array()
	var metal := PackedFloat32Array()
	var count := 0

	func at(x: int, y: int, z: int) -> int:
		if x < 0 or y < 0 or z < 0 or x >= size.x or y >= size.y or z >= size.z:
			return 0
		return grid[(z * size.y + y) * size.x + x]


static var _data_cache := {}
static var _mesh_cache := {}
static var _material: ShaderMaterial
static var _faces: Array = []

const AO_CURVE := [0.52, 0.68, 0.84, 1.0]


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = VOXEL_SHADER
	return _material


static func clear_cache() -> void:
	_data_cache.clear()
	_mesh_cache.clear()


static func load_data(path: String) -> VoxData:
	if _data_cache.has(path):
		return _data_cache[path]
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("VoxLoader: cannot open %s" % path)
		return null
	var sp := StreamPeerBuffer.new()
	sp.data_array = f.get_buffer(f.get_length())
	f.close()
	if _read_id(sp) != "VOX ":
		push_error("VoxLoader: %s is not a .vox file" % path)
		return null
	sp.get_32()  # version

	var d := VoxData.new()
	d.colors.resize(256)
	d.emit.resize(256)
	d.rough.resize(256)
	d.metal.resize(256)
	for i in 256:
		d.colors[i] = Color(0.75, 0.75, 0.75)
		d.rough[i] = 0.85
	var vsize := Vector3i.ZERO
	var raw := PackedByteArray()
	var got_model := false

	# MAIN header, then a flat list of chunks
	_read_id(sp)
	sp.get_32()
	sp.get_32()
	while sp.get_position() + 12 <= sp.get_size():
		var id := _read_id(sp)
		var csize := sp.get_32()
		var chsize := sp.get_32()
		var start := sp.get_position()
		match id:
			"SIZE":
				if not got_model:
					vsize = Vector3i(sp.get_32(), sp.get_32(), sp.get_32())
			"XYZI":
				if not got_model:
					var n := sp.get_32()
					raw = sp.get_data(n * 4)[1]
					got_model = true
			"RGBA":
				for i in range(1, 256):
					var r := sp.get_u8()
					var g := sp.get_u8()
					var b := sp.get_u8()
					sp.get_u8()
					d.colors[i] = Color8(r, g, b)
			"MATL":
				var mid := sp.get_32()
				var props := _read_dict(sp)
				if mid > 0 and mid < 256:
					var t: String = props.get("_type", "_diffuse")
					if props.has("_rough"):
						d.rough[mid] = clampf(float(props["_rough"]), 0.02, 1.0)
					if t == "_metal":
						d.metal[mid] = float(props.get("_metal", "0"))
					elif t == "_emit":
						var e := float(props.get("_emit", "0"))
						var flux := float(props.get("_flux", "1"))
						d.emit[mid] = e * (flux + 1.0) * 0.5
		sp.seek(start + csize + chsize)

	# convert MagicaVoxel (z-up, front = -y) to Godot (y-up, front = +z)
	d.size = Vector3i(vsize.x, vsize.z, vsize.y)
	d.grid.resize(d.size.x * d.size.y * d.size.z)
	for i in range(0, raw.size(), 4):
		var x := raw[i]
		var y := raw[i + 2]
		var z := vsize.y - 1 - raw[i + 1]
		d.grid[(z * d.size.y + y) * d.size.x + x] = raw[i + 3]
		d.count += 1
	_data_cache[path] = d
	return d


static func _read_id(sp: StreamPeerBuffer) -> String:
	var r: Array = sp.get_data(4)
	return (r[1] as PackedByteArray).get_string_from_ascii()


static func _read_str(sp: StreamPeerBuffer) -> String:
	var n := sp.get_32()
	var r: Array = sp.get_data(n)
	return (r[1] as PackedByteArray).get_string_from_ascii()


static func _read_dict(sp: StreamPeerBuffer) -> Dictionary:
	var out := {}
	var n := sp.get_32()
	for i in n:
		var k := _read_str(sp)
		out[k] = _read_str(sp)
	return out


## Point (in voxel units) at the bottom-center of the model's bounds.
static func center_bottom(d: VoxData) -> Vector3:
	return Vector3(d.size.x * 0.5, 0.0, d.size.z * 0.5)


static func center(d: VoxData) -> Vector3:
	return Vector3(d.size) * 0.5


## Mesh for a whole model. `origin` is in voxel units and maps to the node origin.
static func get_mesh(path: String, voxel_size: float, origin: Variant = null) -> ArrayMesh:
	var d := load_data(path)
	if d == null:
		return null
	var o: Vector3 = center_bottom(d) if origin == null else origin
	var key := "%s|%f|%s" % [path, voxel_size, o]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := build_mesh(d, voxel_size, o)
	_mesh_cache[key] = m
	return m


## The same thing in blocks of `by` voxels, for when it's far away: about a tenth of the triangles.
static func get_far_mesh(path: String, voxel_size: float, origin: Variant = null, by := 3) -> ArrayMesh:
	var d := load_data(path)
	if d == null:
		return null
	var o: Vector3 = center_bottom(d) if origin == null else origin
	var key := "%s|%f|%s|far%d" % [path, voxel_size, o, by]
	if not _mesh_cache.has(key):
		_mesh_cache[key] = build_mesh(coarser(d, by), voxel_size * by, o / by)
	return _mesh_cache[key]


## A block is there if a quarter of it was, in the colour most of it had.
static func coarser(d: VoxData, by: int) -> VoxData:
	var out := VoxData.new()
	out.size = Vector3i(ceili(d.size.x / float(by)), ceili(d.size.y / float(by)), ceili(d.size.z / float(by)))
	out.colors = d.colors
	out.emit = d.emit
	out.rough = d.rough
	out.metal = d.metal
	out.grid.resize(out.size.x * out.size.y * out.size.z)
	var many := {}                         # block -> {colour: how many}
	for i in d.grid.size():
		var ci := d.grid[i]
		if ci == 0:
			continue
		var x := i % d.size.x
		var y := (i / d.size.x) % d.size.y
		var z := i / (d.size.x * d.size.y)
		var b := ((z / by) * out.size.y + y / by) * out.size.x + x / by
		if not many.has(b):
			many[b] = {}
		many[b][ci] = int(many[b].get(ci, 0)) + 1
	for b: int in many:
		var sum := 0
		var most := 0
		for ci: int in many[b]:
			sum += int(many[b][ci])
			if most == 0 or int(many[b][ci]) > int(many[b][most]):
				most = ci
		if sum * 4 >= by * by * by:
			out.grid[b] = most
			out.count += 1
	return out


## Builds a mesh. With `mask`, only voxels whose mask value == `mask_value` are used
## and everything else counts as empty (so split rig parts stay closed).
static func build_mesh(d: VoxData, voxel_size: float, origin: Vector3, mask := PackedByteArray(), mask_value := 0) -> ArrayMesh:
	_init_faces()
	var sx := d.size.x
	var sy := d.size.y
	var sz := d.size.z
	var use_mask := mask.size() > 0
	var solid := PackedByteArray()
	solid.resize(sx * sy * sz)
	var filled := PackedInt32Array()
	for i in d.grid.size():
		if d.grid[i] != 0 and (not use_mask or mask[i] == mask_value):
			solid[i] = 1
			filled.append(i)

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var idx := PackedInt32Array()
	var layer := sx * sy

	for i in filled:
		var x := i % sx
		var y := (i / sx) % sy
		var z := i / layer
		var ci := d.grid[i]
		var base: Color = d.colors[ci]
		var e: float = d.emit[ci]
		var uv := Vector2(e, d.rough[ci])
		var uv2 := Vector2(d.metal[ci], 0.0)
		for f in _faces:
			var n: Vector3i = f.n
			var nx := x + n.x
			var ny := y + n.y
			var nz := z + n.z
			if nx >= 0 and ny >= 0 and nz >= 0 and nx < sx and ny < sy and nz < sz and solid[(nz * sy + ny) * sx + nx] == 1:
				continue
			var u: Vector3i = f.u
			var v: Vector3i = f.v
			var ao := PackedInt32Array([3, 3, 3, 3])
			var corners: Array = f.corners
			var cuv: Array = f.cuv
			for k in 4:
				var cu: int = cuv[k].x
				var cv: int = cuv[k].y
				var su := u * (1 if cu == 1 else -1)
				var sv := v * (1 if cv == 1 else -1)
				var s1 := _solid(solid, sx, sy, sz, nx + su.x, ny + su.y, nz + su.z)
				var s2 := _solid(solid, sx, sy, sz, nx + sv.x, ny + sv.y, nz + sv.z)
				var c := _solid(solid, sx, sy, sz, nx + su.x + sv.x, ny + su.y + sv.y, nz + su.z + sv.z)
				ao[k] = 0 if (s1 and s2) else 3 - int(s1) - int(s2) - int(c)
			var start := verts.size()
			for k in 4:
				var p: Vector3 = (Vector3(x, y, z) + corners[k] - origin) * voxel_size
				verts.append(p)
				norms.append(Vector3(n))
				var shade: float = 1.0 if e > 0.0 else AO_CURVE[ao[k]]
				cols.append(Color(base.r * shade, base.g * shade, base.b * shade))
				uvs.append(uv)
				uv2s.append(uv2)
			if ao[0] + ao[2] > ao[1] + ao[3]:
				idx.append_array(PackedInt32Array([start, start + 1, start + 2, start, start + 2, start + 3]))
			else:
				idx.append_array(PackedInt32Array([start + 1, start + 2, start + 3, start + 1, start + 3, start]))

	var mesh := ArrayMesh.new()
	if verts.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material())
	return mesh


static func _solid(solid: PackedByteArray, sx: int, sy: int, sz: int, x: int, y: int, z: int) -> bool:
	if x < 0 or y < 0 or z < 0 or x >= sx or y >= sy or z >= sz:
		return false
	return solid[(z * sy + y) * sx + x] == 1


## Precomputes the 6 face definitions with Godot's clockwise front-face winding.
static func _init_faces() -> void:
	if not _faces.is_empty():
		return
	var axes := [Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)]
	for a in 3:
		for s in [1, -1]:
			var n: Vector3i = axes[a] * s
			var u: Vector3i = axes[(a + 1) % 3]
			var v: Vector3i = axes[(a + 2) % 3]
			var plane := 1.0 if s == 1 else 0.0
			var cuv := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]
			var corners := []
			for c: Vector2i in cuv:
				var p: Vector3 = Vector3(n.abs()) * plane + Vector3(u) * c.x + Vector3(v) * c.y
				corners.append(p)
			# Godot treats clockwise (seen from outside) as front: geometric normal must point inward.
			var c0: Vector3 = corners[0]
			var c1: Vector3 = corners[1]
			var c2: Vector3 = corners[2]
			var gn := (c1 - c0).cross(c2 - c0)
			if gn.dot(Vector3(n)) > 0.0:
				corners.reverse()
				cuv.reverse()
			_faces.append({"n": n, "u": u, "v": v, "corners": corners, "cuv": cuv})
