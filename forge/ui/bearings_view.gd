class_name BearingsView
extends Control
## What Wayfinder says, over the picture (BERT-FORGE §13.8): a line of words, and round the crosshair a soft
## arc towards each place. A hint is wide and blurred; what they've seen for themselves is a diamond on the spot.

const RING := 150.0

var hud: HUD
var _a := 0.0
var _said: Array[Rect2] = []          # names written so far: none goes over another


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false                    # until there's somebody to show the way to


func _process(delta: float) -> void:
	var w := hud.way
	var on: bool = w != null and is_instance_valid(w) and is_instance_valid(hud.player) and not Cutscene.active()
	_a = move_toward(_a, 1.0 if on and w.showing > 0.0 else 0.0, Game.real_delta(delta) * 4.0)
	visible = on and (_a > 0.0 or w.mode() == "markers" or w.help_to != "" or w.mode() != "off" and _out_there())
	if visible:
		queue_redraw()


func _draw() -> void:
	var cam := hud.player.active_camera() if is_instance_valid(hud.player) and is_instance_valid(hud.way) else null
	if cam == null:
		return
	var always := hud.way.mode() == "markers"
	var out_there := _out_there()                       # which way in to take is up to them, so they see them all
	_said.clear()
	var all := hud.way.shown()
	if out_there:                                       # the one they look at has its name written first
		var eye := cam.global_position
		all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (-cam.global_basis.z).dot(eye.direction_to(a.pos)) > (-cam.global_basis.z).dot(eye.direction_to(b.pos)))
	for g: Dictionary in all:
		if g.get("help", false) == true:
			_roughly(cam, g)
			continue
		if g.exact and not (g.foe and not always):
			_place(cam, g, 1.0 if always else maxf(_a, 0.75 if out_there else 0.0))
		if _a > 0.0:
			_arc(cam, g)
	if _a > 0.0:
		_words()


func _out_there() -> bool:
	return not Space.on_deck(hud.player.global_position)


func _words() -> void:
	var w := hud.way.words()
	if w[0] == "":
		return
	var font := get_theme_default_font()
	var y := size.y * 0.24
	var c := Color(UiKit.TEXT, _a)
	for i in 2:
		if w[i] == "":
			continue
		var px := 18 if i == 0 else 22
		var t := Keys.fill(str(w[i]))
		var x := (size.x - font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) * 0.5
		draw_string_outline(font, Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0, 0, 0, 0.8 * _a))
		draw_string(font, Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c if i == 0 else Color(MapDraw.GOAL, _a))
		y += 28.0


func _arc(cam: Camera3D, g: Dictionary) -> void:
	var to: Vector3 = cam.global_basis.inverse() * ((g.pos as Vector3) - hud.player.global_position)
	var a := atan2(to.x, -to.z) - PI * 0.5
	var col := MapDraw.EXTRA if g.optional else MapDraw.GOAL
	var wide := 0.07 if g.exact else 0.42
	var mid := size * 0.5
	var n := 1 if g.exact else 9
	for i in n:                      # a hint fades out to both sides
		var from := a - wide + 2.0 * wide * i / n
		var k := 1.0 - absf((i + 0.5) / n * 2.0 - 1.0)
		draw_arc(mid, RING, from, from + 2.0 * wide / n + 0.004, 4 if n > 1 else 8, Color(col, _a * (0.9 if n == 1 else 0.12 + 0.6 * k)), 7.0 if n > 1 else 5.0)


## Somebody who has been stuck for long: a yellow ring about there, with how far it is, to the nearest ten metres.
func _roughly(cam: Camera3D, g: Dictionary) -> void:
	var at: Vector3 = g.pos
	var box := Rect2(Vector2(70, 90), size - Vector2(140, 290))
	var p := cam.unproject_position(at) / hud.scale
	var out := cam.is_position_behind(at)
	if out:
		p = size - p
		p.y = box.end.y
	if not box.has_point(p):
		out = true
		p = p.clamp(box.position, box.end)
	var far := hud.player.global_position.distance_to(at)
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.0035)
	var r := 17.0 + 3.0 * beat
	var col := MapDraw.GOAL
	draw_circle(p, r, Color(col, 0.16))
	draw_arc(p, r, 0.0, TAU, 32, Color(0, 0, 0, 0.7), 6.0, true)
	draw_arc(p, r, 0.0, TAU, 32, Color(col, 0.75 + 0.25 * beat), 3.0, true)
	Emblem.draw(self, "diamond", p, 7.0, col, 1.5)
	if out:                                             # and which way to turn
		var way := (p - size * 0.5).normalized()
		var tip := p + way * (r + 15.0)
		var wing := way.orthogonal() * 8.0
		draw_colored_polygon(PackedVector2Array([tip, tip - way * 10.0 + wing, tip - way * 10.0 - wing]), col)
	var font := get_theme_default_font()
	var t := Lang.t("about %d m", maxi(roundi(far / 10.0) * 10, 10)) if far > 12.0 else Lang.t("somewhere here")
	if str(g.get("name", "")) != "":
		t = "%s, %s" % [Lang.t(str(g.name)), t]
	t += _storeys(at)
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var x := clampf(p.x - w * 0.5, 8.0, maxf(size.x - w - 8.0, 8.0))
	_said.append(Rect2(Vector2(x - 6.0, p.y + r + 6.0), Vector2(w + 12.0, 20.0)))
	draw_string_outline(font, Vector2(x, p.y + r + 21.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0, 0, 0, 0.85))
	draw_string(font, Vector2(x, p.y + r + 21.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)


## An arrow for what's on another storey.
func _storeys(at: Vector3) -> String:
	if _out_there() or not Space.on_deck(at):
		return ""
	var up := LevelData.world_to_cell(at).z - LevelData.world_to_cell(hud.player.global_position).z
	return "" if up == 0 else "  ▲" if up > 0 else "  ▼"


func _place(cam: Camera3D, g: Dictionary, k: float) -> void:
	var at: Vector3 = (g.pos as Vector3) + Vector3.UP * 1.4
	var box := Rect2(Vector2.ZERO, size).grow(-46.0) if not _out_there() else Rect2(Vector2(46, 46), size - Vector2(92, 200))
	var p := cam.unproject_position(at) / hud.scale
	var out := cam.is_position_behind(at)
	if out:
		p = size - p
		p.y = box.end.y
	if not box.has_point(p):
		out = true
		p = p.clamp(box.position, box.end)
	var col := MapDraw.EXTRA if g.optional else MapDraw.GOAL
	# it steps back when you look straight at it
	var a := k * (0.9 if out else lerpf(0.35, 0.9, clampf(p.distance_to(size * 0.5) / 160.0, 0.0, 1.0)))
	var pts := PackedVector2Array([p + Vector2(0, -8), p + Vector2(8, 0), p + Vector2(0, 8), p + Vector2(-8, 0)])
	draw_colored_polygon(pts, Color(col, a * (0.35 if out else 0.85)))
	pts.append(pts[0])
	draw_polyline(pts, Color(0, 0, 0, a), 3.0, true)
	draw_polyline(pts, Color(col, a), 1.5, true)
	var font := get_theme_default_font()
	var t := "%d m" % roundi(hud.player.global_position.distance_to(g.pos)) + _storeys(g.pos)
	if str(g.get("text", "")) != "":
		t = "%s  %s" % [Lang.t(str(g.text)), t]
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var x := clampf(p.x - w * 0.5, 8.0, maxf(size.x - w - 8.0, 8.0))
	var on := Rect2(Vector2(x - 6.0, p.y + 12.0), Vector2(w + 12.0, 18.0))
	if _said.any(func(r: Rect2) -> bool: return r.intersects(on)):
		return
	_said.append(on)
	draw_string_outline(font, Vector2(x, p.y + 26.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, a))
	draw_string(font, Vector2(x, p.y + 26.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, a))
