class_name StealthView
extends Control
## What the player can tell about who can tell where they are (BERT-FORGE §7.13): an arc round the crosshair towards
## whoever is noticing them, filling up until they're found out; a small ? or ! over the heads of those in sight who suspect
## or know; in a level for sneaking, an eye that opens the better they can be seen; and how long the alarm still rings.
## The setting "stealth_marks" has less of it, or none.

const RING := 84.0
const WIDE := 0.34                       # half an arc, radians
const NEAR := 32.0                       # metres from which marks over heads show
const CALM := Color("#e8ecf4")

var hud: HUD
var _st: Stealth
var _bangs := {}                         # who has just found them out -> until when
var _clear := {}                         # who -> [until when, in sight?]
var _t := 0.0
var _lit := 1.0
var _low := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## All | arcs | off
static func shows() -> String:
	return str(Game.settings.get("stealth_marks", "all"))


func _process(delta: float) -> void:
	_t += Game.real_delta(delta)
	var p := hud.player
	var lv := p.level if is_instance_valid(p) else null
	var st: Stealth = lv.stealth if is_instance_valid(lv) else null
	if st != _st:
		_st = st
		_bangs.clear()
		_clear.clear()
		hud.lift_subtitles(28.0 if st and st.on else 0.0)
		if st:
			st.noticed.connect(func(by: Node3D) -> void: _bangs[by.get_instance_id()] = _t + 1.4)
	visible = _st != null and not p.dead and not Cutscene.active()
	if not visible:
		return
	if _st.on:
		_lit = lerpf(_lit, _st.lit(p), minf(Game.real_delta(delta) * 7.0, 1.0))
		_low = lerpf(_low, 1.0 if Stealth.low(p) else 0.0, minf(Game.real_delta(delta) * 9.0, 1.0))
	queue_redraw()


func _draw() -> void:
	if _st == null or not is_instance_valid(hud.player):       # the hub has neither
		return
	var cam := hud.player.active_camera()
	if cam == null:
		return
	if _st.alarm:
		_ringing()
	if _st.on:
		_eye(Vector2(size.x * 0.5, size.y - 118.0))
	var how := shows()
	if how == "off":
		return
	for w: Dictionary in _st.watch:
		if is_instance_valid(w.who) and float(w.amount) > 0.04:
			_arc(cam, (w.who as Node3D).global_position, float(w.amount))
	if how == "all":
		_marks(cam)


func _arc(cam: Camera3D, at: Vector3, amount: float) -> void:
	var to := cam.global_basis.inverse() * (at - cam.global_position)
	var a := atan2(to.x, -to.z) - PI / 2.0
	var mid := size * 0.5
	var col := CALM.lerp(UiKit.GOLD, clampf(amount * 2.0, 0.0, 1.0)).lerp(UiKit.DANGER, clampf(amount * 2.0 - 1.0, 0.0, 1.0))
	var shown := clampf(amount * 5.0, 0.0, 1.0)
	draw_arc(mid, RING, a - WIDE, a + WIDE, 20, Color(0, 0, 0, 0.45 * shown), 9.0, true)
	draw_arc(mid, RING, a - WIDE * amount, a + WIDE * amount, 20, Color(col, 0.95 * shown), 5.0, true)
	var out := Vector2.from_angle(a)
	draw_colored_polygon(PackedVector2Array([mid + out * (RING + 15.0), mid + out * (RING + 7.0) + out.orthogonal() * 6.0, mid + out * (RING + 7.0) - out.orthogonal() * 6.0]), Color(col, 0.9 * shown))


## Over the heads of those the player can see for themselves.
func _marks(cam: Camera3D) -> void:
	var font := get_theme_default_font()
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		var bang := float(_bangs.get(e.get_instance_id(), 0.0)) - _t
		var mark := "!" if bang > 0.0 else ("?" if e.state == "curious" or e.state == "search" and _st.on else "")
		if mark == "" or not e.is_alive():
			continue
		var head := e.eye() + Vector3.UP * 0.62
		var d := head.distance_to(cam.global_position)
		if d > NEAR or cam.is_position_behind(head) or not _in_sight(cam, e):
			continue
		var at := cam.unproject_position(head) / float(Game.settings.hud_scale)
		var fade := clampf((NEAR - d) / 8.0, 0.0, 1.0) * (clampf(bang * 3.0, 0.0, 1.0) if bang > 0.0 else 1.0)
		var px := int(lerpf(30.0, 18.0, d / NEAR) * (1.0 + 0.5 * maxf(bang - 1.15, 0.0) * 4.0))
		var col := UiKit.DANGER if bang > 0.0 else UiKit.GOLD
		var w := font.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string_outline(font, at - Vector2(w * 0.5, 0), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0, 0, 0, 0.85 * fade))
		draw_string(font, at - Vector2(w * 0.5, 0), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(col, fade))


func _in_sight(cam: Camera3D, e: Enemy) -> bool:
	var was: Array = _clear.get(e.get_instance_id(), [0.0, false])
	if float(was[0]) < _t:
		was = [_t + 0.2, Combat.line_clear(cam.get_world_3d().direct_space_state, cam.global_position, e.eye(), [hud.player, e])]
		_clear[e.get_instance_id()] = was
	return was[1]


## Shut in the dark, wide open in the light.
func _eye(at: Vector2) -> void:
	var open := lerpf(0.16, 1.0, _lit) * lerpf(1.0, 0.8, _low)
	var col := UiKit.DIM.lerp(UiKit.GOLD, clampf(_lit * 1.3, 0.0, 1.0))
	var wide := 17.0
	var high := 9.5 * open
	var lid := PackedVector2Array()
	for i in 25:
		var a := TAU * i / 24.0
		var y := sin(a)
		lid.append(at + Vector2(cos(a) * wide, signf(y) * pow(absf(y), 1.25) * high))
	draw_colored_polygon(lid.slice(0, 24), Color(0, 0, 0, 0.45))
	draw_polyline(lid, Color(0, 0, 0, 0.6), 4.5, true)
	draw_polyline(lid, col, 2.0, true)
	if open > 0.3:
		draw_circle(at, minf(high * 0.72, 5.5), col)
		draw_circle(at, minf(high * 0.3, 2.4), Color(0, 0, 0, 0.8))
	if _low > 0.4:                       # and a line under it for keeping low
		draw_line(at + Vector2(-9, 16), at + Vector2(9, 16), Color(0, 0, 0, 0.6), 5.0)
		draw_line(at + Vector2(-9, 16), at + Vector2(9, 16), Color(UiKit.OK, _low), 2.5)


func _ringing() -> void:
	var font := get_theme_default_font()
	var text := Lang.t("ALARM  %d:%02d", [int(_st.alarm_left) / 60, int(_st.alarm_left) % 60])
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var at := Vector2(size.x * 0.5 - w * 0.5, 92.0)
	var col := Color(UiKit.DANGER, 0.65 + 0.35 * sin(_t * 7.0))
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, 0.8))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col)
