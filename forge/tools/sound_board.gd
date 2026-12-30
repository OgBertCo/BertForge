extends Control
## Everything there is to hear (BERT-FORGE §13.2), at a click: the music, list by list; every gun the way it shoots and the way it's
## reloaded; steps on every kind of ground; what is picked up; and all other sounds. In the main menu under Model viewer, or:
##   godot --path . res://forge/tools/sound_board.tscn            [-- --play=synth:drift | --play=shotgun]
## A mark behind a name says it's a recording (game/assets/sfx, game/assets/local/sfx) and not made in code.

var _filter: LineEdit
var _sounds: VBoxContainer
var _music: VBoxContainer
var _now: Label
var _at: ProgressBar
var _run := 0                    # counts up with every click: what's still to come of the last one stays out


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	var back := ColorRect.new()
	back.color = Color("#14161e")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var h := UiKit.hbox(14)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 18
	h.offset_top = 14
	h.offset_right = -18
	h.offset_bottom = -14
	add_child(h)
	var left := UiKit.vbox(6)
	left.custom_minimum_size.x = 400
	h.add_child(left)
	left.add_child(UiKit.label("SOUND BOARD", 22, UiKit.GOLD))
	_now = UiKit.label("Nothing on", 15)
	left.add_child(_now)
	_at = UiKit.bar(UiKit.GOLD, 390.0, 6.0)
	left.add_child(_at)
	var ctl := UiKit.hbox(6)
	ctl.add_child(UiKit.button("Next in the list", func() -> void: Sfx.skip_music()))
	ctl.add_child(UiKit.button("Stop", func() -> void: Sfx.stop_music(0.4)))
	ctl.add_child(UiKit.button("Back to menu", Game.goto_menu))
	left.add_child(ctl)
	_music = _scroll(left)
	var right := UiKit.vbox(6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	_filter = LineEdit.new()
	_filter.placeholder_text = "filter"
	_filter.text_changed.connect(func(_t: String) -> void: _fill())
	right.add_child(_filter)
	_sounds = _scroll(right)
	_fill_music()
	_fill()
	MenuNav.add(self)
	var play := str(Game.args.get("play", ""))
	if play.contains(":"):
		Sfx.play_music(play, 0.2)
	elif play != "":
		Sfx.play(play)


func _exit_tree() -> void:
	Sfx.stop_music(0.5)


func _scroll(into: Control) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	into.add_child(sc)
	var v := UiKit.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	return v


func _process(_delta: float) -> void:
	var t := Sfx.music_track()
	if t == "":
		_now.text = "Nothing on"
	elif not Sfx.music_ready():
		_now.text = "%s is being made..." % t
	else:
		_now.text = t + ("   from " + Sfx.music_id() if Sfx.music_id() != t else "")
	_at.value = Sfx.music_at() * _at.max_value


func _fill_music() -> void:
	var seen := {}
	for t: String in EditorZones.tracks():
		if not t.begins_with("list:"):
			continue
		var id := t.substr(5)
		_music.add_child(UiKit.label(id.capitalize(), 16, UiKit.GOLD))
		var f := _flow(_music)
		f.add_child(UiKit.button("> all", func() -> void: Sfx.play_music(t, 0.4)))
		for track: String in Sfx.music_list(id):
			seen[track] = true
			f.add_child(UiKit.button(track.get_file().trim_prefix("synth:"), func() -> void: Sfx.play_music(track, 0.4)))
	var rest := EditorZones.tracks().filter(func(t: String) -> bool: return t.begins_with("synth:") and not seen.has(t))
	if not rest.is_empty():
		_music.add_child(UiKit.label("In no list", 16, UiKit.GOLD))
		var f := _flow(_music)
		for t: String in rest:
			f.add_child(UiKit.button(t.trim_prefix("synth:"), func() -> void: Sfx.play_music(t, 0.4)))


func _flow(into: Control) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	into.add_child(f)
	return f


func _fill() -> void:
	for c in _sounds.get_children():
		c.queue_free()
	var used := {}
	var guns := {}
	var loads := {}
	for table: Dictionary in [Registry.weapons, Registry.enemy_weapons]:
		for id: String in table:
			var w := Registry.weapon(id)
			if w.get("sound", "") == "":
				continue
			used[str(w.sound).get_slice("*", 0)] = true
			guns[str(w.get("name", id)) + ("" if table == Registry.weapons else " (enemy)")] = func() -> void: _shoot(w)
			if table == Registry.weapons and w.has("reload"):
				loads[str(w.get("name", id))] = func() -> void: _reload(w)
	_group("Guns", guns)
	_group("Reloading", loads)
	var steps := {}
	var finds := {}
	var rest := {}
	var keys: Array = Sfx.RECIPES.keys() + Registry.sound_recipes.keys()
	keys.sort()
	for key: String in keys:
		var shown := key + (" *" if not Sfx.recorded(key).is_empty() else "")
		if key.begins_with("step_") or key == "footstep":
			steps[shown.trim_prefix("step_")] = func() -> void: _several(key, 8, 0.36, -2.0)
		elif key.begins_with("pickup"):
			finds[shown] = func() -> void: Sfx.play(key)
		elif not used.has(key):
			rest[shown] = func() -> void: Sfx.play(key)
	_group("Steps", steps)
	_group("Picking up", finds)
	_group("The rest", rest)


func _group(title: String, those: Dictionary) -> void:
	var q := _filter.text.to_lower()
	var names := those.keys().filter(func(n: String) -> bool: return q == "" or n.to_lower().contains(q) or title.to_lower().contains(q))
	if names.is_empty():
		return
	_sounds.add_child(UiKit.label(title, 16, UiKit.GOLD))
	var f := _flow(_sounds)
	for n: String in names:
		f.add_child(UiKit.button(n, those[n]))


func _several(key: String, times: int, each: float, db := 0.0) -> void:
	_run += 1
	var mine := _run
	for i in times:
		if mine != _run or not is_inside_tree():
			return
		Sfx.play(key, db)
		await get_tree().create_timer(each).timeout


func _shoot(w: Dictionary) -> void:
	var rate := maxf(float(w.get("rate", 0.3)), 0.05)
	_several(str(w.sound), clampi(int(0.9 / rate), 1, 10) if w.get("auto") == true or rate < 0.2 else 2, maxf(rate, 0.05))


func _reload(w: Dictionary) -> void:
	_run += 1
	var mine := _run
	var long := float(w.get("reload", 1.5))
	var cues: Array = w.get("reload_cues", [[0.15, "reload_out"], [0.7, "reload_in"]])
	if w.get("reload_style", "mag") == "shells":
		cues = [[0.2, "shell_in"], [1.2, "shell_in"], [2.2, "shell_in"], [2.9, "pump"]]
	var t := 0.0
	for c: Array in cues:
		await get_tree().create_timer(maxf(float(c[0]) * long - t, 0.01)).timeout
		if mine != _run or not is_inside_tree():
			return
		t = float(c[0]) * long
		Sfx.play(str(c[1]))
