class_name Lang
extends RefCounted
## What the player reads, in their language (BERT-FORGE §13.12). The text in the code and the tables is what it's looked
## up by, so a game that never thinks about any of this works as it is. Translations are .po files, one per language:
##   forge/lang/de.po   the engine's own menus and messages     game/lang/de.po   the game's, and its other words for the engine's
## A game offers its own language and each it has a file for in game/lang. forge/tools/lang.tscn makes and checks those files.
##
## A plain text on a Label or a Button needs nothing: Godot looks it up. What code puts together does:
##   Lang.t("%s is down", name)                        words that are texts themselves are looked up too
##   Lang.n("%d point", "%d points", left)             some languages have more than two forms
##   Lang.c("door", "red")                             a word that means different things in different places
##   Lang.later("%s has the %s keycard", [who, col])   looked up by whoever shows it: for what's sent to others or kept. HUD, Keys.fill
##                                                     and t() itself understand it. Without anything to put in it's the text as it is.
## A translation can put the words in another order with {0}, {1} in place of %s, %d.

const ENGINE := "res://forge/lang"
const NAMES := {"en": "English", "de": "Deutsch", "es": "Español", "es_419": "Español (Latinoamérica)", "fr": "Français", "it": "Italiano", "pt": "Português",
	"pt_BR": "Português (Brasil)", "nl": "Nederlands", "pl": "Polski", "cs": "Čeština", "sk": "Slovenčina", "hu": "Magyar", "ro": "Română", "sv": "Svenska", "da": "Dansk",
	"nb": "Norsk", "fi": "Suomi", "tr": "Türkçe", "ru": "Русский", "uk": "Українська", "bg": "Български", "el": "Ελληνικά", "ja": "日本語", "ko": "한국어",
	"zh_CN": "简体中文", "zh_TW": "繁體中文", "th": "ไทย", "vi": "Tiếng Việt", "id": "Bahasa Indonesia", "ar": "العربية", "he": "עברית"}

## --lang=strange: a language nobody speaks, made on the spot. What's still English on the screen never went through here, and
## what doesn't fit wouldn't in German either.
const STRANGE := "strange"
const FINDER := "res://forge/tools/lang_texts.gd"
const _OPEN := "\u0002"
const _NEXT := "\u001f"
const _CLOSE := "\u0003"

static var current := "en"
static var _on: Array[Translation] = []
static var _paused := false


## Where the game's own files are: the manifest's PATHS "lang", or game/lang.
static func folder() -> String:
	return Registry.path("lang", "res://game/lang")


## The language the game's own texts are written in: the manifest's LANGUAGE.
static func source() -> String:
	return Registry.language


## The languages this game can be played in, its own first.
static func languages() -> Array[String]:
	var out: Array[String] = [source()]
	for f in DirAccess.get_files_at(folder()) if DirAccess.dir_exists_absolute(folder()) else PackedStringArray():
		var code := f.trim_suffix(".remap").trim_suffix(".import")
		if code.get_extension() == "po" and not out.has(code.get_basename()):
			out.append(code.get_basename())
	return out


static func name_of(code: String) -> String:
	return str(NAMES.get(code, TranslationServer.get_locale_name(code)))


## The one to use for a setting: "auto" is the computer's, or the nearest there is, or the game's own.
static func pick(which: String) -> String:
	var there := languages()
	if there.has(which):
		return which
	var best := source()
	var most := 0
	for code in there:
		var near := TranslationServer.compare_locales(OS.get_locale(), code)
		if near > most:
			most = near
			best = code
	return best


## Switches to a language. What's on a Label changes at once, what code put together when it's next put together.
static func use(which: String) -> void:
	if which == STRANGE and ResourceLoader.exists(FINDER):
		use_table(load(FINDER).call("strange_one"))
		return
	_show(pick(which))


static func _show(code: String, files := true) -> void:
	for table in _on:
		TranslationServer.remove_translation(table)
	_on.clear()
	current = code
	for dir: String in [folder(), ENGINE] if files else []:         # the first that knows a text has it: the game goes before the engine
		var p := "%s/%s.po" % [dir, code]
		if ResourceLoader.exists(p):
			var table: Translation = load(p)
			if table:
				table.locale = code
				_on.append(table)
				TranslationServer.add_translation(table)
	_set_font(code)
	TranslationServer.set_locale(code)


## The level editor and the like are in English, whatever the game is in.
static func pause(on: bool) -> void:
	if on == _paused:
		return
	_paused = on
	if on:
		var was := current
		_show("en", false)
		current = was
	else:
		_show(current)


## For tests: a translation made on the spot.
static func use_table(table: Translation) -> void:
	_show(table.locale, false)
	_on.append(table)
	TranslationServer.add_translation(table)


## A font for letters the standard one doesn't have: the manifest's FONTS {"ja": "res://game/fonts/x.ttf", "": "for all of them"}.
## Without one the computer's own fonts are asked.
static func _set_font(code: String) -> void:
	var own: Array[Font] = []
	for k: String in [code, code.get_slice("_", 0), ""]:
		var p := str(Registry.fonts.get(k, ""))
		if p != "" and ResourceLoader.exists(p):
			own.append(load(p))
	if ThemeDB.fallback_font and (not own.is_empty() or not _fonts_as_they_were):
		ThemeDB.fallback_font.fallbacks = own
		_fonts_as_they_were = own.is_empty()

static var _fonts_as_they_were := true


# ------------------------------------------------------------------ looking up

static func t(text: String, args: Variant = null) -> String:
	if text == "":
		return ""
	if text.contains(_OPEN):
		text = _unpack(text)
	var said := str(TranslationServer.translate(text))
	return said if args == null else _fit(text, said, args)


## Only what was put together for later: a plain text stays as it is, and the Label it's for looks it up by itself.
static func open(text: String) -> String:
	return _unpack(text) if text.contains(_OPEN) else text


## `context` keeps apart what's one word in English: "Left", the key and the direction. Without a translation of its own it has the plain one.
static func c(context: String, text: String) -> String:
	if text == "":
		return ""
	var said := str(TranslationServer.translate(text, context))
	return said if said != text else t(text)


## One of it, or so many. `args` if there's more to put in than the number.
static func n(one: String, many: String, count: int, args: Variant = null) -> String:
	return _fit(many, str(TranslationServer.translate_plural(one, many, count)), count if args == null else args)


## `text` is what it says in the source: how a number is written (%02d) stands there, also for a translation with {0}.
static func _fit(text: String, said: String, args: Variant) -> String:
	var list: Array = (args as Array).duplicate() if args is Array else [args]
	for i in list.size():
		if list[i] is String or list[i] is StringName:
			list[i] = t(str(list[i]))
	if not said.contains("{0}"):
		return said % list
	if _hole == null:
		_hole = RegEx.create_from_string("%[-+0-9.]*[a-z]")
	var holes := _hole.search_all(text.replace("%%", ""))
	for i in mini(list.size(), holes.size()):
		said = said.replace("{%d}" % i, holes[i].get_string() % [list[i]])
	return said

static var _hole: RegEx


# ------------------------------------------------------------------ for later

static func later(text: String, args: Variant = null) -> String:
	return text if args == null else _pack(["t", text], args)


static func later_c(context: String, text: String) -> String:
	return _pack(["c", context, text], [])


static func later_n(one: String, many: String, count: int, args: Variant = null) -> String:
	return _pack(["n", str(count), one, many], count if args == null else args)


## Kept inside the text itself, so it goes wherever a text goes: over the network, into a save, into another text.
static func _pack(what: Array, args: Variant) -> String:
	for a: Variant in args if args is Array else [args]:
		what.append(("i" if a is int else "f" if a is float else "s") + str(a))
	return _OPEN + _NEXT.join(PackedStringArray(what)) + _CLOSE


static func _unpack(text: String) -> String:
	while true:
		var to := text.find(_CLOSE)
		var from := text.rfind(_OPEN, to) if to >= 0 else -1
		if from < 0:
			break
		var p := text.substr(from + 1, to - from - 1).split(_NEXT)
		var head := {"t": 2, "c": 3, "n": 4}.get(p[0], 0) as int
		var said := ""
		if head > 0 and p.size() >= head:
			var args := []
			for i in range(head, p.size()):
				var a := p[i].substr(1)
				match p[i].left(1):
					"i": args.append(int(a))
					"f": args.append(float(a))
					_: args.append(a)
			match p[0]:
				"t": said = t(p[1], args)
				"c": said = c(p[1], p[2])
				"n": said = n(p[2], p[3], int(p[1]), args)
		text = text.left(from) + said + text.substr(to + 1)
	return text.replace(_OPEN, "").replace(_CLOSE, "").replace(_NEXT, "")
