extends Node3D
## Scripted checks for sound and music (BERT-FORGE §13.2): what is made in code, takes, steps by what's underfoot, pickups, pieces, lists.
##   godot --path . res://forge/tools/sound_test.tscn [-- --only=made|takes|steps|pickups|pieces|lists]
## Nobody listens to it, so it says nothing about how good it sounds: for that there's the sound board.

var results := []
var level: GridLevel
var heard := []


func _ready() -> void:
	Sfx.sounded.connect(func(key: String, _at: Variant, db: float) -> void: heard.append([key, db]))
	var only := str(Game.args.get("only", ""))
	for part: Array in [["made", _made], ["takes", _takes], ["steps", _steps], ["pickups", _pickups], ["pieces", _pieces], ["lists", _lists]]:
		if only == "" or only == part[0]:
			await (part[1] as Callable).call()
	for r: Array in results:
		print(("PASS  " if r[1] else "FAIL  ") + str(r[0]))
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("sound test: %d checks, %d failed" % [results.size(), fails])
	get_tree().quit(1 if fails > 0 else 0)


func check(what: String, ok: bool) -> void:
	results.append([what, ok])


func until(sec: float, so: Callable) -> bool:
	var end := Time.get_ticks_msec() + int(sec * 1000.0)
	while not so.call():
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().process_frame
	return true


## The loudest sample of a sound made in code, 0..1, and how loud it is altogether.
func _loud(s: AudioStreamWAV) -> Array:
	var peak := 0
	var sum := 0.0
	var d := s.data                    # asked for once: it's a copy every time
	for i in range(0, d.size() / 2, 3):
		var v := absi(d.decode_s16(i * 2))
		peak = maxi(peak, v)
		sum += float(v) * v
	return [peak / 32768.0, sqrt(sum / maxf(d.size() / 6.0, 1.0)) / 32768.0]


# ================================================================== made in code

func _made() -> void:
	var quiet := []
	var rough := []
	for key: String in Sfx.RECIPES.keys() + Registry.sound_recipes.keys():
		var s := SoundSynth.render(Sfx.recipe(key))
		var l := _loud(s)
		if l[0] < 0.03 or s.get_length() < 0.015:
			quiet.append(key)
		if l[1] > 0.62:
			rough.append(key)
	check("every recipe makes something that can be heard %s" % [quiet], quiet.is_empty())
	check("and none is only a roar %s" % [rough], rough.is_empty())
	var missing := []
	for table: Dictionary in [Registry.weapons, Registry.enemy_weapons]:
		for id: String in table:
			var w := Registry.weapon(id)
			for key: String in [str(w.get("sound", "")), str(w.get("hit_sound", ""))] + (w.get("reload_cues", []) as Array).map(func(c: Array) -> String: return str(c[1])):
				if key != "" and Sfx.stream(key) == null:
					missing.append("%s: %s" % [id, key])
	for id: String in Registry.items:
		var key := str(Registry.items[id].get("sound", ""))
		if key != "" and Sfx.stream(key) == null:
			missing.append("%s: %s" % [id, key])
	check("weapons and items only name sounds that are there %s" % [missing], missing.is_empty())
	for table: Dictionary in [Sfx.TAKES, Sfx.INSTEAD, Sfx.GAIN, Sfx.CARRY, Sfx.VARY]:
		missing.append_array(table.keys().filter(func(k: String) -> bool: return Sfx.recipe(k).is_empty()))
	check("the engine's own tables too %s" % [missing], missing.is_empty())
	check("what isn't there is silent, not a mistake", Sfx.stream("no such sound") == null and Sfx.takes("no such sound").is_empty())


# ================================================================== never the same twice

func _takes() -> void:
	check("all of them get made", await until(60.0, func() -> bool: return not Sfx._synth_pending.has("sounds")))
	var few := []
	for key: String in Sfx.TAKES:
		if Sfx.recorded(key).is_empty() and Sfx.takes(key).size() < int(Sfx.TAKES[key]) and (not Sfx.INSTEAD.has(key) or Sfx.recorded(Sfx.INSTEAD[key]).is_empty()):
			few.append(key)
	check("in as many takes as they should have %s" % [few], few.is_empty())
	var all := Sfx.takes("step_wood")
	if Sfx.recorded("step_wood").is_empty() and Sfx.recorded("footstep").is_empty():
		var datas := all.map(func(s: AudioStreamWAV) -> int: return hash(s.data))
		check("each a little different", datas.all(func(d: int) -> bool: return datas.count(d) == 1))
	var last: AudioStream = null
	var again := 0
	var seen := {}
	for i in 60:
		var s := Sfx._another("step_wood")
		again += 1 if s == last else 0
		last = s
		seen[s] = true
	check("never the same twice in a row, and every one comes up", again == 0 and seen.size() == all.size())
	heard.clear()
	Sfx.play("smg*0.8")
	var p := Sfx._pool2d.filter(func(x: AudioStreamPlayer) -> bool: return Sfx.takes("smg").has(x.stream))
	check("a key can say how high it's played", heard.size() == 1 and heard[0][0] == "smg" and (p.is_empty() or (p[0] as AudioStreamPlayer).pitch_scale < 0.92))
	heard.clear()
	Sfx.play_at("smg*0.8", Vector3(0, 1, 0))
	check("over there too", heard.size() == 1 and heard[0][0] == "smg")
	var kept := DirAccess.get_files_at(MusicPieces.KEPT) if DirAccess.dir_exists_absolute(MusicPieces.KEPT) else PackedStringArray()
	check("and they're kept for the next time, once", Array(kept).filter(func(f: String) -> bool: return f.begins_with("sounds_")).size() == 1)


# ================================================================== what's underfoot

func _use(d: LevelData) -> void:
	if level:
		level.queue_free()
		await get_tree().physics_frame
	level = GridLevel.create(d)
	add_child(level)
	await get_tree().physics_frame


func _floor(theme_id: String) -> LevelData:
	var d := LevelData.parse("########\n#......#\n#.S....#\n#......#\n#..,,..#\n#..,,..#\n#......#\n########\n")
	d.meta = {"mode": "arena", "name": "Steps", "themes": [theme_id], "roof_default": false}
	return d


func _steps() -> void:
	var before := Registry.themes
	Registry.themes = before.merged({
		"t_wood": {"name": "Wood", "floor": {"pattern": 2}, "ground": {"pattern": 13}, "wall": {"pattern": 0}},
		"t_said": {"name": "Said", "floor": {"pattern": 0, "steps": "metal"}, "wall": {"pattern": 0}}})
	await _use(_floor("t_wood"))
	check("planks sound like wood", level.underfoot(LevelData.cell_center(2, 2, 0)) == "wood")
	check("and grass outside, where there's no roof", level.underfoot(LevelData.cell_center(3, 4, 0)) == "grass")
	await _use(_floor("t_said"))
	check("a surface can say what it sounds like", level.underfoot(LevelData.cell_center(2, 2, 0)) == "metal")
	var odd := []
	for id: String in before:
		var th := Registry.theme(id)
		for s: String in ["floor", "ground"]:
			var row: Dictionary = th.get(s, {})
			var kind := str(row.get("steps", GridLevel.FEET.get(int(row.get("pattern", 0)), "?")))
			if not row.is_empty() and Sfx.recipe("step_" + kind).is_empty() and Sfx.recorded("step_" + kind).is_empty():
				odd.append("%s %s: %s" % [id, s, kind])
	for id: String in Land.LOOKS.keys() + Registry.grounds.keys():
		var row := Land.ground(id)
		var kind := str(row.get("steps", GridLevel.FEET.get(int(row.get("pattern", 0)), "?")))
		if Sfx.recipe("step_" + kind).is_empty():
			odd.append("%s: %s" % [id, kind])
	check("every floor there is has its steps %s" % [odd], odd.is_empty())
	check("ground nobody knows sounds like a step all the same", Sfx.step("jelly") == "footstep")
	# and a runner makes them
	var p := ForgePlayer.new()
	p.setup(TestKit.hero(), ActorBrain.new(), false)
	p.position = LevelData.cell_center(2, 6, 0) + Vector3.UP * 0.05
	level.entities.add_child(p)
	await until(1.5, func() -> bool: return p.is_on_floor())
	heard.clear()
	check("on their feet", p.is_on_floor())
	check("whoever walks there is heard on it", p._step_sound() == "step_metal")
	p.queue_free()
	Registry.themes = before


# ================================================================== picking things up

func _pickups() -> void:
	await _use(_floor(Registry.default_theme))
	var of := {}
	for kind: String in ["health", "armor", "ammo", "weapon", "key", "collectible", "item"]:
		var k := Pickup.new()
		k.kind = kind
		k.id = {"weapon": "fists", "key": "red"}.get(kind, "")
		of[kind] = k.sound()
		k.free()
	var keys := of.values()
	check("every kind of pickup has a sound of its own %s" % [keys], keys.all(func(s: String) -> bool: return keys.count(s) == 1 and Sfx.stream(s) != null))


# ================================================================== pieces of music

const TINY := {"bpm": 240, "form": ["A"], "room": [0.1, 0.3, 0.2], "chords": {"A": [[48, 60, 64, 67], [41, 57, 60, 65], [43, 55, 59, 62], [48, 55, 60, 64]]},
	"layers": [{"i": "ep", "steps": "x...o...x...o...", "g": 0.4}, {"i": "bass", "line": "r...f...r...v...", "g": 0.4, "oct": -12}, {"i": "kick", "beat": "x...x...x...x...", "g": 0.5},
		{"i": "pluck", "arp": "0.1.2.3.", "g": 0.4}, {"i": "glass", "tune": {"A": [[0, 76, 1], [4, 72, 2]]}, "g": 0.3}]}

func _pieces() -> void:
	var bad := []
	for id: String in MusicPieces.PIECES.keys() + Registry.music_pieces.keys():
		bad.append_array(MusicPieces.problems(id, MusicPieces.row(id)))
	check("every piece is written the way it should be %s" % [bad], bad.is_empty())
	check("a pattern with a step too many is noticed", MusicPieces.problems("x", {"form": ["A"], "chords": {"A": [[1], [1], [1], [1]]}, "layers": [{"i": "kick", "beat": "x...x"}]}).size() == 1)
	var short := MusicPieces.PIECES.keys().filter(func(id: String) -> bool: return MusicPieces.seconds(id) < 20.0)
	check("none is over in a moment %s" % [short], short.is_empty())
	Registry.music_pieces = Registry.music_pieces.merged({"t_tiny": TINY.merged({"layers": (TINY.layers as Array).slice(0, 4)}, true)})
	var s := MusicPieces.render("t_tiny", false)
	var l := _loud(s)
	check("one is made: as long as it says, in stereo, neither silent nor a roar (%.2f, %.2f)" % l, absf(s.get_length() - 4.0) < 0.01 and s.stereo and l[0] > 0.1 and l[1] > 0.02 and l[1] < 0.35)
	var small := MusicPieces.render("t_tiny")
	check("and packed small", small.format == AudioStreamWAV.FORMAT_QOA and small.data.size() * 4 < s.data.size() and small.loop_mode == AudioStreamWAV.LOOP_FORWARD)
	var kept := MusicPieces.kept("t_tiny")
	var back := MusicPieces.kept("t_tiny")
	check("the second time it's read back, just the same", back.data == kept.data and back.loop_end == small.loop_end and absf(back.get_length() - 4.0) < 0.2)
	var up := MusicPieces.render("gather", false)
	var third := up.data.size() / 12 * 4
	var from := AudioStreamWAV.new()
	var to := AudioStreamWAV.new()
	from.data = up.data.slice(0, third)
	to.data = up.data.slice(third * 2)
	check("a build-up gets louder and louder, and doesn't go round and round (%.3f to %.3f)" % [_loud(from)[1], _loud(to)[1]], _loud(to)[1] > _loud(from)[1] * 4.0 and up.loop_mode == AudioStreamWAV.LOOP_DISABLED
		and absf(up.get_length() - MusicPieces.seconds("gather")) < 0.01)
	Registry.music_pieces = Registry.music_pieces.merged({"t_tiny": TINY}, true)
	var new := MusicPieces.kept("t_tiny")
	check("a piece that was changed is made again, and the old one goes", new.data != back.data and _kept("t_tiny_") == 1)
	for f in DirAccess.get_files_at(MusicPieces.KEPT):
		if f.begins_with("t_tiny_"):
			DirAccess.remove_absolute(MusicPieces.KEPT + "/" + f)


func _kept(start: String) -> int:
	return Array(DirAccess.get_files_at(MusicPieces.KEPT)).filter(func(f: String) -> bool: return f.begins_with(start)).size()


# ================================================================== lists that take turns

func _lists() -> void:
	var lost := []
	for id: String in MusicPieces.LISTS.keys() + Registry.music_lists.keys():
		var those := Sfx.music_list(id)
		lost.append_array(those.filter(func(t: String) -> bool: return MusicPieces.row(t.trim_prefix("synth:")).is_empty() if t.begins_with("synth:") else not ResourceLoader.exists(t)))
		if those.is_empty():
			lost.append(id)
	check("lists only name music that's there %s" % [lost], lost.is_empty())
	check("where recordings stand in, they're by themselves", MusicPieces.STAND_INS.all(func(id: String) -> bool:
		var made := Sfx.music_list(id).filter(func(t: String) -> bool: return t.begins_with("synth:")).size()
		return made == 0 or made == Sfx.music_list(id).size() or Registry.music_lists.has(id)))
	# three short ones, so that it doesn't take minutes
	var rows := {}
	for i in 3:
		rows["t_%d" % i] = TINY.merged({"bpm": 236 + i * 4}, true)
	Registry.music_pieces = Registry.music_pieces.merged(rows)
	Registry.music_lists = Registry.music_lists.merged({"t_three": ["t_0", "t_1", "t_2"], "t_none": []})
	Sfx.prepare_music("list:t_three")
	var first := Sfx._peek("t_three")
	await until(20.0, func() -> bool: return Sfx._made.has(first.trim_prefix("synth:")))
	Sfx.play_music("list:t_three", 0.05)
	check("what was prepared is there at once", Sfx.music_ready() and Sfx.music_track() == first and Sfx.music_id() == "list:t_three")
	var order := [Sfx.music_track()]
	for i in 8:
		await until(20.0, func() -> bool: return Sfx.music_ready() and Sfx._making == "")
		Sfx._next_at = Sfx._clock                       # its time is up
		var was: String = order[-1]
		await until(5.0, func() -> bool: return Sfx.music_track() != was)
		order.append(Sfx.music_track())
	var twice := false
	for i in order.size() - 1:
		twice = twice or order[i] == order[i + 1]
	check("one follows the other, never the same again at once %s" % [order.map(func(t: String) -> String: return t.trim_prefix("synth:t_"))], not twice)
	check("all three have their turn before one comes back", [0, 3, 6].all(func(i: int) -> bool: return order[i] != order[i + 1] and order[i + 1] != order[i + 2] and order[i] != order[i + 2]))
	check("with a beat to go by", Sfx.beat_phase() >= 0.0)
	# quick changes: a fight that begins, ends and begins again
	for t: String in ["synth:t_0", "synth:t_1", "synth:t_2", "synth:t_0"]:
		Sfx.play_music(t, 0.6)
		await get_tree().create_timer(0.1).timeout
	await get_tree().create_timer(1.0).timeout
	check("after a few quick changes the last one still plays", Sfx._music.playing and Sfx.music_track() == "synth:t_0" and Sfx._music.volume_db > -3.0 and not Sfx._music_b.playing)
	Sfx.play_music("list:t_none", 0.05)
	await get_tree().create_timer(0.3).timeout
	check("an empty list is silence", Sfx.music_id() == "" and not Sfx._music.playing)
	Sfx.play_music("synth:t_1", 0.05)
	Sfx.stop_music(0.05)
	await get_tree().create_timer(0.3).timeout
	check("and off is off", not Sfx._music.playing and Sfx.beat_phase() < 0.0)
	for f in DirAccess.get_files_at(MusicPieces.KEPT):
		if f.begins_with("t_"):
			DirAccess.remove_absolute(MusicPieces.KEPT + "/" + f)

