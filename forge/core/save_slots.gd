class_name SaveSlots
extends RefCounted
## Save slots (BERT-FORGE §13.11): each has a story, campaigns with their checkpoint, experience and known prompts of its own,
## so several people, or one person twice, can play the same game. Settings and keys are the computer's, not a slot's.
## The manifest says how many there are (SAVE_SLOTS, 3; 1: the game has no slots, and nothing shows). The first slot is the
## files a game always had, in user://; the others have a folder, user://slot_2/ and so on. A game that keeps something
## else per slot names the file in the manifest's SAVE_FILES and asks for SaveSlots.path("mine.json").

const FILES := {"story": "save.json", "campaign": "campaign.dat", "progress": "progress.dat", "hints": "hints.dat"}
const MOST := 9

static var root := "user://"           # tests and screenshots have a folder of their own (Game)
static var current := 1
static var _about := {}                # slot -> {name, played (s), last (unix time), runner}
static var _unsaved := 0.0             # seconds played since that was last written


static func count() -> int:
	var c: Dictionary = Registry.manifest.get_script_constant_map() if Registry.manifest else {}
	return clampi(int(c.get("SAVE_SLOTS", 3)), 1, MOST)


static func on() -> bool:
	return count() > 1


# ------------------------------------------------------------------ whose turn it is

## At the start of the game: the slot it was left in.
static func begin() -> void:
	_about = {}
	var f := ConfigFile.new()
	if f.load(root + "slots.cfg") == OK:
		current = int(f.get_value("slots", "current", 1))
		for n in range(1, count() + 1):
			var d: Variant = f.get_value("slots", "slot_%d" % n, {})
			if d is Dictionary:
				_about[n] = d
	else:
		current = 1
	current = clampi(current, 1, count())
	_point()


## Plays with this one from now on. For the main menu: whatever is going on elsewhere isn't saved first.
static func use(n: int) -> void:
	touch()
	current = clampi(n, 1, count())
	_unsaved = 0.0
	_point()
	_write()


static func _point() -> void:
	Story.save_path = path(FILES.story)
	Campaign.save_path = path(FILES.campaign)
	Progress.save_path = path(FILES.progress)
	Hints.save_path = path(FILES.hints)
	Campaign.read_again()
	Progress.read_again()
	Hints.read_again()
	Story.forget()
	var who := str(_of(current).get("runner", ""))
	if Registry.characters.has(who):
		Game.runner = who


## Where a file of a slot is.
static func path(file: String, n := current) -> String:
	return root + ("" if n == 1 else "slot_%d/" % n) + file


static func _files() -> Array:
	var c: Dictionary = Registry.manifest.get_script_constant_map() if Registry.manifest else {}
	return FILES.values() + Array(c.get("SAVE_FILES", []))


# ------------------------------------------------------------------ what the menu says about them

static func _of(n: int) -> Dictionary:
	if not _about.has(n):
		_about[n] = {}
	return _about[n]


static func name_of(n: int) -> String:
	var s := str(_of(n).get("name", ""))
	return s if s != "" else Lang.t("Slot %d", n)


static func rename(n: int, to: String) -> void:
	_of(n)["name"] = to.strip_edges().left(24)
	_write()


static func is_empty(n: int) -> bool:
	return FILES.values().all(func(f: String) -> bool: return f == FILES.hints or read_of(n, f).is_empty()) and SafeFile.trouble(path(FILES.story, n)) == ""


static func read_of(n: int, file: String) -> Dictionary:
	return SafeFile.read(path(file, n))


## {empty, name, played, last, story {day, money, who, step}, missions (how many were ever finished), going (the mission a
## checkpoint waits in), level, trouble}
static func about(n: int) -> Dictionary:
	var out := {"empty": is_empty(n), "name": name_of(n), "played": float(_of(n).get("played", 0.0)), "last": int(_of(n).get("last", 0)),
		"story": {}, "missions": 0, "going": "", "level": 0, "trouble": SafeFile.trouble(path(FILES.story, n))}
	var s := read_of(n, FILES.story)
	if not s.is_empty():
		var life: Dictionary = s.get("life", {})
		out.story = {"day": int(life.get("day", 1)), "money": int(life.get("money", 0)), "who": str(s.get("runner", ""))}
	var c := read_of(n, FILES.campaign)
	out.missions = (c.get("best", {}) as Dictionary).size()
	out.going = Campaign.name_of(c.get("saved", {}))
	for b: Dictionary in [read_of(n, FILES.progress), s.get("progress", {})]:
		for who: String in b:
			out.level = maxi(out.level, Progress.level_at(int((b[who] as Dictionary).get("xp", 0))))
	return out


## The same in words, a line for the story and one for the rest.
static func words(n: int) -> Array:
	var a := about(n)
	if a.empty:
		return [Lang.c("slot", "Empty")]
	var out := []
	var s: Dictionary = a.story
	if not s.is_empty():
		out.append(Lang.t("Story: %s, day %d, $%d", [Registry.character(s.who).get("name", s.who), s.day, s.money]))
	var more := []
	if a.missions > 0:
		more.append(Lang.n("%d mission finished", "%d missions finished", a.missions))
	if a.going != "":
		more.append(Lang.t("in the middle of %s", a.going))
	if a.level > 1 and Progress.on():
		more.append(Lang.t("level %d", a.level))
	if not more.is_empty():
		var t := ", ".join(more)
		out.append(t.left(1).to_upper() + t.substr(1))
	var when := []
	if a.played >= 60.0:
		when.append(Lang.t("played %s", _long(a.played)))
	if a.last > 0:
		when.append(Lang.t("last on %s", _day(a.last)))
	if not when.is_empty():
		var t := ", ".join(when)
		out.append(t.left(1).to_upper() + t.substr(1))
	if a.trouble == "older":
		out.append(Lang.t("The newest save is damaged. The one before it is used."))
	elif a.trouble == "lost":
		out.append(Lang.t("The story's save is damaged and can't be read."))
	return out


static func _long(sec: float) -> String:
	var m := int(sec / 60.0)
	return Lang.t("%d min", m) if m < 60 else Lang.t("%d h %d min", [m / 60, m % 60])


static func _day(unix: int) -> String:
	var t := Time.get_datetime_dict_from_unix_time(unix + int(Time.get_time_zone_from_system().bias) * 60)
	return Lang.t("%04d-%02d-%02d at %02d:%02d", [t.year, t.month, t.day, t.hour, t.minute])


# ------------------------------------------------------------------ copying and throwing away

static func first_empty() -> int:
	for n in range(1, count() + 1):
		if is_empty(n):
			return n
	return 0


static func copy(from: int, to: int) -> void:
	if from == to:
		return
	touch()
	wipe(to)
	for f: String in _files():
		SafeFile.copy(path(f, from), path(f, to))
	var d := _of(from).duplicate()
	d["name"] = Lang.t("%s, copy", name_of(from)).left(24)
	_about[to] = d
	_write()
	if to == current:
		_point()


static func wipe(n: int) -> void:
	for f: String in _files():
		SafeFile.remove(path(f, n))
	_about[n] = {}
	if n == current:
		_unsaved = 0.0
		_point()
	_write()


# ------------------------------------------------------------------ keeping count

## Called by missions and the hub every frame they're played.
static func tick(real: float) -> void:
	_unsaved += real


## They have been playing: how long, and when it was.
static func touch() -> void:
	if _unsaved <= 0.0:
		return
	var d := _of(current)
	d["played"] = float(d.get("played", 0.0)) + _unsaved
	d["last"] = int(Time.get_unix_time_from_system())
	d["runner"] = Game.runner
	_unsaved = 0.0
	_write()


static func _write() -> void:
	var f := ConfigFile.new()
	f.set_value("slots", "current", current)
	for n: int in _about:
		if not (_about[n] as Dictionary).is_empty():
			f.set_value("slots", "slot_%d" % n, _about[n])
	DirAccess.make_dir_recursive_absolute(root)
	f.save(root + "slots.cfg")


## For tools: that folder goes again when they're done.
static func throw_away() -> void:
	if not root.begins_with("user://tools_saves/"):
		return
	for n in range(MOST, 0, -1):
		if DirAccess.dir_exists_absolute(path("", n)):
			for f in DirAccess.get_files_at(path("", n)):
				DirAccess.remove_absolute(path("", n) + f)
			DirAccess.remove_absolute(path("", n))


## For tools: a folder of their own, and nothing in it yet.
static func start_clean(folder: String) -> void:
	throw_away()
	root = folder
	for n in range(1, MOST + 1):
		for f: String in _files():
			SafeFile.remove(path(f, n))
	if FileAccess.file_exists(root + "slots.cfg"):
		DirAccess.remove_absolute(root + "slots.cfg")
