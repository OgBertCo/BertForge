extends Node
## Scripted checks for the languages (BERT-FORGE §13.12): looking texts up, the files, the tool that makes them, switching
## while the game runs, and every menu in a language nobody speaks, to find what was forgotten.
##   godot --path . res://forge/tools/lang_test.tscn [-- --only=words|files|tool|switch|menus|play]

const ART := """
################
#..............#
#..S...........#
#..............#
#......D.......#
#..............#
################
"""
const HERE := "user://lang_test/"

var results := []


func _ready() -> void:
	var only := str(Game.args.get("only", ""))
	Game.settings_path = "user://lang_test%s.cfg" % only      # parts can run side by side
	for part: Array in [["words", _words], ["files", _files], ["tool", _tool], ["switch", _switch], ["menus", _menus], ["play", _play]]:
		if only == "" or only.split(",").has(part[0]):
			await (part[1] as Callable).call()
	Lang.use(Lang.source())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.settings_path))
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("lang test: %d checks, %d failed" % [results.size(), fails])
	Game._save_in = -1.0
	get_tree().quit(1 if fails > 0 else 0)


func check(name: String, ok: bool) -> void:
	results.append([name, ok])
	print(("PASS  " if ok else "FAIL  ") + name)


func frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


## A language of the test's own.
func _made(rows: Dictionary, locale := "eo") -> Translation:
	var t := Translation.new()
	t.locale = locale
	for k: String in rows:
		var ctx := k.get_slice("|", 0) if k.contains("|") else ""
		var id := k.get_slice("|", 1) if k.contains("|") else k
		if rows[k] is Array:
			t.add_plural_message(id, PackedStringArray(rows[k]), ctx)
		else:
			t.add_message(id, rows[k], ctx)
	return t


# ================================================================== words

func _words() -> void:
	Lang.use(Lang.source())
	check("without a translation a text is itself", Lang.t("zz %s down", "Ann") == "zz Ann down" and Lang.t("zz plain") == "zz plain" and Lang.t("") == "")
	check("one of it, or several", Lang.n("%d zz", "%d zzs", 1) == "1 zz" and Lang.n("%d zz", "%d zzs", 3) == "3 zzs")
	Lang.use_table(_made({"zz %s has the %s": "la {1} estas ĉe {0}", "zz card": "karto", "door|zz red": "ruga", "zz red": "ruĝo", "%d zz": ["%d zo", "%d zoj"],
		"zz %02d:%02d by %s": "{2} je {0}:{1}", "zz %s down": "%s falis", "%d zz of %s": ["%d zo de %s", "%d zoj de %s"]}))
	check("with one it's looked up", Lang.t("zz %s down", "Ann") == "Ann falis")
	check("the words can come in another order, and what's put in is looked up as well (%s)" % Lang.t("zz %s has the %s", ["Ann", "zz card"]), Lang.t("zz %s has the %s", ["Ann", "zz card"]) == "la karto estas ĉe Ann")
	check("numbers are written the way the source says", Lang.t("zz %02d:%02d by %s", [3, 7, "Bo"]) == "Bo je 03:07")
	check("a word can mean two things", Lang.c("door", "zz red") == "ruga" and Lang.t("zz red") == "ruĝo" and Lang.c("coat", "zz red") == "ruĝo")
	check("several of it", Lang.n("%d zz", "%d zzs", 1) == "1 zo" and Lang.n("%d zz", "%d zzs", 5) == "5 zoj" and Lang.n("%d zz of %s", "%d zzs of %s", 2, [2, "zz card"]) == "2 zoj de karto")
	# for later: put together here, read somewhere else in another language
	var packed := Lang.later("zz %s has the %s", ["Ann", Lang.later_c("door", "zz red")])
	var many := Lang.later_n("%d zz", "%d zzs", 4)
	check("something for later is said when it's shown", Lang.t(packed) == "la ruga estas ĉe Ann" and Lang.t(many) == "4 zoj" and Lang.open("a %s b" % many) == "a 4 zoj b")
	check("so does a prompt with a key in it", Keys.fill(packed) == "la ruga estas ĉe Ann")
	Lang.use(Lang.source())
	check("and in the language that's on by then", Lang.t(packed) == "zz Ann has the zz red" and Lang.t(many) == "4 zzs")
	check("a plain text isn't touched by it", Lang.open("zz card") == "zz card" and Lang.later("zz card") == "zz card")
	check("nor does a broken one break anything", Lang.t("\u0002t") == "t" and Lang.t("a\u0002x\u001fy\u0003b") == "ab")


# ================================================================== files

func _files() -> void:
	var texts := LangTexts.collect()
	check("there's something to translate (%d in the engine, %d in the game)" % [texts.engine.size(), texts.game.size()], texts.engine.size() > 500)
	check("no text is put together so that nobody could translate it %s" % [texts.glued.slice(0, 3)], texts.glued.is_empty())
	for s: Array in [[Lang.ENGINE, texts.engine], [Lang.folder(), texts.game]]:
		for f in DirAccess.get_files_at(s[0]) if DirAccess.dir_exists_absolute(s[0]) else PackedStringArray():
			if f.get_extension() != "po":
				continue
			var p: String = str(s[0]).path_join(f)
			var po := LangTexts.read(p)
			var r := LangTexts.check(s[1], po, f.get_basename())
			check("%s: %d of %d, nothing wrong %s" % [p.trim_prefix("res://"), r.done, r.of, r.wrong.slice(0, 3)], r.wrong.is_empty())
			var t := load(p) as Translation
			var known := t != null and t.locale == f.get_basename()
			for k: String in po if known else {}:
				if k != "" and not po[k].get("fuzzy", false) and str(po[k].said[0]) != "":
					known = str(t.get_message(po[k].id, po[k].get("ctx", ""))) == str(po[k].said[0])
					if not known:
						print("      ", k)
						break
			check("  and the engine reads it the same way", known)


# ================================================================== the tool

func _tool() -> void:
	DirAccess.make_dir_recursive_absolute(HERE)
	var p := HERE + "de.po"
	var row := func(id: String, many := "", ctx := "") -> Dictionary: return {"ctx": ctx, "id": id, "many": many, "where": ["here"]}
	var texts := {"Open \"it\"\nnow": row.call("Open \"it\"\nnow"), "%d door": row.call("%d door", "%d doors"), LangTexts.key("key", "Left"): row.call("Left", "", "key"), "Press the button twice": row.call("Press the button twice")}
	var first := LangTexts.write(p, "de", texts, {})
	check("a new file has every text, untranslated", first["new"] == 4 and LangTexts.check(texts, LangTexts.read(p), "de").missing.size() == 4)
	var po := LangTexts.read(p)
	po["Open \"it\"\nnow"].said = ["\"Es\"\nöffnen"]
	po["%d door"].said = ["%d Tür", "%d Türen"]
	po[LangTexts.key("key", "Left")].said = ["Links"]
	po["Press the button twice"].said = ["Drück den Knopf zweimal"]
	LangTexts.write(p, "de", texts, po)
	var again := LangTexts.read(p)
	check("what's written is read back the same", LangTexts.check(texts, again, "de").done == 4 and again["Open \"it\"\nnow"].said == ["\"Es\"\nöffnen"] and again["%d door"].said == ["%d Tür", "%d Türen"])
	var t := ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_IGNORE) as Translation
	check("Godot reads the file", t != null and str(t.get_plural_message("%d door", "%d doors", 2)) == "%d Türen" and str(t.get_message("Left", "key")) == "Links")
	texts.erase("Press the button twice")
	texts["Press the button twice!"] = row.call("Press the button twice!")
	texts.erase(LangTexts.key("key", "Left"))
	var d := LangTexts.write(p, "de", texts, again)
	var third := LangTexts.read(p)
	check("a text that changed a little keeps its translation, to be looked at", d.changed == 1 and third["Press the button twice!"].get("fuzzy", false) and third["Press the button twice!"].said == ["Drück den Knopf zweimal"])
	check("one that's gone is only commented out", d.gone == 1 and FileAccess.get_file_as_string(p).contains("#~ msgid \"Left\""))
	for bad: Array in [["%s has %d", "%d hat %s"], ["%s has %d", "{0} hat"], ["Press {key:jump}", "Drück Springen"], ["%d %%", "%d %"], ["a ", "a"], ["%s and %s", "{0} und %s"]]:
		check("it finds what's wrong with \"%s\"" % bad[1], LangTexts.wrong_with(bad[0], bad[1]) != "")
	for good: Array in [["%s has %d", "%s hat %d"], ["%s has %d", "{1} hat {0}"], ["Press {key:jump}", "{key:jump} drücken"], ["%d %%", "%d %%"]]:
		check("and has nothing against \"%s\"" % good[1], LangTexts.wrong_with(good[0], good[1]) == "")
	for f in DirAccess.get_files_at(HERE):
		DirAccess.remove_absolute(HERE + f)
	DirAccess.remove_absolute(HERE)


# ================================================================== switching

func _switch() -> void:
	var all := Lang.languages()
	check("the game's own language comes first %s" % [all], all[0] == Lang.source())
	check("there's a setting for it if there's more than one", SettingsTable.offered("language") == (all.size() > 1))
	check("one there isn't falls back to one there is", all.has(Lang.pick("tlh")) and all.has(Lang.pick("auto")))
	for code in all:
		check("%s has a name for itself" % code, Lang.name_of(code) != "" and Lang.name_of(code) != code)
	# whatever languages the game has, the engine's own can be switched to
	var l := UiKit.label("Resume")
	add_child(l)
	var told := [0]
	var hear := func() -> void: told[0] += 1
	Game.language_changed.connect(hear)
	if all.size() > 1:
		Game.set_setting("language", all[1])
		await frames()
		check("the setting switches at once, and says so", Lang.current == all[1] and TranslationServer.get_locale() == all[1] and told[0] == 1)
		check("a label shows it (%s)" % l.atr(l.text), l.atr(l.text) != "Resume" and l.text == "Resume")
		Lang.pause(true)
		check("the level editor stays in English", l.atr(l.text) == "Resume")
		Lang.pause(false)
		check("and the game goes on in what it was in", l.atr(l.text) != "Resume" and Lang.current == all[1])
		Game.set_setting("language", all[0])
		await frames()
		check("and back", l.atr(l.text) == "Resume" and told[0] == 2)
	else:
		print("SKIP  switching: this game is in one language")
	Game.language_changed.disconnect(hear)
	l.queue_free()


# ================================================================== every menu, in a language nobody speaks

var watch: LangWatch

func _strange() -> void:
	if watch == null:
		watch = LangWatch.new()
		watch.quiet = true
		add_child(watch)
		watch.set_process(false)
	Lang.use(Lang.STRANGE)
	watch.found.clear()
	watch.tight.clear()


func _look() -> void:
	await frames(3)
	watch.look(get_tree().root)


func _all_said(where: String) -> void:
	check("%s: everything on it can be translated %s" % [where, watch.found.keys().slice(0, 4)], watch.found.is_empty())
	check("%s: and there's room for a third more %s" % [where, watch.tight.keys().slice(0, 4)], watch.tight.is_empty())
	watch.found.clear()
	watch.tight.clear()


func _close_all() -> void:
	while ModalPanel.any_open():
		var open := get_tree().root.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is ModalPanel and not n.is_queued_for_deletion())
		if open.is_empty():
			break
		open.back().close()
		await frames(2)


func _menus() -> void:
	if Lang.languages().size() < 2:
		print("SKIP  the menus: this game is in one language")
		return
	_strange()
	var m: Node = (load(Registry.path("main_menu", "res://game/scenes/main_menu.tscn")) as PackedScene).instantiate()
	add_child(m)
	await _look()
	for id: String in m._pages:
		if m._nav.ids().has(id):
			m._nav.turn(id)
			await _look()
	for c: String in Registry.character_order:
		m._select_char(c)
		await _look()
	if m._nav.ids().has("arena"):
		m._nav.turn("arena")
		for i: int in m._match._what.item_count:
			m._match._what.select(i)
			m._match._what.item_selected.emit(i)
			await _look()
	_all_said("the main menu")
	m.queue_free()
	await frames()
	for p: Array in SettingsTable.pages():
		SettingsView.last_page = p[0]
		var s := SettingsMenu.open()
		await _look()
		s.close()
		await frames(2)
	_all_said("the settings")
	for id: String in Registry.items.keys().slice(0, 4):
		Life.add_item(id, 2)
	for q: String in Registry.quests:
		Story.start_quest(q)
	var opens := {"what you carry": func() -> void: InventoryUI.open(), "quests": func() -> void: InventoryUI.open("quests"), "people": func() -> void: InventoryUI.open("people"),
		"needs": func() -> void: InventoryUI.open("needs"), "the pause menu": func() -> void: PauseMenu.open_menu([["Save game", func() -> void: pass]], func() -> void: pass),
		"jobs": func() -> void: JobBoardUI.open(), "saves": func() -> void: SlotsUI.open(), "upgrades": func() -> void: UpgradesUI.open()}
	if not Registry.shops.is_empty():
		opens["a shop"] = func() -> void: ShopUI.open(Registry.shops.keys()[0])
	for id: String in opens:
		(opens[id] as Callable).call()
		await _look()
		await _close_all()
		_all_said(id)


# ================================================================== and a mission

func _play() -> void:
	if Lang.languages().size() < 2:
		print("SKIP  a mission: this game is in one language")
		return
	_strange()
	var d := LevelData.parse(ART)
	d.meta = {"name": "Resume", "mode": "mission", "themes": ["facility"], "objectives": [{"type": "event", "event": "never", "text": "Resume"}]}
	Game.params = {"level_data": d, "runner": TestKit.hero()}
	var scene: MissionScene = (load("res://game/scenes/mission.tscn") as PackedScene).instantiate()
	add_child(scene)
	await get_tree().create_timer(0.6, true, false, true).timeout
	HUD.toast(Lang.t("The %s door is unlocked", Lang.c("door", "red")))
	scene.hud.banner(Lang.later("The %s door is unlocked", Lang.later_c("door", "red")))
	await _look()
	var said := ""
	for l: Label in scene.hud.find_children("*", "Label", true, false):
		said += l.atr(l.text) + "\n"
	check("the objective is translated", said.contains(LangTexts.bend("Resume")))
	_all_said("a mission's screen")
	scene.queue_free()
	await frames()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
