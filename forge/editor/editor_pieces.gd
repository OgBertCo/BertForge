class_name EditorPieces
extends Node
## Copying, moving and saving pieces of a level in the editor (BERT-FORGE §11.4). Drag a rectangle with the select
## tool, and it can be copied (Ctrl+C), cut (Ctrl+X), moved (G), turned, mirrored or saved as a room, which then is
## in the palette like any brush. While a piece is being placed it stands see-through in the level (EditorGhost):
## it follows the mouse, or is held where it is so you can walk round it with the camera and nudge it. Nothing in the
## level changes before it's dropped, moving included, and one undo takes all of it back.

const CLIP := "clip:"

static var clip: LevelData          # copied last. It outlives the level it's from: copy here, paste there
static var _clips := 0

var ed: LevelEditor
var piece: LevelData                # what's being placed, turned the way it is now; null: nothing
var at := Vector3i.ZERO             # where its corner is
var held := false                   # it stays put while the mouse goes elsewhere
var air := false                    # its open air counts too, and takes away what's there
var lifted := {}                    # {from, to}: it's being moved from there
var version := 0                    # goes up when it's another piece, or turned
var _before := {}                   # the brush to go back to
var _drag_from := Vector3i(-1, -1, -1)
var _drag_at := Vector3i.ZERO
var _dragged := false


func placing() -> bool:
	return piece != null


func moving() -> bool:
	return piece != null and not lifted.is_empty()


func dragging() -> bool:
	return _drag_from.x >= 0


# ------------------------------------------------------------------ picking it up

## The box that's selected: {from, to}. A cell is a small one. {} if it's something else.
func box() -> Dictionary:
	match ed.selection.get("type", ""):
		"box":
			return {"from": ed.selection.from, "to": ed.selection.to}
		"cell":
			return {"from": ed.selection.cell, "to": ed.selection.cell}
	return {}


## Selects a rectangle on the current storey, and as many storeys up as its ramps, ladders and shafts need.
func select_box(a: Vector3i, b: Vector3i) -> void:
	var lo := Vector3i(mini(a.x, b.x), mini(a.y, b.y), ed.storey)
	var hi := Vector3i(maxi(a.x, b.x), maxi(a.y, b.y), ed.storey)
	while hi.z + 1 < ed.data.floors() and _goes_up(lo, hi):
		hi.z += 1
	ed.selection = {"type": "box", "from": lo, "to": hi}
	_selected()


func _goes_up(lo: Vector3i, hi: Vector3i) -> bool:
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var c := ed.data.ch(x, y, hi.z)
			if LevelData.is_ramp(c) or c == "|" or c == "E" and ed.data.ch(x, y, hi.z + 1) == "E":
				return true
	return false


## One storey more or fewer in the box, at its top.
func reach(by: int) -> void:
	if ed.selection.get("type", "") == "cell":
		ed.selection = {"type": "box", "from": ed.selection.cell, "to": ed.selection.cell}
	if ed.selection.get("type", "") == "box":
		ed.selection.to.z = clampi(ed.selection.to.z + by, ed.selection.from.z, ed.data.floors() - 1)
		_selected()


func _selected() -> void:
	ed.zones.rebuild()
	ed._refresh_inspector()
	ed._update_selection_box()


## What's selected, as a piece. null if there's nothing to take.
func selected() -> LevelData:
	var b := box()
	if not b.is_empty():
		return LevelPiece.take(ed.data, b.from, b.to)
	match ed.selection.get("type", ""):
		"prop":
			return LevelPiece.of_free(ed.data, "props", ed.data.meta.props[ed.selection.index])
		"mark":
			return LevelPiece.of_free(ed.data, "marks", ed.data.meta.marks[ed.selection.index])
	return null


func copy() -> bool:
	var p := selected()
	if p == null:
		ed.message("Drag a rectangle with the select tool (Q) first, or click something")
		return false
	clip = p
	_clips += 1
	ed.message("Copied %s. Ctrl+V pastes it, in another level too" % LevelPiece.about(p))
	return true


func cut() -> void:
	if copy():
		delete()
		ed.message("Cut. Ctrl+V pastes it")


func paste() -> void:
	if clip == null:
		ed.message("Nothing copied yet")
		return
	ed.select_brush(_entry(clip, "Copied piece"))


## Copies what's selected and starts placing the copy.
func duplicate_selection() -> void:
	if copy():
		paste()


func delete() -> void:
	var b := box()
	if b.is_empty():
		ed._delete_selection()
		return
	ed.snapshot()
	LevelPiece.clear(ed.data, b.from, b.to)
	ed.selection = {}
	ed.mark_dirty(true)
	_selected()


## Picks the selected box up to put it somewhere else. It stays in the level until it's dropped.
func lift() -> bool:
	var b := box()
	if b.is_empty():
		return false
	var p := selected()
	ed.select_brush(_entry(p, "Piece being moved"))
	lifted = b
	at = b.from
	version += 1
	return true


static func _entry(p: LevelData, label: String) -> Dictionary:
	_clips += 1
	return {"id": CLIP + str(_clips), "label": label, "cat": "Rooms", "sub": "", "kind": "room", "color": "#8fe0ff", "glyph": "",
		"model": {"type": "room", "data": p}, "desc": LevelPiece.about(p)}


# ------------------------------------------------------------------ placing it

## The brush is a room now. False if its file can't be read.
func begin(e: Dictionary) -> bool:
	var p: LevelData = PreviewRenderer.room_of(e)
	if p == null:
		ed.message("That room can't be read: " + str(e.model.get("path", "")))
		return false
	if str(ed.brush.get("kind", "")) != "room":
		_before = ed.brush
	piece = p.duplicate_data()
	lifted = {}
	held = false
	version += 1
	ed.selection = {}
	_selected()
	_drag_from = Vector3i(-1, -1, -1)
	at = Vector3i(at.x, at.y, ed.storey)
	ed.get_viewport().gui_release_focus()          # or Space and the arrows would go to the button just pressed
	ed._rect_from = Vector3i(-1, -1, -1)
	follow()
	return true


## Another brush was picked.
func put_away() -> void:
	piece = null
	lifted = {}
	held = false
	_drag_from = Vector3i(-1, -1, -1)


## Puts it away again, back to the brush from before.
func end() -> void:
	if piece == null:
		return
	put_away()
	ed.select_brush(_before if not _before.is_empty() else EditorCatalog.by_id("core:#"))


func cancel() -> void:
	var from := lifted
	end()
	ed.set_tool("select")
	if not from.is_empty():
		ed.message("Back where it was")
		ed.selection = {"type": "box", "from": from.from, "to": from.to}
		_selected()


## Every frame: under the mouse, by its middle, and always inside the level.
func follow() -> void:
	if piece == null:
		return
	at.z = ed.storey
	if _drag_from.x >= 0 and ed._hover.x >= 0:
		var to := _drag_at + ed._hover - _drag_from
		if ed._hover != _drag_from:
			_dragged = true
		at = Vector3i(to.x, to.y, ed.storey)
	elif not held and ed._hover.x >= 0:
		at = Vector3i(ed._hover.x - (piece.width - 1) / 2, ed._hover.y - (piece.height - 1) / 2, ed.storey)
	_keep_inside()


func _keep_inside() -> void:
	at.x = clampi(at.x, 0, maxi(ed.data.width - piece.width, 0))
	at.y = clampi(at.y, 0, maxi(ed.data.height - piece.height, 0))


## Turns it round its middle.
func turn(dir: int) -> void:
	_change(LevelPiece.turned(piece, dir))


func mirror() -> void:
	_change(LevelPiece.mirrored(piece))


func _change(p: LevelData) -> void:
	at += Vector3i((piece.width - p.width) / 2, (piece.height - p.height) / 2, 0)
	piece = p
	version += 1
	_keep_inside()


## Moves it by a cell, `way` as seen on the screen, and holds it there.
func nudge(way: Vector2i) -> void:
	var quarter := 0 if ed.top_down else roundi(ed.cam_yaw / (PI / 2.0))
	var v := Vector2(way).rotated(-quarter * PI / 2.0).round()
	held = true
	at += Vector3i(int(v.x), int(v.y), 0)
	_keep_inside()


func hold(on: bool) -> void:
	held = on
	refresh_panel()
	ed.message("Held. Look round it; arrows or dragging move it, a click or Enter drops it" if on else "It follows the mouse")


## Puts it in the level for good. `again`: keep it for another.
func drop(again := false) -> void:
	var d := ed.data
	var size := Vector2i(d.width, d.height)
	var floors := d.floors()
	ed.snapshot()
	if not lifted.is_empty():
		LevelPiece.clear(d, lifted.from, lifted.to)
	var spare := LevelPiece.starts_elsewhere(d, piece, at)
	LevelPiece.place(d, piece, at, air, not lifted.is_empty())
	var said := ["Moved" if not lifted.is_empty() else "Placed"]
	if spare:
		said.append("the player start stays where it was")
	if size != Vector2i(d.width, d.height):
		said.append("the level grew to %d x %d" % [d.width, d.height])
	if d.floors() > floors:
		said.append("the level has %d storeys now" % d.floors())
	ed.mark_dirty(true)
	if str(ed.brush.id).begins_with("room:"):
		ed._add_recent(ed.brush)
	if again and lifted.is_empty():
		held = false
	else:
		var to := at + Vector3i(piece.width - 1, piece.height - 1, mini(piece.floors(), d.floors() - at.z) - 1)
		end()
		ed.set_tool("select")
		ed.selection = {"type": "box", "from": at, "to": to}
	ed._rebuild_now()               # at once: the preview is gone
	ed._refresh_inspector()
	ed.message(", ".join(PackedStringArray(said)))


# ------------------------------------------------------------------ input

## Left and right button while a piece is being placed.
func mouse(b: InputEventMouseButton) -> void:
	if b.button_index == MOUSE_BUTTON_RIGHT:
		if b.pressed:
			cancel()
	elif b.pressed:
		if held:
			_drag_from = ed._hover
			_drag_at = at
			_dragged = false
		elif ed._hover.x >= 0:
			drop(b.shift_pressed)
	else:
		let_go(b.shift_pressed)


func let_go(shift: bool) -> void:
	if _drag_from.x >= 0:
		_drag_from = Vector3i(-1, -1, -1)
		if not _dragged:
			drop(shift)


## Before the panels get them, or the arrows would walk through the buttons.
func _input(e: InputEvent) -> void:
	if piece == null or not e is InputEventKey or not e.is_pressed() or ModalPanel.any_open() or ed._text_focus():
		return
	var k := e as InputEventKey
	if k.ctrl_pressed or k.meta_pressed:
		return
	var way: Vector2i = {KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN, KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT}.get(k.physical_keycode, Vector2i.ZERO)
	if way != Vector2i.ZERO:
		nudge(way)
	elif k.echo:
		return
	else:
		match k.physical_keycode:
			KEY_SPACE:
				hold(not held)
			KEY_ENTER, KEY_KP_ENTER:
				drop(k.shift_pressed)
			KEY_Z:
				turn(-1)
			KEY_X:
				turn(1)
			KEY_M:
				mirror()
			KEY_N:
				air = not air
				refresh_panel()
			KEY_ESCAPE:
				cancel()
			_:
				return
	ed.get_viewport().set_input_as_handled()


## The editor's keys that have to do with a selection. False: not one of them.
func key(k: InputEventKey) -> bool:
	var ctrl := k.ctrl_pressed or k.meta_pressed
	if ctrl:
		match k.physical_keycode:
			KEY_C:
				copy()
			KEY_X:
				cut()
			KEY_V:
				paste()
			KEY_D:
				duplicate_selection()
			KEY_A:
				ed.set_tool("select")
				ed.selection = {"type": "box", "from": Vector3i.ZERO, "to": Vector3i(ed.data.width - 1, ed.data.height - 1, ed.data.floors() - 1)}
				_selected()
			_:
				return false
		return true
	if ed.tool != "select" or box().is_empty():
		return false
	if k.physical_keycode == KEY_G:
		return lift()
	if ed.selection.type != "box":
		return false
	match k.physical_keycode:
		KEY_Z, KEY_X:
			lift()
			hold(true)
			turn(1 if k.physical_keycode == KEY_X else -1)
		KEY_M:
			lift()
			hold(true)
			mirror()
		KEY_DELETE, KEY_BACKSPACE:
			delete()
		KEY_PAGEUP, KEY_PAGEDOWN:
			if not k.shift_pressed:
				return false
			reach(1 if k.physical_keycode == KEY_PAGEUP else -1)
		_:
			return false
	return true


## A room in a sentence: what it's for, and what's in it.
func describe(e: Dictionary) -> String:
	var said := str(e.get("desc", ""))
	var is_ := LevelPiece.about(piece)
	return is_ if said == "" or said == is_ else said + "\n" + is_


func status() -> String:
	return "%s %s   ·   at %d, %d, storey %d   ·   %s" % ["Moving" if moving() else "Placing", LevelPiece.about(piece).get_slice(":", 0), at.x, at.y, at.z + 1,
		"held: arrows or drag to move, click or Enter drops" if held else "click drops, Space holds it there"]


# ------------------------------------------------------------------ panels

var _panel: VBoxContainer


## Under the brush on the right: what can be done with the piece in hand.
func panel(into: VBoxContainer) -> void:
	_panel = UiKit.vbox(4)
	into.add_child(_panel)
	refresh_panel()


func refresh_panel() -> void:
	if _panel == null:
		return
	for c in _panel.get_children():
		c.queue_free()
	_panel.visible = piece != null
	if piece == null:
		return
	var row := UiKit.hbox(4)
	_panel.add_child(row)
	for b: Array in [["< Turn Z", turn.bind(-1)], ["Turn X >", turn.bind(1)], ["Mirror M", mirror], ["Let go" if held else "Hold", func() -> void: hold(not held)]]:
		row.add_child(_small(b[0], b[1]))
	var empty := CheckBox.new()
	empty.text = "Its open air too (N): takes away what's there"
	empty.add_theme_font_size_override("font_size", 13)
	empty.button_pressed = air
	empty.focus_mode = Control.FOCUS_NONE
	empty.toggled.connect(func(on: bool) -> void: air = on)
	_panel.add_child(empty)
	if str(ed.brush.id).begins_with("room:"):
		var path := str(ed.brush.model.path)
		if path.begins_with("res://") and not OS.has_feature("editor"):
			return                       # part of the game
		var own := UiKit.hbox(4)
		_panel.add_child(own)
		own.add_child(_small("Open to edit", func() -> void: open_room(path)))
		own.add_child(_small("Delete room", func() -> void: _delete_room(path)))
	else:
		_panel.add_child(_small("Save as a room...", save_dialog.bind(piece)))


static func _small(text: String, cb: Callable) -> Button:
	var b := UiKit.button(text, cb)
	b.add_theme_font_size_override("font_size", 13)
	b.focus_mode = Control.FOCUS_NONE
	return b


## The inspector for a box.
func inspect(box_: VBoxContainer) -> void:
	var b := box()
	var p := selected()
	box_.add_child(UiKit.label("%d x %d cells" % [p.width, p.height], 17, UiKit.TEXT))
	var bits := LevelPiece.about(p).get_slice(": ", 1) if LevelPiece.about(p).contains(": ") else "nothing in it but the building"
	var what := UiKit.label(bits, 13, UiKit.DIM)
	what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	what.custom_minimum_size.x = 290
	box_.add_child(what)
	var up := UiKit.hbox(6)
	box_.add_child(up)
	up.add_child(UiKit.label("Storey %d" % (b.from.z + 1) if b.from.z == b.to.z else "Storeys %d to %d" % [b.from.z + 1, b.to.z + 1], 14))
	up.add_child(_small("-", reach.bind(-1)))
	up.add_child(_small("+", reach.bind(1)))
	var row := HFlowContainer.new()
	box_.add_child(row)
	for x: Array in [["Copy (Ctrl+C)", copy], ["Cut (Ctrl+X)", cut], ["Move (G)", lift], ["Duplicate (Ctrl+D)", duplicate_selection], ["Save as a room...", save_dialog.bind(p)], ["Delete", delete]]:
		var cb: Callable = x[1]
		row.add_child(_small(x[0], func() -> void: cb.call()))


# ------------------------------------------------------------------ saved rooms

func save_dialog(p: LevelData) -> void:
	EditorDialogs.save_room(ed, p)


## A room was saved, changed or deleted: the palette shows it as it is now.
func rooms_changed(show := "") -> void:
	for id: String in PreviewRenderer.thumbs.keys():
		if id.begins_with("room:"):
			PreviewRenderer.thumbs.erase(id)
	ed._turntable.forget()
	EditorCatalog.clear_cache()
	if show != "":
		ed._open["Rooms"] = true
	ed._build_palette()
	ed._refresh_quick()


## Rooms are levels: open one, change it, save it.
func open_room(path: String) -> void:
	var go := func() -> void:
		var d := LevelData.load_file(path)
		if d:
			end()
			ed.load_data(d, path)
	if ed.dirty:
		EditorDialogs.confirm("Open the room without saving this level?", go)
	else:
		go.call()


func _delete_room(path: String) -> void:
	EditorDialogs.confirm("Delete the room \"%s\"? Levels it was pasted into keep their copy." % ed.brush.label, func() -> void:
		var gone := true
		for f: String in [path, LevelData.sidecar_path(path)]:
			var real := ProjectSettings.globalize_path(f)
			if FileAccess.file_exists(f) and OS.move_to_trash(real) != OK:
				gone = false
		end()
		ed.set_tool("select")
		rooms_changed()
		ed.message("Deleted. It's in the bin" if gone else "It couldn't be deleted: " + path))


# ------------------------------------------------------------------ self test (--editor-test)

func self_test() -> bool:
	var wrong := []
	var check := func(what: String, ok: bool) -> void:
		if not ok:
			wrong.append(what)
	var all := func(lv: LevelData) -> String: return lv.to_text() + JSON.stringify(lv.meta, "", true)
	var foe := Registry.char_for("enemy", TestKit.enemy())
	var prop: String = Registry.props.keys()[0]
	# a room on two storeys with one of everything that has to be turned
	var d := LevelData.blank(24, 18, 2)
	d.set_ch(1, 1, 0, "S")
	for y in range(4, 10):
		for x in range(4, 12):
			if x in [4, 11] or y in [4, 9]:
				d.set_ch(x, y, 0, "#")
			d.set_ch(x, y, 1, ".")
	d.set_ch(8, 9, 0, "D")
	for x in [6, 7]:
		d.set_ch(x, 6, 0, ">")
		d.set_ch(x, 6, 1, "_")
	d.set_ch(5, 5, 0, "=")
	d.set_rot(5, 5, 0, 1)
	d.set_ch(9, 7, 0, foe)
	d.set_rot(9, 7, 0, 3)
	d.set_opts(9, 7, 0, {"tag": "boss"})
	for f in 2:
		d.set_ch(10, 5, f, "E")
		d.set_opts(10, 5, f, {"doors": "sw" if f == 0 else "s"})
	d.set_ch(6, 5, 0, "Z")
	d.set_opts(6, 5, 0, {"zone": "z", "w": 3, "dx": 0.5})
	d.set_ch(5, 8, 0, "|")
	d.set_ch(5, 8, 1, "_")
	d.meta["props"] = [{"prop": prop, "pos": [20.0, 0.0, 25.0], "yaw": 30.0}, {"light": [1, 1, 1], "pos": [21.0, 2.6, 16.0]}]
	d.meta["marks"] = [{"name": "spot", "kind": "actor", "pos": [19.0, 0.0, 19.0], "yaw": 90.0}]
	d.meta["areas"] = [{"id": "vault", "name": "Vault", "rect": [5, 5, 10, 8], "storey": 0}, {"id": "all", "rect": [0, 0, 23, 17]}]
	var lo := Vector3i(4, 4, 0)
	var p := LevelPiece.take(d, lo, Vector3i(11, 9, 1))
	check.call("everything in it comes along", p.width == 8 and p.height == 6 and p.floors() == 2 and p.ch(5, 3, 0) == foe and p.rot(5, 3, 0) == 3
		and p.opts(5, 3, 0).get("tag", "") == "boss" and p.meta.props.size() == 2 and p.meta.marks.size() == 1 and p.meta.areas.size() == 1 and p.meta.areas[0].rect == [1, 1, 6, 4])
	var way := func(q: LevelData) -> Vector3: return Ladder.new(q, q.find_all("|")[0]).dir
	check.call("a ladder keeps its wall", way.call(p) == Ladder.new(d, Vector3i(5, 8, 0)).dir)
	# turning and mirroring
	var one := LevelPiece.turned(p)
	check.call("a turned piece is as wide as it was deep", one.width == 6 and one.height == 8)
	check.call("what faced west faces north", one.ch(2, 5, 0) == foe and one.rot(2, 5, 0) == 0 and one.opts(2, 5, 0).get("tag", "") == "boss")
	check.call("a ramp east goes south", one.find_all("V").size() == 2 and one.find_all(">").is_empty())
	check.call("a zone turns with what it's beside", one.rot(4, 2, 0) == 1 and float(one.opts(4, 2, 0).get("dx", 0)) == 0.5
		and LevelPiece.mirrored(p).opts(5, 1, 0).get("dx") == -0.5)
	check.call("an elevator's doors turn too", str(one.opts(4, 6, 0).doors) == "nw" and str(one.opts(4, 6, 1).doors) == "w")
	check.call("and a ladder", (way.call(one) as Vector3).is_equal_approx((way.call(p) as Vector3).rotated(Vector3.UP, -PI / 2.0)))
	check.call("and an area", one.meta.areas[0].rect == [1, 1, 4, 6])
	check.call("and what's placed freely", is_equal_approx(float(one.meta.props[0].yaw), 300.0) and LevelPiece.cell_of(one, one.meta.props[0]) == Vector3i(1, 2, 0))
	var bad := func(q: LevelData) -> Array: return LevelValidator.check(q).filter(func(i: Dictionary) -> bool: return str(i.text).contains("amp") or str(i.text).contains("adder") or str(i.text).contains("levator"))
	for t in 4:
		for q: LevelData in [LevelPiece.turned(p, t), LevelPiece.turned(LevelPiece.mirrored(p), t)]:
			check.call("it still works turned %d times: %s" % [t, bad.call(q)], (bad.call(q) as Array).is_empty())
	check.call("four turns are none", all.call(LevelPiece.turned(LevelPiece.turned(p, 3))) == all.call(p) and all.call(LevelPiece.turned(p, -1)) == all.call(LevelPiece.turned(p, 3)))
	check.call("a mirror's mirror", all.call(LevelPiece.mirrored(LevelPiece.mirrored(p))) == all.call(p))
	check.call("the other hand", LevelPiece.mirrored(p).ch(2, 3, 0) == foe and LevelPiece.mirrored(p).rot(2, 3, 0) == 1 and str(LevelPiece.mirrored(p).opts(1, 1, 0).doors) == "se")
	# with the editor: copy, look, drop, undo
	var press := func(k: Key, ctrl := false, shift := false) -> void:
		var ev := InputEventKey.new()
		ev.pressed = true
		ev.physical_keycode = k
		ev.ctrl_pressed = ctrl
		ev.shift_pressed = shift
		if placing() and not ctrl:
			_input(ev)
		else:
			ed._key(ev)
	ed.load_data(d.duplicate_data(), "")
	ed.set_storey(0)
	ed.set_tool("select")
	select_box(Vector3i(11, 9, 0), lo)
	check.call("a rectangle with a ramp in it is two storeys high", ed.selection.from == lo and ed.selection.to == Vector3i(11, 9, 1))
	var before: String = all.call(ed.data)
	press.call(KEY_C, true)
	press.call(KEY_V, true)
	check.call("copied and in hand", placing() and not moving() and ed.tool == "paint" and ed.data.floors() == 2)
	ed._hover = Vector3i(18, 12, 0)
	follow()
	check.call("it's under the mouse", at == Vector3i(15, 10, 0))
	ed._rebuild_now()
	var t0 := Time.get_ticks_usec()
	var n := ed.ghost.make()
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	ed.add_child(n)
	check.call("you see all of it", PreviewRenderer.model_aabb(n).size.y > 8.5 and PreviewRenderer.model_aabb(n).size.x > 23.9 and ed.ghost._things.get_child_count() == 7)
	n.free()
	ed.ghost.refresh()
	check.call("and nothing has changed yet", all.call(ed.data) == before and ed._undo.is_empty())
	press.call(KEY_SPACE)
	ed._hover = Vector3i(2, 2, 0)
	follow()
	check.call("held, it stays", at == Vector3i(15, 10, 0))
	ed.top_down = true
	press.call(KEY_UP)
	press.call(KEY_LEFT)
	check.call("arrows move it", at == Vector3i(14, 9, 0))
	ed.top_down = false
	ed.cam_yaw = PI / 2.0
	press.call(KEY_UP)
	check.call("as you look at it", at == Vector3i(13, 9, 0))
	ed.cam_yaw = 0.7
	press.call(KEY_X)
	check.call("X turns it round its middle", piece.width == 6 and at == Vector3i(14, 8, 0))
	press.call(KEY_M)
	press.call(KEY_M)
	press.call(KEY_Z)
	press.call(KEY_ENTER)
	check.call("Enter drops it", not placing() and ed.data.ch(at.x + 5, at.y + 3, 0) == foe and ed.data.rot(at.x + 5, at.y + 3, 0) == 3 and ed.selection.get("type", "") == "box")
	check.call("with new names for what has one", ed.data.meta.areas.size() == 3 and ed.data.meta.areas[2].id == "vault_2" and ed.data.meta.marks[1].name == "spot_2")
	check.call("and all of it is back in the level", all.call(LevelPiece.without(LevelPiece.take(ed.data, at, at + Vector3i(7, 5, 1)), false, true)) == all.call(LevelPiece.without(p, false, true)))
	ed.undo()
	check.call("one undo takes it back", all.call(ed.data) == before)
	ed.redo()
	ed.undo()
	# moving
	select_box(lo, Vector3i(11, 9, 0))
	press.call(KEY_G)
	check.call("G picks it up", moving() and all.call(ed.data) == before)
	press.call(KEY_ESCAPE)
	check.call("Esc leaves it where it was", not placing() and all.call(ed.data) == before and ed.selection.get("from") == lo and ed._undo.is_empty())
	press.call(KEY_G)
	hold(true)
	at = Vector3i(6, 5, 0)              # over itself
	drop()
	check.call("moved", ed.data.ch(4, 4, 0) == "." and ed.data.ch(4, 4, 1) == "~" and ed.data.ch(6, 5, 0) == "#" and ed.data.find_all(foe) == [Vector3i(11, 8, 0)] and ed.data.meta.areas.size() == 2 and ed.data.meta.props.size() == 2)
	ed.undo()
	check.call("and back", all.call(ed.data) == before)
	select_box(lo, Vector3i(11, 9, 0))
	press.call(KEY_X, true)
	check.call("cut", ed.data.find_all(foe).is_empty() and ed.data.meta.areas.size() == 1 and ed.data.ch(8, 6, 1) == "~" and clip != null)
	ed.undo()
	# one cell, one prop
	ed.selection = {"type": "cell", "cell": Vector3i(9, 7, 0)}
	copy()
	check.call("one cell can be copied", clip.width == 1 and clip.ch(0, 0, 0) == foe and clip.rot(0, 0, 0) == 3)
	ed.selection = {"type": "prop", "index": 0}
	duplicate_selection()
	ed._hover = Vector3i(2, 14, 0)
	follow()
	drop()
	check.call("or one prop", ed.data.meta.props.size() == 3 and LevelPiece.cell_of(ed.data, ed.data.meta.props[2]) == Vector3i(2, 14, 0) and ed.data.ch(2, 14, 0) == ".")
	# into a level that's too small for it, with a start of its own
	p.set_ch(1, 3, 0, "S")
	var small := LevelData.blank(7, 7)
	small.set_ch(6, 6, 0, "S")
	LevelPiece.place(small, p, Vector3i(1, 1, 0))
	check.call("the level grows, and keeps one player start", small.width == 9 and small.floors() == 2 and small.find_all("S") == [Vector3i(6, 6, 0)] or small.find_all("S").size() == 1)
	check.call("without furniture or without what's played there", LevelPiece.without(p, true, false).meta.get("props", []) == [] and LevelPiece.without(p, false, true).find_all(foe).is_empty()
		and LevelPiece.without(p, false, true).find_all(">").size() == 2)
	# rooms
	var path := LevelPiece.save_room(p, "ZZ Self test!", "Test", "To see if it works", LevelPiece.OWN)
	rooms_changed()
	var e := EditorCatalog.by_id("room:own/zz_self_test")
	check.call("a saved room is in the palette", path == "user://rooms/zz_self_test.txt" and e.get("label", "") == "ZZ Self test!" and e.sub == "Test" and all.call(PreviewRenderer.room_of(e)).begins_with(p.to_text()))
	ed.select_brush(e)
	check.call("and can be placed", placing() and piece.to_text() == p.to_text())
	ed.select_brush(EditorCatalog.by_id("core:#"))
	check.call("another brush puts it away", not placing() and ed.brush.id == "core:#")
	for f: String in [path, LevelData.sidecar_path(path)]:
		DirAccess.remove_absolute(f)
	rooms_changed()
	for r in LevelPiece.rooms():
		var room := LevelData.load_file(r)
		var errors := LevelValidator.check(room).filter(func(i: Dictionary) -> bool: return i.level == "error")
		check.call("the room %s is in order: %s" % [r.get_file(), errors], room.mode() == "room" and errors.is_empty())
		for t in 4:                       # whichever way it's turned, somebody from outside can walk in and see every storey
			var q := LevelPiece.turned(room, t)
			var yard := LevelData.blank(q.width + 4, q.height + 4)
			yard.set_ch(1, 1, 0, "S")          # just inside its walls
			LevelPiece.place(yard, q, Vector3i(2, 2, 0))
			var reached := LevelValidator._flood(yard, Vector3i(1, 1, 0))
			var floors := {}
			for c: Vector3i in reached:
				if q.inside(c.x - 2, c.y - 2, c.z) and Ladder.stands(q, c - Vector3i(2, 2, 0)):
					floors[c.z] = true
			var stands := range(q.floors()).filter(func(f: int) -> bool: return range(q.width * q.height).any(func(i: int) -> bool: return Ladder.stands(q, Vector3i(i % q.width, i / q.width, f))))
			check.call("you can get into %s turned %d times" % [r.get_file(), t], floors.size() == stands.size()
				and LevelValidator.check(yard).all(func(i: Dictionary) -> bool: return i.level != "error"))
	clip = null
	ed.set_tool("paint")
	print("   copying and rooms: %s  (%d rooms, a preview took %.1f ms)" % ["ok" if wrong.is_empty() else "FAILED: " + "; ".join(wrong), LevelPiece.rooms().size(), ms])
	return wrong.is_empty()
