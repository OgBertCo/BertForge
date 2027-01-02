class_name VehicleView
extends Control
## What somebody in a vehicle wants to know about it (BERT-FORGE §4.14): how fast it goes, how much it can still take, and
## who has which place in it. It stands where the ammunition is while they drive, and above that when they can shoot.

const SIZE := Vector2(280, 92)

var hud: HUD
var _shown := 0.0                  # the number doesn't flicker


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE


func vehicle() -> Vehicle:
	var p := hud.player
	return p.ride.on if is_instance_valid(p) and p.ride and is_instance_valid(p.ride.on) and not p.ride.on is Exoframe else null


## Every frame: is there something to show, and where. `floor_`: how far above the lower edge there's room.
func follow(real: float, floor_: float) -> void:
	var v := vehicle()
	visible = v != null and hud.watching == null
	if v == null:
		_shown = 0.0
		return
	position = hud.root.size + Vector2(-20 - SIZE.x, -floor_ - SIZE.y)
	_shown = lerpf(_shown, absf(v.speed) * 3.6, 1.0 - exp(-9.0 * real))
	queue_redraw()


## [what's the matter, its colour]: words too, not the colour alone.
static func state(v: Vehicle) -> Array:
	var left := v.hp / v.max_hp()
	if left < Vehicle.BURNS:
		return [Lang.t("ON FIRE, GET OUT"), Palette.of("danger")]
	if left < Vehicle.SMOKES:
		return [Lang.t("Badly damaged"), Palette.of("warn")]
	return ["", Palette.of("good")]


func _draw() -> void:
	var v := vehicle()
	if v == null:
		return
	var what := state(v)
	_text(Vector2(SIZE.x, 40), Lang.t("%d km/h", roundi(_shown)), 40, UiKit.TEXT)
	var x := SIZE.x - _text(Vector2(SIZE.x, 62), v.title(), 17, UiKit.ACCENT) - 14.0
	for i in range(v.riders.size() - 1, -1, -1):              # the places: a ring for a free one
		var at := Vector2(x - 5.0, 56.0)
		var who := v.rider(i)
		draw_circle(at, 6.5, Color(0, 0, 0, 0.7))
		if who:
			draw_circle(at, 4.5, UiKit.GOLD if who == hud.player else UiKit.TEXT)
		else:
			draw_arc(at, 4.0, 0, TAU, 16, UiKit.DIM, 1.5, true)
		x -= 17.0
	var bar := Rect2(SIZE.x - 200.0, 72, 200, 9)
	draw_rect(bar.grow(2), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(v.hp / v.max_hp(), 0.0, 1.0), bar.size.y)), what[1])
	if what[0] != "" and (v.hp / v.max_hp() > Vehicle.BURNS or fmod(Time.get_ticks_msec() * 0.001, 0.6) < 0.42):
		_text(Vector2(SIZE.x, 2), what[0], 15, what[1])


## Ends at `at`. Says how wide it was.
func _text(at: Vector2, t: String, px: int, c: Color) -> float:
	var font := get_theme_default_font()
	var wide := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	at.x -= wide
	draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0, 0, 0, 0.8))
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
	return wide
