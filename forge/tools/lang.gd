extends Node
## Makes and checks the files with translations (BERT-FORGE §13.12):
##   godot --headless --path . res://forge/tools/lang.tscn                      how far every language is, and what's wrong
##   ... -- --update                  puts new texts into every file, and marks what has changed as "fuzzy"
##   ... -- --new=it                  starts one: game/lang/it.po (and forge/lang/it.po, if the engine hasn't got it)
##   ... -- --lang=de --missing       lists what German still lacks
##   ... -- --fill=res://words.txt --lang=de      takes translations from a list: a text, a tab, what it is in German (several forms with " | ")
##   ... -- --template                writes forge/lang/all.pot and game/lang/all.pot, for programs that start from one
## Exits with 1 if something is wrong. A file that isn't finished is no error: what's missing is shown in English.


func _ready() -> void:
	var a: Dictionary = Game.args
	var texts := LangTexts.collect()
	var bad := 0
	for g in texts.glued:
		print("PUT TOGETHER  %s: use Lang.t(\"...\", [...]), or it can't be translated" % g)
		bad += 1
	var sides := [[Lang.ENGINE, texts.engine]]
	if not texts.game.is_empty():
		sides.append([Lang.folder(), texts.game])
	if a.has("template"):
		for s: Array in sides:
			LangTexts.write(str(s[0]).path_join("all.pot"), "", s[1], {})
			print("written: %s/all.pot, %d texts" % [s[0], (s[1] as Dictionary).size()])
	if a.has("new"):
		var code := TranslationServer.standardize_locale(str(a["new"]))
		for s: Array in sides:
			var p: String = str(s[0]).path_join(code + ".po")
			if FileAccess.file_exists(p):
				print("%s is there already" % p)
			else:
				LangTexts.write(p, code, s[1], {})
				print("written: %s, %d texts to translate. %s" % [p, (s[1] as Dictionary).size(), "Name of the language: " + Lang.name_of(code)])
	for s: Array in sides:
		for f in DirAccess.get_files_at(s[0]) if DirAccess.dir_exists_absolute(s[0]) else PackedStringArray():
			if f.get_extension() != "po" or a.has("lang") and f.get_basename() != str(a.lang):
				continue
			var p: String = str(s[0]).path_join(f)
			var code := f.get_basename()
			var po := LangTexts.read(p)
			# a game may have other words for the engine's texts: those stay in its file
			var all: Dictionary = (s[1] as Dictionary).duplicate()
			for k: String in po:
				if s[0] != Lang.ENGINE and k != "" and texts.engine.has(k):
					all[k] = texts.engine[k]
			if a.has("fill"):
				bad += _fill(po, all, str(a.fill), code)
			if a.has("update") or a.has("fill"):
				var d := LangTexts.write(p, code, all, po)
				print("%s: %d new, %d changed a little (look for \"fuzzy\"), %d gone" % [p, d["new"], d.changed, d.gone])
				po = LangTexts.read(p)
			var r := LangTexts.check(all, po, code)
			print("%-28s %-22s %4d of %4d%s" % [p, Lang.name_of(code), r.done, r.of, "" if r.missing.is_empty() else "   %d missing" % r.missing.size()])
			for w: String in r.wrong:
				print("  WRONG  " + w.replace("\n", "\\n"))
			bad += r.wrong.size()
			if a.has("missing"):
				for m: String in r.missing:
					print("  " + m.replace("\n", "\\n"))
	print("texts: %d in the engine, %d in the game, %d problem%s" % [texts.engine.size(), texts.game.size(), bad, "" if bad == 1 else "s"])
	get_tree().quit(1 if bad else 0)


func _fill(po: Dictionary, all: Dictionary, list: String, _code: String) -> int:
	var bad := 0
	for l in FileAccess.get_file_as_string(list).replace("\r", "").split("\n", false):
		var parts := l.split("\t")
		if parts.size() < 2:
			continue
		var k := parts[0].replace("\\n", "\n").replace("^", LangTexts.EOT)
		if not all.has(k):
			continue
		var x: Dictionary = all[k]
		var said := Array(parts[1].replace("\\n", "\n").split(" | ")) if x.many != "" else [parts[1].replace("\\n", "\n")]
		po[k] = {"ctx": x.ctx, "id": x.id, "said": said}
	return bad
