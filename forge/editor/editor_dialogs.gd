class_name EditorDialogs
extends RefCounted
## The level editor's dialogs: level settings, objectives / waves / radio dialogue, validation
## results, resize and confirmations. All edit LevelData.meta through the editor so they undo.


static func _panel(title: String, w := 620.0) -> ModalPanel:
	var m := ModalPanel.new()
	m.pause_game = false
	ModalPanel.scene_root().add_child(m)
	m.panel.custom_minimum_size = Vector2(w, 0)
	m.title(title)
	return m


static func _row(g: GridContainer, label: String, ctrl: Control) -> Control:
	g.add_child(UiKit.label(label, 15))
	ctrl.custom_minimum_size.x = 300
	g.add_child(ctrl)
	return ctrl


const WIDEST := 400                # cells, 1200 m

static func _number(lo: int, hi: int, v: int) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = maxi(hi, v)          # never less than what the level has already
	s.value = v
	return s


static func _line(v: Variant) -> LineEdit:
	var l := LineEdit.new()
	l.text = str(v)
	return l


static func _option(items: Array, current: String) -> OptionButton:
	var o := OptionButton.new()
	for i in items.size():
		o.add_item(str(items[i]))
		if str(items[i]) == current:
			o.selected = i
	return o


static func _check(on: bool) -> CheckBox:
	var c := CheckBox.new()
	c.button_pressed = on
	return c


# ------------------------------------------------------------------ level settings

const MAPS := {"": "as the player likes", "seen": "what they've seen", "whole": "the whole floor", "off": "none"}

static func settings(ed: LevelEditor) -> void:
	if ed.data.mode() == "room":
		_room_settings(ed)
		return
	var m := _panel("Level settings")
	var d := ed.data
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 6)
	var scroll := ScrollContainer.new()        # more rows than a small window has room for
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(g)
	m.body.add_child(scroll)
	var f := {}
	f.name = _row(g, "Name", _line(d.meta.get("name", "")))
	f.id = _row(g, "Id (quests / jobs refer to it)", _line(d.meta.get("id", d.path.get_file().get_basename())))
	f.mode = _row(g, "Mode", _option(["mission", "arena", "hub"], d.mode()))
	var runners: Array = [""] + Registry.character_order
	f.runner = _row(g, "Player start: operator", _option(runners, d.meta.get("runner", "")))
	f.companions = _row(g, "Companions who come along (ids, with commas)", _line(", ".join((d.meta.companions as Array).filter(func(c: Variant) -> bool: return c is String)) if d.meta.get("companions") is Array else ""))
	(f.companions as LineEdit).placeholder_text = ", ".join(Registry.companions.keys().slice(0, 3))
	f.camera = _row(g, "Camera", _option(["", "fp", "tp", "toggle"], d.meta.get("camera", "")))
	f.basements = _row(g, "Storeys below the street (B1, B2 on elevators)", _line(d.meta.get("basements", 0)))
	f.storey_names = _row(g, "Names of the storeys, lowest first (with commas)", _line(", ".join(d.meta.get("storey_names", []))))
	(f.storey_names as LineEdit).placeholder_text = "Boiler room, Lobby, Offices"
	f.elevators = _row(g, "Elevators", _option(["car with doors", "platform"], "platform" if d.meta.get("elevators", "") == "platform" else "car with doors"))
	f.ai_elevators = _row(g, "Enemies use the elevators", _check(d.meta.get("ai_elevators", false) == true))
	f.map = _row(g, "Map", _option(MAPS.values(), str(MAPS.get(d.meta.get("map", ""), ""))))
	f.guide = _row(g, "Players can get their bearings", _check(d.meta.get("guide", true) != false))
	f.reward = _row(g, "Reward", _line(d.meta.get("reward", 0)))
	f.response_eta = _row(g, "Response squad after first shot (s, 0 = off)", _line(d.meta.get("response_eta", 0)))
	f.response = _row(g, "Response squad wave name", _line(d.meta.get("response", "response")))
	f.pickup_respawn = _row(g, "Pickup respawn (s, 0 = once)", _line(d.meta.get("pickup_respawn", 0)))
	f.music = _row(g, "Music (list:calm / chill / tension / eerie / combat, or a res:// path)", _line(d.meta.get("music", "")))
	f.combat_music = _row(g, "Music while enemies hunt you", _line(d.meta.get("combat_music", "")))
	f.auto_lights = _row(g, "Auto-lights in roofed areas", _check(bool(d.meta.get("auto_lights", false))))
	f.stealth = _row(g, "Made for sneaking: enemies need to see you properly, hear steps, find bodies", _check(Stealth.sneaking(d)))
	var sky: Dictionary = Weather.of(d)
	var skies: Array = Weather.rows().keys()
	var own_sky: bool = Registry.theme(d.theme_for(d.street())).has("weather")
	f.weather = _row(g, "Weather", _option([("What the theme brings" if own_sky else "None"), ("None at all" if own_sky else "None, but it can change")] + skies.map(func(k: String) -> String: return str(Weather.row(k).get("name", k))),
		_sky_shown(d, own_sky)))
	f.cycle = _row(g, "Weather that changes: which kinds, in turn (with commas)", _line(", ".join(Weather.cycle_of(sky))))
	(f.cycle as LineEdit).placeholder_text = "clear, drizzle, rain"
	f.hold = _row(g, "    each for about (s)", _line(sky.get("hold", 90)))
	f.degrees = _row(g, "    degrees outside, without any weather", _line(sky.get("degrees", Weather.OUTSIDE)))
	f.weather_plays = _row(g, "    it gets in people's way (off: only to look at)", _check(sky.get("plays", true) == true))
	f.survival = _row(g, "Cold, hunger and thirst count", _check(Survival.wanted(d)))
	f.reflex = _row(g, "Reflex Time allowed", _check(bool(d.meta.get("reflex", true))))
	f.sequential = _row(g, "Objectives without a stage run in order", _check(bool(d.meta.get("sequential", true))))
	f.fail_on_death = _row(g, "Mission fails when the player dies", _check(bool(d.meta.get("fail_on_death", true))))
	f.checkpoints = _row(g, "Dying goes back to the last checkpoint", _check(d.meta.get("checkpoints", true) == true))
	f.modes = _row(g, "Arena: made for these modes (ids, with commas; empty: any)", _line(", ".join(d.meta.modes) if d.meta.get("modes") is Array else ""))
	(f.modes as LineEdit).placeholder_text = ", ".join(ArenaMatch.MODES.keys())
	f.max_players = _row(g, "Arena: how many it holds (0: as usual)", _number(0, 50, int(d.meta.get("max_players", 0))))
	f.drop_weapons = _row(g, "Arena: dead players drop their gun", _check(bool(d.meta.get("drop_weapons", false))))
	f.roof_default = _row(g, "Cells between roofed and open default to roofed", _check(bool(d.meta.get("roof_default", d.mode() == "mission"))))
	scroll.custom_minimum_size = Vector2(g.get_combined_minimum_size().x + 14, minf(g.get_combined_minimum_size().y, m.panel.get_viewport_rect().size.y - 150))
	var row := UiKit.hbox(6)
	m.body.add_child(row)
	row.add_child(UiKit.button("Apply", func() -> void:
		ed.snapshot()
		d.meta.name = (f.name as LineEdit).text
		d.meta.id = (f.id as LineEdit).text
		d.meta.mode = ["mission", "arena", "hub"][(f.mode as OptionButton).selected]
		var r: String = runners[(f.runner as OptionButton).selected]
		if r == "":
			d.meta.erase("runner")
		else:
			d.meta.runner = r
		var said := (f.companions as LineEdit).text
		if d.meta.get("companions") == null or d.meta.companions is Array and (d.meta.companions as Array).all(func(c: Variant) -> bool: return c is String):
			var ids := Array(said.split(",", false)).map(func(c: String) -> String: return c.strip_edges())
			if ids.is_empty():
				d.meta.erase("companions")
			else:
				d.meta["companions"] = ids
		var cam: String = ["", "fp", "tp", "toggle"][(f.camera as OptionButton).selected]
		if cam == "":
			d.meta.erase("camera")
		else:
			d.meta.camera = cam
		d.meta.reward = int((f.reward as LineEdit).text)
		var names := Array((f.storey_names as LineEdit).text.split(",")).map(func(n: String) -> String: return n.strip_edges())
		for opt: Array in [["basements", clampi(int((f.basements as LineEdit).text), 0, d.floors() - 1), 0], ["storey_names", names if names != [""] else [], []],
				["elevators", "platform" if (f.elevators as OptionButton).selected == 1 else "", ""], ["ai_elevators", (f.ai_elevators as CheckBox).button_pressed, false],
				["map", MAPS.keys()[(f.map as OptionButton).selected], ""], ["guide", (f.guide as CheckBox).button_pressed, true]]:
			if opt[1] == opt[2]:
				d.meta.erase(opt[0])
			else:
				d.meta[opt[0]] = opt[1]
		if (f.checkpoints as CheckBox).button_pressed:
			d.meta.erase("checkpoints")
		else:
			d.meta.checkpoints = false
		d.meta.response_eta = float((f.response_eta as LineEdit).text)
		d.meta.response = (f.response as LineEdit).text
		d.meta.pickup_respawn = float((f.pickup_respawn as LineEdit).text)
		d.meta.music = (f.music as LineEdit).text
		d.meta.combat_music = (f.combat_music as LineEdit).text
		if (f.stealth as CheckBox).button_pressed != Stealth.sneaking(d):
			d.meta["stealth"] = (f.stealth as CheckBox).button_pressed
			if d.meta.stealth == Stealth.sneaking(LevelData.blank(1, 1)):          # what every level is anyway
				d.meta.erase("stealth")
		_apply_sky(d, own_sky, (f.weather as OptionButton).selected, (f.cycle as LineEdit).text, float((f.hold as LineEdit).text), float((f.degrees as LineEdit).text), (f.weather_plays as CheckBox).button_pressed)
		if (f.survival as CheckBox).button_pressed != Survival.wanted(d):
			d.meta["survival"] = (f.survival as CheckBox).button_pressed
			var bare := LevelData.blank(1, 1)
			bare.meta["mode"] = d.mode()
			if d.meta.survival == Survival.wanted(bare):
				d.meta.erase("survival")
		var modes := Array((f.modes as LineEdit).text.split(",")).map(func(s: String) -> String: return s.strip_edges()).filter(func(s: String) -> bool: return s != "")
		if modes.is_empty():
			d.meta.erase("modes")
		else:
			d.meta["modes"] = modes
		if (f.max_players as SpinBox).value > 1:
			d.meta["max_players"] = int((f.max_players as SpinBox).value)
		else:
			d.meta.erase("max_players")
		for k in ["auto_lights", "reflex", "sequential", "fail_on_death", "drop_weapons", "roof_default"]:
			d.meta[k] = (f[k] as CheckBox).button_pressed
		ed.mark_dirty(true)
		m.close()))
	row.add_child(UiKit.button("Cancel", m.close))


## Which line of the weather list a level is on: 0 what it has anyway, 1 none, then every kind.
static func _sky_shown(d: LevelData, own_sky: bool) -> String:
	if not d.meta.has("weather"):
		return "What the theme brings" if own_sky else "None"
	var sky := Weather.of(d)
	if sky.is_empty():
		return "None at all" if own_sky else "None"
	if sky.get("kind", "") == "clear" and not own_sky and not sky.has("cycle"):
		return "None, but it can change"
	return str(Weather.row(str(sky.get("kind", (Weather.cycle_of(sky) + ["clear"])[0]))).get("name", ""))


## What the settings page says goes into the sidecar, as short as it can be said. Keys the page doesn't know stay.
static func _apply_sky(d: LevelData, own_sky: bool, picked: int, cycle: String, hold: float, degrees: float, plays: bool) -> void:
	var kinds := Weather.rows().keys()
	var was := Weather.of(d)
	var turns := Array(cycle.split(",", false)).map(func(k: String) -> String: return k.strip_edges().to_lower()).filter(func(k: String) -> bool: return kinds.has(k))
	if picked == 0 and turns.is_empty() and (own_sky or not was.has("when")):
		d.meta.erase("weather")
		return
	if picked == 1 and own_sky:
		d.meta["weather"] = ""
		return
	var out := was.duplicate(true)
	for k: String in ["kind", "cycle", "hold", "degrees", "plays"]:
		out.erase(k)
	if turns.is_empty():
		out["kind"] = "clear" if picked < 2 else kinds[picked - 2]
	else:
		out["cycle"] = turns
		if picked >= 2:
			out["start"] = kinds[picked - 2]
		if hold > 0.0 and hold != 90.0:
			out["hold"] = hold
	if degrees != Weather.OUTSIDE:
		out["degrees"] = degrees
	if not plays:
		out["plays"] = false
	d.meta["weather"] = out.kind if out.size() == 1 and out.has("kind") else out


# ------------------------------------------------------------------ objectives, waves, radio

static func objectives(ed: LevelEditor) -> void:
	var m := _panel("Objectives, waves & mission dialogue", 940)
	var d := ed.data
	var help := UiKit.label("Objectives run in stages (same stage = together). Types: %s. Extra keys go in 'params' as JSON, e.g. {\"time\": 40, \"waves\": [\"a\"]}. Where it is, if the game can't tell: {\"at\": [x, y, storey]}, {\"area\": \"id\"} or {\"guide\": \"none\"}." % ", ".join(Objectives.TYPES.keys()), 13, UiKit.DIM)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size.x = 900
	m.body.add_child(help)
	var list := UiKit.vbox(4)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(900, 220)
	scroll.add_child(list)
	m.body.add_child(scroll)
	var rows: Array = []
	var types: Array = Objectives.TYPES.keys()
	var add_row := func(o: Dictionary) -> void:
		var h := UiKit.hbox(4)
		var type := _option(types, o.get("type", "exterminate"))
		var id := _line(o.get("id", ""))
		id.placeholder_text = "id"
		id.custom_minimum_size.x = 90
		var text := _line(o.get("text", ""))
		text.placeholder_text = "text shown on the HUD"
		text.custom_minimum_size.x = 260
		var stage := SpinBox.new()
		stage.min_value = 0
		stage.max_value = 20
		stage.value = int(o.get("stage", rows.size()))
		stage.tooltip_text = "stage"
		var opt := _check(bool(o.get("optional", false)))
		opt.text = "opt"
		var extra := o.duplicate()
		for k in ["type", "id", "text", "stage", "optional"]:
			extra.erase(k)
		var params := _line(JSON.stringify(extra) if not extra.is_empty() else "")
		params.placeholder_text = "params JSON"
		params.custom_minimum_size.x = 260
		var del := Button.new()
		del.text = "x"
		for c in [type, id, text, stage, opt, params, del]:
			h.add_child(c)
		var rec := {"box": h, "type": type, "id": id, "text": text, "stage": stage, "opt": opt, "params": params}
		rows.append(rec)
		del.pressed.connect(func() -> void:
			rows.erase(rec)
			h.queue_free())
		list.add_child(h)
	for o: Dictionary in d.meta.get("objectives", []):
		add_row.call(o)
	m.body.add_child(UiKit.button("+ Objective", func() -> void: add_row.call({})))
	m.body.add_child(UiKit.label("Waves (JSON: name -> {count, kinds [enemy ids], interval, at})", 15, UiKit.ACCENT))
	var waves := TextEdit.new()
	waves.custom_minimum_size = Vector2(900, 90)
	waves.text = JSON.stringify(d.meta.get("waves", {}), "  ")
	m.body.add_child(waves)
	m.body.add_child(UiKit.label("Radio / dialogue (JSON list: {on, lines [[speaker, text]], dialogue, wave, flag, map})", 15, UiKit.ACCENT))
	var radio := TextEdit.new()
	radio.custom_minimum_size = Vector2(900, 130)
	radio.text = JSON.stringify(d.meta.get("radio", []), "  ")
	m.body.add_child(radio)
	var err := UiKit.label("", 14, UiKit.DANGER)
	m.body.add_child(err)
	var row := UiKit.hbox(6)
	m.body.add_child(row)
	row.add_child(UiKit.button("Apply", func() -> void:
		var objs: Array = []
		for r in rows:
			var o := {"type": types[(r.type as OptionButton).selected]}
			if (r.id as LineEdit).text != "":
				o.id = (r.id as LineEdit).text
			if (r.text as LineEdit).text != "":
				o.text = (r.text as LineEdit).text
			o.stage = int((r.stage as SpinBox).value)
			if (r.opt as CheckBox).button_pressed:
				o.optional = true
			var pt := (r.params as LineEdit).text.strip_edges()
			if pt != "":
				var p: Variant = JSON.parse_string(pt)
				if not p is Dictionary:
					err.text = "Bad params JSON in objective '%s'" % o.get("id", o.type)
					return
				o.merge(p)
			objs.append(o)
		var wv: Variant = JSON.parse_string(waves.text) if waves.text.strip_edges() != "" else {}
		var rd: Variant = JSON.parse_string(radio.text) if radio.text.strip_edges() != "" else []
		if not wv is Dictionary:
			err.text = "Waves must be a JSON object"
			return
		if not rd is Array:
			err.text = "Radio must be a JSON list"
			return
		ed.snapshot()
		d.meta.objectives = objs
		d.meta.waves = wv
		d.meta.radio = rd
		ed.mark_dirty(false)
		m.close()))
	row.add_child(UiKit.button("Cancel", m.close))


# ------------------------------------------------------------------ validation

static func validation(ed: LevelEditor, issues: Array, then: Callable = Callable()) -> void:
	var m := _panel("Validation", 680)
	if issues.is_empty():
		m.body.add_child(UiKit.label("No problems found.", 16, UiKit.OK))
	for i: Dictionary in issues:
		var cell: Vector3i = i.cell
		var txt: String = ("ERROR  " if i.level == "error" else "warn   ") + str(i.text)
		if cell.x >= 0:
			txt += "   (storey %d, %d, %d)" % [cell.z + 1, cell.x, cell.y]
		var b := UiKit.button(txt, func() -> void:
			if cell.x >= 0:
				ed.focus_cell(cell)
				m.close())
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_color_override("font_color", UiKit.DANGER if i.level == "error" else UiKit.WARN)
		m.body.add_child(b)
	var row := UiKit.hbox(6)
	m.body.add_child(row)
	if then.is_valid():
		row.add_child(UiKit.button("Continue anyway", func() -> void:
			m.close()
			then.call()))
	row.add_child(UiKit.button("Close", m.close))


## How long the level is, and what's wrong with its pacing (LevelReport).
static func report(ed: LevelEditor) -> void:
	var r := LevelReport.make(ed.data)
	var m := _panel("Level report", 760)
	var t := UiKit.label(LevelReport.text(r), 15)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 720
	m.body.add_child(t)
	var row := UiKit.hbox(6)
	m.body.add_child(row)
	if not (r.route as Array).is_empty():
		row.add_child(UiKit.button("Draw the route", func() -> void:
			ed.zones.show_route(r.route)
			m.close()))
	for i in mini((r.stretches as Array).size(), 3):
		var c: Vector3i = r.stretches[i].from
		row.add_child(UiKit.button("Go to empty stretch %d" % (i + 1), func() -> void:
			ed.zones.show_route(r.route)
			ed.focus_cell(c)
			m.close()))
	row.add_child(UiKit.button("Close", func() -> void:
		ed.zones.show_route([])
		m.close()))


# ------------------------------------------------------------------ rooms

## A room that's open by itself has little to set.
static func _room_settings(ed: LevelEditor) -> void:
	var m := _panel("Room settings", 520)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 6)
	m.body.add_child(g)
	var f := {}
	for k: Array in [["name", "Name"], ["group", "Folder in the palette"], ["about", "What it's for"]]:
		f[k[0]] = _row(g, k[1], _line(ed.data.meta.get(k[0], "")))
	var row := UiKit.hbox(6)
	m.body.add_child(row)
	row.add_child(UiKit.button("Apply", func() -> void:
		ed.snapshot()
		for k: String in f:
			var said := (f[k] as LineEdit).text.strip_edges()
			if said == "":
				ed.data.meta.erase(k)
			else:
				ed.data.meta[k] = said
		ed.mark_dirty(false)
		m.close()))
	row.add_child(UiKit.button("Cancel", m.close))


## Saves a piece of the level as a room (LevelPiece), which then is in the palette.
static func save_room(ed: LevelEditor, p: LevelData) -> void:
	var m := _panel("Save as a room", 520)
	var what := UiKit.label(LevelPiece.about(p), 14, UiKit.DIM)
	what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	what.custom_minimum_size.x = 480
	m.body.add_child(what)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 6)
	m.body.add_child(g)
	var name: LineEdit = _row(g, "Name", _line(""))
	name.placeholder_text = "Guard post"
	var group: LineEdit = _row(g, "Folder in the palette", _line(""))
	group.placeholder_text = "Saved rooms"
	var folders: Array = []
	for e: Dictionary in EditorCatalog.entries():
		if e.kind == "room" and not folders.has(e.sub):
			folders.append(e.sub)
	if not folders.is_empty():
		var pick := _option(["(one that's there)"] + folders, "")
		_row(g, "", pick)
		pick.item_selected.connect(func(i: int) -> void: group.text = "" if i == 0 else str(folders[i - 1]))
	var about: LineEdit = _row(g, "What it's for", _line(""))
	var parts := LevelPiece.tally(p)
	var furniture: CheckBox = _row(g, "Keep the furniture", _check(true)) if parts.has("furniture") else null
	var play: CheckBox = null
	if parts.keys().any(func(k: String) -> bool: return k != "furniture"):
		play = _row(g, "Keep enemies, people, pickups, markers", _check(true))
	var row := UiKit.hbox(6)
	m.body.add_child(row)
	var go := func() -> void:
		var q := LevelPiece.without(p, furniture != null and not furniture.button_pressed, play != null and not play.button_pressed)
		var path := LevelPiece.save_room(q, name.text.strip_edges(), group.text, about.text)
		if path == "":
			ed.message("It couldn't be saved in " + LevelPiece.rooms_dir())
			return
		ed.pieces.rooms_changed(path)
		ed.message("Saved as %s. It's under Rooms in the palette" % path)
	var ask := func() -> void:
		if name.text.strip_edges() == "":
			name.grab_focus()
			ed.message("It needs a name")
			return
		var path := LevelPiece.room_path(name.text)
		m.close()
		if FileAccess.file_exists(path):
			confirm("There's a room \"%s\" already. Replace it?" % path.get_file().get_basename(), go)
		else:
			go.call()
	row.add_child(UiKit.button("Save", ask))
	row.add_child(UiKit.button("Cancel", m.close))
	name.text_submitted.connect(func(_t: String) -> void: ask.call())
	name.grab_focus.call_deferred()


# ------------------------------------------------------------------ resize / new

static func resize(ed: LevelEditor) -> void:
	var m := _panel("Resize level", 420)
	var g := GridContainer.new()
	g.columns = 2
	m.body.add_child(g)
	var w := _number(4, WIDEST, ed.data.width)
	var h := _number(4, WIDEST, ed.data.height)
	_row(g, "Width (cells)", w)
	_row(g, "Height (cells)", h)
	m.body.add_child(UiKit.button("Resize", func() -> void:
		ed.snapshot()
		ed.data.resize(int(w.value), int(h.value))
		ed.selection = {}              # it may be outside now
		ed.mark_dirty(true)
		ed._refresh_inspector()
		m.close()))


static func new_level(ed: LevelEditor) -> void:
	var m := _panel("New level", 440)
	var g := GridContainer.new()
	g.columns = 2
	m.body.add_child(g)
	var w := _number(4, WIDEST, 24)
	var h := _number(4, WIDEST, 18)
	var floors := SpinBox.new()
	floors.min_value = 1
	floors.max_value = 8
	floors.value = 1
	var mode := _option(["mission", "arena", "hub"], "mission")
	var theme := _option(Registry.themes.keys(), Registry.default_theme)
	_row(g, "Width", w)
	_row(g, "Height", h)
	_row(g, "Storeys", floors)
	_row(g, "Mode", mode)
	_row(g, "Theme", theme)
	m.body.add_child(UiKit.button("Create", func() -> void:
		var d := LevelData.blank(int(w.value), int(h.value), int(floors.value))
		d.meta.mode = ["mission", "arena", "hub"][mode.selected]
		var th: String = Registry.themes.keys()[theme.selected]
		var ths: Array = []
		for i in int(floors.value):
			ths.append(th)
		d.meta.themes = ths
		d.set_ch(2, 2, 0, "S")
		ed.load_data(d, "")
		m.close()))


static func confirm(text: String, yes: Callable) -> void:
	var m := _panel("Are you sure?", 420)
	m.body.add_child(UiKit.label(text, 16))
	var row := UiKit.hbox(6)
	m.body.add_child(row)
	row.add_child(UiKit.button("Yes", func() -> void:
		m.close()
		yes.call()))
	row.add_child(UiKit.button("No", m.close))


# ------------------------------------------------------------------ procedural generation

static func generate(ed: LevelEditor) -> void:
	var m := _panel("Generate a level", 460)
	var g := GridContainer.new()
	g.columns = 2
	m.body.add_child(g)
	var tpls: Array = ProcGen.templates().keys()
	var tpl := _option(tpls, tpls[0])
	var size := _option(ProcGen.SIZES.keys(), "medium")
	var seed_box := _line(str(randi() % 100000))
	var storeys := _option(["1", "2", "3", "4"], "1")
	var diff := _option(["0", "1", "2"], "1")
	var haz := HSlider.new()
	haz.min_value = 0.0
	haz.max_value = 1.0
	haz.step = 0.05
	haz.value = 0.3
	_row(g, "Template", tpl)
	_row(g, "Size", size)
	_row(g, "Seed", seed_box)
	_row(g, "Storeys", storeys)
	_row(g, "Difficulty", diff)
	_row(g, "Hazards", haz)
	var t := UiKit.label("Builds a complete, validated mission you can then edit like any other level. The same seed always gives the same layout.", 13, UiKit.DIM)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 420
	m.body.add_child(t)
	var row := UiKit.hbox(6)
	m.body.add_child(row)
	row.add_child(UiKit.button("Generate", func() -> void:
		var d := ProcGen.generate(tpls[tpl.selected], int(seed_box.text), ProcGen.SIZES.keys()[size.selected],
			{"difficulty": diff.selected, "hazards": haz.value, "storeys": storeys.selected + 1})
		ed.load_data(d, "")
		ed.mark_dirty(true)
		m.close()))
	row.add_child(UiKit.button("New seed", func() -> void: seed_box.text = str(randi() % 100000)))
	row.add_child(UiKit.button("Cancel", m.close))
	m.body.add_child(UiKit.button("A battle royale map instead…", func() -> void:
		m.close()
		NewMap.open(func(d: LevelData) -> void:
			ed.load_data(d, "")
			ed.mark_dirty(true))))


# ------------------------------------------------------------------ cutscenes

## Ready-made lines for the "Insert" menu; CAM, SPOT and WHO are swapped for names from the level.
const STEP_LINES := [
	["Cut to a camera", '["cut", "CAM", {"push": 0.4, "time": 4}]'],
	["Cut: one person", '["cut", {"on": "WHO", "size": "medium", "angle": 20}]'],
	["Cut: two people", '["cut", {"two": ["player", "WHO"]}]'],
	["Cut: over a shoulder", '["cut", {"over": "player", "on": "WHO"}]'],
	["Move the camera", '["move", "CAM", 3]'],
	["Say a line", '["say", "WHO", "..."]'],
	["Place and time caption", '["caption", "SOMEWHERE\\n{time}", 3]'],
	["Title card", '["title", "TITLE", "subtitle", 3]'],
	["Put somebody on a mark", '["place", "WHO", "SPOT"]'],
	["Walk to a mark", '["walk", "WHO", "SPOT"]'],
	["Walk, and carry on meanwhile", '["walk", "WHO", "SPOT", {"wait": false}]'],
	["Face somebody", '["face", "WHO", "player", 0.4]'],
	["Look at somebody", '["gaze", "WHO", "player"]'],
	["Strike a pose", '["pose", "WHO", "wave"]'],
	["Let the pose go", '["pose", "WHO", ""]'],
	["Pop up a symbol", '["emote", "WHO", "!"]'],
	["Bring somebody on", '["spawn", "guest", {"npc": "NPC", "at": "SPOT"}]'],
	["Fade out", '["fade", "out", 0.6]'],
	["Fade in", '["fade", "in", 0.6]'],
	["Wait", '["wait", 1]'],
	["Shake the camera", '["shake", 0.6]'],
	["Play a sound", '["sound", "door"]'],
	["Set a story flag", '["do", [["flag", "saw_it", true]]]'],
	["Open a dialogue with choices", '["dialogue", "DIALOGUE"]'],
]


## One step per line, so a scene reads like a script.
static func steps_to_text(steps: Array) -> String:
	var out := []
	for s in steps:
		out.append(JSON.stringify(s))
	return "\n".join(out)


## {steps} or {error}. Blank lines and lines starting with # are skipped; commas at line ends are fine.
static func text_to_steps(text: String) -> Dictionary:
	var steps := []
	var lines := text.split("\n")
	for i in lines.size():
		var l := lines[i].strip_edges()
		if l.ends_with(","):
			l = l.substr(0, l.length() - 1)
		if l == "" or l.begins_with("#"):
			continue
		var js := JSON.new()
		if js.parse(l) != OK or not js.data is Array:
			return {"error": "Line %d isn't a step: %s" % [i + 1, l.substr(0, 60)]}
		steps.append(js.data)
	return {"steps": steps}


## "trigger id=vault" <-> {"event": "trigger", "id": "vault"}
static func _event_text(on: Dictionary) -> String:
	var bits := [str(on.get("event", ""))]
	for k in on:
		if k != "event":
			bits.append("%s=%s" % [k, on[k]])
	return " ".join(bits)


static func _event_from(text: String) -> Dictionary:
	var out := {}
	for b in text.strip_edges().split(" ", false):
		var eq := b.find("=")
		if eq < 0:
			out["event"] = b
		else:
			out[b.substr(0, eq)] = b.substr(eq + 1)
	return out if out.has("event") else {}


static func cutscenes(ed: LevelEditor, open := "") -> void:
	var m := _panel("Cutscenes in this level", 1060)
	var d := ed.data
	var own: Dictionary = d.meta.get("cutscenes", {})
	var help := UiKit.label("Place camera and actor marks from the palette, then list the steps. Scenes saved here live in this level's .json file; the game's shared ones are in its cutscenes table. Start one from a trigger volume, a radio row (\"cutscene\"), a dialogue, or an event below.", 13, UiKit.DIM)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size.x = 1020
	m.body.add_child(help)
	var list := UiKit.vbox(3)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1020, 130)
	scroll.add_child(list)
	m.body.add_child(scroll)
	for id: String in ed._cutscene_ids():
		var mine := own.has(id)
		var row := UiKit.hbox(6)
		list.add_child(row)
		var def := Cutscene.find(id, d)
		var l := UiKit.label("%s   %s" % [id, def.get("name", "")], 15, UiKit.ACCENT if mine else UiKit.TEXT)
		l.custom_minimum_size.x = 520
		row.add_child(l)
		row.add_child(UiKit.button("Preview", func() -> void:
			m.close()
			ed.preview_cutscene(id)))
		if mine:
			row.add_child(UiKit.button("Edit", func() -> void:
				m.close()
				cutscenes(ed, id)))
			row.add_child(UiKit.button("Delete", func() -> void:
				ed.snapshot()
				own.erase(id)
				ed.mark_dirty(false)
				m.close()
				cutscenes(ed)))
		else:
			row.add_child(UiKit.button("Copy into this level", func() -> void:
				ed.snapshot()
				var c := Registry.cutscene(id)
				c.erase("key")
				if not d.meta.has("cutscenes"):
					d.meta["cutscenes"] = {}
				d.meta.cutscenes[id] = c
				ed.mark_dirty(false)
				m.close()
				cutscenes(ed, id)))
	if open == "" and list.get_child_count() == 0:
		list.add_child(UiKit.label("No scenes yet.", 15, UiKit.DIM))
	var cur: Dictionary = own.get(open, {})
	m.body.add_child(UiKit.label("Edit \"%s\"" % open if open != "" else "New scene", 17, UiKit.GOLD))
	var g := UiKit.hbox(8)
	m.body.add_child(g)
	g.add_child(UiKit.label("id", 14))
	var ide := _line(open)
	ide.placeholder_text = "vault_opens"
	ide.custom_minimum_size.x = 170
	g.add_child(ide)
	g.add_child(UiKit.label("starts on event", 14))
	var ev := _line(_event_text(cur.get("on", {})) if cur.has("on") else "")
	ev.placeholder_text = "blank, or: trigger id=vault"
	ev.custom_minimum_size.x = 250
	g.add_child(ev)
	var once := _check(bool(cur.get("once", cur.has("on"))))
	once.text = "once per save"
	g.add_child(once)
	var skip := _check(cur.get("skip", true) != false)
	skip.text = "can be skipped"
	g.add_child(skip)
	var manual := _check(cur.get("manual", false) == true)
	manual.text = "lines wait for E"
	g.add_child(manual)
	var steps := TextEdit.new()
	steps.custom_minimum_size = Vector2(1020, 290)
	steps.text = steps_to_text(cur.get("steps", []))
	steps.placeholder_text = "One step per line, for example:\n[\"cut\", \"cam_1\", {\"push\": 0.5, \"time\": 4}]\n[\"say\", \"player\", \"Something's wrong.\"]\n[\"walk\", \"player\", \"actor_1\"]"
	m.body.add_child(steps)
	var err := UiKit.label("", 14, UiKit.DANGER)
	err.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	err.custom_minimum_size.x = 1020
	var row2 := UiKit.hbox(6)
	m.body.add_child(row2)
	var ins := OptionButton.new()
	ins.add_item("Insert a step...")
	for t in STEP_LINES:
		ins.add_item(t[0])
	ins.item_selected.connect(func(i: int) -> void:
		if i > 0:
			steps.insert_text_at_caret(_step_line(ed, STEP_LINES[i - 1][1]) + "\n")
			steps.grab_focus()
		ins.select(0))
	row2.add_child(ins)
	# returns the scene's id once it's saved into the level, "" if something's wrong
	var apply := func() -> String:
		var id := ide.text.strip_edges().replace(" ", "_")
		if id == "":
			err.text = "Give the scene an id."
			return ""
		var parsed := text_to_steps(steps.text)
		if parsed.has("error"):
			err.text = parsed.error
			return ""
		var out := cur.duplicate(true)
		out["steps"] = parsed.steps
		out.erase("key")
		var on := _event_from(ev.text)
		if on.is_empty():
			out.erase("on")
		else:
			out["on"] = on
		for f in [["once", once.button_pressed, not on.is_empty()], ["skip", skip.button_pressed, true], ["manual", manual.button_pressed, false]]:
			if f[1] == f[2]:
				out.erase(f[0])
			else:
				out[f[0]] = f[1]
		ed.snapshot()
		if not d.meta.has("cutscenes"):
			d.meta["cutscenes"] = {}
		if open != "" and open != id:
			d.meta.cutscenes.erase(open)
		d.meta.cutscenes[id] = out
		ed.mark_dirty(false)
		return id
	row2.add_child(UiKit.button("Check", func() -> void:
		var parsed := text_to_steps(steps.text)
		var bad: Array = [parsed.error] if parsed.has("error") else Cutscene.problems({"steps": parsed.steps}, d)
		err.text = "No problems found." if bad.is_empty() else "\n".join(bad)
		err.add_theme_color_override("font_color", UiKit.OK if bad.is_empty() else UiKit.DANGER)))
	row2.add_child(UiKit.button("Save scene", func() -> void:
		var id: String = apply.call()
		if id != "":
			m.close()
			ed.message("Scene %s saved in the level (Ctrl+S writes the file)" % id)))
	row2.add_child(UiKit.button("Save and preview", func() -> void:
		var id: String = apply.call()
		if id != "":
			m.close()
			ed.preview_cutscene(id)))
	row2.add_child(UiKit.button("Close", m.close))
	m.body.add_child(err)


static func _step_line(ed: LevelEditor, line: String) -> String:
	var cam := "cam_1"
	var spot := "actor_1"
	for k: Dictionary in ed.marks.list():
		if k.get("kind", "") == "camera":
			cam = k.name
		else:
			spot = k.name
	var who := "player"
	for c: Vector3i in ed.data.find_all("N") + ed.data.find_all("H"):
		who = ed.data.opts(c.x, c.y, c.z).get("npc", who)
	var npc: String = Registry.npcs.keys()[0] if not Registry.npcs.is_empty() else "somebody"
	var dlg: String = Registry.dialogues.keys()[0] if not Registry.dialogues.is_empty() else "talk"
	return line.replace("CAM", cam).replace("SPOT", spot).replace("WHO", who).replace("NPC", npc).replace("DIALOGUE", dlg)
