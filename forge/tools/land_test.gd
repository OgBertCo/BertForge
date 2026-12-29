extends Node3D
## Scripted checks for hilly land (BERT-FORGE §10.16) and for the maps that Wilds makes (§10.17): heights and level places, what
## the ground looks like, walking and finding the way on slopes, maps made from a seed, and the panel that asks for them.
##   godot --path . res://forge/tools/land_test.tscn [-- --only=shape,looks,walk,wilds,ways,new]

class Keys_:
	extends ActorBrain
	var move := Vector2.ZERO

	func think(input: ActorInput, _real: float) -> void:
		for b in ActorInput.BUTTONS:
			input.set_held(b, false)
		input.move = move
		input.look = Vector2.ZERO
		input.commit()


var results := []


func _ready() -> void:
	var only := str(Game.args.get("only", "")).split(",", false)
	for part: Array in [["shape", _shape], ["looks", _looks], ["walk", _walk], ["wilds", _wilds], ["ways", _ways], ["new", _new]]:
		if only.is_empty() or only.has(part[0]):
			await (part[1] as Callable).call()
	Engine.time_scale = 1.0
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("land test: %d checks, %d failed" % [results.size(), fails])
	get_tree().quit(1 if fails > 0 else 0)


func check(what: String, ok: bool) -> void:
	results.append([what, ok])
	print(("PASS  " if ok else "FAIL  ") + what)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## 60 x 60 with a hill, a house on its slope, a pond, a level yard and a road over the hill.
func _data() -> LevelData:
	var d := LevelData.blank(60, 60, 2, "~")
	for y in 60:
		for x in 60:
			d.set_ch(x, y, 0, ",")
	for y in range(30, 36):                     # the house
		for x in range(18, 24):
			d.set_ch(x, y, 0, "#" if x in [18, 23] or y in [30, 35] else ".")
	d.set_ch(20, 35, 0, "D")
	for y in range(8, 13):
		for x in range(44, 50):
			d.set_ch(x, y, 0, "/" if x in [46, 47] and y == 10 else "'")
	d.set_ch(3, 30, 0, "S")
	d.set_ch(56, 30, 0, "S")
	d.meta = {"mode": "arena", "name": "Slope", "ground": true, "roof_default": false, "land": {"seed": 3, "rough": [0.0, 20.0],
		"shapes": [{"kind": "hill", "at": [30, 30], "r": 20, "up": 14}, {"kind": "level", "at": [46, 10], "r": 6, "to": 3.0, "rim": 6}],
		"flat": [[8, 44, 16, 52]], "looks": ["grass", {"look": "sand", "shore": 2.5}, {"look": "rock", "above": 9}, {"look": "gravel", "rect": [8, 44, 16, 52]}],
		"roads": [{"line": [[4, 24], [30, 26], [56, 24]], "wide": 3, "look": "asphalt"}]}}
	return d


func _shape() -> void:
	var d := _data()
	check("the level check has nothing against it", Land.problems(d).is_empty())
	var land := Land.of(d)
	check("a hill goes up", land.mid(30, 28) > 8.0 and land.mid(3, 3) < 0.5 and land.most > land.mid(30, 28) - 0.1 and land.most <= 15.0)
	var same := true
	for y in range(29, 37):
		for x in range(17, 25):
			same = same and is_equal_approx(land.mid(x, y), land.mid(20, 32)) and land.rise_in(x, y) < 0.01
	check("a house and the cells round it stand level on its slope", same and land.mid(20, 32) > 1.0)
	same = true
	for y in range(8, 13):
		for x in range(44, 50):
			same = same and is_equal_approx(land.mid(x, y), land.mid(46, 10))
	check("so does a pond, up in its hollow", same and absf(land.mid(46, 10) - 3.0) < 0.3)
	check("and a yard that asks for it", is_equal_approx(land.mid(8, 44), land.mid(16, 52)))
	var steepest := 0.0
	for y in range(37, 58):                     # beyond the house, where nothing but the hill and its smoothing are
		for x in range(18, 24):
			steepest = maxf(steepest, land.rise_in(x, y))
	check("the ground goes down from it in a slope and not over a cliff", steepest < Land.CLIFF)
	check("it's as high between the corners of a cell as they say", absf(land.at(30.5 * 3.0, 28.5 * 3.0) - land.mid(30, 28)) < 0.4)
	check("without \"land\" there is none", Land.of(LevelData.blank(10, 10, 1, ",")) == null)
	for bad: Array in [[{"hills": 3}, "hills"], [{"shapes": [{"kind": "volcano", "at": [1, 1], "r": 3}]}, "none of"], [{"shapes": [{"kind": "ridge", "at": [1, 1], "r": 3}]}, "line"],
			[{"looks": ["lava"]}, "lava"], [{"roads": [{"line": [[1, 1]]}]}, "two points"]]:
		var b := _data()
		b.meta["land"] = bad[0]
		check("the level check knows what's wrong with %s" % str(bad[0]).left(50), Land.problems(b).size() == 1 and str(Land.problems(b)[0]).contains(bad[1]) \
			and LevelValidator.check(b).any(func(i: Dictionary) -> bool: return str(i.text).contains(bad[1])))


func _looks() -> void:
	var d := _data()
	var land := Land.of(d)
	check("what the ground is: grass, sand by the water, rock on top, gravel in the yard", land.look_at(10.0, 10.0) == "grass" and land.look_at(43.0 * 3.0, 10.5 * 3.0) == "sand"
		and land.look_at(90.0, 93.0) == "rock" and land.look_at(36.0, 144.0) == "gravel")
	check("and a road over all of them", land.look_at(30.0, 24.7 * 3.0) == "asphalt" and land.look_at(90.0, 26.0 * 3.0) == "asphalt" and land.road[24 * 60 + 8] == 1)
	check("wheels hold better on a road than on sand", land.grip_at(30.0, 24.7 * 3.0) > land.grip_at(43.0 * 3.0, 10.5 * 3.0))
	var img := LoadingView.plan(d)
	var g := Land.tint("grass")
	var at := img.get_pixel(5, 5)
	check("a map shows it in its colours", at.g > at.r and at.g > at.b and absf(at.g - g.g) < 0.25 and img.get_pixel(12, 48).s < 0.25 and img.get_pixel(30, 30).is_equal_approx(img.get_pixel(30, 30)))
	check("a hill's bright side and its dark one", img.get_pixel(19, 19).v > img.get_pixel(41, 41).v)
	d.meta["walls"] = [{"rect": [18, 30, 23, 35], "theme": "somewhere"}]
	check("a part of a level has other walls", GridLevel.theme_at(d, Vector3i(20, 32, 0)) == "somewhere" and GridLevel.theme_at(d, Vector3i(5, 5, 0)) == d.theme_for(0))


func _walk() -> void:
	var d := _data()
	var lv := GridLevel.create(d)
	add_child(lv)
	await frames(3)
	check("the level goes by it while it's there", LevelData.land == lv.land and lv.land != null)
	var top := LevelData.cell_center(30, 28, 0)
	check("a cell's middle is up on it, and the way back leads to the cell", absf(top.y - lv.land.mid(30, 28)) < 0.05 and LevelData.world_to_cell(top + Vector3.UP * 0.3) == Vector3i(30, 28, 0))
	var way := lv.find_path(LevelData.cell_center(3, 30, 0), LevelData.cell_center(56, 30, 0))
	check("there's a way across", way.size() > 10 and way[way.size() - 1].distance_to(LevelData.cell_center(56, 30, 0)) < 3.0)
	var ray := PhysicsRayQueryParameters3D.create(top + Vector3.UP * 20.0, top + Vector3.DOWN * 20.0, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	check("the ground is where it looks to be", not hit.is_empty() and absf((hit.position as Vector3).y - top.y) < 0.15)
	var p := ForgePlayer.new()
	var brain := Keys_.new()
	p.setup(TestKit.hero(), brain, true)
	p.position = LevelData.cell_center(30, 50, 0) + Vector3.UP * 0.1
	add_child(p)
	await frames(20)
	var low := p.global_position.y
	p.yaw = 0.0                                 # north, up the hill
	brain.move = Vector2(0, -1)
	var off := 0.0
	var up := low
	for i in 60 * 5:
		await get_tree().physics_frame
		off = maxf(off, absf(p.global_position.y - LevelData.rise(p.global_position.x, p.global_position.z)))
		up = maxf(up, p.global_position.y)
	check("somebody walks up it and keeps their feet on the ground (%.1f m up, %.2f off)" % [up - low, off], up > low + 1.0 and off < 0.6)
	p.queue_free()
	lv.queue_free()
	await frames(3)
	check("and nothing is left of it afterwards", LevelData.land == null and absf(LevelData.cell_center(30, 28, 0).y) < 0.01)


# ------------------------------------------------------------------ maps from a seed

func _wilds() -> void:
	var a := Wilds.make({"players": 16, "seed": 4, "style": "voxel"})
	var b := Wilds.make({"players": 16, "seed": 4, "style": "voxel"})
	var c := Wilds.make({"players": 16, "seed": 5, "style": "americano"})
	check("the same choice makes the same map", a.to_text() == b.to_text() and JSON.stringify(a.meta) == JSON.stringify(b.meta))
	check("another number another one", a.to_text() != c.to_text())
	check("in the style they chose", not AmericanoLook.wanted(a) and AmericanoLook.wanted(c))
	for players: int in Wilds.SIZES:
		for relief: String in Wilds.RELIEFS:
			var d := Wilds.make({"players": players, "seed": 11, "relief": relief})
			var land := Land.of(d)
			var bad := LevelValidator.check(d).filter(func(i: Dictionary) -> bool: return not str(i.text).contains("Nobody can tell"))
			check("for %d, %s: loot for all (%d), places, starts, nothing to put right %s" % [players, relief, d.find_all("O").size(), bad.slice(0, 2)], bad.is_empty() and d.find_all("O").size() >= players * 3
				and d.meta.areas.size() >= 4 and d.find_all("S").size() == players and int(d.meta.max_players) == players)
			var want: Vector2 = {"flat": Vector2(0, 5), "hills": Vector2(5, 26), "mountains": Vector2(14, 71)}[relief]
			check("  and as high as that says (%.0f m)" % land.most, land.most > want.x and land.most < want.y)
	var dry := Wilds.make({"players": 16, "seed": 2, "relief": "flat", "biomes": ["dry"]})
	check("of the country they chose and no other", not JSON.stringify(dry.meta.land.looks).contains("forest") and JSON.stringify(dry.meta.land.looks).contains("dry"))


## Nobody lands where there's no way out, and no loot lies where nobody gets.
func _ways() -> void:
	for o: Dictionary in [{"players": 16, "seed": 21, "style": "voxel"}, {"players": 16, "seed": 22, "style": "americano"}, {"players": 30, "seed": 23, "style": "voxel"}]:
		var d := Wilds.make(o)
		var lv := GridLevel.create(d)
		add_child(lv)
		await frames(2)
		var g := lv.graph_for(GridLevel.CLIMB)
		var start: Vector3i = d.find_all("S")[0]
		var from := lv.pid(start.x, start.y, 0)
		var none := []
		var loot := d.find_all("O")
		for i in range(0, loot.size(), 3):
			var c: Vector3i = loot[i]
			var id := lv.pid(c.x, c.y, c.z)
			if not g.has_point(id) or g.get_id_path(from, id).is_empty():
				none.append(c)
		check("on the map for %d with seed %d there's a way to all of the loot %s" % [o.players, o.seed, none.slice(0, 4)], none.is_empty())
		lv.queue_free()
		await frames(2)


func _new() -> void:
	var got := []
	var m := NewMap.open(func(d: LevelData) -> void: got.append(d))
	for i in 600:
		await get_tree().process_frame
		if m._map != null:
			break
	check("the panel shows the map before anybody has to decide", m._map != null and m._picture.texture != null and m._name.text != "")
	m._pick("players", 16)
	m._pick("style", "americano")
	m._name.text = "Test Hollow"
	m._named = true
	for i in 600:
		await get_tree().process_frame
		if m._map != null and int(m._map.meta.max_players) == 16:
			break
	m._go.pressed.emit()
	await get_tree().process_frame
	check("and hands over what they chose", got.size() == 1 and got[0].meta.name == "Test Hollow" and AmericanoLook.wanted(got[0]) and got[0].width == Wilds.SIZES[16])
	var one := NewMap.keep(got[0])
	var two := NewMap.keep(got[0])
	check("it's one of the player's levels then, and never over another", one != "" and two != "" and one != two and LevelData.load_file(one).to_text() == got[0].to_text())
	check("which can be chosen to play", MatchSetup.levels().any(func(l: Dictionary) -> bool: return l.path == one and (l["for"] as Array).has("royale") and int(l.holds) == 16))
	for p: String in [one, two]:                 # both are this test's
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LevelData.sidecar_path(p)))
