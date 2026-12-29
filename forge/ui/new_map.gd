class_name NewMap
extends ModalPanel
## Has a map made for a battle royale (Wilds, BERT-FORGE §10.17): how many it's for, in which art style, how hilly and of
## what country, with a picture of it before anybody has to decide. From the menu's match rows and the level editor.

const PICTURE := 340.0

static var _last := {"players": 30, "style": "voxel", "relief": "mountains", "biomes": []}         # what they chose the last time

var done: Callable                 # gets the LevelData
var yes := "Make it"
var _o := {}
var _name: LineEdit
var _seed: LineEdit
var _picture: TextureRect
var _about: Label
var _go: Button
var _map: LevelData                # as good as made
var _making := -1                  # the worker's task
var _made := []                    # what it hands back: [LevelData, Image]
var _stale := true
var _named := false                # they typed a name of their own


static func open(on_done: Callable, yes_text := "Make it") -> NewMap:
	var m := NewMap.new()
	m.done = on_done
	m.yes = yes_text
	var root := ModalPanel.scene_root()
	if root:
		root.add_child(m)
	return m


func _init() -> void:
	super()
	_o = _last.duplicate(true)
	_o["seed"] = randi() % 100000


func _build(root: Control) -> void:
	super(root)
	title("New map")
	var row := UiKit.hbox(16)
	body.add_child(row)
	var left := UiKit.vbox(6)
	row.add_child(left)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	left.add_child(g)
	_name = LineEdit.new()
	_name.custom_minimum_size.x = 220
	_name.text_changed.connect(func(t: String) -> void: _named = t.strip_edges() != "")
	_row(g, "Name", _name)
	_row(g, "Players", _choice(Wilds.SIZES.keys(), Wilds.SIZES.keys().map(func(n: int) -> String: return str(n)), "players"))
	_row(g, "Art style", _choice(Wilds.STYLES.keys(), Wilds.STYLES.values(), "style"))
	_row(g, "Landscape", _choice(Wilds.RELIEFS.keys(), Wilds.RELIEFS.values().map(func(r: Dictionary) -> String: return r.name), "relief"))
	_seed = LineEdit.new()
	_seed.text = str(_o.seed)
	_seed.tooltip_text = "The same number makes the same map again."
	_seed.text_changed.connect(func(t: String) -> void: _pick("seed", int(t) if t.is_valid_int() else t.hash() % 100000))
	_row(g, "Seed", _seed)
	left.add_child(UiKit.label("Country", 15, UiKit.DIM))
	var kinds := GridContainer.new()
	kinds.columns = 2
	left.add_child(kinds)
	for id: String in Wilds.countries():
		var c := CheckBox.new()
		c.text = str(Wilds.biome(id).name)
		c.button_pressed = (_o.biomes as Array).is_empty() or (_o.biomes as Array).has(id)
		c.toggled.connect(func(_on: bool) -> void: _pick("biomes", kinds.get_children().filter(func(b: CheckBox) -> bool: return b.button_pressed).map(func(b: CheckBox) -> String: return b.get_meta("id"))))
		c.set_meta("id", id)
		kinds.add_child(c)
	var right := UiKit.vbox(6)
	row.add_child(right)
	_picture = TextureRect.new()
	_picture.custom_minimum_size = Vector2.ONE * PICTURE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	right.add_child(_picture)
	_about = UiKit.label("", 13, UiKit.DIM)
	_about.custom_minimum_size = Vector2(PICTURE, 36)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_about)
	var foot := UiKit.hbox(6)
	body.add_child(foot)
	_go = UiKit.button(yes, func() -> void:
		if _map == null:
			return
		_last = {"players": _o.players, "style": _o.style, "relief": _o.relief, "biomes": _o.biomes}
		var d := _map
		if _named:
			d.meta["name"] = _name.text.strip_edges()
		close()
		done.call(d))
	foot.add_child(_go)
	foot.add_child(UiKit.button("Another one", func() -> void:
		_seed.text = str(randi() % 100000)
		_pick("seed", int(_seed.text))))
	foot.add_child(UiKit.button("Cancel", close))


func _row(g: GridContainer, text: String, c: Control) -> void:
	g.add_child(UiKit.label(text, 15))
	g.add_child(c)


func _choice(ids: Array, names: Array, key: String) -> OptionButton:
	var b := OptionButton.new()
	for i in ids.size():
		b.add_item(names[i])
	b.selected = maxi(ids.find(_o[key]), 0)
	b.item_selected.connect(func(i: int) -> void: _pick(key, ids[i]))
	return b


func _pick(key: String, v: Variant) -> void:
	_o[key] = v
	_stale = true


## It's made on another thread: a big one takes a second, in which the rows should still answer.
func _process(_delta: float) -> void:
	if _making >= 0 and WorkerThreadPool.is_task_completed(_making):
		WorkerThreadPool.wait_for_task_completion(_making)
		_making = -1
		if not _stale:
			_map = _made[0]
			_picture.texture = ImageTexture.create_from_image(_made[1])
			if not _named:
				_name.text = str(_map.meta.name)
			_about.text = about(_map)
	if _stale and _making < 0:
		_stale = false
		_map = null
		_about.text = Lang.t("Making it…")
		var o := _o.duplicate(true)
		var out := []
		_made = out
		_making = WorkerThreadPool.add_task(func() -> void:
			var d := Wilds.make(o)
			out.assign([d, LoadingView.plan(d)]))
	_go.disabled = _map == null


## Its places, in a line.
static func about(d: LevelData) -> String:
	var names: Array = d.meta.areas.map(func(a: Dictionary) -> String: return a.name)
	return Lang.t("%d x %d m  ·  %s", [int(d.width * LevelData.CELL), int(d.height * LevelData.CELL), ", ".join(names.slice(0, 5)) + ("…" if names.size() > 5 else "")])


func _exit_tree() -> void:
	if _making >= 0:
		WorkerThreadPool.wait_for_task_completion(_making)
	super()


## Puts it with the player's own levels, under a name nothing there has yet. The path, "" if it can't be written.
static func keep(d: LevelData) -> String:
	var base := str(d.meta.get("name", "map")).to_snake_case().validate_filename().replace(" ", "_")
	base = base if base.strip_edges() != "" else "map"
	var p := "%s/%s.txt" % [Game.levels_dir(), base]
	var i := 2
	while FileAccess.file_exists(p):
		p = "%s/%s_%d.txt" % [Game.levels_dir(), base, i]
		i += 1
	d.meta["id"] = p.get_file().get_basename()
	return p if d.save(p) == OK else ""
