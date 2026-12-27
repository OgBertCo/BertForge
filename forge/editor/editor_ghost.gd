class_name EditorGhost
extends Node3D
## What the brush would put down, see-through, before it's put down (BERT-FORGE §11.1). Cell brushes are really
## placed, in a copy of the level, by the same function a click uses, and only what comes out different is built:
## so a ramp shows its hole and its landing, a door its frame, a wall its faces, an elevator all its floors. A
## dragged rectangle shows everything it will fill. A wall, or anything else that has to go for it, is taken out of
## the picture meanwhile. It also shines faintly through what stands in front of it.
##
## A piece being placed (EditorPieces) goes the same way: the level is built as it would be with it, wherever it is
## at the moment. The people and things in it are built once and move along.

const MOST := 400                # cells of a rectangle that are still built: beyond that only the flat square
const MOST_MODELS := 60          # and of people and things
const ZONE := 3.0                # how high an area being drawn stands
const MOST_THINGS := 150         # in a piece

var ed: LevelEditor
var _of: Array = []              # what the model was built for
var _model: Node3D
var _after: LevelData            # the level as it would be
var _cut := {}                   # cells of the level that are left out while it shows
var _hidden: Array[Node3D] = []  # the blocks and models of the level that stand aside for it
var _room_for := {}              # cells a piece takes: the props standing there go too
var _things: Node3D              # who and what is in the piece
var _things_of: Array = []


func refresh() -> void:
	var kind := str(ed.brush.get("kind", ""))
	var free := kind in ["prop", "mark", "light", "hook", "watch", "stand"]
	var piece := ed.pieces.placing()
	var on: bool = ed.tool in ["paint", "rect"] and not ed._stroke_erase and ed.marks.looking < 0 and (piece or not ed._mouse_over_ui())
	if kind == "zone":
		on = on and ed._rect_from.x >= 0
	if not piece and _things:
		_things.queue_free()
		_things = null
	if not on or not free and not piece and ed._hover.x < 0:
		_drop()
		return
	var want := [ed.brush.get("id", "")]
	if piece:
		want.append_array([ed.pieces.at, ed.pieces.version, ed.pieces.air, ed.pieces.held, ed.version, ed.drawn, ed.hide_roofs])
	elif not free:
		want.append_array([ed._rect_from, ed._hover, ed.brush_rot, ed.lift_doors, ed.version, ed.drawn, ed.hide_roofs])
	if want != _of:
		var fresh := make()
		if fresh == null and ed._rebuild_t >= 0.0:
			return                        # just placed: this one stands in for it until the level is drawn again
		_drop()
		_of = want
		_model = fresh
		if _model:
			add_child(_model)
			_glaze(_model, 0.2 if _cut.values().has(true) else 0.4)       # in the tree: some build themselves only there
			_make_room()
	if free and _model:
		_model.position = ed._prop_cursor()
		if ed.brush.get("mark", "") == "camera":
			_model.position.y += EditorMarks.EYE
		elif kind in ["light", "hook"]:
			_model.position.y = ed.hang_height()
		_model.rotation.y = deg_to_rad(ed.prop_yaw) if not kind in ["light", "hook"] else 0.0
		if kind in ["watch", "stand"]:         # on the wall beside it, if there is one
			var row := ed.watch_row() if kind == "watch" else ed.stand_row()
			_model.position = GrapplePoint.at(row)
			_model.rotation.y = deg_to_rad(float(row.get("yaw", 0.0)))


func shows() -> bool:
	return _model != null


func _drop() -> void:
	_of = []
	if _model:
		_model.queue_free()
		_model = null
	if _things:
		_things.visible = false
	for n in _hidden:
		if is_instance_valid(n):
			n.visible = true
	_hidden.clear()


## Takes what it replaces out of the picture: the blocks of the level round it are swapped for some without it.
func _make_room() -> void:
	if _things:
		_things.visible = true
	for n: Node3D in ed._props.get_children() if not _room_for.is_empty() else []:
		if n.visible and _room_for.has(LevelPiece.cell_of(ed.data, ed.data.meta.props[int(n.get_meta("prop_index"))])):
			n.visible = false
			_hidden.append(n)
	if _cut.is_empty():
		return
	for n: Node3D in ed._markers.get_children():
		if n.visible and _cut.has(n.get_meta("cell", Vector3i(-1, -1, -1))):
			n.visible = false
			_hidden.append(n)
	var over := {}
	for c: Vector3i in _cut:
		if _cut[c]:
			for to: Vector3i in [c, c + Vector3i(1, 0, 0), c - Vector3i(1, 0, 0), c + Vector3i(0, 1, 0), c - Vector3i(0, 1, 0), c + Vector3i(0, 0, 1), c - Vector3i(0, 0, 1)]:
				over[LevelMesher.block_of(to)] = true
	var m := _mesher(_after)
	m.max_storey = ed.data.floors() - 1 if ed.show_upper else ed.storey
	var solid := {}
	for c: Vector3i in _cut:
		if _cut[c]:
			solid[c] = true
	for b: Vector3i in over:
		var there: Node3D = ed.blocks.get(b)
		if there and is_instance_valid(there):
			there.visible = false
			_hidden.append(there)
			_model.add_child(m.block(b, solid))


func _mesher(d: LevelData) -> LevelMesher:
	var m := LevelMesher.new(d)
	m.hide_roof_storey = ed.storey if ed.hide_roofs else -1
	return m


## The model for the brush where the cursor is, null if it wouldn't change anything there.
func make() -> Node3D:
	_cut = {}
	_room_for = {}
	match str(ed.brush.get("kind", "")):
		"room":
			return _piece() if ed.pieces.placing() else null
		"prop", "mark":
			var n := Node3D.new()
			var m := PreviewRenderer.build_model(ed.brush)
			m.rotation.y = PI if ed.brush.kind == "prop" else 0.0
			n.add_child(m)
			n.add_child(_plain(PreviewRenderer.facing_arrow(Color(ed.brush.get("color", "#ffffff")))))
			return n
		"hook":
			return GrapplePoint.stand_in({"grapple": ed.brush.hook})
		"watch", "stand":
			return PreviewRenderer.build_model(ed.brush)
		"light":
			var c: Array = ed.brush.light
			var n := LevelEditor.light_model(Color(float(c[0]), float(c[1]), float(c[2])), 2.2, 9.0)
			return n
		"zone":
			return _zone(_corner(false), _corner(true))
		"cell":
			return _cells(_corner(false), _corner(true))
	return null


## The corners of the rectangle being dragged, or the cell under the cursor twice.
func _corner(far: bool) -> Vector3i:
	var a := ed._rect_from if ed._rect_from.x >= 0 else ed._hover
	var b := ed._hover
	return Vector3i(maxi(a.x, b.x), maxi(a.y, b.y), ed.storey) if far else Vector3i(mini(a.x, b.x), mini(a.y, b.y), ed.storey)


func _cells(a: Vector3i, b: Vector3i) -> Node3D:
	if (b.x - a.x + 1) * (b.y - a.y + 1) > MOST:
		return null
	var d := ed.data.duplicate_data()
	var touched := {}
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			for c in ed.put_brush(d, Vector3i(x, y, ed.storey)):
				touched[c] = true
	var changed: Array = touched.keys().filter(func(c: Vector3i) -> bool: return _differs(d, c))
	if changed.is_empty():
		return null
	_after = d
	for c: Vector3i in changed:
		_cut[c] = _in_the_way(d, c)
	var root := Node3D.new()
	var terrain := str(LevelData.CORE.get(str(ed.brush.get("char", "")), {}).get("group", "")) == "Terrain"
	# the level itself: walls, floors, ramps, water...
	var only := {}
	for c: Vector3i in changed:
		if terrain or not _bare(c):
			only[c] = true
	if not only.is_empty():
		var m := _mesher(d)
		m.only = only
		m.build()
		var geo := Node3D.new()
		geo.position.y = 0.015                    # clear of what lies there now
		m.commit(geo)
		_behind(geo)
		root.add_child(geo)
	# what stands in it: doors, glass, a jump pad, an elevator
	var shafts := {}
	for c: Vector3i in changed:
		var ch := d.ch(c.x, c.y, c.z)
		if ch == "E":
			if shafts.has(Vector2i(c.x, c.y)):
				continue
			shafts[Vector2i(c.x, c.y)] = true
		if terrain and _opens(d, c):
			root.add_child(_gone(c))
		var n := PreviewRenderer.stand_in(d, c, 99, ed.storey) if terrain or ch == Switch.CHAR else null
		if n:
			n.position = LevelData.cell_center(c.x, c.y, d.elevator_foot(c.x, c.y, c.z) if ch == "E" else c.z)
			n.rotation.y = -d.rot(c.x, c.y, c.z) * PI / 2.0 if ch != "E" else 0.0
			root.add_child(n)
	if not terrain and str(ed.brush.get("char", "")) != Switch.CHAR:
		for c: Vector3i in changed.slice(0, MOST_MODELS):
			var n := PreviewRenderer.build_model(ed.brush)
			n.position = LevelData.cell_center(c.x, c.y, c.z)
			n.rotation.y = -ed.brush_rot * PI / 2.0 + LevelEditor._art_turn(ed.brush)
			root.add_child(n)
	for at: Vector2i in shafts:
		for arrow in PreviewRenderer.door_arrows(d, Vector3i(at.x, at.y, ed.storey)):
			root.add_child(_plain(arrow))
	if ed.brush.get("facing", false) == true:
		for c: Vector3i in changed.slice(0, MOST_MODELS):
			var arrow := PreviewRenderer.facing_arrow(Color(ed.brush.get("color", "#ffffff")))
			arrow.position = LevelData.cell_center(c.x, c.y, c.z)
			arrow.rotation.y = -ed.brush_rot * PI / 2.0
			root.add_child(_plain(arrow))
	return root


## The level round the piece in hand as it would be with it, in a frame that shows how far it reaches.
func _piece() -> Node3D:
	var ps := ed.pieces
	var p := ps.piece
	var spare := LevelPiece.starts_elsewhere(ed.data, p, ps.at)
	var d := ed.data.duplicate_data()
	if ps.moving():
		LevelPiece.clear(d, ps.lifted.from, ps.lifted.to)
		for f in range(ps.lifted.from.z, ps.lifted.to.z + 1):
			for y in range(ps.lifted.from.y, ps.lifted.to.y + 1):
				for x in range(ps.lifted.from.x, ps.lifted.to.x + 1):
					_room_for[Vector3i(x, y, f)] = true
	for c in LevelPiece.place(d, p, ps.at, ps.air, ps.moving()):
		_room_for[c] = true
	_after = d
	var only := {}
	for c: Vector3i in _room_for:
		if _differs(d, c):
			only[c] = true
			_cut[c] = _in_the_way(d, c)
	var root := Node3D.new()
	if not only.is_empty():
		var m := _mesher(d)
		m.hide_roof_storey = ps.at.z + p.floors() - 1 if ed.hide_roofs else -1
		m.only = only
		m.build()
		var geo := Node3D.new()
		geo.position.y = 0.015
		m.commit(geo)
		_behind(geo)
		root.add_child(geo)
	for c: Vector3i in only:
		if _opens(d, c):
			root.add_child(_gone(c))
	var corner := Vector3(ps.at.x * LevelData.CELL, ps.at.z * LevelData.STOREY, ps.at.y * LevelData.CELL)
	root.add_child(_frame(corner, Vector3(p.width * LevelData.CELL, LevelPiece.storeys_of(p) * LevelData.STOREY, p.height * LevelData.CELL),
		Color("#ffd35a") if ps.held else Color("#8fe0ff")))
	for t: String in ["areas", "music_zones"]:
		for z: Dictionary in p.meta.get(t, []):
			var r := SeenMap.area_rect(z)
			var lies := corner + Vector3(r.position.x * LevelData.CELL, maxi(int(z.get("storey", 0)), 0) * LevelData.STOREY + 0.1, r.position.y * LevelData.CELL)
			var size := Vector3(r.size.x * LevelData.CELL, 0.05, r.size.y * LevelData.CELL)
			root.add_child(_plain(_box(lies + size * 0.5, size - Vector3(0.4, 0, 0.4), Color(EditorZones.COLORS[t], 0.2))))
	if _things == null or _things_of != [ps.version, spare]:
		if _things:
			_things.queue_free()
		var shown := p
		if spare:
			shown = p.duplicate_data()
			for c in p.find_all("S"):
				shown.set_ch(c.x, c.y, c.z, ".")
		_things = PreviewRenderer.things(shown, MOST_THINGS, true)
		add_child(_things)
		_glaze(_things, 0.2)
		_things_of = [ps.version, spare]
	_things.position = corner
	return root


## The edges of a box.
static func _frame(at: Vector3, size: Vector3, c: Color) -> Node3D:
	var n := Node3D.new()
	var thick := 0.12
	for a in 2:
		for b in 2:
			n.add_child(_box(at + Vector3(size.x * 0.5, size.y * a, size.z * b), Vector3(size.x + thick, thick, thick), c))
			n.add_child(_box(at + Vector3(size.x * a, size.y * 0.5, size.z * b), Vector3(thick, size.y + thick, thick), c))
			n.add_child(_box(at + Vector3(size.x * a, size.y * b, size.z * 0.5), Vector3(thick, thick, size.z + thick), c))
	return _plain(n)


func _differs(d: LevelData, c: Vector3i) -> bool:
	if not d.inside(c.x, c.y, c.z):
		return false
	var was := ed.data
	if c.z >= was.floors() or d.ch(c.x, c.y, c.z) != was.ch(c.x, c.y, c.z):
		return true
	return d.opts(c.x, c.y, c.z) != was.opts(c.x, c.y, c.z) or d.rot(c.x, c.y, c.z) != was.rot(c.x, c.y, c.z)


## Does what's there now have to go before you'd see the new thing? A floor can stay under it, unless it becomes
## a hole or water.
func _in_the_way(d: LevelData, c: Vector3i) -> bool:
	if c.z >= ed.data.floors():
		return false
	var was := ed.data.ch(c.x, c.y, c.z)
	if LevelData.is_void(was):
		return false
	var now := d.ch(c.x, c.y, c.z)
	return not _bare(c) or LevelData.is_void(now) or LevelData.is_water(now)


## Only a floor there now, which somebody or something can simply stand on.
func _bare(c: Vector3i) -> bool:
	var ch := ed.data.ch(c.x, c.y, c.z)
	return ch in [".", ","] or str(LevelData.CORE.get(ch, {"group": "game"}).get("group", "")) != "Terrain"


## Walls and floors are drawn before what stands in them: these are see-through, and big ones would paint over the rest.
static func _behind(geo: Node3D) -> void:
	for g: GeometryInstance3D in geo.find_children("*", "GeometryInstance3D", true, false):
		g.sorting_offset = -200.0


## Does a floor go there, with nothing to show for it? A pit is seen by its walls.
func _opens(d: LevelData, c: Vector3i) -> bool:
	return c.z == ed.storey and d.no_floor(c.x, c.y, c.z) and not ed.data.no_floor(c.x, c.y, c.z) and not d.is_pit(c.x, c.y, c.z)


## A floor that will be taken away: dark, where it is.
func _gone(c: Vector3i) -> Node3D:
	return _box(LevelData.cell_center(c.x, c.y, c.z) + Vector3.DOWN * LevelMesher.SLAB * 0.5,
		Vector3(LevelData.CELL, LevelMesher.SLAB + 0.06, LevelData.CELL), Color(0.02, 0.03, 0.06, 0.6))


func _zone(a: Vector3i, b: Vector3i) -> Node3D:
	var size := Vector3((b.x - a.x + 1) * LevelData.CELL, ZONE, (b.y - a.y + 1) * LevelData.CELL)
	return _box(Vector3(a.x * LevelData.CELL, ed.storey * LevelData.STOREY, a.y * LevelData.CELL) + size * 0.5, size - Vector3.ONE * 0.1,
		Color(Color(ed.brush.get("color", "#ffffff")), 0.16))


static func _box(at: Vector3, size: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = at
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# ------------------------------------------------------------------ see-through

static var _sheen: StandardMaterial3D


## Arrows stay as they are.
static func _plain(n: Node3D) -> Node3D:
	n.set_meta("plain", true)
	return n


## Models are drawn with every other pixel left out, the rest half transparent, and all of it glows a little
## through whatever is in front.
static func _glaze(n: Node3D, clear: float) -> void:
	if _sheen == null:
		_sheen = StandardMaterial3D.new()
		_sheen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_sheen.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_sheen.no_depth_test = true
		_sheen.albedo_color = Color(0.45, 1.0, 0.8, 0.13)
	for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if g is Label3D or g.has_meta("plain") or g.get_parent().has_meta("plain"):
			continue
		g.material_overlay = _sheen
		var m: Material = g.material_override
		if m == null and g is MeshInstance3D and (g as MeshInstance3D).mesh and (g as MeshInstance3D).mesh.get_surface_count() > 0:
			m = (g as MeshInstance3D).mesh.surface_get_material(0)
		if m is ShaderMaterial and m.shader and m.shader.code.contains("uniform float fade"):
			g.set_instance_shader_parameter("fade", clear)
		else:
			g.transparency = clear
