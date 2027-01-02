class_name LangTexts
extends RefCounted
## Finds everything a player can read (BERT-FORGE §13.12), for forge/tools/lang.tscn: in the scripts, the tables and the
## levels. Reads and writes .po files, and knows what's wrong with a translation.
##
## A text is {"ctx", "id", "many", "where": [...]}; its key is ctx + EOT + id, as gettext has it.

const EOT := "\u0004"
## What's text in a table, wherever it stands. A list under one of them is a list of texts.
const KEYS := ["name", "pair_name", "role", "desc", "text", "label", "say", "line", "prompt", "freed_line", "hint", "storey_names", "title", "subtitle", "speaker", "lines", "places", "says"]
## What somebody says now and then: text where there's a list of them, something else where there isn't.
const LISTS := ["join", "fight", "down", "up", "wait", "come", "go", "leave", "wonder", "lost", "shout", "body", "alarm"]
## Parts of tables nobody but the game itself reads.
const NOT_IN := ["marks", "wires", "themes", "grounds", "sculpts", "bodies", "ability_icons", "enemy_groups", "decor_groups", "cutscene_poses", "vox_dirs", "paths", "settings_table", "manifest", "env", "hulls"]
## Calls whose first text is shown as it is (or its first two).
const SHOWN := ["UiKit.label", "UiKit.button", "title", "HUD.toast", "HUD.banner", "HUD.subtitle_line", "say", "banner", "fail", "_fail", "notice.emit", "add_item", "add_tab", "_row", "_say", "hint",
	"TabRow.new", "_status", "bark", "end_screen", "_results"]
## At the end of a line whose texts stay as they are.
const KEEP := "# not translated"
const SET := ["text", "tooltip_text", "placeholder_text", "focus_prompt", "wait_text"]
const KEY_WORDS := ["Space", "Shift", "Ctrl", "Alt", "Enter", "Tab", "Backspace", "Up", "Down", "Left", "Right", "Home", "End", "Insert", "Delete", "Windows", "Menu", "L stick up", "L stick down",
	"L stick left", "L stick right", "R stick up", "R stick down", "R stick left", "R stick right"]

var engine := {}          # key -> text
var game := {}
var glued: Array[String] = []         # places where a text is put together so that it can't be translated


static func key(ctx: String, id: String) -> String:
	return ctx + EOT + id if ctx != "" else id


func _add(to: Dictionary, ctx: String, id: String, where: String, many := "") -> void:
	if id.strip_edges() == "" or ctx == "" and not _readable(id):
		return
	if to == game and engine.has(key(ctx, id)):
		return
	var k := key(ctx, id)
	if not to.has(k):
		to[k] = {"ctx": ctx, "id": id, "many": many, "where": []}
	if many != "":
		to[k].many = many
	if (to[k].where as Array).size() < 3 and not (to[k].where as Array).has(where):
		to[k].where.append(where)


## Something with a word in it. "%d m" and "x%d" are the same everywhere.
static func _readable(s: String) -> bool:
	var letters := 0
	for ch in _HOLES.sub(s, "", true):
		letters += int(ch.to_lower() != ch.to_upper())
	return letters > 1


static var _HOLES := RegEx.create_from_string("%[-0-9.]*[a-z]|%%|\\{[a-z0-9_:]+\\}")


# ------------------------------------------------------------------ collecting

static func collect() -> LangTexts:
	var out := LangTexts.new()
	out._engine_tables()
	for p in files("res://forge", ".gd"):
		if not p.begins_with("res://forge/tools/") and not p.begins_with("res://forge/editor/") and not p.begins_with("res://forge/starter/"):
			out._script(p, out.engine)
	out._game_tables()
	for p in files("res://game", ".gd"):
		if not p.begins_with("res://game/tools/") and not p.begins_with("res://game/defs/"):
			out._script(p, out.game)
	for p in files("res://game", ".json"):
		if FileAccess.file_exists(p.get_basename() + ".txt") and not p.begins_with("res://game/rooms/"):
			out._level(p)
	return out


static func files(dir: String, end: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(end):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if d != "custom":
			out.append_array(files(dir.path_join(d), end))
	return out


func _engine_tables() -> void:
	for p: Array in SettingsTable.PAGES:
		_add(engine, "", p[1], "SettingsTable.PAGES")
	for id: String in SettingsTable.ROWS:
		_setting(engine, SettingsTable.ROWS[id], "setting " + id)
	_setting(engine, {"options": SettingsTable.rows().language.options.slice(0, 1)}, "setting language")
	for g: Array in Keys.GROUPS:
		_add(engine, "", g[1], "Keys.GROUPS")
	for id: String in Keys.ACTIONS:
		_add(engine, "", Keys.ACTIONS[id].name, "action " + id)
	for s: String in Keys.RESERVED.values():
		_add(engine, "", s, "Keys.RESERVED")
	var names: Array = Keys.SIGNS.values() + Keys.MOUSE.values() + Keys.DPAD.values() + KEY_WORDS
	for b: Dictionary in Keys.PAD.values():
		names += b.values()
	for s: String in names:
		if s.length() > 2 or s in KEY_WORDS:
			_add(engine, "key", s, "a key")
	for s: String in Keys.SHORT.values():
		if s.length() > 1:
			_add(engine, "key, short", s, "a key, where there's little room")
	for id: String in Difficulty.LEVELS:
		_walk(engine, Difficulty.LEVELS[id], "difficulty " + id)
	for id: String in ArenaMatch.MODES:
		_walk(engine, ArenaMatch.MODES[id], "mode " + id)
	for id: String in Weather.KINDS:
		_walk(engine, Weather.KINDS[id], "weather " + id)
	for id: String in WaveRounds.ROWS:
		_walk(engine, WaveRounds.ROWS[id], "round of waves " + id)
	for id: String in WaveBoons.ROWS:
		_walk(engine, WaveBoons.ROWS[id], "power-up " + id)
	for id: String in Stealth.LINES:
		_walk(engine, {"lines": Stealth.LINES[id]}, "what a guard says: " + id)
	for id: String in Survival.SAYS:
		_add(engine, "", Survival.SAYS[id], "survival " + id)
	for id: String in ProcGen.TEMPLATES:
		_walk(engine, ProcGen.TEMPLATES[id], "generated level " + id)
	for id: String in Wilds.BIOMES:
		_add(engine, "", Wilds.BIOMES[id].name, "what a new map is made of")
	for id: String in Wilds.RELIEFS:
		_add(engine, "", Wilds.RELIEFS[id].name, "how hilly a new map is")
	for s: String in Wilds.STYLES.values():
		_add(engine, "", s, "the art style of a new map")
	for w: String in Wayfinder.WINDS:
		_add(engine, "", w, "a direction")
	for c: String in LevelData.KEY_COLORS.values():
		_add(engine, "keycard", c, "a keycard's colour")
		_add(engine, "door", c, "a locked door's colour")
	for s: String in ["active", "done", "failed"]:
		_add(engine, "quest", s, "quest log")


	for s: String in ["inventory", "quests", "people", "warmth", "hunger", "thirst", "energy", "mood", "random"] + ProcGen.SIZES.keys():
		_add(engine, "", s.capitalize(), "a menu")
	for s: String in ["cold", "acquaintance", "friend", "close"]:
		_add(engine, "tier", s, "how well somebody knows you")
	_add(engine, "compass", "N", "north, on the minimap")


func _setting(to: Dictionary, r: Dictionary, where: String) -> void:
	_add(to, "", str(r.get("name", "")), where)
	_add(to, "", str(r.get("hint", "")), where)
	for o: Array in r.get("options", []):
		if o.size() > 1:
			_add(to, "", str(o[1]), where)
		if o.size() > 2:
			_add(to, "", str(o[2]), where)


func _game_tables() -> void:
	_add(game, "", Registry.title, "manifest")
	_add(game, "", str(Registry.manifest.get_script_constant_map().get("SUBTITLE", "")), "manifest")
	for p: Dictionary in Registry.get_property_list():
		var table := str(p.name)
		if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0 or table.begins_with("_") or table in NOT_IN:
			continue
		var v: Variant = Registry.get(table)
		if table == "cutscenes":
			for id: String in v:
				_scene(v[id], "scene " + id)
		elif table == "props":
			for id: String in v:
				_walk(game, (v[id] as Dictionary).get("interact", {}), "prop " + id)
				if (v[id] as Dictionary).has("drift"):                # an Exoframe's arms call it by its name
					_add(game, "", str(v[id].get("name", "")), "something adrift in space")
		elif v is Dictionary:
			for id: Variant in v:
				if v[id] is Dictionary:
					_walk(game, v[id], "%s %s" % [table.trim_suffix("s"), id])
		elif v is Array:
			for i in (v as Array).size():
				if v[i] is Dictionary:
					_walk(game, v[i], "%s %d" % [table, i + 1])
	for id: String in Registry.hulls:
		for h: Dictionary in Registry.hulls[id].get("halls", []):
			_add(game, "", str(h.get("name", "")), "a hall in hull " + id)
	for w: String in Registry.weapons:
		_add(game, "ammo", str(Registry.weapons[w].get("ammo", "")), "beside the rounds you have left")
	for j: String in Registry.jobs:
		_add(game, "job", str(Registry.jobs[j].get("type", "")), "kind of job")
	for u: String in Registry.upgrades:
		_add(game, "", str(Registry.upgrades[u].get("group", "")), "group of upgrades")
	var own: Dictionary = Registry.settings_table
	for id: String in own.get("SETTINGS", {}):
		_setting(game, own.SETTINGS[id], "setting " + id)
	for page: Array in own.get("PAGES", []):
		_add(game, "", page[1], "settings page")
	for id: String in own.get("ACTIONS", {}):
		_add(game, "", str(own.ACTIONS[id].get("name", "")), "action " + id)
	for id: String in own.get("DIFFICULTIES", {}):
		_walk(game, own.DIFFICULTIES[id], "difficulty " + id)


func _walk(to: Dictionary, v: Variant, where: String) -> void:
	if v is Array:
		if v.size() > 1 and v[0] is String and v[0] == "hint" and v[1] is String:          # a dialogue's ["hint", text]
			_add(to, "", v[1], where)
		for x: Variant in v:
			_walk(to, x, where)
	elif v is Dictionary:
		for k: Variant in v:
			if str(k) in NOT_IN:
				continue
			elif str(k) == "cutscenes" and v[k] is Dictionary:
				for id: String in v[k]:
					_scene(v[k][id], where + ", scene " + id)
			elif str(k) in KEYS or str(k) in LISTS and v[k] is Array:
				_all(to, v[k], where)
			else:
				_walk(to, v[k], where)


## A text, a list of them, or lines of a conversation [[who, what], ...].
func _all(to: Dictionary, v: Variant, where: String) -> void:
	if v is String:
		_add(to, "", v, where)
	elif v is Array:
		for x: Variant in v:
			_all(to, x, where)
	elif v is Dictionary:
		_walk(to, v, where)


func _scene(d: Dictionary, where: String) -> void:
	_add(game, "", str(d.get("name", "")), where)
	for step: Variant in d.get("steps", []):
		_step(step, where)


func _step(s: Variant, where: String) -> void:
	if not s is Array or (s as Array).is_empty():
		return
	var op := str(s[0])
	if op in Cutscene.TEXT_STEPS:
		for i: int in Cutscene.TEXT_STEPS[op]:
			if s.size() > i and s[i] is String:
				_add(game, "", s[i], where)
	for x: Variant in s:
		if x is Array:
			_step(x, where)
			for y: Variant in x:
				_step(y, where)
		elif x is Dictionary:
			_walk(game, x, where)


func _level(p: String) -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	if d is Dictionary:
		_walk(game, d, "level " + p.get_file().get_basename())


# ------------------------------------------------------------------ scripts

func _script(p: String, to: Dictionary) -> void:
	var src := FileAccess.get_file_as_string(p)
	var i := 0
	var line := 1
	var word := ""           # what stands before a bracket: a name with dots
	while i < src.length():
		var ch := src[i]
		if ch == "\n":
			line += 1
			word = ""
		elif ch == "#":
			while i + 1 < src.length() and src[i + 1] != "\n":
				i += 1
		elif ch == "\"" or ch == "'":
			i = _past(src, i) - 1
			word = ""
		elif ch == "(":
			_call(word, src, i + 1, "%s:%d" % [p.trim_prefix("res://"), line], to)
			word = ""
		elif ch == "=" and src.substr(i - 1, 3) == " = " and word.get_slice(".", word.get_slice_count(".") - 1) in SET:
			var end := src.find("\n", i)
			if not src.substr(i, end - i).contains(KEEP):
				_shown(_top_texts(src.substr(i + 1, end - i - 1) + ")", 0), "%s:%d" % [p.trim_prefix("res://"), line], to)
			word = ""
		elif ch == "." or ch == "_" or ch.to_lower() != ch.to_upper() or ch.is_valid_int():
			word += ch
		elif ch != " ":
			word = ""
		elif i + 1 < src.length() and src[i + 1] != "=":
			word = ""
		i += 1


func _call(name: String, src: String, at: int, where: String, to: Dictionary) -> void:
	match name:
		"Lang.t", "Lang.later":
			var a := _args(src, at)
			if not a.is_empty() and a[0] is Dictionary:
				_add(to, "", a[0].text, where)
		"Lang.c", "Lang.later_c":
			var a := _args(src, at)
			if a.size() > 1 and a[0] is Dictionary and a[1] is Dictionary:
				_add(to, a[0].text, a[1].text, where)
		"Lang.n", "Lang.later_n":
			var a := _args(src, at)
			if a.size() > 1 and a[0] is Dictionary and a[1] is Dictionary:
				_add(to, "", a[0].text, where, a[1].text)
		_:
			var last := name.get_slice(".", name.get_slice_count(".") - 1)
			if name in SHOWN or last in SHOWN and not name.contains("Lang"):
				if not src.substr(at, maxi(src.find("\n", at) - at, 0)).contains(KEEP):
					_shown(_top_texts(src, at), where, to)


func _shown(found: Array, where: String, to: Dictionary) -> void:
	for f: Dictionary in found:
		if not str(f.text).contains(" ") and str(f.text) == str(f.text).to_lower():
			pass                                  # a name for something: say("wait"), _row(g, "map", ...)
		elif f.glued and _readable(f.text):
			glued.append("%s  \"%s\"" % [where, f.text])
		else:
			_add(to, "", f.text, where)


## The arguments of a call that are nothing but a text, null for others.
static func _args(src: String, at: int) -> Array:
	var out := []
	var depth := 0
	var i := at
	var only: Variant = null
	var other := false
	while i < src.length():
		var ch := src[i]
		if ch == "\"" or ch == "'":
			var to := _past(src, i)
			if depth == 0:
				other = other or only != null
				only = {"text": src.substr(i + 1, to - i - 2).c_unescape()}
			i = to
			continue
		if ch in ["(", "[", "{"]:
			depth += 1
		elif ch in [")", "]", "}"]:
			depth -= 1
		if depth < 0 or ch == "," and depth == 0:
			out.append(null if other else only)
			only = null
			other = false
			if depth < 0:
				break
		elif not ch in [" ", "\t", "\n"]:
			other = true
		i += 1
	return out


## Texts of the first three arguments that are shown as they stand: "a" if x else "b" has two of them.
static func _top_texts(src: String, at: int) -> Array:
	var out := []
	var depth := 0
	var args := 0
	var i := at
	var before := ""
	while i < src.length() and args < 3:
		var ch := src[i]
		if ch == "\"" or ch == "'":
			var to := _past(src, i)
			var rest := src.substr(to, 3).strip_edges(true, false)
			var b := before.strip_edges()
			if depth == 0 and not (b.ends_with("==") or b.ends_with("!=") or b.ends_with(" in") or b.ends_with("&") or b.ends_with("^")):
				out.append({"text": src.substr(i + 1, to - i - 2).c_unescape(), "glued": rest.begins_with("%") or rest.begins_with("+") or b.ends_with("+")})
			before = ""
			i = to
			continue
		if ch in ["(", "[", "{"]:
			depth += 1
		elif ch in [")", "]", "}"]:
			depth -= 1
			if depth < 0:
				break
		elif ch == "," and depth == 0:
			args += 1
		before += ch
		i += 1
	return out


## Where a string that begins at i is over.
static func _past(src: String, i: int) -> int:
	var q := src[i]
	if src.substr(i, 3) == q.repeat(3):
		return src.find(q.repeat(3), i + 3) + 3
	i += 1
	while i < src.length() and src[i] != q:
		i += 2 if src[i] == "\\" else 1
	return i + 1


# ------------------------------------------------------------------ .po files

## {key: {"ctx", "id", "many", "said": [...], "fuzzy", "notes": [...]}}, and under "" the header's lines.
static func read(path: String) -> Dictionary:
	var out := {}
	if not FileAccess.file_exists(path):
		return out
	var e := {}
	var field := ""
	for raw in FileAccess.get_file_as_string(path).replace("\r", "").split("\n") + PackedStringArray([""]):
		var l := raw.strip_edges()
		if l == "" or l.begins_with("#"):
			if e.has("id"):
				out[key(e.get("ctx", ""), e.id)] = e
				e = {}
			field = ""
			if l.begins_with("#,") and l.contains("fuzzy"):
				e["fuzzy"] = true
			elif l.begins_with("# "):
				e["notes"] = e.get("notes", []) + [l.substr(2)]
			continue
		if not l.begins_with("\""):
			field = l.get_slice(" ", 0)
			l = l.substr(field.length()).strip_edges()
		var s := l.trim_prefix("\"").trim_suffix("\"").c_unescape()
		match field:
			"msgctxt": e["ctx"] = e.get("ctx", "") + s
			"msgid": e["id"] = e.get("id", "") + s
			"msgid_plural": e["many"] = e.get("many", "") + s
			_:
				var said: Array = e.get_or_add("said", [])
				var n := int(field.get_slice("[", 1)) if field.contains("[") else 0
				while said.size() <= n:
					said.append("")
				said[n] += s
	return out


static func plural_forms(code: String) -> String:
	match code.get_slice("_", 0):
		"ja", "zh", "ko", "th", "vi", "id": return "nplurals=1; plural=0;"
		"fr": return "nplurals=2; plural=(n > 1);"
		"pt": return "nplurals=2; plural=(n > 1);" if code == "pt_BR" else "nplurals=2; plural=(n != 1);"
		"ru", "uk", "be": return "nplurals=3; plural=(n%10==1 && n%100!=11 ? 0 : n%10>=2 && n%10<=4 && (n%100<10 || n%100>=20) ? 1 : 2);"
		"pl": return "nplurals=3; plural=(n==1 ? 0 : n%10>=2 && n%10<=4 && (n%100<10 || n%100>=20) ? 1 : 2);"
		"cs", "sk": return "nplurals=3; plural=(n==1) ? 0 : (n>=2 && n<=4) ? 1 : 2;"
		"ro": return "nplurals=3; plural=(n==1 ? 0 : (n==0 || (n%100 > 0 && n%100 < 20)) ? 1 : 2);"
		"ar": return "nplurals=6; plural=(n==0 ? 0 : n==1 ? 1 : n==2 ? 2 : n%100>=3 && n%100<=10 ? 3 : n%100>=11 ? 4 : 5);"
	return "nplurals=2; plural=(n != 1);"


static func forms(code: String) -> int:
	return int(plural_forms(code).get_slice("=", 1).get_slice(";", 0))


## Writes what there is to say with what has been said so far. A text that's gone stays at the end, commented out, and one that
## has changed a little keeps its old translation, marked "fuzzy": Godot leaves those out until somebody has looked at them.
static func write(path: String, code: String, texts: Dictionary, was: Dictionary) -> Dictionary:
	var out := PackedStringArray(["# %s" % (Lang.name_of(code) if code != "" else "All texts, untranslated"), "msgid \"\"", "msgstr \"\"", "\"Content-Type: text/plain; charset=UTF-8\\n\"",
		"\"Content-Transfer-Encoding: 8bit\\n\""])
	if code != "":
		out.append("\"Language: %s\\n\"" % code)
		out.append("\"Plural-Forms: %s\\n\"" % plural_forms(code))
	out.append("")
	var gone := was.keys().filter(func(k: String) -> bool: return k != "" and not texts.has(k) and not (was[k].get("said", []) as Array).all(func(s: String) -> bool: return s == ""))
	var done := {"new": 0, "changed": 0, "gone": 0}
	for k: String in texts:
		var x: Dictionary = texts[k]
		var said: Array = was.get(k, {}).get("said", [])
		var fuzzy: bool = was.get(k, {}).get("fuzzy", false)
		if said.is_empty() and code != "":
			var near := ""
			for g: String in gone:
				if str(was[g].get("ctx", "")) == x.ctx and str(was[g].id).similarity(x.id) > (0.8 if near == "" else str(was[near].id).similarity(x.id)):
					near = g
			if near != "":
				said = was[near].said
				fuzzy = true
				gone.erase(near)
				done.changed += 1
			else:
				done.new += 1
		for note: String in was.get(k, {}).get("notes", []):
			out.append("# " + note)
		out.append("#: " + "  ".join(PackedStringArray(x.where)))
		if fuzzy:
			out.append("#, fuzzy")
		if x.ctx != "":
			out.append("msgctxt %s" % _quoted(x.ctx))
		out.append("msgid %s" % _quoted(x.id))
		if x.many != "":
			out.append("msgid_plural %s" % _quoted(x.many))
			for i in forms(code) if code != "" else 2:
				out.append("msgstr[%d] %s" % [i, _quoted(said[i] if i < said.size() else "")])
		else:
			out.append("msgstr %s" % _quoted(said[0] if not said.is_empty() else ""))
		out.append("")
	for g: String in gone:
		done.gone += 1
		out.append("#~ msgid %s" % _quoted(was[g].id))
		out.append("#~ msgstr %s" % _quoted(was[g].said[0]))
		out.append("")
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()
	return done


static func _quoted(s: String) -> String:
	return "\"%s\"" % s.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "\\n").replace("\t", "\\t")


# ------------------------------------------------------------------ what's wrong

## What a translation leaves in place: %d, %s, {key:jump}, {0} ...
static func holes(s: String) -> Array:
	var out := []
	for m in _HOLES.search_all(s):
		out.append(m.get_string())
	return out


## Problems with one language's file, and how far it has come: {"done", "of", "wrong": [...], "missing": [...]}.
static func check(texts: Dictionary, po: Dictionary, code: String) -> Dictionary:
	var out := {"done": 0, "of": texts.size(), "wrong": [], "missing": []}
	for k: String in texts:
		var x: Dictionary = texts[k]
		var said: Array = po.get(k, {}).get("said", [])
		if said.is_empty() or said.any(func(s: String) -> bool: return s == "") or po[k].get("fuzzy", false):
			out.missing.append(x.id)
			continue
		out.done += 1
		if x.many != "" and said.size() != forms(code):
			out.wrong.append("\"%s\" needs %d forms and has %d" % [x.id, forms(code), said.size()])
		for i in said.size():
			var bad := wrong_with(x.many if x.many != "" and i > 0 else x.id, said[i])
			if bad != "":
				out.wrong.append("\"%s\" -> \"%s\": %s" % [x.id, said[i], bad])
			if x.ctx == "" and said[i] != x.id and texts.has(said[i]) and (po.get(said[i], {}).get("said", [said[i]]) as Array)[0] != said[i]:
				out.wrong.append("\"%s\" -> \"%s\" is an English text as well, and would be looked up again" % [x.id, said[i]])
	return out


static func wrong_with(id: String, said: String) -> String:
	var a := holes(id)
	var b := holes(said)
	var keys := func(l: Array) -> Array: return l.filter(func(h: String) -> bool: return h.begins_with("{") and not h.substr(1, 1).is_valid_int())
	var ka: Array = keys.call(a)
	var kb: Array = keys.call(b)
	ka.sort()
	kb.sort()
	if ka != kb:
		return "it has %s where English has %s" % [kb, ka]
	var pa := a.filter(func(h: String) -> bool: return h.begins_with("%") and h != "%%")
	var pb := b.filter(func(h: String) -> bool: return h.begins_with("%") and h != "%%")
	var nb := b.filter(func(h: String) -> bool: return h.begins_with("{") and h.substr(1, 1).is_valid_int())
	if not nb.is_empty():
		if not pb.is_empty() or b.has("%%"):
			return "either {0} or %, not both"
		nb.sort()
		if nb != range(pa.size()).map(func(i: int) -> String: return "{%d}" % i):
			return "it has %s for %s" % [nb, pa]
	elif pa != pb:
		return "it has %s where English has %s, in that order" % [pb, pa]
	elif a.has("%%") != b.has("%%"):
		return "%% has to be there in both"
	elif not pa.is_empty() and said.replace("%%", "").count("%") != pa.size():
		return "a single % means something else: write %%"
	if id.begins_with(" ") != said.begins_with(" ") or id.ends_with(" ") != said.ends_with(" "):
		return "a space at the beginning or the end differs"
	if id.count("\n") != said.count("\n"):
		return "it has another number of lines"
	return ""


# ------------------------------------------------------------------ a language nobody speaks

## Every text between ⟦ and ⟧, with accents and a third longer. Whatever is on the screen without them was never looked up,
## and what doesn't fit wouldn't in German either.
static func strange_one() -> Translation:
	var c := collect()
	return strange([c.engine, c.game])


static func strange(texts: Array[Dictionary]) -> Translation:
	var t := Translation.new()
	t.locale = "eo"          # a real one Godot knows, for the plurals
	for list in texts:
		for k: String in list:
			var x: Dictionary = list[k]
			if x.many != "":
				t.add_plural_message(x.id, PackedStringArray([bend(x.id), bend(x.many)]), x.ctx)
			else:
				t.add_message(x.id, bend(x.id), x.ctx)
	return t


static func bend(s: String) -> String:
	var out := ""
	var at := 0
	for m in _HOLES.search_all(s):
		out += _accents(s.substr(at, m.get_start() - at)) + m.get_string()
		at = m.get_end()
	out += _accents(s.substr(at))
	return "⟦" + out + "~".repeat(s.length() / 3) + "⟧"


static func _accents(s: String) -> String:
	const FROM := "aceinosuyzACEINOSUYZ"
	const TO := "áçéíñóšúýžÁÇÉÍÑÓŠÚÝŽ"
	var out := ""
	for ch in s:
		var i := FROM.find(ch)
		out += TO[i] if i >= 0 else ch
	return out


## The words in a shown text that no translation had a hand in.
static func untouched(s: String) -> String:
	var out := ""
	var depth := 0
	for ch in s:
		if ch == "⟦":
			depth += 1
		elif ch == "⟧":
			depth -= 1
		elif depth <= 0:
			out += ch
	return out
