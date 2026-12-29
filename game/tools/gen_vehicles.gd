extends RefCounted
## Paints the vehicles as MagicaVoxel files, front towards +z and standing on y = 0, each with its wheel by itself
## (outside towards +x). gen_assets.gd calls this. The motorcycle has 0.04 m voxels, the others 0.05.

static func save_all(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var made := {"motorcycle": motorcycle(), "motorcycle_wheel": wheel(17, 4, "#c8ccd4", 7), "sports_car": sports_car(), "sports_car_wheel": wheel(15, 6, "#c8ccd4", 5),
		"diesel_truck": diesel_truck(), "diesel_truck_wheel": wheel(21, 8, "#b8bcc6", 6)}
	for n: String in made:
		(made[n] as VoxWriter).save("%s/%s.vox" % [dir, n])


## `wide` voxels across and `thick`, with `spokes`.
static func wheel(wide: int, thick: int, rim: String, spokes: int) -> VoxWriter:
	var w := VoxWriter.new(thick, wide, wide)
	var tyre := w.col("#1c1c20", 0, 0.95)
	var tread := w.shade(tyre, 1.5)
	var metal := w.col(rim, 0, 0.3, 0.9)
	var dark := w.col("#3a3d46", 0, 0.5, 0.6)
	var c := wide * 0.5
	w.cyl_x(c, c, c, 0, thick - 1, tyre)
	for x in thick:                                  # blocks of tread
		for y in wide:
			for z in wide:
				var v := Vector2(y + 0.5 - c, z + 0.5 - c)
				if v.length() > c - 1.1 and int((v.angle() + PI) / TAU * wide * 1.6 + (x / 2) * 0.5) % 2 == 0:
					w.paint(x, y, z, tread)
	var in_ := c * 0.62
	w.cyl_x(c, c, in_, 0, thick - 1, dark)
	for y in wide:
		for z in wide:
			var v := Vector2(y + 0.5 - c, z + 0.5 - c)
			var r := v.length()
			if r > in_:
				continue
			var spoke := absf(sin(v.angle() * spokes * 0.5)) * r < 0.9
			for x: int in [0, thick - 1]:
				if r > in_ - 1.1 or r < c * 0.2 or spoke:
					w.put(x, y, z, metal)
				else:
					w.erase(x, y, z)
	return w


## A body drawn as slices from the back to the front: `at` says for a slice how wide it is and from where to where up.
static func _slices(w: VoxWriter, from: int, to: int, cx: float, at: Callable, c: int) -> void:
	for z in range(from, to + 1):
		var s: Array = at.call(z)                     # [half width below, half width above, bottom, top]
		for y in range(int(s[2]), int(s[3]) + 1):
			var u := (y - float(s[2])) / maxf(float(s[3]) - float(s[2]), 1.0)
			var half := lerpf(float(s[0]), float(s[1]), smoothstep(0.35, 1.0, u)) - (1.0 if u < 0.12 else 0.0)
			for x in w.size.x:
				if absf(x + 0.5 - cx) <= half:
					w.put(x, y, z, c)


static func sports_car() -> VoxWriter:
	var w := VoxWriter.new(38, 27, 88)
	var red := w.col("#d2312f", 0, 0.28, 0.25)
	var deep := w.shade(red, 0.72)
	var cream := w.col("#f4ecdc", 0, 0.35)
	var black := w.col("#17171b", 0, 0.6)
	var glass := w.col("#26384a", 0, 0.12, 0.4)
	var shine := w.col("#4c6a84", 0, 0.12, 0.4)
	var chrome := w.col("#c8ccd4", 0, 0.25, 0.95)
	var lamp := w.col("#fff4cc", 1.2, 0.3)
	var tail := w.col("#ff2a2a", 1.0, 0.3)
	var amber := w.col("#ffa030", 0.7, 0.3)
	var hide := w.col("#7a4a34", 0, 0.65)
	var steel := w.col("#8a8f9a", 0, 0.35, 0.8)
	# the body: low nose, hips over the back wheels
	_slices(w, 0, 87, 19.0, func(z: int) -> Array:
		var top := 15.0
		if z < 6:
			top = 13.5 + z * 0.25
		elif z > 54:
			top = lerpf(14.5, 9.5, pow((z - 54) / 33.0, 1.5))
		var half := 18.6 + 0.5 * cos((z - 18) * 0.12)
		if z > 74:
			half -= pow((z - 74) / 13.0, 2.0) * 5.0
		if z < 5:
			half -= (5 - z) * 0.5
		return [minf(half, 19.0), half - 1.6, 4.0 + (1.0 if z > 82 or z < 4 else 0.0), top], red)
	# no roof: two seats in a tub, a screen in front of them and a hoop behind
	w.erase_box(5, 6, 28, 32, 26, 60)
	w.box(5, 5, 28, 32, 5, 60, black)
	w.box(18, 6, 30, 19, 9, 58, black)                  # what goes to the back wheels
	w.box(18, 10, 47, 19, 11, 48, chrome)               # and what changes gear
	w.box(5, 11, 56, 32, 14, 60, black)                 # the dashboard
	w.box(5, 6, 59, 32, 11, 60, black)
	for s: int in [6, 21]:
		w.rbox(s, 6, 32, s + 10, 7, 43, hide)
		for y in range(8, 17):                            # the backs lean
			w.box(s, y, 31 - (y - 8) / 4, s + 10, y, 33 - (y - 8) / 4, hide)
		w.box(s + 3, 17, 28, s + 7, 19, 30, hide)
	for a in 24:                                         # the wheel, in front of the left one
		var t := a * TAU / 24.0
		w.put(26 + roundi(cos(t) * 3.4), 14 + roundi(sin(t) * 3.0), 54 - roundi(sin(t) * 1.2), black)
	w.box(26, 14, 54, 26, 14, 57, black)
	for y in range(14, 23):                              # the screen
		var z := 61 - roundi((y - 14) * 1.05)
		var half := int(lerpf(16.0, 13.0, (y - 14) / 8.0))
		for x in range(19 - half, 19 + half):
			var rim := y >= 22 or x < 21 - half or x >= 17 + half
			w.put(x, y, z, red if rim else (shine if (x + y * 2) % 19 < 3 else glass))
			if rim:
				w.put(x, y, z - 1, red)
	for x in range(6, 32):                               # the hoop
		var up := 21 - int(pow(absf(x - 18.5) / 12.5, 6.0) * 5.0)
		w.put(x, up, 26, steel)
		w.put(x, up, 27, steel)
	for s: int in [6, 31]:
		w.box(s, 14, 26, s, 17, 27, steel)
	for s: int in [8, 23]:                               # and a hump behind each head
		w.ellipsoid(Vector3(s + 3.5, 14.5, 19.0), Vector3(4.0, 4.5, 8.0), red)
	# two stripes from end to end
	for z in 88:
		for x: int in [14, 15, 16, 21, 22, 23]:
			for y in range(25, 5, -1):
				if w.at(x, y, z) != 0:
					if w.at(x, y, z) == red:
						w.paint(x, y, z, cream)
					break
	# arches with nothing in them but the wheel
	for wz: float in [18.4, 70.4]:
		for z in range(int(wz) - 10, int(wz) + 11):
			for y in range(0, 17):
				var d := Vector2(y + 0.5 - 7.4, z + 0.5 - wz).length()
				for x in 38:
					if absf(x + 0.5 - 19.0) > 12.0:
						if d < 8.4:
							w.erase(x, y, z)
						elif d < 9.5 and w.at(x, y, z) != 0:
							w.put(x, y, z, deep)
	w.box(8, 4, 8, 29, 9, 80, black)                    # and dark behind them
	# below the doors, and an intake in each flank
	for s: int in [0, 1]:
		var x := 37 if s == 0 else 0
		for z in range(30, 60):
			for d in 2:
				w.paint(x - d if s == 0 else x + d, 5, z, black)
				w.paint(x - d if s == 0 else x + d, 4, z, black)
		for z in range(28, 34):
			for y in range(9, 13):
				for d in 3:
					w.paint(x - d if s == 0 else x + d, y, z, black)
		for z: int in [35, 55]:                          # the door, and its handle
			for y in range(6, 15):
				for d in 2:
					w.paint(x - d if s == 0 else x + d, y, z, deep)
		for z in range(37, 41):
			w.paint(x if s == 0 else x, 12, z, chrome)
			w.paint(x - 1 if s == 0 else x + 1, 12, z, chrome)
	# the nose
	w.box(11, 5, 85, 26, 8, 87, black)
	for x in range(12, 26, 2):
		w.put(x, 6, 87, chrome)
	for s: int in [6, 27]:
		w.box(s, 9, 80, s + 4, 11, 84, black)
		w.box(s + 1, 9, 81, s + 3, 11, 85, lamp)
		w.box(s, 6, 84, s + 3, 6, 85, amber)
	# the back: a bar of light, the plate, two pairs of pipes, and a wing
	w.box(4, 11, 0, 33, 12, 1, black)
	w.box(5, 11, 0, 32, 11, 0, tail)
	w.box(15, 7, 0, 22, 9, 0, cream)
	for x: int in [9, 12, 25, 28]:
		w.cyl_z(x + 0.5, 5.5, 1.2, 0, 3, chrome)
	w.box(8, 14, 3, 9, 18, 5, black)
	w.box(28, 14, 3, 29, 18, 5, black)
	w.rbox(3, 19, 0, 34, 20, 7, red)
	w.box(3, 19, 0, 34, 19, 1, black)
	for s: int in [1, 34]:                               # mirrors
		w.rbox(s, 15, 53, s + 2, 17, 56, red)
	return w


static func diesel_truck() -> VoxWriter:
	var w := VoxWriter.new(48, 54, 122)
	var paint := w.col("#d8762c", 0, 0.45, 0.15)
	var deep := w.shade(paint, 0.7)
	var cream := w.col("#f2e6cc", 0, 0.5)
	var black := w.col("#1b1b20", 0, 0.75)
	var steel := w.col("#565a64", 0, 0.5, 0.7)
	var chrome := w.col("#ccd0d8", 0, 0.22, 0.95)
	var glass := w.col("#26384a", 0, 0.12, 0.4)
	var shine := w.col("#4c6a84", 0, 0.12, 0.4)
	var lamp := w.col("#fff4cc", 1.2, 0.3)
	var amber := w.col("#ffa030", 1.1, 0.3)
	var tail := w.col("#ff2a2a", 1.0, 0.3)
	var wood := w.col("#8a6a48", 0, 0.9)
	var plank := w.shade(wood, 0.8)
	w.box(16, 9, 3, 31, 13, 116, black)                      # what it all stands on
	# the engine under its long nose
	w.rbox(8, 13, 88, 39, 30, 116, paint)
	w.box(8, 13, 88, 39, 14, 116, deep)
	w.rbox(11, 30, 88, 36, 32, 112, paint)
	w.box(8, 23, 90, 39, 24, 116, cream)
	for z in range(93, 108, 3):                              # louvres
		for y in range(17, 22):
			w.paint(8, y, z, black)
			w.paint(39, y, z, black)
	# wings over the front wheels
	for z in range(88, 114):
		for y in range(11, 24):
			var d := Vector2(y + 0.5 - 10.5, z + 0.5 - 100.0).length()
			for x: int in [1, 2, 3, 4, 5, 6, 7, 40, 41, 42, 43, 44, 45, 46]:
				if d < 13.2 and d > 11.4:
					w.put(x, y, z, paint)
	# the grille, the bumper, the lamps
	w.box(13, 13, 116, 34, 29, 118, chrome)
	w.box(15, 15, 118, 32, 27, 118, black)
	for x in range(15, 33, 3):
		w.box(x, 15, 118, x, 27, 118, chrome)
	w.rbox(2, 8, 117, 45, 13, 121, chrome)
	w.box(18, 9, 121, 29, 11, 121, cream)
	for s: int in [6, 36]:
		w.rbox(s, 16, 113, s + 5, 21, 118, chrome)
		w.box(s + 1, 17, 118, s + 4, 20, 118, lamp)
	# the cab
	w.rbox(4, 13, 60, 43, 29, 90, paint)
	w.box(4, 13, 60, 43, 15, 90, deep)
	w.box(4, 23, 60, 43, 24, 90, cream)
	for y in range(29, 45):
		var in_ := int((y - 29) * 0.16)
		var front := 90 - int((y - 29) * 0.42)
		w.box(4 + in_, y, 60, 43 - in_, y, front, paint)
		if y > 30 and y < 42:                                   # windows all round
			for x in range(7 + in_, 41 - in_):
				if x < 23 or x > 24:
					w.put(x, y, front, shine if (x + y) % 13 < 3 else glass)
					w.put(x, y, front - 1, glass)
				if x > 11 and x < 36:
					w.put(x, y, 60, glass)
			for z in range(66, front - 5):
				var c := shine if (z + y) % 13 < 3 else glass
				w.put(4 + in_, y, z, c)
				w.put(43 - in_, y, z, c)
	w.box(6, 45, 61, 41, 45, 82, deep)
	for x in range(10, 40, 6):                                  # five lamps along the roof
		w.box(x, 45, 80, x + 2, 46, 82, amber)
	for s: int in [4, 43]:                                       # doors
		for y in range(15, 30):
			w.paint(s, y, 63, deep)
			w.paint(s, y, 86, deep)
		w.box(s, 26, 65, s, 26, 69, chrome)
	for s: int in [0, 44]:                                       # mirrors on arms, and tanks to step up by
		w.box(s if s == 0 else s, 32, 87, s + 3, 38, 88, chrome)
		w.cyl_z(5.0 if s == 0 else 43.0, 10.5, 4.6, 62, 84, chrome)
		w.box(1 if s == 0 else 39, 15, 64, 8 if s == 0 else 46, 15, 82, black)
	for x: int in [5, 42]:                                       # the pipes behind the cab
		w.cyl_y(x + 0.5, 57.5, 2.3, 16, 52, chrome)
		w.cyl_y(x + 0.5, 57.5, 2.6, 24, 36, steel)
		w.cyl_y(x + 0.5, 57.5, 1.2, 52, 53, black)
	# the bed: planks, and sides to stand behind
	w.box(3, 17, 2, 44, 18, 55, steel)
	for x in range(4, 44):
		w.box(x, 19, 3, x, 19, 54, wood if (x / 4) % 2 == 0 else plank)
	for s: int in [2, 44]:
		w.box(s, 18, 2, s + 1, 29, 55, paint)
		w.box(s, 25, 2, s + 1, 26, 55, cream)
		w.box(s, 30, 2, s + 1, 30, 55, steel)
		for z in range(6, 55, 12):
			w.box(s, 18, z, s + 1, 29, z + 1, deep)
	w.box(2, 18, 1, 45, 27, 2, paint)
	w.box(2, 28, 1, 45, 28, 2, steel)
	w.box(2, 18, 55, 45, 34, 56, steel)
	for x in range(8, 40, 6):
		w.erase_box(x, 26, 55, x + 3, 32, 56)
	for s: int in [4, 38]:
		w.box(s, 14, 1, s + 5, 16, 2, tail)
	# arches over the back wheels, and flaps behind them
	for z in range(8, 42):
		for y in range(9, 19):
			var d := Vector2(y + 0.5 - 10.5, z + 0.5 - 26.0).length()
			for x in 48:
				if absf(x + 0.5 - 24.0) > 13.0 and d < 11.6:
					w.erase(x, y, z)
	w.box(2, 6, 11, 9, 16, 11, black)
	w.box(38, 6, 11, 45, 16, 11, black)
	return w


static func motorcycle() -> VoxWriter:
	var w := VoxWriter.new(21, 31, 56)
	var blue := w.col("#2a66cc", 0, 0.3, 0.3)
	var cream := w.col("#f2ead8", 0, 0.4)
	var black := w.col("#191a1e", 0, 0.7)
	var seat := w.col("#3a2a24", 0, 0.9)
	var steel := w.col("#8a8f9a", 0, 0.35, 0.9)
	var fin := w.shade(steel, 0.6)
	var chrome := w.col("#d0d4dc", 0, 0.2, 0.95)
	var lamp := w.col("#fff4cc", 1.3, 0.3)
	var tail := w.col("#ff2a2a", 1.1, 0.3)
	var glass := w.col("#8fb6cc", 0, 0.15, 0.2)
	# the engine and what holds it
	w.box(8, 6, 19, 12, 9, 35, black)
	for y in range(9, 18):
		var c := steel if y % 2 == 0 else fin
		w.box(7, y, 27, 13, y, 34, c)
		w.box(7, y - 1, 19, 13, y - 1, 25, c)
	w.cyl_x(9.5, 23.0, 3.6, 6, 14, steel)
	w.cyl_x(9.5, 23.0, 1.8, 5, 15, chrome)
	for i in 14:                                             # the strut
		w.box(10, 21 - i, 24 - i, 11, 21 - i, 25 - i, black)
	for x: int in [6, 14]:                                   # to the back wheel
		w.box(x, 7, 9, x, 9, 24, black)
	# the tank
	w.ellipsoid(Vector3(10.5, 20.5, 31.5), Vector3(5.0, 4.6, 8.6), blue)
	for z in range(22, 41):
		for y in range(15, 26):
			for x in 21:
				if w.at(x, y, z) == blue and (y == 20 or y == 21):
					w.put(x, y, z, cream)
	w.cyl_y(10.5, 33.5, 1.3, 24, 25, chrome)
	# the seat for two, and the tail
	w.rbox(7, 18, 8, 13, 20, 25, seat)
	w.box(7, 20, 7, 13, 22, 13, seat)
	w.box(8, 16, 5, 12, 18, 22, blue)
	w.box(8, 19, 3, 12, 21, 8, blue)
	w.box(9, 19, 2, 11, 20, 2, tail)
	w.box(9, 13, 2, 11, 16, 2, cream)
	# mudguards
	for z in range(0, 24):
		for y in range(8, 20):
			var d := Vector2(y + 0.5 - 8.5, z + 0.5 - 10.5).length()
			if d >= 9.2 and d < 10.4 and (z < 16 and y > 11):
				w.box(8, y, z, 12, y, z, blue)
	for z in range(36, 56):
		for y in range(12, 20):
			var d := Vector2(y + 0.5 - 8.5, z + 0.5 - 46.5).length()
			if d >= 9.2 and d < 10.4 and z > 38 and z < 53:
				w.box(8, y, z, 12, y, z, blue)
	# the fork, the lamp, the bars
	for i in 18:
		var u := i / 17.0
		var y := int(lerpf(8.0, 25.0, u))
		var z := int(lerpf(46.0, 39.0, u))
		for x: int in [6, 7, 13, 14]:
			w.put(x, y, z, chrome)
			w.put(x, y, z + 1, chrome if u < 0.5 else black)
	w.box(6, 21, 40, 14, 22, 42, black)
	w.ellipsoid(Vector3(10.5, 21.5, 44.0), Vector3(3.4, 3.4, 3.4), chrome)
	w.box(8, 20, 47, 12, 23, 47, lamp)
	w.box(9, 19, 47, 11, 24, 47, lamp)
	w.box(2, 26, 38, 18, 26, 39, chrome)
	w.box(0, 26, 35, 4, 26, 37, black)
	w.box(16, 26, 35, 20, 26, 37, black)
	w.box(8, 25, 39, 12, 27, 41, black)
	w.box(9, 26, 38, 11, 27, 38, cream)
	for x: int in [1, 18]:                                    # mirrors
		w.box(x, 27, 38, x, 28, 38, black)
		w.box(x - 1 if x > 9 else x, 29, 38, x + 1 if x > 9 else x + 1, 30, 38, chrome)
	for y in range(25, 30):                                    # a bit of a windscreen
		w.box(8, y, 43 - (y - 25) / 2, 12, y, 43 - (y - 25) / 2, glass)
	# pipes down one side, and pegs for the feet
	w.box(14, 9, 33, 15, 14, 34, chrome)
	w.box(14, 7, 20, 15, 9, 34, chrome)
	w.cyl_z(15.5, 9.5, 1.9, 2, 20, chrome)
	w.cyl_z(15.5, 9.5, 1.0, 1, 2, black)
	for z: int in [17, 25]:
		w.box(3, 8, z, 6, 8, z + 1, black)
		w.box(14, 6, z, 18, 6, z + 1, black)
	return w
