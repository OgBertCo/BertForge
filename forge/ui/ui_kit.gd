class_name UiKit
extends RefCounted
## Shared colours, styles and widget helpers so every game restyles in one place (§13.1). The colours that mean something
## come from Palette, so that they can be others for players who can't tell some apart (§13.13).

const BG := Color("#0b0d12")
const PANEL := Color(0.06, 0.07, 0.1, 0.92)
const PANEL_LIGHT := Color(0.12, 0.13, 0.18, 0.95)
const LINE := Color(0.25, 0.27, 0.36)
const TEXT := Color("#e8ecf4")
const DIM := Color("#8a93a6")
static var ACCENT: Color:
	get: return Palette.of("accent")
static var ACCENT2: Color:
	get: return Palette.of("accent2")
static var GOLD: Color:
	get: return Palette.of("gold")
static var DANGER: Color:
	get: return Palette.of("danger")
static var OK: Color:
	get: return Palette.of("good")
static var WARN: Color:
	get: return Palette.of("warn")

static var _theme: Theme


## The theme is made anew when it's next asked for: its colours are others now.
static func forget() -> void:
	_theme = null


static func style(bg: Color, border := Color(0, 0, 0, 0), radius := 4, border_w := 0, pad := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	return s


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 16
	t.set_stylebox("normal", "Button", style(Color(0.14, 0.15, 0.21), LINE, 4, 1))
	t.set_stylebox("hover", "Button", style(Color(0.18, 0.2, 0.28), ACCENT, 4, 1))
	t.set_stylebox("pressed", "Button", style(Color(0.08, 0.3, 0.38), ACCENT, 4, 1))
	t.set_stylebox("focus", "Button", style(Color(0, 0, 0, 0), ACCENT, 4, 1))
	t.set_stylebox("disabled", "Button", style(Color(0.1, 0.1, 0.13), Color(0.18, 0.18, 0.22), 4, 1))
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", ACCENT)
	t.set_color("font_disabled_color", "Button", DIM)
	t.set_stylebox("panel", "Panel", style(PANEL, LINE, 6, 1))
	t.set_stylebox("panel", "PanelContainer", style(PANEL, LINE, 6, 1, 12))
	t.set_stylebox("normal", "LineEdit", style(Color(0.04, 0.05, 0.07), LINE, 3, 1))
	t.set_stylebox("focus", "LineEdit", style(Color(0.04, 0.05, 0.07), ACCENT, 3, 1))
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("normal", "OptionButton", style(Color(0.14, 0.15, 0.21), LINE, 4, 1))
	t.set_stylebox("hover", "OptionButton", style(Color(0.18, 0.2, 0.28), ACCENT, 4, 1))
	t.set_stylebox("pressed", "OptionButton", style(Color(0.08, 0.3, 0.38), ACCENT, 4, 1))
	t.set_stylebox("panel", "PopupMenu", style(PANEL_LIGHT, LINE, 4, 1))
	t.set_stylebox("panel", "TooltipPanel", style(PANEL_LIGHT, ACCENT, 3, 1))
	t.set_stylebox("normal", "TextEdit", style(Color(0.04, 0.05, 0.07), LINE, 3, 1))
	t.set_stylebox("background", "ProgressBar", style(Color(0, 0, 0, 0.6), Color(0, 0, 0, 0), 2, 0, 0))
	t.set_stylebox("fill", "ProgressBar", style(ACCENT, Color(0, 0, 0, 0), 2, 0, 0))
	t.set_stylebox("panel", "TabContainer", style(PANEL, LINE, 4, 1))
	_theme = t
	return t


static func label(text: String, size := 16, color := TEXT) -> Label:
	var l := Label.new()
	l.text = Lang.open(text)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func button(text: String, cb: Callable, min_w := 0.0) -> Button:
	var b := Button.new()
	b.text = Lang.open(text)
	b.focus_mode = Control.FOCUS_NONE
	if min_w > 0.0:
		b.custom_minimum_size.x = min_w
	b.pressed.connect(func() -> void:
		Sfx.ui()
		cb.call())
	b.mouse_entered.connect(func() -> void: Sfx.ui("ui_hover"))
	return b


static func panel(min_size := Vector2.ZERO) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = min_size
	p.theme = theme()
	return p


static func vbox(sep := 6) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep := 6) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func bar(color: Color, w := 220.0, h := 10.0) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.custom_minimum_size = Vector2(w, h)
	p.add_theme_stylebox_override("fill", style(color, Color(0, 0, 0, 0), 2, 0, 0))
	p.add_theme_stylebox_override("background", style(Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.15), 2, 1, 0))
	return p


## A full-rect Control root with the shared theme, for a CanvasLayer.
static func root(parent: Node, layer := 10) -> Control:
	var cl := CanvasLayer.new()
	cl.layer = layer
	parent.add_child(cl)
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.theme = theme()
	cl.add_child(c)
	return c
