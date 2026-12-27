class_name MapPanel
extends ModalPanel
## The big map (BERT-FORGE §13.8): one storey at a time, as far as the player has seen it, with the names of the
## areas they've been in and whatever they know of where to go.

const ROOM := Vector2(900, 500)

var map: SeenMap
var way: Wayfinder
var me: Node3D
var floor_ := 0
var _paper: Paper


static func open(m: SeenMap, w: Wayfinder, who: Node3D) -> MapPanel:
	if m.data.meta.get("map", "") == "off":
		HUD.toast("There's no map of this place", UiKit.DIM)
		return null
	var p := MapPanel.new()
	p.map = m
	p.way = w
	p.me = who
	p.floor_ = m.data.plan_at(who.global_position)
	var root := ModalPanel.scene_root()
	if root:
		root.add_child(p)
	return p


func _build(root: Control) -> void:
	super(root)
	title(str(map.data.meta.get("name", "Map")))
	var seen: Array = range(map.data.floors()).filter(func(f: int) -> bool: return f == floor_ or map.extent(f).has_area())
	if seen.size() > 1:
		var row := TabRow.new("Floor")
		for f: int in seen:
			row.add(str(f), map.data.storey_title(f))
		row.mark(str(floor_))
		row.turned.connect(func(id: String) -> void:
			floor_ = int(id)
			_paper.fit())
		body.add_child(row)
	_paper = Paper.new()
	_paper.panel = self
	_paper.custom_minimum_size = ROOM
	body.add_child(_paper)
	_paper.fit()
	var foot := UiKit.hbox(16)
	body.add_child(foot)
	for k: Array in [["You", MapDraw.ME], ["Goal", MapDraw.GOAL], ["Door", SeenMap.DOOR], ["Stairs", SeenMap.STAIRS], ["Ladder", SeenMap.LADDER], ["Elevator", SeenMap.LIFT], ["Platform", SeenMap.DECK, "\""], ["Switch", SeenMap.SWITCH, ")"],
			["Zipline", SeenMap.ROPE, Zipline.CHAR], ["Grapple point", SeenMap.ROPE, "hook"]]:
		if k.size() > 2 and (map.level.grapples.is_empty() if k[2] == "hook" else map.data.find_all(k[2]).is_empty()):
			continue
		var pair := UiKit.hbox(5)
		var dot := ColorRect.new()
		dot.color = Color(k[1], 1.0)
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pair.add_child(dot)
		pair.add_child(UiKit.label(k[0], 14, UiKit.DIM))
		foot.add_child(pair)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(gap)
	foot.add_child(UiKit.button("Close  [%s]" % Keys.label("map" if not Keys.using_pad else "pause"), close))


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("map"):
		get_viewport().set_input_as_handled()
		close()
		return
	super(e)


class Paper:
	extends Control
	var panel: MapPanel
	var _at := Transform2D.IDENTITY
	var _px := 6.0

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		clip_contents = true

	## As large as it goes, with what's been seen in the middle.
	func fit() -> void:
		var r := panel.map.extent(panel.floor_)
		if not r.has_area():
			r = Rect2i(0, 0, panel.map.data.width, panel.map.data.height)
		_px = clampf(minf(ROOM.x / (r.size.x + 2), ROOM.y / (r.size.y + 2)), 2.0, 22.0)
		_at = Transform2D(0.0, Vector2.ONE * _px, 0.0, ROOM * 0.5 - (Vector2(r.position) + Vector2(r.size) * 0.5) * _px)
		queue_redraw()

	func _draw() -> void:
		var m := panel.map
		var f := panel.floor_
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
		MapDraw.level(self, m, f, _at)
		if HUD.current:
			MapDraw.shapes(self, HUD.current.rings, _at, 1.6, Rect2(Vector2.ZERO, size))
		var font := get_theme_default_font()
		for a: Dictionary in m.data.meta.get("areas", []):
			var known: bool = m.whole or (m.level.areas != null and m.level.areas.visited.has(str(a.id)))
			if not known or str(a.get("name", "")) == "" or not int(a.get("storey", -1)) in [-1, f]:
				continue
			var p := _at * (Vector2(SeenMap.area_rect(a).position) + Vector2(SeenMap.area_rect(a).size) * 0.5)
			var w := font.get_string_size(str(a.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_string_outline(font, p + Vector2(-w * 0.5, 5), str(a.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0, 0, 0, 0.85))
			draw_string(font, p + Vector2(-w * 0.5, 5), str(a.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.85))
		if is_instance_valid(panel.me):
			MapDraw.marks(self, m, f, _at, panel.way, panel.me, clampf(_px / 6.0, 1.0, 1.8))
