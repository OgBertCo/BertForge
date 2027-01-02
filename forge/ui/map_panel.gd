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


static func open(m: SeenMap, w: Wayfinder, who: Node3D) -> ModalPanel:
	var deck := Space.on_deck(who.global_position) and not (who is ForgePlayer and (who as ForgePlayer).ride.on)
	if w and m.data.meta.get("map", "") != "off" and not deck and Space.here.halls and not Space.here.halls.known.is_empty():
		return HallMap.open_for(Space.here.halls, w, who)
	if m.data.meta.get("map", "") == "off" or not deck:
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
		row.most = ROOM.x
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
	for k: Array in [[Lang.later("You"), "you", null], [Lang.later("Goal"), "goal", null], [Lang.later("Door"), "", SeenMap.DOOR], [Lang.later("Stairs"), "stairs", SeenMap.STAIRS], [Lang.later("Ladder"), "ladder", SeenMap.LADDER], [Lang.later("Elevator"), "lift", SeenMap.LIFT],
			[Lang.later("Platform"), "platform", SeenMap.DECK, "\""], [Lang.later("Switch"), "switch", SeenMap.SWITCH, ")"], [Lang.later("Zipline"), "rope", null, Zipline.CHAR], [Lang.later("Grapple point"), "hook", null, "hook"]]:
		if k.size() > 3 and (map.level.grapples.is_empty() if k[3] == "hook" else map.data.find_all(k[3]).is_empty()):
			continue
		var pair := UiKit.hbox(5)
		var dot := Control.new()
		dot.custom_minimum_size = Vector2(15, 15)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.draw.connect(func() -> void:
			if k[2] != null:
				dot.draw_rect(Rect2(Vector2.ZERO, dot.size), Color(k[2], 1.0))
			MapDraw.symbol(dot, k[1], dot.size * 0.5, 7.0))
		pair.add_child(dot)
		pair.add_child(UiKit.label(k[0], 14, UiKit.DIM))
		foot.add_child(pair)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(gap)
	foot.add_child(UiKit.button(Lang.t("Close  [%s]", Keys.label("map" if not Keys.using_pad else "pause")), close))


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
		_px = clampf(minf(ROOM.x / (r.size.x + 2), ROOM.y / (r.size.y + 2)), 1.0, 22.0)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if _px >= 3.0 else CanvasItem.TEXTURE_FILTER_LINEAR
		_at = Transform2D(0.0, Vector2.ONE * _px, 0.0, ROOM * 0.5 - (Vector2(r.position) + Vector2(r.size) * 0.5) * _px)
		queue_redraw()

	func _draw() -> void:
		var m := panel.map
		var f := panel.floor_
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
		MapDraw.level(self, m, f, _at)
		MapDraw.places(self, m, f, _at)
		if HUD.current:
			MapDraw.shapes(self, HUD.current.rings, _at, 1.6, Rect2(Vector2.ZERO, size))
		var font := get_theme_default_font()
		var big := 15 if _px >= 2.0 else 12            # a lot of places on a small plan
		var taken: Array[Rect2] = []
		for a: Dictionary in m.data.meta.get("areas", []):
			var known: bool = m.whole or (m.level.areas != null and m.level.areas.visited.has(str(a.id)))
			if not known or str(a.get("name", "")) == "" or not int(a.get("storey", -1)) in [-1, f]:
				continue
			var p := _at * (Vector2(SeenMap.area_rect(a).position) + Vector2(SeenMap.area_rect(a).size) * 0.5)
			var name_ := Lang.t(str(a.name))
			var w := font.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
			p.x = clampf(p.x - w * 0.5, 4.0, maxf(size.x - w - 4.0, 4.0))
			var spot := Rect2(p + Vector2(0, 5 - big), Vector2(w, big + 3))
			for step: float in [0.0, big + 3.0, -big - 3.0, big * 2.0 + 6.0]:          # one name isn't written over another
				if not taken.any(func(o: Rect2) -> bool: return o.intersects(Rect2(spot.position + Vector2(0, step), spot.size))):
					p.y += step
					spot.position.y += step
					break
			taken.append(spot)
			draw_string_outline(font, p + Vector2(0, 5), name_, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 5, Color(0, 0, 0, 0.85))
			draw_string(font, p + Vector2(0, 5), name_, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(1, 1, 1, 0.85))
		if is_instance_valid(panel.me):
			MapDraw.marks(self, m, f, _at, panel.way, panel.me, clampf(_px / 6.0, 1.0, 1.8))
