class_name LoadingView
extends CanvasLayer
## What's on the screen while a big level loads (BERT-FORGE §13.1): its name and its plan. Building one takes seconds in
## which nothing can move, so it's a picture that stands still. Game.goto() puts it up, and it goes by itself.

const BIG := 100                   # cells on a side: below that it's over before anybody could read it
const COLORS := {"#": SeenMap.WALL, "=": Color(0.62, 0.64, 0.68), ".": Color(0.42, 0.45, 0.53), "'": SeenMap.SHALLOW, "/": SeenMap.DEEP}
const OPEN := Color(0.17, 0.21, 0.22)

var _was: Node
var _seen := 0


## The picture for what a scene is about to be given, null if the level isn't big or there is no screen.
static func over(p: Dictionary) -> LoadingView:
	if Game.no_screen:
		return null
	var d: LevelData = p.get("level_data")
	var path := str(p.get("level", ""))
	if d == null:
		var f := FileAccess.open(path, FileAccess.READ) if path != "" else null
		if f == null or f.get_length() < BIG * BIG:
			return null
		d = LevelData.load_file(path)
	if d == null or maxi(d.width, d.height) < BIG:
		return null
	var v := LoadingView.new()
	v._build(d, str(ArenaMatch.MODES.get(p.get("mode", ""), {}).get("name", "")))
	return v


## Its ground floor, a point to a cell.
static func plan(d: LevelData) -> Image:
	var img := Image.create_empty(d.width, d.height, false, Image.FORMAT_RGBA8)
	img.fill(OPEN)
	var f := d.street()
	var land := Land.of(d) if f == 0 else null
	for y in d.height:
		var row: String = d.storeys[f][y]
		for x in d.width:
			var c := row[x]
			if c != "," and COLORS.has(c):
				img.set_pixel(x, y, COLORS[c])
			elif land:
				img.set_pixel(x, y, land.on_map(x, y))
	img.generate_mipmaps()
	return img


func _build(d: LevelData, what: String) -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	var back := ColorRect.new()
	back.color = UiKit.BG
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	mid.theme = UiKit.theme()
	add_child(mid)
	var col := UiKit.vbox(10)
	mid.add_child(col)
	var name_ := UiKit.label(str(d.meta.get("name", "")), 34)
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(name_)
	var pic := TextureRect.new()
	pic.texture = ImageTexture.create_from_image(plan(d))
	pic.custom_minimum_size = Vector2(440, 440)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	col.add_child(pic)
	var foot := UiKit.label((Lang.t(what) + "  ·  " if what != "" else "") + Lang.t("Loading, this takes a few seconds"), 16, UiKit.DIM)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(foot)


func _enter_tree() -> void:
	_was = get_tree().current_scene


## Gone once the next scene has drawn itself.
func _process(_delta: float) -> void:
	var now := get_tree().current_scene
	if now != null and now != _was:
		_seen += 1
		if _seen > 2:
			queue_free()
