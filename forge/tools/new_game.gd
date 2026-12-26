extends Node
## Turns a fresh copy of the engine into a new game (docs/FIRST_HOUR.md):
##   godot --headless --path . res://forge/tools/new_game.tscn -- --name="My Game"
##
## - the engine's repository becomes the remote `engine`, and pushes to it are blocked (docs/SHIPPING.md §1)
## - the sample in game/ makes room for a small clean start: one character, two guns, two enemies, one
##   level (forge/starter). With --sample it stays, as something to change bit by bit.
## - the name goes into project.godot, the manifest, GAME_DESIGN.md and README.md
##
## It commits nothing, so `git status` shows all it did and git can bring any of it back. It stops when the
## folder is a game already, or when something in game/ hasn't been committed.

const Repo := preload("res://forge/tools/repo_check.gd")
const STARTER := "res://forge/starter/"

var root := ProjectSettings.globalize_path("res://")


func _ready() -> void:
	var name_ := str(Game.args.get("name", "")).strip_edges().replace("\"", "'")
	var stop := _why_not(name_)
	if stop != "":
		print("new game: STOPPED  ", stop)
		get_tree().quit(1)
		return
	var git := _git(["rev-parse", "--git-dir"]) == 0
	if git:
		_own_repository()
	if Game.args.has("sample"):
		_replace("res://game/game_manifest.gd", "const TITLE := \"%s\"" % Repo.ENGINE_TITLE, "const TITLE := \"%s\"" % name_)
	else:
		print("new game: took out %d files of the sample, put in %d" % [_clear_sample(), _copy(STARTER + "game", "res://game", name_)])
	for f: String in ["README.md", "GAME_DESIGN.md"]:
		_write("res://" + f, _filled(FileAccess.get_file_as_string(STARTER + f), name_))
	_replace("res://project.godot", "config/name=\"%s\"" % ProjectSettings.get_setting("application/config/name"), "config/name=\"%s\"" % name_)
	print("new game: getting Godot to read the new files...")
	var out := []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", root, "--import"], out, true)
	if code != 0:
		print(out[0])
	print("new game: DONE  \"%s\" is ready. Open the folder in Godot and press F5." % name_)
	print("  Next: docs/FIRST_HOUR.md")
	if git:
		print("  When you like what you see:  git add -A  and  git commit -m \"Start %s\"" % name_)
		print("  A repository of its own on GitHub:  docs/SHIPPING.md, section 1")
	get_tree().quit(code)


## Why this can't go ahead, "" if it can.
func _why_not(name_: String) -> String:
	if name_ == "":
		return "What is the game called? Add  -- --name=\"My Game\""
	if Repo.is_game():
		return "This folder is a game already (\"%s\")." % Registry.title
	if not FileAccess.file_exists(STARTER + "keep.txt"):
		return "forge/starter is missing."
	if _git(["rev-parse", "--git-dir"]) != 0:
		return "" if Game.args.has("no-git") else "This folder isn't under git, so what is taken out couldn't be brought back. Clone the engine with git, or add  --no-git  if you're sure."
	if _said(["config", "--get", "bertforge.engine"]) == "true":
		return "This is the folder the engine itself is worked on in (git config bertforge.engine). Make the game in a new clone."
	var loose := _said(["status", "--porcelain", "--", "game", "README.md", "GAME_DESIGN.md"])
	if loose != "":
		return "These changes aren't committed and could be lost:\n" + loose
	return ""


func _own_repository() -> void:
	var urls := Repo.push_urls()
	for remote: String in urls:
		if not (urls[remote] as Array).any(Repo.is_engine):
			continue
		var to := remote
		if remote == "origin" and not urls.has("engine"):
			to = "engine"
			_git(["remote", "rename", "origin", "engine"])
		_git(["remote", "set-url", "--push", to, Repo.BLOCKED])
		print("new game: the engine's repository is now the remote \"%s\", for updates only. Pushing there is blocked." % to)


# ------------------------------------------------------------------ files

## Takes everything out of game/ that isn't on the keep list. Returns how many files.
func _clear_sample() -> int:
	var keep: Array = Array(FileAccess.get_file_as_string(STARTER + "keep.txt").split("\n")).map(func(l: String) -> String: return l.strip_edges())
	keep = keep.filter(func(l: String) -> bool: return l != "" and not l.begins_with("#"))
	var n := 0
	for f in _files("res://game"):
		var rel := f.trim_prefix("res://game/")
		if not keep.any(func(k: String) -> bool: return rel.begins_with(k.trim_suffix("*")) if k.ends_with("*") else rel == k or rel == k + ".uid" or rel == k + ".import"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
			n += 1
	_prune("res://game")
	return n


func _copy(from: String, to: String, name_: String) -> int:
	var n := 0
	for f in _files(from):
		var dest := to + f.trim_prefix(from)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dest.get_base_dir()))
		if f.get_extension() in ["gd", "md", "txt", "json"]:
			_write(dest, _filled(FileAccess.get_file_as_string(f), name_))
		else:
			DirAccess.copy_absolute(ProjectSettings.globalize_path(f), ProjectSettings.globalize_path(dest))
		n += 1
	return n


func _filled(text: String, name_: String) -> String:
	return text.replace("{name}", name_).replace("{engine}", ForgeVersion.VERSION)


func _replace(path: String, a: String, b: String) -> void:
	var t := FileAccess.get_file_as_string(path)
	if not t.contains(a):
		print("new game: couldn't set the name in %s, please do it by hand" % path)
	_write(path, t.replace(a, b))


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _files(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir + "/" + d))
	return out


## Folders that are empty now. The ones to put recordings, models and levels in stay.
func _prune(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir):
		_prune(dir + "/" + d)
		if _files(dir + "/" + d).is_empty() and not d in ["sfx", "levels", "rooms"]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(dir + "/" + d))


# ------------------------------------------------------------------ git

func _git(args: Array, out := []) -> int:
	return OS.execute("git", PackedStringArray(["-C", root] + args), out)


func _said(args: Array) -> String:
	var out := []
	_git(args, out)
	return str(out[0]).strip_edges() if not out.is_empty() else ""
