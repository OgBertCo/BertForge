extends Node
## Generates many procedural levels and validates each (BERT-FORGE §14).
##   godot --headless --path . res://forge/tools/procgen_test.tscn [-- --count=10]


func _ready() -> void:
	var count := int(Game.args.get("count", 10))
	var bad := 0
	var total := 0
	var t0 := Time.get_ticks_msec()
	for tpl in ProcGen.TEMPLATES:
		for size in ["small", "medium", "large"]:
			for s in count:
				var d := ProcGen.generate(tpl, s * 131 + 7, size, {"difficulty": s % 3, "hazards": 0.4})
				total += 1
				var issues := LevelValidator.check(d)
				var errs := issues.filter(func(i: Dictionary) -> bool: return i.level == "error" or str(i.text).contains("reached"))
				if not errs.is_empty():
					bad += 1
					print("FAIL %s %s seed %d: %s" % [tpl, size, s * 131 + 7, errs[0].text])
	print("procgen: %d levels, %d with problems, %.1f ms each" % [total, bad, float(Time.get_ticks_msec() - t0) / total])
	get_tree().quit(1 if bad > 0 else 0)
