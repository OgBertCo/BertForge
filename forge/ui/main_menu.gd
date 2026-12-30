extends Control
## Main menu: story (hub), missions, multiplayer (matches, waves, missions together; alone, hosted or joined), level editor, model viewer,
## settings. A turntable 3D preview shows the selected operator.

var _pages := {}
var _nav: TabRow
var _preview_root: Node3D
var _preview_body: Node3D
var _info: VBoxContainer
var _char_label: Label
var _char_desc: Label
var _char_icons: AbilityIcon.Row
var _upgrades: Button             # on the Missions page, for the operator picked on the right
var _match: MatchSetup            # the Multiplayer page's rows
var _difficulties: Array = []     # its pickers, on the Story and the Missions page
var _status: Label
var _slot: Button                 # whose saves these are
var _scenes_found: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	Progress.in_story = false
	_build(str(Game.params.get("tab", Game.args.get("tab", ""))))      # --tab=missions etc. for screenshots
	Game.settings_changed.connect(_show_difficulty)
	for change: Signal in [Game.language_changed, Game.colors_changed]:
		change.connect(_build_again, CONNECT_DEFERRED)
	Net.status_changed.connect(func(t: String) -> void: _status.text = t)
	MenuNav.add(self, false)
	if Game.params.get("lobby", false) == true and Net.is_online():
		_open_lobby.call_deferred()            # back from a match, all of us
	_cli_net()


## In another language, or other colours.
func _build_again() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_pages.clear()
	_difficulties.clear()
	_preview_body = null
	_build("settings")


func _build(tab: String) -> void:
	theme = UiKit.theme()
	var bg := ColorRect.new()
	bg.color = UiKit.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_build_preview()
	var left := UiKit.vbox(10)
	left.position = Vector2(60, 50)
	left.custom_minimum_size = Vector2(640, 0)
	add_child(left)
	var c: Dictionary = Registry.manifest.get_script_constant_map() if Registry.manifest else {}
	left.add_child(UiKit.label(c.get("TITLE", Registry.title), 44, UiKit.ACCENT))
	left.add_child(UiKit.label(c.get("SUBTITLE", "BERT-FORGE"), 17, UiKit.DIM))
	_nav = TabRow.new("Menu", 6)
	left.add_child(_nav)
	for p in [[Lang.later("Story"), "story"], [Lang.later("Missions"), "missions"], [Lang.later("Multiplayer"), "arena"], [Lang.later("Create"), "create"], [Lang.later("Scenes"), "scenes"], [Lang.later("Settings"), "settings"]]:
		if not _has_page(p[1]):
			continue
		_nav.add(p[1], p[0])
	_nav.turned.connect(_show)
	var page_holder := UiKit.panel(Vector2(640, 540))   # fits the widest page (procedural row)
	left.add_child(page_holder)
	# A container (not a bare Control) so the panel grows to wrap whichever page is showing:
	# hidden pages don't count toward its size.
	var stack := MarginContainer.new()
	stack.custom_minimum_size = Vector2(496, 500)
	page_holder.add_child(stack)
	_pages.story = _story_page()
	_pages.missions = _missions_page()
	_pages.arena = _arena_page()
	_pages.create = _create_page()
	_pages.scenes = _scenes_page()
	_pages.settings = _settings_page()
	for k in _pages:
		stack.add_child(_pages[k])
	_status = UiKit.label("", 14, UiKit.DIM)
	left.add_child(_status)
	var foot := UiKit.hbox(10)
	left.add_child(foot)
	foot.add_child(UiKit.button("Quit", func() -> void: get_tree().quit(), 120))
	if SaveSlots.on():
		_slot = UiKit.button("", _open_slots)
		foot.add_child(_slot)
		_show_slot()
	_show(tab if _nav.ids().has(tab) else _nav.ids()[0])
	_select_char(Game.runner)


## Test harness: --host [--play=ctf] [--start-after=s] hosts and starts a match; --join=<ip> joins one.
func _cli_net() -> void:
	if Game.flag("host"):
		MatchSetup.choice.what = str(Game.args.get("play", "ffa"))
		MatchSetup.choice.bots = int(Game.args.get("bots", 2))
		MatchSetup.choice.many[MatchSetup.choice.what] = MatchSetup.choice.bots
		if Net.host(int(Game.args.get("port", Net.DEFAULT_PORT))):
			var l := LobbyUI.open()
			await get_tree().create_timer(float(Game.args.get("start-after", 8.0))).timeout
			l.start()
	elif Game.args.has("join"):
		if Net.join(str(Game.args.join), int(Game.args.get("port", Net.DEFAULT_PORT))):
			LobbyUI.open()


## A page the game has nothing for isn't shown: no hub, no story; no arena map, no arena.
func _has_page(id: String) -> bool:
	match id:
		"story":
			return FileAccess.file_exists(Registry.path("hub_level"))
		"arena":
			_match = MatchSetup.new()
			return not _match.empty()
		"scenes":
			return not _scene_list().is_empty()
	return true


func _show(id: String) -> void:
	_nav.mark(id)
	for k in _pages:
		(_pages[k] as Control).visible = k == id


# ------------------------------------------------------------------ save slots (§13.11)

func _show_slot() -> void:
	_slot.text = Lang.t("Save slot: %s", SaveSlots.name_of(SaveSlots.current))


func _open_slots() -> void:
	SlotsUI.open().closed.connect(func() -> void:
		_show_slot()
		_again("story", _story_page)
		_again("missions", _missions_page)
		_select_char(Game.runner)
		if MenuNav.on:
			_slot.grab_focus())


## A page made afresh, for what has changed since.
func _again(id: String, make: Callable) -> void:
	var old: Control = _pages[id]
	var fresh: Control = make.call()
	fresh.visible = old.visible
	old.add_sibling(fresh)
	old.queue_free()
	_pages[id] = fresh


# ------------------------------------------------------------------ 3D operator preview

func _build_preview() -> void:
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	svc.offset_left = -820
	svc.offset_top = 30
	svc.offset_bottom = -250
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	svc.add_child(vp)
	_preview_root = Node3D.new()
	vp.add_child(_preview_root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.65, 0.85)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	env.environment = e
	_preview_root.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, 35, 0)
	key.light_energy = 1.3
	key.shadow_enabled = true
	_preview_root.add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.5, 2.2, -1.5)
	rim.light_color = UiKit.ACCENT2
	rim.light_energy = 3.0
	rim.omni_range = 6.0
	_preview_root.add_child(rim)
	var floor_mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.1
	cm.bottom_radius = 1.15
	cm.height = 0.08
	floor_mi.mesh = cm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.1, 0.11, 0.16)
	fm.emission_enabled = true
	fm.emission = UiKit.ACCENT
	fm.emission_energy_multiplier = 0.15
	floor_mi.material_override = fm
	floor_mi.position.y = -0.04
	_preview_root.add_child(floor_mi)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.05, 4.4)
	cam.fov = 34
	cam.current = true
	_preview_root.add_child(cam)
	cam.look_at(Vector3(0, 0.76, 0))
	var info := UiKit.vbox(6)
	info.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	info.position = Vector2(-760, -272)
	info.custom_minimum_size = Vector2(700, 0)
	add_child(info)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 4)
	info.add_child(row)
	_info = info
	for id in Registry.character_order:
		var cid: String = id
		var p: Dictionary = Registry.characters[id]
		var b := UiKit.button(p.get("name", id), func() -> void: _select_char(cid))
		b.add_theme_color_override("font_color", Color(p.get("color", "#ffffff")))
		row.add_child(b)
	_char_label = UiKit.label("", 30, UiKit.TEXT)
	info.add_child(_char_label)
	_char_desc = UiKit.label("", 16, UiKit.DIM)
	_char_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_char_desc.custom_minimum_size.x = 700
	info.add_child(_char_desc)
	_char_icons = AbilityIcon.Row.new()
	info.add_child(_char_icons)


## It stands on the bottom edge. A long description makes it start higher.
func _fit_info() -> void:
	_info.size = Vector2(700, 0)
	_info.position.y = size.y - maxf(272.0, _info.size.y + 14.0)


func _select_char(id: String) -> void:
	if not Registry.characters.has(id):
		id = Registry.character_order[0]
	Game.runner = id
	var p: Dictionary = Registry.character(id)
	if _preview_body:
		_preview_body.queue_free()
	var body := BodyUtil.make_body("characters", p.get("body", id), p.get("rig", ""))
	_preview_body = body
	if body == null:
		_preview_body = BodyUtil.placeholder(Color(p.get("color", "#ffffff")))
	_preview_root.add_child(_preview_body)
	if body:
		var w: Dictionary = Registry.weapon(p.get("signature", ""))
		if not w.is_empty() and w.has("model"):
			var holder := Node3D.new()
			holder.add_child(BodyUtil.weapon_model(w, 0.012, body is AmericanoCharacter))
			body.call_deferred("attach", "hand_r", holder)
		body.combat = w.get("type", "") == "melee"
	_show_level()
	_char_label.add_theme_color_override("font_color", Color(p.get("color", "#ffffff")))
	_char_icons.show_for(p)
	var own := str(p.get("signature", ""))
	if own == "fists":
		own = str(p.get("fists", own))
	_char_desc.text = "%s\n%s" % [Keys.fill(p.get("desc", "")), Lang.t("Signature: %s", Registry.weapon(own).get("name", "-"))]
	Sfx.ui()
	_fit_info.call_deferred()


func _show_level() -> void:
	var p := Registry.character(Game.runner)
	_char_label.text = "%s  ·  %s" % [Lang.t(p.get("name", Game.runner)), Lang.t(p.get("role", ""))] + ("  ·  " + Lang.t("level %d", Progress.level(Game.runner)) if Progress.on() else "")
	if _upgrades and is_instance_valid(_upgrades):
		_upgrades.text = UpgradesUI.button_text(Game.runner)


func _process(delta: float) -> void:
	if _preview_body:
		_preview_body.rotation.y += delta * 0.6


# ------------------------------------------------------------------ pages

func _page() -> VBoxContainer:
	return UiKit.vbox(8)


func _story_page() -> Control:
	var v := _page()
	v.add_child(UiKit.label("Story", 24, UiKit.GOLD))
	var t := UiKit.label("A third-person hub with a main story, side quests and life-sim systems (money, shops, needs, a day cycle, relationships). Missions launch from the job board into first-person play and report back.", 15, UiKit.DIM)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 480
	v.add_child(t)
	if Story.has_save():
		var lost := SafeFile.trouble(Story.save_path) == "lost"
		for line: String in SaveSlots.words(SaveSlots.current).slice(0, 1) if not lost else [Lang.t("The save is damaged and can't be read.")]:
			v.add_child(UiKit.label(line, 15, UiKit.DANGER if lost else UiKit.TEXT))
		var go := UiKit.button("Continue", func() -> void:
			Story.load_game()
			Game.goto(Registry.path("hub_scene", "res://game/scenes/hub.tscn")))
		go.disabled = lost
		v.add_child(go)
	v.add_child(UiKit.button("New game", _ask_new_game))
	v.add_child(_difficulty())
	return v


## How hard missions are, where you choose one. "Your own" opens the page with its parts.
func _difficulty() -> Control:
	var h := UiKit.hbox(8)
	if not Difficulty.on() or not SettingsTable.offered("difficulty"):
		return h
	h.add_child(UiKit.label("Difficulty", 15, UiKit.DIM))
	var pick := OptionButton.new()
	for o: Array in Difficulty.options():
		pick.add_item(str(o[1]))
	pick.item_selected.connect(func(i: int) -> void:
		Game.set_setting("difficulty", Difficulty.options()[i][0])
		if Game.settings.difficulty == Difficulty.OWN:
			SettingsMenu.open("difficulty"))
	h.add_child(pick)
	_difficulties.append(pick)
	_show_difficulty()
	return h


## Both pages show the same one, and so do the settings.
func _show_difficulty() -> void:
	for p: Variant in _difficulties:
		if is_instance_valid(p):
			for i in Difficulty.options().size():
				if Difficulty.options()[i][0] == Game.settings.difficulty and (p as OptionButton).selected != i:
					(p as OptionButton).select(i)


## A story that's already in this slot isn't gone before they've said so.
func _ask_new_game() -> void:
	if not Story.has_save():
		_new_game()
		return
	var m := ModalPanel.new()
	add_child(m)
	m.title("There is a story in this slot")
	m.body.add_child(UiKit.label("\n".join(SaveSlots.words(SaveSlots.current).slice(0, 1)) + "\n" + Lang.t("A new one takes its place the next time the game is saved."), 15, UiKit.DIM))
	var free := SaveSlots.first_empty() if SaveSlots.on() else 0
	if free > 0:
		m.body.add_child(UiKit.button(Lang.t("Start in %s, which is empty", SaveSlots.name_of(free)), func() -> void:
			SaveSlots.use(free)
			m.close()
			_new_game()))
	m.body.add_child(UiKit.button("Start over in this one", func() -> void:
		m.close()
		_new_game()))
	m.body.add_child(UiKit.button("Back", m.close))


## The manifest's START_CUTSCENE plays first, if there is one.
func _new_game() -> void:
	Story.new_game()
	var hub := Registry.path("hub_scene", "res://game/scenes/hub.tscn")
	var c: Dictionary = Registry.manifest.get_script_constant_map() if Registry.manifest else {}
	var first: String = c.get("START_CUTSCENE", "")
	if first != "" and not Game.flag("no-cutscenes"):
		Cutscene.visit(first, {"then": hub})
	else:
		Game.goto(hub)


func _missions_page() -> Control:
	var v := _page()
	var head := UiKit.hbox(12)
	v.add_child(head)
	var h := UiKit.label("Missions", 24, UiKit.GOLD)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(h)
	head.add_child(_difficulty())
	if Progress.on():
		_upgrades = UiKit.button("Upgrades", func() -> void: UpgradesUI.open(Game.runner).closed.connect(_show_level))
		head.add_child(_upgrades)
	v.add_child(UiKit.label("First person by default (V toggles third person). Pick an operator on the right.", 14, UiKit.DIM))
	if Campaign.has_saved():
		var on := UiKit.button(Lang.t("Continue  ·  %s", Campaign.saved_name()), Campaign.resume)
		on.alignment = HORIZONTAL_ALIGNMENT_LEFT
		on.add_theme_color_override("font_color", UiKit.OK)
		v.add_child(on)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(620, 350 if Campaign.has_saved() else 390)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list := UiKit.vbox(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for id: String in Registry.campaigns:
		list.add_child(_campaign_card(id))
	if not Registry.campaigns.is_empty():
		list.add_child(UiKit.label("Single missions", 18, UiKit.ACCENT))
	for id: String in Registry.missions:
		var m: Dictionary = Registry.missions[id]
		var best := Campaign.best(id)
		var card := UiKit.vbox(2)
		var b := UiKit.button(Lang.t(m.get("name", id)) + ("   ·  " + Lang.t("best %s", _clock(best.time)) if not best.is_empty() else ""), func() -> void: Campaign.play(id))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.add_child(b)
		card.add_child(_blurb(m.get("desc", "")))
		list.add_child(card)
	v.add_child(UiKit.button("Open a level file...", func() -> void: _pick_file(func(p: String) -> void: _play_mission(p))))
	v.add_child(UiKit.label("Procedural contract", 18, UiKit.ACCENT))
	var row := UiKit.hbox(6)
	v.add_child(row)
	var tpl := OptionButton.new()
	var tpls: Array = ["random"] + ProcGen.templates().keys()
	for t in tpls:
		tpl.add_item(str(ProcGen.templates().get(t, {}).get("name", "Random")))
	row.add_child(tpl)
	var sz := OptionButton.new()
	for s: String in ProcGen.SIZES:
		sz.add_item(s.capitalize())
	sz.selected = 1
	row.add_child(sz)
	var floors := OptionButton.new()
	for n in [1, 2, 3, 4]:
		floors.add_item(Lang.n("%d storey", "%d storeys", n))
	row.add_child(floors)
	var seed_edit := LineEdit.new()
	seed_edit.placeholder_text = "Seed"
	seed_edit.tooltip_text = "The same number builds the same level again. Empty: a random one."
	seed_edit.custom_minimum_size.x = 90
	seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(seed_edit)
	row.add_child(UiKit.button("Play", func() -> void:
		var sd := int(seed_edit.text) if seed_edit.text.is_valid_int() else randi() % 100000
		Game.goto(Registry.path("mission_scene", "res://game/scenes/mission.tscn"), {"runner": Game.runner,
			"procgen": {"template": tpls[tpl.selected], "seed": sd, "size": ProcGen.SIZES.keys()[sz.selected], "storeys": floors.selected + 1, "hazards": 0.3}})))
	return v


func _blurb(text: String) -> Label:
	var d := UiKit.label(text, 13, UiKit.DIM)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size.x = 480
	return d


static func _clock(sec: float) -> String:
	return "%d:%02d" % [int(sec) / 60, int(sec) % 60]


## A campaign: how far you are, the next mission, and every one you've opened so far.
func _campaign_card(id: String) -> Control:
	var c := Registry.campaign(id)
	var ids: Array = c.get("missions", [])
	var done := ids.filter(func(m: String) -> bool: return Campaign.is_done(id, m)).size()
	var v := UiKit.vbox(4)
	v.add_child(UiKit.label("%s   %d / %d" % [Lang.t(c.get("name", id)), done, ids.size()], 18, UiKit.ACCENT))
	if str(c.get("desc", "")) != "":
		v.add_child(_blurb(c.desc))
	var up := Campaign.upcoming(id)
	var row := UiKit.hbox(6)
	v.add_child(row)
	if up != "":
		row.add_child(UiKit.button(Lang.t("Start: %s", Registry.mission(up).get("name", up)) if done == 0 else Lang.t("Next: %s", Registry.mission(up).get("name", up)), func() -> void: Campaign.play(up, id)))
	if done > 0:
		row.add_child(UiKit.button("Start over", func() -> void:
			Campaign.reset(id)
			_again("missions", _missions_page)
			_show_level()))
	var picks := HFlowContainer.new()
	v.add_child(picks)
	for i in ids.size():
		var mid: String = ids[i]
		var b := UiKit.button("%d. %s%s" % [i + 1, Lang.t(Registry.mission(mid).get("name", mid)), "  ●" if Campaign.is_done(id, mid) else ""], func() -> void: Campaign.play(mid, id))
		b.add_theme_font_size_override("font_size", 13)
		b.disabled = not Campaign.is_open(id, mid)
		if Campaign.is_done(id, mid):
			b.add_theme_color_override("font_color", UiKit.OK)
		picks.add_child(b)
	return v


func _play_mission(level: String) -> void:
	Game.goto(Registry.path("mission_scene", "res://game/scenes/mission.tscn"), {"level": level, "runner": Game.runner})


func _arena_page() -> Control:
	var v := _page()
	v.add_child(UiKit.label("Multiplayer", 24, UiKit.GOLD))
	if _match == null or _match.get_parent():
		_match = MatchSetup.new()
	v.add_child(_match)
	var alone := UiKit.button("", _match.play_alone)
	var fit := func() -> void: alone.text = Lang.later("Play against bots") if MatchSetup.is_match(MatchSetup.choice.what) else Lang.later("Play without others")
	_match.changed.connect(fit)
	fit.call()
	v.add_child(alone)
	v.add_child(UiKit.label("Online (direct IP, or in the same network)", 18, UiKit.ACCENT))
	var name_edit := LineEdit.new()
	name_edit.text = str(Game.settings.player_name)
	name_edit.placeholder_text = "Your name"
	name_edit.text_changed.connect(func(t: String) -> void:
		Game.settings.player_name = t
		Game.save_settings())
	v.add_child(name_edit)
	var row := UiKit.hbox(6)
	v.add_child(row)
	var ip := LineEdit.new()
	ip.text = "127.0.0.1"
	ip.custom_minimum_size.x = 180
	row.add_child(ip)
	var port := SpinBox.new()
	port.min_value = 1024
	port.max_value = 65535
	port.value = Net.DEFAULT_PORT
	row.add_child(port)
	var row2 := UiKit.hbox(6)
	v.add_child(row2)
	row2.add_child(UiKit.button("Host", func() -> void:
		if Net.host(int(port.value)):
			_open_lobby()))
	row2.add_child(UiKit.button("Join", func() -> void:
		if Net.join(ip.text, int(port.value)):
			_open_lobby()))
	return v


## The host chooses in there; what they chose is on this page too, afterwards.
func _open_lobby() -> void:
	var l := LobbyUI.open()
	if l:
		l.closed.connect(func() -> void:
			_again("arena", _arena_page)
			_select_char(Game.runner))


func _create_page() -> Control:
	var v := _page()
	v.add_child(UiKit.label("Create", 24, UiKit.GOLD))
	v.add_child(UiKit.button("Level editor", func() -> void: Game.goto(Registry.path("editor_scene", "res://game/scenes/level_editor.tscn"))))
	v.add_child(UiKit.button("Model viewer", func() -> void: Game.goto(Registry.path("viewer_scene", "res://game/scenes/model_viewer.tscn"))))
	v.add_child(UiKit.button("Sound board", func() -> void: Game.goto("res://forge/tools/sound_board.tscn")))
	if FileAccess.file_exists(Registry.path("range_level")):
		v.add_child(UiKit.button("Firing range", func() -> void: _play_mission(Registry.path("range_level"))))
	var t := UiKit.label("Levels are text grids plus a JSON sidecar. The editor writes the same files, F5 playtests in the real mission / arena rules and F5 comes back. Voxel models are MagicaVoxel files: regenerate the samples with game/tools/gen_assets.gd or paint your own.", 14, UiKit.DIM)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 480
	v.add_child(t)
	return v


## Every scene in the cutscenes table, then the ones saved in level files: [{id, name, level}].
## A scene with "listed": false stays out.
func _scene_list() -> Array:
	if _scenes_found.is_empty():
		for id: String in Registry.cutscenes:
			var d: Dictionary = Registry.cutscenes[id]
			if d.get("listed", true) != false:
				_scenes_found.append({"id": id, "name": d.get("name", id.capitalize()), "level": d.get("level", ""), "place": _place_of(str(d.get("level", "")))})
		for p: String in MatchSetup.level_files():
			var lv := LevelData.load_file(p)
			if lv == null:
				continue
			var own: Dictionary = lv.meta.get("cutscenes", {})
			for id: String in own:
				if own[id].get("listed", true) != false:
					_scenes_found.append({"id": id, "name": own[id].get("name", id.capitalize()), "level": p, "place": str(lv.meta.get("name", ""))})
	return _scenes_found


static func _place_of(level: String) -> String:
	var lv := LevelData.load_file(level) if level != "" else null
	return str(lv.meta.get("name", "")) if lv else ""


func _scenes_page() -> Control:
	var v := _page()
	v.add_child(UiKit.label("Scenes", 24, UiKit.GOLD))
	var t := UiKit.label("Watch any cutscene, with the operator picked on the right. Watching one here never touches a save.", 14, UiKit.DIM)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 480
	v.add_child(t)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(600, 400)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list := UiKit.vbox(6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for s: Dictionary in _scene_list():
		var b := UiKit.button("%s    %s" % [Lang.t(s.name), Lang.t(s.place)], func() -> void:
			Cutscene.visit(s.id, {"level": s.level, "replay": true, "runner": Registry.cutscene(s.id).get("runner", Game.runner), "then": scene_file_path, "then_params": {"tab": "scenes"}}))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		list.add_child(b)
	return v


func _settings_page() -> Control:
	var v := _page()
	v.add_child(SettingsView.new(Vector2(616, 440)))
	return v


func _pick_file(cb: Callable) -> void:
	if MenuNav.on:
		var l := LevelList.new()       # a file window is no fun with a controller
		l.files = MatchSetup.level_files().filter(func(p: String) -> bool:
			var data := LevelData.load_file(p)
			return data != null and data.mode() == "mission")
		l.picked = cb
		add_child(l)
		return
	var fd := FileDialog.new()
	fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	fd.access = FileDialog.ACCESS_RESOURCES if OS.has_feature("editor") else FileDialog.ACCESS_USERDATA
	fd.current_dir = Game.levels_dir()
	fd.filters = PackedStringArray(["*.txt ; Level files"])
	fd.file_selected.connect(func(p: String) -> void: cb.call(p))
	add_child(fd)
	fd.popup_centered(Vector2i(800, 560))


## Every mission file, the player's own included, to choose from without a file window.
class LevelList extends ModalPanel:
	var files := []
	var picked: Callable

	func _build(root: Control) -> void:
		super(root)
		title("Open a level file")
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(0, 380)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		body.add_child(scroll)
		var list := UiKit.vbox(6)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
		for p: String in files:
			var b := UiKit.button(p.get_file().get_basename().capitalize(), func() -> void:
				close()
				picked.call(p))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			list.add_child(b)
		body.add_child(UiKit.button("Back", close))
