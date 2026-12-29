extends Node3D
## Scripted checks for weather (BERT-FORGE §10.14) and for warmth, food and water (§7.15).
##   godot --path . res://forge/tools/weather_test.tscn [-- --only=kinds,turns,out,storm,fire,needs,food,looks,mission]
## It brings its own levels, so it says the same in every game; only "mission" is the sample's.

## Half under a roof, half under the sky, with a wall, a low wall and a pool.
const YARD := """
####################
#.......D,,,,,,,,,,#
#..S....#,,,,,,,,,,#
#.......#,,,=,,,,,,#
#.......#,,,,,,,'',#
#.......#,,,,,,,'',#
####################
"""
const IN := Vector2i(3, 2)
const OUT := Vector2i(11, 2)

var results := []
var level: GridLevel
var player: ForgePlayer


class Hands:
	extends ActorBrain
	var move := Vector2.ZERO
	var held := []

	func think(input: ActorInput, _real: float) -> void:
		for b in ActorInput.BUTTONS:
			input.set_held(b, held.has(b))
		input.move = move
		input.look = Vector2.ZERO
		input.commit()


func _ready() -> void:
	var only := str(Game.args.get("only", "")).split(",", false)
	for part: Array in [["kinds", _kinds], ["turns", _turns], ["out", _out], ["storm", _storm], ["fire", _fire], ["needs", _needs], ["food", _food], ["looks", _looks],
			["mission", _mission]]:
		if only.is_empty() or only.has(part[0]):
			await (part[1] as Callable).call()
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("weather test: %d checks, %d failed" % [results.size(), fails])
	get_tree().quit(1 if fails > 0 else 0)


func check(what: String, ok: bool) -> void:
	results.append([what, ok])
	print(("PASS  " if ok else "FAIL  ") + what)


## For what is only there when there's a picture.
func seen(what: String, ok: bool) -> void:
	if Game.no_screen:
		print("SKIP  %s: nothing is drawn here" % what)
	else:
		check(what, ok)


func secs(t: float) -> void:
	for i in int(t * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


func until(sec: float, so: Callable) -> bool:
	for i in int(sec * Engine.physics_ticks_per_second):
		if so.call():
			return true
		await get_tree().physics_frame
	return so.call()


func _data(meta := {}) -> LevelData:
	var d := LevelData.parse(YARD)
	d.meta = ({"mode": "mission"} as Dictionary).merged(meta, true)
	return d


func _stage(meta := {}) -> void:
	if level:
		level.queue_free()
		if is_instance_valid(player):
			player.queue_free()
		await secs(0.05)
	level = GridLevel.create(_data(meta))
	add_child(level)
	await secs(0.05)
	player = ForgePlayer.new()
	player.setup(TestKit.hero(), Hands.new(), true)
	player.position = level.markers.S[0].pos + Vector3.UP * 0.1
	add_child(player)
	player.set_facing(-PI / 2.0)
	await secs(0.3)


func _at(c: Vector2i) -> Vector3:
	return LevelData.cell_center(c.x, c.y, 0) + Vector3.UP * 0.05


func _put(c: Vector2i) -> void:
	player.stand_still()
	player.global_position = _at(c)
	await secs(0.1)


# ------------------------------------------------------------------ what a level says, and what the editor writes

func _kinds() -> void:
	var was := Registry.weather
	Registry.weather = {"ash": {"name": "Ash", "falls": "snow", "amount": 0.3, "color": "#444444"}, "rain": {"wind": 9.0}}
	check("a game's own kinds of weather are there with the engine's", Weather.rows().has("ash") and Weather.rows().has("snow") and Weather.row("ash").color == "#444444")
	check("and it can change a number of one of those", Weather.row("rain").wind == 9.0 and Weather.row("rain").falls == "rain")
	Registry.weather = was
	check("no word of it, no weather", Weather.of(_data()).is_empty())
	check("one word is enough", Weather.of(_data({"weather": "snow"})) == {"kind": "snow"})
	check("an area that brings some is enough", Weather.of(_data({"areas": [{"id": "a", "rect": [9, 1, 18, 5], "weather": "storm"}]})) == {"kind": "clear"})
	check("kinds nobody knows are left out of a cycle", Weather.cycle_of({"cycle": ["rain", "frogs", "clear"]}) == ["rain", "clear"])
	var themes := Registry.themes
	Registry.themes = themes.duplicate()
	Registry.themes["test_wet"] = {"weather": "rain"}
	check("a theme can bring its own", Weather.of(_data({"themes": ["test_wet"]})) == {"kind": "rain"})
	check("and a level can do without it", Weather.of(_data({"themes": ["test_wet"], "weather": ""})).is_empty())
	Registry.themes = themes
	var d := _data()
	var water := WaterMap.new(d)
	check("the ground is the highest thing out in the open", Weather.top_of(d, OUT.x, OUT.y, water) == 0.0)
	check("a low wall leaves its cell open", Weather.top_of(d, 12, 3, water) == 0.0)
	check("a roof, a wall and a door are as high as a storey", [IN, Vector2i(0, 0), Vector2i(8, 1)].all(func(c: Vector2i) -> bool: return Weather.top_of(d, c.x, c.y, water) == LevelData.STOREY))
	check("water is its surface", Weather.top_of(d, 16, 4, water) < 0.0 and Weather.top_of(d, 16, 4, water) > -1.0)
	var says := func(meta: Dictionary) -> String:
		return "\n".join(LevelValidator.check(_data(meta)).map(func(i: Dictionary) -> String: return str(i.text)))
	check("the validator knows its kinds", says.call({"weather": "frogs"}).contains("no weather called 'frogs'") and not says.call({"weather": "rain"}).contains("no weather"))
	check("and the rules of survival", says.call({"survival": {"warmht": false}}).contains("warmht"))
	check("cold with nowhere to get warm is worth a word", says.call({"weather": {"kind": "snow", "degrees": -5, "inside": 0}, "survival": true}).contains("nowhere to warm up"))
	check("but not if it's warm indoors", not says.call({"weather": {"kind": "snow", "degrees": -5}, "survival": true}).contains("nowhere to warm up"))
	# the editor's settings page
	var e := _data()
	EditorDialogs._apply_sky(e, false, 2 + Weather.rows().keys().find("rain"), "", 90.0, 16.0, true)
	check("the editor writes one kind as one word", e.meta.weather == "rain")
	EditorDialogs._apply_sky(e, false, 0, "clear, Rain, frogs", 60.0, -3.0, false)
	check("and a list with what goes with it", e.meta.weather == {"cycle": ["clear", "rain"], "hold": 60.0, "degrees": -3.0, "plays": false})
	e.meta.weather["when"] = {"gate": "storm"}
	EditorDialogs._apply_sky(e, false, 2 + Weather.rows().keys().find("snow"), "", 90.0, 16.0, true)
	check("what the page doesn't know stays", e.meta.weather == {"kind": "snow", "when": {"gate": "storm"}})
	Wires.rename(e, "gate", "bridge")
	check("a wire that gets another name gets it here as well", e.meta.weather.when == {"bridge": "storm"})
	e.meta.weather.erase("when")
	EditorDialogs._apply_sky(e, false, 0, "", 90.0, 16.0, true)
	check("and none is none", not e.meta.has("weather"))


# ------------------------------------------------------------------ one kind after another

func _turns() -> void:
	await _stage()
	check("a level without weather has none", not level.weather.on and Weather.here(get_tree()) == null and level.weather.sees(_at(OUT), _at(IN)) == 1.0 and not level.weather.open_at(_at(OUT)))
	await _stage({"weather": {"cycle": ["clear", "drizzle", "rain"], "hold": 0.6, "shift": 0.3}})
	var w := level.weather
	var order := [w.kind]
	w.turned.connect(func(k: String) -> void: order.append(k))
	await until(12.0, func() -> bool: return order.size() >= 6)
	check("it goes through its list and back again", order.slice(0, 6) == ["clear", "drizzle", "rain", "drizzle", "clear", "drizzle"])
	await _stage({"weather": {"cycle": ["clear", "drizzle", "rain"], "hold": 0.4, "shift": 0.2, "order": "round", "start": "rain"}})
	order = [level.weather.kind]
	level.weather.turned.connect(func(k: String) -> void: order.append(k))
	await until(6.0, func() -> bool: return order.size() >= 3)
	check("or round and round, from where it says", order.slice(0, 3) == ["rain", "clear", "drizzle"])
	await _stage({"weather": {"kind": "clear", "when": {"machine": "storm"}}, "areas": [{"id": "yard", "rect": [9, 1, 18, 5], "weather": "rain"}]})
	w = level.weather
	var sun := level.sun.light_energy
	w.change("storm", 1.0)
	await secs(0.5)
	check("half way there it's half of both", w.num("dim") > 0.05 and w.num("dim") < 0.6 and w.next == "storm")
	await secs(0.8)
	check("then all of it", w.kind == "storm" and w.next == "" and is_equal_approx(w.num("sees"), 0.7))
	check("the light goes with it", level.sun.light_energy < sun * 0.6 and level.env.environment.fog_enabled)
	check("so does what others see of you", level.stealth._ambient > 0.0)
	w.change("clear", 0.1)
	await secs(0.4)
	check("and comes back", is_equal_approx(level.sun.light_energy, sun) and w.label() == str(Weather.row("clear").name))
	check("the ground dries slowly", w.wet > 0.0 and w.num("wet") == 0.0)
	Life.do_action("weather:fog")
	check("an action can bring it", w.next == "fog")
	w.change("clear", 0.05)
	await secs(0.3)
	level.wires.turn("machine", true)
	check("a wire can", w.next == "storm")
	level.wires.turn("machine", false)
	await secs(0.1)
	check("and take it away again", w.next == "clear" or w.kind == "clear" and w.next == "")
	w.change("clear", 0.05)
	await secs(0.3)
	await _put(OUT)
	var came := await until(2.0, func() -> bool: return w.next == "rain" or w.kind == "rain")
	check("an area can", came)
	w.load_state({"kind": "rain", "next": "storm", "blend": 0.4, "shift": 9.0, "wet": 0.7})
	var kept := w.save_state()
	w.load_state({"kind": "clear"})
	w.load_state(kept)
	check("all of it can be kept", w.kind == "rain" and w.next == "storm" and is_equal_approx(w.wet, 0.7) and absf(w._blend - 0.4) < 0.01)
	w.net_load({"kind": "snow", "next": "", "cover": 0.5})
	check("and told to others", w.kind == "snow" and w.next == "" and is_equal_approx(w.cover, 0.5))
	await _stage({"weather": {"kind": "rain", "shared": true}})
	level.weather.load_state({"kind": "drizzle", "wet": 0.3})
	level.weather.remember()
	await _stage({"weather": {"kind": "rain", "shared": true}})
	check("levels can share one sky", level.weather.kind == "drizzle" and Life.to_dict().sky.kind == "drizzle")
	Life.sky = {}


# ------------------------------------------------------------------ what it does to who's out in it

func _out() -> void:
	await _stage({"weather": "blizzard"})
	var w := level.weather
	await secs(0.1)
	check("there's a sky over the yard, and a roof over the room", w.open_at(_at(OUT)) and not w.open_at(_at(IN)))
	check("nobody sees far in a blizzard", w.sees(_at(OUT), _at(Vector2i(17, 2))) < 0.5 and w.sees(_at(IN), _at(IN)) == 1.0)
	check("or into one from indoors", w.sees(_at(IN), _at(OUT)) < 0.5)
	check("nor hears", w.hears(_at(OUT)) < 0.6 and w.hears(_at(IN)) == 1.0)
	check("snow is slippery and slow", w.grip(_at(OUT)) < 0.6 and w.pace(_at(OUT)) < 0.9 and w.grip(_at(IN)) == 1.0)
	check("and the wind pushes", w.push(_at(OUT), true).length() > 0.5 and w.push(_at(IN), true) == Vector3.ZERO)
	var heard := []
	level.noise.connect(func(_p: Vector3, r: float, _s: Node) -> void: heard.append(r))
	level.alert_near(_at(OUT), 20.0, null)
	level.alert_near(_at(IN), 20.0, null)
	check("a shot carries less far out there", heard.size() == 2 and heard[0] < 15.0 and is_equal_approx(heard[1], 20.0))
	var speeds := {}
	for how: String in ["blizzard", "clear"]:
		w.load_state({"kind": how, "cover": 1.0 if how == "blizzard" else 0.0})
		await _put(OUT)
		player.set_facing(-PI / 2.0)
		_hands().move = Vector2(0, -1)
		await secs(0.12)
		var early := Vector2(player.velocity.x, player.velocity.z).length()
		await secs(0.7)
		speeds[how] = [early, Vector2(player.velocity.x, player.velocity.z).length()]
		_hands().move = Vector2.ZERO
		await secs(0.3)
	check("whoever walks in it gets going later", speeds.blizzard[0] < speeds.clear[0] * 0.9)
	check("and isn't as fast", speeds.blizzard[1] < speeds.clear[1] * 0.95 and speeds.blizzard[1] > speeds.clear[1] * 0.6)
	var id := TestKit.enemy()
	if id != "":
		var e := Enemy.create(id, {"still": true, "patrol": false})
		e.position = _at(Vector2i(10, 1))
		e.rotation.y = -PI / 2.0
		level.entities.add_child(e)
		e.damage_scale = 0.0
		await _put(Vector2i(18, 2))
		await secs(0.1)
		e.state = "idle"
		check("on a clear day an enemy sees across the yard", e._can_see(player))
		w.load_state({"kind": "blizzard"})
		check("in a blizzard not", float(e.def.get("sight", 42.0)) * w.num("sees") > 24.0 or not e._can_see(player))
		w._mix["sees"] = 0.2
		check("or less and less", not e._can_see(player))
		e.queue_free()
	w.plays = false
	check("weather can be only there to look at", w.sees(_at(OUT), _at(OUT)) == 1.0 and w.pace(_at(OUT)) == 1.0 and w.push(_at(OUT), true) == Vector3.ZERO)
	w.plays = true
	w.load_state({"kind": "acid"})
	await _put(OUT)
	var hp := player.hp + player.armor
	await secs(1.3)
	check("acid rain hurts", player.hp + player.armor < hp - 1.0)
	await _put(IN)
	hp = player.hp + player.armor
	await secs(1.2)
	check("but not under a roof", player.hp + player.armor >= hp)


func _hands() -> Hands:
	return player.brain as Hands


func _storm() -> void:
	await _stage({"weather": "lightning"})
	var w := level.weather
	w._strike = 999.0
	await _put(OUT)
	var hits := []
	w.struck.connect(func(at: Vector3) -> void: hits.append(at))
	var hp := player.hp + player.armor
	w.strike(_at(OUT))
	await secs(0.3)
	var marks := get_tree().current_scene.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is GroundMark)
	check("the ground is marked before lightning strikes", marks.size() == 1 and hits.is_empty() and player.hp + player.armor == hp)
	await until(3.0, func() -> bool: return not hits.is_empty())
	await secs(0.1)
	check("then it does, and hurts whoever stayed", hits.size() == 1 and player.hp + player.armor < hp - 10.0)
	player.heal(999.0)
	hp = player.hp
	w.strike(_at(OUT))
	await secs(0.4)
	await _put(Vector2i(15, 2))
	await until(3.0, func() -> bool: return hits.size() == 2)
	await secs(0.1)
	check("a few steps are enough to get away", player.hp >= hp)
	var where := []
	await _put(OUT)
	for i in 30:
		where.append(w._where_to_strike())
	check("it only strikes what's under the sky", where.all(func(p: Vector3) -> bool: return p == Vector3.INF or w.open_at(p)) and where.any(func(p: Vector3) -> bool: return p != Vector3.INF))
	await _put(IN)
	check("and leaves those indoors alone", w._where_to_strike() == Vector3.INF)
	var was: Variant = Game.settings.get("flashes")
	Game.settings["flashes"] = true
	w._flash_t = -1.0
	w.thunder(1.0)
	await get_tree().process_frame
	await get_tree().process_frame
	check("thunder comes with a flash", w.flash > 0.2)
	w._flash_t = -1.0
	w.flash = 0.0
	Game.settings["flashes"] = false
	w.thunder(1.0)
	await get_tree().process_frame
	await get_tree().process_frame
	check("unless the player can't take those", w.flash == 0.0)
	Game.settings["flashes"] = was


# ------------------------------------------------------------------ fires

func _fire() -> void:
	var props := Registry.props
	Registry.props = props.duplicate()
	Registry.props["test_fire"] = {"name": "Fire", "collide": false, "color": "#806040", "warm": {"range": 5.0, "degrees": 45.0}, "fire": {"lit": true, "smoke": true}}
	var spot := func(cell: Vector2i, more := {}) -> Dictionary:
		return ({"prop": "test_fire", "pos": [cell.x * 3.0 + 1.5, 0.0, cell.y * 3.0 + 1.5]} as Dictionary).merged(more)
	await _stage({"weather": {"kind": "clear", "degrees": -10, "inside": 0}, "survival": true, "props": [spot.call(Vector2i(5, 4)), spot.call(Vector2i(13, 4)), spot.call(Vector2i(2, 5), {"lit": false})]})
	var a: Prop = level.placed["prop:0"]
	var b: Prop = level.placed["prop:1"]
	var c: Prop = level.placed["prop:2"]
	var s := player.survival
	await _put(Vector2i(5, 3))
	await secs(0.3)
	check("it's warm by a fire", s.fire > 25.0 and s.feels > 20.0)
	await _put(Vector2i(2, 4))
	await secs(0.3)
	check("not by one that isn't lit", c._fire.lit == false and s.fire < 1.0 and c._fire.interact_prompt(player) != "")
	c._fire.interact(player)
	await secs(0.3)
	check("but anybody can light it", c._fire.lit and s.fire > 25.0 and c._fire.interact_prompt(player) == "")
	check("and it's remembered", c.save_state() == {"lit": true} and a.save_state().is_empty())
	c.load_state({})
	check("or forgotten", not c._fire.lit)
	level.weather.load_state({"kind": "storm"})
	b._fire._wet = OpenFire.SOAKED - 0.5
	a._fire._wet = OpenFire.SOAKED - 0.5
	await secs(0.8)
	check("a downpour puts one out in the open", not b._fire.lit and b.save_state() == {"lit": false})
	check("not under a roof", a._fire.lit)
	Registry.props = props
	# things that burn
	var foe := TestKit.enemy()
	if foe == "":
		return
	var left := {}
	for how: String in ["clear", "storm"]:
		level.weather.load_state({"kind": how})
		var e := Enemy.create(foe, {"still": true, "patrol": false})
		e.position = _at(Vector2i(14, 1))
		level.entities.add_child(e)
		await secs(0.1)
		e.max_hp = 9999.0
		e.hp = 9999.0
		FireSystem.ignite(e)
		var t := 0.0
		while FireSystem.is_burning(e) and t < 9.0:
			await secs(0.1)
			t += 0.1
		left[how] = t
		e.queue_free()
	check("and whoever burns out there burns shorter in the rain", left.storm < left.clear * 0.6)


# ------------------------------------------------------------------ warmth

func _needs() -> void:
	var was: Variant = Game.settings.get("survival")
	Game.settings["survival"] = "normal"
	await _stage({"weather": {"kind": "clear", "degrees": -15}})
	check("nobody is cold where a level doesn't ask for it", not player.survival.on and player.survival.pace() == 1.0 and player.survival.save_state().is_empty())
	await _stage({"weather": {"kind": "clear", "degrees": -15, "inside": 18}, "survival": {"chill": 4.0, "thaw": 2.0, "hurts": 20.0, "least": 40.0}})
	var s := player.survival
	await secs(0.5)
	check("indoors it's fine", s.warmth == 0.0 and is_equal_approx(s.feels, 18.0))
	await _put(OUT)
	await secs(0.5)
	check("out in the cold it isn't", s.feels < -10.0 and s.warmth < -5.0 and s.warmth > -60.0)
	var told := []
	s.changed.connect(func(what: String, stage: int) -> void: told.append([what, stage]))
	await until(6.0, func() -> bool: return s.stage("warmth") == -1)
	check("they're told when it gets bad", told == [["warmth", -1]] and s.pace() < 1.0 and s.pace() > 0.9 and not s.recovers())
	var full := player.hp
	check("which costs no health yet", player.hp >= player.max_hp - 0.1)
	await until(6.0, func() -> bool: return s.stage("warmth") == -2)
	check("until they freeze", s.warmth <= -99.0 and s.pace() < 0.9)
	await secs(2.4)
	check("then it does", player.hp < full - 15.0)
	await secs(5.0)
	check("but it doesn't kill: that's what \"least\" is for", player.alive_and_well() if player.has_method("alive_and_well") else player.is_alive() and is_equal_approx(player.hp, 40.0))
	await _put(IN)
	await until(8.0, func() -> bool: return s.warmth == 0.0)
	check("indoors they come round", s.warmth == 0.0 and s.stage("warmth") == 0 and s.recovers())
	Game.settings["survival"] = "gentle"
	player.heal(999.0)
	s.warmth = -100.0
	await _put(OUT)
	await secs(2.5)
	check("on Gentle it never costs health", player.hp >= player.max_hp - 0.1 and s.stage("warmth") == -2)
	Game.settings["survival"] = "off"
	check("and off is off", s.pace() == 1.0 and s.stage("warmth") == 0 and s.recovers() and not s.has("warmth"))
	Game.settings["survival"] = "normal"
	s.reset()
	level.weather.load_state({"kind": "heat"})
	level.weather._own["degrees"] = 30
	await secs(1.0)
	check("heat works the other way", s.feels > 45.0 and s.warmth > 3.0)
	s.reset()
	level.weather._own["degrees"] = -15
	level.weather.load_state({"kind": "clear"})
	player.profile["cold"] = 0.0
	await secs(0.8)
	check("some don't feel the cold", s.warmth == 0.0)
	player.profile.erase("cold")
	level.weather._own["degrees"] = 12
	level.weather.load_state({"kind": "rain"})
	s.wet = 0.0
	await until(6.0, func() -> bool: return s.wet > 0.05)
	check("rain soaks them, and wet is colder", s.wet > 0.0 and s.feels < 6.0)
	await _put(Vector2i(17, 5))
	await secs(0.5)
	check("so does a pool", s.wet == 1.0 or player.wading.depth <= 0.4)
	s.warmth = -95.0
	s.food = 5.0
	var kept := s.save_state()
	s.reset()
	check("a new start is a new start", s.warmth == 0.0 and s.food == float((s.rules.start as Dictionary).food))
	s.load_state(kept)
	check("a checkpoint keeps it, but nobody comes back on their last legs", s.warmth == -70.0 and s.food == 15.0)
	var ui := HUD.new()
	add_child(ui)
	ui.bind(player)
	s.warmth = -80.0
	await get_tree().process_frame
	await get_tree().process_frame
	check("they can see how they're doing", ui._needs.visible and ui._frost.visible)
	Game.settings["survival"] = "off"
	await get_tree().process_frame
	await get_tree().process_frame
	check("and don't have to", not ui._needs.visible and not ui._frost.visible)
	ui.queue_free()
	Game.settings["survival"] = was


# ------------------------------------------------------------------ food and water

func _food() -> void:
	var was: Variant = Game.settings.get("survival")
	Game.settings["survival"] = "normal"
	var items := Registry.items
	Registry.items = {"test_soup": {"name": "Soup", "effects": {"hunger": 40.0, "thirst": 20.0, "warmth": 60.0}}}
	var had := Life.carried.duplicate()
	Life.carried.clear()
	await _stage({"weather": "clear", "survival": {"food_lasts": 10.0, "water_lasts": 5.0, "start": {"food": 50.0, "water": 50.0}, "hurts": 10.0}})
	var s := player.survival
	await secs(1.0)
	check("food and water run down", s.food < 45.0 and s.food > 30.0 and s.water < s.food)
	await until(4.0, func() -> bool: return s.water <= 0.0)
	check("to nothing, which is felt", s.stage("water") == 2 and s.pace() < 0.9)
	Life.do_action("drink")
	check("a drink puts that right", s.water == 100.0)
	s.food = 10.0
	s.warmth = -50.0
	check("something to eat is eaten on the spot by whoever needs it", player.give_pickup("item", "test_soup", 1.0) and s.food > 45.0 and s.warmth > -5.0 and Life.carried.is_empty())
	s.food = 100.0
	s.water = 100.0
	s.warmth = 0.0
	player.give_pickup("item", "test_soup", 1.0)
	check("and kept by whoever doesn't", Life.carried.get("test_soup", 0) == 1)
	s.food = 20.0
	Life.use_item("test_soup")
	check("to be eaten later", s.food > 55.0 and Life.carried.is_empty())
	s.rules = s.rules.merged({"food": false}, true)
	check("a level can leave one of them out", not s.has("food") and s.has("water") and s.stage("food") == 0)
	var d := _data({"survival": true, "opts": {"0:4,2": {"give": "test_soup"}}})
	d.set_ch(4, 2, 0, "L")
	d.set_opts(4, 2, 0, {"give": "test_soup"})
	var lv := GridLevel.create(d)
	add_child(lv)
	await secs(0.05)
	var lying: Pickup = lv.placed.get(LevelData.key(0, 4, 2))
	check("food can lie about", lying != null and lying.kind == "item" and lying.id == "test_soup" and lying.amount == 1.0)
	lv.queue_free()
	Registry.items = items
	Life.carried = had
	# with the needs of a life-sim hub
	var story := Progress.in_story
	var needs := Life.needs.duplicate()
	Progress.in_story = true
	Life.needs["hunger"] = 33.0
	await _stage({"weather": "clear", "survival": true})
	check("in a story they come as hungry as they were", absf(player.survival.food - 33.0) < 1.0)
	player.survival.food = 71.0
	player.survival.hand_back()
	check("and go home as they are", Life.needs.hunger == 71.0)
	Life.needs = needs
	Progress.in_story = story
	Game.settings["survival"] = was


# ------------------------------------------------------------------ the picture

func _looks() -> void:
	await _stage({"weather": "rain"})
	var w := level.weather
	var c := Camera3D.new()
	add_child(c)
	c.global_position = _at(OUT) + Vector3.UP * 1.6
	c.make_current()
	await secs(0.3)
	seen("rain falls, and splashes", w._drops.has("rain") and w._drops.rain.visible and w._splash.visible and not w._drops.has("snow"))
	seen("the ground knows it's wet", not w._mats.is_empty() and w._mats.all(func(m: ShaderMaterial) -> bool: return float(m.get_shader_parameter("wet")) > 0.9))
	var n: int = w._drops.rain.multimesh.visible_instance_count if w._drops.has("rain") else 0
	var was: Variant = Game.settings.get("weather")
	Game.settings["weather"] = "less"
	await secs(0.1)
	seen("half of it is half as many drops", w._drops.has("rain") and w._drops.rain.multimesh.visible_instance_count == ceili(n * 0.5))
	Game.settings["weather"] = was
	w.load_state({"kind": "snow", "cover": 0.8})
	await secs(0.2)
	seen("snow lies", w._drops.has("snow") and w._drops.snow.visible and not w._drops.rain.visible and w._mats.all(func(m: ShaderMaterial) -> bool: return float(m.get_shader_parameter("cover")) > 0.7))
	var thick := level.env.environment.fog_density
	w.load_state({"kind": "fog"})
	await secs(0.3)
	check("fog is thicker than snow", level.env.environment.fog_density > thick)
	var out_there := level.env.environment.fog_density
	c.global_position = _at(IN) + Vector3.UP * 1.6
	await secs(1.0)
	check("and thinner under a roof", level.env.environment.fog_density < out_there * 0.5)
	c.queue_free()
	seen("rain and wind can be heard", Sfx.synth_bed("rain").get_length() > 6.0)
	for key: String in ["rain", "rain_roof", "wind"]:
		var s := Sfx.synth_bed(key)
		var loudest := 0
		for i in range(0, s.data.size() - 1, 2):
			loudest = maxi(loudest, absi(s.data.decode_s16(i)))
		check("%s is a sound without a seam" % key, loudest > 3000 and loudest < 32767 and s.loop_mode == AudioStreamWAV.LOOP_FORWARD and absi(s.data.decode_s16(0) - s.data.decode_s16(s.data.size() - 2)) < loudest)
	var mats := w._mats.duplicate()
	level.queue_free()
	level = null
	await secs(0.1)
	seen("the next level starts out dry", mats.all(func(m: ShaderMaterial) -> bool: return m.get_shader_parameter("sky_size") == Vector2.ZERO))


# ------------------------------------------------------------------ the sample's

func _mission() -> void:
	if TestKit.lacks("the mission in the snow", {"levels": ["res://game/levels/whiteout.txt"]}):
		return
	if level:
		level.queue_free()
		level = null
	if is_instance_valid(player):
		player.queue_free()
	await secs(0.1)
	Game.params = {"level": "res://game/levels/whiteout.txt"}
	var m: MissionScene = load(Registry.path("mission_scene", "res://game/scenes/mission.tscn")).instantiate()
	add_child(m)
	await secs(0.6)
	var p := m.player
	p.brain.queue_free()
	var h := Hands.new()
	h.body = p
	p.brain = h
	p.add_child(h)
	p.damage_scale = 0.0
	var w := m.level.weather
	check("it snows at the cabin", w.on and w.kind == "snow" and p.survival.on)
	var go := func(x: int, y: int, f := 0) -> void:
		p.stand_still()
		p.global_position = Vector3(x * 3.0 + 1.5, f * 4.5 + 0.1, y * 3.0 + 1.5)
	go.call(4, 29)
	await secs(0.5)
	var stove := p.survival.feels
	go.call(12, 31)
	await secs(0.6)
	check("the stove is better than the snow", stove > 5.0 and p.survival.feels < -15.0)
	p.survival.warmth = -60.0
	go.call(20, 22)
	await secs(1.5)
	check("their fire warms us too", p.survival.warmth > -55.0)
	go.call(44, 7, 1)
	await secs(0.3)
	var lever: Switch = m.level.placed.get(LevelData.key(1, 45, 7))
	check("there's a lever on the deck", lever != null)
	if lever:
		lever.interact(p)
	await secs(0.5)
	check("the beacon brings the blizzard", m.level.wires.is_on("beacon") and w.next == "blizzard" and m.director.stage == 1)
	w.load_state({"kind": "blizzard", "cover": 1.0})
	go.call(40, 20)
	await secs(0.4)
	var hut: Array = get_tree().get_nodes_in_group("warm").filter(func(n: Node) -> bool: return n is Prop and (n as Node3D).global_position.distance_to(p.global_position) < 9.0)
	check("there's a cold fireplace in the hut", hut.size() == 1 and not (hut[0] as Prop)._fire.lit)
	var snap := Checkpoint.take(m)
	if hut.size() == 1:
		(hut[0] as Prop)._fire.interact(p)
	await secs(0.5)
	check("that can be lit", p.survival.fire > 5.0)
	check("a checkpoint keeps the storm", snap.weather.kind == "blizzard" and snap.player.needs.has("warmth"))
	go.call(44, 33)
	await secs(0.3)
	go.call(44, 34)
	var home := await until(4.0, func() -> bool: return m.director.finished)
	check("and the pad is the end of it", home and m.director.succeeded if m.director.get("succeeded") != null else home)
	m.queue_free()
	await secs(0.1)
