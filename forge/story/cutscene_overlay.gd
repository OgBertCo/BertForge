class_name CutsceneOverlay
extends CanvasLayer
## What a cutscene draws over the picture: letterbox bars, the spoken line, a typed corner caption,
## a title card, the fade and flash layers and the "Esc skip" hint. The scene ticks it, so it
## pauses and slows down with everything else.

const BAR := 0.12                 # each bar's share of the screen height
const TYPE_CPS := 46.0
const CAPTION_CPS := 24.0

var bars := 0.0
var fade_a := 0.0
var line_typing := false
var _bars_to := 0.0
var _fade_from := 0.0
var _fade_to := 0.0
var _fade_t := 1.0
var _fade_len := 1.0
var _flash_a := 0.0
var _flash_len := 0.3
var _root: Control
var _top: ColorRect
var _bot: ColorRect
var _fade: ColorRect
var _flash: ColorRect
var _cover: ColorRect
var _name: Label
var _line: Label
var _more: Label
var _cap: Label
var _title: Label
var _sub: Label
var _hint: Label
var _chars := 0.0
var _line_on := false
var _cap_chars := 0.0
var _cap_t := 0.0
var _card_t := 0.0
var _card_len := 0.0


func _init() -> void:
	layer = 50


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiKit.theme()
	add_child(_root)
	_fade = _rect(Color(0, 0, 0, 0))
	_flash = _rect(Color(1, 1, 1, 0))
	_top = _rect(Color.BLACK)
	_bot = _rect(Color.BLACK)
	_cover = _rect(Color.BLACK)
	_cover.visible = false
	_name = _text(17, HORIZONTAL_ALIGNMENT_CENTER)
	_line = _text(roundi(24 * float(Game.settings.text_scale)), HORIZONTAL_ALIGNMENT_CENTER)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_more = _text(15, HORIZONTAL_ALIGNMENT_RIGHT)
	_more.modulate = Color(1, 1, 1, 0.55)
	_cap = _text(24, HORIZONTAL_ALIGNMENT_LEFT)
	_title = _text(64, HORIZONTAL_ALIGNMENT_CENTER)
	_sub = _text(24, HORIZONTAL_ALIGNMENT_CENTER)
	_hint = _text(15, HORIZONTAL_ALIGNMENT_RIGHT)
	_hint.modulate = Color(1, 1, 1, 0.45)
	_hint.visible = false
	for l: Label in [_name, _line, _more, _cap, _title, _sub]:
		l.text = "" if l != _more else l.text
		l.visible = false
	_layout()


func _rect(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(r)
	return r


func _text(size: int, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 7)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(l)
	return l


# ------------------------------------------------------------------ what the scene calls

func show_bars(on: bool, instant := false) -> void:
	_bars_to = 1.0 if on else 0.0
	if instant:
		bars = _bars_to


## Fades the whole picture: a = 1 is fully covered. With no time it happens at once, so a fade in on
## the same frame starts from full black.
func fade_to(a: float, time: float, col := Color.BLACK) -> void:
	_fade_from = fade_a
	_fade_to = a
	_fade_len = maxf(time, 0.001)
	_fade_t = 0.0
	if a > 0.0:
		_fade.color = Color(col, fade_a)
	if time <= 0.0:
		finish_fade(a)


## Ends a fade to `a` exactly there. A timed fade is still a frame short when its step is over, and
## whatever comes next would show through. Does nothing if another fade has taken over.
func finish_fade(a: float) -> void:
	if not is_equal_approx(a, _fade_to):
		return
	_fade_t = _fade_len
	fade_a = a
	_fade.color.a = a


## Black over everything until the scene has set up its first shot.
func cover(on: bool) -> void:
	_cover.visible = on


func flash(col := Color.WHITE, time := 0.3) -> void:
	_flash.color = Color(col, 1.0)
	_flash_a = 1.0
	_flash_len = maxf(time, 0.02)


func say(who: String, col: Color, text: String, wait_for_key := false) -> void:
	_name.text = who
	_name.add_theme_color_override("font_color", col.lightened(0.25))
	_line.text = text
	_line.visible_characters = 0
	_chars = 0.0
	_line_on = true
	line_typing = true
	_name.visible = who != ""
	_line.visible = true
	_more.set_meta("on", wait_for_key)
	_more.visible = false
	_layout()


func finish_typing() -> void:
	_line.visible_characters = -1
	line_typing = false
	_more.text = Keys.label("interact") + "  ▸"
	_more.visible = _more.get_meta("on", false) == true


func hide_line() -> void:
	_line_on = false
	line_typing = false
	_name.visible = false
	_line.visible = false
	_more.visible = false


## Typed top-left, like a place-and-time stamp.
func caption(text: String, time: float) -> void:
	_cap.text = text
	_cap.visible_characters = 0
	_cap_chars = 0.0
	_cap_t = time
	_cap.modulate.a = 1.0
	_cap.visible = text != ""


## A centred title card that fades in and out.
func title(text: String, sub: String, time: float, col := Color.WHITE) -> void:
	_title.text = text
	_title.add_theme_color_override("font_color", col)
	_sub.text = sub
	_card_len = maxf(time, 0.1)
	_card_t = _card_len
	_title.visible = true
	_sub.visible = sub != ""


func hint(on: bool) -> void:
	_hint.text = Keys.label("pause") + "  " + Lang.t("skip")
	_hint.visible = on


## The scene is over: everything but the bars and the fade goes at once, those two ease away.
func close(time := 0.45) -> void:
	hide_line()
	_cap.visible = false
	_title.visible = false
	_sub.visible = false
	_hint.visible = false
	show_bars(false)
	if fade_a > 0.0:
		fade_to(0.0, time)


func idle() -> bool:
	return bars <= 0.0 and fade_a <= 0.0 and _flash_a <= 0.0


# ------------------------------------------------------------------ per frame (ticked by the scene)

func advance(dt: float) -> void:
	bars = move_toward(bars, _bars_to, dt * 2.6)
	if _fade_t < _fade_len:
		_fade_t += dt
		fade_a = lerpf(_fade_from, _fade_to, minf(_fade_t / _fade_len, 1.0))
	_fade.color.a = fade_a
	_flash_a = maxf(_flash_a - dt / _flash_len, 0.0)
	_flash.color.a = _flash_a
	if _line_on and line_typing:
		_chars += dt * TYPE_CPS
		_line.visible_characters = int(_chars)
		if int(_chars) >= _line.get_total_character_count():
			finish_typing()
	if _cap.visible:
		_cap_chars += dt * CAPTION_CPS
		_cap.visible_characters = int(_cap_chars)
		if int(_cap_chars) >= _cap.get_total_character_count():
			_cap_t -= dt
			_cap.modulate.a = clampf(_cap_t / 0.5, 0.0, 1.0)
			if _cap_t <= 0.0:
				_cap.visible = false
	if _card_t > 0.0:
		_card_t -= dt
		var a := clampf(minf((_card_len - _card_t) / 0.5, _card_t / 0.5), 0.0, 1.0)
		_title.modulate.a = a
		_sub.modulate.a = a
		if _card_t <= 0.0:
			_title.visible = false
			_sub.visible = false
	_layout()


func _layout() -> void:
	var s := _root.get_viewport_rect().size
	var h := s.y * BAR
	var on := h * smoothstep(0.0, 1.0, bars)
	_put(_top, Rect2(0, on - h, s.x, h))
	_put(_bot, Rect2(0, s.y - on, s.x, h))
	var w := minf(s.x * 0.74, 1180.0)
	# the speaker and the spoken line sit together in the lower bar
	var lh := _line.get_combined_minimum_size().y
	var nh := 24.0 if _name.visible else 0.0
	var y := s.y - h + maxf((h - lh - nh) * 0.5, 2.0)
	_name.size = Vector2(w, 0)
	_name.position = Vector2((s.x - w) * 0.5, y - 2.0)
	_line.size = Vector2(w, 0)
	_line.position = Vector2((s.x - w) * 0.5, y + nh)
	_more.size = Vector2(200, 0)
	_more.position = Vector2(s.x - 230, s.y - h * 0.5 - 12.0)
	_cap.position = Vector2(56, h + 26)
	_title.size = Vector2(s.x, 0)
	_title.position = Vector2(0, s.y * 0.5 - 74.0)
	_sub.size = Vector2(s.x, 0)
	_sub.position = Vector2(0, s.y * 0.5 + 16.0)
	_hint.size = Vector2(200, 0)
	_hint.position = Vector2(s.x - 230, h * 0.5 - 12.0)


static func _put(c: Control, r: Rect2) -> void:
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.position = r.position
	c.size = r.size
