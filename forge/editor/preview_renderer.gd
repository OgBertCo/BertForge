class_name PreviewRenderer
extends Node
## 3D previews for the editor: builds a model node for any palette entry (terrain pieces are
## real meshed geometry from a tiny level, characters are posed voxel bodies, props and weapons
## their voxel models, logic cells coloured markers), renders palette thumbnails in a hidden
## SubViewport one by one, and drives the big turntable preview of the current brush.

const THUMB := 96

static var thumbs := {}         # entry id -> Texture2D

var _vp: SubViewport
var _cam: Camera3D
var _queue: Array = []          # [entry, callback]
var _job: Array = []
var _model: Node3D
var _frames := 0


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(THUMB, THUMB)
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_setup_stage(_vp)
	_cam = Camera3D.new()
	_cam.fov = 30.0
	_vp.add_child(_cam)
	_cam.current = true


## Lights and an environment for a preview viewport.
static func _setup_stage(vp: Node) -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.78, 0.9)
	e.ambient_light_energy = 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 1.25
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, -140, 0)
	fill.light_energy = 0.4
	vp.add_child(fill)


func request(entry: Dictionary, cb: Callable) -> void:
	if thumbs.has(entry.id):
		cb.call(thumbs[entry.id])
		return
	_queue.append([entry, cb])


func _process(_d: float) -> void:
	if _job.is_empty():
		if _queue.is_empty():
			return
		_job = _queue.pop_front()
		var entry: Dictionary = _job[0]
		if thumbs.has(entry.id):
			(_job[1] as Callable).call(thumbs[entry.id])
			_job = []
			return
		_model = build_model(entry, true)
		_vp.add_child(_model)
		frame_camera(_cam, _model, entry)
		_frames = 0
		return
	_frames += 1
	if _frames < 3:
		return
	var img := _vp.get_texture().get_image()
	var tex := ImageTexture.create_from_image(img)
	var entry2: Dictionary = _job[0]
	thumbs[entry2.id] = tex
	var cb: Callable = _job[1]
	if cb.is_valid():
		cb.call(tex)
	_model.queue_free()
	_model = null
	_job = []


## Points a camera at a model so it fills the frame, from the front-left and above.
static func frame_camera(cam: Camera3D, model: Node3D, entry := {}) -> void:
	var aabb := model_aabb(model)
	var c := aabb.get_center()
	var r := maxf(aabb.size.length() * 0.5, 0.15)
	var pitch := deg_to_rad({"terrain": -42.0, "room": -50.0}.get(entry.get("model", {}).get("type", ""), -30.0))
	var yaw := deg_to_rad(32.0)
	var dist := r / sin(deg_to_rad(cam.fov * 0.5)) * 1.05
	var dir := Vector3(sin(yaw) * cos(pitch), -sin(pitch), cos(yaw) * cos(pitch))
	cam.position = c + dir * dist
	cam.look_at(c, Vector3.UP)
	cam.near = maxf(dist - r * 2.0, 0.02)
	cam.far = dist + r * 3.0


static func model_aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for g in [n] + n.find_children("*", "VisualInstance3D", true, false):
		if not (g is VisualInstance3D) or g is Light3D:
			continue
		var vi := g as VisualInstance3D
		var a := vi.get_aabb()
		if a.size == Vector3.ZERO:
			continue
		var t := n.global_transform.affine_inverse() * vi.global_transform if n.is_inside_tree() and vi.is_inside_tree() else _rel(n, vi)
		a = t * a
		if first:
			out = a
			first = false
		else:
			out = out.merge(a)
	if first:
		out = AABB(Vector3(-0.5, 0, -0.5), Vector3(1, 1, 1))
	return out


static func _rel(root: Node3D, n: Node3D) -> Transform3D:
	var t := Transform3D()
	var cur: Node = n
	while cur and cur != root:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


# ------------------------------------------------------------------ model building

## A preview node for an entry. `thumb` builds slightly bigger markers for tiny icons.
static func build_model(entry: Dictionary, thumb := false) -> Node3D:
	var m: Dictionary = entry.get("model", {})
	var root := Node3D.new()
	match m.get("type", "marker"):
		"terrain":
			root.add_child(_terrain(m.get("char", "#"), m.get("opts", {})))
		"character":
			var vc := BodyUtil.make_body(m.get("kind", "characters"), m.get("body", ""), m.get("rig", ""))
			if vc:
				vc.rotation.y = 0.0
				root.add_child(vc)
				if str(m.get("tint", "")) != "":
					vc.call_deferred("set_tint", Color(m.tint))
				var sc := float(m.get("scale", 1.0))
				vc.scale = Vector3.ONE * sc
			else:
				root.add_child(BodyUtil.placeholder(Color(entry.get("color", "#a0a0a0"))))
		"vox":
			var vp: String = m.get("path", "")
			if FileAccess.file_exists(vp):
				var vm := VoxModel.make(vp, float(m.get("size", 0.05)))
				vm.rotation.y = deg_to_rad(float(m.get("turn", 0.0)))
				root.add_child(vm)
			else:
				root.add_child(_marker(entry, thumb))
		"live":
			var d := LevelData.blank(3, 3, 1, ",")
			var n := GridLevel.fitting(d, Vector3i(1, 1, 0), str(m.get("char", "")), m.get("opts", {}))
			if n:
				n.process_mode = Node.PROCESS_MODE_DISABLED
				root.add_child(n)
			else:
				root.add_child(_marker(entry, thumb))
		"vehicle":
			root.add_child(Vehicle.build_model(str(m.get("vehicle", ""))))
		"hook":
			root.add_child(GrapplePoint.stand_in({"grapple": m.get("hook", "pull")}))
		"watch":
			var row: Dictionary = m.get("row", {})
			root.add_child(AlarmPanel.stand_in() if row.has("alarm") else WatchCamera.stand_in(row, null, not thumb))
			if thumb:                              # it looks towards -z, away from the picture
				(root.get_child(-1) as Node3D).rotation.y += PI
		"stand":
			var row: Dictionary = m.get("row", {})
			root.add_child(FlagStand.stand_in(row) if row.has("flag") else BuySpot.stand_in(row))
			if thumb and row.has("sell"):
				(root.get_child(-1) as Node3D).rotation.y += PI
		"mark":
			root.add_child(EditorMarks.build_model(str(m.get("mark", "actor"))))
		"room":
			var d := room_of(entry)
			root.add_child(room(d, thumb) if d else _marker(entry, thumb))
		_:
			root.add_child(_marker(entry, thumb))
	return root


## What stands in a Terrain cell besides the level's own surfaces, as the game builds it: a door, glass, a wall
## that breaks, a jump pad, the elevator whose column it is (up to storey `top`, its car near storey `at`). null
## if there's nothing. It's only to be looked at: it doesn't run, and it makes no difference to the level.
static func stand_in(d: LevelData, c: Vector3i, top := 99, at := 0) -> Node3D:
	var ch := d.ch(c.x, c.y, c.z)
	if ch == "E":
		return Elevator.model(d, c.x, c.y, c.z, top, at)
	if str(LevelData.CORE.get(ch, {}).get("group", "")) != "Terrain" and ch != Switch.CHAR:
		return null
	var n := GridLevel.fitting(d, c, ch, d.opts(c.x, c.y, c.z))
	if n:
		n.process_mode = Node.PROCESS_MODE_DISABLED
	return n


## What stands in a cell, as the editor shows it, in its place and turned its way: a door, the glass of a window, an
## elevator (at its lowest cell), a person, a pickup, a prop, a post for what only the game knows. null for the rest.
static func thing(d: LevelData, c: Vector3i, top := 99, at := 0) -> Node3D:
	var ch := d.ch(c.x, c.y, c.z)
	var n: Node3D
	var turn := -d.rot(c.x, c.y, c.z) * PI / 2.0
	if str(LevelData.CORE.get(ch, {}).get("group", "")) == "Terrain" or ch == Switch.CHAR:
		if ch == "E" and c.z > 0 and d.ch(c.x, c.y, c.z - 1) == "E":
			return null
		n = stand_in(d, c, top, at)
		if n == null:
			return null
		if ch == "E":
			turn = 0.0
	else:
		var e := EditorCatalog.for_cell(ch, d.opts(c.x, c.y, c.z))
		if e.is_empty():
			e = {"id": "unknown:" + ch, "glyph": ch, "color": "#ff00ff", "model": {"type": "marker"}}
		n = build_model(e)
		turn += LevelEditor._art_turn(e)
	n.position = LevelData.cell_center(c.x, c.y, c.z)
	n.rotation.y = turn
	n.set_meta("cell", c)
	return n


## A prop, light or grapple point that's placed freely, in its place.
static func free_thing(p: Dictionary, d: LevelData = null) -> Node3D:
	var n: Node3D
	if p.has("light"):
		var lc: Array = p.light
		n = LevelEditor.light_model(Color(float(lc[0]), float(lc[1]), float(lc[2])), float(p.get("energy", 2.0)), float(p.get("range", 9.0)))
	elif p.has("grapple"):
		n = GrapplePoint.stand_in(p, d)
	elif p.has("camera"):
		n = WatchCamera.stand_in(p, d)
	elif p.has("alarm"):
		n = AlarmPanel.stand_in()
	elif p.has("flag"):
		n = FlagStand.stand_in(p)
	elif p.has("sell"):
		n = BuySpot.stand_in(p)
	else:
		n = Node3D.new()
		var art := Prop.build_model(Registry.prop(p.get("prop", "")))
		art.rotation.y = PI            # match the game: art faces -z at yaw 0
		n.add_child(art)
	var pos: Array = p.get("pos", [0, 0, 0])
	n.position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
	n.rotation.y = deg_to_rad(float(p.get("yaw", 0.0)))
	return n


## Everything that stands in a piece of a level, at most `most` of it, with arrows for who looks where.
static func things(d: LevelData, most: int, arrows := false) -> Node3D:
	var root := Node3D.new()
	for f in d.floors():
		for y in d.height:
			for x in d.width:
				if "#.,~_=".contains(d.ch(x, y, f)) or root.get_child_count() >= most:
					continue
				var n := thing(d, Vector3i(x, y, f), 99, f)
				if n == null:
					continue
				root.add_child(n)
				if arrows and LevelPiece.kind_of(d.ch(x, y, f)) != "" and EditorCatalog.for_cell(d.ch(x, y, f), d.opts(x, y, f)).get("facing", false) == true:
					var arrow := facing_arrow(Color("#8fe0ff"))
					arrow.set_meta("plain", true)
					arrow.position = n.position
					arrow.rotation.y = -d.rot(x, y, f) * PI / 2.0
					root.add_child(arrow)
	for p: Dictionary in d.meta.get("props", []):
		if root.get_child_count() < most:
			root.add_child(free_thing(p, d))
	return root


## The piece of a level an entry of the kind "room" stands for: {data} for what was just copied, else {path}.
static func room_of(entry: Dictionary) -> LevelData:
	var m: Dictionary = entry.get("model", {})
	return m.data if m.get("data") is LevelData else LevelData.load_file(str(m.get("path", "")))


## A whole room without its topmost ceiling, its middle at the origin.
static func room(d: LevelData, thumb := false) -> Node3D:
	var n := Node3D.new()
	var m := LevelMesher.new(d)
	m.hide_roof_storey = d.floors() - 1
	m.build()
	m.commit(n)
	var inside := things(d, 24 if thumb else 80)
	for l in inside.find_children("*", "Light3D", true, false):
		(l as Light3D).visible = false                 # the preview has its own
	n.add_child(inside)
	for c in n.get_children():
		(c as Node3D).position -= Vector3(d.width * LevelData.CELL * 0.5, 0, d.height * LevelData.CELL * 0.5)
	return n


## A flat arrow lying on the floor, pointing along local -z (the way a placeable faces at rot 0),
## with a raised tip so it still reads from low camera angles. Turn the node to aim it.
static func facing_arrow(col: Color) -> Node3D:
	var n := Node3D.new()
	n.name = "FacingArrow"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := 0.07
	var shaft := [Vector3(-0.24, y, 1.25), Vector3(0.24, y, 1.25), Vector3(0.24, y, -0.25), Vector3(-0.24, y, -0.25)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.add_vertex(shaft[i])
	for v in [Vector3(-0.8, y, -0.25), Vector3(0.8, y, -0.25), Vector3(0.0, y, -1.42)]:
		st.add_vertex(v)
	# the tip, standing up: a thin vertical fin along the arrow's last stretch
	for v in [Vector3(0, y, -0.25), Vector3(0, 0.7, -0.55), Vector3(0, y, -1.42)]:
		st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(col.lightened(0.3), 0.92)
	m.render_priority = 1
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	return n


## An arrow out of every side an elevator opens to on this storey.
static func door_arrows(d: LevelData, c: Vector3i) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if d.ch(c.x, c.y, c.z) != "E" or d.elevator_is_platform(c.x, c.y, c.z):
		return out
	for s in d.elevator_doors(c.x, c.y, c.z):
		var a := facing_arrow(Color(LevelData.CORE["E"].color))
		a.scale = Vector3(0.6, 1.0, 0.6)
		a.position = LevelData.cell_center(c.x, c.y, c.z) + Vector3(s.x, 0, s.y) * 2.5
		a.rotation.y = atan2(-s.x, -s.y)
		out.append(a)
	return out


## Compass words for a facing in degrees clockwise from north (-z, the top of the map).
static func facing_name(deg: float) -> String:
	var names := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	return names[posmod(roundi(fposmod(deg, 360.0) / 45.0), 8)]


static func _marker(entry: Dictionary, thumb: bool) -> Node3D:
	var n := Node3D.new()
	var col := Color(entry.get("color", "#ffffff"))
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.35
	cm.bottom_radius = 0.45
	cm.height = 0.25
	cm.radial_segments = 8
	mi.mesh = cm
	mi.position.y = 0.125
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.6
	mi.material_override = mat
	n.add_child(mi)
	var post := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 1.3, 0.12)
	post.mesh = bm
	post.position.y = 0.9
	post.material_override = mat
	n.add_child(post)
	var l := Label3D.new()
	l.text = str(entry.get("glyph", "?"))
	l.font_size = 96 if thumb else 64
	l.pixel_size = 0.012 if thumb else 0.008
	l.outline_size = 16
	l.modulate = col.lightened(0.4)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 1.9
	n.add_child(l)
	return n


## Real geometry for a terrain piece: the char in the middle of a tiny open-air level.
static func _terrain(c: String, o := {}) -> Node3D:
	var n := Node3D.new()
	var ramp := LevelData.is_ramp(c)
	var d := LevelData.blank(3, 3, 2 if ramp else 1, ",")
	if c == "E":
		d = LevelData.blank(1, 1, 1, ",")            # its walls say enough
		d.set_ch(0, 0, 0, c)
		d.set_opts(0, 0, 0, {"doors": "s"})
		n.add_child(stand_in(d, Vector3i(0, 0, 0)))
		return n
	for y in 3:
		for x in 3:
			d.set_ch(x, y, 0, ",")
	d.set_ch(1, 1, 0, c)
	d.set_opts(1, 1, 0, o)
	if c == "|":
		d.add_storey()
		d.set_ch(1, 0, 0, "#")
		d.set_ch(1, 0, 1, ",")
	if LevelData.is_door(c) or LevelData.is_window(c):
		d.set_ch(0, 1, 0, "#")
		d.set_ch(2, 1, 0, "#")
	if ramp:
		var dir: Vector2i = LevelData.RAMP_DIR[c]
		d.resize(4, 4)
		for y in 4:
			for x in 4:
				d.set_ch(x, y, 0, ",")
				d.set_ch(x, y, 1, "~")
		var sx := 1 if dir.x >= 0 else 2
		var sy := 1 if dir.y >= 0 else 2
		if dir.x != 0:
			d.set_ch(sx, 1, 0, c)
			d.set_ch(sx + dir.x, 1, 0, c)
		else:
			d.set_ch(1, sy, 0, c)
			d.set_ch(1, sy + dir.y, 0, c)
	var m := LevelMesher.new(d)
	m.hide_roof_storey = 0
	m.build()
	m.commit(n)
	var center := Vector3(d.width * 1.5, 0, d.height * 1.5)
	var inside := stand_in(d, Vector3i(1, 1, 0))
	if inside:
		inside.position = LevelData.cell_center(1, 1, 0)
		n.add_child(inside)
	for ch in n.get_children():
		(ch as Node3D).position -= center
	return n


# ------------------------------------------------------------------ turntable

## A SubViewportContainer showing a slowly turning preview of one entry.
class Turntable:
	extends SubViewportContainer
	var vp: SubViewport
	var cam: Camera3D
	var pivot: Node3D
	var _model: Node3D
	var _entry := {}

	func _init() -> void:
		stretch = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		vp = SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.msaa_3d = Viewport.MSAA_4X
		add_child(vp)
		PreviewRenderer._setup_stage(vp)
		pivot = Node3D.new()
		vp.add_child(pivot)
		cam = Camera3D.new()
		cam.fov = 32.0
		vp.add_child(cam)
		cam.current = true

	## Builds it anew next time, whatever it shows now.
	func forget() -> void:
		_entry = {}

	func show_entry(e: Dictionary) -> void:
		if e.get("id", "") == _entry.get("id", "x"):
			return
		_entry = e
		if _model:
			_model.queue_free()
		_model = PreviewRenderer.build_model(e)
		pivot.add_child(_model)
		pivot.rotation.y = PI if e.get("kind", "") in ["watch", "stand"] else 0.0
		if not is_inside_tree():
			await tree_entered
		await get_tree().process_frame
		if is_instance_valid(_model):
			var aabb := PreviewRenderer.model_aabb(_model)
			_model.position = -Vector3(aabb.get_center().x, aabb.position.y, aabb.get_center().z)
			PreviewRenderer.frame_camera(cam, pivot, e)

	func _process(delta: float) -> void:
		pivot.rotation.y += delta * 0.7
