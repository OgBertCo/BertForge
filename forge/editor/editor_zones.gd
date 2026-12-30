class_name EditorZones
extends Node3D
## Areas (§10.8) and music zones (§13.2) in the level editor: rectangles of cells, drawn with the brush
## and kept in the sidecar ("areas", "music_zones"). Shows them, picks them by their flag, edits them
## in the inspector, and draws the level report's route (§11.3) over the map.

const COLORS := {"areas": Color("#7dff8a"), "music_zones": Color("#d48cff")}
const NAMES := {"areas": "Area", "music_zones": "Music zone"}


## What a level can play: the lists of the engine and the game, and then every piece by itself.
static func tracks() -> Array:
	var out := []
	for id: String in MusicPieces.LISTS.keys() + Registry.music_lists.keys():
		if not out.has("list:" + id):
			out.append("list:" + id)
	for id: String in MusicPieces.PIECES.keys() + Registry.music_pieces.keys() + MusicSynth.STYLES.keys():
		if not out.has("synth:" + id):
			out.append("synth:" + id)
	return out


var ed: LevelEditor
var redraw := {}                 # {table, index}: the next rectangle replaces that one's
var _route: MeshInstance3D
var _flags: Array = []           # [{table, index, at}]


func list(table: String) -> Array:
	return ed.data.meta.get(table, [])


func rebuild() -> void:
	for c in get_children():
		if c != _route:
			remove_child(c)
			c.queue_free()
	_flags.clear()
	for table: String in COLORS:
		var arr := list(table)
		for i in arr.size():
			var z: Dictionary = arr[i]
			var f := int(z.get("storey", -1))
			if f >= 0 and f != ed.storey:
				continue
			var on: bool = ed.selection.get("type", "") == "zone" and ed.selection.table == table and int(ed.selection.index) == i
			_draw_zone(table, i, z, on)


func _draw_zone(table: String, i: int, z: Dictionary, on: bool) -> void:
	var r: Array = z.get("rect", [0, 0, 0, 0])
	var col: Color = COLORS[table]
	var a := Vector3(float(r[0]) * LevelEditor.C, 0, float(r[1]) * LevelEditor.C)
	var b := Vector3((float(r[2]) + 1.0) * LevelEditor.C, 0, (float(r[3]) + 1.0) * LevelEditor.C)
	var y := ed.storey * LevelEditor.H + (0.12 if table == "areas" else 0.2)
	var inset := 0.08 if table == "areas" else 0.3
	a += Vector3(inset, 0, inset)
	b -= Vector3(inset, 0, inset)
	var thick := 0.9 if on else 0.4
	for e: Array in [[Vector3(a.x, y, (a.z + b.z) * 0.5), Vector3(thick, 0.05, b.z - a.z)], [Vector3(b.x, y, (a.z + b.z) * 0.5), Vector3(thick, 0.05, b.z - a.z)],
			[Vector3((a.x + b.x) * 0.5, y, a.z), Vector3(b.x - a.x, 0.05, thick)], [Vector3((a.x + b.x) * 0.5, y, b.z), Vector3(b.x - a.x, 0.05, thick)]]:
		_slab(e[0], e[1], Color(col, 0.95))
	_slab(Vector3((a.x + b.x) * 0.5, y - 0.03, (a.z + b.z) * 0.5), Vector3(b.x - a.x, 0.01, b.z - a.z), Color(col, 0.16 if on else 0.07))
	var at := Vector3(a.x + 0.3, y + 3.4, a.z + 0.3) if table == "areas" else Vector3(b.x - 0.3, y + 3.4, a.z + 0.3)
	_slab(Vector3(at.x, y + 1.7, at.z), Vector3(0.1, 3.4, 0.1), col)
	var l := Label3D.new()
	l.text = str(z.get("name", z.get("id", ""))) if table == "areas" else str(z.get("track", ""))
	if z.get("seal", false) == true:
		l.text += "  [doors lock]"
	if str(z.get("wave", "")) != "":
		l.text += "  [wave]"
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.pixel_size = 0.0011
	l.font_size = 30
	l.outline_size = 9
	l.no_depth_test = true
	l.modulate = col.lightened(0.3)
	l.position = at + Vector3.UP * 0.5
	add_child(l)
	_flags.append({"table": table, "index": i, "at": at})


func _slab(at: Vector3, size: Vector3, c: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = at
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = size.y < 1.0
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## The zone whose flag the mouse ray hits, {} if none.
func pick(o: Vector3, d: Vector3) -> Dictionary:
	for f: Dictionary in _flags:
		for h in [0.3, -0.6, -1.5, -2.4]:
			var at: Vector3 = f.at + Vector3.UP * h
			var t := (at - o).dot(d)
			if t > 0.0 and (o + d * t).distance_to(at) < 0.7:
				return {"type": "zone", "table": f.table, "index": f.index}
	return {}


## A rectangle has been dragged: a new zone, or a new shape for one being redrawn. Returns its selection.
func add(table: String, a: Vector3i, b: Vector3i) -> Dictionary:
	var rect := [mini(a.x, b.x), mini(a.y, b.y), maxi(a.x, b.x), maxi(a.y, b.y)]
	if not redraw.is_empty() and redraw.table == table and int(redraw.index) < list(table).size():
		var i := int(redraw.index)
		redraw = {}
		list(table)[i]["rect"] = rect
		return {"type": "zone", "table": table, "index": i}
	redraw = {}
	if not ed.data.meta.has(table):
		ed.data.meta[table] = []
	var z := {"rect": rect, "storey": ed.storey if ed.data.floors() > 1 else -1}
	if table == "areas":
		var n := 1
		while list(table).any(func(o: Dictionary) -> bool: return str(o.get("id", "")) == "area_%d" % n):
			n += 1
		z["id"] = "area_%d" % n
		z["name"] = "Area %d" % n
	else:
		z["track"] = tracks()[0]
	ed.data.meta[table].append(z)
	return {"type": "zone", "table": table, "index": ed.data.meta[table].size() - 1}


# ================================================================== inspector

func inspect(sel: Dictionary, box: VBoxContainer) -> void:
	var table: String = sel.table
	var i := int(sel.index)
	if i < 0 or i >= list(table).size():
		return
	var z: Dictionary = list(table)[i]
	box.add_child(UiKit.label(NAMES[table], 17, COLORS[table]))
	var r: Array = z.rect
	box.add_child(UiKit.label("cells %d, %d to %d, %d  ·  %d x %d m" % [r[0], r[1], r[2], r[3], (int(r[2]) - int(r[0]) + 1) * 3, (int(r[3]) - int(r[1]) + 1) * 3], 13, UiKit.DIM))
	var g := GridContainer.new()
	g.columns = 2
	box.add_child(g)
	var put := func(key: String, v: Variant, standard: Variant) -> void:
		if z.get(key, standard) == v:
			return
		ed.snapshot()
		if v == standard:
			z.erase(key)
		else:
			z[key] = v
		ed.mark_dirty(false)
	var text := func(label: String, key: String) -> LineEdit:
		g.add_child(UiKit.label(label, 14))
		var e := LineEdit.new()
		e.text = str(z.get(key, ""))
		e.custom_minimum_size.x = 170
		e.text_submitted.connect(func(t: String) -> void: put.call(key, t.strip_edges(), ""))
		e.focus_exited.connect(func() -> void: put.call(key, e.text.strip_edges(), ""))
		g.add_child(e)
		return e
	var tick := func(label: String, key: String, standard: bool) -> void:
		g.add_child(UiKit.label(label, 14))
		var c := CheckBox.new()
		c.button_pressed = z.get(key, standard) == true
		c.toggled.connect(func(on: bool) -> void: put.call(key, on, standard))
		g.add_child(c)
	var choose := func(label: String, items: Array, shown: Array, now: Variant, cb: Callable) -> void:
		g.add_child(UiKit.label(label, 14))
		var o := OptionButton.new()
		for k in items.size():
			o.add_item(str(shown[k]))
			if items[k] == now:
				o.selected = k
		o.custom_minimum_size.x = 170
		o.item_selected.connect(func(k: int) -> void: cb.call(items[k]))
		g.add_child(o)
	if table == "areas":
		text.call("name", "name")
		text.call("id", "id")
		tick.call("checkpoint", "checkpoint", true)
		tick.call("enemies wait", "sleep", true)
		tick.call("doors lock", "seal", false)
		var waves: Array = [""] + (ed.data.meta.get("waves", {}) as Dictionary).keys()
		choose.call("wave", waves, waves.map(func(w: String) -> String: return w if w != "" else "(none)"), str(z.get("wave", "")), func(w: String) -> void: put.call("wave", w, ""))
		var skies: Array = [""] + Weather.rows().keys()
		choose.call("weather", skies, skies.map(func(w: String) -> String: return str(Weather.row(w).get("name", w)) if w != "" else "(no change)"), str(z.get("weather", "")),
			func(w: String) -> void: put.call("weather", w, ""))
	else:
		var those := tracks()
		if not those.has(str(z.get("track", ""))):
			those.append(str(z.get("track", "")))
		choose.call("track", those, those, str(z.get("track", "")), func(t: String) -> void: put.call("track", t, null))
	var floors: Array = [-1] + range(ed.data.floors())
	choose.call("storey", floors, floors.map(func(f: int) -> String: return "all" if f < 0 else str(f + 1)), int(z.get("storey", -1)), func(f: int) -> void: put.call("storey", f, null))
	var row := UiKit.hbox(4)
	box.add_child(row)
	row.add_child(UiKit.button("Redraw", func() -> void:
		redraw = {"table": table, "index": i}
		ed.select_brush(EditorCatalog.by_id("zone:" + table))
		ed.message("Drag the new rectangle")))
	row.add_child(UiKit.button("Delete", ed._delete_selection))
	var how := UiKit.label("The first visit shows the name, saves a checkpoint and fires the radio event \"area:%s\". Enemies in it wait until you get there." % z.get("id", "") if table == "areas" else "Plays while you're inside.", 13, UiKit.DIM)
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how.custom_minimum_size.x = 290
	box.add_child(how)


# ================================================================== the report's route

## Draws the route of a level report, [] hides it. Pale at the start, hot at the end.
func show_route(route: Array) -> void:
	if _route:
		_route.queue_free()
		_route = null
	if route.size() < 2:
		return
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	for i in range(1, route.size()):
		var a: Vector3i = route[i - 1]
		var b: Vector3i = route[i]
		if a == b:
			continue
		var pa := LevelData.cell_center(a.x, a.y, a.z) + Vector3.UP * 0.4
		var pb := LevelData.cell_center(b.x, b.y, b.z) + Vector3.UP * 0.4
		var side := (pb - pa).cross(Vector3.UP).normalized() * 0.22
		if side == Vector3.ZERO:
			side = Vector3.RIGHT * 0.22
		im.surface_set_color(Color("#fff3b0").lerp(Color("#ff4f5e"), float(i) / route.size()))
		for v: Vector3 in [pa - side, pa + side, pb + side, pa - side, pb + side, pb - side]:
			im.surface_add_vertex(v)
	im.surface_end()
	_route = MeshInstance3D.new()
	_route.mesh = im
	_route.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_route)
