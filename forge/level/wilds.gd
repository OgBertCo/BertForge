class_name Wilds
extends RefCounted
## Makes big maps out in the open, for battle royales above all (BERT-FORGE §10.17): mountains and lakes, woods and
## heaths, hamlets and camps with roads between them, and something to find everywhere. In the voxel style or in Chibi no
## Americano, for 16, 30 or 50. It comes out as an ordinary level: to play as it is, or to go on with in the level editor.
##   Wilds.make({"players": 50, "style": "americano", "relief": "mountains", "seed": 7})
## The same options make the same map on every machine. Whoever wants more say names the shapes, lakes, looks and places
## themselves, as the sample does for its own (game/tools/gen_levels.gd).

const SIZES := {16: 110, 30: 220, 50: 330}                 # players -> cells a side
const RELIEFS := {
	"flat": {"name": "Flat", "rough": [1.0, 30.0], "hills": 0, "peaks": 0},
	"hills": {"name": "Hills", "rough": [3.0, 26.0], "hills": 7, "peaks": 0},
	"mountains": {"name": "Hills and mountains", "rough": [3.0, 26.0], "hills": 5, "peaks": 1},
}
const STYLES := {"voxel": "Voxels", "americano": "Chibi no Americano"}
## What a map can be made of. "look": the ground (Land.LOOKS); "grows": what stands there -> how common, of the props that
## the game has; "thick": how many to a hundred cells. A game's own: BIOMES in its themes table.
const BIOMES := {
	"meadow": {"name": "Meadow", "look": "grass", "grows": {"tree": 5, "bush": 3, "rock": 1}, "thick": 1.3, "walls": ["countryside"]},
	"forest": {"name": "Forest", "look": "forest", "grows": {"tree": 5, "fir": 6, "bush": 2, "rock": 1}, "thick": 24.0, "walls": ["timber"]},
	"heath": {"name": "Heath", "look": "heath", "grows": {"fir": 3, "bush": 3, "rock": 3}, "thick": 2.0, "walls": ["moorland"]},
	"dry": {"name": "Drylands", "look": "dry", "grows": {"cactus": 4, "sagebrush": 6, "red_rock": 3}, "thick": 2.6, "walls": ["adobe", "drylands"]},
	"snow": {"name": "Snow", "look": "snow", "grows": {"pine": 6, "rock": 1}, "thick": 6.0, "walls": ["timber"]},
	"rock": {"name": "Bare rock", "look": "rock", "grows": {"rock": 5, "fir": 1}, "thick": 1.8, "walls": ["moorland"]},
	"sand": {"name": "Sand", "look": "sand", "grows": {}, "thick": 0.0, "walls": ["adobe", "drylands"]},
}
const NAMES := ["Alder", "Birch", "Crane", "Dunmore", "Ember", "Fallow", "Gorse", "Hazel", "Ivel", "Jackdaw", "Kestrel", "Linden", "Marrow", "Nettle", "Otter", "Pike",
	"Quarry", "Rowan", "Sedge", "Thistle", "Umber", "Vesper", "Wicker", "Yarrow"]
const YARDS := {"compound": "gravel", "depot": "gravel", "town": "gravel", "camp": "dirt"}          # what's underfoot there, and what else its walls can be
const WALLS := {"compound": ["bunker"], "depot": ["bunker"], "outpost": ["bunker"]}
const PLACES := {                                           # kind -> its size, and what it's called after its name
	"hamlet": [28, 22, "Hamlet"], "farm": [28, 22, "Farm"], "depot": [32, 24, "Depot"], "camp": [20, 18, "Camp"], "outpost": [14, 12, "Outpost"],
	"compound": [44, 34, "Base"], "town": [44, 44, "Town"], "ruin": [18, 16, "Ruins"],
}
const FLAT := ["depot", "compound", "town", "ruin", "outpost"]          # these want level ground in one piece; at the others every house has its own


# ------------------------------------------------------------------ a whole map

## {players or n, seed, style, relief, theme, name, id, biomes: [..]; or in place of what it would think of itself:
##  shapes, rough, lakes: [[x, y, rx, ry, how high]], looks, places: [{kind or piece, name, at: [x, y], turn, flat}],
##  roads (true: it finds them), huts, crates, fences, thick (trees: 1 is what the biomes say), vehicles (how many), royale}
static func make(o: Dictionary) -> LevelData:
	var players := int(o.get("players", 16))
	var n := int(o.get("n", SIZES.get(players, clampi(int(sqrt(players) * 46.0), 100, 340))))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(o.get("seed", 1)) * 7919 + players
	var relief: Dictionary = RELIEFS.get(str(o.get("relief", "mountains")), RELIEFS.mountains)
	var d := LevelData.blank(n, n, 3, "~")
	fill(d, 0, 0, n - 1, n - 1, 0, ",")
	for i in n:
		for c: Vector2i in [Vector2i(i, 0), Vector2i(i, n - 1), Vector2i(0, i), Vector2i(n - 1, i)]:
			d.set_ch(c.x, c.y, 0, "=")
			if c.x in [0, n - 1] and i > 0 and i < n - 1:
				d.set_rot(c.x, c.y, 0, 1)
	var theme := str(o.get("theme", _theme()))
	d.meta = {"name": o.get("name", "%s %s" % [NAMES[rng.randi() % NAMES.size()], ["Reach", "Vale", "Holm", "Moor"][rng.randi() % 4]]), "id": o.get("id", "wilds"), "mode": "arena",
		"modes": ["royale", "royale_pairs"], "themes": [theme, theme, theme], "ground": true, "fence": true, "roof_default": false, "no_fall_damage": true, "reflex": false,
		"auto_lights": false, "max_players": players, "props": [], "areas": [], "land": {}}
	if str(o.get("style", "voxel")) == "americano":
		d.meta["look"] = "americano"
	d.meta["royale"] = _rules(n).merged(o.get("royale", {}), true)
	var far: Dictionary = Registry.theme(theme).get("env", {})          # what's below the horizon, seen from up in the air
	d.meta["env"] = {"ground": "#" + Color(far.get("sky_horizon", "#b4c8dc")).lerp(Land.tint(str(o.get("horizon", "grass"))), 0.45).to_html(false)}
	var had := PackedByteArray()                # what is taken
	had.resize(n * n)
	var plan := _plan(o, n, relief, rng)
	var land: Dictionary = d.meta.land
	land.merge({"seed": int(o.get("seed", 1)), "rough": plan.rough, "shapes": plan.shapes, "looks": plan.looks, "flat": [], "roads": []})
	for l: Array in plan.lakes:
		_lake(d, had, l)
	var spots := []                             # the middle of every place, for the roads
	for p: Dictionary in plan.places:
		var piece: LevelData = p.piece if p.get("piece") is LevelData else blueprint(str(p.kind), rng)
		piece = LevelPiece.turned(piece, int(p.get("turn", 0)))
		var a := Vector2i(int(p.at[0]) - piece.width / 2, int(p.at[1]) - piece.height / 2)
		LevelPiece.place(d, piece, Vector3i(a.x, a.y, 0))
		_take(had, n, a.x, a.y, piece.width, piece.height, 1)
		var r := [a.x, a.y, a.x + piece.width - 1, a.y + piece.height - 1]
		if p.get("flat", FLAT.has(str(p.get("kind", "")))) == true:
			land.flat.append(r)
		var yard := str(p.get("yard", YARDS.get(str(p.get("kind", "")), "")))
		if yard != "":
			land.looks.append({"look": yard, "rect": r})
		var id := str(p.name).to_snake_case()
		d.meta.areas.append({"id": id, "name": p.name, "rect": r, "storey": -1, "sleep": false, "checkpoint": false})
		spots.append(Rect2i(a, Vector2i(piece.width, piece.height)))
	if o.get("roads", true) is Array:
		land.roads = o.roads
	elif o.get("roads", true) == true:
		_find_roads(d, had, spots, rng)
	var lie := Land.new(d, land)
	for i in lie.road.size():
		if lie.road[i]:
			had[i] = 1
	d.meta["walls"] = []
	for i in plan.places.size():                 # built of what there is thereabouts
		var p: Dictionary = plan.places[i]
		var r: Array = d.meta.areas[i].rect
		_built_of(d, lie, Rect2i(r[0], r[1], r[2] - r[0] + 1, r[3] - r[1] + 1), str(p.get("walls", "")), WALLS.get(str(p.get("kind", "")), []))
	var size := float(n * n) / 1000.0
	for i in int(o.get("huts", size * 0.55)):
		var w := rng.randi_range(5, 7)
		var at := _room_for(had, lie, rng, w + 4, w + 4)
		if at.x > 0:
			house(d, rng, at.x + 2, at.y + 2, w, w, [["n", "e", "s", "w"][rng.randi() % 4]], 2, false, "guns" if i % 6 == 0 else "")
			_take(had, n, at.x, at.y, w + 4, w + 4, 2)
			_built_of(d, lie, Rect2i(at.x + 2, at.y + 2, w, w), "", [])
	for i in int(o.get("crates", size * 0.7)):
		var at := _room_for(had, lie, rng, 4, 3)
		if at.x > 0:
			loot(d, at.x + 1, at.y + 1)
			d.set_ch(at.x + 2, at.y + 1, 0, _crate() if i % 3 else "=")
			_take(had, n, at.x, at.y, 4, 3, 5)
	for i in int(o.get("fences", size * 1.2)):          # something to crouch behind
		var long := rng.randi_range(3, 7)
		var flat := rng.randf() < 0.5
		var at := _room_for(had, lie, rng, long + 2 if flat else 5, 5 if flat else long + 2)
		if at.x > 0:
			for k in long:
				d.set_ch(at.x + 1 + (k if flat else 1), at.y + 1 + (1 if flat else k), 0, "=")
				if not flat:
					d.set_rot(at.x + 2, at.y + 1 + k, 0, 1)
			_take(had, n, at.x, at.y, long + 2 if flat else 5, 5 if flat else long + 2, 2)
	_starts(d, had, lie, players)
	_grow(d, had, lie, rng, float(o.get("thick", 1.0)), plan.tops)
	park(d, int(o.get("seed", 1)), int(o.get("vehicles", -1)))
	return d


## Puts so many vehicles on a level's ground: beside the places people go to, and along the roads. -1: as many as it has room
## for them to be worth it. What there is of each goes by its "common"; one with "road": true is only left by a road.
static func park(d: LevelData, seed_: int, count := -1) -> void:
	var kinds := {}
	for id: String in Registry.vehicles:
		if float(Registry.vehicles[id].get("common", 0.0)) > 0.0:
			kinds[id] = float(Registry.vehicles[id].common)
	if count == 0 or kinds.is_empty():
		return
	if count < 0:
		count = maxi(int(d.width / 16.0 - 1.5), 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ * 31 + 7
	var lie := Land.new(d, d.meta.land) if d.meta.get("land") is Dictionary else null
	var roads := lie != null and lie.road.has(1)
	var left := {}                                  # they take turns, or three of a kind stand about and none of another
	for p: Dictionary in DriveMap.new(d, lie).parking(rng, count):
		if left.is_empty():
			for id: String in kinds:
				left[id] = kinds[id]
		var could := left.duplicate()
		for id: String in left:
			if roads and int(p.road) > 3 and Registry.vehicles[id].get("road", false) == true:
				could.erase(id)
		var id := RoyaleGame._one_of(could if not could.is_empty() else kinds, rng.randf(), false)
		if left.has(id):
			left[id] = float(left[id]) * 0.4
			if left.values().max() < kinds.values().max() * 0.3:
				left.clear()
		d.meta.props.append({"prop": id, "pos": [p.at.x * 3.0 + 1.5, 0.0, p.at.y * 3.0 + 1.5], "yaw": snappedf(float(p.yaw), 1.0)})


## The theme for some walls: the one asked for, or the first of these, or of its biome's, that the game has.
static func _built_of(d: LevelData, lie: Land, r: Rect2i, asked: String, rather: Array) -> void:
	var mid := r.position + Vector2i(-1, -1)
	var here := lie.looks[lie.look[clampi(mid.y, 0, d.height) * lie.row + clampi(mid.x, 0, d.width)]]
	var could := [asked] + rather
	for id: String in every_biome():
		if biome(id).look == here:
			could.append_array(biome(id).get("walls", []))
	for id: String in could:
		if Registry.themes.has(id):
			if id != d.theme_for(0):
				d.meta.walls.append({"rect": [r.position.x, r.position.y, r.end.x - 1, r.end.y - 1], "theme": id})
			return


## The walls and the light: the first theme that is made for outdoors.
static func _theme() -> String:
	for id: String in Registry.themes:
		if (Registry.themes[id] as Dictionary).has("ground"):
			return id
	return Registry.default_theme


## The bigger the map, the longer everything takes.
static func _rules(n: int) -> Dictionary:
	var k := clampf((n - 110) / 220.0, 0.0, 1.0)
	var out := {"flight": roundf(lerpf(26.0, 54.0, k)), "height": roundf(lerpf(110.0, 175.0, k)), "spare": snappedf(lerpf(0.5, 0.25, k), 0.01), "stages": []}
	for s: Array in [[85, 130, 45, 80, 0.62, 0.56, 2], [40, 70, 35, 60, 0.38, 0.33, 3], [30, 45, 30, 45, 0.21, 0.17, 5], [25, 30, 25, 35, 0.1, 0.07, 8], [18, 20, 30, 30, 0.0, 0.0, 12]]:
		out.stages.append({"wait": roundi(lerpf(s[0], s[1], k)), "close": roundi(lerpf(s[2], s[3], k)), "size": snappedf(lerpf(s[4], s[5], k), 0.01), "hurt": s[6]})
	return out


## Where the mountains, lakes, woods and places are: what was asked for, and the rest thrown with the dice.
static func _plan(o: Dictionary, n: int, relief: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var out := {"rough": o.get("rough", relief.rough), "shapes": [], "lakes": o.get("lakes", []), "looks": [], "places": [], "tops": o.get("tops", INF)}
	var mid := Vector2(n, n) * 0.5
	var peaks := []                              # [where, how far it reaches, how high]
	var turn := rng.randf() * TAU
	if o.has("shapes"):
		out.shapes = (o.shapes as Array).duplicate(true)
	else:
		for i in int(relief.peaks):
			var at := (mid + Vector2.from_angle(turn + i * 2.4) * n * 0.27).round()
			var r := roundf(n * 0.2)
			var up := roundf(clampf(n * 0.18, 20.0, 58.0))
			peaks.append([at, r, up])
			out.shapes.append({"kind": "mountain", "at": [at.x, at.y], "r": r, "up": up})
		for i in int(relief.hills) * (1 if n < 160 else 2 if n < 280 else 4):
			var at := Vector2(rng.randf_range(0.1, 0.9), rng.randf_range(0.1, 0.9)) * n
			out.shapes.append({"kind": "hill", "at": [roundi(at.x), roundi(at.y)], "r": rng.randi_range(12, 24), "up": rng.randi_range(4, 11)})
	if not o.has("lakes"):
		for i in (1 if n < 160 else 2 if n < 280 else 3):
			var at := (mid + Vector2.from_angle(turn + PI + (i - 0.6) * 1.5) * n * rng.randf_range(0.16, 0.32)).round()
			out.lakes.append([at.x, at.y, roundi(n * rng.randf_range(0.05, 0.1)), roundi(n * rng.randf_range(0.05, 0.09))])
	for l: Array in out.lakes:                   # a lake lies in a hollow
		out.shapes.append({"kind": "level", "at": [l[0], l[1]], "r": [float(l[2]) + 2.0, float(l[3]) + 2.0], "rim": 12, "to": float(l[4]) if l.size() > 4 else 1.0})
	# --- the ground
	var kinds: Array = o.get("biomes", [])
	if kinds.is_empty():
		kinds = countries()
	if o.has("looks"):
		out.looks = o.looks
	else:
		var base := str(kinds[0]) if kinds.size() == 1 else "meadow" if kinds.has("meadow") else str(kinds[0])
		out.looks.append(biome(base).look)
		var others := kinds.filter(func(id: String) -> bool: return id != base)
		for i in (others.size() * (1 if n < 160 else 2 if n < 280 else 3) if not others.is_empty() else 0):
			var at := (mid + Vector2.from_angle(turn + 0.9 + i * TAU / 4.3) * n * rng.randf_range(0.2, 0.42)).round()
			if others[i % others.size()] == "snow" and not peaks.is_empty():         # it's cold behind the mountain
				at = (peaks[0][0] as Vector2) + ((peaks[0][0] as Vector2) - mid).normalized() * float(peaks[0][1]) * 0.7
			out.looks.append({"look": biome(others[i % others.size()]).look, "at": [roundi(at.x), roundi(at.y)], "r": [roundi(n * rng.randf_range(0.11, 0.17)), roundi(n * rng.randf_range(0.1, 0.15))]})
		out.looks.append({"look": "sand", "shore": 2.5})
		for p: Array in peaks:
			out.looks.append({"look": "rock", "above": float(p[2]) * 0.5})
			out.looks.append({"look": "snow", "above": float(p[2]) * 0.72})
			out.tops = float(p[2]) * 0.8
		out.looks.append({"look": "rock", "steep": 1.5})
	# --- the places
	if o.has("places"):
		out.places = o.places
		return out
	var names := NAMES.duplicate()
	var add := func(kind: String, at: Vector2) -> void:
		var name_: String = names.pop_at(rng.randi() % names.size()) if not names.is_empty() else "Far"
		out.places.append({"kind": kind, "name": "%s %s" % [name_, PLACES[kind][2]], "at": [roundi(at.x), roundi(at.y)], "turn": rng.randi() % 4})
	for p: Array in peaks:                       # up on its shoulder, with a view over everything
		var kind := "compound" if n >= 200 else "outpost"
		var at: Vector2 = (p[0] as Vector2) + (mid - (p[0] as Vector2)).normalized() * float(p[1]) * 0.36
		out.shapes.append({"kind": "level", "at": [roundi(at.x), roundi(at.y)], "r": 27 if kind == "compound" else 10, "rim": 9 if n < 200 else 14, "to": roundf(float(p[2]) * 0.58)})
		add.call(kind, at)
	if n >= 200:
		add.call("town", mid + Vector2.from_angle(turn + PI * 0.5) * n * 0.06)
	var want := roundi(n * n / 5200.0) + 3
	var kinds_ := ["hamlet", "depot", "farm", "camp", "ruin", "hamlet", "outpost", "farm"]
	for tries in 900:
		if out.places.size() >= want:
			break
		var kind: String = kinds_[out.places.size() % kinds_.size()]
		var half := maxf(PLACES[kind][0], PLACES[kind][1]) * 0.5
		var at := Vector2(rng.randf_range(half + 5.0, n - half - 5.0), rng.randf_range(half + 5.0, n - half - 5.0))
		var free := true
		for p: Dictionary in out.places:
			free = free and at.distance_to(Vector2(p.at[0], p.at[1])) > half + maxf(PLACES[p.kind][0], PLACES[p.kind][1]) * 0.5 + 6.0
		for l: Array in out.lakes:
			free = free and at.distance_to(Vector2(l[0], l[1])) > half * 1.2 + maxf(l[2], l[3]) + 5.0
		for p: Array in peaks:
			free = free and at.distance_to(p[0]) > half + float(p[1]) * 0.62
		if free:
			add.call(kind, at)
	return out


## Those a map can be made up of; rock and sand come by themselves, on mountains and shores.
static func countries() -> Array:
	return every_biome().keys().filter(func(id: String) -> bool: return not id in ["rock", "sand"])


static func every_biome() -> Dictionary:
	return BIOMES.merged(Registry.biomes, true)


static func biome(id: String) -> Dictionary:
	return every_biome().get(id, BIOMES.meadow)


# ------------------------------------------------------------------ the land between

static func _take(had: PackedByteArray, n: int, x: int, y: int, w: int, h: int, more: int) -> void:
	for yy in range(maxi(y - more, 0), mini(y + h + more, n)):
		for xx in range(maxi(x - more, 0), mini(x + w + more, n)):
			had[yy * n + xx] = 1


## Somewhere free, and not on a slope that would have to be cut away.
static func _room_for(had: PackedByteArray, lie: Land, rng: RandomNumberGenerator, w: int, h: int) -> Vector2i:
	var n := lie.data.width
	for tries in 60:
		var x := rng.randi_range(5, n - w - 6)
		var y := rng.randi_range(5, n - h - 6)
		var a := lie.mid(x, y)
		if absf(lie.mid(x + w - 1, y + h - 1) - a) > w * 0.8 or absf(lie.mid(x + w - 1, y) - lie.mid(x, y + h - 1)) > w * 0.8:
			continue
		var free := true
		for yy in range(y, y + h):
			if not free:
				break
			for xx in range(x, x + w):
				if had[yy * n + xx]:
					free = false
					break
		if free:
			return Vector2i(x, y)
	return Vector2i(-1, -1)


static func _lake(d: LevelData, had: PackedByteArray, l: Array) -> void:
	for y in range(int(l[1] - l[3]) - 1, int(l[1] + l[3]) + 2):
		for x in range(int(l[0] - l[2]) - 1, int(l[0] + l[2]) + 2):
			var way := atan2(y - float(l[1]), x - float(l[0]))
			var k := Vector2((x - float(l[0])) / float(l[2]), (y - float(l[1])) / float(l[3])).length() * (1.0 + 0.1 * sin(way * 3.0 + float(l[0])) + 0.06 * sin(way * 5.0 + float(l[1])))
			if k <= 1.0 and x > 2 and y > 2 and x < d.width - 3 and y < d.height - 3:
				d.set_ch(x, y, 0, "/" if k < 0.8 else "'")
				had[y * d.width + x] = 1


## From every place to the next, round the lakes and up the slopes the easy way.
static func _find_roads(d: LevelData, had: PackedByteArray, spots: Array, rng: RandomNumberGenerator) -> void:
	if spots.size() < 2:
		return
	var n := d.width
	var lie := Land.new(d, d.meta.land)
	var way := AStarGrid2D.new()
	way.region = Rect2i(0, 0, n, n)
	way.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	way.update()
	for y in n:
		for x in n:
			var c := Vector2i(x, y)
			if had[y * n + x] or x < 3 or y < 3 or x > n - 4 or y > n - 4:
				way.set_point_solid(c)
			else:
				way.set_point_weight_scale(c, 1.0 + pow(lie.rise_in(x, y), 1.6) * 2.2)
	var near := [spots[0]]                          # those that have a road, and the others one by one
	var left := spots.slice(1)
	var links := []
	while not left.is_empty():
		var best := []
		for a: Rect2i in near:
			for b: Rect2i in left:
				var far := Vector2(a.get_center()).distance_to(b.get_center())
				if best.is_empty() or far < float(best[0]):
					best = [far, a, b]
		links.append(best)
		near.append(best[2])
		left.erase(best[2])
	for i in spots.size() / 5:                      # and a few to go round in circles
		var a: Rect2i = spots[rng.randi() % spots.size()]
		var b: Rect2i = spots[rng.randi() % spots.size()]
		if a != b:
			links.append([Vector2(a.get_center()).distance_to(b.get_center()), a, b])
	for l: Array in links:
		var from := _gate(way, l[1], l[2])
		var to := _gate(way, l[2], l[1])
		if from.x < 0 or to.x < 0:
			continue
		var path := way.get_id_path(from, to)
		if path.size() < 4:
			continue
		var line := []
		for i in range(0, path.size(), 5):
			var sum := Vector2.ZERO
			var many := 0
			for k in range(maxi(i - 3, 0), mini(i + 4, path.size())):
				sum += Vector2(path[k])
				many += 1
			sum = sum / many if i > 0 else Vector2(path[0])
			line.append([snappedf(sum.x + 0.5, 0.1), snappedf(sum.y + 0.5, 0.1)])
		line.append([path[-1].x + 0.5, path[-1].y + 0.5])
		d.meta.land.roads.append({"line": line, "wide": 3 if d.meta.land.roads.size() < 4 and n > 160 else 2, "look": "asphalt" if d.meta.land.roads.size() % 3 != 2 else "dirt"})
		for c: Vector2i in path:                    # the next one rather comes along here
			way.set_point_weight_scale(c, 0.6)


## The cell just outside a place that looks towards another.
static func _gate(way: AStarGrid2D, r: Rect2i, to: Rect2i) -> Vector2i:
	var mid := r.get_center()
	var d := to.get_center() - mid
	var side := Vector2i(signi(d.x), 0) if absi(d.x) * r.size.y > absi(d.y) * r.size.x else Vector2i(0, signi(d.y))
	for k in range(1, 9):
		var c := mid + Vector2i((r.size.x / 2 + k) * side.x, (r.size.y / 2 + k) * side.y)
		if way.is_in_boundsv(c) and not way.is_point_solid(c):
			return c
	return Vector2i(-1, -1)


## Without an airship they start all round the middle.
static func _starts(d: LevelData, had: PackedByteArray, lie: Land, count: int) -> void:
	var n := d.width
	var mid := Vector2(n, n) * 0.5
	for i in count:
		for tries in 260:
			var at := mid + Vector2.from_angle(i * TAU / count + tries * 0.011) * n * ((0.43 if i % 2 else 0.33) - tries % 10 * 0.012)
			var c := Vector2i(at)
			if had[c.y * n + c.x] == 0 and d.ch(c.x, c.y, 0) == "," and lie.rise_in(c.x, c.y) < 1.2:
				d.set_ch(c.x, c.y, 0, "S")
				d.set_rot(c.x, c.y, 0, int(round(fposmod(i * 4.0 / count - 1.0, 4.0))) % 4)
				break


## Trees and rocks, at the corners of cells, where nobody has to walk: what the biome there says, and as many.
static func _grow(d: LevelData, had: PackedByteArray, lie: Land, rng: RandomNumberGenerator, thick: float, tops: float) -> void:
	var n := d.width
	var by := {}                                    # look -> [what grows there and how thick, sum]
	for id: String in every_biome():
		var b := biome(id)
		var grows := {}
		for p: String in b.grows:
			if Registry.props.has(p):
				grows[p] = float(b.grows[p])
		if not by.has(b.look):
			by[b.look] = [grows, float(b.thick) * 0.02 * thick]
	var clumps := Land._noise(int(d.meta.land.get("seed", 1)) + 5, 14.0)
	for y in range(3, n - 2):
		for x in range(3, n - 2):
			var here: Array = by.get(lie.looks[lie.look[y * lie.row + x]], [])
			var dice := rng.randf()
			if here.is_empty() or (here[0] as Dictionary).is_empty():
				continue
			if dice > float(here[1]) * (1.0 + clumps.get_noise_2d(x, y) * 2.2) or (x + y) % 2 == 1:
				continue
			if lie.high[y * lie.row + x] > tops:
				continue
			var free := true
			for yy in range(y - 1, y + 1):
				for xx in range(x - 1, x + 1):
					free = free and had[yy * n + xx] == 0 and d.ch(xx, yy, 0) == ","
			if not free or lie.rise_in(x, y) > 3.4:
				continue
			var what := RoyaleGame._one_of(here[0], rng.randf(), false)
			d.meta.props.append({"prop": what, "pos": [x * 3.0, snappedf(-0.05 - lie.rise_in(x, y) * 0.12, 0.01), y * 3.0], "yaw": float(rng.randi_range(0, 359))})


# ------------------------------------------------------------------ things to build with

static func fill(d: LevelData, x0: int, y0: int, x1: int, y1: int, f: int, c: String) -> void:
	for y in range(mini(y0, y1), maxi(y0, y1) + 1):
		for x in range(mini(x0, x1), maxi(x0, x1) + 1):
			d.set_ch(x, y, f, c)


static func room(d: LevelData, x0: int, y0: int, x1: int, y1: int, f: int, inside := ".") -> void:
	fill(d, x0, y0, x1, y1, f, "#")
	fill(d, x0 + 1, y0 + 1, x1 - 1, y1 - 1, f, inside)


static func loot(d: LevelData, x: int, y: int, f := 0, kind := "") -> void:
	d.set_ch(x, y, f, "O")
	if kind != "":
		d.set_opts(x, y, f, {"loot": kind})


## Two cells up in one of the four directions; the landing is the cell after them, on the next storey.
static func ramp(d: LevelData, x: int, y: int, f: int, c: String) -> void:
	var way: Vector2i = LevelData.RAMP_DIR[c]
	for i in 2:
		d.set_ch(x + way.x * i, y + way.y * i, f, c)
		d.set_ch(x + way.x * i, y + way.y * i, f + 1, "_")


## A level character for something to take cover behind, of what the game has.
static func _crate() -> String:
	for c: String in Registry.prop_for:
		var p := Registry.prop(str(Registry.prop_for[c]))
		if p.get("solid", false) == true and p.get("cover", false) == true:
			return c
	return "="


static func _furniture() -> Array:
	return Registry.prop_for.keys().filter(func(c: String) -> bool:
		var p := Registry.prop(str(Registry.prop_for[c]))
		return p.get("solid", false) != true and str(p.get("group", "")) in ["Furniture", "Life-sim"])


## A house of any size from 5 x 5, with a window in every other cell, doors on the `sides`, `n` places for loot on each
## floor and furniture along the walls. With `up` it has a second floor, and has to be 8 wide.
static func house(d: LevelData, rng: RandomNumberGenerator, x: int, y: int, w: int, h: int, sides: Array, n := 2, up := false, kind := "", shed := false) -> void:
	var keep := {}                              # cells that have to stay free
	for f in (2 if up else 1):
		room(d, x, y, x + w - 1, y + h - 1, f)
		for i in range(2, w - 2, 2):
			d.set_ch(x + i, y, f, "[")
			d.set_ch(x + i, y + h - 1, f, "[")
		for i in range(2, h - 2, 2):
			d.set_ch(x, y + i, f, "[")
			d.set_ch(x + w - 1, y + i, f, "[")
	for s: String in sides:
		var long := w if s in ["n", "s"] else h
		var o := rng.randi_range(2, long - 3)
		if up and s == "n":
			o = long - 2
		elif up and s == "w":
			o = maxi(o, 3)
		var at: Vector2i = {"n": Vector2i(o, 0), "s": Vector2i(o, h - 1), "w": Vector2i(0, o), "e": Vector2i(w - 1, o)}[s]
		var in_: Vector2i = {"n": Vector2i(0, 1), "s": Vector2i(0, -1), "w": Vector2i(1, 0), "e": Vector2i(-1, 0)}[s]
		d.set_ch(x + at.x, y + at.y, 0, "D")
		d.set_rot(x + at.x, y + at.y, 0, 0 if s in ["n", "s"] else 1)
		for by: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			keep[at + in_ + by] = true
	if up:
		ramp(d, x + 2, y + 1, 0, ">")
	var things := _furniture() if not shed else [_crate()]
	for f in (2 if up else 1):
		var spots: Array[Vector2i] = []
		for yy in range(1, h - 1):
			for xx in range(1, w - 1):
				var edge := xx == 1 or yy == 1 or xx == w - 2 or yy == h - 2
				if edge and (f == 1 or not keep.has(Vector2i(xx, yy))) and not (up and yy <= 2 and xx <= 6):
					spots.append(Vector2i(xx, yy))
		var got: Array[Vector2i] = []
		for i in n + 2:
			for tries in 12:
				if spots.is_empty():
					break
				var c := spots[rng.randi() % spots.size()]
				if got.any(func(o: Vector2i) -> bool: return absi(o.x - c.x) + absi(o.y - c.y) < 2):
					continue
				got.append(c)
				if i < n:
					loot(d, x + c.x, y + c.y, f, kind if i == 0 else "")
				elif not things.is_empty():
					d.set_ch(x + c.x, y + c.y, f, things[rng.randi() % things.size()])
				break


## Two floors and a look-out on top, by ladders.
static func tower(d: LevelData, x: int, y: int, door := "s", kind := "rich") -> void:
	for f in 2:
		room(d, x, y, x + 5, y + 5, f)
		for i: int in [2, 3]:
			for c: Vector2i in [Vector2i(x + i, y), Vector2i(x + i, y + 5), Vector2i(x, y + i), Vector2i(x + 5, y + i)]:
				if f == 1 or i == 3:
					d.set_ch(c.x, c.y, f, "[")
	var at: Vector2i = {"n": Vector2i(x + 2, y), "s": Vector2i(x + 2, y + 5), "w": Vector2i(x, y + 2), "e": Vector2i(x + 5, y + 2)}[door]
	d.set_ch(at.x, at.y, 0, "D")
	d.set_rot(at.x, at.y, 0, 0 if door in ["n", "s"] else 1)
	fill(d, x, y, x + 5, y + 5, 2, ",")
	for i in 6:
		for c: Array in [[x + i, y, 0], [x + i, y + 5, 0], [x, y + i, 1], [x + 5, y + i, 1]]:
			d.set_ch(c[0], c[1], 2, "=")
			d.set_rot(c[0], c[1], 2, c[2])
	d.set_ch(x + 1, y + 1, 0, "|")
	d.set_ch(x + 1, y + 1, 1, "_")
	d.set_ch(x + 4, y + 4, 1, "|")
	d.set_ch(x + 4, y + 4, 2, "_")
	loot(d, x + 4, y + 1, 1)
	loot(d, x + 2, y + 2, 2, kind)


## A container: a wall to hide behind, or with a way up onto it.
static func container(d: LevelData, x: int, y: int, long: int, climb := false) -> void:
	fill(d, x, y, x + long - 1, y + 1, 0, "#")
	if climb:
		fill(d, x, y, x + long - 1, y + 1, 1, ",")
		ramp(d, x - 2, y, 0, ">")
		loot(d, x + long - 1, y + 1, 1)


## A low wall round a yard, with gaps to get in.
static func pen(d: LevelData, x0: int, y0: int, x1: int, y1: int) -> void:
	for i in range(x0, x1 + 1):
		for y: int in [y0, y1]:
			if (i - x0) % 6 < 4:
				d.set_ch(i, y, 0, "=")
	for i in range(y0 + 1, y1):
		for x: int in [x0, x1]:
			if (i - y0) % 6 < 4:
				d.set_ch(x, i, 0, "=")
				d.set_rot(x, i, 0, 1)


## One of PLACES, as a level of its own to put down anywhere (LevelPiece).
static func blueprint(kind: String, rng: RandomNumberGenerator) -> LevelData:
	var size: Array = PLACES[kind]
	var d := LevelData.blank(size[0], size[1], 3, "~")
	fill(d, 0, 0, int(size[0]) - 1, int(size[1]) - 1, 0, ",")
	d.meta = {"name": "", "mode": "room", "props": []}
	match kind:
		"hamlet":
			for i in 3:
				var up := i != 1
				house(d, rng, 1 + i * 9, 1 + rng.randi_range(0, 1), 8 if up else 7, 7, ["s"] if up else ["s", "e"], 2, up)
			house(d, rng, 3, 14, 7, 7, ["n"], 2, false, "guns")
			house(d, rng, 17, 14, 8, 7, ["n", "w"], 2, true)
			for c: Vector2i in [Vector2i(8, 11), Vector2i(19, 11), Vector2i(13, 13)]:
				d.set_ch(c.x, c.y, 0, "=")
			loot(d, 13, 11)
		"farm":
			house(d, rng, 2, 2, 9, 8, ["s", "e"], 2, true)
			house(d, rng, 15, 2, 11, 8, ["s", "w"], 3, false, "guns", true)
			fill(d, 19, 9, 21, 9, 0, ".")               # the barn stands open
			pen(d, 3, 13, 24, 20)
			loot(d, 12, 16)
			loot(d, 20, 18)
			d.set_ch(8, 15, 0, _crate())
		"depot":
			house(d, rng, 2, 2, 14, 10, ["w", "s"], 3, true, "guns", true)
			container(d, 20, 3, 6, true)
			container(d, 20, 8, 5)
			container(d, 26, 8, 5)
			container(d, 5, 15, 6)
			container(d, 14, 15, 5, true)
			container(d, 23, 14, 6)
			house(d, rng, 23, 18, 6, 6, ["w"], 2)
			for c: Vector2i in [Vector2i(18, 6), Vector2i(8, 19), Vector2i(17, 20)]:
				loot(d, c.x, c.y)
			for c: Vector2i in [Vector2i(9, 19), Vector2i(10, 19), Vector2i(17, 12), Vector2i(29, 12)]:
				d.set_ch(c.x, c.y, 0, _crate())
		"camp":
			for r: Array in [[1, 1, "s"], [13, 2, "s"], [2, 12, "n"], [13, 11, "w"]]:
				house(d, rng, r[0], r[1], 5, 5, [r[2]], 2, false, "guns" if int(r[0]) == 1 else "", true)
			if Registry.props.has("campfire"):
				d.meta.props.append({"prop": "campfire", "pos": [30.0, 0.0, 27.0], "yaw": 0.0})
			for c: Vector2i in [Vector2i(8, 7), Vector2i(12, 8), Vector2i(8, 11)]:
				d.set_ch(c.x, c.y, 0, "=")
			loot(d, 10, 6)
		"outpost":
			tower(d, 1, 1, "s")
			house(d, rng, 8, 5, 6, 6, ["w"], 2, false, "guns", true)
			d.set_ch(9, 2, 0, _crate())
			loot(d, 3, 9)
		"ruin":                                         # what is left of a big house
			for s: Array in [[Vector2i(0, 1), Vector2i(1, 0), 18], [Vector2i(0, 14), Vector2i(1, 0), 18], [Vector2i(0, 2), Vector2i(0, 1), 12], [Vector2i(17, 2), Vector2i(0, 1), 12],
					[Vector2i(6, 2), Vector2i(0, 1), 12], [Vector2i(7, 8), Vector2i(1, 0), 10]]:
				var left := rng.randi_range(2, 4)           # some of the wall stands, then only its foot, then nothing
				var what := "#"
				for i in int(s[2]):
					var c: Vector2i = s[0] + s[1] * i
					if left <= 0:
						what = {"#": "=", "=": ",", ",": "#"}[what]
						left = rng.randi_range(2, 5) if what == "#" else rng.randi_range(1, 3) if what == "=" else 2
					left -= 1
					if what != ",":
						d.set_ch(c.x, c.y, 0, what)
						if what == "=" and s[1].y != 0:
							d.set_rot(c.x, c.y, 0, 1)
			loot(d, 9, 7, 0, "rich")
			loot(d, 2, 3)
			loot(d, 15, 12)
			loot(d, 3, 12)
		"compound":
			for x in 44:
				for y: int in [0, 33]:
					d.set_ch(x, y, 0, "#")
			for y in 34:
				for x: int in [0, 43]:
					d.set_ch(x, y, 0, "#")
			for g: Array in [[20, 0, 23, 0], [20, 33, 23, 33], [0, 15, 0, 17], [43, 15, 43, 17]]:       # a gate on every side
				fill(d, g[0], g[1], g[2], g[3], 0, ",")
			tower(d, 2, 2, "s", "")
			tower(d, 36, 26, "n", "rich")
			house(d, rng, 26, 2, 15, 11, ["s", "w"], 4, true, "rich")                                       # command
			house(d, rng, 10, 3, 14, 6, ["s"], 2, false, "guns")
			house(d, rng, 3, 12, 11, 12, ["e"], 3, false, "guns", true)                                      # the hangar
			fill(d, 13, 16, 13, 19, 0, ".")
			house(d, rng, 4, 26, 10, 6, ["n", "e"], 2)
			house(d, rng, 17, 26, 8, 7, ["n"], 2, true)
			container(d, 18, 13, 6, true)
			container(d, 28, 16, 6)
			container(d, 36, 16, 5)
			for c: Vector2i in [Vector2i(18, 19), Vector2i(19, 19), Vector2i(29, 21), Vector2i(30, 21), Vector2i(30, 22), Vector2i(38, 21)]:
				d.set_ch(c.x, c.y, 0, _crate())
			for c: Vector2i in [Vector2i(25, 20), Vector2i(33, 24), Vector2i(20, 22), Vector2i(40, 14)]:
				loot(d, c.x, c.y)
		"town":
			for by in 3:
				for bx in 3:
					var x := 1 + bx * 15
					var y := 1 + by * 15
					if bx == 1 and by == 1:             # the square
						for c: Vector2i in [Vector2i(x + 1, y + 1), Vector2i(x + 10, y + 1), Vector2i(x + 1, y + 10), Vector2i(x + 10, y + 10), Vector2i(x + 5, y + 5), Vector2i(x + 6, y + 6)]:
							d.set_ch(c.x, c.y, 0, "=")
						loot(d, x + 2, y + 5)
						loot(d, x + 9, y + 6)
						continue
					house(d, rng, x, y, 12, 8 if (bx + by) % 2 else 11, [["s", "e"], ["n", "w"], ["w", "s"], ["e", "n"]][(bx + by * 3) % 4], 2, true, "rich" if bx == 2 and by == 0 else "")
					if (bx + by) % 2:
						loot(d, x + 3 + bx, y + 10)
						d.set_ch(x + 8, y + 9, 0, _crate())
	return d


## From the shore out over the water, straight on in one of the four directions, with a hut at its end.
static func pier(d: LevelData, rng: RandomNumberGenerator, x: int, y: int, way: Vector2i, long: int) -> void:
	var side := Vector2i(way.y, way.x).abs()
	for i in long:
		for k in 2:
			var c := Vector2i(x, y) + way * i + side * k
			d.set_ch(c.x, c.y, 0, ",")
	var mid := Vector2i(x, y) + way * (long + 3)
	fill(d, mid.x - 4, mid.y - 4, mid.x + 4, mid.y + 4, 0, ",")
	house(d, rng, mid.x - 2, mid.y - 2, 6, 6, [{Vector2i(1, 0): "w", Vector2i(-1, 0): "e", Vector2i(0, 1): "n", Vector2i(0, -1): "s"}[way]], 2, false, "rich", true)
