extends RefCounted
## Places for big outdoor levels, and the land between them (docs/ENGINE.md §10.15, §16.5). Every place is a small level of its own
## (LevelPiece), so it can be turned and put down anywhere; vale() lays out a whole map from a list of them.
## gen_levels.gd makes Larkmoor (30 fighters) and Tarrow Reach (50) with it. Everything follows from the seed.

const G := preload("res://game/tools/gen_levels.gd")
const HOME := ["z", "f", "n", "y", "p", "r"]
const SHED := ["0", "b", "0"]


static func ground(w: int, h: int) -> LevelData:
	var d := LevelData.blank(w, h, 3, "~")
	G.fill(d, 0, 0, w - 1, h - 1, 0, ",")
	d.meta = {"name": "", "mode": "room", "props": []}
	return d


## A house of any size from 5 x 5: doors on the `sides`, `n` places for loot on each floor, and something to stand behind.
## With `up` it has a second floor and has to be 8 wide.
static func cottage(d: LevelData, rng: RandomNumberGenerator, x: int, y: int, w: int, h: int, sides: Array, n := 2, up := false, kind := "", things := HOME) -> void:
	var doors := []
	var keep := {}                          # cells that have to stay free
	for s: String in sides:
		var long := w if s in ["n", "s"] else h
		var o := rng.randi_range(2, long - 3)
		if up and s == "n":
			o = long - 2
		elif up and s == "w":
			o = maxi(o, 3)
		doors.append([s, o])
		var c: Vector2i = {"n": Vector2i(o, 1), "s": Vector2i(o, h - 2), "w": Vector2i(1, o), "e": Vector2i(w - 2, o)}[s]
		for by: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			keep[c + by] = true
	var floors := [[], []]
	for f in (2 if up else 1):
		var spots: Array[Vector2i] = []
		for yy in range(1, h - 1):
			for xx in range(1, w - 1):
				var c := Vector2i(xx, yy)
				var edge := xx == 1 or yy == 1 or xx == w - 2 or yy == h - 2
				if edge and (f == 1 or not keep.has(c)) and not (up and yy <= 2 and xx <= 6):
					spots.append(c)
		var had: Array[Vector2i] = []
		for i in n + 2:
			for tries in 12:
				if spots.is_empty():
					break
				var c := spots[rng.randi() % spots.size()]
				if had.any(func(o: Vector2i) -> bool: return absi(o.x - c.x) + absi(o.y - c.y) < 2):
					continue
				had.append(c)
				(floors[f] as Array).append([c.x, c.y, "O", kind if i == 0 else ""] if i < n else [c.x, c.y, things[rng.randi() % things.size()]])
				break
	G.house(d, x, y, x + w - 1, y + h - 1, doors, floors[0], floors[1])


## A watchtower of two floors with a look-out on top, by ladders.
static func tower(d: LevelData, x: int, y: int, door := "s") -> void:
	for f in 2:
		G.room(d, x, y, x + 5, y + 5, f)
		for i: int in [2, 3]:
			for c: Vector2i in [Vector2i(x + i, y), Vector2i(x + i, y + 5), Vector2i(x, y + i), Vector2i(x + 5, y + i)]:
				if f == 1 or i == 3:
					d.set_ch(c.x, c.y, f, "[")
	var at: Vector2i = {"n": Vector2i(x + 2, y), "s": Vector2i(x + 2, y + 5), "w": Vector2i(x, y + 2), "e": Vector2i(x + 5, y + 2)}[door]
	G.put(d, at.x, at.y, 0, "D", {}, 0 if door in ["n", "s"] else 1)
	G.fill(d, x, y, x + 5, y + 5, 2, ",")
	for i in 6:
		for c: Vector2i in [Vector2i(x + i, y), Vector2i(x + i, y + 5), Vector2i(x, y + i), Vector2i(x + 5, y + i)]:
			d.set_ch(c.x, c.y, 2, "=")
	d.set_ch(x + 1, y + 1, 0, "|")
	d.set_ch(x + 1, y + 1, 1, "_")
	d.set_ch(x + 4, y + 4, 1, "|")
	d.set_ch(x + 4, y + 4, 2, "_")
	G.loot(d, x + 4, y + 1, 1)
	G.loot(d, x + 2, y + 2, 2, "rich")


## A goods wagon or a container, with a way up onto it on one side.
static func box_car(d: LevelData, x: int, y: int, long: int, climb := false) -> void:
	G.fill(d, x, y, x + long - 1, y + 1, 0, "#")
	if climb:
		G.fill(d, x, y, x + long - 1, y + 1, 1, ",")
		G.ramp(d, x - 2, y, 0, ">")
		G.loot(d, x + long - 1, y + 1, 1)


static func pieces(kind: String, rng: RandomNumberGenerator) -> LevelData:
	match kind:
		"village":
			var d := ground(32, 22)
			for i in 3:
				cottage(d, rng, 1 + i * 11, 1, 8, 7, ["s"] if i != 1 else ["s", "e"], 2, i != 1)
				cottage(d, rng, 2 + i * 10, 14, 7, 7, ["n"] if i != 2 else ["n", "w"], 2)
			for c: Vector2i in [Vector2i(10, 10), Vector2i(20, 11), Vector2i(27, 9), Vector2i(4, 11)]:
				d.set_ch(c.x, c.y, 0, "=")
			G.loot(d, 15, 10)
			return d
		"town":
			var d := ground(46, 46)
			for by in 3:
				for bx in 3:
					var x := 2 + bx * 15
					var y := 2 + by * 15
					if bx == 1 and by == 1:                 # the square, with a pool
						G.fill(d, x + 4, y + 4, x + 7, y + 7, 0, "'")
						for c: Vector2i in [Vector2i(x + 1, y + 1), Vector2i(x + 10, y + 1), Vector2i(x + 1, y + 10), Vector2i(x + 10, y + 10), Vector2i(x + 5, y + 2), Vector2i(x + 6, y + 9)]:
							d.set_ch(c.x, c.y, 0, "=")
						G.loot(d, x + 2, y + 5)
						G.loot(d, x + 9, y + 6)
						continue
					cottage(d, rng, x, y, 12, 8 if (bx + by) % 2 else 11, [["s", "e"], ["n", "w"], ["w", "s"], ["e", "n"]][(bx + by * 3) % 4], 2, true, "rich" if bx == 2 and by == 0 else "")
					if (bx + by) % 2:
						G.loot(d, x + 3 + bx, y + 10)
						d.set_ch(x + 8, y + 9, 0, "0")
			return d
		"airfield":
			var d := ground(66, 28)
			for i in 3:
				var x := 2 + i * 16
				cottage(d, rng, x, 1, 14, 9, ["w"], 3, false, "guns" if i == 1 else "", SHED)
				G.fill(d, x + 4, 9, x + 8, 9, 0, ".")               # the doors are open
				G.fill(d, x + 4, 8, x + 8, 8, 0, ".")
			tower(d, 52, 3, "s")
			cottage(d, rng, 59, 13, 6, 6, ["w"], 2)
			for x: float in [38.0, 100.0, 160.0]:
				G.prop(d, "road", x, 66.0, 0.0, 0.03)
			for r: Array in [[8, 14], [24, 13], [41, 14], [53, 18], [16, 26], [36, 26], [56, 25]]:
				d.set_ch(r[0], r[1], 0, "0")
				if int(r[0]) % 3 != 2:
					G.loot(d, int(r[0]) + 1, r[1])
			for c: Vector2i in [Vector2i(47, 12), Vector2i(48, 12), Vector2i(20, 12)]:
				d.set_ch(c.x, c.y, 0, "x")
			return d
		"castle":
			var d := ground(34, 34)
			for i in 34:
				for t in 2:
					for c: Vector2i in [Vector2i(i, t), Vector2i(i, 33 - t), Vector2i(t, i), Vector2i(33 - t, i)]:
						d.set_ch(c.x, c.y, 0, "#")
						d.set_ch(c.x, c.y, 1, "=" if t == 0 and i % 3 != 1 else ",")
			for x in range(15, 18):
				for y: int in [0, 1, 32, 33]:
					d.set_ch(x, y, 0, ",")
			for c: Vector2i in [Vector2i(33, 20), Vector2i(32, 20)]:              # somebody has been here with a cart full of powder
				d.set_ch(c.x, c.y, 0, ",")
			G.ramp(d, 3, 8, 0, "<")
			G.ramp(d, 30, 26, 0, ">")
			G.ramp(d, 24, 3, 0, "^")
			cottage(d, rng, 10, 11, 13, 11, ["s", "e"], 3, true, "rich")
			cottage(d, rng, 4, 23, 7, 7, ["e"], 2, false, "guns", SHED)
			cottage(d, rng, 25, 5, 5, 6, ["s"], 2)
			for c: Array in [[1, 1, 1, ""], [32, 32, 1, "guns"], [32, 1, 1, ""], [6, 14, 0, ""], [27, 28, 0, ""]]:
				G.loot(d, c[0], c[1], c[2], c[3])
			for c: Vector2i in [Vector2i(14, 5), Vector2i(18, 7), Vector2i(26, 16), Vector2i(14, 26), Vector2i(19, 28), Vector2i(6, 17)]:
				d.set_ch(c.x, c.y, 0, "=")
			return d
		"harbour":
			var d := ground(38, 26)
			G.fill(d, 0, 13, 37, 25, 0, "/")
			G.fill(d, 0, 13, 37, 13, 0, "'")
			cottage(d, rng, 2, 1, 15, 8, ["s", "e"], 3, true, "guns", SHED)
			cottage(d, rng, 29, 2, 8, 7, ["w", "s"], 2, true)
			G.fill(d, 18, 13, 20, 23, 0, ",")
			G.fill(d, 13, 18, 24, 24, 0, ",")
			cottage(d, rng, 15, 19, 5, 5, ["e"], 2, false, "rich")
			G.fill(d, 30, 13, 31, 20, 0, ",")
			box_car(d, 21, 2, 5)
			box_car(d, 23, 6, 4, false)
			for c: Vector2i in [Vector2i(5, 11), Vector2i(12, 11), Vector2i(26, 11), Vector2i(34, 11), Vector2i(22, 21), Vector2i(19, 16)]:
				d.set_ch(c.x, c.y, 0, "0")
			for c: Vector2i in [Vector2i(9, 11), Vector2i(24, 22), Vector2i(31, 19), Vector2i(20, 5)]:
				G.loot(d, c.x, c.y)
			return d
		"power":
			var d := ground(40, 28)
			for i in 3:
				var mid := Vector2(6.5 + i * 13.0, 7.5)
				for y in 16:
					for x in range(int(mid.x) - 7, int(mid.x) + 8):
						var dist := Vector2(x, y).distance_to(mid)
						if dist < 6.4 and dist >= 4.9 and x >= 0 and x < 40:
							d.set_ch(x, y, 0, "#")
							d.set_ch(x, y, 1, "#")
				G.fill(d, int(mid.x), 11, int(mid.x) + 1, 14, 0, ",")            # a way in, tall and dark
				G.loot(d, int(mid.x), 6, 0, "rich" if i == 1 else "")
				G.loot(d, int(mid.x) + 2, 9)
				d.set_ch(int(mid.x) - 2, 7, 0, "0")
			cottage(d, rng, 4, 18, 18, 9, ["n", "e", "w"], 3, true, "guns", SHED)
			cottage(d, rng, 28, 18, 8, 8, ["n", "w"], 2, true)
			G.loot(d, 25, 25)
			return d
		"scrapyard":
			var d := ground(32, 30)
			for by in 5:
				for bx in 4:
					var x := 2 + bx * 8 + rng.randi_range(0, 1)
					var y := 2 + by * 6 + rng.randi_range(0, 1)
					match rng.randi() % 4:
						0, 1:
							box_car(d, x + (2 if by == 2 else 0), y, 5 if by != 2 else 3, by == 2)
						2:
							G.fill(d, x, y, x + 3, y, 0, "0")
							d.set_ch(x, y + 1, 0, "0")
						_:
							G.fill(d, x + 1, y, x + 1, y + 3, 0, "0")
					if (bx + by) % 2 == 0:
						G.loot(d, x + 2, y + 4 if y + 4 < 30 else y + 3, 0, "rich" if bx == 2 and by == 2 else "")
			cottage(d, rng, 25, 24, 6, 6, ["n"], 2)
			return d
		"manor":
			var d := ground(38, 34)
			cottage(d, rng, 10, 2, 18, 10, ["s", "e", "w"], 4, true, "rich")
			for r: Array in [[4, 15, 33, 31], [9, 19, 28, 28]]:
				for i in range(int(r[0]), int(r[2]) + 1):
					for y: int in [r[1], r[3]]:
						if i % 8 > 1:
							d.set_ch(i, y, 0, "=")
				for i in range(int(r[1]), int(r[3]) + 1):
					for x: int in [r[0], r[2]]:
						if i % 7 > 1:
							d.set_ch(x, i, 0, "=")
			G.fill(d, 17, 22, 20, 25, 0, "'")
			cottage(d, rng, 1, 3, 6, 6, ["e"], 2, false, "guns", SHED)
			for c: Vector2i in [Vector2i(13, 23), Vector2i(24, 24), Vector2i(6, 17), Vector2i(31, 29), Vector2i(33, 6)]:
				G.loot(d, c.x, c.y)
			return d
		"camp":
			var d := ground(24, 24)
			for r: Array in [[2, 2, "s"], [16, 3, "s"], [2, 16, "n"], [17, 16, "w"]]:
				cottage(d, rng, r[0], r[1], 5, 5, [r[2]], 2, false, "guns" if r[0] == 16 else "", SHED)
			G.prop(d, "campfire", 36.0, 36.0)
			for c: Vector2i in [Vector2i(9, 10), Vector2i(14, 9), Vector2i(10, 15), Vector2i(15, 14), Vector2i(11, 3), Vector2i(12, 21)]:
				d.set_ch(c.x, c.y, 0, "=")
			G.loot(d, 12, 9)
			G.loot(d, 9, 13)
			return d
		"orchard":
			var d := ground(34, 26)
			for y in range(3, 24, 4):
				for x in range(3, 24, 3):
					G.prop(d, "tree", x * 3.0, y * 3.0, float(rng.randi_range(0, 359)))
			cottage(d, rng, 25, 3, 8, 8, ["w", "s"], 2, true)
			cottage(d, rng, 26, 16, 7, 7, ["w"], 2, false, "guns", SHED)
			for c: Vector2i in [Vector2i(6, 8), Vector2i(15, 12), Vector2i(20, 20), Vector2i(4, 19)]:
				G.loot(d, c.x, c.y)
			return d
		"lookout":
			var d := ground(18, 18)
			G.fill(d, 2, 3, 15, 14, 0, "#")
			G.fill(d, 2, 3, 15, 14, 1, ",")
			for c: Vector2i in [Vector2i(2, 3), Vector2i(15, 3), Vector2i(2, 14), Vector2i(15, 14), Vector2i(3, 3), Vector2i(14, 14)]:
				d.set_ch(c.x, c.y, 0, ",")
				d.set_ch(c.x, c.y, 1, "~")
			G.ramp(d, 0, 8, 0, ">")
			G.ramp(d, 9, 16, 0, "^")
			G.room(d, 6, 5, 11, 10, 1)
			for c: Vector2i in [Vector2i(8, 5), Vector2i(6, 7), Vector2i(11, 8)]:
				d.set_ch(c.x, c.y, 1, "[")
			G.put(d, 9, 10, 1, "D")
			G.loot(d, 7, 6, 1, "rich")
			G.loot(d, 10, 9, 1)
			G.loot(d, 13, 6, 1)
			for c: Vector2i in [Vector2i(4, 5), Vector2i(12, 12), Vector2i(4, 11)]:
				d.set_ch(c.x, c.y, 1, "=")
			return d
	# the rest is Harrow Vale's
	var r: Array = {"depot": [78, 9, 106, 31], "pit": [86, 44, 104, 64], "farm": [8, 8, 35, 31], "station": [43, 5, 69, 19], "works": [44, 82, 68, 101],
		"row": [77, 77, 104, 97], "fort": [6, 43, 27, 61], "chapel": [33, 33, 43, 43]}[kind]
	var p := LevelPiece.take(G._harrow_vale(), Vector3i(r[0], r[1], 0), Vector3i(r[2], r[3], 2))
	for t: String in ["props", "areas"]:
		p.meta.erase(t)
	for c in p.find_all("S"):
		p.set_ch(c.x, c.y, c.z, ",")
	return p


# ------------------------------------------------------------------ the land

## {n: cells a side, name, id, theme, fighters, seed, lakes: [[x, y, rx, ry]], river: where it crosses (0 to 1; none without),
## places: [[kind, id, name, x, y (its middle), quarter turns]], knolls, huts, crates, hedges, woods, trees: how many}
static func vale(o: Dictionary) -> LevelData:
	var n: int = o.n
	var rng := RandomNumberGenerator.new()
	rng.seed = o.seed
	var d := LevelData.blank(n, n, 3, "~")
	G.fill(d, 0, 0, n - 1, n - 1, 0, ",")
	for i in n:                                 # a stone wall round it all; nobody gets over (fence)
		for c: Vector2i in [Vector2i(i, 0), Vector2i(i, n - 1), Vector2i(0, i), Vector2i(n - 1, i)]:
			d.set_ch(c.x, c.y, 0, "=")
	var had := PackedByteArray()                # what is taken
	had.resize(n * n)
	d.meta = {"name": o.name, "id": o.id, "mode": "arena", "modes": ["royale", "royale_pairs"], "themes": [o.theme, o.theme, o.theme], "ground": true, "fence": true, "roof_default": false,
		"no_fall_damage": true, "reflex": false, "auto_lights": false, "max_players": o.fighters, "props": [], "areas": []}
	if o.has("royale"):
		d.meta["royale"] = o.royale
	if o.has("river"):
		_river(d, had, float(o.river), rng)
	for l: Array in o.get("lakes", []):
		_lake(d, had, l)
	for r: Array in o.places:
		var p := pieces(r[0], rng)
		p = LevelPiece.turned(p, int(r[5]))
		var a := Vector2i(int(r[3]) - p.width / 2, int(r[4]) - p.height / 2)
		LevelPiece.place(d, p, Vector3i(a.x, a.y, 0))
		_take(had, n, a.x, a.y, p.width, p.height, 2)
		d.meta.areas.append({"id": r[1], "name": r[2], "rect": [a.x, a.y, a.x + p.width - 1, a.y + p.height - 1], "storey": -1, "sleep": false, "checkpoint": false})
	_roads(d, had, n)
	for i in int(o.knolls):
		var at := _room_for(had, n, rng, 14, 12)
		if at.x > 0:
			_knoll(d, rng, at.x, at.y)
			_take(had, n, at.x, at.y, 14, 12, 1)
	for i in int(o.huts):
		var w := rng.randi_range(5, 7)
		var at := _room_for(had, n, rng, w + 4, w + 4)
		if at.x > 0:
			cottage(d, rng, at.x + 2, at.y + 2, w, w, [["n", "e", "s", "w"][rng.randi() % 4]], 2, false, "guns" if i % 6 == 0 else "", HOME if i % 3 else SHED)
			_take(had, n, at.x, at.y, w + 4, w + 4, 2)
	for i in int(o.crates):
		var at := _room_for(had, n, rng, 4, 3)
		if at.x > 0:
			G.loot(d, at.x + 1, at.y + 1)
			d.set_ch(at.x + 2, at.y + 1, 0, ["0", "=", "b"][i % 3])
			_take(had, n, at.x, at.y, 4, 3, 5)
	for i in int(o.hedges):                     # low walls out in the fields: something to crouch behind
		var long := rng.randi_range(3, 7)
		var flat := rng.randf() < 0.5
		var at := _room_for(had, n, rng, long + 2 if flat else 5, 5 if flat else long + 2)
		if at.x > 0:
			for k in long:
				d.set_ch(at.x + 1 + (k if flat else 1), at.y + 1 + (1 if flat else k), 0, "=")
			if i % 3 == 0:                          # with a corner
				d.set_ch(at.x + 1 + (0 if flat else 2), at.y + 1 + (2 if flat else 0), 0, "=")
			_take(had, n, at.x, at.y, long + 2 if flat else 5, 5 if flat else long + 2, 2)
	_starts(d, had, n, int(o.fighters))
	_trees(d, had, n, rng, int(o.woods), int(o.trees), o.get("green", ["tree", "tree", "tree", "tree", "rock"]))
	Wilds.park(d, int(o.seed))
	return d


static func _take(had: PackedByteArray, n: int, x: int, y: int, w: int, h: int, more: int) -> void:
	for yy in range(maxi(y - more, 0), mini(y + h + more, n)):
		for xx in range(maxi(x - more, 0), mini(x + w + more, n)):
			had[yy * n + xx] = 1


static func _room_for(had: PackedByteArray, n: int, rng: RandomNumberGenerator, w: int, h: int) -> Vector2i:
	for tries in 60:
		var x := rng.randi_range(4, n - w - 5)
		var y := rng.randi_range(4, n - h - 5)
		var free := true
		for yy in range(y, y + h):
			for xx in range(x, x + w):
				free = free and had[yy * n + xx] == 0
		if free:
			return Vector2i(x, y)
	return Vector2i(-1, -1)


static func _lake(d: LevelData, had: PackedByteArray, l: Array) -> void:
	for y in range(int(l[1] - l[3]) - 1, int(l[1] + l[3]) + 2):
		for x in range(int(l[0] - l[2]) - 1, int(l[0] + l[2]) + 2):
			var way := atan2(y - float(l[1]), x - float(l[0]))
			var k := Vector2((x - float(l[0])) / float(l[2]), (y - float(l[1])) / float(l[3])).length() * (1.0 + 0.09 * sin(way * 3.0 + float(l[0])) + 0.06 * sin(way * 5.0 + float(l[1])))
			if k <= 1.0 and d.inside(x, y, 0):
				d.set_ch(x, y, 0, "/" if k < 0.84 else "'")
				had[y * d.width + x] = 1


## From north to south, with a ford every so often.
static func _river(d: LevelData, had: PackedByteArray, across: float, rng: RandomNumberGenerator) -> void:
	var off := rng.randf() * TAU
	for y in range(1, d.height - 1):
		var mid := d.width * across + sin(y * 0.032 + off) * 17.0 + sin(y * 0.085) * 4.0
		for x in range(int(mid) - 4, int(mid) + 6):
			var r := absf(x - mid)
			if r < 3.4:
				d.set_ch(x, y, 0, "/" if r < 1.9 and y % 34 > 7 else "'")
				had[y * d.width + x] = 1


## Something to stand on: brick grown over, with a way up on two sides.
static func _knoll(d: LevelData, rng: RandomNumberGenerator, x: int, y: int) -> void:
	for yy in range(2, 10):
		for xx in range(3, 11):
			if (xx in [3, 10]) and (yy in [2, 9]):
				continue
			d.set_ch(x + xx, y + yy, 0, "#")
			d.set_ch(x + xx, y + yy, 1, ",")
	G.ramp(d, x + 1, y + 5, 0, ">")
	if rng.randf() < 0.6:
		G.ramp(d, x + 12, y + 6, 0, "<")
	else:
		G.ramp(d, x + 6, y + 11, 0, "^")
	G.loot(d, x + 6, y + 4, 1, "" if rng.randf() < 0.8 else "rich")
	for c: Vector2i in [Vector2i(5, 3), Vector2i(8, 7), Vector2i(8, 3)]:
		d.set_ch(x + c.x, y + c.y, 1, "=")


## Three each way, wherever ten cells in a row are free: that's how long the prop is.
static func _roads(d: LevelData, had: PackedByteArray, n: int) -> void:
	for line: int in [n / 4, n / 2, n * 3 / 4]:
		for across in 2:
			var i := 3
			while i + 10 < n - 3:
				var free := true
				for k in 10:
					for w in 3:
						var c := Vector2i(i + k, line + w - 1) if across == 0 else Vector2i(line + w - 1, i + k)
						free = free and had[c.y * n + c.x] == 0
				if not free:
					i += 1
					continue
				G.prop(d, "road", (i + 5) * 3.0 if across == 0 else (line + 0.5) * 3.0, (line + 0.5) * 3.0 if across == 0 else (i + 5) * 3.0, 0.0 if across == 0 else 90.0, 0.02 if across == 0 else 0.025)
				_take(had, n, i if across == 0 else line - 1, line - 1 if across == 0 else i, 10 if across == 0 else 3, 3 if across == 0 else 10, 0)
				i += 10


## Without an airship they start all round the middle.
static func _starts(d: LevelData, had: PackedByteArray, n: int, count: int) -> void:
	var mid := Vector2(n, n) * 0.5
	for i in count:
		for tries in 200:
			var at := mid + Vector2.from_angle(i * TAU / count + tries * 0.011) * n * ((0.43 if i % 2 else 0.33) - tries % 10 * 0.012)
			var c := Vector2i(at)
			if had[c.y * n + c.x] == 0 and d.ch(c.x, c.y, 0) == ",":
				G.put(d, c.x, c.y, 0, "S", {}, int(round(fposmod(i * 4.0 / count - 1.0, 4.0))) % 4)
				break


## At the corners of cells, where nobody has to walk. Four in five stand in a wood.
static func _trees(d: LevelData, had: PackedByteArray, n: int, rng: RandomNumberGenerator, woods: int, trees: int, green: Array) -> void:
	var mids := []
	for i in woods:
		mids.append([rng.randi_range(12, n - 12), rng.randi_range(12, n - 12), rng.randi_range(6, 13)])
	var there := {}
	for p: Dictionary in d.meta.props:
		if p.has("prop") and p.prop != "road":
			there[Vector2i(roundi(float(p.pos[0]) / 3.0), roundi(float(p.pos[2]) / 3.0))] = true
	for i in trees:
		var at := Vector2i(rng.randi_range(3, n - 3), rng.randi_range(3, n - 3))
		if i % 5 < 4:
			var w: Array = mids[rng.randi() % mids.size()]
			var o := Vector2.from_angle(rng.randf() * TAU) * float(w[2]) * sqrt(rng.randf())
			at = Vector2i(int(w[0] + o.x), int(w[1] + o.y))
		var free := at.x > 2 and at.y > 2 and at.x < n - 2 and at.y < n - 2 and not there.has(at)
		for y in range(at.y - 1, at.y + 1):
			for x in range(at.x - 1, at.x + 1):
				free = free and d.ch(x, y, 0) == ","
		for by: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			free = free and not there.has(at + by)
		if free and not _on_road(d, at):
			there[at] = true
			G.prop(d, green[rng.randi() % green.size()], at.x * 3.0, at.y * 3.0, float(rng.randi_range(0, 359)))


static func _on_road(d: LevelData, at: Vector2i) -> bool:
	for p: Dictionary in d.meta.props:
		if p.get("prop", "") != "road":
			continue
		var off := Vector2(at.x * 3.0 - float(p.pos[0]), at.y * 3.0 - float(p.pos[2]))
		if float(p.yaw) == 90.0:
			off = Vector2(off.y, off.x)
		if absf(off.x) < 17.0 and absf(off.y) < 5.0:
			return true
	return false
