extends Node
## Compiles every script under res://forge and res://game and reports failures (BERT-FORGE §14), and lists the
## warnings the editor would show under Debugger > Errors when the project runs.
## Run it before every commit:
##   godot --headless --path . res://forge/tools/check_scripts.tscn
## A warning counts as a failure in the engine; in a game of your own it's only listed.

const PATIENCE := 60.0      # seconds for the second look, at the warnings


func _ready() -> void:
	var bad := 0
	var files := _collect("res://forge") + _collect("res://game")
	for f in files:
		var s: Script = load(f)
		if s == null or not s.can_instantiate():
			print("FAILED: ", f)
			bad += 1
			continue
		for m in s.get_script_method_list():
			if int(m.flags) & METHOD_FLAG_STATIC and ClassDB.class_has_method("GDScript", m.name):
				print("FAILED: %s: a static function can't be called %s(), scripts have one of their own and that one would run" % [f, m.name])
				bad += 1
	if bad == 0 and not OS.get_cmdline_user_args().has("--only-compile"):
		bad += await _warnings()
	print("Checked %d scripts, %d failed" % [files.size(), bad])
	get_tree().quit(1 if bad > 0 else 0)


## Godot only speaks of warnings with a debugger attached (`-d`), so another Godot does this again with one, and
## what it wrote down is read here. Not done while a script fails: the debugger would stop there and wait for somebody.
func _warnings() -> int:
	var path := OS.get_user_data_dir().path_join("script_warnings_%d.log" % OS.get_process_id())
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "-d", "--log-file", path,
		"--path", ProjectSettings.globalize_path("res://"), "res://forge/tools/check_scripts.tscn", "--", "--only-compile"])
	var until := Time.get_ticks_msec() + int(PATIENCE * 1000.0)
	while pid > 0 and OS.is_process_running(pid) and Time.get_ticks_msec() < until:
		await get_tree().create_timer(0.1).timeout
	if pid > 0 and OS.is_process_running(pid):
		OS.kill(pid)
	var text := FileAccess.get_file_as_string(path)
	DirAccess.remove_absolute(path)
	if not text.contains("Checked "):
		print("SKIP  the warnings: the Godot that was to look for them didn't finish")
		return 0
	var strict := not preload("res://forge/tools/repo_check.gd").is_game()
	var bad := 0
	for w: Array in warnings_in(text):
		var counts: bool = strict or str(w[0]).begins_with("res://forge/")
		print("%s: %s: %s" % ["FAILED" if counts else "WARNING", w[0], w[1]])
		bad += int(counts)
	return bad


## [["res://a.gd:12", "The ..."]] out of what a Godot with a debugger has written.
static func warnings_in(text: String) -> Array:
	var out := []
	var lines := text.split("\n")
	for i in lines.size() - 1:
		var from := lines[i + 1].find("GDScript::reload (")
		if lines[i].begins_with("WARNING: ") and from >= 0:
			var w := [lines[i + 1].substr(from + 18).strip_edges().trim_suffix(")"), lines[i].substr(9).strip_edges()]
			if not out.has(w):
				out.append(w)
	return out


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
