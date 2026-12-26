extends Node
## Compiles every script under res://forge and res://game and reports failures (BERT-FORGE §14).
## Run it before every commit:
##   godot --headless --path . res://forge/tools/check_scripts.tscn


func _ready() -> void:
	var bad := 0
	var files := _collect("res://forge") + _collect("res://game")
	for f in files:
		var s: Script = load(f)
		if s == null or not s.can_instantiate():
			print("FAILED: ", f)
			bad += 1
	print("Checked %d scripts, %d failed" % [files.size(), bad])
	get_tree().quit(1 if bad > 0 else 0)


func _collect(dir: String) -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(dir)
	if d == null or d.file_exists(".gdignore"):          # forge/starter holds the start of another game
		return out
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for sub in d.get_directories():
		out.append_array(_collect(dir + "/" + sub))
	return out
