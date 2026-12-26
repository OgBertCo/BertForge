extends Node
## Is there a newer engine for this game, and does the game have what the one it's on can do?
##   godot --headless --path . res://forge/tools/engine_update.tscn               a report, changes nothing
##   godot --headless --path . res://forge/tools/engine_update.tscn -- --add      adds the tables and scenes it lacks
## Taking in a newer engine is a git merge: docs/UPDATING.md. --add comes after that: it puts empty tables
## from forge/starter in game/defs, scenes in game/scenes, and their lines in the manifest. It never
## changes a file the game has, apart from the manifest.
## Exits with 1 only if something is missing that the engine can't do without.

const Repo := preload("res://forge/tools/repo_check.gd")
const MANIFEST := "res://game/game_manifest.gd"
const STARTER := "res://forge/starter/game/"
const TAG := "engine-"

var root := ProjectSettings.globalize_path("res://")
var broken := 0


func _ready() -> void:
	var here := ForgeVersion.VERSION
	print("This game is on BERT-FORGE %s." % here)
	_newer(here)
	_changed(here)
	_unused(here)
	_project(here)
	get_tree().quit(1 if broken > 0 else 0)


# ------------------------------------------------------------------ is there a newer one?

func _newer(here: String) -> void:
	var from := "engine" if _said(["remote"]).split("\n").has("engine") else "https://github.com/%s.git" % Repo.ENGINE
	var newest := newest_of(_said(["ls-remote", "--tags", from, TAG + "*"]))
	if newest == "":
		print("Couldn't ask %s for its versions (no connection, or no git here)." % from)
	elif not is_newer(newest, here):
		print("That's the newest there is.")
	else:
		print("There is a newer one: %s. What it brings: https://github.com/%s/blob/main/CHANGELOG.md" % [newest, Repo.ENGINE])
		print("To take it in (docs/UPDATING.md), with everything of your own committed:")
		print("  git fetch %s --tags" % from)
		print("  git merge --no-commit --no-ff %s%s" % [TAG, newest])
		print("  git rm -rfq game README.md")
		print("  git checkout HEAD -- game README.md")


## The highest version among the engine's tags, as `git ls-remote` lists them. "" if there's none.
static func newest_of(tags: String) -> String:
	var best := ""
	for line in tags.split("\n", false):
		var v := line.strip_edges().get_slice("refs/tags/" + TAG, 1).trim_suffix("^{}") if line.contains("refs/tags/" + TAG) else ""
		if v != "" and v.get_slice(".", 0).is_valid_int() and (best == "" or is_newer(v, best)):
			best = v
	return best


static func is_newer(a: String, b: String) -> bool:
	for i in 3:
		var x := a.get_slice(".", i).to_int() if i < a.get_slice_count(".") else 0
		var y := b.get_slice(".", i).to_int() if i < b.get_slice_count(".") else 0
		if x != y:
			return x > y
	return false


# ------------------------------------------------------------------ engine files the game changed

func _changed(here: String) -> void:
	if not _has_tag(here):
		print("\nEngine files you changed: can't tell without the engine's tags (git fetch engine --tags).")
		return
	var files := Array(_said(["diff", "--name-only", TAG + here, "--", "forge"]).split("\n", false))
	if files.is_empty():
		print("\nYou've changed nothing in forge/, so updates go in without a fight.")
	else:
		print("\nEngine files you changed. An update can clash with your changes there, and nowhere else in forge/:")
		for f: String in files:
			print("  ", f)


# ------------------------------------------------------------------ what the engine can do and the game doesn't use

func _unused(here: String) -> void:
	var known: Script = load(MANIFEST)
	var text := FileAccess.get_file_as_string(STARTER + "game_manifest.gd")
	var mine := known.get_script_constant_map()
	var lacks := []
	for group: String in ["DEFS", "PATHS"]:
		var rows := rows_of(text, group)
		for key: String in rows:
			if (mine.get(group, {}) as Dictionary).has(key) or key == "default_mission":
				continue
			lacks.append([group, key, rows[key]])
	print("")
	if lacks.is_empty():
		print("The manifest has every table and scene the engine knows.")
		return
	print("The engine can use these, and the manifest doesn't name them:")
	for l: Array in lacks:
		print("  %s \"%s\": %s" % [l[0], l[1], _about(l[2])])
	if not Game.args.has("add"):
		print("None of them is needed. To have them all, empty:  godot --headless --path . res://forge/tools/engine_update.tscn -- --add")
		return
	print("")
	for l: Array in lacks:
		if _place(l[2], here):
			_name(l[0], l[1], l[2])
	print("Then:  godot --headless --path . --import")


## The rows of one table in a manifest's text: {key: path}. The starter's isn't compiled (.gdignore).
static func rows_of(text: String, group: String) -> Dictionary:
	var out := {}
	var body := text.get_slice("const %s := {" % group, 1).get_slice("\n}", 0) if text.contains("const %s := {" % group) else ""
	for line in body.split("\n", false):
		var bits := line.split("\"")
		if bits.size() >= 4 and not line.strip_edges().begins_with("#"):
			out[bits[1]] = bits[3]
	return out


## What a table is for: the first sentence of the comment in the starter's version of it.
func _about(path: String) -> String:
	var f := STARTER + path.trim_prefix("res://game/")
	var said := ""
	for line in FileAccess.get_file_as_string(f).split("\n") if FileAccess.file_exists(f) else PackedStringArray():
		if line.begins_with("## "):
			said += line.substr(3).strip_edges() + " "
		elif said != "":
			break
	return said.get_slice(". ", 0).trim_suffix(" ") if said != "" else path


## Puts the file there: from the starter, or from the engine's history for the ones a new game keeps
## from the sample.
func _place(path: String, here: String) -> bool:
	if FileAccess.file_exists(path):
		print("  %s is there already" % path)
		return true
	var f := STARTER + path.trim_prefix("res://game/")
	var text := emptied(FileAccess.get_file_as_string(f)) if FileAccess.file_exists(f) else ""
	if text == "" and _has_tag(here):
		text = _said(["show", "%s%s:%s" % [TAG, here, path.trim_prefix("res://")]]) + "\n"
	if text.strip_edges() == "":
		print("  %s: get it from the engine's repository, game/ (git fetch engine --tags first)" % path)
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var out := FileAccess.open(path, FileAccess.WRITE)
	out.store_string(text)
	out.close()
	print("  added %s" % path)
	return true


## A table without its rows, but with its comments.
static func emptied(text: String) -> String:
	var tables := RegEx.create_from_string("(?ms)^(const \\w+ := \\{)\\r?\\n.*?^\\}")
	return tables.sub(text, "$1\n}", true)


func _name(group: String, key: String, path: String) -> void:
	var text := FileAccess.get_file_as_string(MANIFEST).replace("\r\n", "\n")
	var head := "const %s := {\n" % group
	if not text.contains(head):
		print("  please add to the manifest by hand, in %s:  \"%s\": \"%s\"," % [group, key, path])
		return
	var out := FileAccess.open(MANIFEST, FileAccess.WRITE)
	out.store_string(text.replace(head, head + "\t\"%s\": \"%s\",\n" % [key, path]))
	out.close()


# ------------------------------------------------------------------ project.godot

## A merge can lose lines of project.godot. The scripts Godot loads at the start are the ones that matter.
func _project(here: String) -> void:
	var text := _said(["show", "%s%s:project.godot" % [TAG, here]]) if _has_tag(here) else ""
	if text == "":
		return
	var theirs := ConfigFile.new()
	if theirs.parse(text) != OK:
		return
	var gone := []
	for section in theirs.get_sections():
		if section == "":
			continue                   # the format, not a setting
		for key in theirs.get_section_keys(section):
			if not ProjectSettings.has_setting(section + "/" + key):
				gone.append("%s/%s" % [section, key])
				if section == "autoload":
					broken += 1
	if gone.is_empty():
		print("\nproject.godot has everything the engine needs.")
	else:
		print("\nproject.godot lacks these settings of the engine's%s:" % (", and it can't run without the autoloads" if broken > 0 else ""))
		for g: String in gone:
			print("  %s = %s" % [g, var_to_str(theirs.get_value(g.get_slice("/", 0), g.substr(g.find("/") + 1)))])


# ------------------------------------------------------------------ git

func _has_tag(v: String) -> bool:
	return _git(["rev-parse", "-q", "--verify", "refs/tags/" + TAG + v]) == 0


func _git(args: Array, out := []) -> int:
	return OS.execute("git", PackedStringArray(["-C", root] + args), out)


func _said(args: Array) -> String:
	var out := []
	return str(out[0]).strip_edges() if _git(args, out) == 0 and not out.is_empty() else ""
