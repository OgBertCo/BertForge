extends Node3D
## Scripted checks for what helps a player along (BERT-FORGE §13.8 to §13.10): the map of what they've seen,
## directions that don't give the way away, help with aiming for a controller, and the difficulty of missions.
##   godot --path . res://forge/tools/assist_test.tscn [-- --only=map,guide,aim,difficulty]

const ART := """
##########################
#.......#........#.......#
#.......#........#.......#
#.S.....D........1....X..#
#.......#........#.......#
#.......#....!...#.......#
##########################
---
~~~~~~~~~~~~~~~~~~~~~~~~~~
~~~~~~~~~~~~~~~~~~~~~~~~~~
~~~~~~~~~~~~~~~~~~~~~~~~~~
~~~~~~~~~~~~~~~~~~~~~~~~~~
~~~~~~~~~~~~~~~~~~~~~~~~~~
~......~~~~~~~~~~~~~~~~~~~
~~~~~~~~~~~~~~~~~~~~~~~~~~
"""

var results := []
var level: GridLevel
var director: MissionDirector
var way: Wayfinder
var player: ForgePlayer
var stick := Stick.new()


## A brain that holds a controller.
class Stick extends ActorBrain:
	var help := AimHelp.new()
	var right := Vector2.ZERO
	var left := Vector2.ZERO
	var aim := false

	func think(input: ActorInput, real: float) -> void:
		input.look = right * LocalBrain.PAD_LOOK * real * right.length()
		input.move = left
		input.set_held("aim", aim)
		input.commit()
		input.look = help.steer(body, input.look, right, input, real)


func _ready() -> void:
	var only := str(Game.args.get("only", "")).split(",", false)
	for part: Array in [["map", _map], ["guide", _guide], ["aim", _aim], ["difficulty", _difficulty]]:
		if only.is_empty() or only.has(part[0]):
			_fresh()
			await (part[1] as Callable).call()
	_fresh()
	for r in results:
		print(("PASS  " if r[1] else "FAIL  ") + str(r[0]))
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("assist test: %d checks, %d failed" % [results.size(), fails])
	Game._save_in = -1.0
	get_tree().quit(1 if fails > 0 else 0)


func check(what: String, ok: bool) -> void:
	results.append([what, ok])


## Sixtieths of a second, whatever the physics run at.
func frames(n: int) -> void:
	for i in n * Engine.physics_ticks_per_second / 60:
		await get_tree().physics_frame


func _fresh() -> void:
	for p: Array in SettingsTable.pages():
		Game.reset_settings(p[0])


## `yaw`: where they look, in degrees; -90 is east.
func _stage(meta := {}, yaw := -90.0) -> void:
	if level:
		level.queue_free()
		director.queue_free()
		way.queue_free()
		await level.tree_exited
	Game.params = {"freeze_enemies": true}
	var d := LevelData.parse(ART)
	d.meta = {"name": "Three rooms", "mode": "mission", "objectives": [{"type": "unlock", "id": "red", "color": "red"}, {"type": "reach", "id": "out"}]}.merged(meta, true)
	level = GridLevel.create(d)
	add_child(level)
	stick = Stick.new()
	player = ForgePlayer.new()
	player.setup(TestKit.hero(), stick, true)
	player.position = LevelData.cell_center(2, 3, 0) + Vector3.UP * 0.05
	player.rotation.y = deg_to_rad(yaw)
	level.entities.add_child(player)
	director = MissionDirector.new()
	add_child(director)
	director.setup(level, player)
	way = Wayfinder.new()
	add_child(way)
	way.setup(director, SeenMap.new(level))
	director.begin()
	await frames(20)


func _put(x: int, y: int) -> void:
	player.global_position = LevelData.cell_center(x, y, 0) + Vector3.UP * 0.05
	player.velocity = Vector3.ZERO


func _foe(at: Vector3) -> Enemy:
	var e := Enemy.create(TestKit.enemy())
	level.entities.add_child(e)
	e.global_position = at
	return e


# ================================================================== the map

## Not from the texture: without a screen those never change.
func _pixel(m: SeenMap, x: int, y: int) -> Color:
	m.picture(0)
	return (m._pictures[[0, m.whole]].img as Image).get_pixel(x, y)


func _map() -> void:
	await _stage()
	var m := way.seen
	check("the room you're in is on the map, the next one isn't", m.seen(Vector3i(1, 1, 0)) and m.seen(Vector3i(7, 5, 0)) and not m.seen(Vector3i(10, 3, 0)))
	check("so are its walls, corners and door", m.seen(Vector3i(0, 0, 0)) and m.seen(Vector3i(8, 6, 0)) and m.seen(Vector3i(8, 3, 0)))
	check("nobody sees upstairs from down here", not m.seen(Vector3i(3, 5, 1)))
	check("the picture shows what's been seen and nothing else", _pixel(m, 2, 2).a > 0.5 and _pixel(m, 10, 3).a == 0.0)
	var before := m.news
	var door: Door = level.doors["0:8:3"]
	_put(7, 3)
	await frames(60)
	check("a shut door hides the next room until it opens (%s)" % door.is_open, door.is_open == m.seen(Vector3i(10, 3, 0)))
	door.open_for(player)
	await frames(40)
	check("an open one lets you see in", m.seen(Vector3i(12, 3, 0)) and m.news > before and not m.seen(Vector3i(20, 3, 0)))
	check("and the picture grows with it", _pixel(m, 12, 3).a > 0.5)
	var saved := way.save_state()
	m.reveal("all")
	check("a plan of the place shows all of it", m.seen(Vector3i(20, 3, 0)) and m.seen(Vector3i(3, 5, 1)))
	way.load_state(saved)
	check("a checkpoint remembers how much you had seen", m.seen(Vector3i(12, 3, 0)) and not m.seen(Vector3i(20, 3, 0)) and _pixel(m, 20, 3).a == 0.0)
	m.whole = true
	check("the whole floor, for those who want it", m.seen(Vector3i(20, 3, 0)) and _pixel(m, 20, 3).a > 0.5)
	level.break_wall(Vector3i(8, 1, 0))
	var bit := (m._pictures[[0, true]].img as Image).get_data()
	var anew: bool = m._pictures[[0, true]].stale
	m._repaint()
	m.picture(0)
	check("a wall that's gone is painted over where it was, not the whole map anew", not anew and bit == (m._pictures[[0, true]].img as Image).get_data())
	m.whole = false
	check("the size of what's been seen", m.extent(0) == Rect2i(0, 0, 18, 7) and not m.extent(1).has_area())
	# the player's choice, and the level's
	var d := level.data
	Game.set_setting("minimap", "off")
	var off := Minimap.kind(d)
	Game.set_setting("minimap", "whole")
	var all := Minimap.kind(d)
	d.meta["map"] = "seen"
	var less := Minimap.kind(d)
	d.meta["map"] = "off"
	check("off, all, or as the level says", off == "off" and all == "whole" and less == "seen" and Minimap.kind(d) == "off")
	# enemies
	await _stage()
	m = way.seen
	var front := _foe(LevelData.cell_center(6, 3, 0))
	var back := _foe(LevelData.cell_center(1, 3, 0))
	var other := _foe(LevelData.cell_center(12, 3, 0))
	await frames(30)
	var knows := func(e: Enemy) -> bool: return m.spotted.has(e.get_instance_id())
	check("you know of the enemy you see, not of the one behind you or next door", knows.call(front) and not knows.call(back) and not knows.call(other))
	player.set_facing(PI * 0.5)
	await frames(30)
	check("turn round, and you know of that one too", knows.call(back) and knows.call(front))
	await frames(int((SeenMap.REMEMBER + 0.3) * 60.0))
	check("one you lost sight of is soon forgotten", knows.call(back) and not knows.call(front))


# ================================================================== directions

func _guide() -> void:
	await _stage()
	check("nothing is shown before you ask", way.shown().is_empty() and way.goals.size() == 1)
	var yes := way.ask()
	var g: Dictionary = way.shown()[0] if way.shown().size() == 1 else {}
	var card := LevelData.cell_center(13, 5, 0)
	var off := Vector2(g.pos.x - card.x, g.pos.z - card.z).length() if not g.is_empty() else 0.0
	check("asking gives a ring somewhere round it (%.1f m off)" % off, yes and not g.is_empty() and not g.exact and off > 1.0 and off < Wayfinder.RADIUS)
	var said := str(way.words()[1])
	check("and words: which way and roughly how far (%s)" % said, said.contains("east") and said.contains("not far") and not said.contains(" m"))
	var where: Vector3 = g.pos
	check("then it needs a rest", not way.ask())
	way.rest = 0.0
	way.ask()
	check("asking again gives the same ring away, no more", way.shown()[0].pos == where)
	for r: String in way.rings:
		way.rings[r].t = 0.1
	await frames(20)
	check("the ring fades", way.shown().is_empty())
	# seeing it
	_put(13, 2)
	player.set_facing(PI)
	await frames(30)
	g = way.shown()[0] if not way.shown().is_empty() else {}
	check("what you've laid eyes on is on the map for good", not g.is_empty() and g.exact and g.pos.distance_to(card) < 0.5)
	check("and the words say how many metres (%s)" % way.words()[1], str(way.words()[1]).contains(" m"))
	var saved := way.save_state()
	way.found.clear()
	way.load_state(saved)
	player.set_facing(0.0)
	await frames(20)
	check("a checkpoint remembers that too", not way.shown().is_empty() and way.shown()[0].exact)
	player.keys["red"] = true
	await frames(20)
	check("with the card in hand, it's the door", way.goals.size() == 1 and way.goals[0].node == level.doors["0:17:3"])
	(level.doors["0:17:3"] as Door).unlock()
	await frames(20)
	check("then the next objective", way.goals.size() == 1 and way.goals[0].node is TriggerZone and not way.goals[0].exact)
	# the player's choice
	Game.set_setting("guide", "markers")
	await frames(20)
	check("markers show the exact place without asking", way.shown().size() == 1 and way.shown()[0].exact)
	Game.set_setting("guide", "off")
	way.rest = 0.0
	check("off is off", not way.ask() and way.shown().is_empty())
	Game.set_setting("guide", "hints")
	level.data.meta["guide"] = false
	check("a level can leave them on their own", not way.ask())
	# the sidecar's word
	await _stage({"objectives": [{"type": "reach", "id": "out", "guide": "none"}]})
	way.ask()
	check("an objective they have to look for says so (%s)" % way.words()[1], way.goals.is_empty() and str(way.words()[1]).contains("Look around"))
	await _stage({"objectives": [{"type": "event", "id": "up", "event": "nothing", "at": [3, 5, 1]}]})
	way.ask()
	check("it names the floor (%s)" % way.words()[1], str(way.words()[1]).contains("one floor up"))
	await _stage({"objectives": [{"type": "event", "id": "vault", "event": "nothing", "area": "v"}], "areas": [{"id": "v", "name": "Vault", "rect": [18, 1, 24, 5]}]})
	way.ask()
	check("an area is a ring as wide as itself", way.shown().size() == 1 and not way.shown()[0].exact and is_equal_approx(way.shown()[0].radius, 7 * 3.0 * 0.5))
	_put(20, 3)
	await frames(20)
	check("and stays one", not way.goals[0].exact)
	await _stage({"objectives": [{"type": "reach", "id": "out", "guide": "exact"}]})
	check("a place they know is on the map from the start", way.shown().size() == 1 and way.shown()[0].exact)
	# lost
	await _stage()
	way._still = Wayfinder.LOST + 1.0
	check("wandering about is noticed", way.lost())
	_put(7, 3)
	(level.doors["0:8:3"] as Door).open_for(player)
	await frames(40)
	check("finding something new ends it", not way.lost())
	# stuck for five minutes
	check("looking about isn't getting on", way.stuck > 0.0 and way.helping().is_empty())
	way.stuck = Wayfinder.patience() * 60.0 - 0.2
	await frames(40)
	var h := way.helping()
	check("five minutes without getting on, and they're shown roughly where", not h.is_empty() and not h.exact and (h.pos as Vector3).distance_to(way.goals[0].pos) < Wayfinder.RADIUS and way.shown().has(h))
	check("the same when it's loaded again", float(way.save_state().stuck) > 299.0)
	player.keys["red"] = true                        # progress of a kind: another place, the same objective
	await frames(20)
	check("it goes along with what's next", not way.helping().is_empty())
	(level.doors["0:17:3"] as Door).unlock()
	await frames(20)
	check("they've got on with it: gone again", way.helping().is_empty() and way.stuck < 1.0)
	way.stuck = 9999.0
	Game.set_setting("guide_stuck", 0)
	await frames(20)
	check("unless they'd rather not be told", way.helping().is_empty())
	Game.set_setting("guide_stuck", 5)
	var bad := []
	for id: String in Registry.missions:
		var path := str(Registry.missions[id].get("level", ""))
		var d := LevelData.load_file(path if path.begins_with("res://") else "res://game/levels/%s.txt" % path)
		if d:
			for w: Dictionary in LevelValidator.check(d):
				if str(w.text).contains("where it is"):
					bad.append("%s: %s" % [id, w.text])
	var wrong := LevelData.parse(ART)
	wrong.meta = {"map": "some", "objectives": [{"type": "event", "id": "a", "event": "mine"}, {"type": "event", "id": "b", "event": "mine", "at": [90, 2, 0]},
		{"type": "reach", "id": "c", "area": "nowhere"}, {"type": "reach", "id": "d", "guide": "maybe"}], "radio": [{"on": "start", "map": "attic"}]}
	var narrow := LevelData.blank(9, 7)
	narrow.set_ch(4, 3, 0, "D")
	for y in [1, 2, 4, 5]:
		narrow.set_ch(4, y, 0, "#")
	var in_the_way := func() -> bool: return LevelValidator.check(narrow).any(func(w: Dictionary) -> bool: return str(w.text).contains("in front of this door"))
	check("a door with nothing in front of it is fine", not in_the_way.call())
	var had := Registry.props
	Registry.props = had.merged({"test_cupboard": {"name": "Cupboard", "group": "Furniture", "hp": 0.0}})
	narrow.meta["props"] = [{"prop": "test_cupboard", "pos": [10.5, 0.0, 16.6], "yaw": 0.0}]
	check("nor is something beside the way a problem", not in_the_way.call())
	narrow.meta.props[0].pos = [10.5, 0.0, 10.5]
	check("but something right behind a door is mentioned", in_the_way.call())
	Registry.props = had
	var said_ := " ".join(LevelValidator.check(wrong).map(func(w: Dictionary) -> String: return str(w.text)))
	check("the validator names what can't work", ["\"map\" is", "where it is: objective 'a'", "'b': \"at\"", "'nowhere'", "'d': \"guide\"", "'attic'"].all(func(t: String) -> bool: return said_.contains(t)))
	check("every objective of this game's missions has a place, or says it has none %s" % [bad], bad.is_empty())


# ================================================================== aiming

## Where the player looks, compared with somebody: {yaw (degrees beside), pitch, body}.
func _view(e: Node3D) -> Dictionary:
	var eye := player.aim_transform()
	var v := AimHelp.angles(-eye.basis.z)
	var b := AimHelp.body(e, eye)
	return {"yaw": rad_to_deg(angle_difference(v.x, b.mid.x)), "pitch": v.y, "body": b}


## Looks at somebody, `off` degrees to the side, at `k` of their height.
func _look_at(e: Node3D, off := 0.0, k := 0.6) -> void:
	stick.right = Vector2.ZERO
	stick.left = Vector2.ZERO
	stick.aim = false
	await frames(3)
	var eye := player.aim_transform().origin
	var to := e.global_position + Vector3.UP * 1.8 * k - eye
	var a := AimHelp.angles(to)
	player.set_facing(a.x + deg_to_rad(off))
	player.pitch = a.y
	stick.help = AimHelp.new()
	await frames(3)


## Turns the stick for a second and says how far the view went, in degrees.
func _sweep(e: Enemy, level_: String) -> float:
	Game.set_setting("aim_help", level_)
	await _look_at(e, 3.0)
	var from := player.yaw
	stick.right = Vector2(0.45, 0)
	await frames(15)
	stick.right = Vector2.ZERO
	return rad_to_deg(absf(angle_difference(from, player.yaw)))


func _aim() -> void:
	await _stage()
	if player.weapons.is_melee():
		player.weapons.give("rifle" if Registry.weapons.has("rifle") else str(Registry.weapon_order[0]))
	var e := _foe(LevelData.cell_center(6, 3, 0))
	await frames(10)
	var off := await _sweep(e, "off")
	var light := await _sweep(e, "light")
	var normal := await _sweep(e, "normal")
	var strong := await _sweep(e, "strong")
	check("the stick slows down over a body (%.1f, %.1f, %.1f, %.1f degrees)" % [off, light, normal, strong], off > light and light > normal and normal > strong and strong > 0.5)
	Game.set_setting("aim_help", "normal")
	await _look_at(e, 1.0, 0.2)
	stick.aim = true
	await frames(90)
	var v := _view(e)
	check("it settles on the middle of the body (%.2f degrees off)" % v.yaw, absf(v.yaw) < 0.4 and v.pitch > v.body.hip - 0.01 and v.pitch < v.body.chest + 0.01)
	check("and not on the head", v.pitch < v.body.neck and not stick.help.heads)
	# the flick
	stick.right = Vector2(0, -0.7)
	var up := false
	for i in 60:
		await get_tree().physics_frame
		if stick.help.heads:
			up = true
			break
	stick.right = Vector2.ZERO
	await frames(60)
	v = _view(e)
	check("a push of the stick takes it to the head, and it stays", up and v.pitch > v.body.neck and stick.help.heads)
	# recoil isn't a flick
	stick.help = AimHelp.new()
	stick.aim = false
	await _look_at(e, 0.0, 0.93)
	v = _view(e)
	var high: bool = v.pitch > v.body.neck
	stick.aim = true
	await frames(90)
	v = _view(e)
	check("recoil that climbs to the head doesn't count", high and v.pitch < v.body.neck)
	# raising the sights
	await _look_at(e, 6.0)
	stick.aim = true
	await frames(12)
	v = _view(e)
	check("raising your sights near somebody turns you to them (%.1f degrees off)" % v.yaw, absf(v.yaw) < rad_to_deg(v.body.wide))
	stick.aim = false
	await frames(5)
	await _look_at(e, 20.0)
	var was := player.yaw
	stick.aim = true
	await frames(20)
	check("not to somebody well to the side", absf(angle_difference(was, player.yaw)) < 0.001)
	Game.set_setting("aim_help", "light")
	await _look_at(e, 5.0)
	was = player.yaw
	stick.aim = true
	await frames(20)
	check("and never with only a little help", absf(angle_difference(was, player.yaw)) < 0.001)
	# hands off
	Game.set_setting("aim_help", "strong")
	await _look_at(e, 1.5)
	was = player.yaw
	await frames(40)
	check("nothing moves by itself with your hands off", is_equal_approx(was, player.yaw))
	# somebody walking past
	Game.set_setting("aim_help", "normal")
	await _look_at(e)
	stick.left = Vector2(0, 0.12)
	was = player.yaw
	for i in 30:
		e.global_position.z += 0.04
		await get_tree().physics_frame
	stick.left = Vector2.ZERO
	v = _view(e)
	var kept := rad_to_deg(absf(angle_difference(was, player.yaw)))
	check("the view keeps up with part of how they move (%.1f of %.1f degrees)" % [kept, kept + absf(v.yaw)], kept > 1.0 and absf(v.yaw) > 0.3)
	# out of sight
	e.global_position = LevelData.cell_center(12, 3, 0)
	await frames(5)
	await _look_at(e, 1.0)
	stick.aim = true
	was = player.yaw
	await frames(30)
	check("no help finding who's behind a wall", stick.help.target == null and is_equal_approx(was, player.yaw))
	stick.aim = false
	# only ever a controller
	e.global_position = LevelData.cell_center(6, 3, 0)
	await frames(5)
	await _look_at(e, 1.0)
	var hands := LocalBrain.new()
	add_child(hands)
	hands.body = player
	player.brain = hands
	Keys.using_pad = false
	await frames(10)
	var mouse := hands._help.target
	Keys.using_pad = true
	await frames(10)
	check("the mouse gets none of it", mouse == null and hands._help.target == e)
	# the motors
	Rumble.last = {}
	Game.shake(0.5)
	var felt := not Rumble.last.is_empty()
	Rumble.last = {}
	Game.set_setting("rumble", 0.0)
	Game.shake(0.5)
	var none := Rumble.last.is_empty()
	Game.set_setting("rumble", 1.0)
	Keys.using_pad = false
	Game.shake(0.5)
	check("a controller shakes with the picture, if you want it to", felt and none and Rumble.last.is_empty())


# ================================================================== difficulty

func _hurt(e: Enemy) -> float:
	player.armor = 0.0
	player.hp = player.max_hp
	Combat.apply(player, {"amount": 20.0, "source": e, "kind": "bullet", "point": player.global_position, "dir": Vector3.RIGHT})
	return player.max_hp - player.hp


func _difficulty() -> void:
	await _stage({"waves": {"four": {"count": 4, "kinds": [TestKit.enemy()], "at": "S"}}})
	check("a game starts on Normal, as its tables say", Difficulty.title() == "Normal" and Difficulty.PARTS.all(func(p: String) -> bool: return Difficulty.of(p) == 1.0))
	var e := _foe(LevelData.cell_center(6, 3, 0))
	await frames(2)
	var hp := e.max_hp
	var hit := _hurt(e)
	var time := e.reaction_time()
	var many := director.spawn_wave("four")
	e.hp *= 0.5
	Game.set_setting("difficulty", "hard")
	e.fit_difficulty()
	check("harder: they hurt more (%.1f, %.1f)" % [hit, _hurt(e)], is_equal_approx(_hurt(e), hit * 1.4))
	check("whoever is there already changes too, and stays as hurt as they were", is_equal_approx(e.max_hp, hp * 1.15) and is_equal_approx(e.hp, hp * 1.15 * 0.5))
	check("they react sooner, and more of them come", is_equal_approx(e.reaction_time(), time * 0.75) and director.spawn_wave("four") == 5 and many == 4)
	Game.set_setting("difficulty", "easy")
	check("easier: less of everything", _hurt(e) < hit and e.reaction_time() > time and director.spawn_wave("four") == 3)
	var o := Objectives.create("exterminate")
	o.setup(director, {"type": "exterminate", "id": "n", "count": 4}, 9)
	director.objectives.append(o)
	check("but never too few to finish what counts them", director.spawn_wave("four") == 4)
	director.objectives.erase(o)
	director._queue.clear()
	var ammo := str(Registry.max_reserve.keys()[0]) if not Registry.max_reserve.is_empty() else "bullets"
	player.weapons.reserve[ammo] = 0
	player.give_pickup("ammo", ammo, 10.0)
	check("and more ammunition in every box", player.weapons.reserve[ammo] == 15)
	# the parts
	Game.set_setting("foe_damage", 0.2)
	check("moving one part makes it your own", Game.settings.difficulty == "own" and Difficulty.title() == "Your own" and Difficulty.of("foe_hp") == 0.8)
	Game.set_setting("foe_damage", 0.55)
	check("and back is that level again", Game.settings.difficulty == "easy")
	var path := Game.settings_path
	Game.settings_path = "user://settings_assist_test.cfg"
	Game.set_setting("difficulty", "brutal")
	Game.save_settings()
	_fresh()
	Game.load_settings()
	check("it's remembered", Game.settings.difficulty == "brutal" and Difficulty.of("foe_damage") == 2.0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.settings_path))
	Game.settings_path = path
	# a game's own
	var was := Registry.settings_table
	Registry.settings_table = was.merged({"DIFFICULTIES": {"calm": {"name": "Calm", "values": {"foe_damage": 0.3}}, "normal": {"name": "Usual", "values": {"foe_damage": 1.2}}},
		"DEFAULTS": {"difficulty": "calm"}}, true)
	SettingsTable.refresh()
	Game.set_setting("foe_aim", 1.5)
	Game.set_setting("difficulty", "calm")
	check("a game can have levels of its own", SettingsTable.row("difficulty").options.size() == 3 and SettingsTable.defaults().foe_damage == 0.3
		and Difficulty.of("foe_damage") == 0.3 and Difficulty.of("foe_aim") == 1.0)
	Registry.settings_table = was
	SettingsTable.refresh()
	# the screen
	_fresh()
	var s := SettingsView.new()
	add_child(s)
	s.open("difficulty")
	Game.set_setting("difficulty", "hard")
	var slider: HSlider = s.controls.foe_damage
	var moved := is_equal_approx(slider.value, 1.4) and (slider.get_meta("shown") as Label).text == "140 %"
	slider.value = 1.8
	check("the page shows what a level is made of", moved and (s.controls.difficulty as OptionButton).selected == SettingsTable.row("difficulty").options.size() - 1)
	s.queue_free()
	await frames(2)
	# a game that had a setting of that name before the engine did
	Registry.settings_table = was.merged({"PAGES": [["difficulty", "How hard"]],
		"SETTINGS": {"difficulty": {"page": "difficulty", "name": "Mine", "kind": "slider", "default": 2.0, "min": 0.0, "max": 5.0}}}, true)
	SettingsTable.refresh()
	Game.settings["difficulty"] = 2.0
	Game.set_setting("foe_hp", 1.5)
	Game.set_setting("difficulty", 3.0)
	check("a game's own setting called difficulty is left alone", Game.settings.difficulty == 3.0 and Difficulty.of("foe_hp") == 1.5
		and SettingsTable.pages().filter(func(p: Array) -> bool: return p[0] == "difficulty").size() == 1)
	Registry.settings_table = was
	SettingsTable.refresh()
	Game.settings["difficulty"] = "normal"
	_fresh()
	# after a defeat
	level.queue_free()
	director.queue_free()
	way.queue_free()
	level = null
	var d := LevelData.parse(ART)
	d.meta = {"name": "Three rooms", "mode": "mission", "objectives": [{"type": "reach", "id": "out"}]}
	Game.params = {"level_data": d, "runner": TestKit.hero()}
	var scene: MissionScene = (load("res://game/scenes/mission.tscn") as PackedScene).instantiate()
	add_child(scene)
	await frames(30)
	scene._on_failed("Test")
	await frames(5)
	var names := func() -> Array: return scene.hud._end.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.begins_with("Difficulty")).map(func(b: Button) -> String: return b.text)
	var before: Array = names.call()
	scene.hud._end.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.begins_with("Difficulty"))[0].pressed.emit()
	await frames(5)
	Game.set_setting("difficulty", "easy")
	for m: SettingsMenu in ModalPanel.scene_root().get_children().filter(func(n: Node) -> bool: return n is SettingsMenu):
		m.close()
	await frames(10)
	check("after a defeat you can make it easier (%s, %s)" % [before, names.call()], before == ["Difficulty: Normal"] and names.call() == ["Difficulty: Easy"])
	scene.queue_free()
	await frames(5)
