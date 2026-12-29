class_name AmericanoSculpt
extends RefCounted
## The sculpting kit behind Chibi no Americano models (BERT-FORGE §9.7): lofts, tubes, blobs and
## panels gathered into one smooth mesh plus a second, slightly bigger one that draws the ink.
## Every shape is a closed solid. Colours come in pairs, the lit tone and the shade tone, and the
## shader picks one or the other, with nothing in between.
##
## Set the pen first (paint, ink, bind, sway), then add shapes:
##   s.paint("#d8574a", "#93303f")
##   s.loft([[0.0, 0.10, 0.08], [0.4, 0.12, 0.09]], {"cap0": "flat", "cap1": "round"})
## Units are metres; models stand on y = 0 and face +z.

const TAU_F := TAU
const FAR_UV := 9.0                # face coordinates for everything that isn't the face

var lit := Color.WHITE             # the pen: the two tones, how much it glows, how thick its ink is
var shade := Color.GRAY
var glow := 0.0
var ink := 1.0
var lies := 0.0                    # metres its ink may come forward: for shapes that rest on a surface
var ink_color := Color("#2b1d1f")
var xform := Transform3D.IDENTITY  # applied to every shape as it's added
var weigh := Callable()            # (Vector3) -> [bone, weight, bone, weight...]; none = bone 0
var swing := Callable()            # (Vector3) -> Vector2(hair sway, cloth sway) in metres per metre
var detail := 0.85                # how finely round things are cut
var face_at := Vector3.INF         # centre of the head while its skin is being added, else INF

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _s := PackedByteArray()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _b := PackedInt32Array()
var _w := PackedFloat32Array()
var _i := PackedInt32Array()
# the ink hull: the same solids with every corner welded, so the outline never splits
var _hv := PackedVector3Array()
var _hn := PackedVector3Array()
var _hc := PackedColorArray()
var _huv := PackedVector2Array()
var _huv2 := PackedVector2Array()
var _hb := PackedInt32Array()
var _hw := PackedFloat32Array()
var _hi := PackedInt32Array()


# ================================================================== pen

func paint(l: Color, s: Color, g := 0.0) -> void:
	lit = l
	shade = s
	glow = g


## A shade tone for a lit one when nobody picked it by hand: darker, richer, and turned a little
## towards violet for cool colours, towards red for warm ones.
static func auto_shade(c: Color) -> Color:
	var h := c.h
	var warm := h < 0.18 or h > 0.9
	var target := 0.98 if warm else 0.70
	var d := wrapf(target - h, -0.5, 0.5)
	h = fposmod(h + clampf(d, -0.045, 0.045), 1.0)
	return Color.from_hsv(h, clampf(c.s * 1.12 + 0.06, 0.0, 0.9), c.v * 0.66)


# ================================================================== shapes

## A tube of rings stacked along y: [y, rx, rz, cx, cz, squareness] (the last three optional;
## squareness 2 = ellipse, 4 = rounded box). The rings are the drawing; the kit fills in between.
## opts: sides (22), sub (rows per gap, 4), cap0 / cap1 ("round", "flat", "none"; default round),
## pleats {n, depth, from} (folds that deepen towards the bottom ring), hem (inset of a flat cap).
func loft(rings: Array, opts := {}) -> void:
	var sides := maxi(roundi(float(opts.get("sides", 22)) * detail), 6)
	var rows := []
	var pts := fill_rings(rings, int(opts.get("sub", 4)))
	var pl: Dictionary = opts.get("pleats", {})
	var y0: float = pts[0][0]
	var y1: float = pts[-1][0]
	for r: Array in pts:
		var row := PackedVector3Array()
		row.resize(sides)
		var t := inverse_lerp(y1, y0, r[0]) if y1 != y0 else 0.0
		for k in sides:
			var a := TAU * k / sides
			var p := ring_point(r, a)
			if not pl.is_empty():
				var amt := float(pl.get("depth", 0.02)) * smoothstep(float(pl.get("from", 0.0)), 1.0, t)
				p += Vector3(cos(a), 0, sin(a)) * cos(a * float(pl.get("n", 8))) * amt
			row[k] = p
		rows.append(row)
	_caps(rows, opts)
	_solid(rows, true, opts)


## Rings with Catmull-Rom rows added between them.
static func fill_rings(rings: Array, sub: int) -> Array:
	var full := rings.map(func(r: Array) -> Array:
		return [float(r[0]), float(r[1]), float(r[2]), float(r[3]) if r.size() > 3 else 0.0, float(r[4]) if r.size() > 4 else 0.0, float(r[5]) if r.size() > 5 else 2.0])
	if full.size() < 3 and sub > 1:
		sub = 2
	var out := []
	for i in full.size() - 1:
		var a: Array = full[maxi(i - 1, 0)]
		var b: Array = full[i]
		var c: Array = full[i + 1]
		var d: Array = full[mini(i + 2, full.size() - 1)]
		for k in sub:
			var t := float(k) / sub
			var r := []
			for j in 6:
				# heights run straight so rows never fold over each other
				r.append(lerpf(b[j], c[j], t) if j == 0 else maxf(cubic_interpolate(b[j], c[j], a[j], d[j], t), 0.0) if j < 3 or j == 5 else cubic_interpolate(b[j], c[j], a[j], d[j], t))
			out.append(r)
	out.append(full[-1])
	return out


static func ring_point(r: Array, a: float) -> Vector3:
	var e := 2.0 / maxf(r[5], 0.5)
	var c := cos(a)
	var s := sin(a)
	return Vector3(r[3] + signf(c) * pow(absf(c), e) * r[1], r[0], r[4] + signf(s) * pow(absf(s), e) * r[2])


## A tube along any path. radii: one number, or per point a number or [across, along-up].
## `up` steers which way the second radius points. opts as loft.
func tube(path: Array, radii: Variant, opts := {}) -> void:
	var sides := maxi(roundi(float(opts.get("sides", 12)) * detail), 6)
	var sub := int(opts.get("sub", 4))
	var pts: Array[Vector3] = []
	var rad: Array[Vector2] = []
	var get_r := func(i: int) -> Vector2:
		var r: Variant = radii[i] if radii is Array else radii
		return Vector2(r[0], r[1]) if r is Array else Vector2(r, r)
	for i in path.size() - 1:
		var p0: Vector3 = path[maxi(i - 1, 0)]
		var p1: Vector3 = path[i]
		var p2: Vector3 = path[i + 1]
		var p3: Vector3 = path[mini(i + 2, path.size() - 1)]
		var steps := sub if path.size() > 2 else maxi(sub / 2, 1)
		for k in steps:
			var t := float(k) / steps
			pts.append(p1.cubic_interpolate(p2, p0, p3, t))
			rad.append((get_r.call(i) as Vector2).lerp(get_r.call(i + 1), t))
	pts.append(path[-1])
	rad.append(get_r.call(path.size() - 1))
	var up: Vector3 = opts.get("up", Vector3.ZERO)
	var rows := []
	var side := Vector3.ZERO
	for i in pts.size():
		var dir := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if i == 0:
			var ref := up if up != Vector3.ZERO else (Vector3.UP if absf(dir.y) < 0.9 else Vector3.BACK)
			side = dir.cross(ref).normalized()
			if side.length() < 0.5:
				side = dir.cross(Vector3.RIGHT).normalized()
		else:
			side = (side - dir * side.dot(dir)).normalized()
			if up != Vector3.ZERO and absf(dir.dot(up)) < 0.95:
				side = dir.cross(up).normalized()
		var oth := side.cross(dir)
		var row := PackedVector3Array()
		row.resize(sides)
		for k in sides:
			var a := TAU * k / sides
			row[k] = pts[i] + side * cos(a) * rad[i].x + oth * sin(a) * rad[i].y
		rows.append(row)
	_caps(rows, opts)
	_solid(rows, true, opts)


## An egg: half sizes on x, y, z. sq above 2 squares it off (buttons, buckles, boxes with soft edges).
func blob(at: Vector3, half: Vector3, opts := {}) -> void:
	var sides := maxi(roundi(float(opts.get("sides", 14)) * detail), 8)
	var n := int(opts.get("rows", 8))
	var e := 2.0 / float(opts.get("sq", 2.0))
	var turn: Basis = opts.get("turn", Basis())
	var rows := []
	for i in n + 1:
		var v := -PI / 2.0 + PI * i / n
		var cy := signf(sin(v)) * pow(absf(sin(v)), e)
		var cr := pow(maxf(cos(v), 0.0), e) if i > 0 and i < n else 0.0
		var row := PackedVector3Array()
		row.resize(sides)
		for k in sides:
			var a := TAU * k / sides
			row[k] = at + turn * Vector3(signf(cos(a)) * pow(absf(cos(a)), e) * cr * half.x, cy * half.y, signf(sin(a)) * pow(absf(sin(a)), e) * cr * half.z)
		rows.append(row)
	_solid(rows, true, {})


## A box with soft corners.
func block(at: Vector3, half: Vector3, turn := Basis(), soft := 6.0) -> void:
	blob(at, half, {"sq": soft, "sides": 20, "rows": 12, "turn": turn})


## A box with straight edges cut back by a narrow bevel, which catches the light as a line of its own.
func box(at: Vector3, half: Vector3, bevel := 0.02, turn := Basis()) -> void:
	var b := minf(bevel, minf(half.x, minf(half.y, half.z)) * 0.9)
	var verts := PackedVector3Array()
	var id := {}                   # [corner, axis its face looks along] -> index
	for c in 8:
		var sg := Vector3(1 if c & 1 else -1, 1 if c & 2 else -1, 1 if c & 4 else -1)
		for ax in 3:
			var p := half - Vector3(b, b, b)
			p[ax] = half[ax]
			id[c * 3 + ax] = verts.size()
			verts.append(at + turn * (p * sg))
	var groups := []
	var add := func(ring: Array) -> void:
		var g := PackedInt32Array()
		var mid := Vector3.ZERO
		for q: int in ring:
			mid += verts[q]
		var out: Vector3 = mid / ring.size() - at
		var n := (verts[ring[1]] - verts[ring[0]]).cross(verts[ring[2]] - verts[ring[0]])
		for k in range(1, ring.size() - 1):
			g.append_array(PackedInt32Array([ring[0], ring[k], ring[k + 1]] if n.dot(out) > 0.0 else [ring[0], ring[k + 1], ring[k]]))
		groups.append(g)
	for ax in 3:
		var u := 1 << ((ax + 1) % 3)
		var w := 1 << ((ax + 2) % 3)
		for sd in 2:
			var c := sd << ax
			add.call([id[c * 3 + ax], id[(c | u) * 3 + ax], id[(c | u | w) * 3 + ax], id[(c | w) * 3 + ax]])
		# the four edges running along this axis
		for e in 4:
			var c := (u if e & 1 else 0) | (w if e & 2 else 0)
			var d := c | (1 << ax)
			var a1 := (ax + 1) % 3
			var a2 := (ax + 2) % 3
			add.call([id[c * 3 + a1], id[d * 3 + a1], id[d * 3 + a2], id[c * 3 + a2]])
	for c in 8:
		add.call([id[c * 3], id[c * 3 + 1], id[c * 3 + 2]])
	_add(verts, groups)


## A thick sheet between two grids of points of the same size: `outer` is the side you see, `inner`
## the back. wrap: the columns run all the way round (a hair cap, a cape). opts.pole: the first row
## is a single point (the crown of the head). opts.ink: rows of 0..1, how much of the outline each
## point of the outer side gets (all of it, back included, when left out).
func sheet(outer: Array, inner: Array, closed := false, opts := {}) -> void:
	var rows_n := outer.size()
	var cols: int = outer[0].size()
	var verts := PackedVector3Array()
	for g in [outer, inner]:
		for row: PackedVector3Array in g:
			verts.append_array(row)
	var off := rows_n * cols
	var span := cols if closed else cols - 1
	var front := PackedInt32Array()
	var rest := PackedInt32Array()
	for r in rows_n - 1:
		for k in span:
			var k2 := (k + 1) % cols
			_quad(front, r * cols + k, r * cols + k2, (r + 1) * cols + k2, (r + 1) * cols + k)
			_quad(rest, off + r * cols + k, off + (r + 1) * cols + k, off + (r + 1) * cols + k2, off + r * cols + k2)
	var rims := PackedInt32Array()
	for k in span:
		var k2 := (k + 1) % cols
		var last := (rows_n - 1) * cols
		_quad(rims, last + k, last + k2, off + last + k2, off + last + k)
		if not opts.has("pole"):
			_quad(rims, k2, k, off + k, off + k2)
	if not closed:
		for r in rows_n - 1:
			var a := r * cols
			var b := (r + 1) * cols
			_quad(rims, a, b, off + b, off + a)
			_quad(rims, b + cols - 1, a + cols - 1, off + a + cols - 1, off + b + cols - 1)
	var inks := PackedFloat32Array()
	if opts.has("ink"):
		for row: PackedFloat32Array in opts.ink:
			inks.append_array(row)
		inks.resize(verts.size())         # none on the back
	_add(verts, [front, rest, rims], inks)


## A line of solid ink with some body to it, laid along points that have normals: the same thickness
## from every side, where an outline would be half buried. closed joins the ends.
func cord(pts: Array, normals: Array, radius: float, closed := false) -> void:
	var n := pts.size()
	var rows := []
	for i in n + (1 if closed else 0):
		var q := i % n
		var before: Vector3 = pts[(q - 1 + n) % n] if closed else pts[maxi(q - 1, 0)]
		var after: Vector3 = pts[(q + 1) % n] if closed else pts[mini(q + 1, n - 1)]
		var dir := (after - before).normalized()
		var side := dir.cross(normals[q]).normalized()
		var out := side.cross(dir)
		var row := PackedVector3Array()
		for c in 7:
			var a := TAU * c / 7.0
			row.append((pts[q] as Vector3) + (side * cos(a) + out * sin(a)) * radius)
		rows.append(row)
	var was := [lit, shade, glow, ink]
	paint(ink_color, ink_color)
	ink = 0.0
	_solid(rows, true, {"cap0": "none", "cap1": "none"} if closed else {})
	paint(was[0], was[1], was[2])
	ink = was[3]


## A strap: a flat band along points with the normals of what it lies on. closed joins the ends.
func ribbon(pts: Array, normals: Array, half_width: float, thick: float, closed := false) -> void:
	var n := pts.size()
	var rows := []
	for i in n + (1 if closed else 0):
		var q := i % n
		var p: Vector3 = pts[q]
		var nn: Vector3 = (normals[q] as Vector3).normalized()
		var before: Vector3 = pts[(q - 1 + n) % n] if closed else pts[maxi(q - 1, 0)]
		var after: Vector3 = pts[(q + 1) % n] if closed else pts[mini(q + 1, n - 1)]
		var side := (after - before).normalized().cross(nn).normalized()
		var row := PackedVector3Array()
		for c: Vector2 in [Vector2(-1, -0.3), Vector2(-1, 0.6), Vector2(-0.75, 1), Vector2(0.75, 1), Vector2(1, 0.6), Vector2(1, -0.3)]:
			row.append(p + side * c.x * half_width + nn * c.y * thick)
		rows.append(row)
	_solid(rows, true, {"cap0": "none", "cap1": "none"} if closed else {"cap0": "flat", "cap1": "flat"})


## A drawn line: a thin strip that swells in the middle and dies away at both ends, lying on the
## points given with their normals. This is how folds, seams and stitches get inked.
## tail: full width at the first point, dying away towards the last.
func stroke(pts: Array, normals: Array, width: float, col := Color(0, 0, 0, 0), taper := true, tail := false) -> void:
	var n := pts.size()
	if n < 2:
		return
	var c := ink_color if col.a == 0.0 else col
	var base := _v.size()
	for i in n:
		var p: Vector3 = xform * (pts[i] as Vector3)
		var nn := (xform.basis * (normals[i] as Vector3)).normalized()
		var d := (xform.basis * ((pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3))).normalized()
		var side := d.cross(nn).normalized()
		var t := float(i) / (n - 1)
		var w := width * 0.5 * (pow(1.0 - t * 0.97, 0.8) if tail else pow(sin(PI * clampf(t, 0.02, 0.98)), 0.6) if taper else 1.0)
		for q in [-1.0, 1.0]:
			_v.append(p + side * w * q + nn * 0.0025)
			_n.append(nn)
			_c.append(Color(c, 0.0))
			_shade_bytes(c if col.a == 0.0 else auto_shade(c))
			_uv.append(Vector2(FAR_UV, FAR_UV))
			_bind(p, _uv2, _b, _w)
	for i in n - 1:
		var a := base + i * 2
		# both sides, so the strip shows whichever way it was drawn
		for t: Array in [[a, a + 1, a + 2], [a + 1, a + 3, a + 2], [a, a + 2, a + 1], [a + 1, a + 2, a + 3]]:
			_i.append_array(PackedInt32Array(t))


# ================================================================== assembly

static func _quad(out: PackedInt32Array, a: int, b: int, c: int, d: int) -> void:
	out.append_array(PackedInt32Array([a, b, c, a, c, d]))


## Rounds off the ends of a stack of rows ("round" adds a dome; "flat" is closed in _solid).
func _caps(rows: Array, opts: Dictionary) -> void:
	for e in 2:
		var kind := str(opts.get("cap%d" % e, "round"))
		if kind != "round":
			continue
		var edge: PackedVector3Array = rows[0] if e == 0 else rows[-1]
		var next: PackedVector3Array = rows[1] if e == 0 else rows[-2]
		var mid := _middle(edge)
		var out := mid - _middle(next)
		out = out.normalized() if out.length() > 0.0001 else (Vector3.DOWN if e == 0 else Vector3.UP)
		var r := 0.0
		for p in edge:
			r += p.distance_to(mid)
		r = r / edge.size() * float(opts.get("dome", 0.75))
		for k in range(1, 5):
			var a := PI / 2.0 * k / 4.0
			var row := PackedVector3Array()
			row.resize(edge.size())
			for i in edge.size():
				row[i] = mid + (edge[i] - mid) * (cos(a) if k < 4 else 0.0) + out * sin(a) * r
			if e == 0:
				rows.push_front(row)
			else:
				rows.append(row)


static func _middle(row: PackedVector3Array) -> Vector3:
	var m := Vector3.ZERO
	for p in row:
		m += p
	return m / row.size()


func _solid(rows: Array, _wrap: bool, opts: Dictionary) -> void:
	var cols: int = rows[0].size()
	var verts := PackedVector3Array()
	for row: PackedVector3Array in rows:
		verts.append_array(row)
	var wall := PackedInt32Array()
	for r in rows.size() - 1:
		for k in cols:
			var k2 := (k + 1) % cols
			_quad(wall, r * cols + k, r * cols + k2, (r + 1) * cols + k2, (r + 1) * cols + k)
	var groups := [wall]
	for e in 2:
		if str(opts.get("cap%d" % e, "round")) != "flat":
			continue
		var at := 0 if e == 0 else (rows.size() - 1) * cols
		var c := verts.size()
		var m := _middle(rows[0] if e == 0 else rows[-1])
		# "hem": the closed end sits a little way up inside, so a sleeve or skirt reads as open
		var hem := float(opts.get("hem", 0.0))
		if hem > 0.0:
			m += (_middle(rows[1] if e == 0 else rows[-2]) - m).normalized() * hem
		verts.append(m)
		var cap := PackedInt32Array()
		for k in cols:
			var k2 := (k + 1) % cols
			if e == 0:
				cap.append_array(PackedInt32Array([c, at + k2, at + k]))
			else:
				cap.append_array(PackedInt32Array([c, at + k, at + k2]))
		groups.append(cap)
	_add(verts, groups)


## Adds a solid given as groups of triangles over shared corners. Each group shades smoothly by
## itself, so edges between groups stay crisp; the ink hull is smooth over all of them.
func _add(verts: PackedVector3Array, groups: Array, inks := PackedFloat32Array()) -> void:
	for i in verts.size():
		verts[i] = xform * verts[i]
	# which way round is outside? the signed volume says
	var vol := 0.0
	for g: PackedInt32Array in groups:
		for t in range(0, g.size(), 3):
			vol += verts[g[t]].dot(verts[g[t + 1]].cross(verts[g[t + 2]]))
	var flip := vol < 0.0
	var weld := _weld(verts)
	var hull := PackedVector3Array()
	hull.resize(verts.size())
	for g: PackedInt32Array in groups:
		var acc := PackedVector3Array()
		acc.resize(verts.size())
		var used := PackedInt32Array()
		used.resize(verts.size())
		used.fill(-1)
		var base := _v.size()
		var order := PackedInt32Array()
		for t in range(0, g.size(), 3):
			var a := g[t]
			var b := g[t + 2] if flip else g[t + 1]
			var c := g[t + 1] if flip else g[t + 2]
			var nn := (verts[b] - verts[a]).cross(verts[c] - verts[a])
			if nn.length_squared() < 1e-16:
				continue
			for q: int in [a, b, c]:
				acc[weld[q]] += nn
				hull[weld[q]] += nn
				if used[q] < 0:
					used[q] = base + order.size()
					order.append(q)
			_i.append_array(PackedInt32Array([used[a], used[c], used[b]]))      # clockwise = front in Godot
			_hi.append_array(PackedInt32Array([_hv.size() + a, _hv.size() + c, _hv.size() + b]))
		for q in order:
			var p := verts[q]
			var nn := acc[weld[q]].normalized()
			_v.append(p)
			_n.append(nn)
			_c.append(Color(lit, glow))
			_shade_bytes(shade)
			if face_at == Vector3.INF:
				_uv.append(Vector2(FAR_UV, FAR_UV))
			else:
				var f := p - face_at
				_uv.append(Vector2(f.x, f.y) if nn.z > 0.02 else Vector2(signf(f.x) * FAR_UV, FAR_UV))
			_bind(p, _uv2, _b, _w)
	for q in verts.size():
		_hv.append(verts[q])
		_hn.append(hull[weld[q]].normalized() if hull[weld[q]].length_squared() > 0.0 else Vector3.UP)
		_hc.append(Color(ink_color, clampf(ink * 0.5 * (inks[q] if inks.size() > q else 1.0), 0.0, 1.0)))
		_huv.append(Vector2(lies, 0.0))
		_bind(verts[q], _huv2, _hb, _hw)


func _shade_bytes(c: Color) -> void:
	_s.append_array(PackedByteArray([c.r8, c.g8, c.b8, 255]))


func _bind(p: Vector3, uv2: PackedVector2Array, b: PackedInt32Array, w: PackedFloat32Array) -> void:
	uv2.append(swing.call(p) if swing.is_valid() else Vector2.ZERO)
	var bw: Array = weigh.call(p) if weigh.is_valid() else [0, 1.0]
	for k in 4:
		b.append(int(bw[k * 2]) if bw.size() > k * 2 else 0)
		w.append(float(bw[k * 2 + 1]) if bw.size() > k * 2 else 0.0)


## Index of the first corner at the same place, for each corner (poles and seams).
static func _weld(verts: PackedVector3Array) -> PackedInt32Array:
	var seen := {}
	var out := PackedInt32Array()
	out.resize(verts.size())
	for i in verts.size():
		var k := Vector3i((verts[i] * 5000.0).round())
		if not seen.has(k):
			seen[k] = i
		out[i] = seen[k]
	return out


# ================================================================== output

## The coloured mesh. COLOR = lit tone (alpha: glow), CUSTOM0 = shade tone, UV = place on the face,
## UV2 = how far it sways.
func mesh(skinned := true) -> ArrayMesh:
	var m := ArrayMesh.new()
	if _v.is_empty():
		return m
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_CUSTOM0] = _s
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_TEX_UV2] = _uv2
	a[Mesh.ARRAY_INDEX] = _i
	if skinned:
		a[Mesh.ARRAY_BONES] = _b
		a[Mesh.ARRAY_WEIGHTS] = _w
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m


## The ink hull. COLOR = ink (alpha: half its thickness, so 0.5 is normal), UV.x = how far forward.
func ink_mesh(skinned := true) -> ArrayMesh:
	var m := ArrayMesh.new()
	if _hv.is_empty():
		return m
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _hv
	a[Mesh.ARRAY_NORMAL] = _hn
	a[Mesh.ARRAY_COLOR] = _hc
	a[Mesh.ARRAY_TEX_UV] = _huv
	a[Mesh.ARRAY_TEX_UV2] = _huv2
	a[Mesh.ARRAY_INDEX] = _hi
	if skinned:
		a[Mesh.ARRAY_BONES] = _hb
		a[Mesh.ARRAY_WEIGHTS] = _hw
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## Just what some bones carry, moved so `pivot` is the origin: a plain rigid mesh for the first-person
## arms. ink: its outline instead.
func bone_mesh(which: Array, pivot: Vector3, ink_hull := false) -> ArrayMesh:
	var index := _hi if ink_hull else _i
	var bones := _hb if ink_hull else _b
	var weights := _hw if ink_hull else _w
	var m := ArrayMesh.new()
	var at := {}
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var sh := PackedByteArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for t in range(0, index.size(), 3):
		var mine := 0
		for q in 3:
			if which.has(_heaviest(index[t + q], bones, weights)):
				mine += 1
		if mine < 2:
			continue
		for k in 3:
			var q := index[t + k]
			if not at.has(q):
				at[q] = v.size()
				if ink_hull:
					v.append(_hv[q] - pivot)
					n.append(_hn[q])
					c.append(_hc[q])
					uv.append(_huv[q])
				else:
					v.append(_v[q] - pivot)
					n.append(_n[q])
					c.append(_c[q])
					uv.append(Vector2(FAR_UV, FAR_UV))
					sh.append_array(_s.slice(q * 4, q * 4 + 4))
			idx.append(at[q])
	if idx.is_empty():
		return m
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	if ink_hull:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	else:
		a[Mesh.ARRAY_CUSTOM0] = sh
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m


func _heaviest(q: int, bones: PackedInt32Array, weights: PackedFloat32Array) -> int:
	var best := 0
	for k in range(1, 4):
		if weights[q * 4 + k] > weights[q * 4 + best]:
			best = k
	return bones[q * 4 + best]


## The box each bone's share of the model fills, in body space: bone -> AABB.
func bone_boxes() -> Dictionary:
	var out := {}
	for q in _v.size():
		var b := _heaviest(q, _b, _w)
		out[b] = (out[b] as AABB).expand(_v[q]) if out.has(b) else AABB(_v[q], Vector3.ZERO)
	return out


func triangle_count() -> int:
	return _i.size() / 3
