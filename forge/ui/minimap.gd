class_name Minimap
extends Control
## The small map in the corner of the HUD (BERT-FORGE §13.8). The player chooses what's on it ("minimap",
## "map_enemies", "map_turns"); a level can do without ("map": "off").

const PX := 5.0                    # pixels to a cell
const PX_WIDE := 3.2               # and on a big level (GridLevel.wide)

var hud: HUD


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


## What a player's setting comes to in a level: "off", "seen" or "whole".
static func kind(d: LevelData) -> String:
	var wish := str(Game.settings.get("minimap", "seen"))
	var may := str(d.meta.get("map", ""))
	if may == "off" or wish == "off":
		return "off"
	return may if may in ["seen", "whole"] else wish


func _draw() -> void:
	var p: Node3D = hud.watching if is_instance_valid(hud.watching) else hud.player
	var m := hud.map
	if p == null or m == null or not is_instance_valid(p) or not is_instance_valid(m.level):
		return
	var f := m.data.plan_at(p.global_position)
	var box := Rect2(Vector2.ZERO, size)
	draw_rect(box, Color(0, 0, 0, 0.5))
	var turn := 0.0
	if Game.settings.get("map_turns", false) == true:
		var fwd := -p.global_basis.z
		turn = -atan2(fwd.x, -fwd.z)
	var at := Transform2D(turn, Vector2.ONE * (PX_WIDE if m.level.wide() else PX), 0.0, Vector2.ZERO)
	at.origin = size * 0.5 - at.basis_xform(MapDraw.cell_of(p.global_position))
	MapDraw.level(self, m, f, at)
	MapDraw.shapes(self, hud.rings, at, 1.0, box)
	MapDraw.marks(self, m, f, at, hud.way, p, 1.0, box)
	if turn != 0.0:                 # which way is north
		var n := size * 0.5 + Vector2(sin(turn), -cos(turn)) * (size.x * 0.5 - 9.0)
		draw_string_outline(get_theme_default_font(), n + Vector2(-4, 5), Lang.c("compass", "N"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color.BLACK)
		draw_string(get_theme_default_font(), n + Vector2(-4, 5), Lang.c("compass", "N"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.8))
	draw_rect(box, Color(1, 1, 1, 0.2), false, 1.0)
