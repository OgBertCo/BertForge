class_name MarksView
extends Control
## Signs over the picture and on the map for what everybody may know (BERT-FORGE §16.3): the flags, whoever carries one, a
## teammate on the floor. A game mode fills HUD.marks as often as it likes, with rows
##   {pos, color, shape: "flag" | "help" | "spot", text (beside the distance), k (0..1: how strong), sign (on a flag: an Emblem)}

const EDGE := 54.0
const TOP := 90.0                   # room for the score
const BOTTOM := 170.0               # and for what's in your hands

var hud: HUD
var _through: Array = []             # seen through a wall, by a gun that does that


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	_through = []
	if is_instance_valid(hud.player) and hud.player.weapons and not hud.player.dead:
		for n: Node3D in hud.player.weapons.seen_through():
			_through.append({"pos": n.global_position + Vector3.UP * 1.1, "color": Palette.of("foe"), "shape": "foe"})
	var on := not (hud.marks.is_empty() and _through.is_empty()) and is_instance_valid(hud.player) and not Cutscene.active()
	if on or visible:
		queue_redraw()
	visible = on


func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_instance_valid(hud.player):
		return
	var box := Rect2(EDGE, TOP, size.x - EDGE * 2.0, size.y - TOP - BOTTOM)
	var font := get_theme_default_font()
	for m: Dictionary in hud.marks + _through:
		var at: Vector3 = m.pos
		if absf(cam.to_local(at).z) < 0.05:             # exactly beside us: there's no such place on a picture
			at += cam.global_basis.z * 0.1
		var p := cam.unproject_position(at) / hud.scale
		var out := cam.is_position_behind(at)
		if out:
			p = size - p
			p.y = box.end.y
		if not box.has_point(p):
			out = true
			p = p.clamp(box.position, box.end)
		var a := float(m.get("k", 1.0)) * (0.95 if out else lerpf(0.4, 0.95, clampf(p.distance_to(size * 0.5) / 150.0, 0.0, 1.0)))
		sign_at(self, str(m.get("shape", "spot")), p, Color(m.color, a), 1.5, str(m.get("sign", "")))
		var t := "%d m" % roundi((hud.watching if is_instance_valid(hud.watching) else hud.player).global_position.distance_to(at))
		if str(m.get("text", "")) != "":
			t = "%s  %s" % [Lang.t(str(m.text)), t]
		var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var q := Vector2(clampf(p.x - w * 0.5, 8.0, size.x - w - 8.0), p.y + 30)
		draw_string_outline(font, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, a))
		draw_string(font, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, a))


## One sign, `k` times its size on the small map.
static func sign_at(on: CanvasItem, shape: String, p: Vector2, c: Color, k: float, emblem := "") -> void:
	var dark := Color(0, 0, 0, c.a * 0.85)
	match shape:
		"flag":
			var pole := [p + Vector2(-4, 8) * k, p + Vector2(-4, -8) * k]
			var cloth := PackedVector2Array([p + Vector2(-4, -8) * k, p + Vector2(7, -5) * k, p + Vector2(4, -1.5) * k, p + Vector2(7, 2) * k, p + Vector2(-4, 1) * k])
			on.draw_line(pole[0], pole[1], dark, 3.4 * k)
			on.draw_colored_polygon(cloth, c)
			cloth.append(cloth[0])
			on.draw_polyline(cloth, dark, 1.0 * k, true)
			on.draw_line(pole[0], pole[1], Color(1, 1, 1, c.a), 1.6 * k)
			if emblem != "":
				Emblem.draw(on, emblem, p + Vector2(0.4, -3.4) * k, 2.9 * k, dark, 0.0)
		"help":
			on.draw_circle(p, 7.5 * k, dark)
			on.draw_circle(p, 6.2 * k, c)
			on.draw_rect(Rect2(p - Vector2(1.1, 4) * k, Vector2(2.2, 8) * k), Color(1, 1, 1, c.a))
			on.draw_rect(Rect2(p - Vector2(4, 1.1) * k, Vector2(8, 2.2) * k), Color(1, 1, 1, c.a))
		"foe":
			var t := PackedVector2Array([p + Vector2(0, -7) * k, p + Vector2(6, 5) * k, p + Vector2(-6, 5) * k])
			on.draw_colored_polygon(t, c)
			t.append(t[0])
			on.draw_polyline(t, dark, 1.4 * k, true)
		_:
			on.draw_circle(p, 4.6 * k, dark)
			on.draw_circle(p, 3.4 * k, c)
