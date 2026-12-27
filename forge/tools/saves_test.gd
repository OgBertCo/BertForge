extends Node
## Scripted checks for saves and save slots (BERT-FORGE §13.11), in a folder of its own.
##   godot --path . res://forge/tools/saves_test.tscn [-- --only=files|slots|menu|story]

const DIR := "user://saves_test"
var results := []
var dir := ""


func _ready() -> void:
	var only := str(Game.args.get("only", ""))
	dir = "%s%s/" % [DIR, only]                    # parts can run side by side
	SaveSlots.start_clean(dir)
	SaveSlots.begin()
	for part: Array in [["files", _files], ["slots", _slots], ["menu", _menu], ["story", _story]]:
		if only == "" or only == part[0]:
			await (part[1] as Callable).call()
	SaveSlots.start_clean(dir)
	for n in range(2, SaveSlots.MOST + 1):
		if DirAccess.dir_exists_absolute(dir + "slot_%d" % n):
			DirAccess.remove_absolute(dir + "slot_%d" % n)
	DirAccess.remove_absolute(dir)
	check("nothing of the test is left behind", not DirAccess.dir_exists_absolute(dir))
	for r in results:
		print(("PASS  " if r[1] else "FAIL  ") + str(r[0]))
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("saves test: %d checks, %d failed" % [results.size(), fails])
	get_tree().quit(1 if fails > 0 else 0)


func check(name: String, ok: bool) -> void:
	results.append([name, ok])


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## What a crash in the middle of writing leaves: half a file.
func _spoil(path: String) -> void:
	var b := FileAccess.get_file_as_bytes(path)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(b.slice(0, b.size() / 2))
	f.close()


# ------------------------------------------------------------------ one file

func _files() -> void:
	for kind: String in ["json", "dat"]:
		var p := "%sone.%s" % [dir, kind]
		check("%s: nothing there yet" % kind, SafeFile.read(p).is_empty() and not SafeFile.exists(p) and SafeFile.trouble(p) == "")
		check("%s: it's written and read" % kind, SafeFile.write(p, {"a": "first", "n": [1.0, 2.0]}) and SafeFile.read(p) == {"a": "first", "n": [1.0, 2.0]})
		SafeFile.write(p, {"a": "second"})
		check("%s: nothing half done is left lying" % kind, SafeFile.read(p).a == "second" and not FileAccess.file_exists(p + ".tmp") and FileAccess.file_exists(p + ".bak"))
		_spoil(p)
		check("%s: a damaged save falls back on the one before" % kind, SafeFile.trouble(p) == "older" and SafeFile.read(p).get("a") == "first" and SafeFile.exists(p))
		SafeFile.write(p, {"a": "third"})
		check("%s: writing over it keeps the good spare and the damaged one too" % kind, SafeFile.read(p).a == "third" and SafeFile.trouble(p) == "" and FileAccess.file_exists(p + ".broken") and SafeFile._look(p + ".bak", p).a == "first")
		_spoil(p)
		_spoil(p + ".bak")
		check("%s: both damaged: it says so instead of starting afresh" % kind, SafeFile.trouble(p) == "lost" and SafeFile.read(p).is_empty())
		SafeFile.remove(p)
		check("%s: removing it leaves no spare to come back from the dead" % kind, not [p, p + ".bak", p + ".tmp", p + ".broken"].any(FileAccess.file_exists))
		SafeFile.write(p, {"a": "new"})
		DirAccess.rename_absolute(p, p + ".tmp")
		check("%s: the computer went off just before the last step" % kind, SafeFile.exists(p) and SafeFile.read(p).get("a") == "new")
		SafeFile.remove(p)
	var old := FileAccess.open(dir + "old.dat", FileAccess.WRITE)
	old.store_var({"best": {"m": 1}})
	old.close()
	check("files of games made before 1.15 can be read", SafeFile.read(dir + "old.dat") == {"best": {"m": 1}})
	check("somewhere that can't be written says no", not SafeFile.write(dir + "old.dat/x.dat", {"a": 1}))       # old.dat is a file, on every system
	SafeFile.remove(dir + "old.dat")


# ------------------------------------------------------------------ slots

func _finish(mission: String, time := 60.0) -> void:
	Campaign.finished({"mission": mission}, {"time": time, "kills": 1}, {})


func _slots() -> void:
	check("the first slot is where saves always were", SaveSlots.current == 1 and SaveSlots.path("save.json") == dir + "save.json" and Campaign.save_path == dir + "campaign.dat")
	check("the others have a folder", SaveSlots.path("save.json", 2) == dir + "slot_2/save.json")
	if not SaveSlots.on():
		print("SKIP  slots: this game has one")
		return
	check("all of them are empty", range(1, SaveSlots.count() + 1).all(SaveSlots.is_empty) and SaveSlots.first_empty() == 1)
	_finish("m1")
	Hints.learn("h1")
	Story.new_game()
	Life.money = 777
	Story.set_flag("met", true)
	Story.save_game()
	SaveSlots.tick(130.0)
	SaveSlots.touch()
	check("a slot says what's in it", not SaveSlots.is_empty(1) and SaveSlots.about(1).story.money == 777 and SaveSlots.about(1).missions == 1 and SaveSlots.words(1).any(func(t: String) -> bool: return t.contains("2 min")))
	SaveSlots.use(2)
	check("another one starts from nothing", Campaign.best("m1").is_empty() and not Hints.known("h1") and not Story.has_save() and not Story.started and Story.get_flag("met") == false and Life.money != 777)
	_finish("m2")
	Hints.learn("h2")
	if Progress.on():
		Progress.add_xp(TestKit.hero(), 500)
	SaveSlots.use(1)
	check("the first is as it was", not Campaign.best("m1").is_empty() and Campaign.best("m2").is_empty() and Hints.known("h1") and not Hints.known("h2") and Story.load_game() and Life.money == 777 and Story.get_flag("met") == true)
	check("experience too", not Progress.on() or (int(Progress.page(TestKit.hero()).xp) == 0 and SaveSlots.about(2).level > 1))
	SaveSlots.rename(2, "  Somebody else's  ")
	SaveSlots.use(2)
	SaveSlots._about = {}
	SaveSlots.current = 1
	SaveSlots.begin()
	check("the game opens in the slot it was left in, with its name", SaveSlots.current == 2 and SaveSlots.name_of(2) == "Somebody else's" and not Campaign.best("m2").is_empty())
	if SaveSlots.count() > 2:
		SaveSlots.copy(1, SaveSlots.first_empty())
		check("a copy has everything", SaveSlots.about(3).story.money == 777 and SaveSlots.about(3).missions == 1 and SaveSlots.name_of(3) == "Slot 1, copy" and SaveSlots.first_empty() == 0)
		SaveSlots.use(3)
		_finish("m3")
		Life.money = 5
		Story.save_game()
		check("and goes its own way", SaveSlots.about(3).missions == 2 and SaveSlots.about(1).missions == 1 and SaveSlots.about(1).story.money == 777)
	SaveSlots.use(1)
	SaveSlots.wipe(1)
	check("emptied while it's being played: nothing is left, in memory either", SaveSlots.is_empty(1) and Campaign.best("m1").is_empty() and not Hints.known("h1") and not Story.has_save() and not SaveSlots.is_empty(2))
	_spoil(dir + "slot_2/campaign.dat")
	SaveSlots.use(2)
	check("a damaged file in one doesn't stop the game", Campaign.best("nothing").is_empty())
	for n in range(1, SaveSlots.count() + 1):
		SaveSlots.wipe(n)
	SaveSlots.use(1)


# ------------------------------------------------------------------ the menu

func _press(on: Node, text: String) -> bool:
	for b: Button in on.find_children("*", "Button", true, false):
		if b.text.begins_with(text) and b.is_visible_in_tree() and not b.disabled:
			b.pressed.emit()
			return true
	return false


func _panel() -> ModalPanel:
	for m: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if m is ModalPanel and not (m as ModalPanel)._closed:
			return m
	return null


func _menu() -> void:
	if not SaveSlots.on():
		print("SKIP  menu: this game has one slot")
		return
	_finish("m1")
	var menu: Control = load("res://game/scenes/main_menu.tscn").instantiate()
	add_child(menu)
	await _frames(3)
	check("the menu says which slot it is", _press(menu, "Save slot: Slot 1"))
	await _frames(2)
	var ui := _panel()
	check("and opens them all", ui is SlotsUI and ui.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Play with this one").size() == SaveSlots.count())
	check("an empty slot offers nothing to copy", ui.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Copy").size() == 1)
	_press(ui, "Copy")
	await _frames(2)
	check("Copy fills the next one", not SaveSlots.is_empty(2))
	_press(ui, "Empty")
	await _frames(2)
	check("Empty asks first", not SaveSlots.is_empty(1) and _press(ui, "Keep it"))
	await _frames(2)
	_press(ui, "Empty")
	await _frames(2)
	_press(ui, "Empty it")
	await _frames(2)
	check("and then does it", SaveSlots.is_empty(1) and not SaveSlots.is_empty(2))
	_press(ui, "Rename")
	await _frames(2)
	var edit: LineEdit = ui.find_children("*", "LineEdit", true, false)[0]
	edit.text = "Mine"
	_press(ui, "OK")
	await _frames(2)
	check("Rename", SaveSlots.name_of(1) == "Mine")
	_press(ui, "Play with this one")          # the first that isn't this one: slot 2
	await _frames(3)
	check("Play with this one", SaveSlots.current == 2 and _panel() == null and not Campaign.best("m1").is_empty() and _press(menu, "Save slot: Slot 1, copy"))
	await _frames(2)
	_panel().close()
	await _frames(2)
	if menu._has_page("story"):
		menu._show("story")
		check("no story yet: nothing to continue", not _press(menu, "Continue"))
		Story.new_game()
		Life.day = 6
		Story.save_game()
		menu._again("story", menu._story_page)
		await _frames(2)
		check("the story page says how far it is", menu._pages.story.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.contains("day 6")))
		_press(menu, "New game")
		await _frames(2)
		var ask := _panel()
		check("New game asks before it takes a story's place", ask != null and _press(ask, "Back") and Story.has_save())
		await _frames(2)
		_spoil(Story.save_path)
		SafeFile.remove(Story.save_path + ".bak")
		menu._again("story", menu._story_page)
		await _frames(2)
		check("a story that can't be read isn't offered", not _press(menu, "Continue") and menu._pages.story.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.contains("damaged")))
	menu.queue_free()
	await _frames(2)
	for n in range(1, SaveSlots.count() + 1):
		SaveSlots.wipe(n)
	SaveSlots.use(1)


# ------------------------------------------------------------------ the story saves itself

func _story() -> void:
	if TestKit.lacks("story", {"levels": [Registry.path("hub_level")]}):
		return
	var was: Variant = Game.settings.autosave
	for on: bool in [false, true]:
		Game.settings.autosave = on
		SaveSlots.wipe(1)
		Story.new_game()
		Life.money = 321
		Game.params = {"returning": true}
		var hub: Node = load(Registry.path("hub_scene", "res://game/scenes/hub.tscn")).instantiate()
		add_child(hub)
		await _frames(6)
		check("back from a mission: %s" % ("the story saves itself" if on else "nothing is saved if they'd rather not"), Story.has_save() == on)
		if on:
			Life.money = 654
			hub._notification(NOTIFICATION_WM_CLOSE_REQUEST)
			check("closing the window saves as well", int(SafeFile.read(Story.save_path).life.money) == 654 and int(SafeFile._look(Story.save_path + ".bak", Story.save_path).life.money) == 321)
			await get_tree().create_timer(0.5).timeout
		hub.queue_free()
		await _frames(3)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	check("and it knows how long they played", SaveSlots.about(1).played > 0.2 and SaveSlots.about(1).last > 1000000)
	Game.settings.autosave = was
	Game.params = {}
	Story.new_game()
	Life.money = 111
	Game.params = {"from_editor": true, "returning": true}
	var trial: Node = load(Registry.path("hub_scene", "res://game/scenes/hub.tscn")).instantiate()
	add_child(trial)
	await _frames(6)
	check("trying a hub from the editor saves nothing", int(SafeFile.read(Story.save_path).life.money) != 111)
	trial.queue_free()
	await _frames(3)
	Game.params = {}
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
