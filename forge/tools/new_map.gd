extends Node
## Makes a map for a battle royale (BERT-FORGE §10.17) and writes it to game/levels, for people and for coding agents:
##   godot --headless --path . res://forge/tools/new_map.tscn -- --name="Windmere" --players=50 --style=americano --relief=mountains
## --style=voxel|americano: ASK the person whose game it is, rather than choose for them; it won't start without one.
## --relief=flat|hills|mountains   --biomes=meadow,forest,heath,dry,snow   --seed=7   --out=arena_windmere (the file)
## --again writes over a map that is there already.


func _ready() -> void:
	var a: Dictionary = Game.args
	var style := str(a.get("style", ""))
	if not Wilds.STYLES.has(style):
		_stop("say which art style: --style=%s" % " or --style=".join(Wilds.STYLES.keys()))
		return
	var o := {"players": int(a.get("players", 16)), "style": style, "relief": str(a.get("relief", "mountains")), "seed": int(a.get("seed", 1))}
	if a.has("name"):
		o["name"] = str(a.name)
	if a.has("biomes"):
		o["biomes"] = Array(str(a.biomes).split(",", false))
		for id: String in o.biomes:
			if not Wilds.every_biome().has(id):
				_stop("no biome '%s'; there are %s" % [id, ", ".join(Wilds.every_biome().keys())])
				return
	if not Wilds.RELIEFS.has(o.relief):
		_stop("--relief is one of %s" % ", ".join(Wilds.RELIEFS.keys()))
		return
	var t := Time.get_ticks_msec()
	var d := Wilds.make(o)
	var file := str(a.get("out", "arena_" + str(d.meta.name).to_snake_case().validate_filename()))
	var path := "res://game/levels/%s.txt" % file.trim_suffix(".txt").get_file()
	if FileAccess.file_exists(path) and not a.has("again"):
		_stop("%s is there already: another --name or --out, or --again to write over it" % path)
		return
	d.meta["id"] = path.get_file().get_basename()
	if d.save(path) != OK:
		_stop("can't write " + path)
		return
	print("new map: %s, for %d, made in %d ms\n  %s\n  %s" % [d.meta.name, o.players, Time.get_ticks_msec() - t, path, NewMap.about(d)])
	for i: Dictionary in LevelValidator.check(d):
		print("  %s: %s" % [i.level, i.text])
	print("  play it: godot --path . res://game/scenes/main.tscn, Multiplayer, Battle Royale; or open it in the level editor")
	get_tree().quit()


func _stop(why: String) -> void:
	print("new map: STOPPED  ", why)
	get_tree().quit(1)
