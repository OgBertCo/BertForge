class_name AbilityIcon
extends RefCounted
## Finds an ability's picture (BERT-FORGE §13.1): <ICON_DIR><ability>.png, or <ability>_drawn.png for a
## character in Chibi no Americano. A missing drawn one falls back to the other; null means the slot
## shows the row's "glyph" letters instead.

const PAPER := Color("#f3e3c3")
const INK := Color("#1d1216")

static var _cache := {}


static func texture(ability: String, drawn := false) -> Texture2D:
	var key := ability + ("_drawn" if drawn else "")
	if not _cache.has(key):
		var path := Registry.ability_icon_dir + key + ".png"
		_cache[key] = load(path) if Registry.ability_icon_dir != "" and ResourceLoader.exists(path) else null
	var t: Texture2D = _cache[key]
	return texture(ability) if t == null and drawn else t


## Is this character one of the drawn ones?
static func is_drawn(profile: Dictionary) -> bool:
	return Registry.bodies.has(str(profile.get("body", "")))


## The card an icon sits on: dark glass, or paper with an ink border and a wash of the ability's colour.
static func card(on: CanvasItem, r: Rect2, color: Color, drawn: bool, empty := false) -> void:
	var b := StyleBoxFlat.new()
	b.set_corner_radius_all(6)
	if drawn:
		b.bg_color = Color(PAPER, 0.35) if empty else PAPER
		b.border_color = Color(INK, 0.45) if empty else INK
		b.set_border_width_all(3)
	else:
		b.bg_color = Color(0.06, 0.05, 0.10, 0.45 if empty else 0.85)
		b.border_color = Color(1, 1, 1, 0.12) if empty else Color(color.darkened(0.35), 0.9)
		b.set_border_width_all(2)
	on.draw_style_box(b, r)
	if drawn and not empty:
		on.draw_circle(r.get_center(), r.size.x * 0.38, PAPER.lerp(color, 0.45))


## A row of cards with the names under them, for menus.
class Row:
	extends HBoxContainer

	func show_for(profile: Dictionary) -> void:
		for c in get_children():
			remove_child(c)           # at once, or both sets count for how wide this is
			c.queue_free()
		for a in profile.get("abilities", []):
			if str(a) != "":
				add_child(Card.make(str(a), AbilityIcon.is_drawn(profile)))


class Card:
	extends Control
	var ability := ""
	var drawn := false

	static func make(id: String, in_ink: bool) -> Card:
		var c := Card.new()
		c.ability = id
		c.drawn = in_ink
		c.custom_minimum_size = Vector2(112, 66 + ThemeDB.fallback_font.get_multiline_string_size(c.title(), HORIZONTAL_ALIGNMENT_CENTER, 112, 13, 2).y)
		return c

	func title() -> String:
		return Lang.t(str(Registry.ability(ability).get("name", ability)))

	func _draw() -> void:
		var row: Dictionary = Registry.ability(ability)
		var col := Color(row.get("color", "#3de0ff"))
		var r := Rect2(size.x * 0.5 - 30, 0, 60, 60)
		AbilityIcon.card(self, r, col, drawn)
		var t := AbilityIcon.texture(ability, drawn)
		var font := get_theme_default_font()
		if t:
			draw_texture_rect(t, r.grow(-6), false)
		else:
			draw_string(font, r.position + Vector2(0, 40), str(row.get("glyph", "?")), HORIZONTAL_ALIGNMENT_CENTER, 60, 22, col)
		draw_multiline_string(font, Vector2(0, 78), title(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, 2, UiKit.TEXT)
