extends Node
## Scripted checks for the colours and the signs beside them (BERT-FORGE §13.13): can everything that is seen side by side be told
## apart, by everybody the settings are for; does each colour that means something have a sign; does a change show at once.
## A game's own COLORS are measured like the engine's.
##   godot --path . res://forge/tools/palette_test.tscn [-- --only=colors|signs|level|screen|eyes]

const ART := """
################
#.....1.....D..#
#.S...#.....#..#
#.....#.....#..#
#######..)..####
#.....2.....3..#
#.....#.....#..#
################
"""

var results := []
var scene: MissionScene


func _ready() -> void:
	var only := str(Game.args.get("only", ""))
	Game.settings_path = "user://palette_test%s.cfg" % only
	for part: Array in [["colors", _colors], ["signs", _signs], ["level", _level], ["screen", _screen], ["eyes", _eyes]]:
		if only == "" or only.split(",").has(part[0]):
			await (part[1] as Callable).call()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.settings_path))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("palette test: %d checks, %d failed" % [results.size(), fails])
	Game._save_in = -1.0
	get_tree().quit(1 if fails > 0 else 0)


func check(what: String, ok: bool) -> void:
	results.append([what, ok])
	print(("PASS  " if ok else "FAIL  ") + what)


func frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


# ================================================================== the colours

func _colors() -> void:
	var known := Palette.STANDARD.keys()
	var strange := []
	for rows: Dictionary in Palette.OTHER.values() + Registry.colors.values():
		strange.append_array(rows.keys().filter(func(r: String) -> bool: return not known.has(r)))
	check("every colour has a role the engine knows %s" % [strange], strange.is_empty())
	var kinds := Registry.colors.keys().filter(func(k: String) -> bool: return not Palette.EYES.has(k))
	check("and belongs to a setting there is %s" % [kinds], kinds.is_empty())
	check("the setting offers them all", SettingsTable.row("color_vision").get("options", []).map(func(o: Variant) -> String: return str(o[0] if o is Array else o)) == Palette.EYES.keys())
	for kind: String in Palette.EYES:
		var bad := Palette.too_alike(kind).map(func(b: Array) -> String: return "%s: %s and %s (%s, %.0f)" % b)
		check("%s: whatever is seen side by side can be told apart by %s %s" % [kind, " and ".join(PackedStringArray(Palette.EYES[kind])), bad], bad.is_empty())
	# is the measuring right?
	check("black and white are as different as can be", absf(Palette.apart(Color.BLACK, Color.WHITE) - 100.0) < 0.5 and Palette.apart(Color.RED, Color.RED) == 0.0)
	var red := Color("#d03020")
	var green := Color("#7a7a10")
	check("some reds and greens look alike without green cones, and don't with them (%.0f, %.0f)" % [Palette.apart(red, green, "deutan"), Palette.apart(red, green)],
		Palette.apart(red, green, "deutan") < Palette.apart(red, green) * 0.6)
	var grey := true
	for eyes: String in Palette.MISSING:
		var g := Palette.seen_by(Color(0.5, 0.5, 0.5), eyes)
		grey = grey and absf(g.r - 0.5) < 0.02 and absf(g.g - 0.5) < 0.02 and absf(g.b - 0.5) < 0.02
	check("grey is grey to everybody", grey)
	# a game's own
	var was := Registry.colors
	Registry.colors = {"standard": {"goal": "#123456"}, "red_green": {"goal": "#654321"}}
	check("a game's own colour goes first", Palette.table("standard").goal == Color("#123456") and Palette.table("red_green").goal == Color("#654321"))
	check("the engine's stay where it has none", Palette.table("standard").friend == Color(Palette.STANDARD.friend) and Palette.table("red_green").foe == Color(Palette.OTHER.red_green.foe))
	Registry.colors = was


# ================================================================== the signs

func _signs() -> void:
	var all: Array = Emblem.KEYS.values() + Emblem.WIRES
	var broken := []
	var drawn := {}
	for shape: String in all:
		for poly: PackedVector2Array in Emblem.parts(shape):
			if Geometry2D.triangulate_polygon(poly).is_empty():
				broken.append(shape)
		if Emblem.mesh(shape).get_surface_count() != 1:
			broken.append(shape)
		drawn[shape] = _dots(shape)
	check("every sign can be drawn, flat and in the level %s" % [broken], broken.is_empty())
	var same := []
	for i in all.size():
		for j in range(i + 1, all.size()):
			var both := 0
			var either := 0
			for k in (drawn[all[i]] as PackedByteArray).size():
				both += int(drawn[all[i]][k] == 1 and drawn[all[j]][k] == 1)
				either += int(drawn[all[i]][k] == 1 or drawn[all[j]][k] == 1)
			if either == 0 or float(both) / either > 0.78:
				same.append("%s, %s (%.2f)" % [all[i], all[j], float(both) / maxi(either, 1)])
	check("no two look the same %s" % [same], same.is_empty())
	check("every keycard has one", LevelData.KEY_COLORS.values().all(func(k: String) -> bool: return Emblem.KEYS.has(k)))
	check("and so has every team", Emblem.TEAMS.size() == Palette.teams().size())
	check("as many wires as have a colour have a sign", Emblem.WIRES.size() >= Wires.COLORS.size())


## A sign in 24 x 24 dots.
func _dots(shape: String) -> PackedByteArray:
	var out := PackedByteArray()
	for y in 24:
		for x in 24:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / 12.0 - Vector2.ONE
			out.append(int(Emblem.parts(shape).any(func(poly: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p, poly))))
	return out


# ================================================================== in a level

func _start() -> void:
	if scene:
		return
	var d := LevelData.parse(ART)
	d.meta = {"name": "Colours", "mode": "mission", "themes": ["facility"], "objectives": [{"type": "event", "event": "never", "text": "Look"}]}
	for at: Array in [[2, 6, "!"], [3, 6, "@"], [4, 6, "$"]]:
		d.set_ch(at[0], at[1], 0, at[2])
	d.set_opts(12, 1, 0, {"on": "gate", "door": "gate"})
	d.set_opts(9, 4, 0, {"wire": "gate"})
	Game.params = {"level_data": d, "runner": TestKit.hero()}
	scene = (load("res://game/scenes/mission.tscn") as PackedScene).instantiate()
	add_child(scene)
	await get_tree().create_timer(0.5, true, false, true).timeout


## Draws nothing itself: it only wants to know that nothing goes wrong with it.
func _symbols() -> void:
	var m := scene.way.seen
	var d := m.data
	var said := {}
	for y in d.height:
		for x in d.width:
			said[m.kind(x, y, 0)] = true
	check("the map has a symbol for a switch and none for a floor", said.has("switch") and said.has(""))


func _worn(n: Node) -> Array:
	var out := {}
	for p in n.find_children("*", "", true, false):
		if p.has_meta("emblem"):
			out[str(p.get_meta("emblem"))] = true
	return out.keys()


func _level() -> void:
	await _start()
	Game.set_setting("color_vision", "standard")
	var doors := {}
	for d: Door in get_tree().get_nodes_in_group("door"):
		doors[d.lock_color] = d
	var cards := {}
	for p: Pickup in scene.find_children("*", "Pickup", true, false):
		if p.kind == "key":
			cards[p.id] = p
	for k: String in Emblem.KEYS:
		check("the %s door and its keycard wear the same sign (%s, %s)" % [k, _worn(doors[k]), _worn(cards[k])], _worn(doors[k]) == [Emblem.KEYS[k]] and _worn(cards[k]) == [Emblem.KEYS[k]])
	_symbols()
	var gate: Door = doors[""]
	var lever: Switch = scene.find_children("*", "Switch", true, false)[0]
	check("a lever and the gate it moves too (%s)" % [_worn(gate)], _worn(gate).size() == 1 and _worn(gate) == _worn(lever) and Emblem.WIRES.has(_worn(gate)[0]))
	var red: Door = doors.red
	var was := red._strip.albedo_color
	Game.set_setting("color_vision", "red_green")
	await frames()
	check("a change repaints the doors that are there", red._strip.albedo_color == Palette.of("key_red") and red._strip.albedo_color != was)
	check("the menus' colours as well", UiKit.DANGER == Palette.of("danger") and UiKit.DANGER != Color(Palette.table("standard").danger))
	check("and the teams'", FlagStand.COLORS[0] == Palette.of("team_red") and ArenaMatch.TEAM_COLORS[1] == Palette.of("team_blue"))
	Game.set_setting("color_vision", "nonsense")
	check("a setting nobody knows is the usual one", Palette.which == "standard")
	Game.set_setting("color_vision", "standard")
	await frames()
	check("and back", red._strip.albedo_color == was)


# ================================================================== on the screen

func _screen() -> void:
	await _start()
	var hud := scene.hud
	var cards: Emblem.Cards = hud._cards
	scene.player.keys = {}
	await frames(20)
	check("without a keycard the HUD shows none", not cards.visible)
	scene.player.keys = {"red": true, "gold": true}
	await frames(20)
	check("with two it shows two", cards.visible and cards._had == ["red", "gold"])
	Game.set_setting("color_vision", "blue_yellow")
	await frames()
	check("the bars follow the setting", (hud._hp.get_theme_stylebox("fill") as StyleBoxFlat).bg_color == Palette.of("hp"))
	Game.set_setting("color_vision", "red_green")
	await frames()
	check("each time", (hud._hp.get_theme_stylebox("fill") as StyleBoxFlat).bg_color == Palette.of("hp") and Palette.which == "red_green")
	Game.set_setting("color_vision", "standard")


# ================================================================== other people's eyes

func _eyes() -> void:
	check("it says no to eyes it doesn't know", SeeAs.start(self, "purple") == null)
	if Game.no_screen:
		print("SKIP  a picture through other eyes")
		return
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var patch := ColorRect.new()
	patch.set_anchors_preset(Control.PRESET_FULL_RECT)
	patch.color = Color("#e63333")
	layer.add_child(patch)
	for eyes: String in Palette.MISSING:
		var s := SeeAs.start(self, eyes)
		await frames(4)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var there := img.get_pixel(img.get_width() / 2, img.get_height() / 2)
		var want := Palette.seen_by(patch.color, eyes)
		check("--see-as=%s shows what Palette works out (%s, %s)" % [eyes, there.to_html(false), want.to_html(false)], absf(there.r - want.r) + absf(there.g - want.g) + absf(there.b - want.b) < 0.06)
		s.free()
	layer.queue_free()
