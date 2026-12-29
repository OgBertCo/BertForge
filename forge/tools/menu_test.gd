extends Node
## Scripted checks for menus without a mouse (BERT-FORGE §13.6), with real controller and key events: every
## control of every menu can be reached, everything does what it should, and nothing leaks into the game.
##   godot --path . res://forge/tools/menu_test.tscn [-- --only=reach|use|keys|play|talk]

const ART := """
################
#..............#
#..............#
#..S...........#
#..............#
#..............#
#..............#
################
"""
const SPEECH := {"start": {"speaker": "Test", "text": "Well?", "choices": [{"text": "One.", "next": "one"}, {"text": "Two.", "next": "two"}]},
	"one": {"text": "You said one.", "next": ""}, "two": {"text": "You said two.", "next": ""}}
var results := []
var scene: MissionScene
var nav: MenuNav


func _ready() -> void:
	nav = Game.menu_nav
	var only := str(Game.args.get("only", ""))
	Game.settings_path = "user://menu_test%s.cfg" % only          # parts can run side by side
	if only == "" or only == "reach":
		await _reach()
	if only == "" or only == "use":
		await _use()
	if only == "" or only == "keys":
		await _keys()
	if only == "" or only == "play":
		await _play()
	if only == "" or only == "talk":
		await _talk()
	Game._save_in = -1.0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.settings_path))
	for r in results:
		print(("PASS  " if r[1] else "FAIL  ") + str(r[0]))
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("menu test: %d checks, %d failed" % [results.size(), fails])
	get_tree().quit(1 if fails > 0 else 0)


func check(what: String, ok: bool) -> void:
	results.append([what, ok])


## A check that needs a picture or a window. CI has neither (--headless), so there it's left out.
func seen(what: String, ok: bool) -> void:
	if Game.no_screen:
		print("SKIP  ", what.get_slice(" (", 0))
	else:
		check(what, ok)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _frames(n := 4) -> void:
	for i in n:
		await get_tree().process_frame


## Presses something for `sec` seconds, as the hardware would, and lets the menu catch up.
func _press(code: String, sec := 0.0) -> void:
	_send(code, true)
	if sec > 0.0:
		await _wait(sec)
	else:
		await get_tree().process_frame
	_send(code, false)
	await _frames()


func _send(code: String, down: bool) -> void:
	Input.parse_input_event(Keys.press_event(code, down))


func _mouse() -> void:
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(20, 0)
	Input.parse_input_event(e)
	await _frames()


func _label(c: Control) -> String:
	if c == null:
		return "nothing"
	return str(c.get("text")) if c is Button or c is LineEdit else c.get_class()


func _at(text: String) -> bool:
	return _label(nav.picked()) == text


func _menu() -> Control:
	var m: Control = (load("res://game/scenes/main_menu.tscn") as PackedScene).instantiate()
	add_child(m)
	return m


func _gone(n: Node) -> void:
	n.queue_free()
	await _frames(2)


# ------------------------------------------------------------------ getting everywhere

## Walks a menu from where it starts, in all four directions, and returns the controls it never got to.
func _missed(root: Control) -> Array:
	await _frames()
	var been := {}
	var todo: Array = [nav.picked()]
	while not todo.is_empty():
		var c: Control = todo.pop_back()
		if c == null or been.has(c):
			continue
		been[c] = true
		nav.pick(c)
		await get_tree().process_frame             # a list that scrolled needs one to move
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if d.x == 0 or not (c is Slider or c is SpinBox):
				todo.append(MenuNav.neighbour(root, c, d))
	return MenuNav.controls(root).filter(func(o: Control) -> bool: return not been.has(o)).map(_label)


func _reach() -> void:
	var m := _menu()
	await _frames()
	check("nothing is picked until a controller is used", not MenuNav.on and nav.picked() == null and not nav._ring.visible)
	await _press("joy:12")
	check("the first press picks the first thing on the page", nav.picked() != null and nav._ring.visible and (m._pages[m._nav.current] as Control).is_ancestor_of(nav.picked()))
	check("the corner says what the buttons do", nav._hint.visible and nav._hint_text.text.contains("A  Choose") and nav._hint_text.text.contains("LB RB  Menu"))
	check("and the line is on the screen", get_viewport().get_visible_rect().encloses(nav._hint.get_global_rect()))
	for id: String in m._pages:
		if id == "settings" or not m._nav.ids().has(id):
			continue
		m._nav.turn(id)
		nav._forget(MenuNav.top())
		var missed := await _missed(m)
		check("main menu, %s: everything can be reached %s" % [id, missed], missed.is_empty())
	await _gone(m)
	for id: String in SettingsTable.pages().map(func(p: Array) -> String: return p[0]):
		SettingsView.last_page = id
		var s := SettingsMenu.open()
		var missed := await _missed(MenuNav.top().root)
		check("settings, %s: everything can be reached %s" % [id, missed], missed.is_empty())
		s.close()
		await _frames(2)
	Life.money = 500
	Life.add_item("coffee", 1)
	Life.add_item("noodles", 2)
	var shown := []
	var opens := [["inventory", func() -> void: InventoryUI.open()],
			["quests", func() -> void: InventoryUI.open("quests")],
			["pause menu", func() -> void: PauseMenu.open_menu([["Save game", func() -> void: pass]], func() -> void: pass)]]
	if not Registry.jobs.is_empty():
		opens.append(["job board", func() -> void: JobBoardUI.open()])
	if not Registry.shops.is_empty():
		opens.append(["shop", func() -> void: ShopUI.open(Registry.shops.keys()[0])])
	for open: Array in opens:
		(open[1] as Callable).call()
		await _frames()
		var n := MenuNav.controls(MenuNav.top().root).size()
		var missed := await _missed(MenuNav.top().root)
		if n < 2 or not missed.is_empty():
			shown.append([open[0], n, missed])
		await _press("joy:1")
		if ModalPanel.any_open():
			shown.append([open[0], "B doesn't close it"])
	check("shop, job board, inventory, quests, pause: everything can be reached, B closes %s" % [shown], shown.is_empty())
	var v: Node = (load(Registry.path("viewer_scene", "res://game/scenes/model_viewer.tscn")) as PackedScene).instantiate()
	add_child(v)
	var left := await _missed(MenuNav.top().root)
	check("model viewer: everything can be reached %s" % [left], left.is_empty())
	await _gone(v)
	await _mouse()


## Letters and numbers with a controller, on the arena page: the name and the number of bots.
func _typing(m: Control) -> void:
	m._nav.turn("arena")
	await _frames()
	var edit: LineEdit = MenuNav.controls(m).filter(func(c: Control) -> bool: return c is LineEdit)[0]
	var name_was := edit.text
	edit.text = "Al"
	nav.pick(edit)
	await _press("joy:0")
	var pad := MenuNav.top().root as Control
	check("A on a text field brings letters", pad != m and nav.picked() is Button and _at("1"))
	await _press("joy:12")
	await _press("joy:0")
	await _press("joy:14")
	await _press("joy:0")
	await _press("joy:2")
	nav.pick(MenuNav.controls(pad).filter(func(c: Control) -> bool: return _label(c) == "Done")[0])
	await _press("joy:0")
	check("typing: Al + q, w, and X takes the w away", edit.text == "Alq" and Game.settings.player_name == "Alq" and nav.picked() == edit)
	edit.text = name_was
	edit.text_changed.emit(name_was)
	var spin: SpinBox = MenuNav.controls(m).filter(func(c: Control) -> bool: return c is SpinBox)[0]
	nav.pick(spin)
	var was := spin.value
	await _press("joy:14")
	check("right counts a number up", spin.value == was + 1.0 and nav.picked() == spin)
	await _press("joy:0")
	pad = MenuNav.top().root
	check("a number field gets digits only", not MenuNav.controls(pad).any(func(c: Control) -> bool: return _label(c) == "q"))
	var typed := float(str(int(spin.value)).left(-1) + "3")       # X takes the last digit away: which number this is depends on the game
	await _press("joy:2")
	nav.pick(MenuNav.controls(pad).filter(func(c: Control) -> bool: return _label(c) == "3")[0])
	await _press("joy:0")
	nav.pick(MenuNav.controls(pad).filter(func(c: Control) -> bool: return _label(c) == "Done")[0])
	await _press("joy:0")
	check("and takes what was typed", spin.value == typed)


# ------------------------------------------------------------------ using it

## Other colours build the page again as well, and this row is in the middle of it.
func _colours(where: String, now: Callable) -> void:
	nav.pick((now.call() as SettingsView).controls.color_vision)
	for want: String in ["red_green", "standard"]:
		await _press("joy:0")
		await _press("joy:12" if want == "red_green" else "joy:11")
		await _press("joy:0")
		await _frames()
		var row: Control = (now.call() as SettingsView).controls.color_vision
		check("%s: with other colours you're still on that row (%s)" % [where, Palette.which], Palette.which == want and nav.picked() == row
			and row.get_global_rect().intersects((now.call() as SettingsView)._scroll.get_global_rect()))


func _use() -> void:
	var m := _menu()
	await _frames()
	await _press("joy:12")
	await _press("joy:10")
	check("RB turns the page", m._nav.current == m._nav.ids()[1] and m._pages[m._nav.current].visible)
	await _press("joy:11")
	await _press("joy:11")
	check("up past the tabs comes round to the last buttons, not to a mission out of sight", _at("Quit") or m._slot != null and m._slot.has_focus())
	await _press("joy:9")
	await _press("joy:9")
	check("LB goes back, and round to the last one", m._nav.current == "settings")
	m._pages.settings.get_child(0).open("game")
	await _press("jaxis:5+", 0.05)
	var view := m._pages.settings.get_child(0) as SettingsView
	check("RT turns the page inside", m._nav.current == "settings" and view.page == SettingsTable.pages()[1][0])
	await _press("jaxis:4+", 0.05)
	check("LT turns it back, and starts at its top", view.page == "game" and nav.picked() == view.controls[SettingsTable.on_page("game")[0]])
	if SettingsTable.offered("language"):                    # it comes first, and the whole page is built again in the new one
		for i in 2:
			var was_in := Lang.current
			await _press("joy:0")
			await _press("joy:12" if i == 0 else "joy:11")
			await _press("joy:12" if i == 0 else "joy:11")
			await _press("joy:0")
			await _frames()
			view = m._pages.settings.get_child(0)
			check("%s language can be chosen, and you're still on it (%s)" % [["another", "and the first"][i], Lang.current], Lang.current != was_in and is_instance_valid(nav.picked()) and nav.picked() == view.controls.language)
		if nav.picked() == view.controls.language:
			await _press("joy:12")
	await _colours("the main menu", func() -> SettingsView: return m._pages.settings.get_child(0))
	view = m._pages.settings.get_child(0)
	nav.pick(view.controls.camera_mode)
	await _frames()
	# a slider
	await _press("joy:12")
	var fov := view.controls.fov as HSlider
	var was: float = Game.settings.fov
	await _press("joy:14")
	check("right moves a slider a little", nav.picked() == fov and Game.settings.fov > was and Game.settings.fov - was <= 2.0)
	was = Game.settings.fov
	await _press("joy:14", 1.0)
	check("and keeps moving while it's held", Game.settings.fov - was > 5.0)
	await _press("joy:13", 2.5)
	check("down to its end", fov.value == fov.min_value)
	check("the line below says what a setting does", view._hint.text == str(SettingsTable.row("fov").hint))
	# a checkbox
	await _press("joy:12")
	var ticked: bool = Game.settings.reflex
	await _press("joy:0")
	check("A ticks a box", nav.picked() == view.controls.reflex and Game.settings.reflex != ticked)
	# a list
	await _press("joy:11")
	await _press("joy:11")
	var cam := view.controls.camera_mode as OptionButton
	await _press("joy:0")
	var open := cam.get_popup().visible
	var row := cam.selected
	await _press("joy:12")
	await _press("joy:1")
	check("A opens a list, B leaves it as it was", open and not cam.get_popup().visible and cam.selected == row and nav.picked() == cam)
	await _press("joy:0")
	await _press("joy:11" if row > 0 else "joy:12")
	await _press("joy:0")
	check("A chooses from it", cam.selected != row and str(Game.settings.camera_mode) == str(SettingsTable.row("camera_mode").options[cam.selected][0]))
	# the stick
	await _press("jaxis:1+", 0.05)
	check("the stick moves one step", nav.picked() == fov)
	_send("jaxis:1+", true)
	await _wait(1.2)
	_send("jaxis:1+", false)
	await _frames()
	var y := nav.picked().global_position.y
	check("and goes on while it's held", y > fov.global_position.y + 100.0)
	await _wait(0.3)
	check("until it's let go", nav.picked().global_position.y == y)
	if m._nav.ids().has("arena"):
		await _typing(m)
	else:
		print("SKIP  typing: this game has no arena page with a name and a number on it")
	# a level file, and a window of Godot's own
	var opened := [""]
	m._pick_file(func(p: String) -> void: opened[0] = p)
	await _frames()
	var n := MenuNav.controls(MenuNav.top().root).size()
	check("level files come as a list", MenuNav.top().root != m and n >= 2)
	if n > 3:
		await _press("joy:12")
	await _press("joy:0")
	check("and A opens one", LevelData.load_file(opened[0]) != null and not ModalPanel.any_open())
	var dialog := ConfirmationDialog.new()
	add_child(dialog)
	dialog.popup_centered()
	await _frames()
	await _press("joy:1")
	check("B closes Godot's own dialogs", not dialog.visible)
	dialog.queue_free()
	await _frames()
	# back to the mouse, and the arrow keys
	await _mouse()
	check("the mouse takes over at once", nav.picked() == null or nav.picked() is SpinBox)
	check("with its pointer", not MenuNav.on and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and m.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_INHERITED)
	m._nav.turn("create")
	nav._forget(MenuNav.top())
	await _press("key:Down")
	await _press("key:Down")
	check("the arrow keys work as well, without the controller's line", _at("Model viewer") and not nav._hint.visible)
	seen("the pointer is out of the way", Input.mouse_mode == Input.MOUSE_MODE_HIDDEN)
	await _press("key:W")
	check("other keys leave it alone", _at("Model viewer"))
	await _mouse()
	var idle := MenuNav.controls(m).filter(func(c: Control) -> bool: return c is Button and not c is OptionButton and not c is CheckBox and c.focus_mode != Control.FOCUS_NONE)
	check("no button keeps the keyboard afterwards", idle.is_empty())
	await _gone(m)
	Game.reset_settings("game")


# ------------------------------------------------------------------ the Keys page

func _keys() -> void:
	var over := SettingsMenu.open("game")
	await _wait(0.4)                                 # a mouse that has just moved takes over while a list is open
	await _colours("over a game", func() -> SettingsView: return over.view)
	over.close()
	await _mouse()
	SettingsView.last_page = "keys"
	var s := SettingsMenu.open()
	await _frames()
	await _press("joy:12")
	var k := s.view._scroll.get_child(0) as KeysView
	check("starts at the first box", nav.picked() == k._boxes.move_forward[0])
	check("the help is for a controller", k._help().begins_with("A on a box"))
	nav.pick(k._boxes.ability_5[2])
	await _frames()
	await _press("joy:0")
	var asked := k.waiting == "ability_5"
	await _press("jaxis:5+", 0.1)
	check("A on a box, then a trigger: it's bound", asked and Keys.in_slot("ability_5", Keys.PAD_SLOT) == "jaxis:5+" and k.waiting == "")
	check("and the page doesn't turn with it", s.view.page == "keys" and nav.picked() == k._boxes.ability_5[2])
	await _press("joy:0")
	await _press("joy:12", 0.7)
	check("the D-pad can be bound too, without moving on", Keys.in_slot("ability_5", Keys.PAD_SLOT) == "joy:12" and nav.picked() == k._boxes.ability_5[2])
	await _press("joy:0")
	await _press("joy:0")
	check("and A itself", Keys.in_slot("ability_5", Keys.PAD_SLOT) == "joy:0" and k.waiting == "")
	await _press("joy:2")
	check("X empties a box", Keys.in_slot("ability_5", Keys.PAD_SLOT) == "")
	await _press("joy:0")
	k._until = 0
	await _frames()
	check("a box that nobody answers stops waiting", k.waiting == "" and Keys.in_slot("ability_5", Keys.PAD_SLOT) == "")
	nav.pick(k._boxes.jump[1])
	await _press("joy:0")
	asked = k.waiting == "jump"
	await _press("joy:1")
	check("B leaves a key as it was, and the menu open", asked and k.waiting == "" and Keys.in_slot("jump", 1) == "" and ModalPanel.any_open())
	Keys.restore_all()
	await _press("joy:1")
	check("B closes the settings", not ModalPanel.any_open())
	await _mouse()


# ------------------------------------------------------------------ over a game

func _start() -> void:
	var d := LevelData.parse(ART)
	d.meta = {"name": "Menu room", "mode": "mission", "themes": ["facility"], "objectives": [{"type": "event", "event": "never", "text": "Stay"}]}
	Game.params = {"level_data": d, "runner": Registry.character_order[0]}
	scene = (load("res://game/scenes/mission.tscn") as PackedScene).instantiate()
	add_child(scene)
	await _wait(1.0)


func _play() -> void:
	await _start()
	var p := scene.player
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _press("joy:6")
	check("the menu button pauses, on the first line", get_tree().paused and _at("Resume"))
	await _press("joy:11")
	check("up from the first is the last", _at("Quit to menu"))
	for i in 10:
		await _press("joy:12")
		if _at("Settings"):
			break
	await _press("joy:0")
	var deep := (MenuNav.top().root as Control).get_parent() is SettingsMenu
	await _press("joy:1")
	check("back from the settings, where you left", deep and _at("Settings") and get_tree().paused)
	_send("joy:1", true)
	await _wait(0.4)
	check("B closes the menu and isn't a crouch", not ModalPanel.any_open() and not get_tree().paused and p.crouch_amt < 0.05)
	_send("joy:1", false)
	await _wait(0.1)
	_send("joy:1", true)
	await _wait(0.4)
	check("the next B is", p.crouch_amt > 0.5)
	_send("joy:1", false)
	await _wait(0.4)
	Game.set_setting("crouch_mode", "toggle")
	await _press("joy:6")
	await _press("joy:1", 0.05)
	await _wait(0.4)
	check("nor when crouch is pressed once", p.crouch_amt < 0.05)
	Game.set_setting("crouch_mode", "hold")
	await _press("joy:6")
	_send("joy:0", true)
	await _wait(0.1)
	_send("joy:0", false)
	await _wait(0.15)
	check("A on Resume doesn't jump", not ModalPanel.any_open() and p.is_on_floor() and p.velocity.y < 0.5)
	seen("the mouse is the game's again", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	await _press("joy:6")
	await _mouse()
	check("a push of the mouse brings the pointer", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and nav.picked() == null)
	await _press("key:Escape")
	# the end screen arrives under a thumb that's still pressing
	var chosen := [""]
	scene.hud.end_screen("OVER", "", false, [["Retry", func() -> void: chosen[0] = "retry"], ["Main menu", func() -> void: chosen[0] = "menu"]])
	scene.player.brain.set("enabled", false)
	for i in 3:
		await _press("joy:0", 0.05)
	check("an end screen isn't clicked away by accident", chosen[0] == "" and nav.picked() == null)
	await _wait(0.8)
	var first := _at("Retry")
	await _press("joy:12")
	await _press("joy:0")
	check("but can be used a moment later", first and chosen[0] == "menu")
	# however much there is to say, one can get out of it
	var many := [["Name", "Kills"]]
	for i in 300:
		many.append(["Somebody %d" % i, i])
	for big: Array in [["a very long text", "word ".repeat(4000), null], ["three hundred players", "", ScoreTable.new()]]:
		if big[2]:
			(big[2] as ScoreTable).tell(many, 3)
		scene.hud.end_screen("OVER", big[1], false, [["Retry", func() -> void: pass], ["Main menu", func() -> void: pass]], big[2])
		await _frames()
		await _wait(0.2)
		var window := scene.get_viewport().get_visible_rect()
		var ways := scene.hud._end.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree())
		check("the buttons are in sight under %s" % big[0], ways.size() == 2 and ways.all(func(b: Button) -> bool: return window.encloses(b.get_global_rect())))
		var scroll: ScrollContainer = scene.hud._end.find_children("*", "FitScroll", true, false)[0]
		var was := scroll.scroll_vertical
		Input.action_press("ui_page_down")
		await _wait(0.3)
		Input.action_release("ui_page_down")
		check("which can be scrolled", was == 0 and scroll.scroll_vertical > 50)
	scene.hud.end_screen("OVER", "One line.", false, [["Retry", func() -> void: pass]])
	await _frames()
	await _wait(0.2)
	var short: ScrollContainer = scene.hud._end.find_children("*", "FitScroll", true, false)[0]
	check("a short one is as small as it was", short.size.y < 60.0 and not short.get_v_scroll_bar().visible)
	await _gone(scene)
	get_tree().paused = false
	await _mouse()


# ------------------------------------------------------------------ talking

func _talk() -> void:
	await _start()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	MenuNav.on = true
	Keys.using_pad = true
	var box := DialogueBox.new()
	box.tree_data = SPEECH
	add_child(box)
	await _frames(1)
	for i in 3:
		await _press("joy:0")
	check("hurrying the text along doesn't choose for you", box._node == SPEECH.start and not box._typing)
	await _wait(0.5)
	check("then the first answer is picked", _at("1.  One."))
	await _press("joy:12")
	await _press("joy:0")
	check("A gives the second", box._node == SPEECH.two)
	await _press("joy:0")
	await _frames()
	await _press("joy:0")
	await _wait(0.2)
	check("and A ends the talk, without a jump", not ModalPanel.any_open() and scene.player.is_on_floor() and scene.player.velocity.y < 0.5)
	var c := Cutscene.play_data({"key": "b", "steps": [["wait", 1.5]]})
	await _wait(0.4)
	await _press("joy:1")
	await _wait(0.3)
	check("B doesn't skip a scene", is_instance_valid(c) and Cutscene.active())
	await _press("joy:6")
	await _wait(0.8)
	check("the menu button does", not Cutscene.active())
	await _gone(scene)
	await _mouse()
