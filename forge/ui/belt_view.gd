class_name BeltView
extends Control
## The item bar in the corner (BERT-FORGE §6.12): what's in each of its places, how good it is, and how much of it is left.
## The one in hand stands higher. In the middle of the screen: how long until what they're using works.

const CARD := Vector2(66, 58)
const GAP := 6.0
const LIFT := 8.0

var hud: HUD


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func wide(places: int) -> float:
	return places * (CARD.x + GAP) - GAP


func _draw() -> void:
	var p := hud.player
	if p == null or p.weapons == null or p.weapons.belt == null:
		return
	var w := p.weapons
	var b := w.belt
	var drawn := AbilityIcon.is_drawn(p.profile)
	for i in b.slots.size():
		var key := b.slots[i]
		var held := key != "" and key == w.right
		var r := Rect2(Vector2(i * (CARD.x + GAP), LIFT - (LIFT if held else 0.0)), CARD)
		if key == "":
			AbilityIcon.card(self, r, Color.WHITE, drawn, true)
			continue
		var aid := Belt.is_aid(key)
		var tier := Tiers.of(key)
		var col := Palette.of("hp" if float(Belt.aid(key).get("hp", 0.0)) > 0.0 else "armor") if aid else Tiers.color(tier)
		_card(r, col, drawn, held)
		var icon := ItemIcon.texture(key, drawn or AmericanoLook.active)
		if icon:
			var at := r.grow(-5)
			var k := minf(at.size.x / icon.get_width(), at.size.y / icon.get_height())
			var sz := icon.get_size() * k
			draw_texture_rect(icon, Rect2(at.get_center() - sz * 0.5, sz), false, Color(1, 1, 1, 1.0 if held else 0.85))
		else:
			_text(r.get_center() + Vector2(0, 7), str(w.def_of(key).get("name", "?")).substr(0, 3), 18, Color.WHITE, 0.5)
		if tier != "":
			_text(r.position + Vector2(6, 16), Tiers.letter(tier), 14, col.lightened(0.3))
		var n := "x%d" % int(b.count.get(key, 0)) if aid else ("%d" % int(w.mags.get(key + "|r", 0)) if str(w.def_of(key).get("ammo", "")) != "" else "")
		_text(r.end - Vector2(5, 6), n, 14, UiKit.GOLD if aid else Color.WHITE, 1.0)
		if int(w.owned.get(key, 0)) > 1:
			_text(Vector2(r.end.x - 5, r.position.y + 16), "x2", 13, UiKit.GOLD, 1.0)


func _card(r: Rect2, col: Color, drawn: bool, held: bool) -> void:
	var s := StyleBoxFlat.new()
	s.set_corner_radius_all(6)
	s.bg_color = (AbilityIcon.PAPER.lerp(col, 0.4) if drawn else Color(col.darkened(0.5).lerp(Color(0.45, 0.47, 0.52), 0.35), 0.86))
	s.border_color = Color.WHITE if held else (AbilityIcon.INK if drawn else Color(col, 0.75))
	s.set_border_width_all(3 if held or drawn else 2)
	draw_style_box(s, r)
	draw_rect(Rect2(r.position + Vector2(4, r.size.y - 5), Vector2(r.size.x - 8, 2.5)), col)


## `side`: 0 it starts there, 0.5 it's in the middle of it, 1 it ends there.
func _text(at: Vector2, t: String, px: int, c: Color, side := 0.0) -> void:
	var font := get_theme_default_font()
	at.x -= font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * side
	draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0, 0, 0, 0.85))
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
