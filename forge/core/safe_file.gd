class_name SafeFile
extends RefCounted
## Saves that survive a crash, a full disk and a power cut (BERT-FORGE §13.11). What's new is written beside the old file
## and takes its place only when it's complete; the one before stays as <file>.bak and is read if the newest turns out to be
## damaged. A save is a Dictionary, kept as JSON (.json) or in Godot's own format (anything else).

static func write(path: String, what: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var fresh := path + ".tmp"
	var f := FileAccess.open(fresh, FileAccess.WRITE)
	if f == null:
		return _sorry(path)
	if _is_json(path):
		f.store_string(JSON.stringify(what, "  "))
	else:
		f.store_var(what)
	var wrong := f.get_error() != OK
	f.close()
	if wrong or _look(fresh, path) == null:
		return _sorry(path)
	if FileAccess.file_exists(path):               # never a damaged one over the good one before it
		DirAccess.copy_absolute(path, path + (".bak" if _look(path, path) != null else ".broken"))
	if DirAccess.rename_absolute(fresh, path) != OK and DirAccess.copy_absolute(fresh, path) != OK:
		return _sorry(path)
	return true


## What's in it, {} if there is nothing or none of it can be read.
static func read(path: String) -> Dictionary:
	var v: Variant = _look(path, path)
	if v == null and FileAccess.file_exists(path):
		v = _look(path + ".bak", path)
		push_warning("%s is damaged: %s" % [path, "the one before it is used" if v != null else "it can't be read"])
	elif v == null:
		v = _look(path + ".tmp", path)               # the computer went off between the two steps
	return v if v != null else {}


static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or _look(path + ".tmp", path) != null


## "" as it should be (or not there), "older" if the one before has to do, "lost" if that's no good either.
static func trouble(path: String) -> String:
	if not FileAccess.file_exists(path) or _look(path, path) != null:
		return ""
	return "older" if _look(path + ".bak", path) != null else "lost"


static func remove(path: String) -> void:
	for p: String in [path, path + ".bak", path + ".tmp", path + ".broken"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


static func copy(from: String, to: String) -> void:
	var d := read(from)
	remove(to)
	if not d.is_empty():
		write(to, d)


static func _is_json(path: String) -> bool:
	return path.get_extension() == "json"


## null if it isn't there or isn't whole. `like` says which kind it is: the spare ones end in something else.
static func _look(path: String, like: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	if _is_json(like):
		var j := JSON.new()
		return j.data if j.parse(f.get_as_text()) == OK and j.data is Dictionary else null
	if f.get_length() < 8 or f.get_32() != f.get_length() - 4:         # store_var writes how long it is first
		return null
	f.seek(0)
	var v: Variant = f.get_var()
	return v if v is Dictionary else null


static func _sorry(path: String) -> bool:
	push_warning("Couldn't write %s" % path)
	return false
