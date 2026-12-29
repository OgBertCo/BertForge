class_name FacingDial
extends Control
## A small compass for the editor's side panel: N at the top (-z, the top of the map), an arrow
## pointing the way the brush or selection faces. `degrees` is clockwise from north.

var degrees := 0.0:
	set(v):
		degrees = v
		queue_redraw()
var color := Color(0.4, 1.0, 0.6)


func _init() -> void:
	custom_minimum_size = Vector2(64, 64)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 2.0
	draw_circle(c, r, Color(0.08, 0.09, 0.12))
	draw_arc(c, r, 0.0, TAU, 40, Color(0.45, 0.5, 0.6), 1.5, true)
	var font := get_theme_default_font()
	var fs := 10
	for i in 4:
		var way := i * PI / 2.0
		var dir := Vector2(sin(way), -cos(way))
		var t: String = ["N", "E", "S", "W"][i]
		var ts := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(font, c + dir * (r - 7.0) - Vector2(ts.x * 0.5, -ts.y * 0.3), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			Color(0.9, 0.9, 1.0) if i == 0 else Color(0.55, 0.6, 0.7))
	var a := deg_to_rad(degrees)
	var f := Vector2(sin(a), -cos(a))
	var side := Vector2(-f.y, f.x)
	var tip := c + f * (r - 14.0)
	var tail := c - f * (r - 18.0)
	draw_line(tail, tip - f * 6.0, color, 3.0, true)
	draw_colored_polygon(PackedVector2Array([tip, tip - f * 11.0 + side * 7.0, tip - f * 11.0 - side * 7.0]), color)
