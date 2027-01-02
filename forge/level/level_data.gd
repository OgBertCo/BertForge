class_name LevelData
extends RefCounted
## The text level format (BERT-FORGE §10): an ASCII grid, one char = one 3 m x 3 m cell, storeys
## stacked after lines starting with "---", plus an optional JSON sidecar of the same name.
## The editor and the runtime both use this class, so files round-trip exactly.

const CELL := 3.0
const STOREY := 4.5
const DOOR_H := 3.0
const LOW_WALL_H := 1.1

## Engine-owned characters. group / sub drive the editor palette; "solid" blocks movement.
const CORE := {
	"#": {"name": "Wall", "group": "Terrain", "sub": "Structure", "color": "#6b7080", "solid": true},
	".": {"name": "Floor (roofed)", "group": "Terrain", "sub": "Structure", "color": "#3a3f4c"},
	",": {"name": "Floor (open sky)", "group": "Terrain", "sub": "Structure", "color": "#4d5a48"},
	"~": {"name": "Open air (no floor)", "group": "Terrain", "sub": "Structure", "color": "#1b2a3a"},
	"=": {"name": "Low wall (cover)", "group": "Terrain", "sub": "Structure", "color": "#8a7a5a"},
	"&": {"name": "Breakable wall", "group": "Terrain", "sub": "Destructible", "color": "#7a5a50", "solid": true},
	"_": {"name": "Stairwell hole", "group": "Terrain", "sub": "Vertical", "color": "#101418"},
	">": {"name": "Ramp up toward +X", "group": "Terrain", "sub": "Vertical", "color": "#9a8a50"},
	"<": {"name": "Ramp up toward -X", "group": "Terrain", "sub": "Vertical", "color": "#9a8a50"},
	"V": {"name": "Ramp up toward +Z", "group": "Terrain", "sub": "Vertical", "color": "#9a8a50"},
	"^": {"name": "Ramp up toward -Z", "group": "Terrain", "sub": "Vertical", "color": "#9a8a50"},
	"J": {"name": "Jump pad", "group": "Terrain", "sub": "Vertical", "color": "#40e0a0"},
	"E": {"name": "Elevator shaft", "group": "Terrain", "sub": "Vertical", "color": "#c0a0ff"},
	"`": {"name": "Pit", "group": "Terrain", "sub": "Platforms & pits", "color": "#6f7a99"},
	"\"": {"name": "Platform", "group": "Terrain", "sub": "Platforms & pits", "color": "#4fd0ff"},
	"\\": {"name": "Zipline", "group": "Terrain", "sub": "Ropes & hooks", "color": "#ffd24a"},
	"|": {"name": "Ladder (to the storey above)", "group": "Terrain", "sub": "Vertical", "color": "#c0a070"},
	"'": {"name": "Shallow water", "group": "Terrain", "sub": "Water", "color": "#6ab8d0"},
	"/": {"name": "Deep water", "group": "Terrain", "sub": "Water", "color": "#2a6a9a"},
	"D": {"name": "Door", "group": "Terrain", "sub": "Openings", "color": "#b08040"},
	"1": {"name": "Locked door (red)", "group": "Terrain", "sub": "Openings", "color": "#e04040"},
	"2": {"name": "Locked door (blue)", "group": "Terrain", "sub": "Openings", "color": "#4070e0"},
	"3": {"name": "Locked door (gold)", "group": "Terrain", "sub": "Openings", "color": "#e0b030"},
	"(": {"name": "Window (full)", "group": "Terrain", "sub": "Openings", "color": "#80c0e0", "solid": true},
	"[": {"name": "Window (3/4 sill)", "group": "Terrain", "sub": "Openings", "color": "#80c0e0", "solid": true},
	"{": {"name": "Window (half sill)", "group": "Terrain", "sub": "Openings", "color": "#80c0e0", "solid": true},
	"S": {"name": "Player start / FFA spawn", "group": "Gameplay", "sub": "Spawns", "color": "#40ff80"},
	"R": {"name": "Red team spawn", "group": "Gameplay", "sub": "Spawns", "color": "#ff4040"},
	"B": {"name": "Blue team spawn", "group": "Gameplay", "sub": "Spawns", "color": "#4080ff"},
	"W": {"name": "Wave spawn", "group": "Gameplay", "sub": "Spawns", "color": "#c060ff"},
	"P": {"name": "Response-squad spawn", "group": "Gameplay", "sub": "Spawns", "color": "#ff60c0"},
	"X": {"name": "Exit", "group": "Gameplay", "sub": "Logic", "color": "#ffffff"},
	";": {"name": "Trigger volume", "group": "Gameplay", "sub": "Logic", "color": "#ffe060"},
	"?": {"name": "Interact spot", "group": "Gameplay", "sub": "Logic", "color": "#60ffe0"},
	")": {"name": "Switch", "group": "Gameplay", "sub": "Switches", "color": "#ffb03a"},
	"N": {"name": "NPC", "group": "Gameplay", "sub": "Logic", "color": "#ffa0e0"},
	"O": {"name": "Place for loot", "group": "Gameplay", "sub": "Logic", "color": "#ffffa0"},
	"%": {"name": "Terminal (hack / defend)", "group": "Gameplay", "sub": "Objectives", "color": "#40ffff"},
	"H": {"name": "Escort NPC / hostage", "group": "Gameplay", "sub": "Objectives", "color": "#ffd0a0"},
	"L": {"name": "Collectible", "group": "Gameplay", "sub": "Objectives", "color": "#ffe040"},
	"K": {"name": "Destroy target", "group": "Gameplay", "sub": "Objectives", "color": "#ff8040", "solid": true},
	"Z": {"name": "Hold / defend zone", "group": "Gameplay", "sub": "Objectives", "color": "#80ff40"},
	"!": {"name": "Keycard (red)", "group": "Gameplay", "sub": "Objectives", "color": "#ff6060"},
	"@": {"name": "Keycard (blue)", "group": "Gameplay", "sub": "Objectives", "color": "#6090ff"},
	"$": {"name": "Keycard (gold)", "group": "Gameplay", "sub": "Objectives", "color": "#ffd040"},
	"T": {"name": "Training dummy", "group": "Gameplay", "sub": "Objectives", "color": "#d0a070"},
	"l": {"name": "Hanging light", "group": "Lights", "sub": "Fixtures", "color": "#ffffc0"},
	"x": {"name": "Explosive barrel", "group": "Pickups & hazards", "sub": "Hazards", "color": "#e04020"},
	":": {"name": "Hazard", "group": "Pickups & hazards", "sub": "Hazards", "color": "#a8d040"},
	"h": {"name": "Health +25", "group": "Pickups & hazards", "sub": "Health & armour", "color": "#ff5050"},
	"+": {"name": "Armour +25", "group": "Pickups & hazards", "sub": "Health & armour", "color": "#50a0ff"},
	"a": {"name": "Bullets", "group": "Pickups & hazards", "sub": "Ammo", "color": "#d0c060"},
	"s": {"name": "Shells", "group": "Pickups & hazards", "sub": "Ammo", "color": "#d08040"},
	"*": {"name": "Rockets", "group": "Pickups & hazards", "sub": "Ammo", "color": "#c05030"},
	"c": {"name": "Energy cells", "group": "Pickups & hazards", "sub": "Ammo", "color": "#40e0ff"},
}

const KEY_COLORS := {"1": "red", "2": "blue", "3": "gold", "!": "red", "@": "blue", "$": "gold"}
const RAMP_DIR := {">": Vector2i(1, 0), "<": Vector2i(-1, 0), "V": Vector2i(0, 1), "^": Vector2i(0, -1)}
const WINDOW_SILL := {"(": 0.0, "[": 1.1, "{": 2.2}
const SIDES := {"n": Vector2i(0, -1), "e": Vector2i(1, 0), "s": Vector2i(0, 1), "w": Vector2i(-1, 0)}

var path := ""
var width := 0
var height := 0
var storeys: Array = []         # Array of Array[String] rows
var meta := {}                  # sidecar


static func blank(w: int, h: int, storeys_ := 1, fill := ".") -> LevelData:
	var d := LevelData.new()
	d.width = w
	d.height = h
	for f in storeys_:
		var rows: Array = []
		for y in h:
			var row := ""
			for x in w:
				if f == 0:
					row += "#" if x == 0 or y == 0 or x == w - 1 or y == h - 1 else fill
				else:
					row += "~"
			rows.append(row)
		d.storeys.append(rows)
	d.meta = {"name": "Untitled", "mode": "mission"}
	return d


static func load_file(p: String) -> LevelData:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		push_error("LevelData: cannot open %s" % p)
		return null
	var d := parse(f.get_as_text())
	f.close()
	d.path = p
	var side := sidecar_path(p)
	if FileAccess.file_exists(side):
		var sf := FileAccess.open(side, FileAccess.READ)
		var j: Variant = JSON.parse_string(sf.get_as_text())
		sf.close()
		if j is Dictionary:
			d.meta = j
	if not d.meta.has("name"):
		d.meta["name"] = p.get_file().get_basename().capitalize()
	return d


## The level a scene has been told to play (Game.params): one it was handed, one that came over the net as text, or a
## file. null: none of them.
static func from_params(p: Dictionary, or_else := "") -> LevelData:
	if p.get("level_data") is LevelData:
		return p.level_data
	if p.has("level_text"):
		var d := parse(str(p.level_text))
		d.meta = (p.get("level_meta", {}) as Dictionary).duplicate(true)
		d.path = str(p.get("level", ""))
		return d
	var file := str(p.get("level", or_else))
	return load_file(file) if file != "" else null


static func sidecar_path(p: String) -> String:
	return p.get_basename() + ".json"


static func parse(text: String) -> LevelData:
	var d := LevelData.new()
	var cur: Array = []
	for raw in text.split("\n"):
		var line := raw.trim_suffix("\r")
		if line.begins_with("---"):
			if not cur.is_empty():
				d.storeys.append(cur)
			cur = []
			continue
		if line.strip_edges() == "" and cur.is_empty():
			continue
		if line.strip_edges() == "":
			continue
		cur.append(line)
	if not cur.is_empty():
		d.storeys.append(cur)
	if d.storeys.is_empty():
		d.storeys.append(["#"])
	d.height = 0
	d.width = 0
	for rows: Array in d.storeys:
		d.height = maxi(d.height, rows.size())
		for r: String in rows:
			d.width = maxi(d.width, r.length())
	# pad ragged rows / storeys so every storey is the same size
	for fi in d.storeys.size():
		var rows: Array = d.storeys[fi]
		var fill := "#" if fi == 0 else "~"
		for yi in rows.size():
			var r: String = rows[yi]
			if r.length() < d.width:
				rows[yi] = r + fill.repeat(d.width - r.length())
		while rows.size() < d.height:
			rows.append(fill.repeat(d.width))
	d.meta = {}
	return d


func to_text() -> String:
	var out := PackedStringArray()
	for fi in storeys.size():
		if fi > 0:
			out.append("---")
		for r: String in storeys[fi]:
			out.append(r)
	return "\n".join(out) + "\n"


func save(p := "") -> Error:
	if p != "":
		path = p
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(to_text())
	f.close()
	var sf := FileAccess.open(sidecar_path(path), FileAccess.WRITE)
	if sf == null:
		return FileAccess.get_open_error()
	sf.store_string(JSON.stringify(meta, "  "))
	sf.close()
	return OK


func duplicate_data() -> LevelData:
	var d := LevelData.new()
	d.path = path
	d.width = width
	d.height = height
	for rows: Array in storeys:
		d.storeys.append(rows.duplicate())
	d.meta = meta.duplicate(true)
	return d


## The cells that are something else than in `old`, turned another way or with other options. Both have to be the same size.
func changed_from(old: LevelData) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for f in floors():
		for y in height:
			var was: String = old.storeys[f][y]
			var now: String = storeys[f][y]
			if was != now:
				for x in width:
					if was[x] != now[x]:
						out.append(Vector3i(x, y, f))
	for table: String in ["opts", "rots"]:
		var was: Dictionary = old.meta.get(table, {})
		var now: Dictionary = meta.get(table, {})
		for k: String in was.merged(now):
			if was.get(k) != now.get(k):
				out.append(parse_key(k))
	return out


# ------------------------------------------------------------------ cells

func floors() -> int:
	return storeys.size()


## The storeys with anything at all on them: a level in something high has a good many that are nothing but air.
func used() -> Array[int]:
	var out: Array[int] = []
	for f in storeys.size():
		if (storeys[f] as Array).any(func(r: String) -> bool: return r.count("~") != r.length()):
			out.append(f)
	return out


func inside(x: int, y: int, f: int) -> bool:
	return f >= 0 and f < storeys.size() and x >= 0 and y >= 0 and x < width and y < height


func ch(x: int, y: int, f: int) -> String:
	if not inside(x, y, f):
		return "#" if f == 0 and not meta.has("space") else "~"         # out in space the map just ends
	var r: String = storeys[f][y]
	return r[x]


func set_ch(x: int, y: int, f: int, c: String) -> void:
	if not inside(x, y, f) or c.length() != 1:
		return
	var r: String = storeys[f][y]
	storeys[f][y] = r.substr(0, x) + c + r.substr(x + 1)


static func key(f: int, x: int, y: int) -> String:
	return "%d:%d:%d" % [f, x, y]


static func parse_key(k: String) -> Vector3i:
	var p := k.split(":")
	if p.size() != 3:
		return Vector3i(-1, -1, -1)
	return Vector3i(int(p[1]), int(p[2]), int(p[0]))   # x, y, f


func opts(x: int, y: int, f: int) -> Dictionary:
	var o: Dictionary = meta.get("opts", {})
	return o.get(key(f, x, y), {})


func set_opts(x: int, y: int, f: int, o: Dictionary) -> void:
	if not meta.has("opts"):
		meta["opts"] = {}
	if o.is_empty():
		meta.opts.erase(key(f, x, y))
	else:
		meta.opts[key(f, x, y)] = o


func rot(x: int, y: int, f: int) -> int:
	var r: Dictionary = meta.get("rots", {})
	return int(r.get(key(f, x, y), 0))


func set_rot(x: int, y: int, f: int, r: int) -> void:
	if not meta.has("rots"):
		meta["rots"] = {}
	r = posmod(r, 4)
	if r == 0:
		meta.rots.erase(key(f, x, y))
	else:
		meta.rots[key(f, x, y)] = r


## The hills of the level that's being played (§10.16), null on level ground. GridLevel sees to it.
static var land: Land


## How much higher everything is at this place for the land it stands on.
static func rise(x: float, z: float) -> float:
	return land.at(x, z) if land else 0.0


## World position of a cell centre at floor level (§10.1).
static func cell_center(x: int, y: int, f: int) -> Vector3:
	return Vector3((x + 0.5) * CELL, f * STOREY + (land.mid(x, y) if land else 0.0), (y + 0.5) * CELL)


static func world_to_cell(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x / CELL), floori(p.z / CELL), maxi(floori((p.y - (land.at(p.x, p.z) if land else 0.0) + 0.6) / STOREY), 0))


## Whose floor plan somebody there wants to see: the storey they're on, or, on a roof or in the air, the next one below.
func plan_at(p: Vector3) -> int:
	var c := world_to_cell(p)
	var f := clampi(c.z, 0, floors() - 1)
	while f > 0 and is_void(ch(c.x, c.y, f)):
		f -= 1
	return f


func find_all(c: String) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for f in storeys.size():
		var rows: Array = storeys[f]
		for y in height:
			var r: String = rows[y]
			var i := r.find(c)
			while i >= 0:
				out.append(Vector3i(i, y, f))
				i = r.find(c, i + 1)
	return out


static func is_solid(c: String) -> bool:
	var d: Dictionary = CORE.get(c, {})
	return d.get("solid", false)


static func is_ramp(c: String) -> bool:
	return RAMP_DIR.has(c)


static func is_window(c: String) -> bool:
	return WINDOW_SILL.has(c)


static func is_door(c: String) -> bool:
	return c == "D" or c == "1" or c == "2" or c == "3"


static func is_water(c: String) -> bool:
	return c == "'" or c == "/"


## Cells that nobody can count on standing in: open air, stairwells, pits, and where platforms come and go.
static func is_void(c: String) -> bool:
	return c == "~" or c == "_" or c == "`" or c == "\""


## Has this cell no floor slab? A platform cell can have one under the platform (under_platform).
func no_floor(x: int, y: int, f: int) -> bool:
	return is_void(ch(x, y, f)) and (ch(x, y, f) != "\"" or under_platform(x, y, f) == "")


## Does the floor drop away here, on the lowest storey?
func is_pit(x: int, y: int, f: int) -> bool:
	return f == 0 and (ch(x, y, f) == "`" or ch(x, y, f) == "\"" and under_platform(x, y, f) == "")


## What's under a platform cell: "" for nothing (it's beside a pit or a hole, or it won't always hold), "floor" under one
## that hangs higher up, "hollow" for a dip in the floor that it lies in.
func under_platform(x: int, y: int, f: int) -> String:
	var o := opts(x, y, f)
	var high := float(o.get("height", 0.0))
	if high < 1.0 and str(o.get("platform", "moving")) in ["crumbling", "blinking"]:
		return ""
	var seen := {Vector2i(x, y): true}
	var todo: Array[Vector2i] = [Vector2i(x, y)]
	while not todo.is_empty():
		var at: Vector2i = todo.pop_back()
		for s: Vector2i in SIDES.values():
			var n := at + s
			if seen.has(n) or not inside(n.x, n.y, f):
				continue
			seen[n] = true
			var c := ch(n.x, n.y, f)
			if c == "\"":
				todo.append(n)
			elif is_void(c):
				return ""
	return "floor" if high > 0.35 else "hollow"


## True if a cell has a ceiling over it. "." is roofed, "," and open air are not; anything else
## (doors, markers, enemies, pickups) follows the floor cells around it.
func roofed(x: int, y: int, f: int) -> bool:
	var c := ch(x, y, f)
	if c == ".":
		return true
	if c == "E":
		return ch(x, y, f + 1) != "E"
	if c == "," or c == "~" or c == "_" or c == "J" or is_ramp(c):
		return false
	if c == "|" and (is_void(ch(x, y, f + 1)) or ch(x, y, f + 1) == "|") or c == "/" and ch(x, y, f + 1) == "/":
		return false
	if c == "#" or c == "&" or is_window(c):
		return false
	if (c == "`" or c == "\"") and ch(x, y, f + 1) in ["_", "\""]:         # a way up for a platform
		return false
	var dots := 0
	var commas := 0
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var at := Vector2i(x, y) + d
		while is_water(ch(at.x, at.y, f)) or ch(at.x, at.y, f) in ["`", "\""]:      # a pool or a pit is as open as its banks
			at += d
		var n := ch(at.x, at.y, f)
		if n == ".":
			dots += 1
		elif n == "," or n == "~":
			commas += 1
	if dots == 0 and commas == 0:
		if c == "`" and f + 1 < floors() and is_void(ch(x, y, f + 1)):         # a gorge from wall to wall, with more air above
			return false
		return bool(meta.get("roof_default", mode() == "mission"))
	return dots >= commas


## Walls, windows, locked doors etc. and everything the game marks solid.
func blocks(x: int, y: int, f: int) -> bool:
	var c := ch(x, y, f)
	if is_solid(c):
		return true
	var lc: Dictionary = Registry.level_char(c)
	if lc.get("kind", "") == "prop":
		return bool(Registry.prop(lc.id).get("solid", false))
	return false


## What's in the way of a straight line between two places in the world: "" or a few words for it ("a wall"). A closed
## door counts, glass too; props and whoever walks about don't.
func in_the_way(a: Vector3, b: Vector3) -> String:
	var n := maxi(ceili(a.distance_to(b) / 0.3), 1)
	var was := a
	was.y -= rise(a.x, a.z)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		p.y -= rise(p.x, p.z)
		var x := floori(p.x / CELL)
		var y := floori(p.z / CELL)
		var f := floori(p.y / STOREY)
		var from := floori(was.y / STOREY)
		was = p
		if x < 0 or y < 0 or x >= width or y >= height or f >= floors() and from >= floors():
			continue
		if from != f:
			var over := maxi(from, f)                # the floor between the two
			if over == 0 and not is_pit(x, y, 0) or over > 0 and over < floors() and not no_floor(x, y, over):
				return "a floor"
			if over > 0 and roofed(x, y, over - 1):
				return "a ceiling"
		if f < 0:
			if not is_pit(x, y, 0):
				return "the ground"
			continue
		if f >= floors():
			continue
		var c := ch(x, y, f)
		if c == "." or c == "," or c == "~":
			continue
		var up := p.y - f * STOREY
		if c == "#":
			return "a wall"
		if c == "&":
			return "a wall that can break"
		if is_window(c):
			return "a window"
		if is_door(c):
			return "a door"
		if c == "=" and up < LOW_WALL_H:
			return "a low wall"
		if c == "E":
			return "an elevator"
		if is_ramp(c):
			var d: Vector2i = RAMP_DIR[c]
			var along := (p.x / CELL - x - 0.5) * d.x + (p.z / CELL - y - 0.5) * d.y + 0.5
			if up < STOREY * 0.5 * (along + (1.0 if ch(x - d.x, y - d.y, f) == c else 0.0)):
				return "a ramp"
		elif up < 2.0 and blocks(x, y, f):
			return "something solid"
	return ""


func resize(w: int, h: int) -> void:
	for fi in storeys.size():
		var fill := "#" if fi == 0 else "~"
		var rows: Array = storeys[fi]
		var out: Array = []
		for y in h:
			var r: String = rows[y] if y < rows.size() else ""
			if r.length() < w:
				r += fill.repeat(w - r.length())
			out.append(r.substr(0, w))
		storeys[fi] = out
	width = w
	height = h


func add_storey(at := -1) -> void:
	var rows: Array = []
	for y in height:
		rows.append("~".repeat(width))
	if at < 0 or at >= storeys.size():
		storeys.append(rows)
	else:
		storeys.insert(at, rows)


## A storey more, in the look of the one below it.
func storey_on_top() -> void:
	add_storey()
	var ths: Array = meta.get("themes", [])
	if not ths.is_empty():
		ths.append(ths[ths.size() - 1])


func remove_storey(f: int) -> void:
	if storeys.size() <= 1 or f < 0 or f >= storeys.size():
		return
	storeys.remove_at(f)
	# drop rots / opts on that storey and shift those above down
	for table in ["rots", "opts", "talk"]:
		if not meta.has(table):
			continue
		var nt := {}
		for k: String in meta[table]:
			var c := parse_key(k)
			if c.z == f:
				continue
			nt[key(c.z - 1 if c.z > f else c.z, c.x, c.y)] = meta[table][k]
		meta[table] = nt
	for table in ["areas", "music_zones"]:
		if not meta.has(table):
			continue
		meta[table] = (meta[table] as Array).filter(func(z: Dictionary) -> bool: return int(z.get("storey", -1)) != f)
		for z: Dictionary in meta[table]:
			if int(z.get("storey", -1)) > f:
				z["storey"] = int(z.storey) - 1
	if f < int(meta.get("basements", 0)):
		meta["basements"] = int(meta.basements) - 1
	if f < (meta.get("storey_names", []) as Array).size():
		(meta.storey_names as Array).remove_at(f)


func mode() -> String:
	return meta.get("mode", "mission")


func theme_for(f: int) -> String:
	var t: Array = meta.get("themes", [])
	if f < t.size() and t[f] != "":
		return t[f]
	if not t.is_empty():
		return t[t.size() - 1]
	return Registry.default_theme


## An elevator shaft, ladder or deep water above another of the same has no floor of its own.
func is_shaft_void(x: int, y: int, f: int) -> bool:
	var c := ch(x, y, f)
	return (c == "E" or c == "|" or c == "/") and ch(x, y, f - 1) == c


## The storeys an elevator column at (x, y) stops on, bottom to top, starting at storey f.
func elevator_stops(x: int, y: int, f: int) -> Array:
	var out := []
	var g := f
	while g < floors() and ch(x, y, g) == "E":
		if opts(x, y, g).get("stop", true) != false:
			out.append(g)
		g += 1
	return out


## The lowest storey of the elevator column this cell is in.
func elevator_foot(x: int, y: int, f: int) -> int:
	while f > 0 and ch(x, y, f - 1) == "E":
		f -= 1
	return f


## A bare platform you step on from any side, instead of a car with doors? "elevator": "platform" on any of its
## cells, or "elevators": "platform" in the sidecar for all of them.
func elevator_is_platform(x: int, y: int, f: int) -> bool:
	var g := elevator_foot(x, y, f)
	while ch(x, y, g) == "E":
		var said := str(opts(x, y, g).get("elevator", ""))
		if said != "":
			return said == "platform"
		g += 1
	return str(meta.get("elevators", "")) == "platform"


## The sides an elevator opens to on this storey: what its "doors" option says ("n", "e", "s", "w", or two of
## them), else one side for every place around it that somebody could come from: the one with the most room in
## front, so its door is seen from across the hall and not from along the wall.
func elevator_doors(x: int, y: int, f: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var o := opts(x, y, f)
	if ch(x, y, f) != "E" or o.get("stop", true) == false:
		return out
	var said := str(o.get("doors", ""))
	if said != "":
		for s: String in SIDES:
			if said.contains(s):
				out.append(SIDES[s])
		return out
	var ways: Array = SIDES.values()
	var from := elevator_foot(x, y, f)
	var most := []                    # on how many storeys each side could open: the car needs fewer doors if they agree
	for s: Vector2i in ways:
		var n := 0
		var g := from
		while ch(x, y, g) == "E":
			n += int(_beside_shaft(x + s.x, y + s.y, g))
			g += 1
		most.append(n)
	var done := {}
	for i in 4:
		if done.has(i) or not _beside_shaft(x + ways[i].x, y + ways[i].y, f):
			continue
		# the sides you can walk between round the outside of the shaft share a door
		var group := [i]
		for turn: int in [1, 3]:
			var at := i
			for step in 3:
				var to := (at + turn) % 4
				var corner: Vector2i = ways[at] + ways[to]
				if group.has(to) or not _beside_shaft(x + ways[to].x, y + ways[to].y, f) or not _beside_shaft(x + corner.x, y + corner.y, f):
					break
				group.append(to)
				at = to
		for g: int in group:
			done[g] = true
		if group.size() > 1:
			var room := {}
			for g: int in group:
				room[g] = _room_before(x, y, from, ways[g])
			group.sort_custom(func(a: int, b: int) -> bool:
				return [-most[a], -room[a], a] < [-most[b], -room[b], b])
		out.append(ways[group[0]])
	return out


## How many free cells lie in a row before that side of a shaft, over all its storeys (at most 8 on each).
func _room_before(x: int, y: int, foot: int, way: Vector2i) -> int:
	var n := 0
	var g := foot
	while ch(x, y, g) == "E":
		for i in range(1, 9):
			if not _beside_shaft(x + way.x * i, y + way.y * i, g):
				break
			n += 1
		g += 1
	return n


func _beside_shaft(x: int, y: int, f: int) -> bool:
	return ch(x, y, f) != "E" and Ladder.stands(self, Vector3i(x, y, f))


## False if a shaft's wall is between these two neighbouring cells.
func elevator_lets(a: Vector3i, b: Vector3i) -> bool:
	for way: Array in [[a, b], [b, a]]:
		var c: Vector3i = way[0]
		var to: Vector3i = way[1]
		if to.z != c.z or ch(c.x, c.y, c.z) != "E" or elevator_is_platform(c.x, c.y, c.z):
			continue
		if not elevator_doors(c.x, c.y, c.z).has(Vector2i(to.x - c.x, to.y - c.y)):
			return false
	return true


## The storey at street level: the ones below it are basements ("basements" in the sidecar: how many).
func street() -> int:
	return clampi(int(meta.get("basements", 0)), 0, floors() - 1)


## What a storey is called on buttons and signs: B2, B1, 1, 2 ...
func storey_label(f: int) -> String:
	var below := street()
	return "B%d" % (below - f) if f < below else str(f - below + 1)


## Its name, from the sidecar's "storey_names" (from the bottom up), "" without one.
func storey_name(f: int) -> String:
	var names: Array = meta.get("storey_names", [])
	return str(names[f]) if f >= 0 and f < names.size() else ""


func storey_title(f: int) -> String:
	return storey_label(f) + ("  " + Lang.t(storey_name(f)) if storey_name(f) != "" else "")
