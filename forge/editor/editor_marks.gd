class_name EditorMarks
extends Node3D
## Cutscene marks in the level editor: named spots a cutscene's steps refer to, saved in the level
## sidecar ("marks": [{name, kind: "camera" | "actor", pos, yaw, pitch, fov}]). Draws them, picks
## them, edits them in the inspector, and lets you look through a camera mark and fly it around.

const EYE := 1.7                  # a new camera mark's height above the floor
const COLORS := {"camera": Color("#4fd0ff"), "actor": Color("#ffb84f")}

var ed: LevelEditor
var looking := -1                 # the camera mark being looked through
var _bars: Control
var _hint: Label
var _drag := false
var _before := {}
var _roofs := true
var _upper := false


func list() -> Array:
	return ed.data.meta.get("marks", [])


func rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var arr := list()
	for i in arr.size():
		var m: Dictionary = arr[i]
		var n := build_model(str(m.get("kind", "actor")), float(m.get("fov", Cutscene.DEFAULT_FOV)))
		var p: Array = m.get("pos", [0, 0, 0])
		n.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		n.rotation = Vector3(deg_to_rad(float(m.get("pitch", 0.0))), deg_to_rad(float(m.get("yaw", 0.0))), 0)
		var l := Label3D.new()
		l.text = str(m.get("name", ""))
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.pixel_size = 0.006
		l.font_size = 34
		l.outline_size = 9
		l.no_depth_test = true
		l.modulate = (COLORS.get(m.get("kind", "actor"), Color.WHITE) as Color).lightened(0.35)
		l.position = Vector3(0, 0.55 if m.get("kind", "") == "camera" else 2.15, 0)
		n.add_child(l)
		n.visible = i != looking and (ed.show_upper or n.position.y <= (ed.storey + 1) * LevelEditor.H + 0.5)
		add_child(n)


## Which mark the mouse ray hits, or -1. They're small, so near misses count.
func pick(o: Vector3, d: Vector3) -> int:
	var best := -1
	var bt := INF
	for i in get_child_count():
		var n := get_child(i) as Node3D
		if not n.visible:
			continue
		var actor: bool = str(list()[i].get("kind", "actor")) == "actor"
		var at := n.position + (Vector3.UP * 0.9 if actor else Vector3.ZERO)
		var t := (at - o).dot(d)
		var near := (o + d * t).distance_to(at)
		if t > 0.0 and near < (0.75 if actor else 0.5) and t < bt:
			bt = t
			best = i
	return best


## Adds a mark at a floor point and returns its index.
func add(kind: String, floor_pos: Vector3, yaw: float) -> int:
	if not ed.data.meta.has("marks"):
		ed.data.meta["marks"] = []
	var y := floor_pos.y + (EYE if kind == "camera" else 0.0)
	var m := {"name": _free_name("cam" if kind == "camera" else "actor"), "kind": kind,
		"pos": [snappedf(floor_pos.x, 0.01), snappedf(y, 0.01), snappedf(floor_pos.z, 0.01)], "yaw": yaw}
	if kind == "camera":
		m["pitch"] = 0.0
		m["fov"] = Cutscene.DEFAULT_FOV
	ed.data.meta.marks.append(m)
	return ed.data.meta.marks.size() - 1


func _free_name(stem: String) -> String:
	var used := list().map(func(m: Dictionary) -> String: return str(m.get("name", "")))
	var i := 1
	while used.has("%s_%d" % [stem, i]):
		i += 1
	return "%s_%d" % [stem, i]


static func build_model(kind: String, fov := Cutscene.DEFAULT_FOV) -> Node3D:
	var root := Node3D.new()
	var col: Color = COLORS.get(kind, Color.WHITE)
	if kind == "camera":
		_box(root, Vector3(0.22, 0.22, 0.36), Vector3(0, 0, 0.12), col)
		_box(root, Vector3(0.14, 0.14, 0.14), Vector3(0, 0, -0.12), col.darkened(0.45))
		_box(root, Vector3(0.06, 0.14, 0.14), Vector3(0, 0.17, 0.05), col.darkened(0.2))
		_box(root, Vector3(0.06, 0.14, 0.14), Vector3(0, 0.17, 0.22), col.darkened(0.2))
		# what it sees: a 16:9 pyramid
		var im := ImmediateMesh.new()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(col, 0.9)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
		var far := 1.6
		var h := tan(deg_to_rad(fov * 0.5)) * far
		var w := h * 16.0 / 9.0
		var cs := [Vector3(-w, h, -far), Vector3(w, h, -far), Vector3(w, -h, -far), Vector3(-w, -h, -far)]
		for i in 4:
			im.surface_add_vertex(Vector3.ZERO)
			im.surface_add_vertex(cs[i])
			im.surface_add_vertex(cs[i])
			im.surface_add_vertex(cs[(i + 1) % 4])
		im.surface_end()
		var mi := MeshInstance3D.new()
		mi.mesh = im
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	else:
		var disc := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.42
		cm.bottom_radius = 0.42
		cm.height = 0.04
		disc.mesh = cm
		disc.position.y = 0.03
		disc.material_override = _mat(col)
		root.add_child(disc)
		# a paper figure: body, head and a nose to show which way it faces
		_box(root, Vector3(0.44, 0.9, 0.16), Vector3(0, 0.75, 0), Color(col, 0.55))
		_box(root, Vector3(0.36, 0.36, 0.3), Vector3(0, 1.42, 0), Color(col, 0.75))
		_box(root, Vector3(0.09, 0.09, 0.16), Vector3(0, 1.42, -0.22), col.lightened(0.4))
		root.add_child(PreviewRenderer.facing_arrow(col))
	return root


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.35
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func _box(root: Node3D, size: Vector3, at: Vector3, c: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = at
	mi.material_override = _mat(c)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


# ================================================================== looking through a camera

func look(i: int) -> void:
	if i < 0 or i >= list().size() or str(list()[i].get("kind", "")) != "camera":
		return
	ed.snapshot()
	_before = (list()[i] as Dictionary).duplicate(true)
	looking = i
	_drag = false
	# the shot should look like the game: ceilings and upper storeys back on
	_roofs = ed.hide_roofs
	_upper = ed.show_upper
	ed.hide_roofs = false
	ed.show_upper = true
	ed.mark_dirty(true)
	ed.set_panels_visible(false)
	if _bars == null:
		_bars = Control.new()
		_bars.set_anchors_preset(Control.PRESET_FULL_RECT)
		_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ed.ui.add_child(_bars)
		for top in [true, false]:
			var r := ColorRect.new()
			r.color = Color.BLACK
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r.anchor_right = 1.0
			r.anchor_top = 0.0 if top else 1.0 - CutsceneOverlay.BAR
			r.anchor_bottom = CutsceneOverlay.BAR if top else 1.0
			_bars.add_child(r)
		_hint = UiKit.label("", 17, UiKit.TEXT)
		_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		_hint.offset_top = -66
		_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_bars.add_child(_hint)
	_bars.visible = true


func stop_look(keep: bool) -> void:
	if looking < 0:
		return
	if not keep:
		list()[looking] = _before
		ed.drop_snapshot()
	var i := looking
	looking = -1
	_bars.visible = false
	ed.hide_roofs = _roofs
	ed.show_upper = _upper
	ed.set_panels_visible(true)
	ed.mark_dirty(true)
	ed.selection = {"type": "mark", "index": i}
	ed._refresh_inspector()


## Flies the mark with the keys and points the editor camera through it. False when not looking.
func drive(cam: Camera3D, delta: float) -> bool:
	if looking < 0:
		return false
	var m: Dictionary = list()[looking]
	var p: Array = m.pos
	var pos := Vector3(float(p[0]), float(p[1]), float(p[2]))
	var b := Basis.from_euler(Vector3(deg_to_rad(float(m.get("pitch", 0.0))), deg_to_rad(float(m.get("yaw", 0.0))), 0))
	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var lift := float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
	var speed := 9.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 3.5
	if mv.length() > 0.1 or lift != 0.0:
		pos += (b.x * mv.x + b.z * mv.y + Vector3.UP * lift) * speed * delta
		m.pos = [snappedf(pos.x, 0.001), snappedf(pos.y, 0.001), snappedf(pos.z, 0.001)]
	cam.global_transform = Transform3D(b, pos)
	cam.fov = float(m.get("fov", Cutscene.DEFAULT_FOV))
	_hint.text = "%s    WASD move   Q / E down, up   drag turn   wheel zoom (fov %d)        Enter keep   Esc cancel" % [m.get("name", ""), roundi(cam.fov)]
	return true


## Input while looking through a mark (the rest of the editor gets none of it).
func handle(e: InputEvent) -> void:
	var m: Dictionary = list()[looking]
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				_drag = mb.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					m["fov"] = clampf(float(m.get("fov", 42.0)) - 2.0, 10.0, 100.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					m["fov"] = clampf(float(m.get("fov", 42.0)) + 2.0, 10.0, 100.0)
	elif e is InputEventMouseMotion and _drag:
		var k := float(m.get("fov", 42.0)) * 0.0022
		m["yaw"] = snappedf(fposmod(float(m.get("yaw", 0.0)) - (e as InputEventMouseMotion).relative.x * k, 360.0), 0.01)
		m["pitch"] = snappedf(clampf(float(m.get("pitch", 0.0)) - (e as InputEventMouseMotion).relative.y * k, -89.0, 89.0), 0.01)
	elif e is InputEventKey and e.pressed and not e.echo:
		match (e as InputEventKey).physical_keycode:
			KEY_ENTER, KEY_KP_ENTER:
				stop_look(true)
			KEY_ESCAPE:
				stop_look(false)


# ================================================================== inspector

func inspect(i: int, box: VBoxContainer) -> void:
	if i < 0 or i >= list().size():
		return
	var m: Dictionary = list()[i]
	var is_cam: bool = m.get("kind", "") == "camera"
	box.add_child(UiKit.label("Camera mark" if is_cam else "Actor mark", 17, COLORS.camera if is_cam else COLORS.actor))
	var g := GridContainer.new()
	g.columns = 2
	box.add_child(g)
	g.add_child(UiKit.label("name", 14))
	var nm := LineEdit.new()
	nm.text = str(m.get("name", ""))
	nm.custom_minimum_size.x = 170
	var set_name := func(t: String) -> void:
		var s := t.strip_edges().replace(" ", "_")
		if s == "" or s == str(m.get("name", "")):
			return
		if list().any(func(o: Dictionary) -> bool: return o != m and str(o.get("name", "")) == s):
			ed.message("There's already a mark called %s" % s)
			nm.text = str(m.get("name", ""))
			return
		ed.snapshot()
		m["name"] = s
		nm.text = s
		ed.mark_dirty(false)
	nm.text_submitted.connect(set_name)
	nm.focus_exited.connect(func() -> void: set_name.call(nm.text))
	g.add_child(nm)
	var num := func(label: String, v: float, lo: float, hi: float, step: float, cb: Callable) -> void:
		g.add_child(UiKit.label(label, 14))
		var sp := SpinBox.new()
		sp.min_value = lo
		sp.max_value = hi
		sp.step = step
		sp.value = v
		sp.value_changed.connect(func(x: float) -> void:
			ed.snapshot()
			cb.call(x)
			ed.mark_dirty(false))
		g.add_child(sp)
	var pos: Array = m.pos
	for a in [["x", 0], ["y (height)", 1], ["z", 2]]:
		var idx: int = a[1]
		num.call(a[0], float(pos[idx]), -100.0, 1000.0, 0.05, func(x: float) -> void: (m.pos as Array)[idx] = x)
	num.call("yaw", float(m.get("yaw", 0.0)), 0.0, 360.0, 1.0, func(x: float) -> void: m["yaw"] = x)
	if is_cam:
		num.call("pitch", float(m.get("pitch", 0.0)), -89.0, 89.0, 1.0, func(x: float) -> void: m["pitch"] = x)
		num.call("fov", float(m.get("fov", Cutscene.DEFAULT_FOV)), 10.0, 100.0, 1.0, func(x: float) -> void: m["fov"] = x)
		box.add_child(UiKit.button("Look through and fly it", func() -> void: look(i)))
	var row := UiKit.hbox(4)
	box.add_child(row)
	row.add_child(UiKit.button("Move (G)", ed.grab_selection))
	row.add_child(UiKit.button("Duplicate", func() -> void:
		ed.snapshot()
		var c := m.duplicate(true)
		c["name"] = _free_name("cam" if is_cam else "actor")
		(c.pos as Array)[0] = float((c.pos as Array)[0]) + 1.0
		list().append(c)
		ed.selection = {"type": "mark", "index": list().size() - 1}
		ed.mark_dirty(false)
		ed._refresh_inspector()))
	row.add_child(UiKit.button("Delete", ed._delete_selection))
	var how := UiKit.label("Cutscene steps use the name: %s" % ("[\"cut\", \"%s\"]" % m.get("name", "") if is_cam else "[\"walk\", \"player\", \"%s\"]" % m.get("name", "")), 13, UiKit.DIM)
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how.custom_minimum_size.x = 290
	box.add_child(how)
