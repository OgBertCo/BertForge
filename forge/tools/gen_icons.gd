extends Node
## Paints the ability icons from their recipes (the `ability_icons` table), each in both styles
## (BERT-FORGE §13.1):
##   godot --headless --path . res://forge/tools/gen_icons.tscn [-- --only=dash,cloak]
## <ability>.png         48 x 48 square pixels, saved at double size
## <ability>_drawn.png   ink and flat colour, 192 x 192
## They go to ICON_DIR from the abilities table. A picture you painted yourself is left alone as long as
## its ability has no recipe. Afterwards run  godot --headless --path . --import

const SIDE := 48.0
const PIX := 48
const BIG := 192
const PIXEL_INK := Color(0.05, 0.03, 0.08)
const INK := Color("#1d1216")
const LIGHT := Vector2(-0.6, -0.8)        # it comes from the top left


func _ready() -> void:
	var only := str(Game.args.get("only", ""))
	var jobs := []
	for id: String in Registry.ability_icons:
		if only == "" or only.split(",").has(id):
			jobs.append({"id": id, "shapes": (Registry.ability_icons[id] as Array).map(_prepare)})
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Registry.ability_icon_dir))
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void:
		var j: Dictionary = jobs[i]
		j["pixel"] = _paint(j.shapes, PIX, false)
		j["drawn"] = _paint(j.shapes, BIG, true), jobs.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	for j: Dictionary in jobs:
		var img: Image = j.pixel
		img.resize(PIX * 2, PIX * 2, Image.INTERPOLATE_NEAREST)
		img.save_png(Registry.ability_icon_dir + str(j.id) + ".png")
		(j.drawn as Image).save_png(Registry.ability_icon_dir + str(j.id) + "_drawn.png")
	if Game.args.has("sheet"):
		_sheet(jobs)
	print("icons: %d painted in two styles" % jobs.size())
	get_tree().quit()


## Every icon side by side, to look them over: --sheet writes res://screenshots/icons.png
func _sheet(jobs: Array) -> void:
	var img := Image.create(jobs.size() * 100, 200, false, Image.FORMAT_RGBA8)
	img.fill(Color("#2a2433"))
	img.fill_rect(Rect2i(0, 100, jobs.size() * 100, 100), Color("#f3e3c3"))
	for i in jobs.size():
		var p: Image = jobs[i].pixel
		var d: Image = (jobs[i].drawn as Image).duplicate()
		d.resize(96, 96, Image.INTERPOLATE_LANCZOS)
		img.blend_rect(p, Rect2i(0, 0, 96, 96), Vector2i(i * 100 + 2, 2))
		img.blend_rect(d, Rect2i(0, 0, 96, 96), Vector2i(i * 100 + 2, 102))
	img.save_png("res://screenshots/icons.png")


# ------------------------------------------------------------------ shapes

## Points as vectors, colours as colours, and a box round it so only the pixels near it are visited.
func _prepare(s: Dictionary) -> Dictionary:
	var out := {"c": Color(s.get("c", "#ffffff")), "on": s.get("on", false) == true, "cut": s.get("cut", false) == true, "round": float(s.get("round", 0.0))}
	var pts := PackedVector2Array()
	var pad := 0.0
	if s.has("all"):
		out["type"] = "all"
		out["parts"] = (s.all as Array).map(_prepare)
		var box: Rect2 = out.parts[0].box
		for p: Dictionary in out.parts:
			box = box.merge(p.box)
		out["box"] = box
		return out
	for kind in ["poly", "line", "dot", "ring", "oval"]:
		if not s.has(kind):
			continue
		out["type"] = kind
		var v: Array = s[kind]
		if kind == "poly" or kind == "line":
			for p: Array in v:
				pts.append(Vector2(p[0], p[1]))
		else:
			pts.append(Vector2(v[0], v[1]))
		match kind:
			"line":
				var w: Variant = s.get("w", 1.0)
				out["w0"] = float(w[0]) if w is Array else float(w)
				out["w1"] = float(w[1]) if w is Array else float(w)
				pad = maxf(out.w0, out.w1)
			"dot":
				out["r"] = float(v[2])
				pad = out.r
			"ring":
				out["r"] = float(v[2])
				out["w"] = float(v[3])
				pad = out.r + out.w
			"oval":
				out["rx"] = float(v[2])
				out["ry"] = float(v[3])
				out["a"] = deg_to_rad(float(v[4])) if v.size() > 4 else 0.0
				pad = maxf(out.rx, out.ry)
	if s.has("turn"):
		var about := Vector2(s.turn[1], s.turn[2])
		for i in pts.size():
			pts[i] = about + (pts[i] - about).rotated(deg_to_rad(float(s.turn[0])))
	out["pts"] = pts
	var b := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		b = b.expand(p)
	out["box"] = b.grow(pad + out.round)
	return out


## Distance from p to the shape's edge; less than 0 inside.
func _far(s: Dictionary, p: Vector2) -> float:
	var pts: PackedVector2Array = s.get("pts", PackedVector2Array())
	match str(s.type):
		"dot":
			return p.distance_to(pts[0]) - float(s.r)
		"ring":
			return absf(p.distance_to(pts[0]) - float(s.r)) - float(s.w)
		"oval":
			var q := (p - pts[0]).rotated(-float(s.a))
			var k := Vector2(q.x / float(s.rx), q.y / float(s.ry)).length()
			var g := Vector2(q.x / (float(s.rx) * float(s.rx)), q.y / (float(s.ry) * float(s.ry))).length()
			return -minf(s.rx, s.ry) if g < 0.0001 else k * (k - 1.0) / g
		"line":
			var best := 1e6
			var n := pts.size() - 1
			for i in n:
				var ab := pts[i + 1] - pts[i]
				var t := clampf((p - pts[i]).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
				best = minf(best, p.distance_to(pts[i] + ab * t) - lerpf(s.w0, s.w1, (i + t) / n))
			return best
		"poly":
			var d := 1e6
			var inside := false
			var j := pts.size() - 1
			for i in pts.size():
				var ab := pts[j] - pts[i]
				var t := clampf((p - pts[i]).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
				d = minf(d, p.distance_to(pts[i] + ab * t))
				if (pts[i].y > p.y) != (pts[j].y > p.y) and p.x < (pts[j].x - pts[i].x) * (p.y - pts[i].y) / (pts[j].y - pts[i].y) + pts[i].x:
					inside = not inside
				j = i
			return (-d if inside else d) - float(s.round)
		"all":
			var a := 1e6
			for part: Dictionary in s.parts:
				a = minf(a, _far(part, p))
			return a
	return 1e6


# ------------------------------------------------------------------ paint

func _paint(shapes: Array, n: int, drawn: bool) -> Image:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var u := SIDE / n                                     # one pixel, in recipe units
	var lines := PackedFloat32Array()                   # where the ink lines show
	lines.resize(n * n)
	for s: Dictionary in shapes:
		var ink := 0.0 if s.on or s.cut or not drawn else 0.95
		var box: Rect2 = (s.box as Rect2).grow(3.0)
		var c: Color = s.c
		var dark := Color.from_hsv(fposmod(c.h - 0.02, 1.0), minf(c.s * 1.12 + 0.04, 1.0), c.v * 0.66)
		var pale := c.lerp(Color.WHITE, 0.55)
		for y in range(maxi(int(box.position.y / u), 0), mini(int(box.end.y / u) + 1, n)):
			for x in range(maxi(int(box.position.x / u), 0), mini(int(box.end.x / u) + 1, n)):
				var p := Vector2(x + 0.5, y + 0.5) * u
				var d := _far(s, p)
				if d > 3.0:
					continue
				var was := img.get_pixel(x, y)
				if not drawn:
					if d > 0.0:
						continue
					if s.cut:
						img.set_pixel(x, y, Color(0, 0, 0, 0))
					elif s.on:
						if was.a > 0.5:
							img.set_pixel(x, y, c)
					elif _far(s, p - LIGHT * 1.9) > 0.0:
						img.set_pixel(x, y, dark)
					elif _far(s, p + LIGHT * 1.6) > 0.0:
						img.set_pixel(x, y, c.lerp(Color.WHITE, 0.35))
					else:
						img.set_pixel(x, y, c)
					continue
				var cover := clampf(0.5 - d / u, 0.0, 1.0)
				if s.cut:
					# ink along both sides of the cut, nothing in it
					var edge := clampf(0.5 - (d - 0.7) / u, 0.0, 1.0)
					was = Color(was.lerp(INK, edge * was.a), was.a * (1.0 - cover))
					img.set_pixel(x, y, was)
					continue
				if s.on:
					if was.a > 0.0:
						img.set_pixel(x, y, Color(was.lerp(c, cover * (1.0 - lines[y * n + x])), was.a))      # not over the line round what it is on
					continue
				# the line is heavier on the side away from the light
				var out_d := minf(d - ink, _far(s, p + LIGHT * 0.75) - ink)
				var line := clampf(0.5 - out_d / u, 0.0, 1.0)
				var tone := c
				if _far(s, p - LIGHT * 2.6) > 0.0:
					tone = dark
				elif d < -1.0 and d > -2.0 and _far(s, p + LIGHT * 3.2) > 0.0:
					tone = pale
				lines[y * n + x] = maxf(lines[y * n + x], line) * (1.0 - cover)
				var res := _over(was, INK, line)
				img.set_pixel(x, y, _over(res, tone, cover))
	if not drawn:
		_outline(img)
	return img


func _over(under: Color, c: Color, a: float) -> Color:
	var oa := a + under.a * (1.0 - a)
	if oa <= 0.001:
		return Color(c, 0.0)
	return Color((c.r * a + under.r * under.a * (1.0 - a)) / oa, (c.g * a + under.g * under.a * (1.0 - a)) / oa, (c.b * a + under.b * under.a * (1.0 - a)) / oa, oa)


## A dark pixel all round, so it reads on any background.
func _outline(img: Image) -> void:
	var src := img.duplicate() as Image
	for y in PIX:
		for x in PIX:
			if src.get_pixel(x, y).a > 0.1:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < PIX and q.y < PIX and src.get_pixel(q.x, q.y).a > 0.5:
					img.set_pixel(x, y, PIXEL_INK)
					break
