class_name SeenMap
extends RefCounted
## What the player has seen of a level so far (BERT-FORGE §13.8): the rooms they've looked into, and the enemies
## they've laid eyes on lately. The minimap and the big map draw nothing else, unless the player wants the whole
## floor. A room is seen from its doorway: walls and shut doors hide what's behind them, glass doesn't.

const REACH := 16                  # cells: how far a look goes
const LOOK_EVERY := 0.25
const REMEMBER := 3.0              # seconds an enemy stays on the map after you lost sight of it
const FAR := 60.0

const WALL := Color(0.78, 0.81, 0.88, 0.95)
const FLOOR := Color(0.25, 0.28, 0.35, 0.72)
const OPEN_SKY := Color(0.27, 0.34, 0.33, 0.72)
static var STAIRS: Color:
	get: return Color(Palette.of("stairs"), 0.85)
const GLASS := Color(0.50, 0.76, 0.90, 0.9)
static var DOOR: Color:
	get: return Color(Palette.of("door"), 0.95)
static var LADDER: Color:
	get: return Color(Palette.of("ladder"), 0.95)
static var LIFT: Color:
	get: return Color(Palette.of("lift"), 0.95)
const PIT := Color(0.05, 0.05, 0.08, 0.95)
const DECK := Color(0.72, 0.78, 0.88, 0.95)
static var SWITCH: Color:
	get: return Color(Palette.of("switch"), 0.95)
static var ROPE: Color:
	get: return Color(Palette.of("rope"), 0.95)
const SHALLOW := Color(0.40, 0.72, 0.85, 0.7)
const DEEP := Color(0.20, 0.55, 0.85, 0.8)
const NOTHING := Color(0, 0, 0, 0)

enum {OPEN, SHUT, DOORWAY, BRITTLE}

var level: GridLevel
var data: LevelData
var whole := false                 # draw everything, seen or not
var news := 0                      # cells seen so far: it grows while the player gets anywhere new
var spotted := {}                  # enemy (instance id) -> seconds left on the map
var _solid: Array[PackedByteArray] = []
var _cells: Array[PackedByteArray] = []
var _pictures := {}                # [storey, whole] -> {img, tex, stale}
var _t := 0.0
var _from := Vector3i(-1, -1, -1)
var _doors_were := -1


func _init(lv: GridLevel) -> void:
	level = lv
	data = lv.data
	for f in data.floors():
		var s := PackedByteArray()
		s.resize(data.width * data.height)
		var c := s.duplicate()
		for y in data.height:
			for x in data.width:
				s[y * data.width + x] = _kind(data.ch(x, y, f))
		_solid.append(s)
		_cells.append(c)
	lv.cell_changed.connect(_on_cell_changed)
	Game.colors_changed.connect(_repaint)


func _repaint() -> void:
	_pictures.clear()


static func _kind(c: String) -> int:
	if c == "#" or c == "E":
		return SHUT
	if c == "&":
		return BRITTLE
	return DOORWAY if LevelData.is_door(c) else OPEN


func _on_cell_changed(cell: Vector3i) -> void:
	_solid[cell.z][cell.y * data.width + cell.x] = OPEN
	_from = Vector3i(-1, -1, -1)
	for k: Array in _pictures:
		var p: Dictionary = _pictures[k]
		if p.stale:
			continue
		if k[1] != whole:                 # not the one that's drawn now
			p.stale = true
			continue
		if absi(int(k[0]) - cell.z) > 1:
			continue
		for y in range(maxi(cell.y - 1, 0), mini(cell.y + 2, data.height)):           # only round there: a big level takes a while
			for x in range(maxi(cell.x - 1, 0), mini(cell.x + 2, data.width)):
				(p.img as Image).set_pixel(x, y, colour(x, y, k[0]) if seen(Vector3i(x, y, k[0])) else NOTHING)
		p.dirty = true


# ------------------------------------------------------------------ looking

## Every frame. `people`: whoever may show up as a dot (the enemies near enough to matter).
func tick(who: ForgePlayer, real: float, people: Array) -> void:
	for id: int in spotted.keys():
		spotted[id] -= real
		if spotted[id] <= 0.0:
			spotted.erase(id)
	_t -= real
	if _t > 0.0 or who == null or not who.is_alive():
		return
	_t = LOOK_EVERY
	if level.riding(who) == null and Space.on_deck(who.global_position):          # floating past outside isn't having been in there
		look_from(LevelData.world_to_cell(who.global_position))
	for p: Node3D in people:
		if is_instance_valid(p) and sees(who, p, _middle(p), 0.45, FAR):
			spotted[p.get_instance_id()] = REMEMBER


static func _middle(p: Node3D) -> Vector3:
	return p.aim_point() if p.has_method("aim_point") else p.global_position + Vector3.UP


## Is this in front of their eyes, with nothing in between? `cone`: 1 = dead ahead, 0 = all of the front half.
static func sees(who: ForgePlayer, what: Node, at: Vector3, cone := 0.45, far := 45.0) -> bool:
	var eye := who.aim_transform()
	var to := at - eye.origin
	if to.length() > far or (to.length() > 3.0 and (-eye.basis.z).dot(to.normalized()) < cone):
		return false
	var past: Array = [who]
	if what is CollisionObject3D:
		past.append(what)
	return Combat.line_clear(who.get_world_3d().direct_space_state, eye.origin, at, past) and not HazardCloud.blocks(who.get_tree(), eye.origin, at)


## Marks what can be seen from the middle of a cell, all the way round.
func look_from(cell: Vector3i) -> void:
	var f := clampi(cell.z, 0, data.floors() - 1)
	var at := Vector3i(cell.x, cell.y, f)
	var open := _open_doors()
	if (at == _from and open == _doors_were) or not data.inside(at.x, at.y, f):
		return
	_from = at
	_doors_were = open
	_mark(at.x, at.y, f)
	for i in range(-REACH, REACH):
		_ray(at, Vector2(i, -REACH))
		_ray(at, Vector2(REACH, i))
		_ray(at, Vector2(-i, REACH))
		_ray(at, Vector2(-REACH, -i))


func _open_doors() -> int:
	var h := 0
	for k: String in level.doors:
		var d: Variant = level.doors[k]
		if is_instance_valid(d) and d.is_open:
			h += hash(k)
	return h


func _ray(from: Vector3i, by: Vector2) -> void:
	var step := by / REACH
	var p := Vector2(from.x, from.y)
	for i in REACH:
		p += step
		var x := roundi(p.x)
		var y := roundi(p.y)
		if not data.inside(x, y, from.z):
			return
		_mark(x, y, from.z)
		if _hides(x, y, from.z):
			return


func _hides(x: int, y: int, f: int) -> bool:
	match _solid[f][y * data.width + x]:
		OPEN:
			return false
		DOORWAY:
			var d: Variant = level.doors.get(LevelData.key(f, x, y))
			return is_instance_valid(d) and not d.is_open
	return true


func _mark(x: int, y: int, f: int) -> void:
	var i := y * data.width + x
	if _cells[f][i] != 0:
		return
	_put(x, y, f)
	if _solid[f][i] != OPEN:
		return
	# the walls round a floor cell belong to it, or corners would stay blank
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if data.inside(x + dx, y + dy, f) and _solid[f][(y + dy) * data.width + x + dx] == SHUT:
				_put(x + dx, y + dy, f)
	# over an edge you see the floor below
	if f > 0 and LevelData.is_void(data.ch(x, y, f)):
		_mark(x, y, f - 1)


func _put(x: int, y: int, f: int) -> void:
	var i := y * data.width + x
	if _cells[f][i] != 0:
		return
	_cells[f][i] = 1
	news += 1
	var p: Dictionary = _pictures.get([f, false], {})
	if not p.is_empty() and not p.stale:
		(p.img as Image).set_pixel(x, y, colour(x, y, f))
		p.dirty = true


func seen(c: Vector3i) -> bool:
	return data.inside(c.x, c.y, c.z) and (whole or _cells[c.z][c.y * data.width + c.x] != 0)


## Puts part of the level on the map without having been there: a plan on a wall, a hacked camera.
## `what`: "all", a storey ("0", "1"...) or the id of an area.
func reveal(what: String) -> void:
	var rect := Rect2i(0, 0, data.width, data.height)
	var floors := range(data.floors())
	if what.is_valid_int():
		floors = [int(what)]
	elif what != "all":
		var a: Dictionary = {}
		for x: Dictionary in data.meta.get("areas", []):
			if str(x.id) == what:
				a = x
		if a.is_empty():
			return
		rect = area_rect(a).grow(1)
		if int(a.get("storey", -1)) >= 0:
			floors = [int(a.storey)]
	for f: int in floors:
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				if data.inside(x, y, f) and data.ch(x, y, f) != "~":
					_put(x, y, f)


static func area_rect(a: Dictionary) -> Rect2i:
	var r: Array = a.get("rect", [0, 0, -1, -1])
	return Rect2i(int(r[0]), int(r[1]), int(r[2]) - int(r[0]) + 1, int(r[3]) - int(r[1]) + 1)


## The smallest rectangle round what's been seen of a storey, in cells. No size: nothing yet.
func extent(f: int) -> Rect2i:
	var a := Vector2i(data.width, data.height)
	var b := Vector2i(-1, -1)
	for y in data.height:
		for x in data.width:
			if seen(Vector3i(x, y, f)) and colour(x, y, f).a > 0.0:
				a = Vector2i(mini(a.x, x), mini(a.y, y))
				b = Vector2i(maxi(b.x, x), maxi(b.y, y))
	return Rect2i(a, b - a + Vector2i.ONE) if b.x >= 0 else Rect2i()


# ------------------------------------------------------------------ pictures

## A storey as a picture, one pixel to a cell: draw it with hard pixels.
func picture(f: int) -> Texture2D:
	var k := [f, whole]
	if not _pictures.has(k):
		_pictures[k] = {"img": Image.create_empty(data.width, data.height, false, Image.FORMAT_RGBA8), "tex": null, "stale": true, "dirty": true}
	var p: Dictionary = _pictures[k]
	var img: Image = p.img
	if p.stale:
		for y in data.height:
			for x in data.width:
				img.set_pixel(x, y, colour(x, y, f) if seen(Vector3i(x, y, f)) else NOTHING)
		p.stale = false
		p.dirty = true
	if p.dirty:
		p.dirty = false
		if p.tex == null:
			p.tex = ImageTexture.create_from_image(img)
		else:
			(p.tex as ImageTexture).update(img)
	return p.tex


## What a cell looks like on the map.
func colour(x: int, y: int, f: int) -> Color:
	var c := data.ch(x, y, f)
	if c == "#":
		return WALL if _is_edge(x, y, f) else NOTHING
	if c == "&":
		return FLOOR if level._broken.has(LevelData.key(f, x, y)) else WALL
	if LevelData.KEY_COLORS.has(c) and LevelData.is_door(c):
		return Door.LOCK_COLORS[LevelData.KEY_COLORS[c]]
	if LevelData.is_door(c):
		return DOOR
	if LevelData.is_window(c):
		return GLASS
	if c == "E":
		return LIFT
	if c == "|":
		return LADDER
	if c == "'":
		return SHALLOW
	if c == "/":
		return DEEP
	if LevelData.is_ramp(c):
		return STAIRS
	if c == Switch.CHAR:
		return SWITCH
	if c == MovingPlatform.CHAR:
		return DECK
	if LevelData.is_void(c):
		return PIT if data.is_pit(x, y, f) else (Color(FLOOR, 0.25) if c == "_" or c == "`" else NOTHING)
	if f == 0 and c == "," and level.land:
		return Color(level.land.on_map(x, y).lerp(OPEN_SKY, 0.3), 0.86)
	return FLOOR if data.roofed(x, y, f) else OPEN_SKY


## What stands in a cell, as far as MapDraw.symbol() has something for it.
func kind(x: int, y: int, f: int) -> String:
	var c := data.ch(x, y, f)
	return "ladder" if c == "|" else "switch" if c == Switch.CHAR else "platform" if c == MovingPlatform.CHAR else "stairs" if LevelData.is_ramp(c) else ""


## Solid rock with nothing but rock around it is no wall anybody could see.
func _is_edge(x: int, y: int, f: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if data.inside(x + dx, y + dy, f) and not data.ch(x + dx, y + dy, f) in ["#", "~"]:
				return true
	return false


# ------------------------------------------------------------------ checkpoints

func save_state() -> Dictionary:
	return {"cells": _cells.map(func(c: PackedByteArray) -> PackedByteArray: return c.duplicate())}


func load_state(d: Dictionary) -> void:
	var c: Array = d.get("cells", [])
	if c.size() != _cells.size():
		return
	news = 0
	for f in c.size():
		if (c[f] as PackedByteArray).size() == _cells[f].size():
			_cells[f] = (c[f] as PackedByteArray).duplicate()
		news += _cells[f].count(1)
	_from = Vector3i(-1, -1, -1)
	for k: Array in _pictures:
		_pictures[k].stale = true
