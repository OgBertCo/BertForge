class_name VoxWriter
extends RefCounted
## Paints a voxel grid in Godot's frame (x = right, y = up, z = front) and saves it
## as a MagicaVoxel .vox file. MagicaVoxel shows the model's front toward its -Y axis.

var size: Vector3i
var grid: PackedByteArray
var palette: Array[Color] = []      # palette[i] is MagicaVoxel color index i + 1
var mats: Dictionary = {}           # color index -> {emit, rough, metal}
var _lookup: Dictionary = {}


func _init(sx: int, sy: int, sz: int) -> void:
	size = Vector3i(sx, sy, sz)
	grid = PackedByteArray()
	grid.resize(sx * sy * sz)


## Returns a palette index for a color + material, creating it if needed.
func col(c: Variant, emit := 0.0, rough := 0.85, metal := 0.0) -> int:
	var color: Color = Color(c) if c is String else c
	var key := "%s|%.2f|%.2f|%.2f" % [color.to_html(false), emit, rough, metal]
	if _lookup.has(key):
		return _lookup[key]
	if palette.size() >= 255:
		push_warning("Palette full, reusing nearest color for %s" % key)
		return _nearest(color)
	palette.append(color)
	var idx := palette.size()
	_lookup[key] = idx
	mats[idx] = {"emit": emit, "rough": rough, "metal": metal}
	return idx


## Shade variant of an existing palette entry (keeps its material).
func shade(idx: int, f: float) -> int:
	var c: Color = palette[idx - 1]
	var m: Dictionary = mats[idx]
	var nc := Color(clampf(c.r * f, 0, 1), clampf(c.g * f, 0, 1), clampf(c.b * f, 0, 1))
	return col(nc, m.emit, m.rough, m.metal)


func _nearest(c: Color) -> int:
	var best := 1
	var best_d := INF
	for i in palette.size():
		var p := palette[i]
		var d := Vector3(p.r - c.r, p.g - c.g, p.b - c.b).length_squared()
		if d < best_d:
			best_d = d
			best = i + 1
	return best


func inside(x: int, y: int, z: int) -> bool:
	return x >= 0 and y >= 0 and z >= 0 and x < size.x and y < size.y and z < size.z


func put(x: int, y: int, z: int, c: int) -> void:
	if inside(x, y, z):
		grid[(z * size.y + y) * size.x + x] = c


func at(x: int, y: int, z: int) -> int:
	if not inside(x, y, z):
		return 0
	return grid[(z * size.y + y) * size.x + x]


func erase(x: int, y: int, z: int) -> void:
	put(x, y, z, 0)


## Recolor only if a voxel already exists there.
func paint(x: int, y: int, z: int, c: int) -> void:
	if at(x, y, z) != 0:
		put(x, y, z, c)


## Inclusive box fill (corner order doesn't matter).
func box(x0: int, y0: int, z0: int, x1: int, y1: int, z1: int, c: int) -> void:
	for z in range(mini(z0, z1), maxi(z0, z1) + 1):
		for y in range(mini(y0, y1), maxi(y0, y1) + 1):
			for x in range(mini(x0, x1), maxi(x0, x1) + 1):
				put(x, y, z, c)


func paint_box(x0: int, y0: int, z0: int, x1: int, y1: int, z1: int, c: int) -> void:
	for z in range(mini(z0, z1), maxi(z0, z1) + 1):
		for y in range(mini(y0, y1), maxi(y0, y1) + 1):
			for x in range(mini(x0, x1), maxi(x0, x1) + 1):
				paint(x, y, z, c)


func erase_box(x0: int, y0: int, z0: int, x1: int, y1: int, z1: int) -> void:
	box(x0, y0, z0, x1, y1, z1, 0)


## Box with its 12 edges shaved off for a softer silhouette.
func rbox(x0: int, y0: int, z0: int, x1: int, y1: int, z1: int, c: int) -> void:
	box(x0, y0, z0, x1, y1, z1, c)
	for y in range(y0, y1 + 1):
		erase(x0, y, z0); erase(x1, y, z0); erase(x0, y, z1); erase(x1, y, z1)
	for x in range(x0, x1 + 1):
		erase(x, y0, z0); erase(x, y1, z0); erase(x, y0, z1); erase(x, y1, z1)
	for z in range(z0, z1 + 1):
		erase(x0, y0, z); erase(x1, y0, z); erase(x0, y1, z); erase(x1, y1, z)


func ellipsoid(center: Vector3, radii: Vector3, c: int, shell := 0.0) -> void:
	for z in range(int(center.z - radii.z) - 1, int(center.z + radii.z) + 2):
		for y in range(int(center.y - radii.y) - 1, int(center.y + radii.y) + 2):
			for x in range(int(center.x - radii.x) - 1, int(center.x + radii.x) + 2):
				var d := Vector3((x + 0.5 - center.x) / radii.x, (y + 0.5 - center.y) / radii.y, (z + 0.5 - center.z) / radii.z).length()
				if d <= 1.0 and (shell <= 0.0 or d >= 1.0 - shell):
					put(x, y, z, c)


## Vertical cylinder (axis = y).
func cyl_y(cx: float, cz: float, r: float, y0: int, y1: int, c: int) -> void:
	for y in range(y0, y1 + 1):
		for z in range(int(cz - r) - 1, int(cz + r) + 2):
			for x in range(int(cx - r) - 1, int(cx + r) + 2):
				if Vector2(x + 0.5 - cx, z + 0.5 - cz).length() <= r:
					put(x, y, z, c)


## Cylinder along x (wheels).
func cyl_x(cy: float, cz: float, r: float, x0: int, x1: int, c: int) -> void:
	for x in range(x0, x1 + 1):
		for z in range(int(cz - r) - 1, int(cz + r) + 2):
			for y in range(int(cy - r) - 1, int(cy + r) + 2):
				if Vector2(y + 0.5 - cy, z + 0.5 - cz).length() <= r:
					put(x, y, z, c)


## Cylinder along z (barrels of guns).
func cyl_z(cx: float, cy: float, r: float, z0: int, z1: int, c: int) -> void:
	for z in range(z0, z1 + 1):
		for y in range(int(cy - r) - 1, int(cy + r) + 2):
			for x in range(int(cx - r) - 1, int(cx + r) + 2):
				if Vector2(x + 0.5 - cx, y + 0.5 - cy).length() <= r:
					put(x, y, z, c)


## Copies the left half (x < size.x/2) onto the right half, mirrored.
func mirror_x_from_low() -> void:
	for z in size.z:
		for y in size.y:
			for x in range(size.x / 2):
				put(size.x - 1 - x, y, z, at(x, y, z))


static func hash3(x: int, y: int, z: int) -> float:
	var h := (x * 374761393 + y * 668265263 + z * 2147483647) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 10000) / 10000.0


func save(path: String) -> void:
	var main_children := PackedByteArray()
	# SIZE: MagicaVoxel is Z-up; its depth axis is our -z.
	var s := StreamPeerBuffer.new()
	s.put_32(size.x); s.put_32(size.z); s.put_32(size.y)
	main_children.append_array(_chunk("SIZE", s.data_array))

	var xyzi := StreamPeerBuffer.new()
	var count := 0
	var body := StreamPeerBuffer.new()
	for z in size.z:
		for y in size.y:
			for x in size.x:
				var c := grid[(z * size.y + y) * size.x + x]
				if c != 0:
					body.put_u8(x)
					body.put_u8(size.z - 1 - z)
					body.put_u8(y)
					body.put_u8(c)
					count += 1
	xyzi.put_32(count)
	xyzi.put_data(body.data_array)
	main_children.append_array(_chunk("XYZI", xyzi.data_array))

	var rgba := StreamPeerBuffer.new()
	for i in 256:
		if i < palette.size():
			var c := palette[i]
			rgba.put_u8(c.r8); rgba.put_u8(c.g8); rgba.put_u8(c.b8); rgba.put_u8(255)
		else:
			rgba.put_u8(0); rgba.put_u8(0); rgba.put_u8(0); rgba.put_u8(255)
	main_children.append_array(_chunk("RGBA", rgba.data_array))

	for idx in mats:
		var m: Dictionary = mats[idx]
		var d := {}
		if m.emit > 0.0:
			d = {"_type": "_emit", "_emit": "%.3f" % minf(m.emit, 1.0), "_flux": "%d" % maxi(1, int(round(m.emit * 2.0)) - 1), "_rough": "%.2f" % m.rough}
		elif m.metal > 0.0:
			d = {"_type": "_metal", "_metal": "%.2f" % m.metal, "_rough": "%.2f" % m.rough}
		else:
			d = {"_type": "_diffuse", "_rough": "%.2f" % m.rough}
		var mb := StreamPeerBuffer.new()
		mb.put_32(idx)
		mb.put_32(d.size())
		for k in d:
			_put_str(mb, k)
			_put_str(mb, d[k])
		main_children.append_array(_chunk("MATL", mb.data_array))

	var out := StreamPeerBuffer.new()
	out.put_data("VOX ".to_ascii_buffer())
	out.put_32(150)
	out.put_data(_chunk("MAIN", PackedByteArray(), main_children))
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Cannot write %s" % path)
		return
	f.store_buffer(out.data_array)
	f.close()
	print("  wrote %s  (%d voxels, %d colors)" % [path, count, palette.size()])


static func _put_str(sp: StreamPeerBuffer, s: String) -> void:
	var b := s.to_ascii_buffer()
	sp.put_32(b.size())
	sp.put_data(b)


static func _chunk(id: String, content: PackedByteArray, children := PackedByteArray()) -> PackedByteArray:
	var sp := StreamPeerBuffer.new()
	sp.put_data(id.to_ascii_buffer())
	sp.put_32(content.size())
	sp.put_32(children.size())
	sp.put_data(content)
	sp.put_data(children)
	return sp.data_array


## Like ellipsoid, but only fills empty voxels (hair over a head keeps the face underneath).
func blob(center: Vector3, radii: Vector3, c: int) -> void:
	for z in range(int(center.z - radii.z) - 1, int(center.z + radii.z) + 2):
		for y in range(int(center.y - radii.y) - 1, int(center.y + radii.y) + 2):
			for x in range(int(center.x - radii.x) - 1, int(center.x + radii.x) + 2):
				if at(x, y, z) != 0:
					continue
				var d := Vector3((x + 0.5 - center.x) / radii.x, (y + 0.5 - center.y) / radii.y, (z + 0.5 - center.z) / radii.z).length()
				if d <= 1.0:
					put(x, y, z, c)


## Tidies a painted model: drops voxels touching nothing (specks) and fills pinholes (an empty
## voxel boxed in on 5 or 6 sides takes a neighbour's colour).
func cleanup() -> void:
	var dirs := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
	for pass_i in 2:
		var drop: Array[Vector3i] = []
		var fill: Array = []
		for z in size.z:
			for y in size.y:
				for x in size.x:
					var n := 0
					var nc := 0
					for d: Vector3i in dirs:
						var v := at(x + d.x, y + d.y, z + d.z)
						if v != 0:
							n += 1
							nc = v
					if at(x, y, z) != 0:
						if n == 0:
							drop.append(Vector3i(x, y, z))
					elif n >= 5:
						fill.append([Vector3i(x, y, z), nc])
		for p in drop:
			erase(p.x, p.y, p.z)
		for f in fill:
			var p: Vector3i = f[0]
			put(p.x, p.y, p.z, int(f[1]))
