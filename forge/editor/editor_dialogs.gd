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

static func settings(ed: LevelEditor) -> void:
	var m := _panel("Level settings")
	var d := ed.data
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 6)
	m.body.add_child(g)
	var f := {}
	f.name = _row(g, "Name", _line(d.meta.get("name", "")))
	f.id = _row(g, "Id (quests / jobs refer to it)", _line(d.meta.get("id", d.path.get_file().get_basename())))
	f.mode = _row(g, "Mode", _option(["mission", "arena", "hub"], d.mode()))
	var runners: Array = [""] + Registry.character_order
	f.runner = _row(g, "Player start: operator", _option(runners, d.meta.get("runner", "")))
	f.camera = _row(g, "Camera", _option(["", "fp", "tp", "toggle"], d.meta.get("camera", "")))
	f.reward = _row(g, "Reward", _line(d.meta.get("reward", 0)))
	f.response_eta = _row(g, "Response squad after first shot (s, 0 = off)", _line(d.meta.get("response_eta", 0)))
	f.response = _row(g, "Response squad wave name", _line(d.meta.get("response", "response")))
	f.pickup_respawn = _row(g, "Pickup respawn (s, 0 = once)", _line(d.meta.get("pickup_respawn", 0)))
	f.music = _row(g, "Music (res:// path or synth:ambient / chill / tension / combat)", _line(d.meta.get("music", "")))
	f.combat_music = _row(g, "Music while enemies hunt you", _line(d.meta.get("combat_music", "")))
	f.auto_lights = _row(g, "Auto-lights in roofed areas", _check(bool(d.meta.get("auto_lights", false))))
	f.reflex = _row(g, "Reflex Time allowed", _check(bool(d.meta.get("reflex", true))))
	f.sequential = _row(g, "Objectives without a stage run in order", _check(bool(d.meta.get("sequential", true))))
	f.fail_on_death = _row(g, "Mission fails when the player dies", _check(bool(d.meta.get("fail_on_death", true))))
	f.drop_weapons = _row(g, "Arena: dead players drop their gun", _check(bool(d.meta.get("drop_weapons", false))))
	f.roof_default = _row(g, "Cells between roofed and open default to roofed", _check(bool(d.meta.get("roof_default", d.mode() == "mission"))))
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
		var cam: String = ["", "fp", "tp", "toggle"][(f.camera as OptionButton).selected]
		if cam == "":
			d.meta.erase("camera")
		else:
			d.meta.camera = cam
		d.meta.reward = int((f.reward as LineEdit).text)
		d.meta.response_eta = float((f.response_eta as LineEdit).text)
		d.meta.response = (f.response as LineEdit).text
		d.meta.pickup_respawn = float((f.pickup_respawn as LineEdit).text)
		d.meta.music = (f.music as LineEdit).text
		d.meta.combat_music = (f.combat_music as LineEdit).text
		for k in ["auto_lights", "reflex", "sequential", "fail_on_death", "drop_weapons", "roof_default"]:
			d.meta[k] = (f[k] as CheckBox).button_pressed
		ed.mark_dirty(true)
		m.close()))
	row.add_child(UiKit.button("Cancel", m.close))


# ------------------------------------------------------------------ objectives, waves, radio

static func objectives(ed: LevelEditor) -> void:
	var m := _panel("Objectives, waves & mission dialogue", 940)
	var d := ed.data
	var help := UiKit.label("Objectives run in stages (same stage = together). Types: %s. Extra keys go in 'params' as JSON, e.g. {\"time\": 40, \"waves\": [\"a\"]}." % ", ".join(Objectives.TYPES.keys()), 13, UiKit.DIM)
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
	m.body.add_child(UiKit.label("Radio / dialogue (JSON list: {on, lines [[speaker, text]], dialogue, wave, flag})", 15, UiKit.ACCENT))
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


# ------------------------------------------------------------------ resize / new

static func resize(ed: LevelEditor) -> void:
	var m := _panel("Resize level", 420)
	var g := GridContainer.new()
	g.columns = 2
	m.body.add_child(g)
	var w := SpinBox.new()
	w.min_value = 4
	w.max_value = 200
	w.value = ed.data.width
	var h := SpinBox.new()
	h.min_value = 4
	h.max_value = 200
	h.value = ed.data.height
	_row(g, "Width (cells)", w)
	_row(g, "Height (cells)", h)
	m.body.add_child(UiKit.button("Resize", func() -> void:
		ed.snapshot()
		ed.data.resize(int(w.value), int(h.value))
		ed.mark_dirty(true)
		m.close()))


static func new_level(ed: LevelEditor) -> void:
	var m := _panel("New level", 440)
	var g := GridContainer.new()
	g.columns = 2
	m.body.add_child(g)
	var w := SpinBox.new()
	w.min_value = 4
	w.max_value = 200
	w.value = 24
	var h := SpinBox.new()
	h.min_value = 4
	h.max_value = 200
	h.value = 18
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
	var tpls: Array = ProcGen.TEMPLATES.keys()
	var tpl := _option(tpls, tpls[0])
	var size := _option(["small", "medium", "large"], "medium")
	var seed := _line(str(randi() % 100000))
	var storeys := _option(["1", "2", "3", "4"], "1")
	var diff := _option(["0", "1", "2"], "1")
	var haz := HSlider.new()
	haz.min_value = 0.0
	haz.max_value = 1.0
	haz.step = 0.05
	haz.value = 0.3
	_row(g, "Template", tpl)
	_row(g, "Size", size)
	_row(g, "Seed", seed)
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
		var d := ProcGen.generate(tpls[tpl.selected], int(seed.text), ["small", "medium", "large"][size.selected],
			{"difficulty": diff.selected, "hazards": haz.value, "storeys": storeys.selected + 1})
		ed.load_data(d, "")
		ed.mark_dirty(true)
		m.close()))
	row.add_child(UiKit.button("New seed", func() -> void: seed.text = str(randi() % 100000)))
	row.add_child(UiKit.button("Cancel", m.close))
