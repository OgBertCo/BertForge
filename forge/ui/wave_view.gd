class_name WaveView
extends Control
## In a game of waves (BERT-FORGE §7.14): which wave it is, in strokes like on a prison wall up to ten and in figures after
## that, the sign of what's different about it, and the power-ups that are running, with the seconds they have left.

const INK := Color(0.86, 0.2, 0.17)

var scene: MissionScene
var _was := 0
var _new := 0.0                  # it's just gone up


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_new = maxf(_new - delta * 0.7, 0.0)
	if scene.director and scene.director.wave != _was:
		_was = scene.director.wave
		_new = 1.0
	queue_redraw()


func _draw() -> void:
	if scene.director == null or scene.director.wave <= 0 or scene.director.finished:
		return
	var n := scene.director.wave
	var quiet := scene.director.round_id == "" and scene.in_pause()
	var c := INK.lerp(Color(1.0, 0.92, 0.8), _new)
	c.a = 0.55 if quiet else 1.0
	var at := Vector2(28, size.y - 172)
	var f := get_theme_default_font()
	var x := at.x
	if n <= 10:
		for g in ceili(n / 5.0):
			var many := mini(n - g * 5, 5)
			for i in mini(many, 4):
				_stroke(Vector2(x + i * 13, at.y - 44), Vector2(x + i * 13 + 3 * sin(i * 2.1 + g), at.y), c)
			if many == 5:
				_stroke(Vector2(x - 8, at.y - 10), Vector2(x + 48, at.y - 34), c)
			x += 68 if many >= 4 else many * 13 + 10
	else:
		var t := str(n)
		draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 54, 10, Color(0, 0, 0, 0.75 * c.a))
		draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 54, c)
		x += f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 54).x + 14
	var r := WaveRounds.row(scene.director.round_id)
	if not r.is_empty():
		var what := Lang.t(str(r.get("name", ""))).to_upper()
		draw_string_outline(f, Vector2(x + 4, at.y - 14), what, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 6, Color(0, 0, 0, 0.8))
		draw_string(f, Vector2(x + 4, at.y - 14), what, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiKit.WARN)
	_boons(f)


func _stroke(a: Vector2, b: Vector2, c: Color) -> void:
	draw_line(a, b, Color(0, 0, 0, 0.7 * c.a), 9.0, true)
	draw_line(a, b, c, 5.0, true)


## In the middle at the bottom: a medal for each, and a ring round it that runs out.
func _boons(f: Font) -> void:
	if scene.boons == null or scene.boons.on.is_empty():
		return
	var ids := scene.boons.on.keys()
	var x := size.x * 0.5 - (ids.size() - 1) * 38.0
	for id: String in ids:
		var row := WaveBoons.row(id)
		var left: float = scene.boons.on[id]
		var c := WaveBoons.color(id)
		var at := Vector2(x, size.y - 176)
		x += 76.0
		if left < 5.0 and fmod(left, 0.5) < 0.16:
			continue
		draw_circle(at, 27.0, Color(0, 0, 0, 0.62), true, -1.0, true)
		draw_arc(at, 25.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(left / maxf(float(row.get("time", 1.0)), 0.1), 0.0, 1.0), 40, c, 5.0, true)
		var g := str(row.get("glyph", "?"))
		var w := f.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(f, at + Vector2(-w * 0.5, 8), g, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, c.lightened(0.35))
		var s := str(ceili(left))
		var sw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string_outline(f, at + Vector2(-sw * 0.5, 44), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0, 0, 0, 0.8))
		draw_string(f, at + Vector2(-sw * 0.5, 44), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiKit.TEXT)
