class_name Land
extends RefCounted
## The lie of the land (BERT-FORGE §10.16): hills, mountains and valleys for a level out in the open, what grows where, and
## roads. A level stays a grid of cells and storeys; this says how high the ground is under each of them, and everything
## that stands there goes up with it. Whatever needs level ground gets it by itself: a house, a lake, a ramp and the cells
## around them are all as high as each other, and the slope begins outside.
##
## From the sidecar's "land":
##   {"seed": 7, "rough": [1.5, 24], "steep": 0.5, "edge": 8,
##    "shapes": [{"kind": "mountain", "at": [80, 60], "r": 40, "up": 38}, ...],      in this order, each on top of the last
##    "flat": [[x0, y0, x1, y1], ...],                                               level ground in one piece, like a camp
##    "looks": ["grass", {"look": "sand", "shore": 3}, {"look": "snow", "above": 24}],     the last one that fits a place wins:
##              "at" and "r", "rect", "above", "below", "shore" (cells from the water), "steep" (metres up in a cell), "patches" (0 to 1)
##    "roads": [{"line": [[10, 40], [60, 44], ...], "wide": 2, "look": "asphalt"}]}
## Lengths on the ground are in cells, heights in metres.

const C := LevelData.CELL
const KINDS := {
	"hill": "A round hill: \"at\", \"r\", \"up\" (less than nothing: a hollow).",
	"mountain": "A mountain with crags and gullies: \"at\", \"r\", \"up\".",
	"ridge": "Mountains along a \"line\", \"r\" to either side, \"up\".",
	"plateau": "Flat on top out to \"r\", and down over the next \"rim\" cells.",
	"level": "Takes the land to one height, \"to\": \"at\", \"r\", \"rim\".",
}
const STEEP := 0.5                 # metres up per metre, at the most, next to level ground
const CLIFF := 2.7                 # metres within one cell: from here on it's rock face, and nobody walks up it
const WALK := 2.3                  # metres between the middles of two cells that somebody can still walk
const HIGHEST := 70.0

## What the ground can look like. A game adds its own, or changes these: GROUNDS in its themes table, or any theme with a
## "ground". "cliff": where it's too steep to walk. "grip": how well wheels hold on it.
const LOOKS := {
	"grass": {"name": "Grass", "pattern": 13, "a": "#6f9a48", "b": "#5a8340", "accent": "#8db35a", "grip": 0.85, "cliff": {"pattern": 16, "a": "#8b8478", "b": "#6c665c", "grime": 0.2}},
	"forest": {"name": "Forest floor", "pattern": 13, "a": "#5d8244", "b": "#4b6b38", "accent": "#8a7a48", "grime": 0.1, "grip": 0.8, "cliff": {"pattern": 16, "a": "#827d70", "b": "#625e54", "grime": 0.2}},
	"heath": {"name": "Heath", "pattern": 13, "a": "#8c9c5c", "b": "#74854e", "accent": "#a68aa6", "grip": 0.8, "cliff": {"pattern": 16, "a": "#8f9296", "b": "#6c6f75", "grime": 0.2}},
	"dry": {"name": "Dry grass", "pattern": 13, "a": "#bfb27e", "b": "#b2a572", "accent": "#c6ba86", "grip": 0.85, "cliff": {"pattern": 16, "a": "#c49a6c", "b": "#9c7448", "grime": 0.2}},
	"sand": {"name": "Sand", "steps": "sand", "pattern": 14, "a": "#ead6a4", "b": "#dcc690", "grip": 0.6, "cliff": {"pattern": 16, "a": "#d0a878", "b": "#a88254", "grime": 0.2}},
	"snow": {"name": "Snow", "steps": "snow", "pattern": 14, "a": "#eef3fa", "b": "#dfe8f3", "grip": 0.5, "cliff": {"pattern": 16, "a": "#8c93a0", "b": "#6a717e", "grime": 0.2}},
	"rock": {"name": "Bare rock", "pattern": 16, "a": "#a19c94", "b": "#837f78", "grime": 0.2, "grip": 0.9, "cliff": {"pattern": 16, "a": "#8b8780", "b": "#6b6862", "grime": 0.25}},
	"mud": {"name": "Mud", "steps": "mud", "pattern": 14, "a": "#7d6a4c", "b": "#69583e", "grip": 0.65},
	"dirt": {"name": "Dirt track", "pattern": 14, "a": "#a58a62", "b": "#927852", "grip": 0.95},
	"gravel": {"name": "Gravel", "steps": "gravel", "pattern": 14, "a": "#a9a49a", "b": "#949086", "grip": 0.9},
	"asphalt": {"name": "Asphalt", "steps": "stone", "pattern": 14, "a": "#74737c", "b": "#6a6972", "grime": 0.2, "grip": 1.0},
}

var data: LevelData
var row := 0                       # corners in one row
var high := PackedFloat32Array()   # of every corner of every cell
var level := PackedByteArray()     # cell -> 1: it had to be level ground
var looks: Array[String] = []      # what there is here
var look := PackedByteArray()      # corner -> which of them
var road := PackedByteArray()      # cell -> 1: a road goes over it
var paved := PackedFloat32Array()  # corner -> how far inside a road: 0.5 is its very edge, 0 nowhere near one
var paving := PackedByteArray()    # corner -> the road's look
var most := 0.0                    # the highest there is


## The land of a level, null for one that's flat.
static func of(d: LevelData) -> Land:
	var own: Variant = d.meta.get("land") if d else null
	return Land.new(d, own) if own is Dictionary else null


static func ground(id: String) -> Dictionary:
	if Registry.grounds.has(id):
		return (LOOKS.get(id, {}) as Dictionary).merged(Registry.grounds[id], true)
	if LOOKS.has(id):
		return LOOKS[id]
	var th: Dictionary = Registry.theme(id) if Registry.themes.has(id) else {}
	return th.get("ground", {})


static func every_look() -> Array:
	return LOOKS.keys() + Registry.grounds.keys().filter(func(id: String) -> bool: return not LOOKS.has(id))


## The colour it has on a map.
static func tint(id: String) -> Color:
	var g := ground(id)
	return Color(g.get("a", "#7f8f5f")).lerp(Color(g.get("b", "#6f7f4f")), 0.5)


## A cell on a map: its ground, lit from the north-west, so that hills show.
func on_map(x: int, y: int) -> Color:
	var i := y * row + x
	var up := mid(mini(x + 1, data.width - 1), mini(y + 1, data.height - 1)) - mid(maxi(x - 1, 0), maxi(y - 1, 0))
	var c := tint(looks[paving[i] if paved[i] > 0.5 else look[i]])
	return Color(c * clampf(0.80 + up * 0.075, 0.45, 1.15), 1.0)


## The same ground on a level plane, for the level editor: colours and roads where they'll be, and nothing in the way of the pointer.
func flattened() -> Land:
	high.fill(0.0)
	most = 0.0
	return self


## What's wrong with a sidecar's "land". Texts for the level check.
static func problems(d: LevelData) -> Array:
	if not d.meta.has("land"):
		return []
	if not d.meta.land is Dictionary:
		return ["\"land\" has to be a list of rules in braces."]
	var own: Dictionary = d.meta.land
	var out := []
	for k: Variant in own:
		if not k in ["seed", "rough", "steep", "edge", "shapes", "flat", "looks", "roads"]:
			out.append("\"land\" has \"%s\", which means nothing." % k)
	for s: Variant in own.get("shapes", []):
		if not s is Dictionary or not KINDS.has(str(s.get("kind", ""))):
			out.append("A shape of the land is none of %s." % ", ".join(KINDS.keys()))
		elif not (s.has("line") if s.kind == "ridge" else s.has("at")) or not s.has("r"):
			out.append("A %s in \"land\" needs %s." % [s.kind, "\"line\" and \"r\"" if s.kind == "ridge" else "\"at\" and \"r\""])
	for l: Variant in own.get("looks", []):
		var id := str(l.get("look", "")) if l is Dictionary else str(l)
		if ground(id).is_empty():
			out.append("\"%s\" is no kind of ground: %s, or a theme that has one." % [id, ", ".join(every_look())])
	for r: Variant in own.get("roads", []):
		if not r is Dictionary or not r.get("line") is Array or (r.line as Array).size() < 2:
			out.append("A road in \"land\" needs a \"line\" of two points or more.")
		elif ground(str(r.get("look", "dirt"))).is_empty():
			out.append("\"%s\" is no kind of ground for a road." % r.look)
	if d.street() != 0:
		out.append("A level with \"land\" can't have basements.")
	return out


func _init(d: LevelData, own: Dictionary) -> void:
	data = d
	row = d.width + 1
	high.resize(row * (d.height + 1))
	look.resize(high.size())
	level.resize(d.width * d.height)
	road.resize(level.size())
	paved.resize(high.size())
	paving.resize(high.size())
	_raise(own)
	var held := PackedByteArray()          # corner -> 1: this high and no other
	held.resize(high.size())
	_edges(own, held)
	_make_level(own, held)
	_roads(own, held)
	_ease(own, held)
	_paint(own)
	for h in high:
		most = maxf(most, h)


# ------------------------------------------------------------------ asking

## How high the ground is at a place in the world. Between corners it's what the mesh is: two triangles to a cell.
func at(x: float, z: float) -> float:
	var u := x / C
	var v := z / C
	if u < 0.0 or v < 0.0 or u >= data.width or v >= data.height:
		return 0.0
	var cx := int(u)
	var cy := int(v)
	u -= cx
	v -= cy
	var i := cy * row + cx
	var a := high[i]
	var d := high[i + row + 1]
	if u >= v:
		var b := high[i + 1]
		return a + (b - a) * u + (d - b) * v
	var c := high[i + row]
	return a + (c - a) * v + (d - c) * u


## In the middle of a cell.
func mid(x: int, y: int) -> float:
	if x < 0 or y < 0 or x >= data.width or y >= data.height:
		return 0.0
	var i := y * row + x
	return (high[i] + high[i + row + 1]) * 0.5


## The lowest corner of a cell.
func low(x: int, y: int) -> float:
	var i := y * row + x
	return minf(minf(high[i], high[i + 1]), minf(high[i + row], high[i + row + 1]))


## How much it goes up within a cell.
func rise_in(x: int, y: int) -> float:
	var i := y * row + x
	return maxf(maxf(high[i], high[i + 1]), maxf(high[i + row], high[i + row + 1])) - low(x, y)


## Which way is up out of the ground at a corner, rounded off.
func up_at(x: int, y: int) -> Vector3:
	var i := y * row + x
	var l := high[i - 1] if x > 0 else high[i]
	var r := high[i + 1] if x < data.width else high[i]
	var n := high[i - row] if y > 0 else high[i]
	var s := high[i + row] if y < data.height else high[i]
	return Vector3(l - r, C * 2.0, n - s).normalized()


## What somebody here stands on.
func look_at(x: float, z: float) -> String:
	var cx := clampi(roundi(x / C), 0, data.width)
	var cy := clampi(roundi(z / C), 0, data.height)
	var i := cy * row + cx
	return "" if looks.is_empty() else looks[paving[i] if paved[i] > 0.5 else look[i]]


## Is there a road here?
func on_road(x: float, z: float) -> bool:
	return paved[clampi(roundi(z / C), 0, data.height) * row + clampi(roundi(x / C), 0, data.width)] > 0.45


func grip_at(x: float, z: float) -> float:
	return float(ground(look_at(x, z)).get("grip", 0.85))


# ------------------------------------------------------------------ the shapes

static func _noise(seed_: int, size: float, ridged := false) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 1.0 / maxf(size, 1.0)
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED if ridged else FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 3
	return n


func _raise(own: Dictionary) -> void:
	var seed_ := int(own.get("seed", 1))
	var rough: Array = own.get("rough", [0.0, 24.0])
	if float(rough[0]) > 0.0:
		var n := _noise(seed_, float(rough[1]))
		for y in data.height + 1:
			for x in row:
				high[y * row + x] = (n.get_noise_2d(x, y) * 0.5 + 0.5) * float(rough[0]) * 1.6
	var crags := _noise(seed_ + 1, 26.0, true)
	for s: Dictionary in own.get("shapes", []):
		_shape(s, crags)


func _shape(s: Dictionary, crags: FastNoiseLite) -> void:
	var kind := str(s.get("kind", ""))
	var r: Variant = s.get("r", 10.0)
	var size := Vector2(float(r[0]), float(r[1])) if r is Array else Vector2(float(r), float(r))
	var rim := float(s.get("rim", maxf(size.x, size.y) * 0.5)) if kind in ["plateau", "level"] else 0.0
	var line := PackedVector2Array()
	for p: Array in (s.get("line", []) if kind == "ridge" else [s.get("at", [0, 0])]):
		line.append(Vector2(float(p[0]), float(p[1])))
	if line.is_empty():
		return
	var up := float(s.get("up", 0.0))
	var box := Rect2(line[0], Vector2.ZERO)
	for p in line:
		box = box.expand(p)
	box = box.grow_individual(size.x + rim, size.y + rim, size.x + rim, size.y + rim)
	for y in range(maxi(floori(box.position.y), 0), mini(ceili(box.end.y), data.height) + 1):
		for x in range(maxi(floori(box.position.x), 0), mini(ceili(box.end.x), data.width) + 1):
			var p := Vector2(x, y)
			var off := p - line[0]
			if line.size() > 1:
				off = p - _near(line, p)
			var i := y * row + x
			if kind in ["plateau", "level"]:
				var far := off.length()
				var edge := far / maxf((off / size).length(), 0.001) if far > 0.0 else size.x         # how far out the edge is, this way
				var share := 1.0 - smoothstep(0.0, 1.0, (far - edge) / maxf(rim, 0.01))
				high[i] = lerpf(high[i], float(s.get("to", 0.0)), share) if kind == "level" else high[i] + up * share
				continue
			var k := 1.0 - (off / size).length()
			if k <= 0.0:
				continue
			if kind == "hill":
				high[i] += up * k * k * (3.0 - 2.0 * k)
			else:                                   # steeper towards the top, and torn by gullies
				var c := crags.get_noise_2d(x, y) * 0.5 + 0.5
				high[i] += up * smoothstep(0.0, 1.0, minf(k * 1.12, 1.0)) * lerpf(1.0, 0.5 + 0.62 * c, minf(k * 2.4, 1.0) * float(s.get("crags", 1.0)))


static func _near(line: PackedVector2Array, p: Vector2) -> Vector2:
	var best := line[0]
	for i in line.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
		if q.distance_squared_to(p) < best.distance_squared_to(p):
			best = q
	return best


## Down to nothing at the rim of the level, where the plain around it begins.
func _edges(own: Dictionary, held: PackedByteArray) -> void:
	var wide := maxf(float(own.get("edge", 8.0)), 1.0)
	for y in data.height + 1:
		for x in row:
			var far := minf(minf(x, data.width - x), minf(y, data.height - y))
			var i := y * row + x
			high[i] = clampf(high[i], 0.0, HIGHEST)
			if far < wide:
				high[i] *= smoothstep(0.0, wide, far)
			if far < 0.5:
				held[i] = 1


# ------------------------------------------------------------------ level ground

## Does this need level ground?
static func _stiff(c: String) -> bool:
	return c == "." or c in "|_E~`\"" or LevelData.is_solid(c) or LevelData.is_ramp(c) or LevelData.is_water(c)


## Every house, lake and ramp with the cells around it is as high as the land there is on average; those that touch are
## one piece.
func _make_level(own: Dictionary, held: PackedByteArray) -> void:
	var w := data.width
	var h := data.height
	var need := PackedByteArray()
	need.resize(w * h)
	var stiff := {}
	for f in data.floors():
		for y in h:
			var line: String = data.storeys[f][y]
			if f > 0 and line.count("~") == w:
				continue
			for x in w:
				var c := line[x]
				if c == "," and f == 0 or c == "~" and f > 0:
					continue
				if not stiff.has(c):
					stiff[c] = _stiff(c)
				if f == 0 and not stiff[c]:
					continue
				for yy in range(maxi(y - 1, 0), mini(y + 2, h)):
					for xx in range(maxi(x - 1, 0), mini(x + 2, w)):
						need[yy * w + xx] = 1
	for r: Array in own.get("flat", []):
		for y in range(maxi(int(r[1]), 0), mini(int(r[3]) + 1, h)):
			for x in range(maxi(int(r[0]), 0), mini(int(r[2]) + 1, w)):
				need[y * w + x] = 1
	for start in need.size():
		if need[start] != 1:
			continue
		var piece := PackedInt32Array([start])
		need[start] = 2
		var sum := 0.0
		var i := 0
		while i < piece.size():
			var at_ := piece[i]
			i += 1
			var x := at_ % w
			var y := at_ / w
			sum += mid(x, y)
			for yy in range(maxi(y - 1, 0), mini(y + 2, h)):
				for xx in range(maxi(x - 1, 0), mini(x + 2, w)):
					if need[yy * w + xx] == 1:
						need[yy * w + xx] = 2
						piece.append(yy * w + xx)
		var to := snappedf(sum / piece.size(), 0.25)
		for at_ in piece:
			level[at_] = 1
			var c := at_ / w * row + at_ % w
			for k: int in [c, c + 1, c + row, c + row + 1]:
				if held[k] == 0:
					high[k] = to
					held[k] = 1


# ------------------------------------------------------------------ roads

## Along its line, a step to a cell: as high as the land, but never steep, and level from side to side.
func _roads(own: Dictionary, held: PackedByteArray) -> void:
	for r: Dictionary in own.get("roads", []):
		var pts := PackedVector2Array()
		var line: Array = r.line
		for i in line.size() - 1:
			var a := Vector2(float(line[i][0]), float(line[i][1]))
			var b := Vector2(float(line[i + 1][0]), float(line[i + 1][1]))
			var n := maxi(ceili(a.distance_to(b)), 1)
			for k in n:
				pts.append(a.lerp(b, float(k) / n))
		pts.append(Vector2(float(line[-1][0]), float(line[-1][1])))
		var up := PackedFloat32Array()
		var fast := PackedByteArray()
		for p in pts:
			var c := Vector2i(clampi(roundi(p.x), 0, data.width), clampi(roundi(p.y), 0, data.height))
			up.append(high[c.y * row + c.x])
			fast.append(held[c.y * row + c.x])
		for turn in 40:
			for i in range(1, up.size() - 1):
				if fast[i] == 0:
					up[i] = up[i] * 0.4 + (up[i - 1] + up[i + 1]) * 0.3
		var wide := float(r.get("wide", 2.0)) * 0.5
		var best := {}                              # corner -> [how far, how high]
		for i in pts.size():
			var p := pts[i]
			var reach := ceili(wide + 1.0)
			for y in range(maxi(floori(p.y) - reach, 0), mini(ceili(p.y) + reach, data.height) + 1):
				for x in range(maxi(floori(p.x) - reach, 0), mini(ceili(p.x) + reach, data.width) + 1):
					var far := p.distance_to(Vector2(x, y))
					var c := y * row + x
					if far <= wide + 0.75 and (not best.has(c) or far < float(best[c][0])):
						best[c] = [far, up[i]]
		for c: int in best:
			if held[c] == 0:
				high[c] = best[c][1]
				held[c] = 1
		for i in pts.size() - 1:                    # the cells it goes over
			var p := pts[i]
			for y in range(floori(p.y - wide), ceili(p.y + wide)):
				for x in range(floori(p.x - wide), ceili(p.x + wide)):
					if data.inside(x, y, 0) and Vector2(x + 0.5, y + 0.5).distance_to(p) <= wide + 0.2:
						road[y * data.width + x] = 1


## The rest gives way: from level ground and roads it goes up or down so much a cell, and no faster.
func _ease(own: Dictionary, held: PackedByteArray) -> void:
	var step := clampf(float(own.get("steep", STEEP)), 0.1, 2.0) * C
	var top := PackedFloat32Array()
	var bed := PackedFloat32Array()
	top.resize(high.size())
	bed.resize(high.size())
	for i in high.size():
		top[i] = high[i] if held[i] else 9999.0
		bed[i] = high[i] if held[i] else -9999.0
	var h := data.height + 1
	var slant := step * 1.414
	for turn in 2:
		var way := 1 if turn == 0 else -1
		for yy in h:
			var y := yy if turn == 0 else h - 1 - yy
			for xx in row:
				var x := xx if turn == 0 else row - 1 - xx
				var i := y * row + x
				if held[i]:
					continue
				var t := top[i]
				var b := bed[i]
				if xx > 0:
					t = minf(t, top[i - way] + step)
					b = maxf(b, bed[i - way] - step)
				if yy > 0:
					var o := i - way * row
					t = minf(t, top[o] + step)
					b = maxf(b, bed[o] - step)
					if xx > 0:
						t = minf(t, top[o - way] + slant)
						b = maxf(b, bed[o - way] - slant)
					if xx < row - 1:
						t = minf(t, top[o + way] + slant)
						b = maxf(b, bed[o + way] - slant)
				top[i] = t
				bed[i] = b
	for i in high.size():
		if not held[i]:
			high[i] = clampf(high[i], bed[i], top[i]) if bed[i] <= top[i] else (bed[i] + top[i]) * 0.5
	var was := high.duplicate()                     # and the creases that leaves are rounded off
	for y in range(1, h - 1):
		for x in range(1, row - 1):
			var i := y * row + x
			if not held[i]:
				high[i] = was[i] * 0.5 + (was[i - 1] + was[i + 1] + was[i - row] + was[i + row]) * 0.125


# ------------------------------------------------------------------ what it looks like

func _paint(own: Dictionary) -> void:
	var rows: Array = own.get("looks", [])
	if rows.is_empty():
		rows = ["grass"]
	var ragged := _noise(int(own.get("seed", 1)) + 2, 9.0)
	var shore := PackedFloat32Array()
	for r: Variant in rows:
		var o: Dictionary = r if r is Dictionary else {"look": str(r)}
		var id := str(o.get("look", "grass"))
		if not looks.has(id):
			looks.append(id)
		var me := looks.find(id)
		if o.has("shore") and shore.is_empty():
			shore = _from_water()
		var lo := Vector2i.ZERO
		var hi := Vector2i(data.width, data.height)
		var mid_ := Vector2.ZERO
		var size := Vector2.ZERO
		if o.has("at"):
			mid_ = Vector2(float(o.at[0]), float(o.at[1]))
			var q: Variant = o.get("r", 20.0)
			size = Vector2(float(q[0]), float(q[1])) if q is Array else Vector2(float(q), float(q))
			lo = Vector2i((mid_ - size * 1.35).floor()).clamp(Vector2i.ZERO, hi)
			hi = Vector2i((mid_ + size * 1.35).ceil()).clamp(Vector2i.ZERO, hi)
		elif o.has("rect"):                          # neatly, to the corner
			lo = Vector2i(int(o.rect[0]), int(o.rect[1])).clamp(Vector2i.ZERO, hi)
			hi = Vector2i(int(o.rect[2]) + 1, int(o.rect[3]) + 1).clamp(Vector2i.ZERO, hi)
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var i := y * row + x
				var n := ragged.get_noise_2d(x, y)
				if o.has("at") and ((Vector2(x, y) - mid_) / size).length() > 1.0 + n * 0.32:
					continue
				if o.has("above") and high[i] < float(o.above) + n * 5.0:
					continue
				if o.has("below") and high[i] > float(o.below) + n * 3.0:
					continue
				if o.has("shore") and shore[i] > float(o.shore) + n * 1.5:
					continue
				if o.has("patches") and n < 1.0 - float(o.patches) * 1.6:
					continue
				if o.has("steep") and _slope(x, y) < float(o.steep) * (1.0 + n * 0.3):
					continue
				if me > 0 and minf(minf(x, data.width - x), minf(y, data.height - y)) < 6.0 + n * 6.0:
					continue                        # beyond the rim it goes on as the first of them
				look[i] = me
	for r: Dictionary in own.get("roads", []):
		var id := str(r.get("look", "dirt"))
		if not looks.has(id):
			looks.append(id)
	for r: Dictionary in own.get("roads", []):      # how far it is to the middle of the road goes from corner to corner, so its edge runs straight
		var me := looks.find(str(r.get("look", "dirt")))
		var wide := float(r.get("wide", 2.0)) * 0.5
		var line: Array = r.line
		for i in line.size() - 1:
			var a := Vector2(float(line[i][0]), float(line[i][1]))
			var b := Vector2(float(line[i + 1][0]), float(line[i + 1][1]))
			var box := Rect2(a, Vector2.ZERO).expand(b).grow(wide + 1.5)
			for y in range(maxi(floori(box.position.y), 0), mini(ceili(box.end.y), data.height) + 1):
				for x in range(maxi(floori(box.position.x), 0), mini(ceili(box.end.x), data.width) + 1):
					var k := clampf(0.5 + (wide - Geometry2D.get_closest_point_to_segment(Vector2(x, y), a, b).distance_to(Vector2(x, y))) * 0.4, 0.0, 1.0)
					if k > paved[y * row + x]:
						paved[y * row + x] = k
						paving[y * row + x] = me


## How many metres it goes up or down from a corner to the next, at the most.
func _slope(x: int, y: int) -> float:
	var i := y * row + x
	var out := 0.0
	if x > 0:
		out = absf(high[i] - high[i - 1])
	if x < data.width:
		out = maxf(out, absf(high[i] - high[i + 1]))
	if y > 0:
		out = maxf(out, absf(high[i] - high[i - row]))
	if y < data.height:
		out = maxf(out, absf(high[i] - high[i + row]))
	return out


## How many cells it is from every corner to the nearest water.
func _from_water() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(high.size())
	out.fill(999.0)
	for y in data.height:
		var line: String = data.storeys[0][y]
		if not line.contains("'") and not line.contains("/"):
			continue
		for x in data.width:
			if LevelData.is_water(line[x]):
				var i := y * row + x
				for k: int in [i, i + 1, i + row, i + row + 1]:
					out[k] = 0.0
	var h := data.height + 1
	for turn in 2:
		var way := 1 if turn == 0 else -1
		for yy in h:
			var y := yy if turn == 0 else h - 1 - yy
			for xx in row:
				var i := y * row + (xx if turn == 0 else row - 1 - xx)
				var o := out[i]
				if xx > 0:
					o = minf(o, out[i - way] + 1.0)
				if yy > 0:
					o = minf(o, out[i - way * row] + 1.0)
				out[i] = o
	return out
