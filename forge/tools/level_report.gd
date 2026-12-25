extends Node
## Measures levels from the command line (BERT-FORGE §11.3), for people and for coding agents:
##   godot --headless --path . res://forge/tools/level_report.tscn -- --level=breach
##   godot --headless --path . res://forge/tools/level_report.tscn                      (every mission)
## Level names are files in game/levels, or paths. --procgen=warehouse --size=huge --seed=7 measures a
## generated one. --min-seconds=300 exits with 1 if any of them is estimated shorter than that.


func _ready() -> void:
	var a: Dictionary = Game.args
	var levels: Array = []
	if a.has("procgen"):
		levels.append(ProcGen.generate(str(a.procgen), int(a.get("seed", 1)), str(a.get("size", "medium")), {"storeys": int(a.get("storeys", 1))}))
	elif a.has("level"):
		var p := str(a.level)
		levels.append(LevelData.load_file(p if p.begins_with("res://") or p.begins_with("user://") else "res://game/levels/%s.txt" % p))
	else:
		for id: String in Registry.missions:
			levels.append(LevelData.load_file(Registry.missions[id].level))
	var short := false
	for d: LevelData in levels:
		if d == null:
			short = true
			continue
		var r := LevelReport.make(d)
		print(LevelReport.text(r), "\n")
		short = short or r.seconds < float(a.get("min-seconds", 0.0))
	get_tree().quit(1 if short else 0)
