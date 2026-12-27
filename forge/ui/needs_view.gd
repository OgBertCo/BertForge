class_name NeedsView
extends Control
## Warmth, food and water over the health bar (BERT-FORGE §7.15): a small picture each, and a ring round it that empties.
## They stay in the background while all is well, and speak up when it isn't. Warmth says how warm it is, too.

const R := 15.0
const GAP := 84.0
const COLD := Color("#8fd0ff")
const WARM := Color("#ff9a4a")
const FOOD := Color("#f2b84b")
const WATER := Color("#58c4ee")

var who: Survival
var _t := 0.0
var _show := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(260, 38)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func follow(p: ForgePlayer, delta: float) -> void:
	who = p.survival if p else null
	visible = who != null and who.on and Survival.how() > 0.0 and not p.dead
	if visible:
		_t += delta
		queue_redraw()


func _draw() -> void:
	var x := R + 3.0
	if who.has("warmth"):
		var w := who.warmth
		var c := COLD if w < 0.0 else WARM
		_ring(x, absf(w) / 100.0, c, who.stage("warmth"), true)
		_picture("cold" if who.feels < 5.0 or w < -20.0 else "warm", Vector2(x, R + 3.0), c if absf(w) > 20.0 or who.fire > 5.0 else UiKit.TEXT)
		var font := get_theme_default_font()
		var says := "%d°" % roundi(who.feels)
		draw_string_outline(font, Vector2(x + R + 5.0, R + 9.0), says, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color.BLACK)
		draw_string(font, Vector2(x + R + 5.0, R + 9.0), says, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiKit.TEXT)
		x += GAP
	if who.has("food"):
		_ring(x, who.food / 100.0, FOOD, who.stage("food"), false)
		_picture("food", Vector2(x, R + 3.0), FOOD)
		x += GAP * 0.52
	if who.has("water"):
		_ring(x, who.water / 100.0, WATER, who.stage("water"), false)
		_picture("water", Vector2(x, R + 3.0), WATER)


## `two_way`: 0 is best, so it fills up as things get worse.
func _ring(x: float, k: float, c: Color, stage: int, two_way: bool) -> void:
	var at := Vector2(x, R + 3.0)
	draw_circle(at, R + 2.0, Color(0, 0, 0, 0.55))
	var bad := absi(stage)
	var col := c if bad == 0 else c.lerp(UiKit.DANGER, 0.5 + 0.5 * sin(_t * (5.0 if bad == 1 else 11.0)))
	draw_arc(at, R, 0.0, TAU, 32, Color(1, 1, 1, 0.13), 3.0, true)
	if k > 0.01:
		draw_arc(at, R, -PI / 2.0, -PI / 2.0 + TAU * clampf(k, 0.0, 1.0), 32, Color(col, 1.0 if bad > 0 or two_way and k > 0.2 else 0.75), 3.0, true)


## Small shapes on an 11 x 11 grid, so they need no font and no file.
const PICTURES := {
	"cold": [".....#.....", "..#..#..#..", "...#.#.#...", "....###....", ".#..###..#.", "###########", ".#..###..#.", "....###....", "...#.#.#...", "..#..#..#..", ".....#....."],
	"warm": [".....#.....", "....##.....", "....###....", "...####.#..", "..#####.##.", "..########.", ".#########.", ".####.####.", ".###...###.", "..##...##..", "...#####..."],
	"food": ["...........", ".......##..", "......####.", ".....#####.", "....######.", "...######..", "...#####...", "..####.....", ".###.......", ".##........", "..........."],
	"water": [".....#.....", "....###....", "....###....", "...#####...", "..#######..", "..#######..", ".#########.", ".##.######.", ".##..#####.", "..#######..", "...#####..."],
}


func _picture(what: String, at: Vector2, c: Color) -> void:
	var px := 1.6
	var o := (at - Vector2.ONE * px * 5.5).round()
	for y in 11:
		var row: String = PICTURES[what][y]
		var from := -1
		for x in 12:
			var there := x < 11 and row[x] == "#"
			if there and from < 0:
				from = x
			elif not there and from >= 0:
				draw_rect(Rect2(o + Vector2(from, y) * px, Vector2((x - from) * px, px + 0.2)), c)
				from = -1
