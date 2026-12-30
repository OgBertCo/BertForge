class_name LevelPiece
extends RefCounted
## A piece of a level (BERT-FORGE §11.4): what the editor copies, moves, pastes and saves as a room. It's a small
## LevelData of its own, its corner at 0, 0 and its lowest storey 0, with everything that was in it: cells and their
## options, props, lights, areas, music zones and cutscene marks. So a saved room is a level file like any other
## (sidecar "mode": "room"), and a level written by a script can be put together from them:
##
##   var office := LevelData.load_file("res://game/rooms/office.txt")
##   LevelPiece.place(level, LevelPiece.turned(office, 1), Vector3i(12, 4, 0))        # x, y, storey

const NOTHING := "~"
const KEYED := ["opts", "rots", "talk"]                    # sidecar tables by cell
const FREE := ["props", "marks"]                           # and by position
const ZONES := ["areas", "music_zones"]                    # and by rectangle
const WIRES := ["clocks", "wires"]                         # and by the name of a wire (§10.11)
const TURN := {">": "V", "V": "<", "<": "^", "^": ">"}     # clockwise, seen from above
const SIDE := {"n": "e", "e": "s", "s": "w", "w": "n"}
## Cells that look the same from every side, or that go by the walls beside them. The rest has a rot to turn.
const STILL := "#.,~_`\"&J|ED123([{><V^xh+as*c!@$LlOX\\"


# ------------------------------------------------------------------ out of a level

## Copies a box of cells, both corners included.
static func take(d: LevelData, a: Vector3i, b: Vector3i) -> LevelData:
	var lo := Vector3i(maxi(mini(a.x, b.x), 0), maxi(mini(a.y, b.y), 0), maxi(mini(a.z, b.z), 0))
	var hi := Vector3i(mini(maxi(a.x, b.x), d.width - 1), mini(maxi(a.y, b.y), d.height - 1), mini(maxi(a.z, b.z), d.floors() - 1))
	var p := LevelData.new()
	p.width = hi.x - lo.x + 1
	p.height = hi.y - lo.y + 1
	p.meta = {"name": "Piece", "mode": "room", "themes": range(lo.z, hi.z + 1).map(func(f: int) -> String: return d.theme_for(f))}
	for f in range(lo.z, hi.z + 1):
		var rows: Array = []
		for y in range(lo.y, hi.y + 1):
			rows.append((d.storeys[f][y] as String).substr(lo.x, p.width))
		p.storeys.append(rows)
	for t: String in KEYED:
		for k: String in d.meta.get(t, {}):
			var c := LevelData.parse_key(k)
			if _within(c, lo, hi):
				_table(p, t)[LevelData.key(c.z - lo.z, c.x - lo.x, c.y - lo.y)] = _copy(d.meta[t][k])
	for t: String in FREE:
		for x: Dictionary in d.meta.get(t, []):
			if _within(cell_of(d, x), lo, hi):
				var y := x.duplicate(true)
				_shift(y, Vector3(-lo.x * LevelData.CELL, -lo.z * LevelData.STOREY, -lo.y * LevelData.CELL))
				_list(p, t).append(y)
	for t: String in ZONES:
		for z: Dictionary in d.meta.get(t, []):
			var r := SeenMap.area_rect(z)
			var f := int(z.get("storey", -1))
			if Rect2i(lo.x, lo.y, p.width, p.height).encloses(r) and (f < 0 or f >= lo.z and f <= hi.z):
				var y := z.duplicate(true)
				y["rect"] = [r.position.x - lo.x, r.position.y - lo.y, r.end.x - 1 - lo.x, r.end.y - 1 - lo.y]
				if f >= 0:
					y["storey"] = f - lo.z
				_list(p, t).append(y)
	for c in p.find_all("|"):
		if c.z == 0 or p.ch(c.x, c.y, c.z - 1) != "|":
			_aim_ladder(p, c, Ladder.new(d, c + lo).dir)
	for w: String in Wires.of(p):
		for t: String in WIRES:
			if (d.meta.get(t, {}) as Dictionary).has(w):
				_table(p, t)[w] = _copy(d.meta[t][w])
	return p


## One thing by itself, in an empty cell.
static func of_free(d: LevelData, table: String, x: Dictionary) -> LevelData:
	var c := cell_of(d, x)
	var p := LevelData.new()
	p.width = 1
	p.height = 1
	p.storeys = [[NOTHING]]
	p.meta = {"name": "Piece", "mode": "room", "themes": [d.theme_for(c.z)]}
	var y := x.duplicate(true)
	_shift(y, Vector3(-c.x * LevelData.CELL, -c.z * LevelData.STOREY, -c.y * LevelData.CELL))
	_list(p, table).append(y)
	return p


## Which cell something placed freely is in.
static func cell_of(d: LevelData, x: Dictionary) -> Vector3i:
	var at: Array = x.get("pos", [0, 0, 0])
	return Vector3i(floori(float(at[0]) / LevelData.CELL), floori(float(at[2]) / LevelData.CELL),
		clampi(floori((float(at[1]) + 0.05) / LevelData.STOREY), 0, d.floors() - 1))


## Empties a box as the eraser would: bare floor on the lowest storey, open air above, and nothing on it.
static func clear(d: LevelData, a: Vector3i, b: Vector3i) -> void:
	var lo := Vector3i(mini(a.x, b.x), mini(a.y, b.y), mini(a.z, b.z))
	var hi := Vector3i(maxi(a.x, b.x), maxi(a.y, b.y), maxi(a.z, b.z))
	for f in range(maxi(lo.z, 0), mini(hi.z, d.floors() - 1) + 1):
		for y in range(maxi(lo.y, 0), mini(hi.y, d.height - 1) + 1):
			for x in range(maxi(lo.x, 0), mini(hi.x, d.width - 1) + 1):
				if d.ch(x, y, f) != NOTHING:
					d.set_ch(x, y, f, "." if f == 0 else NOTHING)
	for t: String in KEYED:
		for k: String in (d.meta.get(t, {}) as Dictionary).keys():
			if _within(LevelData.parse_key(k), lo, hi):
				d.meta[t].erase(k)
	for t: String in FREE:
		if d.meta.has(t):
			d.meta[t] = (d.meta[t] as Array).filter(func(x: Dictionary) -> bool: return not _within(cell_of(d, x), lo, hi))
	for t: String in ZONES:
		if d.meta.has(t):
			d.meta[t] = (d.meta[t] as Array).filter(func(z: Dictionary) -> bool:
				var f := int(z.get("storey", -1))
				return not (Rect2i(lo.x, lo.y, hi.x - lo.x + 1, hi.y - lo.y + 1).encloses(SeenMap.area_rect(z)) and (f < 0 or f >= lo.z and f <= hi.z)))
			if (d.meta[t] as Array).is_empty():
				d.meta.erase(t)


# ------------------------------------------------------------------ into a level

## Puts a piece down with its corner at `at`, and says which cells it wrote. Open air (~) in it leaves what's there,
## unless `air`. The level grows if it has to, and gets the storeys it needs. Props standing where the piece goes
## make way. A mission keeps the player start it has. Areas and marks whose name is taken get another. So do the switches
## that come with what they work, unless it's only being `moved`: a copied lever by itself works what the first one does.
static func place(d: LevelData, p: LevelData, at: Vector3i, air := false, moved := false) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	if not moved:
		p = _with_wires_of_its_own(d, p)
	if at.x + p.width > d.width or at.y + p.height > d.height:
		d.resize(maxi(d.width, at.x + p.width), maxi(d.height, at.y + p.height))
	while d.floors() < at.z + storeys_of(p):
		d.storey_on_top()
	var spare := starts_elsewhere(d, p, at)
	var wrote := {}
	for f in p.floors():
		for y in p.height:
			for x in p.width:
				var c := p.ch(x, y, f)
				var to := at + Vector3i(x, y, f)
				if c == NOTHING and not air or not d.inside(to.x, to.y, to.z):
					continue
				if c == "S" and spare:
					c = "." if p.roofed(x, y, f) else ","
				d.set_ch(to.x, to.y, to.z, c)
				var from := LevelData.key(f, x, y)
				var k := LevelData.key(to.z, to.x, to.y)
				for t: String in KEYED:
					if d.meta.has(t):
						d.meta[t].erase(k)
					if (p.meta.get(t, {}) as Dictionary).has(from) and c == p.ch(x, y, f):
						_table(d, t)[k] = _copy(p.meta[t][from])
				wrote[to] = true
				out.append(to)
	if d.meta.has("props"):
		d.meta["props"] = (d.meta.props as Array).filter(func(x: Dictionary) -> bool: return not wrote.has(cell_of(d, x)))
	for t: String in FREE:
		for x: Dictionary in p.meta.get(t, []):
			var y := x.duplicate(true)
			_shift(y, Vector3(at.x * LevelData.CELL, at.z * LevelData.STOREY, at.y * LevelData.CELL))
			if t == "marks":
				y["name"] = _free_name(d.meta.get(t, []), "name", str(y.get("name", "mark")))
			_list(d, t).append(y)
	for t: String in ZONES:
		for z: Dictionary in p.meta.get(t, []):
			var y := z.duplicate(true)
			var r := SeenMap.area_rect(z)
			y["rect"] = [r.position.x + at.x, r.position.y + at.y, r.end.x - 1 + at.x, r.end.y - 1 + at.y]
			if int(z.get("storey", -1)) >= 0:
				y["storey"] = int(z.storey) + at.z
			if z.has("id"):
				y["id"] = _free_name(d.meta.get(t, []), "id", str(z.id))
			_list(d, t).append(y)
	for c in p.find_all("|"):
		if c.z == 0 or p.ch(c.x, c.y, c.z - 1) != "|":
			_aim_ladder(d, c + at, Ladder.new(p, c).dir)
	for t: String in WIRES:
		for w: String in p.meta.get(t, {}):
			if not _table(d, t).has(w):
				_table(d, t)[w] = _copy(p.meta[t][w])
	return out


static func _with_wires_of_its_own(d: LevelData, p: LevelData) -> LevelData:
	var mine := Wires.of(p)
	var there := Wires.of(d)
	var q := p
	for w: String in mine:
		if not there.has(w) or (mine[w].to as Array).is_empty() or (mine[w].from as Array).is_empty() and not Wires.turned_elsewhere(p, w):
			continue
		if q == p:
			q = p.duplicate_data()
		var i := 2
		while there.has("%s_%d" % [w, i]) or mine.has("%s_%d" % [w, i]):
			i += 1
		Wires.rename(q, w, "%s_%d" % [w, i])
	return q


## Would the piece bring a second player start into a mission?
static func starts_elsewhere(d: LevelData, p: LevelData, at: Vector3i) -> bool:
	return d.mode() != "arena" and not p.find_all("S").is_empty() and d.find_all("S").any(func(c: Vector3i) -> bool:
		return p.ch(c.x - at.x, c.y - at.y, c.z - at.z) == NOTHING or not p.inside(c.x - at.x, c.y - at.y, c.z - at.z))


## How many of its storeys have something in them, counted from the lowest.
static func storeys_of(p: LevelData) -> int:
	for f in range(p.floors() - 1, 0, -1):
		if (p.storeys[f] as Array).any(func(r: String) -> bool: return r.replace(NOTHING, "") != "") or not _free_on(p, f).is_empty():
			return f + 1
	return 1


static func _free_on(p: LevelData, f: int) -> Array:
	var out := []
	for t: String in FREE:
		out.append_array((p.meta.get(t, []) as Array).filter(func(x: Dictionary) -> bool: return cell_of(p, x).z == f))
	return out


# ------------------------------------------------------------------ turning

## The piece a quarter turn clockwise, as often as you like: ramps, doors of elevators, props and all.
static func turned(p: LevelData, times := 1) -> LevelData:
	var out := p.duplicate_data()
	for i in posmod(times, 4):
		out = _moved(out, false)
	return out


## The piece as in a mirror: east and west change places.
static func mirrored(p: LevelData) -> LevelData:
	return _moved(p, true)


static func _moved(p: LevelData, mirror: bool) -> LevelData:
	var q := LevelData.new()
	q.path = p.path
	q.width = p.width if mirror else p.height
	q.height = p.height if mirror else p.width
	q.meta = p.meta.duplicate(true)
	var to := func(c: Vector3i) -> Vector3i:
		return Vector3i(p.width - 1 - c.x, c.y, c.z) if mirror else Vector3i(p.height - 1 - c.y, c.x, c.z)
	for f in p.floors():
		var rows: Array = []
		for y in q.height:
			var row := ""
			for x in q.width:
				var c: String = p.storeys[f][y][p.width - 1 - x] if mirror else p.storeys[f][p.height - 1 - x][y]
				row += ({">": "<", "<": ">"} if mirror else TURN).get(c, c)
			rows.append(row)
		q.storeys.append(rows)
	for t: String in KEYED:
		if not p.meta.has(t):
			continue
		q.meta[t] = {}
		for k: String in p.meta[t]:
			var n: Vector3i = to.call(LevelData.parse_key(k))
			q.meta[t][LevelData.key(n.z, n.x, n.y)] = _copy(p.meta[t][k])
	for f in p.floors():
		for y in p.height:
			for x in p.width:
				var c := p.ch(x, y, f)
				var n: Vector3i = to.call(Vector3i(x, y, f))
				if has_way(c):
					q.set_rot(n.x, n.y, n.z, -p.rot(x, y, f) if mirror else p.rot(x, y, f) + 1)
					if mirror and c in [";", "Z", "X"] and p.opts(x, y, f).has("dx"):
						q.opts(n.x, n.y, n.z)["dx"] = -float(p.opts(x, y, f).dx)
				elif c == MovingPlatform.CHAR:
					var o := q.opts(n.x, n.y, n.z)
					if o.has("stops"):
						o["stops"] = (o.stops as Array).map(func(s: Array) -> Array: return ([_back(s[0]), s[1]] if mirror else [_back(s[1]), s[0]]) + s.slice(2))
					if not mirror and (o.has("w") or o.has("d")):
						var wide: Variant = o.get("w", 1.0)
						o["w"] = o.get("d", 1.0)
						o["d"] = wide
				elif c == Zipline.CHAR and p.opts(x, y, f).get("to") is Array:
					var way: Array = p.opts(x, y, f).to
					q.opts(n.x, n.y, n.z)["to"] = ([_back(way[0]), way[1]] if mirror else [_back(way[1]), way[0]]) + way.slice(2)
				elif c == "E" and p.opts(x, y, f).has("doors"):
					var said := str(p.opts(x, y, f).doors)
					var now := ""
					for s: String in ["n", "s", "e", "w"]:
						for was: String in said:
							if ({"n": "n", "s": "s", "e": "w", "w": "e"} if mirror else SIDE).get(was, "") == s:
								now += s
					q.opts(n.x, n.y, n.z)["doors"] = now
	if (q.meta.get("rots", {}) as Dictionary).is_empty():
		q.meta.erase("rots")
	for t: String in FREE:
		for x: Dictionary in q.meta.get(t, []):
			var at: Array = x.get("pos", [0, 0, 0])
			x["pos"] = [_round(p.width * LevelData.CELL - float(at[0])), at[1], at[2]] if mirror else [_round(p.height * LevelData.CELL - float(at[2])), at[1], at[0]]
			if x.has("yaw") or not x.has("light") and not x.has("grapple"):
				x["yaw"] = fposmod(-float(x.get("yaw", 0.0)) if mirror else float(x.get("yaw", 0.0)) - 90.0, 360.0)
	for t: String in ZONES:
		for z: Dictionary in q.meta.get(t, []):
			var r := SeenMap.area_rect(z)
			var a: Vector3i = to.call(Vector3i(r.position.x, r.position.y, 0))
			var b: Vector3i = to.call(Vector3i(r.end.x - 1, r.end.y - 1, 0))
			z["rect"] = [mini(a.x, b.x), mini(a.y, b.y), maxi(a.x, b.x), maxi(a.y, b.y)]
	for c in p.find_all("|"):
		if c.z == 0 or p.ch(c.x, c.y, c.z - 1) != "|":
			var way := Ladder.new(p, c).dir
			_aim_ladder(q, to.call(c), Vector3(-way.x, 0, way.z) if mirror else Vector3(-way.z, 0, way.x))
	return q


## Does it matter which way this cell faces?
static func has_way(c: String) -> bool:
	return not STILL.contains(c) and Registry.level_char(c).get("kind", "") != "pickup"


## A ladder's rot counts through the walls that would do, so the same number means another wall somewhere else.
static func _aim_ladder(d: LevelData, c: Vector3i, way: Vector3) -> void:
	var was := d.rot(c.x, c.y, c.z)
	for r: int in [was, 0, 1, 2, 3]:
		d.set_rot(c.x, c.y, c.z, r)
		if Ladder.new(d, c).dir.is_equal_approx(way):
			return
	d.set_rot(c.x, c.y, c.z, was)


# ------------------------------------------------------------------ what's in it

## The same piece without its furniture (props, lights) or without what belongs to the game that's played in it
## (enemies, people, pickups, markers, areas, marks). Floor takes their place.
static func without(p: LevelData, furniture: bool, play: bool) -> LevelData:
	var q := p.duplicate_data()
	for f in p.floors():
		for y in p.height:
			for x in p.width:
				var kind := kind_of(p.ch(x, y, f))
				if kind == "furniture" and furniture or play and not kind in ["", "furniture"]:
					q.set_ch(x, y, f, "." if p.roofed(x, y, f) else ",")
					q.set_opts(x, y, f, {})
					q.set_rot(x, y, f, 0)
	if furniture:
		q.meta["props"] = (q.meta.get("props", []) as Array).filter(func(x: Dictionary) -> bool: return x.has("grapple"))
		if q.meta.props.is_empty():
			q.meta.erase("props")
	if play:
		for t: String in ["marks", "areas", "music_zones", "talk"]:
			q.meta.erase(t)
	return q


## "" for the building itself, else "furniture", "enemies", "people", "pickups", "hazards" or "markers".
static func kind_of(c: String) -> String:
	var core: Dictionary = LevelData.CORE.get(c, {})
	if core.get("group", "") == "Terrain":
		return ""
	if core.is_empty():
		return {"enemy": "enemies", "pickup": "pickups", "prop": "furniture"}.get(str(Registry.level_char(c).get("kind", "")), "markers")
	if c == "l":
		return "furniture"
	if c in ["N", "H"]:
		return "people"
	if core.sub == "Hazards":
		return "hazards"
	return "pickups" if core.group == "Pickups & hazards" or c in ["!", "@", "$", "L"] else "markers"


## {kind: how many}, only what there is.
static func tally(p: LevelData) -> Dictionary:
	var out := {}
	for rows: Array in p.storeys:
		for r: String in rows:
			for c in r:
				var k := kind_of(c)
				if k != "":
					out[k] = int(out.get(k, 0)) + 1
	for x: Dictionary in p.meta.get("props", []):
		out["furniture"] = int(out.get("furniture", 0)) + 1
	for t: Array in [["areas", "areas"], ["music_zones", "music zones"], ["marks", "cutscene marks"]]:
		if not (p.meta.get(t[0], []) as Array).is_empty():
			out[t[1]] = (p.meta[t[0]] as Array).size()
	return out


## In words: "12 x 8 cells, 2 storeys: 3 enemies, 14 furniture".
static func about(p: LevelData) -> String:
	var n := tally(p)
	var one := {"furniture": "piece of furniture", "enemies": "enemy", "people": "person", "pickups": "pickup", "hazards": "hazard",
		"markers": "marker", "areas": "area", "music zones": "music zone", "cutscene marks": "cutscene mark"}
	var bits: Array = n.keys().map(func(k: String) -> String: return "%d %s" % [n[k], one[k] if n[k] == 1 else ("pieces of furniture" if k == "furniture" else k)])
	return "%d x %d cells%s%s" % [p.width, p.height, ", %d storeys" % p.floors() if p.floors() > 1 else "", ": " + ", ".join(PackedStringArray(bits)) if not bits.is_empty() else ""]


# ------------------------------------------------------------------ saved rooms

const OWN := "user://rooms"          # rooms made in a finished game, by whoever plays it


## The rooms that belong to the game (manifest: PATHS "rooms") and come along in a build.
static func game_rooms_dir() -> String:
	return Registry.path("rooms", "res://game/rooms")


## Where a new one is saved.
static func rooms_dir() -> String:
	return game_rooms_dir() if OS.has_feature("editor") else OWN


## Paths of every saved room.
static func rooms() -> Array[String]:
	var out: Array[String] = []
	for dir: String in [game_rooms_dir(), OWN]:
		if DirAccess.dir_exists_absolute(dir):
			for f in DirAccess.get_files_at(dir):
				if f.ends_with(".txt"):
					out.append(dir.path_join(f))
	return out


## Saves a piece as a room and returns its path, "" if it couldn't.
static func save_room(p: LevelData, name: String, group := "", about_ := "", dir := rooms_dir()) -> String:
	var q := p.duplicate_data()
	q.meta["name"] = name
	q.meta["mode"] = "room"
	for k: Array in [["group", group], ["about", about_]]:
		if str(k[1]).strip_edges() != "":
			q.meta[k[0]] = str(k[1]).strip_edges()
		else:
			q.meta.erase(k[0])
	return q.path if q.save(room_path(name, dir)) == OK else ""


static func room_path(name: String, dir := rooms_dir()) -> String:
	var id := ""
	for c in name.strip_edges().to_lower().replace(" ", "_"):
		if "abcdefghijklmnopqrstuvwxyz0123456789_-".contains(c):
			id += c
	return dir.path_join((id if id != "" else "room") + ".txt")


# ------------------------------------------------------------------ helpers

static func _within(c: Vector3i, lo: Vector3i, hi: Vector3i) -> bool:
	return c.x >= lo.x and c.y >= lo.y and c.z >= lo.z and c.x <= hi.x and c.y <= hi.y and c.z <= hi.z


static func _table(d: LevelData, t: String) -> Dictionary:
	if not d.meta.has(t):
		d.meta[t] = {}
	return d.meta[t]


static func _list(d: LevelData, t: String) -> Array:
	if not d.meta.has(t):
		d.meta[t] = []
	return d.meta[t]


static func _copy(v: Variant) -> Variant:
	return v.duplicate(true) if v is Dictionary or v is Array else v


static func _shift(x: Dictionary, by: Vector3) -> void:
	var at: Array = x.get("pos", [0, 0, 0])
	x["pos"] = [_round(float(at[0]) + by.x), _round(float(at[1]) + by.y), _round(float(at[2]) + by.z)]


## The other way, and nothing stays nothing.
static func _back(v: Variant) -> Variant:
	return v if v == 0 else -v


static func _round(v: float) -> float:
	return snappedf(v, 0.001)


static func _free_name(taken: Array, key: String, name: String) -> String:
	var used := taken.map(func(x: Dictionary) -> String: return str(x.get(key, "")))
	if not used.has(name):
		return name
	var cut := name.rfind("_")
	var stem := name.substr(0, cut) if cut > 0 and name.substr(cut + 1).is_valid_int() else name
	var i := 2
	while used.has("%s_%d" % [stem, i]):
		i += 1
	return "%s_%d" % [stem, i]
