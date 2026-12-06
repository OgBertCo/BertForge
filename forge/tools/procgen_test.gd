extends Node
## Generates many procedural levels (1 to 4 storeys) and validates each (BERT-FORGE §14).
##   godot --headless --path . res://forge/tools/procgen_test.tscn [-- --count=10]
## A level fails if it has validation errors, ramp / elevator / stairwell warnings, or any
## objective cell (exit, hostage, terminal, target, keycard, wave spawn) out of reach.


func _ready() -> void:
	var count := int(Game.args.get("count", 8))
	var bad := 0
	var total := 0
	var ramps := 0
	var shafts := 0
	var t0 := Time.get_ticks_msec()
	for tpl in ProcGen.TEMPLATES:
		for size in ["small", "medium", "large"]:
			for storeys in [1, 2, 3, 4]:
				for s in count:
					var seed: int = int(s) * 131 + int(storeys) * 17 + 7
					var d := ProcGen.generate(tpl, seed, size, {"storeys": storeys, "difficulty": s % 3, "hazards": 0.4})
					total += 1
					if d.floors() != storeys:
						bad += 1
						print("FAIL %s %s %d storeys seed %d: got %d storeys" % [tpl, size, storeys, seed, d.floors()])
						continue
					for f in d.floors():
						for y in d.height:
							for x in d.width:
								var c := d.ch(x, y, f)
								if c == ">" or c == "<" or c == "V" or c == "^":
									ramps += 1
								elif c == "E" and d.ch(x, y, f - 1) != "E":
									shafts += 1
					var errs := ProcGen.problems(d)
					if not errs.is_empty():
						bad += 1
						print("FAIL %s %s %d storeys seed %d: %s" % [tpl, size, storeys, seed, errs[0].text])
	print("procgen: %d levels, %d with problems, %d ramp cells, %d elevator columns, %.1f ms each" % [total, bad, ramps, shafts, float(Time.get_ticks_msec() - t0) / total])
	get_tree().quit(1 if bad > 0 else 0)
