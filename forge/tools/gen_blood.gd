extends Node
## Draws the splats Blood puts on walls and floors (BERT-FORGE §6.9), one sheet for each art style:
##   godot --headless --path . res://forge/tools/gen_blood.tscn
## forge/fx/blood_pixel.png   48 px cells, hard square pixels, for voxel levels
## forge/fx/blood_drawn.png   256 px cells, an ink line and three flat tones, for Chibi no Americano
## Rows are Blood.KINDS, columns are variants. Both are grey: Blood tints them, so anything can bleed
## any colour. To draw your own, keep the layout and paint over the sheets.

const PX := 48
const BIG := 256
const SHADE := 0.60
const MAIN := 0.78
const SHINE := 1.0
const INK := 0.17


func _ready() -> void:
	var rows := Blood.KINDS.size()
	var pixel := Image.create(PX * Blood.VARIANTS, PX * rows, false, Image.FORMAT_LA8)
	var drawn := Image.create(BIG * Blood.VARIANTS, BIG * rows, false, Image.FORMAT_LA8)
	var jobs := []
	for row in rows:
		for v in Blood.VARIANTS:
			jobs.append({"kind": Blood.KINDS[row], "v": v, "at": Vector2i(v, row)})
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void:
		var j: Dictionary = jobs[i]
		var r := RandomNumberGenerator.new()
		r.seed = hash([j.kind, j.v, "blood"])
		var shapes := _shapes(j.kind, r)
		j["pixel"] = _draw_pixel(shapes, r)
		j["drawn"] = _draw_ink(shapes, {"drop": 13.0, "pellet": 4.5, "pool": 5.0}.get(j.kind, 6.0)), jobs.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	for j: Dictionary in jobs:
		pixel.blit_rect(j.pixel, Rect2i(0, 0, PX, PX), (j.at as Vector2i) * PX)
		drawn.blit_rect(j.drawn, Rect2i(0, 0, BIG, BIG), (j.at as Vector2i) * BIG)
	pixel.save_png("res://forge/fx/blood_pixel.png")
	drawn.save_png("res://forge/fx/blood_drawn.png")
	print("blood: %d splats in two styles" % jobs.size())
	get_tree().quit()


## A splat is a list of drops [x, y, radius] on a square of side 48, y running down the wall. A fourth
## number is how readily it runs into its neighbours in the drawn sheet (9 if left out).
func _shapes(kind: String, r: RandomNumberGenerator) -> Array:
	var out := []
	var c := PX * 0.5
	match kind:
		"spray":                       # a burst: lobes in the middle, flung drops with tails
			out.append([c, c, r.randf_range(6.5, 9.0)])
			for k in r.randi_range(4, 6):
				var a := r.randf() * TAU
				var d := r.randf_range(5.0, 9.0)
				out.append([c + cos(a) * d, c + sin(a) * d, r.randf_range(2.6, 5.0)])
			for k in r.randi_range(9, 14):
				var a := r.randf() * TAU
				var way := Vector2(cos(a), sin(a))
				var p := Vector2(c, c) + way * r.randf_range(13.0, 21.0)
				var s := r.randf_range(0.8, 2.3)
				out.append([p.x, p.y, s])
				if r.randf() < 0.55:
					for t in range(1, int(r.randf_range(3.0, 7.0))):
						out.append([p.x - way.x * t, p.y - way.y * t, maxf(s - t * 0.32, 0.5)])
		"wall":                        # a hit with drips running down
			var top := PX * 0.28
			out.append([c, top, r.randf_range(6.0, 8.5)])
			for k in r.randi_range(4, 7):
				var a := r.randf() * TAU
				out.append([c + cos(a) * r.randf_range(6.0, 14.0), top + sin(a) * r.randf_range(3.0, 8.0), r.randf_range(1.2, 3.6)])
			var drips := r.randi_range(3, 4)
			for k in drips:
				var x := c - 8.5 + 17.0 * (k + r.randf_range(0.25, 0.75)) / drips
				var y0 := top + r.randf_range(1.0, 4.0)
				var len_ := r.randf_range(9.0, PX - y0 - 4.0)
				var w := r.randf_range(0.8, 1.4)
				for t in int(len_ * 1.6):
					var f := t / (len_ * 1.6)
					out.append([x + sin(f * 5.0 + k) * 0.4, y0 + f * len_, w * lerpf(1.5, 1.0, minf(f * 3.0, 1.0)), 2.5])
				out.append([x + sin(5.0 + k) * 0.4, y0 + len_, w + 0.9, 2.5])
		"arc":                         # a swipe off a swung weapon, along +y, breaking into drops
			var side := 1.0 if r.randf() < 0.5 else -1.0
			var bow := r.randf_range(7.0, 12.0)
			for i in 60:
				var t := i / 59.0
				if t > 0.68 and r.randf() < 0.5:
					continue
				var x := c + side * (sin(t * PI) * bow - bow * 0.5)
				out.append([x, 4.0 + t * (PX - 9.0), lerpf(3.2, 0.7, t)])
				if r.randf() < 0.16:
					out.append([x + side * r.randf_range(3.5, 7.5), 4.0 + t * (PX - 9.0) + r.randf_range(-2.0, 2.0), r.randf_range(0.7, 1.5)])
		"pellet":                      # a cloud of drops, thickest in the middle
			for k in r.randi_range(24, 32):
				var a := r.randf() * TAU
				var far := minf(absf(r.randfn(0.0, 8.0)) + 2.0, 21.0)
				var way := Vector2(cos(a), sin(a))
				var p := Vector2(c, c) + way * far
				var s := r.randf_range(0.9, 2.0) * (1.2 if far < 6.0 else 1.0)
				out.append([p.x, p.y, s])
				for t in range(1, r.randi_range(1, 4)):
					out.append([p.x + way.x * t, p.y + way.y * t, maxf(s - t * 0.4, 0.5)])
		"drop":
			out.append([c, c, r.randf_range(8.0, 11.0)])
			for k in r.randi_range(1, 3):
				var a := r.randf() * TAU
				out.append([c + cos(a) * r.randf_range(4.0, 7.0), c + sin(a) * r.randf_range(4.0, 7.0), r.randf_range(4.0, 7.0)])
			for k in r.randi_range(2, 3):
				var a := r.randf() * TAU
				var d := r.randf_range(16.0, 19.5)
				out.append([c + cos(a) * d, c + sin(a) * d, r.randf_range(2.0, 3.2)])
		"pool":
			out.append([c, c, 12.0])
			for k in 7:
				var a := (k + r.randf_range(-0.3, 0.3)) / 7.0 * TAU
				var d := r.randf_range(8.0, 12.5)
				out.append([c + cos(a) * d, c + sin(a) * d, r.randf_range(4.5, 8.0)])
	return out


# ------------------------------------------------------------------ square pixels

func _draw_pixel(shapes: Array, r: RandomNumberGenerator) -> Image:
	var on := PackedByteArray()
	on.resize(PX * PX)
	for s: Array in shapes:
		var cx: float = s[0]
		var cy: float = s[1]
		var rad: float = s[2]
		for y in range(maxi(int(cy - rad - 1.0), 0), mini(int(cy + rad + 2.0), PX)):
			for x in range(maxi(int(cx - rad - 1.0), 0), mini(int(cx + rad + 2.0), PX)):
				# a ragged edge: the radius wobbles a pixel or so round the drop
				var a := atan2(y + 0.5 - cy, x + 0.5 - cx)
				var rr := rad * (0.88 + 0.13 * sin(a * 5.0 + cx) + 0.09 * sin(a * 11.0 + cy))
				if Vector2(x + 0.5 - cx, y + 0.5 - cy).length() <= maxf(rr, 0.55):
					on[y * PX + x] = 1
	var img := Image.create(PX, PX, false, Image.FORMAT_LA8)
	for y in range(PX):
		for x in PX:
			if on[y * PX + x] == 0:
				continue
			var inner := 0
			for d: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
				var q := Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < PX and q.y < PX and on[q.y * PX + q.x] == 1:
					inner += 1
			var g := SHADE if inner == 4 else MAIN
			if inner == 4 and r.randf() < 0.035:
				g = SHINE
			img.set_pixel(x, y, Color(g, g, g, 0.95))
	return img


# ------------------------------------------------------------------ ink and flat tones

func _draw_ink(shapes: Array, ink: float) -> Image:
	var k := float(BIG) / PX
	var field := PackedFloat32Array()        # distance to the edge, less than 0 inside
	var width := PackedFloat32Array()        # how heavy the line is here: thin on small drops
	field.resize(BIG * BIG)
	width.resize(BIG * BIG)
	for y in BIG:
		for x in BIG:
			var d := 1e6
			var w := ink
			for s: Array in shapes:
				var rad: float = maxf(s[2], 0.75) * k
				var e := Vector2(x + 0.5 - float(s[0]) * k, y + 0.5 - float(s[1]) * k).length() - rad
				if e < d + 9.0:
					w = lerpf(w, minf(ink, rad * 0.42), clampf((d - e) / 9.0 * 0.5 + 0.5, 0.0, 1.0)) if d < 1e5 else minf(ink, rad * 0.42)
				d = _melt(d, e, s[3] if s.size() > 3 else 9.0)
			field[y * BIG + x] = d
			width[y * BIG + x] = w
	var img := Image.create(BIG, BIG, false, Image.FORMAT_LA8)
	var at := func(x: int, y: int) -> float:
		return 1e3 if x < 0 or y < 0 or x >= BIG or y >= BIG else field[y * BIG + x]
	for y in BIG:
		for x in BIG:
			var d := field[y * BIG + x]
			if d > 0.8:
				continue
			var w := width[y * BIG + x]
			# light from the top left: a dark crescent at the far side, one wet stroke at the near one
			var g := MAIN
			if at.call(x + 9, y + 13) > -w:
				g = SHADE
			elif d < -w - 7.0 and d > -w - 15.0 and at.call(x - 12, y - 15) > -w:
				g = SHINE
			g = lerpf(INK, g, clampf((-d - w) / 1.4 + 0.5, 0.0, 1.0))
			img.set_pixel(x, y, Color(g, g, g, clampf(0.5 - d / 1.4, 0.0, 1.0)))
	return img


## Two drops that touch run together.
func _melt(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h) if a < 1e5 else b
