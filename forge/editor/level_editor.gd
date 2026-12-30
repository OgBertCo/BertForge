class_name LevelEditor
extends Node3D
## The in-game 3D level editor (BERT-FORGE §11). Reads and writes the same .txt + .json files as
## the runtime; F5 playtests in the real mission / arena / hub rules and F5 there comes back.
##
## Left panel: file and level actions, storeys, tools, search, favourites and recent brushes, and
## the palette (categories > folders > entries, each with a rendered 3D thumbnail). Right panel:
## a turning 3D preview of the brush with its details, and the inspector for the selected cell or
## prop. The 3D view shows the real level geometry and real models for enemies, pickups, props and
## NPCs. Controls are listed with F1.

const PREFS := "user://editor.cfg"
const C := LevelData.CELL
const H := LevelData.STOREY
const ERASE_UPPER := "~"

var data: LevelData
var storey := 0
var brush := {}
var brush_rot := 0
var prop_yaw := 0.0
var prop_height := 0.0
var tool := "paint"
var snap := true
var hide_roofs := true
var show_upper := false
var labels := true
var dirty := false
var selection := {}
var favorites: Array = []
var recent: Array = []

var lift_doors := ""               # the side an elevator is placed with: n, e, s, w, or "" for the level to work out
var version := 0                  # goes up with every change

var _undo: Array = []
var _redo: Array = []
var _hover := Vector3i(-1, -1, -1)
var _hover_point := Vector3.ZERO
var _hover_prop := -1
var _hover_mark := -1
var _hover_zone := {}
var zones: EditorZones
var _stroke := false
var _stroke_erase := false
var _rect_from := Vector3i(-1, -1, -1)
var _last_painted := Vector3i(-1, -1, -1)
var _orbit := false
var _pan := false
var _grab := false
var _rebuild_t := -1.0
var _geo_dirty := true

# camera
var cam: Camera3D
var cam_target := Vector3.ZERO
var cam_yaw := 0.7
var cam_pitch := -0.95
var cam_dist := 32.0
var top_down := false

# scene nodes
var _geo: Node3D
var blocks := {}                  # the level as it's drawn: LevelMesher.block_of(cell) -> its node
var _ground: Land                 # what its hills are made of, laid out flat: null without any
var _shown: LevelData             # as it was when it was last drawn: only what has changed since is drawn again
var _shown_how := []
var _by_cell := {}                # cell -> what stands in it, of _markers
var drawn := 0                    # goes up when it's drawn again
var _markers: Node3D
var _props: Node3D
var marks: EditorMarks            # cutscene marks
var _grid: MeshInstance3D
var _cursor: MeshInstance3D
var ghost: EditorGhost            # the brush under the cursor, before it's placed
var _sel_box: MeshInstance3D
var _sel_arrow: Node3D           # facing of the selected free prop
var _sel_frame: Node3D           # the edges of a selected rectangle
var _env: WorldEnvironment
var _sun: DirectionalLight3D
var renderer: PreviewRenderer
var pieces: EditorPieces          # copying, moving, saved rooms
var wires: EditorWires            # switches and what they work, routes of platforms

# ui
var ui: Control
var _palette: VBoxContainer
var _search: LineEdit
var _favs: HFlowContainer
var _recent_box: HFlowContainer
var _status: Label
var _header: Label
var _storey_label: Label
var _theme_opt: OptionButton
var _inspector: VBoxContainer
var _turntable: PreviewRenderer.Turntable
var _brush_name: Label
var _brush_desc: Label
var _facing_row: HBoxContainer
var _dial: FacingDial
var _dial_label: Label
var _tool_buttons := {}
var _entry_buttons := {}
var _open := {}
var _help: Control
var _panels: Array[Control] = []   # hidden while looking through a camera mark
var _msg := ""
var _msg_t := 0.0


func _enter_tree() -> void:
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED        # its tools are in English, whatever the game is in
	Lang.pause(true)


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	_load_prefs()
	EditorCatalog.clear_cache()       # rooms may have been added since
	renderer = PreviewRenderer.new()
	add_child(renderer)
	_build_scene()
	_build_ui()
	var p := Game.params
	if p.has("level_data") and p.level_data is LevelData:
		load_data(p.level_data, p.get("level", ""))
	elif p.get("level", Game.args.get("level", "")) != "":
		var lp: String = p.get("level", Game.args.get("level", ""))
		var d := LevelData.load_file(lp)
		load_data(d if d else LevelData.blank(24, 18), lp if d else "")
	else:
		var d := LevelData.blank(24, 18)
		d.set_ch(2, 2, 0, "S")
		load_data(d, "")
	select_brush(EditorCatalog.by_id("core:#"))
	# screenshot helpers: --top (top-down, north up), --brush=<catalog id>, --rot=<0..3>,
	# --look=<camera mark>, --scenes[=<id>] (the Cutscenes dialog), --select-mark=<name>,
	# --report (the report dialog), --storey=<n>, --hover=x,y (the cursor on a cell, or x,y,x2,y2 on a rectangle),
	# --near=<metres> (the camera on that cell), --box=x,y,x2,y2 (a selected rectangle), --lift and --paste (it, in
	# hand), --turn=<quarters>, --held, --save-room (that dialog), --select=x,y (a cell), --connect and --route (N and T on it)
	top_down = Game.flag("top")
	if Game.args.has("brush"):
		select_brush(EditorCatalog.by_id(str(Game.args.brush)))
		for cat: String in _open:
			_open[cat] = cat == brush.cat
		_build_palette()
	brush_rot = posmod(int(Game.args.get("rot", 0)), 4)
	_refresh_dial()
	if Game.args.has("procgen"):
		load_data(ProcGen.generate(str(Game.args.procgen), int(Game.args.get("seed", 1)), str(Game.args.get("size", "medium")), {"storeys": int(Game.args.get("storeys", 1))}), "")
		show_upper = Game.flag("upper")
	if Game.args.has("storey"):
		set_storey(int(Game.args.storey))
	if Game.args.has("near"):
		_pick()
		cam_target = LevelData.cell_center(_hover.x, _hover.y, storey)
		cam_dist = float(Game.args.near)
	if Game.args.has("look") or Game.args.has("select-mark"):
		for i in marks.list().size():
			if marks.list()[i].name == str(Game.args.get("look", Game.args.get("select-mark", ""))):
				selection = {"type": "mark", "index": i}
				set_tool("select")
				_refresh_inspector()
				cam_target = Vector3(float(marks.list()[i].pos[0]), 0, float(marks.list()[i].pos[2]))
				cam_dist = 16.0
				if Game.args.has("look"):
					marks.look(i)
	if Game.args.has("box"):
		var at := str(Game.args.box).split_floats(",")
		set_tool("select")
		pieces.select_box(Vector3i(int(at[0]), int(at[1]), storey), Vector3i(int(at[2]), int(at[3]), storey))
		if Game.flag("lift"):
			pieces.lift()
		elif Game.flag("paste"):
			pieces.duplicate_selection()
		elif Game.flag("save-room"):
			EditorDialogs.save_room.call_deferred(self, pieces.selected())
	if Game.args.has("select"):
		var at := str(Game.args.select).split_floats(",")
		set_tool("select")
		selection = {"type": "cell", "cell": Vector3i(int(at[0]), int(at[1]), storey)}
		_refresh_inspector()
		if Game.flag("connect") or Game.flag("route"):
			wires.begin("route" if Game.flag("route") else "")
	if Game.args.has("select-prop"):
		set_tool("select")
		selection = {"type": "prop", "index": int(Game.args["select-prop"])}
		_refresh_inspector()
		wires.rebuild.call_deferred()
	if pieces.placing():
		_pick()
		pieces.follow()
		pieces.turn(int(Game.args.get("turn", 0)))
		pieces.held = Game.flag("held")
	if Game.flag("report"):
		EditorDialogs.report.call_deferred(self)
	if Game.args.has("scenes"):
		EditorDialogs.cutscenes.call_deferred(self, str(Game.args.scenes) if Game.args.scenes is String else "")
	if Game.flag("editor-test"):
		_self_test.call_deferred()


## --editor-test: paints, places a prop, undoes / redoes, saves, reloads and compares (§14).
func _self_test() -> void:
	var ok := true
	var foe := TestKit.enemy()
	var d := LevelData.blank(10, 8)
	d.set_ch(2, 2, 0, "S")
	load_data(d, "")
	select_brush(EditorCatalog.by_id("core:#"))
	snapshot()
	_paint_at(Vector3i(5, 3, 0))
	select_brush(EditorCatalog.by_id("enemy:" + foe))
	snapshot()
	brush_rot = 2
	_paint_at(Vector3i(6, 4, 0))
	select_brush(EditorCatalog.by_id("core:>"))
	snapshot()
	_paint_at(Vector3i(3, 5, 0))
	ok = ok and data.floors() == 2 and data.ch(3, 5, 1) == "_" and data.ch(5, 5, 1) == ","
	select_brush(EditorCatalog.by_id("prop:" + str(Registry.props.keys()[0])))
	_hover_point = Vector3(12.3, 0, 9.8)
	_begin_paint()
	ok = ok and (data.meta.get("props", []) as Array).size() == 1
	undo()
	ok = ok and (data.meta.get("props", []) as Array).is_empty()
	redo()
	ok = ok and (data.meta.get("props", []) as Array).size() == 1
	var path := "user://editor_selftest.txt"
	data.path = path
	_write()
	var back := LevelData.load_file(path)
	ok = ok and back != null and back.to_text() == data.to_text()
	ok = ok and back.ch(6, 4, 0) == Registry.char_for("enemy", foe) and back.rot(6, 4, 0) == 2
	ok = ok and (back.meta.get("props", []) as Array).size() == 1
	select_brush(EditorCatalog.by_id("core:E"))
	_paint_at(Vector3i(8, 6, 0))
	ok = ok and data.ch(8, 6, 0) == "E" and data.ch(8, 6, 1) == "E"
	ok = ok and not EditorCatalog.by_id("hazard:gas_pipe").is_empty()
	ok = _marks_test() and ok
	ok = pieces.self_test() and ok
	ok = wires.self_test() and ok
	ok = _ghost_test() and ok
	ok = _redraw_test() and ok
	var issues := LevelValidator.check(back)
	var tpl := "rescue" if ProcGen.templates().has("rescue") else str(ProcGen.templates().keys()[0])
	var gen := ProcGen.generate(tpl, 42, "small")
	load_data(gen, "")
	var gen_errors := LevelValidator.check(data).filter(func(i: Dictionary) -> bool: return i.level == "error")
	ok = ok and gen_errors.is_empty() and (tpl != "rescue" or data.find_all("H").size() > 0)
	ok = _zones_test() and ok
	print("editor self-test: %s  (%d validation notes)" % ["PASS" if ok else "FAIL", issues.size()])
	for i: Dictionary in issues:
		print("   ", i.level, ": ", i.text)
	if not Game.args.has("autoshot"):
		get_tree().quit(0 if ok else 1)


## Areas and music zones: draw, pick, redraw, delete, undo, save, checks and the report.
func _zones_test() -> bool:
	var ok := true
	var d := LevelData.blank(24, 10, 2)
	d.set_ch(2, 2, 0, "S")
	d.set_ch(21, 7, 0, "X")
	for y in range(1, 9):
		d.set_ch(12, y, 0, "#")
	d.set_ch(12, 5, 0, "1")
	d.set_ch(4, 8, 0, "!")
	d.set_ch(16, 4, 0, Registry.char_for("enemy", Registry.enemies.keys()[0]))
	load_data(d, "user://editor_selftest.txt")
	select_brush(EditorCatalog.by_id("zone:areas"))
	_draw_zone(Vector3i(11, 8, 0), Vector3i(1, 1, 0))
	ok = ok and zones.list("areas").size() == 1 and selection.get("type", "") == "zone" and zones.list("areas")[0].rect == [1, 1, 11, 8]
	_draw_zone(Vector3i(13, 1, 0), Vector3i(22, 8, 0))
	select_brush(EditorCatalog.by_id("zone:music_zones"))
	_draw_zone(Vector3i(13, 1, 0), Vector3i(22, 8, 0))
	_rebuild_now()
	ok = ok and zones.list("areas").size() == 2 and zones.list("music_zones").size() == 1 and zones._flags.size() == 3
	var flag: Vector3 = zones._flags[1].at
	ok = ok and zones.pick(flag + Vector3(0, 0, 10), Vector3(0, 0, -1)).get("index", -1) == 1 and zones.pick(flag + Vector3(5, 0, 10), Vector3(0, 0, -1)).is_empty()
	zones.redraw = {"table": "areas", "index": 1}
	select_brush(EditorCatalog.by_id("zone:areas"))
	_draw_zone(Vector3i(13, 1, 0), Vector3i(22, 6, 0))
	ok = ok and zones.list("areas").size() == 2 and zones.list("areas")[1].rect == [13, 1, 22, 6]
	undo()
	ok = ok and zones.list("areas")[1].rect == [13, 1, 22, 8]
	selection = {"type": "zone", "table": "music_zones", "index": 0}
	_delete_selection()
	ok = ok and zones.list("music_zones").is_empty()
	zones.list("areas")[1]["seal"] = true
	ok = ok and LevelValidator.check(data).filter(func(i: Dictionary) -> bool: return str(i.text).contains("rea")).is_empty()
	zones.list("areas")[1]["wave"] = "nobody"
	zones.list("areas")[1]["id"] = "area_1"
	ok = ok and LevelValidator.check(data).filter(func(i: Dictionary) -> bool: return str(i.text).contains("area")).size() == 2
	_write()
	ok = ok and (LevelData.load_file(data.path).meta.get("areas", []) as Array).size() == 2
	# the way out is behind a red door, so the route goes by the key: down to it, back up, through, across
	var rep := LevelReport.make(data)
	ok = ok and (rep.route as Array).has(Vector3i(4, 8, 0)) and (rep.route as Array).has(Vector3i(12, 5, 0)) and rep.route[-1] == Vector3i(21, 7, 0) and is_equal_approx(rep.metres, 90.0)
	zones.show_route(rep.route)
	data.set_ch(4, 8, 0, ".")
	ok = ok and LevelReport.text(LevelReport.make(data)).contains("can't be reached")
	zones.show_route([])
	print("   areas and report: %s" % ("ok" if ok else "FAILED"))
	return ok


## The preview: every brush has one, it shows what a click would place, and it never touches the level.
func _ghost_test() -> bool:
	var wrong := []
	var d := LevelData.blank(12, 10, 2, ",")
	for y in 10:
		for x in 12:
			d.set_ch(x, y, 0, ",")
	for x in range(1, 11):
		d.set_ch(x, 7, 0, "#")
	load_data(d, "")
	var slow := 0
	for e: Dictionary in EditorCatalog.entries():
		select_brush(e)
		_hover = Vector3i(5, 3, 0) if not str(e.get("char", "")) in [","] else Vector3i(5, 7, 0)
		_rect_from = Vector3i(3, 3, 0) if e.kind == "zone" else Vector3i(-1, -1, -1)
		var before := data.to_text() + JSON.stringify(data.meta)
		var t := Time.get_ticks_msec()
		var n := ghost.make()
		slow = maxi(slow, Time.get_ticks_msec() - t)
		if n:
			add_child(n)
		if n == null or PreviewRenderer.model_aabb(n).size.length() < 0.2:
			wrong.append("nothing to see for " + str(e.id))
		if data.to_text() + JSON.stringify(data.meta) != before:
			wrong.append("it changed the level: " + str(e.id))
		if n:
			n.free()
	var size := func(id: String, at: Vector3i, from := Vector3i(-1, -1, -1)) -> Vector3:
		select_brush(EditorCatalog.by_id(id))
		_hover = at
		_rect_from = from
		var n := ghost.make()
		if n == null:
			return Vector3.ZERO
		add_child(n)
		var s := PreviewRenderer.model_aabb(n).size
		n.free()
		return s
	brush_rot = 0
	lift_doors = ""
	for s: Array in [
			["a wall stands a storey high", size.call("core:#", Vector3i(5, 3, 0)).y > 4.4],
			["over a wall that's there it's gone", size.call("core:#", Vector3i(5, 7, 0)) == Vector3.ZERO],
			["a ramp shows both halves and its landing", size.call("core:>", Vector3i(5, 3, 0)).x > 8.9],
			["a door in a wall shows its frame", size.call("core:D", Vector3i(5, 7, 0)).y > 4.4],
			["an elevator shows every floor", size.call("core:E", Vector3i(5, 3, 0)).y > 8.5],
			["a rectangle shows all of it", size.call("core:=", Vector3i(8, 5, 0), Vector3i(3, 3, 0)).x > 17.0]]:
		if not s[1]:
			wrong.append(s[0])
	_rect_from = Vector3i(-1, -1, -1)
	# a window in a wall: the wall steps aside while you look, and comes back
	_rebuild_now()
	select_brush(EditorCatalog.by_id("core:{"))
	_hover = Vector3i(5, 7, 0)
	ghost.refresh()
	var there: Node3D = blocks[Vector3i(0, 0, 0)]
	if there.visible or not ghost.shows():
		wrong.append("the old wall hides a window's preview")
	set_tool("select")
	ghost.refresh()
	if not there.visible or ghost.shows():
		wrong.append("the wall comes back")
	select_brush(EditorCatalog.by_id("core:E"))
	_rotate(1, false)
	_rotate(1, false)
	_paint_at(Vector3i(5, 3, 0))
	if lift_doors != "e" or data.elevator_doors(5, 3, 0) != [Vector2i(1, 0)] or data.elevator_doors(5, 3, 1) != [Vector2i(1, 0)]:
		wrong.append("Z / X turns an elevator's doors")
	lift_doors = ""
	print("   previews: %s  (%d brushes, the slowest took %d ms)" % ["ok" if wrong.is_empty() else "FAILED: " + "; ".join(wrong), EditorCatalog.entries().size(), slow])
	return wrong.is_empty()


## What's drawn again after an edit looks like all of it drawn anew, and the rest is left alone.
func _redraw_test() -> bool:
	var wrong := []
	var d := LevelData.blank(60, 40, 3)
	for y in 8:
		for x in 20:
			d.set_ch(20 + x, 10 + y, 0, "'")
	d.set_ch(2, 2, 0, "S")
	load_data(d, "")
	var looks := func() -> Array:
		var out := []
		for b: Vector3i in blocks:
			for m: MeshInstance3D in (blocks[b] as Node3D).find_children("*", "MeshInstance3D", true, false):
				for i in m.mesh.get_surface_count():
					out.append(str(b, m.mesh.surface_get_arrays(i)).hash())
		out.sort()
		out.append(_markers.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size())
		return out
	for edit: Array in [["core:#", Vector3i(30, 30, 0)], ["core:>", Vector3i(11, 11, 0)], ["core:E", Vector3i(47, 23, 0)], ["core:.", Vector3i(19, 12, 0)], ["core:/", Vector3i(25, 13, 0)], ["core:D", Vector3i(31, 30, 0)], ["", Vector3i.ZERO]]:
		var far: Node3D = blocks[Vector3i(4, 0, 0)]
		if edit[0] == "":
			undo()
		else:
			select_brush(EditorCatalog.by_id(edit[0]))
			snapshot()
			_paint_at(edit[1])
		var some: bool = _different() != null
		_rebuild_now()
		if not some or blocks[Vector3i(4, 0, 0)] != far:
			wrong.append("%s draws all of it" % edit[0])
		var bit_by_bit: Array = looks.call()
		_shown = null
		_geo_dirty = true
		_rebuild_now()
		if bit_by_bit != looks.call():
			wrong.append("%s looks different" % edit[0])
	print("   drawing what has changed: %s" % ("ok" if wrong.is_empty() else "FAILED: " + "; ".join(wrong)))
	return wrong.is_empty()


## Marks: place, name, turn, move, look through (keep and cancel), undo, save, scenes and validation.
func _marks_test() -> bool:
	var ok := true
	select_brush(EditorCatalog.by_id("mark:camera"))
	_hover_point = Vector3(9.0, 0, 9.0)
	_begin_paint()
	select_brush(EditorCatalog.by_id("mark:actor"))
	_hover_point = Vector3(12.0, 0, 9.0)
	_begin_paint()
	ok = ok and marks.list().size() == 2 and marks.list()[0].name == "cam_1" and marks.list()[1].name == "actor_1"
	ok = ok and is_equal_approx(float(marks.list()[0].pos[1]), EditorMarks.EYE)
	undo()
	ok = ok and marks.list().size() == 1
	redo()
	ok = ok and marks.list().size() == 2
	_rebuild_now()
	ok = ok and marks.pick(Vector3(12.0, 10.0, 9.0), Vector3.DOWN) == 1 and marks.pick(Vector3(20.0, 10.0, 9.0), Vector3.DOWN) == -1
	selection = {"type": "mark", "index": 1}
	set_tool("select")
	_rotate(1, true)
	ok = ok and is_equal_approx(float(marks.list()[1].yaw), 90.0)
	marks.look(0)
	marks.list()[0]["yaw"] = 45.0
	ok = ok and marks.drive(cam, 0.0)
	marks.stop_look(false)
	ok = ok and marks.looking == -1 and is_zero_approx(float(marks.list()[0].yaw))
	marks.look(0)
	marks.list()[0]["yaw"] = 45.0
	marks.stop_look(true)
	ok = ok and is_equal_approx(float(marks.list()[0].yaw), 45.0)
	var parsed := EditorDialogs.text_to_steps("# a scene\n[\"cut\", \"cam_1\"],\n\n[\"walk\", \"player\", \"actor_1\"]\n[\"cut\", \"nowhere\"]")
	ok = ok and parsed.has("steps") and (parsed.steps as Array).size() == 3
	ok = ok and EditorDialogs.text_to_steps("[\"cut\"").has("error")
	data.meta["cutscenes"] = {"try": {"steps": parsed.steps}}
	var bad := LevelValidator.check(data).filter(func(i: Dictionary) -> bool: return str(i.text).contains("nowhere"))
	ok = ok and bad.size() == 1 and _cutscene_ids().has("try")
	data.path = "user://editor_selftest.txt"
	_write()
	var back := LevelData.load_file(data.path)
	ok = ok and (back.meta.get("marks", []) as Array).size() == 2 and back.meta.get("cutscenes", {}).has("try")
	print("   marks and cutscenes: %s" % ("ok" if ok else "FAILED"))
	return ok


# ================================================================== data

func load_data(d: LevelData, path: String) -> void:
	wires.leave()
	if pieces.moving():
		pieces.end()                  # it's from the other level
	data = d
	data.path = path
	version += 1
	storey = clampi(storey, 0, data.floors() - 1)
	_undo.clear()
	_redo.clear()
	selection = {}
	dirty = false
	cam_target = Vector3(data.width * C * 0.5, storey * H, data.height * C * 0.5)
	cam_dist = maxf(data.width, data.height) * C * 0.9
	cam.far = maxf(800.0, cam_dist * 2.5)
	_geo_dirty = true
	_rebuild_now()
	_refresh_header()
	_refresh_inspector()


func snapshot() -> void:
	_undo.append(data.duplicate_data())
	if _undo.size() > 100:
		_undo.pop_front()
	_redo.clear()


## Forgets the last snapshot: the change it was taken for was cancelled.
func drop_snapshot() -> void:
	_undo.pop_back()


func undo() -> void:
	if pieces.moving():
		pieces.cancel()               # that's what was done last
		return
	if _undo.is_empty():
		return
	_redo.append(data.duplicate_data())
	var d: LevelData = _undo.pop_back()
	d.path = data.path
	data = d
	_after_history()


func redo() -> void:
	if _redo.is_empty() or pieces.moving():
		return
	_undo.append(data.duplicate_data())
	var d: LevelData = _redo.pop_back()
	d.path = data.path
	data = d
	_after_history()


func _after_history() -> void:
	storey = clampi(storey, 0, data.floors() - 1)
	selection = {}
	mark_dirty(true)
	_refresh_inspector()


func mark_dirty(geometry := true) -> void:
	dirty = true
	version += 1
	if geometry:
		_geo_dirty = true
	_rebuild_t = 0.06
	_refresh_header()


# ================================================================== scene

func _build_scene() -> void:
	cam = Camera3D.new()
	cam.fov = 55.0
	cam.far = 800.0
	add_child(cam)
	cam.current = true
	_geo = Node3D.new()
	add_child(_geo)
	_markers = Node3D.new()
	add_child(_markers)
	_props = Node3D.new()
	add_child(_props)
	marks = EditorMarks.new()
	marks.ed = self
	add_child(marks)
	zones = EditorZones.new()
	zones.ed = self
	add_child(zones)
	ghost = EditorGhost.new()
	ghost.ed = self
	add_child(ghost)
	pieces = EditorPieces.new()
	pieces.ed = self
	add_child(pieces)
	wires = EditorWires.new()
	wires.ed = self
	add_child(wires)
	_grid = MeshInstance3D.new()
	add_child(_grid)
	_cursor = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(C, 0.08, C)
	_cursor.mesh = bm
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(1.0, 0.85, 0.2, 0.35)
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.no_depth_test = true
	_cursor.material_override = cm
	add_child(_cursor)
	_sel_box = MeshInstance3D.new()
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.2, 0.9, 1.0, 0.25)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.no_depth_test = true
	_sel_box.material_override = sm
	_sel_box.mesh = BoxMesh.new()
	_sel_box.visible = false
	add_child(_sel_box)
	_env = WorldEnvironment.new()
	add_child(_env)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	add_child(_sun)


## What else it depends on how the level is drawn.
func _how() -> Array:
	return [storey, show_upper, hide_roofs, labels, AmericanoLook.active, data.width, data.height, data.floors()]


const NEAR := 4                    # cells: what somebody changes shows no further off than this, but for water and pits
## Keys of a sidecar that make no difference to walls, floors and what stands in cells.
const ASIDE := ["props", "areas", "objectives", "waves", "radio", "marks", "cutscenes", "hints", "name", "id", "checkpoints", "companions", "music", "combat_music", "music_zones", "opts", "rots"]

## The cells that look different from the last time it was drawn, null if all of it has to be drawn again.
func _different() -> Variant:
	if _shown == null or _how() != _shown_how:
		return null
	for k: String in data.meta.merged(_shown.meta):
		if not ASIDE.has(k) and data.meta.get(k) != _shown.meta.get(k):
			return null
	var those := data.changed_from(_shown)
	if those.size() > 300:
		return null
	var out := {}
	for c in those:
		out[c] = true
		for d: LevelData in [_shown, data]:
			var ch := d.ch(c.x, c.y, c.z)
			if ch == MovingPlatform.CHAR or ch == "/" and (d.ch(c.x, c.y, c.z + 1) == "/" or d.ch(c.x, c.y, c.z - 1) == "/"):
				return null                    # they go together with others, however far that is
			for s: Vector2i in WaterMap.SIDES:     # a pool or a pit is as open as its banks, right across it
				var at := c + Vector3i(s.x, s.y, 0)
				while LevelData.is_water(d.ch(at.x, at.y, at.z)) or d.ch(at.x, at.y, at.z) in ["`", MovingPlatform.CHAR]:
					if d.ch(at.x, at.y, at.z) == MovingPlatform.CHAR:
						return null
					out[at] = true
					at += Vector3i(s.x, s.y, 0)
	return out.keys()


func _rebuild_now() -> void:
	_rebuild_t = -1.0
	drawn += 1
	var cells: Variant = _different()
	if _geo_dirty:
		_geo_dirty = false
		AmericanoLook.begin(data)
		var m := LevelMesher.new(data)
		m.max_storey = data.floors() - 1 if show_upper else storey
		m.hide_roof_storey = storey if hide_roofs else -1
		if cells == null:
			_ground = Land.of(data).flattened() if data.meta.has("land") and Land.problems(data).is_empty() else null
		m.land = _ground
		var last := LevelMesher.block_of(Vector3i(data.width - 1, data.height - 1, mini(data.floors() - 1, m.max_storey)))
		var again := {}
		if cells == null:
			for c in _geo.get_children():
				c.queue_free()
			blocks.clear()
			for f in last.z + 1:
				for y in last.y + 1:
					for x in last.x + 1:
						again[Vector3i(x, y, f)] = true
			_apply_env()
		else:
			for c: Vector3i in cells:                 # a ramp is four cells long, an elevator goes through every storey
				var a := LevelMesher.block_of(Vector3i(maxi(c.x - NEAR, 0), maxi(c.y - NEAR, 0), 0))
				var b := LevelMesher.block_of(Vector3i(mini(c.x + NEAR, data.width - 1), mini(c.y + NEAR, data.height - 1), 0))
				for f in last.z + 1:
					for y in range(a.y, b.y + 1):
						for x in range(a.x, b.x + 1):
							again[Vector3i(x, y, f)] = true
		for b: Vector3i in again:
			if blocks.has(b):
				(blocks[b] as Node3D).queue_free()
			blocks[b] = m.block(b)
			_geo.add_child(blocks[b])
	_rebuild_markers(cells)
	_rebuild_props(cells != null and data.meta.get("props", []) == _shown.meta.get("props", []))
	_shown = data.duplicate_data()
	_shown_how = _how()
	marks.rebuild()
	zones.rebuild()
	wires.rebuild()
	_rebuild_grid()
	_update_selection_box()


func _apply_env() -> void:
	var th: Dictionary = Registry.theme(data.theme_for(0))
	var e: Dictionary = th.get("env", {})
	var en := Environment.new()
	en.background_mode = Environment.BG_COLOR
	en.background_color = Color("#141820")
	en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	en.ambient_light_color = Color(e.get("ambient", "#9aa4c0"))
	en.ambient_light_energy = float(e.get("ambient_energy", 0.55)) + 0.35
	en.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	en.ssao_enabled = true
	en.glow_enabled = true
	if AmericanoLook.active:
		AmericanoLook.environment(en, e)
	_env.environment = en
	var ang: Array = e.get("sun_angle", [-55.0, 35.0])
	_sun.rotation_degrees = Vector3(float(ang[0]), float(ang[1]), 0)
	_sun.light_color = Color(e.get("sun", "#fff4e0"))
	_sun.light_energy = float(e.get("sun_energy", 1.0))


## What stands in the cells: in all of them (null), or in these and round them.
func _rebuild_markers(cells: Variant = null) -> void:
	var top := data.floors() - 1 if show_upper else storey
	if cells == null:
		for c in _markers.get_children():
			c.queue_free()
		_by_cell.clear()
		for f in range(0, top + 1):
			for y in data.height:
				var row: String = data.storeys[f][y]
				if row.count("~") == row.length():
					continue
				for x in data.width:
					if not "#.,~_=".contains(row[x]):
						_rebuild_marker(Vector3i(x, y, f), top)
		return
	var again := {}
	for c: Vector3i in cells:
		for f in range(0, top + 1):
			for y in range(maxi(c.y - 2, 0), mini(c.y + 3, data.height)):
				for x in range(maxi(c.x - 2, 0), mini(c.x + 3, data.width)):
					again[Vector3i(x, y, f)] = true
	for c: Vector3i in again:
		for n: Node3D in _by_cell.get(c, []):
			n.queue_free()
		_by_cell.erase(c)
		_rebuild_marker(c, top)


func _rebuild_marker(c: Vector3i, top: int) -> void:
	var ch := data.ch(c.x, c.y, c.z)
	var core: Dictionary = LevelData.CORE.get(ch, {})
	var opts := data.opts(c.x, c.y, c.z)
	var pos := LevelData.cell_center(c.x, c.y, c.z)
	var out: Array[Node3D] = []
	if LevelData.is_water(ch) and c.z == storey and (opts.has("flow") or data.meta.get("water", {}).has("flow")):
		var way := PreviewRenderer.facing_arrow(Color("#bfe8ff"))
		way.position = pos
		way.rotation.y = -data.rot(c.x, c.y, c.z) * PI / 2.0
		out.append(way)
	var n := PreviewRenderer.thing(data, c, top, storey)
	if n:
		out.append(n)
	if core.get("group", "") == "Terrain":
		if ch == "E" and c.z == data.elevator_foot(c.x, c.y, c.z) and storey <= top:
			for arrow in PreviewRenderer.door_arrows(data, Vector3i(c.x, c.y, storey)):
				out.append(arrow)
	else:
		var e := EditorCatalog.for_cell(ch, opts)
		if e.get("facing", false) == true and c.z == storey:
			var arrow := PreviewRenderer.facing_arrow(Color(e.get("color", "#ffffff")))
			arrow.position = pos
			arrow.rotation.y = -data.rot(c.x, c.y, c.z) * PI / 2.0
			arrow.set_meta("cell", c)
			out.append(arrow)
		if c.z != storey:
			_dim(n)
		elif n:
			Still.make(n)
		if labels and c.z == storey and e.get("cat", "") in ["Enemies", "NPCs", "Gameplay"]:
			var l := Label3D.new()
			l.text = str(e.get("label", ch)) + _opts_hint(opts)
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.pixel_size = 0.006
			l.font_size = 32
			l.outline_size = 8
			l.no_depth_test = true
			l.modulate = Color(e.get("color", "#ffffff")).lightened(0.3)
			l.position = pos + Vector3.UP * 2.6
			l.set_meta("cell", c)
			out.append(l)
	for one in out:
		_markers.add_child(one)
	if not out.is_empty():
		_by_cell[c] = out


## Vox art faces +z; in game every facing placeable (characters, props, terminals, dummies)
## turns it to face -z at rot 0, so the editor does the same. Pickups keep their display turn.
static func _art_turn(e: Dictionary) -> float:
	var t: String = e.get("model", {}).get("type", "")
	return PI if t == "character" or (t == "vox" and e.get("facing", false) == true) else 0.0


func _opts_hint(o: Dictionary) -> String:
	var bits := []
	for k in ["tag", "trigger", "zone", "role", "spot"]:
		if o.has(k) and str(o[k]) != "":
			bits.append("%s:%s" % [k, o[k]])
	return ("\n" + " ".join(bits)) if not bits.is_empty() else ""


func _dim(n: Node3D) -> void:
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).set_instance_shader_parameter("fade", 0.5)


## All of them; or if they're `the_same` as before only those that go by the walls beside them (cameras and the like).
func _rebuild_props(the_same := false) -> void:
	for c in _props.get_children() if not the_same else []:   # detach now: the selection looks props up by index
		_props.remove_child(c)
		c.queue_free()
	var arr: Array = data.meta.get("props", [])
	for i in arr.size():
		if the_same and (arr[i].has("prop") or arr[i].has("light")):
			continue
		var n := PreviewRenderer.free_thing(arr[i], data)
		Still.make(n)
		n.set_meta("prop_index", i)
		if maxi(data.width, data.height) > LevelMesher.PIECE * 2:
			for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
				Prop.far_look(m)
		if the_same:
			var was := _props.get_child(i)
			_props.remove_child(was)
			was.queue_free()
		_props.add_child(n)
		_props.move_child(n, i)
		var over := 5.0 if arr[i].has("grapple") else 0.5        # something to hook into is seen from the floor it's used from
		if n.position.y > (storey + 1) * H + over and not show_upper:
			n.visible = false


static func light_model(col: Color, energy: float, reach: float) -> Node3D:
	var n := Node3D.new()
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	n.add_child(l)
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	bulb.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 3.0
	bulb.material_override = m
	n.add_child(bulb)
	return n


## How high the brush hangs a free light, or something to hook into.
func hang_height() -> float:
	return storey * H + float(brush.get("high", {"pull": 2.0, "swing": 7.5}.get(brush.get("hook", ""), 2.6))) + prop_height


## A camera or an alarm where the cursor is, on the wall beside it if there is one.
func watch_row() -> Dictionary:
	var p := _prop_cursor()
	return WatchCamera.put(data, brush.row, Vector3(p.x, hang_height(), p.z), prop_yaw)


## A flag or a buying point where the cursor is.
func stand_row() -> Dictionary:
	var p := _prop_cursor()
	return Stands.put(data, brush.row, p, prop_yaw)


func _rebuild_grid() -> void:
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.9, 1.0, 0.22)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	var y := storey * H + 0.03
	for x in data.width + 1:
		im.surface_add_vertex(Vector3(x * C, y, 0))
		im.surface_add_vertex(Vector3(x * C, y, data.height * C))
	for z in data.height + 1:
		im.surface_add_vertex(Vector3(0, y, z * C))
		im.surface_add_vertex(Vector3(data.width * C, y, z * C))
	im.surface_end()
	_grid.mesh = im


# ================================================================== camera & picking

func _update_camera(delta := 0.0) -> void:
	if marks.drive(cam, delta):
		return
	cam.fov = 55.0
	var pitch := -PI / 2.0 + 0.001 if top_down else cam_pitch
	var dir := Vector3(sin(cam_yaw) * cos(pitch), -sin(pitch), cos(cam_yaw) * cos(pitch))
	cam.position = cam_target + dir * cam_dist
	cam.look_at(cam_target, Vector3.UP if not top_down else Vector3.FORWARD)


func _mouse_ray() -> Array:
	var mp := get_viewport().get_mouse_position()
	return [cam.project_ray_origin(mp), cam.project_ray_normal(mp)]


func _pick() -> void:
	if Game.args.has("hover"):
		var at := str(Game.args.hover).split_floats(",")
		_hover = Vector3i(int(at[0]), int(at[1]), storey)
		_hover_point = LevelData.cell_center(_hover.x, _hover.y, storey)
		if at.size() > 3:
			_rect_from = Vector3i(int(at[2]), int(at[3]), storey)
		return
	var r := _mouse_ray()
	var o: Vector3 = r[0]
	var d: Vector3 = r[1]
	var plane_y := storey * H
	_hover = Vector3i(-1, -1, -1)
	_hover_prop = _pick_prop(o, d)
	_hover_mark = marks.pick(o, d)
	_hover_zone = zones.pick(o, d)
	if absf(d.y) < 0.0001:
		return
	var t := (plane_y - o.y) / d.y
	if t < 0.0:
		return
	_hover_point = o + d * t
	var cx := floori(_hover_point.x / C)
	var cz := floori(_hover_point.z / C)
	if data.inside(cx, cz, storey):
		_hover = Vector3i(cx, cz, storey)


func _pick_prop(o: Vector3, d: Vector3) -> int:
	var best := -1
	var bt := INF
	for n in _props.get_children():
		if not (n as Node3D).visible:
			continue
		var node := n as Node3D
		var aabb := PreviewRenderer.model_aabb(node)
		aabb = aabb.grow(0.1)
		var inv := node.global_transform.affine_inverse()
		var lo := inv * o
		var ld := (inv.basis * d).normalized()
		var hit: Variant = aabb.intersects_ray(lo, ld)
		if hit != null:
			var t := lo.distance_to(hit)
			if t < bt:
				bt = t
				best = int(node.get_meta("prop_index", -1))
	return best


func focus_cell(c: Vector3i) -> void:
	storey = clampi(c.z, 0, data.floors() - 1)
	cam_target = LevelData.cell_center(c.x, c.y, c.z)
	cam_dist = 18.0
	selection = {"type": "cell", "cell": c}
	_geo_dirty = true
	_rebuild_now()
	_refresh_inspector()
	_refresh_header()


# ================================================================== per frame

func _process(delta: float) -> void:
	_update_camera(delta)
	if _rebuild_t >= 0.0:
		_rebuild_t -= delta
		if _rebuild_t < 0.0:
			_rebuild_now()
	if marks.looking >= 0:
		_cursor.visible = false
		return
	var over_ui := _mouse_over_ui()
	if not over_ui:
		_pick()
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not Game.args.has("hover") and (_rect_from.x >= 0 or pieces.dragging()):
		_let_go(false)                # over a panel, which kept that for itself
	pieces.follow()
	wires.refresh()
	_update_cursor()
	ghost.refresh()
	if _grab and selection.get("type", "") in ["prop", "mark"]:
		_move_selected_prop_to_cursor()
	_msg_t -= delta
	_update_status()
	var move := pan_keys(not pieces.placing())
	if move.length() > 0.1 and not _text_focus() and not Input.is_key_pressed(KEY_CTRL) and not Input.is_key_pressed(KEY_META):
		var fwd := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
		var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
		cam_target += (right * move.x + fwd * -move.y) * delta * cam_dist * 0.9


## The editor's own keys never change, so its WASD stays put too when the player moves theirs.
## The arrows do too, except while they move a piece.
static func pan_keys(arrows: bool) -> Vector2:
	var on := func(a: Key, b: Key) -> float: return 1.0 if Input.is_physical_key_pressed(a) or arrows and Input.is_physical_key_pressed(b) else 0.0
	return Vector2(on.call(KEY_D, KEY_RIGHT) - on.call(KEY_A, KEY_LEFT), on.call(KEY_S, KEY_DOWN) - on.call(KEY_W, KEY_UP)).limit_length(1.0)


func _text_focus() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit or f is SpinBox


func _mouse_over_ui() -> bool:
	var h := get_viewport().gui_get_hovered_control()
	return not Game.args.has("hover") and h != null and h != ui and h.mouse_filter != Control.MOUSE_FILTER_IGNORE


func _update_cursor() -> void:
	if _hover.x < 0 or pieces.placing() or tool != "select" and brush.get("kind", "") in ["prop", "light", "mark", "hook", "watch", "stand"]:
		_cursor.visible = false
		return
	_cursor.visible = true
	var a := _hover
	var b := _hover
	if _rect_from.x >= 0:
		a = Vector3i(mini(_rect_from.x, _hover.x), mini(_rect_from.y, _hover.y), storey)
		b = Vector3i(maxi(_rect_from.x, _hover.x), maxi(_rect_from.y, _hover.y), storey)
	var w := (b.x - a.x + 1) * C
	var d := (b.y - a.y + 1) * C
	(_cursor.mesh as BoxMesh).size = Vector3(w, 0.08, d)
	_cursor.position = Vector3(a.x * C + w * 0.5, storey * H + 0.06, a.y * C + d * 0.5)
	var col := Color(1, 0.3, 0.3, 0.35) if (tool == "erase" or _stroke_erase) else Color(1.0, 0.85, 0.2, 0.1 if ghost.shows() else 0.35)
	(_cursor.material_override as StandardMaterial3D).albedo_color = col


func _prop_cursor() -> Vector3:
	var p := _hover_point
	if snap:
		p.x = snappedf(p.x, 0.5)
		p.z = snappedf(p.z, 0.5)
	p.y = storey * H + prop_height
	return p


func _update_status() -> void:
	var cell := "-"
	var under := ""
	if _hover.x >= 0:
		cell = "%d, %d" % [_hover.x, _hover.y]
		var ch := data.ch(_hover.x, _hover.y, storey)
		var e := EditorCatalog.for_cell(ch, data.opts(_hover.x, _hover.y, storey))
		under = "'%s' %s" % [ch, e.get("label", "")]
	var s := "Storey %d/%d   ·   cell %s %s   ·   brush: %s   ·   tool: %s   ·   rot %d   ·   snap %s%s" % [
		storey + 1, data.floors(), cell, under, brush.get("label", "-"), tool, brush_rot * 90, "on" if snap else "off",
		("   ·   height %.2f" % prop_height) if brush.get("kind", "") != "cell" else ""]
	if pieces.placing():
		s = pieces.status()
	elif wires.busy():
		s = wires.status()
	if _msg_t > 0.0:
		s = _msg + "      " + s
	_status.text = s


func message(t: String) -> void:
	_msg = t
	_msg_t = 3.0


# ================================================================== input

func _unhandled_input(e: InputEvent) -> void:
	if ModalPanel.any_open():
		return
	if e is InputEventJoypadButton and e.is_pressed():
		if e.is_action("pause") or e.is_action("ui_cancel"):
			_exit()
		else:
			message("The editor needs a mouse and a keyboard. %s: back to the menu." % Keys.code_label("joy:1"))
		return
	if marks.looking >= 0:
		marks.handle(e)
		return
	if e is InputEventMouseButton:
		_mouse_button(e as InputEventMouseButton)
	elif e is InputEventMouseMotion:
		var mm := e as InputEventMouseMotion
		if _orbit:
			cam_yaw -= mm.relative.x * 0.006
			cam_pitch = clampf(cam_pitch - mm.relative.y * 0.006, -1.5, -0.12)
		elif _pan:
			var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
			var fwd := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
			cam_target += (-right * mm.relative.x + fwd * mm.relative.y) * cam_dist * 0.0018
		elif _stroke:
			_continue_stroke()
	elif e is InputEventKey and e.pressed and not e.echo:
		_key(e as InputEventKey)


func _mouse_button(mb: InputEventMouseButton) -> void:
	if pieces.placing() and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] and not mb.alt_pressed and not _orbit:
		pieces.mouse(mb)
		return
	if wires.busy() and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] and not mb.alt_pressed and not _orbit:
		wires.mouse(mb)
		return
	match mb.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			if mb.pressed:
				cam_dist = maxf(cam_dist * 0.88, 4.0)
		MOUSE_BUTTON_WHEEL_DOWN:
			if mb.pressed:
				cam_dist = minf(cam_dist * 1.13, maxf(400.0, maxf(data.width, data.height) * C * 0.9))
		MOUSE_BUTTON_MIDDLE:
			_orbit = mb.pressed and not mb.shift_pressed
			_pan = mb.pressed and mb.shift_pressed
		MOUSE_BUTTON_RIGHT:
			if mb.alt_pressed:
				_orbit = mb.pressed
				return
			if mb.pressed:
				_begin_erase()
			else:
				_orbit = false                # Alt may have come up first
				_end_stroke()
		MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _grab:
					_grab = false
					mark_dirty(false)
					message("Moved")
					return
				if mb.alt_pressed or tool == "pick":
					_eyedrop()
				elif tool == "select":
					_select_under_cursor()
					_rect_from = _hover       # dragged on from here, it's a rectangle
				elif brush.get("kind", "") == "zone" and tool != "erase":
					_rect_from = _hover
				elif tool == "erase":
					_begin_erase()
				elif mb.shift_pressed or tool == "rect":
					if _hover.x >= 0 and brush.get("kind", "") == "cell":
						_rect_from = _hover
				else:
					_begin_paint()
			else:
				_let_go(mb.shift_pressed)


## The left button is up again: what was dragged is done.
func _let_go(shift: bool) -> void:
	if pieces.placing():
		pieces.let_go(shift)
	elif _rect_from.x >= 0 and tool == "select":
		if _hover.x >= 0 and _hover != _rect_from:
			pieces.select_box(_rect_from, _hover)
	elif _rect_from.x >= 0 and brush.get("kind", "") == "zone" and tool != "erase":
		_draw_zone(_rect_from, _hover)
	elif _rect_from.x >= 0:
		_fill_rect(_rect_from, _hover, tool == "erase")
	_rect_from = Vector3i(-1, -1, -1)
	_end_stroke()


func _key(k: InputEventKey) -> void:
	if wires.key(k) or pieces.key(k):
		return
	var ctrl := k.ctrl_pressed or k.meta_pressed
	match k.physical_keycode:
		KEY_Z:
			if ctrl:
				if k.shift_pressed:
					redo()
				else:
					undo()
			else:
				_rotate(-1, k.shift_pressed)
		KEY_Y:
			if ctrl:
				redo()
		KEY_X:
			_rotate(1, k.shift_pressed)
		KEY_S:
			if ctrl:
				save()
		KEY_O:
			if ctrl:
				open_dialog()
		KEY_F:
			if ctrl:
				_search.grab_focus()
			else:
				playtest(true)
		KEY_F5:
			playtest(false)
		KEY_PAGEUP:
			set_storey(storey + 1)
		KEY_PAGEDOWN:
			set_storey(storey - 1)
		KEY_TAB:
			top_down = not top_down
		KEY_G:
			if selection.get("type", "") in ["prop", "mark"]:
				grab_selection()
			else:
				snap = not snap
		KEY_Q:
			set_tool("select")
		KEY_B:
			set_tool("paint")
		KEY_E:
			set_tool("erase")
		KEY_I:
			set_tool("pick")
		KEY_R:
			set_tool("rect")
		KEY_C:
			hide_roofs = not hide_roofs
			mark_dirty(true)
		KEY_U:
			show_upper = not show_upper
			mark_dirty(true)
		KEY_L:
			labels = not labels
			mark_dirty(false)
		KEY_BRACKETLEFT:
			prop_height = maxf(prop_height - 0.25, -1.0)
		KEY_BRACKETRIGHT:
			prop_height = minf(prop_height + 0.25, H)
		KEY_DELETE, KEY_BACKSPACE:
			_delete_selection()
		KEY_F1:
			_toggle_help()
		KEY_ESCAPE:
			if _grab:
				_grab = false
				undo()                # back where it was
			elif selection.is_empty():
				_exit()
			else:
				selection = {}
				_refresh_inspector()
				_update_selection_box()


func _rotate(dir: int, big: bool) -> void:
	if brush.get("kind", "") in ["prop", "mark"] or selection.get("type", "") in ["prop", "mark"]:
		var step := 90.0 if big else 15.0
		if selection.get("type", "") in ["prop", "mark"] and tool == "select":
			snapshot()
			var p := _selected_free()
			p.yaw = fposmod(float(p.get("yaw", 0.0)) + step * dir, 360.0)
			mark_dirty(false)
			_refresh_inspector()
		else:
			prop_yaw = fposmod(prop_yaw + step * dir, 360.0)
			_refresh_dial()
		return
	if brush.get("char", "") == "E" and tool != "select":
		lift_doors = _next_doors(lift_doors, dir)
		_refresh_dial()
		return
	if LevelData.is_ramp(brush.get("char", "")) and tool != "select":
		var order := [">", "V", "<", "^"]
		var i := order.find(brush.char)
		select_brush(EditorCatalog.by_id("core:" + order[posmod(i + dir, 4)]))
		return
	if selection.get("type", "") == "cell" and tool == "select":
		var c: Vector3i = selection.cell
		snapshot()
		if data.ch(c.x, c.y, c.z) == "E":
			_set_opt(c, "doors", _next_doors(str(data.opts(c.x, c.y, c.z).get("doors", "")), dir))
			mark_dirty(false)
			_refresh_inspector()
			return
		data.set_rot(c.x, c.y, c.z, data.rot(c.x, c.y, c.z) + dir)
		mark_dirty(true)
		_refresh_inspector()
		return
	brush_rot = posmod(brush_rot + dir, 4)
	_refresh_dial()


## Which side an elevator's doors are on: the level's own choice, then round the compass.
static func _next_doors(now: String, dir: int) -> String:
	var ring := ["", "n", "e", "s", "w"]
	return ring[posmod(maxi(ring.find(now), 0) + dir, ring.size())]


## Sets one option of a cell, or takes it out ("").
func _set_opt(c: Vector3i, key: String, v: Variant) -> void:
	var o := data.opts(c.x, c.y, c.z).duplicate()
	if v is String and v == "":
		o.erase(key)
	else:
		o[key] = v
	data.set_opts(c.x, c.y, c.z, o)


# ================================================================== editing

## The zone brush: a dragged rectangle becomes an area or a music zone.
func _draw_zone(a: Vector3i, b: Vector3i) -> void:
	if b.x < 0:
		return
	snapshot()
	selection = zones.add(brush.table, a, b)
	mark_dirty(false)
	_refresh_inspector()


func _begin_paint() -> void:
	var kind: String = brush.get("kind", "")
	if kind == "zone":
		return
	if kind == "prop":
		if _hover_point == Vector3.ZERO:
			return
		snapshot()
		var p := _prop_cursor()
		if not data.meta.has("props"):
			data.meta.props = []
		data.meta.props.append({"prop": brush.prop, "pos": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)], "yaw": prop_yaw})
		mark_dirty(false)
		return
	if kind == "mark":
		if _hover_point == Vector3.ZERO:
			return
		snapshot()
		selection = {"type": "mark", "index": marks.add(brush.mark, _prop_cursor(), prop_yaw)}
		mark_dirty(false)
		_refresh_inspector()
		return
	if kind in ["watch", "stand"]:
		if _hover_point == Vector3.ZERO:
			return
		snapshot()
		if not data.meta.has("props"):
			data.meta.props = []
		if brush.get("row", {}).has("flag"):              # there's one for each team
			data.meta.props = (data.meta.props as Array).filter(func(p: Dictionary) -> bool: return p.get("flag", "") != brush.row.flag)
		data.meta.props.append(watch_row() if kind == "watch" else stand_row())
		mark_dirty(false)
		return
	if kind in ["light", "hook"]:
		snapshot()
		var p := _prop_cursor()
		if not data.meta.has("props"):
			data.meta.props = []
		var where := [snappedf(p.x, 0.01), snappedf(hang_height(), 0.01), snappedf(p.z, 0.01)]
		data.meta.props.append({"light": brush.light, "pos": where, "energy": 2.2, "range": 9.0} if kind == "light" else {"grapple": brush.hook, "pos": where})
		mark_dirty(false)
		return
	if _hover.x < 0:
		return
	snapshot()
	_stroke = true
	_stroke_erase = false
	_last_painted = Vector3i(-1, -1, -1)
	_paint_at(_hover)


func _begin_erase() -> void:
	if not _hover_zone.is_empty():
		selection = _hover_zone
		_delete_selection()
		return
	if _hover_mark >= 0:
		snapshot()
		data.meta.marks.remove_at(_hover_mark)
		selection = {}
		mark_dirty(false)
		_refresh_inspector()
		return
	if _hover_prop >= 0 and (brush.get("kind", "") != "cell" or _hover.x < 0):
		snapshot()
		data.meta.props.remove_at(_hover_prop)
		selection = {}
		mark_dirty(false)
		_refresh_inspector()
		return
	if _hover.x < 0:
		return
	snapshot()
	_stroke = true
	_stroke_erase = true
	_last_painted = Vector3i(-1, -1, -1)
	_erase_at(_hover)


func _continue_stroke() -> void:
	if _hover.x < 0 or _hover == _last_painted:
		return
	if _stroke_erase:
		_erase_at(_hover)
	else:
		_paint_at(_hover)


func _end_stroke() -> void:
	_stroke = false
	_stroke_erase = false


func _paint_at(c: Vector3i) -> void:
	_last_painted = c
	var ch: String = brush.get("char", "")
	if ch == "":
		return
	var plain := data.ch(c.x, c.y, c.z)
	put_brush(data, c)
	mark_dirty(LevelData.CORE.get(ch, {}).get("group", "") == "Terrain" or LevelData.CORE.get(plain, {}).get("group", "") == "Terrain")
	_add_recent(brush)


## Puts what the brush holds in a cell of `d`, with everything that comes with it, and says which cells it wrote.
## The preview does the same in a copy of the level.
func put_brush(d: LevelData, c: Vector3i) -> Array[Vector3i]:
	var ch: String = brush.get("char", "")
	if ch == "":
		return []
	if LevelData.is_ramp(ch):
		return _place_ramp(d, c, ch)
	if ch == "E":
		return _place_shaft(d, c)
	if ch == "|":
		return _place_ladder(d, c)
	d.set_ch(c.x, c.y, c.z, ch)
	var o: Dictionary = brush.get("opts", {})
	d.set_opts(c.x, c.y, c.z, o.duplicate())
	d.set_rot(c.x, c.y, c.z, brush_rot if LevelPiece.has_way(ch) else 0)
	return [c]


## Ramps place both halves, the stairwell holes above them and the landing beyond (adding a
## storey on top if needed).
func _place_ramp(d: LevelData, c: Vector3i, ch: String) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var way: Vector2i = LevelData.RAMP_DIR[ch]
	if c.z + 1 >= d.floors():
		d.storey_on_top()
	for i in 2:
		var x := c.x + way.x * i
		var y := c.y + way.y * i
		d.set_ch(x, y, c.z, ch)
		d.set_ch(x, y, c.z + 1, "_")
		out.append_array([Vector3i(x, y, c.z), Vector3i(x, y, c.z + 1)])
	var lx := c.x + way.x * 2
	var ly := c.y + way.y * 2
	if LevelData.is_void(d.ch(lx, ly, c.z + 1)):
		d.set_ch(lx, ly, c.z + 1, ",")
		out.append(Vector3i(lx, ly, c.z + 1))
	return out


## A ladder brings the hole it goes up through, and a landing if there's nowhere to step off.
func _place_ladder(d: LevelData, c: Vector3i) -> Array[Vector3i]:
	var out: Array[Vector3i] = [c, c + Vector3i(0, 0, 1)]
	if c.z + 1 >= d.floors():
		d.storey_on_top()
	d.set_ch(c.x, c.y, c.z, "|")
	d.set_opts(c.x, c.y, c.z, {})
	d.set_rot(c.x, c.y, c.z, brush_rot)
	if d.ch(c.x, c.y, c.z + 1) != "|":
		d.set_ch(c.x, c.y, c.z + 1, "_")
	var l := Ladder.new(d, c)
	if l.exits.is_empty() or l.exits[0].z != c.z + l.storeys:
		var to := c + Vector3i(roundi(l.dir.x), roundi(l.dir.z), l.storeys)
		if LevelData.is_void(d.ch(to.x, to.y, to.z)):
			d.set_ch(to.x, to.y, to.z, ",")
			out.append(to)
	return out


func _erase_at(c: Vector3i) -> void:
	_last_painted = c
	var was := data.ch(c.x, c.y, c.z)
	if was == "E":
		for f in data.floors():
			if data.ch(c.x, c.y, f) == "E":
				data.set_ch(c.x, c.y, f, "." if f == 0 else ERASE_UPPER)
				data.set_opts(c.x, c.y, f, {})
		mark_dirty(true)
		return
	data.set_ch(c.x, c.y, c.z, "." if c.z == 0 else ERASE_UPPER)
	data.set_opts(c.x, c.y, c.z, {})
	data.set_rot(c.x, c.y, c.z, 0)
	if (LevelData.is_ramp(was) or was == "|") and c.z + 1 < data.floors() and data.ch(c.x, c.y, c.z + 1) == "_":
		data.set_ch(c.x, c.y, c.z + 1, ERASE_UPPER)
	mark_dirty(true)


func _fill_rect(a: Vector3i, b: Vector3i, erase: bool) -> void:
	if a.x < 0 or b.x < 0:
		return
	snapshot()
	for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
		for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
			if erase:
				_erase_at(Vector3i(x, y, storey))
			else:
				_paint_at(Vector3i(x, y, storey))


func _eyedrop() -> void:
	if _hover_prop >= 0:
		var p: Dictionary = data.meta.props[_hover_prop]
		if p.has("prop"):
			select_brush(EditorCatalog.by_id("prop:" + str(p.prop)))
			prop_yaw = float(p.get("yaw", 0.0))
			_refresh_dial()
		elif p.has("grapple"):
			select_brush(EditorCatalog.by_id("hook:" + str(p.grapple)))
		elif p.has("camera") or p.has("alarm"):
			select_brush(EditorCatalog.by_id("watch:" + (str(p.camera) if p.has("camera") else "alarm")))
			prop_yaw = float(p.get("yaw", 0.0))
		elif Stands.is_one(p):
			select_brush(EditorCatalog.by_id(Stands.brush(p)))
			prop_yaw = float(p.get("yaw", 0.0))
		return
	if _hover.x < 0:
		return
	var e := EditorCatalog.for_cell(data.ch(_hover.x, _hover.y, storey), data.opts(_hover.x, _hover.y, storey))
	if not e.is_empty():
		select_brush(e)
		brush_rot = data.rot(_hover.x, _hover.y, storey)
		_refresh_dial()


func _select_under_cursor() -> void:
	if not _hover_zone.is_empty():
		selection = _hover_zone.duplicate()
	elif _hover_mark >= 0:
		selection = {"type": "mark", "index": _hover_mark}
	elif _hover_prop >= 0:
		selection = {"type": "prop", "index": _hover_prop}
	elif _hover.x >= 0:
		selection = {"type": "cell", "cell": _hover}
	else:
		selection = {}
	zones.rebuild()
	wires.rebuild()
	_refresh_inspector()
	_update_selection_box()


func _update_selection_box() -> void:
	if _sel_frame:
		_sel_frame.queue_free()
		_sel_frame = null
	(_sel_box.material_override as StandardMaterial3D).albedo_color.a = 0.07 if selection.get("type", "") == "box" else 0.25
	match selection.get("type", ""):
		"cell", "box":
			var b := pieces.box()
			var size := Vector3(b.to.x - b.from.x + 1, b.to.z - b.from.z + 1, b.to.y - b.from.y + 1) * Vector3(C, H, C)
			(_sel_box.mesh as BoxMesh).size = size
			_sel_box.global_transform = Transform3D(Basis(), Vector3(b.from.x * C, b.from.z * H, b.from.y * C) + size * 0.5)
			if selection.type == "box":
				_sel_frame = EditorGhost._frame(Vector3(b.from.x * C, b.from.z * H, b.from.y * C), size, Color(0.35, 0.95, 1.0))
				add_child(_sel_frame)
			_sel_box.visible = true
		"prop":
			if selection.index < _props.get_child_count():
				var n: Node3D = _props.get_child(selection.index)
				var aabb := PreviewRenderer.model_aabb(n)
				(_sel_box.mesh as BoxMesh).size = aabb.size + Vector3.ONE * 0.1
				_sel_box.global_transform = n.global_transform * Transform3D(Basis(), aabb.get_center())
				_sel_box.visible = true
				if (data.meta.props[selection.index] as Dictionary).has("prop"):
					if _sel_arrow == null:
						_sel_arrow = PreviewRenderer.facing_arrow(Color(1.0, 0.85, 0.3))
						add_child(_sel_arrow)
					_sel_arrow.position = n.position
					_sel_arrow.rotation.y = n.rotation.y
					_sel_arrow.visible = true
					return
		"mark":
			if selection.index < marks.get_child_count():
				var mk := marks.get_child(selection.index) as Node3D
				var is_cam: bool = marks.list()[selection.index].get("kind", "") == "camera"
				(_sel_box.mesh as BoxMesh).size = Vector3(0.6, 0.6, 0.8) if is_cam else Vector3(0.9, 1.8, 0.9)
				_sel_box.global_transform = Transform3D(Basis(Vector3.UP, mk.rotation.y), mk.position + (Vector3.ZERO if is_cam else Vector3.UP * 0.9))
				_sel_box.visible = true
		_:
			_sel_box.visible = false
	if _sel_arrow:
		_sel_arrow.visible = false


## The free-placed thing (prop, light or mark) that's selected.
func _selected_free() -> Dictionary:
	return data.meta.marks[selection.index] if selection.type == "mark" else data.meta.props[selection.index]


func grab_selection() -> void:
	snapshot()
	set_tool("select")
	_grab = true
	message("Moving: click to drop")


func _move_selected_prop_to_cursor() -> void:
	var p := _selected_free()
	var holder: Node3D = marks if selection.type == "mark" else _props
	var c := _prop_cursor()
	p.pos = [snappedf(c.x, 0.01), float((p.pos as Array)[1]), snappedf(c.z, 0.01)]
	if holder.get_child_count() > selection.index:
		(holder.get_child(selection.index) as Node3D).position = Vector3(c.x, float((p.pos as Array)[1]), c.z)
	_update_selection_box()
	dirty = true


func _delete_selection() -> void:
	if selection.get("type", "") == "box":
		pieces.delete()
		return
	match selection.get("type", ""):
		"zone":
			snapshot()
			data.meta[selection.table].remove_at(int(selection.index))
			if (data.meta[selection.table] as Array).is_empty():
				data.meta.erase(selection.table)
			mark_dirty(false)
		"mark":
			snapshot()
			data.meta.marks.remove_at(selection.index)
			mark_dirty(false)
		"prop":
			snapshot()
			data.meta.props.remove_at(selection.index)
			mark_dirty(false)
		"cell":
			var c: Vector3i = selection.cell
			snapshot()
			_erase_at(c)
	selection = {}
	_refresh_inspector()
	_update_selection_box()


func set_storey(f: int) -> void:
	storey = clampi(f, 0, data.floors() - 1)
	cam_target.y = storey * H
	selection = {}
	_geo_dirty = true
	_rebuild_now()
	_refresh_header()
	_refresh_inspector()


func set_tool(t: String, wiring := false) -> void:
	if not wiring:
		wires.leave()
	if t != "paint" and pieces.placing():
		pieces.end()
	tool = t
	for k in _tool_buttons:
		(_tool_buttons[k] as Button).button_pressed = k == t


# ================================================================== file actions

func save() -> void:
	if data.path == "":
		save_as()
		return
	var issues := LevelValidator.check(data)
	var errors := issues.filter(func(i: Dictionary) -> bool: return i.level == "error")
	if not errors.is_empty():
		EditorDialogs.validation(self, issues, _write)
		return
	_write()


func _write() -> void:
	var err := data.save()
	if err == OK:
		dirty = false
		message("Saved " + data.path)
		_refresh_header()
		if data.mode() == "room":
			pieces.rooms_changed()
	else:
		message("Save failed: " + error_string(err))


func save_as() -> void:
	var fd := _file_dialog(FileDialog.FILE_MODE_SAVE_FILE)
	fd.file_selected.connect(func(p: String) -> void:
		if not p.ends_with(".txt"):
			p += ".txt"
		data.path = p
		save())
	fd.current_file = (data.meta.get("name", "level") as String).to_snake_case() + ".txt"


func open_dialog() -> void:
	var fd := _file_dialog(FileDialog.FILE_MODE_OPEN_FILE)
	fd.file_selected.connect(func(p: String) -> void:
		var d := LevelData.load_file(p)
		if d:
			load_data(d, p))


func _file_dialog(mode: FileDialog.FileMode) -> FileDialog:
	var fd := FileDialog.new()
	fd.file_mode = mode
	fd.access = FileDialog.ACCESS_RESOURCES if OS.has_feature("editor") else FileDialog.ACCESS_USERDATA
	fd.current_dir = data.path.get_base_dir() if data.path != "" else Game.levels_dir()
	fd.filters = PackedStringArray(["*.txt ; BERT-FORGE levels"])
	fd.close_requested.connect(fd.queue_free)
	fd.file_selected.connect(func(_p: String) -> void: fd.queue_free())
	ui.add_child(fd)
	fd.popup_centered(Vector2i(900, 600))
	return fd


## F5 plays the level in its real rules; F walks it with enemies frozen. Both come back here.
func playtest(walk: bool) -> void:
	if data.mode() == "room":
		message("This is a room. Save it and place it in a level to play it (Rooms, in the palette)")
		return
	var issues := LevelValidator.check(data)
	var go := func() -> void:
		var scene := Registry.path("mission_scene", "res://game/scenes/mission.tscn")
		if data.mode() == "arena":
			scene = Registry.path("arena_scene", "res://game/scenes/arena.tscn")
		elif data.mode() == "hub":
			scene = Registry.path("hub_scene", "res://game/scenes/hub.tscn")
		var modes: Array = data.meta.modes.filter(func(m: Variant) -> bool: return ArenaMatch.MODES.has(m)) if data.meta.get("modes") is Array else []
		var what: String = modes[0] if not modes.is_empty() else "ffa"          # what it's made for
		Game.goto(scene, {"level": data.path, "level_data": data.duplicate_data(), "from_editor": true,
			"freeze_enemies": walk, "runner": Game.runner, "bots": ArenaMatch.most_bots(what, data) if ArenaMatch.MODES[what].has("bots") else 5, "mode": what, "score_limit": int(ArenaMatch.MODES[what].get("score", 15))})
	if not issues.filter(func(i: Dictionary) -> bool: return i.level == "error").is_empty():
		EditorDialogs.validation(self, issues, go)
	else:
		go.call()


func _exit() -> void:
	if dirty:
		EditorDialogs.confirm("Leave without saving?", Game.goto_menu)
	else:
		Game.goto_menu()


# ================================================================== UI

func _build_ui() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 5
	add_child(cl)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = UiKit.theme()
	cl.add_child(ui)
	_build_left()
	_build_right()
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -32
	bar.offset_left = 380
	bar.offset_right = -330
	bar.add_theme_stylebox_override("panel", UiKit.style(Color(0, 0, 0, 0.7), Color(0, 0, 0, 0), 0, 0, 6))
	ui.add_child(bar)
	_panels.append(bar)
	_status = UiKit.label("", 14, UiKit.TEXT)
	bar.add_child(_status)


func _build_left() -> void:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_panels.append(p)
	p.offset_right = 380
	p.add_theme_stylebox_override("panel", UiKit.style(UiKit.PANEL, UiKit.LINE, 0, 1, 10))
	ui.add_child(p)
	var v := UiKit.vbox(6)
	p.add_child(v)
	v.add_child(UiKit.label("LEVEL EDITOR", 22, UiKit.GOLD))
	_header = UiKit.label("", 13, UiKit.DIM)
	_header.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_header.custom_minimum_size.x = 350
	v.add_child(_header)
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	v.add_child(g)
	for b in [["New", func() -> void: EditorDialogs.new_level(self)], ["Open", open_dialog], ["Save", save], ["Save as", save_as],
			["Settings", func() -> void: EditorDialogs.settings(self)], ["Objectives", func() -> void: EditorDialogs.objectives(self)],
			["Validate", func() -> void: EditorDialogs.validation(self, LevelValidator.check(data))], ["Resize", func() -> void: EditorDialogs.resize(self)],
				["Report", func() -> void: EditorDialogs.report(self)], ["Generate", func() -> void: EditorDialogs.generate(self)], ["Cutscenes", func() -> void: EditorDialogs.cutscenes(self)], ["Playtest F5", func() -> void: playtest(false)], ["Walk F", func() -> void: playtest(true)], ["Help F1", _toggle_help], ["Menu", _exit]]:
		var btn := UiKit.button(b[0], b[1])
		btn.custom_minimum_size = Vector2(84, 28)
		btn.add_theme_font_size_override("font_size", 13)
		g.add_child(btn)
	# storeys
	var sr := UiKit.hbox(4)
	v.add_child(sr)
	sr.add_child(UiKit.button("<", func() -> void: set_storey(storey - 1)))
	_storey_label = UiKit.label("", 15)
	_storey_label.custom_minimum_size.x = 92
	sr.add_child(_storey_label)
	sr.add_child(UiKit.button(">", func() -> void: set_storey(storey + 1)))
	sr.add_child(UiKit.button("+ Storey", func() -> void:
		snapshot()
		data.storey_on_top()
		set_storey(data.floors() - 1)
		mark_dirty(true)))
	sr.add_child(UiKit.button("- Storey", func() -> void:
		if data.floors() > 1:
			EditorDialogs.confirm("Remove storey %d and everything on it?" % (storey + 1), func() -> void:
				snapshot()
				data.remove_storey(storey)
				set_storey(storey - 1)
				mark_dirty(true))))
	var line := UiKit.hbox(4)
	v.add_child(line)
	line.add_child(UiKit.label("Theme", 14, UiKit.DIM))
	_theme_opt = OptionButton.new()
	for t in Registry.themes:
		_theme_opt.add_item(Registry.themes[t].get("name", t))
	_theme_opt.item_selected.connect(_on_theme)
	line.add_child(_theme_opt)
	var roofs := CheckBox.new()
	roofs.text = "Hide roofs (C)"
	roofs.button_pressed = hide_roofs
	roofs.toggled.connect(func(on: bool) -> void:
		hide_roofs = on
		mark_dirty(true))
	line.add_child(roofs)
	# tools
	var tools := UiKit.hbox(3)
	v.add_child(tools)
	for t in [["paint", "Paint B"], ["rect", "Rect R"], ["erase", "Erase E"], ["pick", "Pick I"], ["select", "Select Q"]]:
		var tid: String = t[0]
		var tb := UiKit.button(t[1], func() -> void: set_tool(tid))
		tb.toggle_mode = true
		tb.add_theme_font_size_override("font_size", 12)
		tb.custom_minimum_size = Vector2(66, 26)
		tools.add_child(tb)
		_tool_buttons[tid] = tb
	set_tool("paint")
	# search, favourites, recent
	_search = LineEdit.new()
	_search.placeholder_text = "Search the palette (Ctrl+F)"
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_t: String) -> void: _build_palette())
	v.add_child(_search)
	v.add_child(UiKit.label("Favourites (right-click an entry to pin)", 12, UiKit.DIM))
	_favs = HFlowContainer.new()
	v.add_child(_favs)
	v.add_child(UiKit.label("Recent", 12, UiKit.DIM))
	_recent_box = HFlowContainer.new()
	v.add_child(_recent_box)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_palette = UiKit.vbox(2)
	_palette.custom_minimum_size.x = 350
	scroll.add_child(_palette)
	for cat in EditorCatalog.CATEGORY_ORDER:
		_open[cat] = cat in ["Terrain", "Gameplay", "Enemies"]
	_build_palette()
	_refresh_quick()


func _build_right() -> void:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_panels.append(p)
	p.offset_left = -330
	p.add_theme_stylebox_override("panel", UiKit.style(UiKit.PANEL, UiKit.LINE, 0, 1, 10))
	ui.add_child(p)
	var v := UiKit.vbox(6)
	p.add_child(v)
	v.add_child(UiKit.label("Brush", 16, UiKit.GOLD))
	_turntable = PreviewRenderer.Turntable.new()
	_turntable.custom_minimum_size = Vector2(306, 230)
	v.add_child(_turntable)
	_brush_name = UiKit.label("", 19, UiKit.TEXT)
	v.add_child(_brush_name)
	_facing_row = UiKit.hbox(8)
	_dial = FacingDial.new()
	_facing_row.add_child(_dial)
	_dial_label = UiKit.label("", 14, UiKit.TEXT)
	_dial_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_facing_row.add_child(_dial_label)
	v.add_child(_facing_row)
	_brush_desc = UiKit.label("", 13, UiKit.DIM)
	_brush_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_brush_desc.custom_minimum_size.x = 300
	v.add_child(_brush_desc)
	pieces.panel(v)
	v.add_child(HSeparator.new())
	v.add_child(UiKit.label("Inspector", 16, UiKit.GOLD))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_inspector = UiKit.vbox(5)
	_inspector.custom_minimum_size.x = 300
	scroll.add_child(_inspector)


func _on_theme(i: int) -> void:
	snapshot()
	var ths: Array = data.meta.get("themes", [])
	while ths.size() < data.floors():
		ths.append(ths[ths.size() - 1] if not ths.is_empty() else Registry.default_theme)
	ths[storey] = Registry.themes.keys()[i]
	data.meta.themes = ths
	mark_dirty(true)


func _refresh_header() -> void:
	if _header == null or data == null:
		return
	_header.text = "%s%s\n%s  ·  %s  ·  %d x %d" % [data.meta.get("name", "Untitled"), "  *" if dirty else "", data.path if data.path != "" else "(not saved)", data.mode(), data.width, data.height]
	_storey_label.text = "Storey %d / %d" % [storey + 1, data.floors()]
	_storey_label.tooltip_text = "Floor " + data.storey_title(storey)
	if data.street() > 0 or data.storey_name(storey) != "":
		_storey_label.text += "\n" + data.storey_title(storey)
	var th := data.theme_for(storey)
	var idx := Registry.themes.keys().find(th)
	if idx >= 0:
		_theme_opt.select(idx)


# ------------------------------------------------------------------ palette

func _build_palette() -> void:
	for c in _palette.get_children():
		c.queue_free()
	_entry_buttons.clear()
	var q := _search.text.strip_edges().to_lower() if _search else ""
	var all := EditorCatalog.entries()
	if q != "":
		var found := all.filter(func(e: Dictionary) -> bool:
			return str(e.label).to_lower().contains(q) or str(e.id).to_lower().contains(q) or str(e.get("desc", "")).to_lower().contains(q) or str(e.get("char", "")) == q)
		_palette.add_child(UiKit.label("%d matches" % found.size(), 13, UiKit.DIM))
		_palette.add_child(_entry_grid(found, true))
		return
	for cat in EditorCatalog.CATEGORY_ORDER:
		var in_cat := all.filter(func(e: Dictionary) -> bool: return e.cat == cat)
		if in_cat.is_empty():
			continue
		var head := Button.new()
		head.text = ("v  " if _open.get(cat, false) else ">  ") + "%s  (%d)" % [cat, in_cat.size()]
		head.alignment = HORIZONTAL_ALIGNMENT_LEFT
		head.add_theme_font_size_override("font_size", 16)
		head.add_theme_color_override("font_color", UiKit.ACCENT)
		head.add_theme_stylebox_override("normal", UiKit.style(Color(0.1, 0.12, 0.17), UiKit.LINE, 3, 1))
		var cc: String = cat
		head.pressed.connect(func() -> void:
			_open[cc] = not _open.get(cc, false)
			_build_palette())
		_palette.add_child(head)
		if not _open.get(cat, false):
			continue
		var subs: Array = []
		for s in EditorCatalog.SUB_ORDER.get(cat, []):
			subs.append(s)
		if cat == "Enemies":
			for s in Registry.enemy_groups:
				if not subs.has(s):
					subs.append(s)
		if cat.begins_with("Decor") or cat == "Props on grid":
			for s in Registry.decor_groups:
				if not subs.has(s):
					subs.append(s)
		for e: Dictionary in in_cat:
			if not subs.has(e.sub):
				subs.append(e.sub)
		for sub in subs:
			var in_sub := in_cat.filter(func(e: Dictionary) -> bool: return e.sub == sub)
			if in_sub.is_empty():
				continue
			var key: String = cat + "/" + str(sub)
			var sh := Button.new()
			sh.text = ("    v  " if _open.get(key, true) else "    >  ") + "%s  (%d)" % [sub, in_sub.size()]
			sh.alignment = HORIZONTAL_ALIGNMENT_LEFT
			sh.flat = true
			sh.add_theme_font_size_override("font_size", 13)
			sh.add_theme_color_override("font_color", UiKit.DIM)
			sh.pressed.connect(func() -> void:
				_open[key] = not _open.get(key, true)
				_build_palette())
			_palette.add_child(sh)
			if _open.get(key, true):
				_palette.add_child(_entry_grid(in_sub, false))


func _entry_grid(list: Array, with_cat: bool) -> Control:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	for e: Dictionary in list:
		g.add_child(_entry_button(e, with_cat))
	return g


func _entry_button(e: Dictionary, with_cat: bool) -> Button:
	var b := Button.new()
	b.text = str(e.label) + (("\n" + str(e.cat)) if with_cat else "")
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(172, 46)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_constant_override("icon_max_width", 40)
	b.toggle_mode = true
	b.button_pressed = brush.get("id", "") == e.id
	b.tooltip_text = "%s\n%s%s" % [e.label, ("char '%s'  ·  " % e.char) if e.has("char") else "", e.get("desc", "")]
	var col := Color(e.get("color", "#ffffff"))
	b.add_theme_stylebox_override("normal", UiKit.style(Color(0.13, 0.14, 0.19), col.darkened(0.4), 3, 1, 4))
	b.add_theme_stylebox_override("pressed", UiKit.style(Color(0.08, 0.3, 0.38), UiKit.GOLD, 3, 2, 4))
	var ent := e
	b.pressed.connect(func() -> void: select_brush(ent))
	b.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
			_toggle_fav(ent))
	b.mouse_entered.connect(func() -> void: _turntable.show_entry(ent))
	b.mouse_exited.connect(func() -> void:
		if not brush.is_empty():
			_turntable.show_entry(brush))
	var wb: WeakRef = weakref(b)
	renderer.request(e, func(tex: Texture2D) -> void:
		var bb: Button = wb.get_ref()
		if bb:
			bb.icon = tex)
	_entry_buttons[e.id] = b
	return b


func select_brush(e: Dictionary) -> void:
	if e.is_empty():
		return
	if e.get("kind", "") == "room":
		if not pieces.begin(e):
			return
	else:
		pieces.put_away()
	brush = e
	if tool == "erase" or tool == "pick" or tool == "select" or pieces.placing():
		set_tool("paint")
	for id in _entry_buttons:
		var b: Button = _entry_buttons[id]
		if is_instance_valid(b):
			b.set_pressed_no_signal(id == e.id)
	_turntable.show_entry(e)
	_brush_name.text = str(e.label)
	_brush_name.add_theme_color_override("font_color", Color(e.get("color", "#ffffff")).lightened(0.2))
	var how := "LMB paint · Shift+drag fill · RMB erase · Z/X turn"
	if e.get("kind", "") == "prop":
		how = "LMB place · Z/X turn 15 (Shift 90) · [ ] height · G snap · RMB on a prop deletes"
	elif e.get("kind", "") == "mark":
		how = "LMB place · Z/X turn 15 (Shift 90) · [ ] height · RMB on a mark deletes"
	elif e.get("kind", "") == "zone":
		how = "Drag a rectangle over the floor · Select tool: click a flag to edit · RMB on a flag deletes"
	elif e.get("kind", "") == "room":
		how = "Click drops it (Shift: and keep one in hand) · Z/X turn · M mirror · Space holds it still, then arrows or dragging move it · PgUp/PgDn storey · Esc puts it away"
	elif e.get("kind", "") == "light":
		how = "LMB place a light 2.6 m up · [ ] height · RMB on it deletes"
	elif e.get("kind", "") == "hook":
		how = "LMB hang one up here · [ ] height · G snap · RMB on it deletes"
	elif e.get("kind", "") == "watch":
		how = "LMB put one up, on the wall beside it · Z/X turn it where there's no wall · [ ] height · RMB on it deletes"
	elif e.get("kind", "") == "stand":
		how = "LMB put it here · RMB on it deletes" + ("" if e.row.has("flag") else " · Z/X turn it where there's no wall")
	elif LevelData.is_ramp(e.get("char", "")):
		how = "LMB place · Z/X change direction"
	elif e.get("char", "") == "E":
		how = "LMB place on every storey · Z/X the side its doors are on · RMB takes all of it away"
	_brush_desc.text = "%s\n%s%s" % [pieces.describe(e) if pieces.placing() else str(e.get("desc", "")), ("char '%s'  ·  " % e.char) if e.has("char") else "", how]
	_refresh_dial()
	pieces.refresh_panel()


## Degrees clockwise from north that the brush will face: cells turn in 90s (rot 0 = north),
## free props by yaw (counter-clockwise in Godot, so negated).
func brush_facing_deg() -> float:
	return fposmod(-prop_yaw, 360.0) if brush.get("kind", "") in ["prop", "mark"] else float(brush_rot * 90)


func _refresh_dial() -> void:
	if _facing_row == null:
		return
	_facing_row.visible = brush.get("facing", false) == true or brush.get("char", "") == "E"
	var deg := brush_facing_deg()
	if brush.get("char", "") == "E":
		_dial.visible = lift_doors != ""
		_dial.color = Color(brush.color).lightened(0.2)
		_dial.degrees = maxi(["n", "e", "s", "w"].find(lift_doors), 0) * 90.0
		_dial_label.text = "Doors: %s\nZ / X for another side" % ({"": "where there's floor", "n": "north", "e": "east", "s": "south", "w": "west"}[lift_doors])
		return
	_dial.visible = true
	_dial.color = Color(brush.get("color", "#66ff99")).lightened(0.2)
	_dial.degrees = deg
	_dial_label.text = "Faces %s  (%d°)\nZ / X to turn%s" % [PreviewRenderer.facing_name(deg), roundi(deg),
		"  ·  Shift = 90°" if brush.get("kind", "") in ["prop", "mark"] else ""]


func _toggle_fav(e: Dictionary) -> void:
	if favorites.has(e.id):
		favorites.erase(e.id)
	else:
		favorites.append(e.id)
	_save_prefs()
	_refresh_quick()


func _add_recent(e: Dictionary) -> void:
	if recent.has(e.id):
		if recent[0] == e.id:
			return
		recent.erase(e.id)
	recent.push_front(e.id)
	recent = recent.slice(0, 8)
	_refresh_quick()


func _refresh_quick() -> void:
	for box_ids in [[_favs, favorites], [_recent_box, recent]]:
		var box: HFlowContainer = box_ids[0]
		for c in box.get_children():
			c.queue_free()
		for id in box_ids[1]:
			var e := EditorCatalog.by_id(id)
			if e.is_empty():
				continue
			var b := Button.new()
			b.custom_minimum_size = Vector2(40, 40)
			b.tooltip_text = str(e.label)
			b.expand_icon = true
			var ent := e
			b.pressed.connect(func() -> void: select_brush(ent))
			var wb: WeakRef = weakref(b)
			renderer.request(e, func(tex: Texture2D) -> void:
				var bb: Button = wb.get_ref()
				if bb:
					bb.icon = tex)
			box.add_child(b)


# ------------------------------------------------------------------ inspector

func _refresh_inspector() -> void:
	if _inspector == null:
		return
	for c in _inspector.get_children():
		c.queue_free()
	match selection.get("type", ""):
		"cell":
			_inspect_cell(selection.cell)
		"box":
			pieces.inspect(_inspector)
		"prop":
			_inspect_prop(int(selection.index))
		"mark":
			marks.inspect(int(selection.index), _inspector)
		"zone":
			zones.inspect(selection, _inspector)
		_:
			var t := UiKit.label("Select tool (Q): click a cell or prop to edit its options, drag a rectangle to copy it, move it or save it as a room. Alt+click picks up its brush.", 13, UiKit.DIM)
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t.custom_minimum_size.x = 290
			_inspector.add_child(t)


func _inspect_cell(c: Vector3i) -> void:
	var ch := data.ch(c.x, c.y, c.z)
	var o := data.opts(c.x, c.y, c.z).duplicate()
	var e := EditorCatalog.for_cell(ch, o)
	_inspector.add_child(UiKit.label("%s   '%s'" % [e.get("label", "Cell"), ch], 17, Color(e.get("color", "#ffffff")).lightened(0.2)))
	_inspector.add_child(UiKit.label("storey %d · cell %d, %d" % [c.z + 1, c.x, c.y] + ("  ·  floor " + data.storey_title(c.z) if ch == "E" else ""), 13, UiKit.DIM))
	var rr := UiKit.hbox(6)
	var deg := float(data.rot(c.x, c.y, c.z) * 90)
	if e.get("facing", false) == true:
		var dial := FacingDial.new()
		dial.color = Color(e.get("color", "#66ff99")).lightened(0.2)
		dial.degrees = deg
		rr.add_child(dial)
	var turn_box := UiKit.vbox(4)
	turn_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	turn_box.add_child(UiKit.label("Faces %s  (%d°)" % [PreviewRenderer.facing_name(deg), roundi(deg)], 14))
	var btns := UiKit.hbox(4)
	for t in [["< Turn left", -1], ["Turn right >", 1]]:
		var step: int = t[1]
		btns.add_child(UiKit.button(t[0], func() -> void:
			snapshot()
			data.set_rot(c.x, c.y, c.z, posmod(data.rot(c.x, c.y, c.z) + step, 4))
			mark_dirty(true)
			_refresh_inspector()))
	turn_box.add_child(btns)
	rr.add_child(turn_box)
	if LevelPiece.has_way(ch):
		_inspector.add_child(rr)
	else:
		rr.queue_free()
	wires.inspect(c, _inspector)
	if wires.turns(c) or wires.is_workable(c) or wires._goes(c):
		_inspector.add_child(HSeparator.new())
	var fields := _fields_for(ch, o)
	for f: Array in fields:
		_inspector.add_child(_opt_field(c, o, f))
	# any extra keys not covered by the known fields
	var known := fields.map(func(f: Array) -> String: return f[0]) + ["stops", "to"] + (["wire"] if wires.turns(c) else []) + (["on", "any"] if wires.is_workable(c) else [])
	for k in o:
		if not known.has(k):
			_inspector.add_child(_opt_field(c, o, [k, "text"]))
	var add := UiKit.hbox(4)
	var kl := LineEdit.new()
	kl.placeholder_text = "key"
	kl.custom_minimum_size.x = 90
	var vl := LineEdit.new()
	vl.placeholder_text = "value"
	vl.custom_minimum_size.x = 120
	add.add_child(kl)
	add.add_child(vl)
	add.add_child(UiKit.button("Add", func() -> void:
		if kl.text == "":
			return
		snapshot()
		var oo := data.opts(c.x, c.y, c.z).duplicate()
		oo[kl.text] = _parse_value(vl.text)
		data.set_opts(c.x, c.y, c.z, oo)
		mark_dirty(false)
		_refresh_inspector()))
	_inspector.add_child(add)


## Known option fields per cell kind: [key, type, choices...].
func _fields_for(ch: String, o := {}) -> Array:
	var lc: Dictionary = Registry.level_char(ch)
	if lc.get("kind", "") == "enemy":
		return [["role", "choice", [""] + Registry.enemies.keys()], ["tag", "text"], ["patrol", "bool"], ["hp_mult", "number"]] + ([["travel", "choice", ["back", "round"]], ["wait", "number", 2], ["pace", "number", 0.4]] if not (o.get("stops", []) as Array).is_empty() else [["still", "bool"]])
	if lc.get("kind", "") == "pickup":
		return [["respawn", "number"]]
	match ch:
		"D": return [["door", "choice", ["swing", "slide", "gate"]]]
		Switch.CHAR:
			var sw := str(o.get("switch", "lever"))
			var f := [["switch", "choice", Switch.KINDS.keys()], ["time", "number", "stays" if sw != "plate" else "0"], ["once", "bool"], ["height", "number", 2.1 if sw == "target" else 1.25]]
			return f.slice(0, 3) if sw == "plate" else (f if sw == "target" else f + [["lock", "choice", ["", "red", "blue", "gold"]], ["prompt", "text"]])
		Zipline.CHAR: return [["both", "bool"], ["speed", "number", 13], ["height", "number", 2.9]]
		MovingPlatform.CHAR:
			var kind := str(o.get("platform", "moving"))
			var more: Array = {"moving": [["travel", "choice", MovingPlatform.TRAVEL], ["speed", "number", 2.6], ["wait", "number", 1], ["delay", "number", 0]], "crumbling": [["time", "number", 0.8], ["back", "number", 3]],
				"blinking": [["time", "number", 2], ["gone", "number", 2], ["delay", "number", 0]]}.get(kind, [])
			return [["platform", "choice", MovingPlatform.KINDS.keys()]] + more + [["height", "number", 0], ["w", "number", 1], ["d", "number", 1]]
		"N", "H": return [["npc", "choice", [""] + Registry.npcs.keys()], ["dialogue", "choice", [""] + Registry.dialogues.keys()], ["name", "text"], ["pose", "choice", ["", "sit"]], ["companion", "choice", [""] + Registry.companions.keys()]]
		";": return [["trigger", "text"], ["cutscene", "choice", [""] + _cutscene_ids()], ["once", "bool", true], ["checkpoint", "bool"], ["hint", "text"], ["hint_do", "text"], ["w", "number"], ["d", "number"], ["dx", "number"], ["dz", "number"], ["music", "choice", [""] + EditorZones.tracks()]]
		"Z": return [["zone", "text"], ["w", "number"], ["d", "number"], ["dx", "number"], ["dz", "number"]]
		"X": return [["dx", "number"], ["dz", "number"]]
		"?": return [["prompt", "text"], ["action", "text"], ["dialogue", "choice", [""] + Registry.dialogues.keys()], ["spot", "text"]]
		"%": return [["tag", "text"], ["unlocks", "choice", ["", "red", "blue", "gold"]], ["dialogue", "choice", [""] + Registry.dialogues.keys()]]
		"K": return [["tag", "text"], ["hp", "number"]]
		"J": return [["power", "number"]]
		"E": return [["doors", "choice", ["", "n", "e", "s", "w", "ns", "ew", "ne", "nw", "se", "sw"]], ["stop", "bool", true], ["lock", "choice", ["", "red", "blue", "gold"]], ["speed", "number"], ["elevator", "choice", ["", "platform"]]]
		"'", "/": return [["flow", "number"], ["hurts", "number"]]
		":": return [["hazard", "choice", Hazards.KINDS.keys()], ["radius", "number"]]
		"l": return [["color", "text"], ["energy", "number"], ["range", "number"], ["shadow", "bool", true], ["beat", "bool"]]
		"S": return [["runner", "choice", [""] + Registry.character_order]]
		"h", "+", "a", "s", "*", "c": return [["amount", "number"], ["respawn", "number"]]
		"L": return [["item", "text"], ["give", "choice", [""] + Registry.items.keys()]]
	return []


func _opt_field(c: Vector3i, o: Dictionary, f: Array) -> Control:
	var key: String = f[0]
	var type: String = f[1]
	var row := UiKit.hbox(6)
	var l := UiKit.label(key, 14)
	l.custom_minimum_size.x = 80
	row.add_child(l)
	var setv := func(v: Variant) -> void:
		snapshot()
		var oo := data.opts(c.x, c.y, c.z).duplicate()
		if v is String and v == "":
			oo.erase(key)
		else:
			oo[key] = v
		data.set_opts(c.x, c.y, c.z, oo)
		mark_dirty(key in ["door", "platform", "height"])
		if key in ["switch", "platform"]:
			_refresh_inspector.call_deferred()
	match type:
		"choice":
			var opt := OptionButton.new()
			var items: Array = f[2]
			for i in items.size():
				opt.add_item(str(items[i]) if str(items[i]) != "" else "(default)")
				if str(items[i]) == str(o.get(key, "")):
					opt.selected = i
			opt.item_selected.connect(func(i: int) -> void: setv.call(str(items[i])))
			opt.custom_minimum_size.x = 190
			row.add_child(opt)
		"bool":
			var cb := CheckBox.new()
			var by_itself: bool = f[2] if f.size() > 2 else false       # what the game takes it for without the option
			cb.button_pressed = bool(o.get(key, by_itself))
			cb.toggled.connect(func(on: Variant) -> void: setv.call(on if on != by_itself else ""))
			row.add_child(cb)
		"number":
			var le := LineEdit.new()
			le.text = str(o.get(key, ""))
			le.placeholder_text = str(f[2]) if f.size() > 2 else ""       # what it is without the option
			le.custom_minimum_size.x = 120
			var typed := func(t: String) -> void:
				if t == "":
					setv.call("")
				else:
					setv.call(float(t))
			le.text_submitted.connect(typed)
			le.focus_exited.connect(func() -> void:
				if le.text != str(o.get(key, "")):
					typed.call(le.text))
			row.add_child(le)
		_:
			var le2 := LineEdit.new()
			le2.text = str(o.get(key, ""))
			le2.custom_minimum_size.x = 190
			le2.text_submitted.connect(func(t: String) -> void: setv.call(_parse_value(t)))
			le2.focus_exited.connect(func() -> void:
				if le2.text != str(o.get(key, "")):
					setv.call(_parse_value(le2.text)))
			row.add_child(le2)
	return row


func _parse_value(t: String) -> Variant:
	if t.is_valid_float():
		return float(t)
	if t == "true" or t == "false":
		return t == "true"
	return t


func _inspect_prop(i: int) -> void:
	var arr: Array = data.meta.get("props", [])
	if i < 0 or i >= arr.size():
		return
	var p: Dictionary = arr[i]
	var is_light := p.has("light")
	var is_hook := p.has("grapple")
	var is_watch := p.has("camera") or p.has("alarm")
	var is_stand := Stands.is_one(p)
	var title := Stands.title(p) if is_stand else "Light" if is_light else wires.title(i) if is_watch else str(GrapplePoint.KINDS.get(str(p.grapple), {}).get("name", "Grapple point")) if is_hook else str(Registry.prop(p.get("prop", "")).get("name", p.get("prop", "")))
	_inspector.add_child(UiKit.label(title, 17, UiKit.TEXT))
	var pos: Array = p.get("pos", [0, 0, 0])
	var g := GridContainer.new()
	g.columns = 2
	_inspector.add_child(g)
	var set_num := func(key: String, idx: int, v: float) -> void:
		snapshot()
		if idx >= 0:
			(p.pos as Array)[idx] = v
		else:
			p[key] = v
		mark_dirty(false)
	for a in [["x", 0], ["y (height)", 1], ["z", 2]]:
		var idx: int = a[1]
		g.add_child(UiKit.label(a[0], 14))
		var sp := SpinBox.new()
		sp.min_value = -100
		sp.max_value = 1000
		sp.step = 0.05
		sp.value = float(pos[idx])
		sp.value_changed.connect(func(v: float) -> void: set_num.call("", idx, v))
		g.add_child(sp)
	if not is_hook:
		g.add_child(UiKit.label("yaw", 14))
		var ys := SpinBox.new()
		ys.min_value = 0
		ys.max_value = 360
		ys.step = 15
		ys.value = float(p.get("yaw", 0.0))
		ys.value_changed.connect(func(v: float) -> void:
			set_num.call("yaw", -1, v)
			_refresh_inspector()
			_update_selection_box())
		g.add_child(ys)
	if is_hook:
		_inspect_hook(p, g, set_num)
	elif is_watch:
		_inspect_watch(p, g, set_num)
	elif is_stand:
		_inspect_stand(p, g, set_num)
	elif not is_light:
		var fr := UiKit.hbox(8)
		var dial := FacingDial.new()
		var deg := fposmod(-float(p.get("yaw", 0.0)), 360.0)
		dial.degrees = deg
		dial.color = Color(Registry.prop(p.get("prop", "")).get("color", "#66ff99")).lightened(0.2)
		fr.add_child(dial)
		var fl := UiKit.label("Faces %s  (%d°)\nZ / X turn 15°, Shift 90°" % [PreviewRenderer.facing_name(deg), roundi(deg)], 14)
		fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fr.add_child(fl)
		_inspector.add_child(fr)
	if is_light:
		for k in ["energy", "range"]:
			var kk: String = k
			g.add_child(UiKit.label(k, 14))
			var sp2 := SpinBox.new()
			sp2.max_value = 40
			sp2.step = 0.1
			sp2.value = float(p.get(k, 2.0 if k == "energy" else 9.0))
			sp2.value_changed.connect(func(v: float) -> void: set_num.call(kk, -1, v))
			g.add_child(sp2)
		var cp := ColorPickerButton.new()
		var lc: Array = p.light
		cp.color = Color(float(lc[0]), float(lc[1]), float(lc[2]))
		cp.custom_minimum_size = Vector2(120, 28)
		cp.color_changed.connect(func(c: Color) -> void:
			p.light = [snappedf(c.r, 0.01), snappedf(c.g, 0.01), snappedf(c.b, 0.01)]
			mark_dirty(false))
		g.add_child(UiKit.label("color", 14))
		g.add_child(cp)
	elif not is_hook and not is_watch and not is_stand:
		if Registry.prop(str(p.get("prop", ""))).has("fire"):
			g.add_child(UiKit.label("lit", 14))
			var fire_on := CheckBox.new()
			fire_on.button_pressed = p.get("lit", Registry.prop(str(p.prop)).fire.get("lit", true)) == true
			fire_on.toggled.connect(func(yes: bool) -> void:
				snapshot()
				p["lit"] = yes
				mark_dirty(false))
			g.add_child(fire_on)
		for k in ["collide", "destructible"]:
			var kk: String = k
			var cb := CheckBox.new()
			cb.text = k
			cb.button_pressed = bool(p.get(k, true))
			cb.toggled.connect(func(on: bool) -> void:
				snapshot()
				p[kk] = on
				mark_dirty(false))
			_inspector.add_child(cb)
	var row := UiKit.hbox(4)
	_inspector.add_child(row)
	row.add_child(UiKit.button("Move (G)", grab_selection))
	row.add_child(UiKit.button("Duplicate", func() -> void:
		snapshot()
		var cp2 := p.duplicate(true)
		(cp2.pos as Array)[0] = float((cp2.pos as Array)[0]) + 1.0
		arr.append(cp2)
		selection = {"type": "prop", "index": arr.size() - 1}
		mark_dirty(false)
		_refresh_inspector()))
	row.add_child(UiKit.button("Delete", _delete_selection))
	wires.inspect(i, _inspector)


## A grapple point: what kind, how far it reaches, and what comes of using it here.
func _inspect_hook(p: Dictionary, g: GridContainer, set_num: Callable) -> void:
	g.add_child(UiKit.label("reach", 14))
	var far := SpinBox.new()
	far.max_value = 60
	far.step = 0.5
	far.suffix = "m"
	far.value = float(p.get("range", Grapple.REACH))
	far.value_changed.connect(func(v: float) -> void: set_num.call("range", -1, v))
	g.add_child(far)
	g.add_child(UiKit.label("kind", 14))
	var kind := OptionButton.new()
	for k: String in GrapplePoint.KINDS:
		kind.add_item(str(GrapplePoint.KINDS[k].name))
	kind.selected = GrapplePoint.KINDS.keys().find(str(p.get("grapple", "pull")))
	kind.item_selected.connect(func(i: int) -> void:
		snapshot()
		p["grapple"] = GrapplePoint.KINDS.keys()[i]
		mark_dirty(false)
		_refresh_inspector())
	g.add_child(kind)
	var bad := GrapplePoint.problem(data, p)
	var says := bad
	if bad == "":
		var on := GrapplePoint.ledge(data, GrapplePoint.at(p))
		if str(p.get("grapple", "pull")) == "swing":
			says = "You swing on it until you let go."
		elif on.x >= 0:
			says = "It puts you down beside it, in the cell %d, %d of storey %d." % [on.x, on.y, on.z + 1]
		else:
			says = "There's no floor beside it, so you fly on past it. For a ledge, hang it at most %.1f m above the floor, and no more than %d m from it." % [GrapplePoint.LEDGE_UP, int(GrapplePoint.LEDGE_OUT)]
	var l := UiKit.label(says, 14, UiKit.WARN if bad != "" else UiKit.DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 260
	_inspector.add_child(l)


## A camera or an alarm: how it watches, and what's wrong with where it is.
func _inspect_watch(p: Dictionary, g: GridContainer, set_num: Callable) -> void:
	var bad := AlarmPanel.problem(data, p) if p.has("alarm") else WatchCamera.problem(data, p)
	var says := bad
	if p.has("camera"):
		for k: Array in [["sweep", "turns", "°", 90.0], ["period", "there and back", "s", 60.0], ["range", "sees as far as", "m", 40.0], ["fov", "how wide", "°", 110.0], ["tilt", "looks down", "°", 85.0], ["time", "sure after", "s", 10.0]]:
			if p.camera == "still" and k[0] in ["sweep", "period"]:
				continue
			var key: String = k[0]
			g.add_child(UiKit.label(k[1], 14))
			var sp := SpinBox.new()
			sp.max_value = k[3]
			sp.step = 0.1 if k[2] == "s" else 1.0
			sp.suffix = k[2]
			sp.value = WatchCamera.val(p, key)
			sp.value_changed.connect(func(v: float) -> void: set_num.call(key, -1, v))
			g.add_child(sp)
		if bad == "":
			says = "It sees %d cells in all." % WatchCamera.seen_cells(data, p).size()
	elif bad == "":
		says = "It rings for %d s after they've lost you (\"alarm\" in the level's \"stealth\")." % int(Stealth.rules_of(data).alarm)
	if not Stealth.sneaking(data):
		says += " Tip: \"stealth\": true in the level's settings makes it one for sneaking."
	var l := UiKit.label(says.strip_edges(), 14, UiKit.WARN if bad != "" else UiKit.DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 260
	_inspector.add_child(l)


## A flag or a buying point: whose, or what it sells and for how much, and what's wrong with it.
func _inspect_stand(p: Dictionary, g: GridContainer, set_num: Callable) -> void:
	var pick := func(text: String, key: String, ids: Array, names: Array) -> void:
		g.add_child(UiKit.label(text, 14))
		var b := OptionButton.new()
		for n: String in names:
			b.add_item(n)
		b.selected = ids.find(str(p.get(key, "")))
		b.item_selected.connect(func(i: int) -> void:
			snapshot()
			p[key] = ids[i]
			mark_dirty(false)
			_refresh_inspector())
		g.add_child(b)
	var number := func(text: String, key: String, now: float, most: float, unit := "", step := 1.0) -> void:
		g.add_child(UiKit.label(text, 14))
		var sp := SpinBox.new()
		sp.max_value = most
		sp.step = step
		sp.suffix = unit
		sp.value = now
		sp.value_changed.connect(func(v: float) -> void: set_num.call(key, -1, v))
		g.add_child(sp)
	var says := ""
	if p.has("flag"):
		pick.call("team", "flag", FlagStand.TEAMS, ["Red", "Blue"])
	elif p.has("boards"):
		number.call("planks", "boards", float(p.boards), Boards.MOST)
	elif p.has("arc"):
		number.call("width", "width", float(p.get("width", 2.6)), 8.0, "m", 0.1)
	else:
		if p.sell == "weapon":
			var guns: Array = Registry.weapon_order.filter(func(id: String) -> bool: return Registry.weapons.has(id))
			pick.call("gun", "id", guns, guns.map(func(id: String) -> String: return str(Registry.weapon(id).get("name", id))))
		elif p.sell == "perk":
			pick.call("perk", "id", Registry.perks.keys(), Registry.perks.keys().map(func(id: String) -> String: return str(Registry.perk(id).get("name", id))))
		g.add_child(UiKit.label("price", 14))
		var cost := SpinBox.new()
		cost.max_value = 100000
		cost.step = 50
		cost.value = BuySpot.price_of(p)
		cost.value_changed.connect(func(v: float) -> void: set_num.call("price", -1, v))
		g.add_child(cost)
		if p.sell == "trap":
			number.call("runs for", "for", float(p.get("for", 20.0)), 300.0, "s")
			number.call("then rests", "rest", float(p.get("rest", 35.0)), 600.0, "s")
		var wires_here: Array = [""] + Wires.of(data).keys()
		pick.call("needs power from", "needs", wires_here, wires_here.map(func(w: String) -> String: return w if w != "" else "-"))
		g.add_child(UiKit.label("says", 14))
		var called := LineEdit.new()
		called.text = str(p.get("name", ""))
		called.placeholder_text = BuySpot.name_of(p)
		called.custom_minimum_size.x = 170
		called.text_submitted.connect(func(t: String) -> void:
			snapshot()
			if t.strip_edges() == "":
				p.erase("name")
			else:
				p["name"] = t.strip_edges()
			mark_dirty(false))
		g.add_child(called)
	says = Stands.problem(data, p)
	if says != "":
		var l := UiKit.label(says, 14, UiKit.WARN)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 260
		_inspector.add_child(l)


# ------------------------------------------------------------------ help, prefs

func _toggle_help() -> void:
	if _help:
		_help.queue_free()
		_help = null
		return
	_help = UiKit.panel(Vector2(560, 0))
	_help.set_anchors_preset(Control.PRESET_CENTER)
	_help.position = Vector2(-280, -300)
	ui.add_child(_help)
	var l := UiKit.label("""CONTROLS
LMB  paint / place          Shift+LMB drag  fill a rectangle
RMB  erase (or delete the prop under the cursor)
Alt+LMB  pick the brush under the cursor (eyedropper)
MMB drag / Alt+RMB  orbit     Shift+MMB  pan     wheel  zoom
WASD / arrows  pan            Tab  top-down
Z / X  turn the brush or selection (Shift = 90 for props); an elevator: the side of its doors
[ / ]  prop / light height    G  grid snap (or move the selected prop)
B paint  R rect  E erase  I pick  Q select    Del  delete selection
Q and drag  select a rectangle (Shift+PgUp / PgDn: more or fewer storeys; Ctrl+A: everything)
Ctrl+C / Ctrl+X / Ctrl+V  copy, cut, paste     Ctrl+D  duplicate     G  move it
Placing a piece: click drops it (Shift+click: and another), Z / X turn, M mirror,
     Space holds it still (then arrows or dragging move it, Enter drops it), Esc cancels
PgUp / PgDn  storey           C  hide roofs    U  show upper storeys    L  labels
Ctrl+Z / Ctrl+Y  undo / redo  Ctrl+S  save     Ctrl+O  open    Ctrl+F  search
F5  playtest in the real rules (F5 there comes back)
F   walk the level with enemies frozen
N  connect the selected switch: click what it works (or select a door, a platform, a light: click its switch)
T  draw the route of the selected moving platform: click where it goes, PgUp / PgDn for another storey
Cutscenes: place camera and actor marks from the palette, then Cutscenes (left panel)
Right-click a palette entry to pin it to Favourites.  F1 closes this.""", 15, UiKit.TEXT)
	_help.add_child(l)


func _load_prefs() -> void:
	var cf := ConfigFile.new()
	if cf.load(PREFS) == OK:
		favorites = cf.get_value("editor", "favorites", [])
		recent = cf.get_value("editor", "recent", [])


func _save_prefs() -> void:
	var cf := ConfigFile.new()
	cf.set_value("editor", "favorites", favorites)
	cf.set_value("editor", "recent", recent)
	cf.save(PREFS)


func _exit_tree() -> void:
	Lang.pause(false)
	_save_prefs()


## Arena / hub / mission playtests call this to come back with the level they were given.
static func back_from_playtest(p: Dictionary) -> void:
	Game.goto(Registry.path("editor_scene", "res://game/scenes/level_editor.tscn"),
		{"level": p.get("level", ""), "level_data": p.get("level_data"), "returning": true})


## An elevator shaft runs through every storey at that cell (adding a storey if there's one).
func _place_shaft(d: LevelData, c: Vector3i) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	if d.floors() < 2:
		d.storey_on_top()
	for f in d.floors():
		if d.ch(c.x, c.y, f) != "E":
			d.set_ch(c.x, c.y, f, "E")
			d.set_opts(c.x, c.y, f, {"doors": lift_doors} if lift_doors != "" else {})
			d.set_rot(c.x, c.y, f, 0)
		out.append(Vector3i(c.x, c.y, f))
	return out


# ================================================================== cutscenes

## Scenes this level can play: its own, then the game's ones set in this level or in none.
func _cutscene_ids() -> Array:
	var out: Array = (data.meta.get("cutscenes", {}) as Dictionary).keys()
	for id in Registry.cutscenes:
		var where: String = Registry.cutscenes[id].get("level", "")
		if (where == "" or where == data.path) and not out.has(id):
			out.append(id)
	return out


## Plays a scene in this level as it stands (unsaved edits included), then comes back here.
func preview_cutscene(id: String) -> void:
	Game.goto(Registry.path("cutscene_scene", "res://game/scenes/cutscene.tscn"), {"cutscene": id, "level": data.path,
		"level_data": data.duplicate_data(), "from_editor": true, "replay": true, "runner": Game.runner})


func set_panels_visible(on: bool) -> void:
	for p in _panels:
		p.visible = on
