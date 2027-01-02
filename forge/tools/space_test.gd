extends Node3D
## Scripted checks for everything out in space (BERT-FORGE §4.16, §4.17, §10.19): flying an Exoframe, its arms and its guns, floating
## in a suit, who notices whom, the ways into something big, and the sample's mission.
##   godot --path . res://forge/tools/space_test.tscn [-- --only=fly,arms,people,guns,suit,senses,doors,keep,hull,ship,halls,machines,keeper,sample,way,inside,end]

const START := Vector3(30, 20, 60)
## Our own, so that this runs in a game that has none.
const FRAME := {"try_frame": {"name": "Try frame", "flies": true, "hp": 400.0, "shield": 100.0, "mend": 40.0, "color": "#e0e0e0", "top": 24.0, "fast": 40.0, "eager": 1.8, "turn": 3.2, "weight": 1.2, "radius": 1.4,
	"hull": [[[0, 0, 0], [2.0, 1.9, 2.9]]], "seats": [{"at": [0, -0.48, -0.15], "eye": [0, 0.36, 0.35], "pose": "sit", "drives": true}], "camera": [7.0, 2.2],
	"loud": {"idle": 0.35, "thrust": 1.0, "boost": 1.7, "cold": 0.12}, "jets": [[0, 0, -1.7, 0.3]],
	"arms": {"at": [1.15, -0.25, 0.0], "long": [0.95, 1.05], "reach": 24.0, "punch": 75.0, "squeeze": 110.0, "throw": 36.0, "hold": 1.9},
	"laser": {"at": [0.5, -0.8, 1.5], "speed": 260.0, "every": 0.095, "cost": 3.1, "refill": 30.0, "damage": 13.0, "size": 0.11, "life": 1.3, "color": "#7df0ff", "kind": "energy"},
	"rockets": {"at": [1.0, 0.8, 0.5], "count": 8, "locks": 4, "lock_time": 0.3, "sight": 240.0, "cone": 12.0, "every": 0.5, "speed": 46.0, "homing": 3.4, "life": 7.0, "size": 0.16, "damage": 40.0, "blast": 95.0, "radius": 5.0, "color": "#ffb060"},
	"boom": {"radius": 7.0, "damage": 90.0, "riders": 18.0, "spares": true}}}
const PROPS := {
	"try_crate": {"name": "Try crate", "box": [1.8, 1.8, 1.8], "hp": 300.0, "metal": true, "color": "#3f6a8a", "drift": {"mass": 340.0}},
	"try_cell": {"name": "Try cell", "box": [1.2, 1.2, 1.2], "metal": true, "color": "#7dff6a", "drift": {"mass": 200.0, "plug": "try"}},
	"try_drum": {"name": "Try drum", "box": [1.0, 1.4, 1.0], "hp": 20.0, "color": "#a83a2a", "drift": {"mass": 160.0, "boom": {"radius": 9.0, "damage": 190.0}}},
	"try_med": {"name": "Try bandages", "box": [0.9, 0.9, 0.9], "color": "#f0f0f0", "drift": {"mass": 90.0, "give": {"heal": 60}}},
	"try_gift": {"name": "Try gift", "box": [0.9, 0.9, 0.9], "color": "#5fe6ff", "drift": {"mass": 90.0, "give": {"rockets": 4}}},
	"try_plate": {"name": "Try plate", "box": [6.0, 6.0, 0.4], "metal": true, "color": "#7f8794", "drift": {"mass": 700.0}}}
const FOES := {
	"try_gun": {"name": "Try gun", "rank": "miniboss", "height": 2.4, "radius": 1.25, "hp": 230.0, "armored": true, "turret": true, "plating": 0.5, "damage": 20.0, "accuracy": 0.9, "sight": 190.0, "drop_chance": 0.0,
		"space": {"acts": "gun", "turn": 3.0, "burst": 3, "gap": 0.15, "rest": 1.0, "aims": 0.4, "muzzle": [0.3, 0.0, 2.0], "tells": 60.0, "torn": "try_crate", "tear": 0.8, "shot": {"speed": 95.0, "size": 0.2, "life": 2.6}}},
	"try_drone": {"name": "Try drone", "height": 1.8, "radius": 0.95, "hp": 75.0, "damage": 9.0, "accuracy": 0.8, "sight": 130.0, "drop_chance": 0.0,
		"space": {"acts": "drone", "speed": 16.0, "near": 12.0, "far": 24.0, "turn": 4.0, "burst": 3, "gap": 0.13, "rest": 1.0, "aims": 0.3, "muzzle": [0.5, 0.0, 0.9], "tells": 80.0, "shot": {"speed": 75.0, "size": 0.12, "life": 2.0}}},
	"try_mine": {"name": "Try mine", "height": 1.6, "radius": 0.85, "hp": 22.0, "damage": 0.0, "sight": 40.0, "drop_chance": 0.0,
		"space": {"acts": "mine", "speed": 17.0, "range": 28.0, "chase": 6.0, "sets_off": 3.6, "blast": 120.0, "radius": 7.5}},
	"try_saw": {"name": "Try saw", "height": 1.4, "radius": 0.85, "hp": 48.0, "damage": 0.0, "sight": 110.0, "drop_chance": 0.0,
		"space": {"acts": "cutter", "speed": 21.0, "starts": 17.0, "dash": 42.0, "aims": 0.4, "bite": 8.0, "bites": 4, "rest": 0.6, "tells": 90.0}},
	"try_guard": {"name": "Try guard", "height": 3.0, "radius": 1.5, "hp": 300.0, "damage": 10.0, "sight": 150.0, "drop_chance": 0.0,
		"space": {"acts": "drone", "speed": 9.0, "near": 22.0, "far": 40.0, "turn": 1.5, "plate": {"model": "try_plate", "size": 1.0, "at": [0, 0, 1.6], "hp": 200.0, "cone": 0.35, "torn": "try_crate"}, "shot": {"speed": 30.0, "size": 0.2, "life": 5.0}}},
	"try_keeper": {"name": "Try keeper", "group": "Bosses", "boss": true, "height": 8.0, "radius": 4.0, "hp": 900.0, "damage": 12.0, "sight": 260.0, "drop_chance": 0.0, "phases": [{"at": 0.5, "pause": 0.5, "shove": 0.0}],
		"space": {"acts": "keeper", "speed": 7.0, "near": 24.0, "far": 42.0, "within": [12, 12, 12], "turn": 3.0, "rest": 0.8, "shelled": 0.06, "tells": 200.0,
			"volley": {"count": 4, "gap": 0.1, "shot": {"speed": 24.0, "size": 0.26, "life": 7.0, "homing": 1.5, "radius": 4.0, "blast": 20.0, "shootable": true, "kind": "blast"}},
			"beam": {"warns": 0.6, "lasts": 1.5, "damage": 60.0, "turn": 3.0, "wide": 1.0}, "pulse": {"radius": 18.0, "warns": 0.6, "damage": 30.0, "throws": 34.0, "rest": 2.0}, "calls": ["try_drone", "try_drone"], "bare": {"rest": 0.5}}}}
const HULL := {"try_hull": {"name": "Try hull", "parts": [
	{"room": [[0, 0, 0], [30, 20, 40]], "walls": 1.0, "holes": [{"side": "+z", "at": [0, 0], "size": [8, 8]}]},
	{"box": [[0, 14, 0], [10, 8, 10]]}, {"tube": [[0, 0, -30], 5.0, 20], "along": "z", "hollow": 4.0, "end": 8.0}, {"ring": [[0, 0, 10], [32, 22, 1]], "along": "z"},
	{"bits": 12, "on": [[0, 0, 0], [30, 20, 40]], "seed": 2}, {"glow": [[0, 5, 20.2], [4, 0.4, 0.3]]}, {"light": [0, 0, 0]}]},
	"try_ship": {"name": "Try ship", "parts": [
		{"room": [[0, 0, 0], [120, 60, 60]], "walls": 2.0, "holes": [{"side": "-z", "at": [30, 0], "size": [30, 20]}, {"side": "+z", "at": [0, 0], "size": [60, 40], "ragged": true}]},
		{"text": "TRY-7", "at": [-30, 0, -30], "side": "-z", "high": 14}, {"windows": [[-30, 20, 0], [50, 8, 60]], "sides": ["-z"], "rows": 2, "every": 4, "seed": 4},
		{"decks": [[0, 0, 15], [100, 50, 28]], "side": "+z", "clear": [[0, 0, 15], [20, 20, 40]], "seed": 5},
		{"taper": [[90, 0, 0], [60, 60, 60]], "end": [10, 10]}, {"stack": [[-110, 0, 0], [4, 5, 5]], "looks": ["floor"], "missing": 0.2, "seed": 6},
		{"bits": 900, "on": [[0, 0, 0], [120, 60, 60]], "sides": ["-z", "+z", "+y"], "seed": 7}]},
	"try_den": {"name": "Try den", "parts": [{"box": [[0, 0, 0], [120, 50, 120]]}], "kinds": {"way": {"bevel": 2.0, "lamps": [{"every": 20, "energy": 8.0, "on": "!lights"}, {"every": 20, "energy": 20.0, "on": "lights"}]}},
		"halls": [{"hall": [[0, 0, 40], [30, 20, 50]], "id": "front", "name": "Front room", "like": "way"}, {"hall": [[0, 0, 0], [10, 10, 40]], "id": "neck", "like": "way"},
			{"hall": [[0, 0, -35], [40, 30, 36]], "id": "back", "name": "Back room"}, {"hall": [[35, 0, -35], [40, 10, 10]], "id": "side", "name": "Side room"}, {"hall": [[-40, 0, 40], [20, 20, 20]], "id": "alone", "name": "Walled in"}],
		"inside": [{"box": [[10, 0, 50], [3, 20, 3]]}]},
	"try_wrong": {"name": "Try wrong", "parts": [{"bax": [[0, 0, 0], [1, 1, 1]]}, {"text": "NO?", "at": [0, 0, 0]}, {"model": "nothing_like_it", "at": [0, 0, 0]}]}}


## Hears what the engine complains about, which nobody sees while it plays.
class Ears:
	extends Logger
	var heard: PackedStringArray = []
	var _one_at_a_time := Mutex.new()

	func _log_error(_f: String, file: String, line: int, code: String, why: String, _editor: bool, kind: int, _traces: Array[ScriptBacktrace]) -> void:
		if kind == ERROR_TYPE_WARNING:
			return
		_one_at_a_time.lock()
		heard.append("%s (%s:%d)" % [why if why != "" else code, file, line])
		_one_at_a_time.unlock()


class Pilot:
	extends ActorBrain
	var move := Vector2.ZERO
	var look := Vector2.ZERO
	var held: Array = []

	func think(input: ActorInput, _real: float) -> void:
		input.let_go()
		for b: String in held:
			input.set_held(b, true)
		input.move = move
		input.look = look
		input.commit()

	func stop() -> void:
		move = Vector2.ZERO
		look = Vector2.ZERO
		held = []


var results := []
var level: GridLevel
var p: ForgePlayer
var f: Exoframe
var hand := Pilot.new()
var _events := []


func _ready() -> void:
	Registry.add_vehicles(FRAME)
	Registry.props = Registry.props.duplicate()
	Registry.props.merge(PROPS)
	Registry.enemies = Registry.enemies.duplicate()
	Registry.enemies.merge(FOES)
	Registry.hulls = Registry.hulls.duplicate()
	Registry.hulls.merge(HULL)
	Campaign.save_path = "user://space_test.dat"
	Campaign.read_again()
	var only := str(Game.args.get("only", "")).split(",", false)
	for part: Array in [["fly", _fly], ["arms", _arms], ["people", _people], ["guns", _guns], ["suit", _suit], ["senses", _senses], ["doors", _doors], ["keep", _keep], ["hull", _hull], ["ship", _ship], ["halls", _halls], ["machines", _machines], ["keeper", _keeper], ["sample", _sample], ["way", _way], ["inside", _inside], ["end", _end], ["decks", _decks], ["aboard", _aboard]]:
		if only.is_empty() or only.has(part[0]):
			await (part[1] as Callable).call()
	Engine.time_scale = 1.0
	DirAccess.remove_absolute(Campaign.save_path)
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("space test: %d checks, %d failed" % [results.size(), fails])
	get_tree().quit(1 if fails > 0 else 0)


func check(what: String, ok: bool) -> void:
	results.append([what, ok])
	print(("PASS  " if ok else "FAIL  ") + what)


func frames(n: int) -> void:
	for i in n * Engine.physics_ticks_per_second / 60:
		await get_tree().physics_frame


## Until so, at most `n` sixtieths of a second.
func until(n: int, so: Callable) -> bool:
	for i in n:
		if so.call():
			return true
		await frames(1)
	return so.call()


func clear() -> void:
	for c in get_children():
		c.queue_free()
	hand.stop()
	level = null
	p = null
	f = null
	await frames(3)


## Nothing but a small deck in the middle of nowhere, a pod, and somebody in it. `more`: props. `out`: its "space" besides.
func void_(more: Array = [], out := {}, aboard := true) -> void:
	await clear()
	var d := LevelData.blank(20, 20, 1, "~")
	for y in range(7, 13):
		for x in range(7, 13):
			d.set_ch(x, y, 0, ",")
	d.set_ch(9, 9, 0, "S")
	d.meta = {"mode": "arena", "name": "Void", "id": "void", "roof_default": false, "props": [{"prop": "try_frame", "pos": [START.x, START.y, START.z], "yaw": 0}] + more,
		"space": {"radius": 300, "middle": [30, 0, 30], "weight": [[[30, 3, 30], [20, 6, 20]]], "dust": 0.0}.merged(out, true)}
	level = GridLevel.create(d)
	add_child(level)
	hand = Pilot.new()
	p = ForgePlayer.new()
	p.setup(TestKit.hero(), hand, true)
	p.position = START + Vector3(0, 0, 6)
	add_child(p)
	f = level.vehicles[0] as Exoframe
	await frames(4)
	if aboard:
		f.interact(p)
		await frames(10)


func foe(kind: String, at: Vector3, o := {}) -> Enemy:
	var e := Enemy.create(kind, o)
	e.position = at
	level.entities.add_child(e)
	return e


func thing(id: String) -> Drifter:
	for d: Drifter in get_tree().get_nodes_in_group("drifter"):
		if d.prop_id == id and not d.is_queued_for_deletion():
			return d
	return null


# ------------------------------------------------------------------ flying

func _fly() -> void:
	await void_()
	check("the pod is an Exoframe, and it takes a pilot", f != null and f.driver() == p and p.ride.drives())
	check("it has two arms out, and they're what it starts with", f.arms.size() == 2 and not f.armed)
	check("it's nowhere near a floor and stays where it is", f.global_position.distance_to(START) < 0.3)
	hand.move = Vector2(0, -1)
	await frames(30)
	var half := f.velocity.length()
	await frames(90)
	check("forwards is the way its nose points, and it takes a moment (%.1f, then %.1f m/s)" % [half, f.velocity.length()], half > 6.0 and half < f.velocity.length() and f.velocity.normalized().dot(Vector3.FORWARD) > 0.99 and absf(f.velocity.length() - 24.0) < 2.5)
	hand.held = ["sprint"]
	await frames(70)
	check("the boost is a good deal faster (%.1f m/s)" % f.velocity.length(), f.velocity.length() > 33.0)
	hand.stop()
	await frames(120)
	check("let go, and it drifts on (%.1f m/s)" % f.velocity.length(), f.velocity.length() > 33.0)
	f.global_position = Vector3(0, 30, 0)
	hand.look = Vector2(0.024, 0)
	await frames(50)
	hand.stop()
	await frames(10)
	check("turned, it still goes the way it went", absf((-f.basis.z).dot(f.velocity.normalized())) < 0.8 and f.velocity.normalized().dot(Vector3.FORWARD) > 0.98)
	hand.move = Vector2(0, -1)
	await frames(150)
	check("with power on, it comes to go where its nose points", (-f.basis.z).dot(f.velocity.normalized()) > 0.98)
	f.basis = Basis.IDENTITY
	f.look = Vector2.ZERO
	f.global_position = Vector3(0, 30, 0)
	f.velocity = Vector3(0, 0, -20)
	hand.move = Vector2(1, 0)
	await frames(40)
	check("pushed to the side it still goes ahead as it did", f.velocity.z < -19.0 and f.velocity.x > 8.0)
	f.velocity = Vector3(0, 0, -20)
	hand.move = Vector2(0, 1)
	await frames(24)
	check("the other way is the brake (%.1f m/s)" % f.velocity.z, f.velocity.z > -6.0)
	f.velocity = Vector3(0, 0, -1.8)
	hand.stop()
	await frames(120)
	check("and nearly standing still, it stops", f.velocity.length() < 0.2)
	var was: Variant = Game.settings.get("flight_brake", false)
	Game.settings["flight_brake"] = true
	f.velocity = Vector3(0, 0, -30)
	await frames(120)
	check("who wants it to brake by itself can have that", f.velocity.length() < 2.5)
	Game.settings["flight_brake"] = was
	f.global_position = Vector3(0, 30, 0)
	for way: Array in [["jump", Vector3.UP], ["crouch", Vector3.DOWN]]:
		f.velocity = Vector3.ZERO
		hand.held = [way[0]]
		await frames(40)
		check("%s goes %s" % [way[0], "up" if way[1] == Vector3.UP else "down"], f.velocity.normalized().dot(way[1]) > 0.95)
		hand.stop()
		await frames(50)
	f.velocity = Vector3.ZERO
	hand.move = Vector2(1, 0)
	await frames(40)
	check("and sideways it goes sideways", f.velocity.normalized().dot(Vector3.RIGHT) > 0.95)
	hand.stop()
	await frames(40)
	# turning: any way it likes
	hand.look = Vector2(0.02, 0)
	await frames(30)
	hand.stop()
	await frames(20)
	check("the mouse turns it", (-f.basis.z).x > 0.3)
	f.basis = Basis.IDENTITY
	f.look = Vector2.ZERO
	hand.look = Vector2(0, -0.02)
	var over := await until(400, func() -> bool: return f.basis.y.y < -0.4)
	hand.stop()
	check("and nothing stops it from looping the loop", over)
	hand.held = ["frame_level"]
	var up := await until(300, func() -> bool: return absf(f.basis.x.y) < 0.05 and f.basis.y.y > 0.5)
	hand.stop()
	check("one key puts it the right way up again", up)
	f.basis = Basis(Vector3.RIGHT, PI * 0.5)
	f.look = Vector2.ZERO
	hand.held = ["frame_level"]
	up = await until(300, func() -> bool: return absf(f.basis.x.y) < 0.05 and f.basis.y.y > 0.5)
	hand.stop()
	check("even with its nose straight up", up)
	f.basis = Basis.IDENTITY
	hand.held = ["roll_right"]
	await frames(30)
	hand.stop()
	check("it rolls", f.basis.y.x > 0.4)
	# engines off
	f.basis = Basis.IDENTITY
	f.velocity = Vector3(0, 0, -20)
	hand.held = ["frame_cold"]
	await frames(4)
	hand.stop()
	await frames(90)
	check("with its engines off it drifts on as it was (%.1f m/s)" % f.velocity.length(), f.cold and f.velocity.length() > 17.0)
	check("and it's hardly heard: %.2f" % f.loud, f.loud < 0.2)
	f.cold = false
	hand.held = ["sprint", "frame_cold"]              # in a hurry, and then quiet: the sprint that's still held doesn't undo it
	hand.move = Vector2(0, -1)
	await frames(6)
	check("switched off in the middle of a sprint they stay off", f.cold and not f.boost)
	hand.held = []
	await frames(3)
	hand.held = ["sprint"]
	await frames(3)
	check("a new one starts them again", not f.cold and f.boost)
	hand.stop()
	f.cold = true
	f.velocity = Vector3(0, 0, -20)
	hand.move = Vector2(0, -1)
	await frames(30)
	check("pushing wakes the engines, or nudges it along", f.loud < 1.8 and f.velocity.length() > 17.0)
	hand.stop()
	# something in the way
	f.cold = false
	f.basis = Basis.IDENTITY
	f.place(Vector3(30, 3, 62), 0.0)
	f.velocity = Vector3.ZERO
	var hp := f.hp + f.shield
	f.global_position = Vector3(30, 7.5, 30)
	f.velocity = Vector3(0, -40, 0)
	await frames(50)
	check("flying into something hurts, and it doesn't go through (%.1f m up)" % f.global_position.y, f.hp + f.shield < hp - 5.0 and f.global_position.y > 0.5)
	# the edge of it all
	f.place(Vector3(30, 0, -330), 0.0)
	f.velocity = Vector3.ZERO
	await frames(150)
	check("too far out it's pushed back", f.velocity.z > 2.0)


# ------------------------------------------------------------------ arms

func _arms() -> void:
	await void_([{"prop": "try_crate", "pos": [START.x - 0.6, START.y, START.z - 12]}])
	var c := thing("try_crate")
	check("things float where they were put", c != null and c.global_position.distance_to(START + Vector3(-0.6, 0, -12)) < 0.5)
	check("an arm offers to take what's in front of it", f.arms[0].offer() == c)
	hand.held = ["fire"]
	var got := await until(120, func() -> bool: return f.arms[0].state == FrameArm.HOLD)
	check("hold the button and it's in the claw", got and f.arms[0].thing == c and c.held == f.arms[0])
	check("close in front of the pod (%.1f m)" % c.global_position.distance_to(f.global_position), c.global_position.distance_to(f.global_position) < 6.0)
	hand.move = Vector2(0, -1)
	await frames(60)
	check("it comes along", c.global_position.distance_to(f.global_position) < 6.5)
	check("and it's in the way of what comes from there", f.take_damage({"amount": 20.0, "dir": Vector3(0, 0, 1), "point": f.global_position}).is_empty() == false and f.shield >= f.max_shield() - 0.1 and c.hp < 300.0)
	f.take_damage({"amount": 20.0, "dir": Vector3(0, 0, -1), "point": f.global_position})
	check("but not of what comes from behind", f.shield < f.max_shield() - 10.0)
	hand.stop()
	f.velocity = Vector3.ZERO
	await frames(3)
	check("let go and it flies (%.1f m/s)" % c.linear_velocity.length(), c.held == null and c.linear_velocity.length() > 20.0 and c.linear_velocity.normalized().dot(-f.basis.z) > 0.95)
	# a throw hits somebody
	await void_([{"prop": "try_crate", "pos": [START.x + 1.2, START.y, START.z - 8]}])
	c = thing("try_crate")
	hand.held = ["aim"]
	await until(120, func() -> bool: return f.arms[1].state == FrameArm.HOLD)
	check("the other button is the other arm", f.arms[1].thing == c)
	var e := foe("try_drone", START + Vector3(0, 0, -24))
	e.frozen = true
	await frames(3)
	hand.stop()
	await until(150, func() -> bool: return not is_instance_valid(e) or not e.is_alive())
	check("a crate thrown at a drone is the end of it", not is_instance_valid(e) or not e.is_alive())
	# two hands, two things; and the guns want them both
	await void_([{"prop": "try_crate", "pos": [START.x - 1.5, START.y, START.z - 8]}, {"prop": "try_cell", "pos": [START.x + 1.5, START.y, START.z - 8]}])
	hand.held = ["fire", "aim"]
	await until(150, func() -> bool: return f.arms[0].state == FrameArm.HOLD and f.arms[1].state == FrameArm.HOLD)
	check("each hand has its own", f.arms[0].thing != null and f.arms[1].thing != null and f.arms[0].thing != f.arms[1].thing)
	check("and they're heavy", f.load_() > 0.1)
	hand.held = ["fire", "aim", "frame_switch"]
	await frames(6)
	hand.stop()
	check("bringing the guns out opens the hands", f.armed and f.arms[0].thing == null and f.arms[1].thing == null)
	# a fist
	await void_()
	e = foe("try_gun", START + Vector3(0, 0, -5.5), {"up": [0, 0, 1]})
	e.frozen = true
	await frames(5)
	var hp := e.hp
	hand.held = ["fire"]
	await frames(5)
	hand.stop()
	await frames(25)
	check("a tap is a punch", e.hp < hp - 20.0)
	# what a gun on a hull is when two claws have had it
	hand.held = ["aim"]
	var gone := await until(400, func() -> bool: return not is_instance_valid(e) or not e.is_alive())
	await frames(20)
	check("an arm tears a gun off its mount", gone and f.arms[1].thing is Drifter)
	check("and then it's something to throw", f.arms[1].thing != null and (f.arms[1].thing as Drifter).prop_id == "try_crate")
	hand.stop()
	# a present
	await void_([{"prop": "try_gift", "pos": [START.x - 1.0, START.y, START.z - 8]}])
	f.guns.rockets = 2
	hand.held = ["fire"]
	await until(120, func() -> bool: return f.guns.rockets > 2)
	hand.stop()
	check("a rack of rockets goes into the pod", f.guns.rockets == 6 and thing("try_gift") == null)
	# a drum
	await void_([{"prop": "try_drum", "pos": [START.x, START.y, START.z - 30]}])
	e = foe("try_drone", START + Vector3(2, 0, -33))
	e.frozen = true
	await frames(4)
	Combat.apply(thing("try_drum"), {"amount": 50.0, "point": START + Vector3(0, 0, -30), "dir": Vector3.FORWARD, "source": p})
	await frames(20)
	check("a drum of fuel takes what's beside it along", thing("try_drum") == null and (not is_instance_valid(e) or not e.is_alive()))


func _people() -> void:
	var who := TestKit.enemy()
	await void_()
	var e := foe(who, START + Vector3(-0.8, -0.9, -9))
	e.frozen = true
	await frames(5)
	check("somebody on two legs can be taken as well", f.arms[0].offer() == e)
	hand.held = ["fire"]
	var got := await until(150, func() -> bool: return f.arms[0].state == FrameArm.HOLD)
	check("they're in the claw, and in front of the pod", got and is_instance_valid(e) and e.in_claw == f.arms[0] and e.aim_point().distance_to(f.global_position) < 5.0)
	var dead := await until(400, func() -> bool: return not is_instance_valid(e) or not e.is_alive())
	check("held long enough they're squeezed to death", dead)
	await frames(10)
	check("and the hand is empty again", f.arms[0].thing == null and f.arms[0].state in [FrameArm.BACK, FrameArm.REST])
	hand.stop()
	await frames(60)
	# thrown against something
	await void_([], {"hulls": [{"hull": "try_hull", "pos": [30, 20, 0]}]})
	e = foe(who, START + Vector3(-0.8, -0.9, -9))
	e.frozen = true
	await frames(5)
	hand.held = ["fire"]
	await until(120, func() -> bool: return f.arms[0].state == FrameArm.HOLD)
	f.look = Vector2(0.5, 0)
	await frames(6)
	hand.stop()
	dead = await until(240, func() -> bool: return not is_instance_valid(e) or not e.is_alive())
	check("thrown at a wall they don't get up again", dead)
	# nobody in there: they're let go
	await void_()
	e = foe(who, START + Vector3(-0.8, -0.9, -9))
	e.frozen = true
	await frames(5)
	hand.held = ["fire"]
	await until(120, func() -> bool: return f.arms[0].state == FrameArm.HOLD)
	hand.held = ["fire", "frame_out"]
	await frames(10)
	hand.stop()
	check("a pilot who climbs out opens the hands", f.driver() == null and f.arms[0].thing == null and (not is_instance_valid(e) or e.in_claw == null))


# ------------------------------------------------------------------ guns

func _guns() -> void:
	await void_()
	var e := foe("try_gun", START + Vector3(0, 0, -60))
	e.frozen = true
	hand.held = ["frame_switch"]
	await frames(4)
	hand.stop()
	check("a key folds the arms away and brings the guns out", f.armed)
	hand.held = ["weapon_next"]
	await frames(4)
	hand.stop()
	await frames(4)
	var wheel := not f.armed
	hand.held = ["roll_right", "weapon_next"]                    # one button of a controller
	await frames(4)
	hand.stop()
	await frames(4)
	check("so does the wheel, but not the button that rolls it over", wheel and not f.armed)
	hand.held = ["frame_switch"]
	await frames(4)
	hand.stop()
	hand.held = ["fire"]
	await frames(60)
	check("the laser hits what it's aimed at", not is_instance_valid(e) or e.hp < 200.0)
	check("and it uses up its charge (%d of 100)" % f.guns.charge, f.guns.charge < 85.0)
	var dry := await until(400, func() -> bool: return f.guns.weary)
	check("held down for good it runs dry", dry)
	hand.stop()
	await frames(200)
	check("left alone it charges again", f.guns.charge > 60.0 and not f.guns.weary)
	# rockets
	if is_instance_valid(e):
		e.queue_free()
	var n := f.guns.rockets
	var one := foe("try_gun", START + Vector3(6, 4, -60))
	var two := foe("try_gun", START + Vector3(-7, -3, -70))
	one.frozen = true
	two.frozen = true
	await frames(5)
	hand.held = ["aim"]
	await until(240, func() -> bool: return f.guns.locks.size() >= 4)
	check("holding the other button finds them, one after the other (%d locks)" % f.guns.locks.size(), f.guns.locks.size() == 4 and f.guns.locks.has(one) and f.guns.locks.has(two))
	hand.stop()
	await frames(50)
	check("let go and a rocket goes out for each (%d gone)" % (n - f.guns.rockets), n - f.guns.rockets == 4)
	await frames(200)
	var hurt := func(x: Variant) -> bool: return not is_instance_valid(x) or x.hp < 230.0
	check("they find them by themselves", hurt.call(one) and hurt.call(two))
	f.guns.rockets = 0
	hand.held = ["aim"]
	await frames(4)
	hand.stop()
	await frames(20)
	check("with none left nothing happens", f.guns.rockets == 0)


# ------------------------------------------------------------------ a suit

func _suit() -> void:
	await void_()
	hand.held = ["frame_out"]
	await frames(6)
	hand.stop()
	await frames(20)
	check("climbing out out there leaves them afloat", p.ride.on == null and p.afloat.on and p.loose)
	var at := p.global_position
	await frames(60)
	check("and nobody falls anywhere (%.2f m)" % p.global_position.distance_to(at), p.global_position.distance_to(at) < 6.0)
	p.velocity = Vector3.ZERO
	hand.move = Vector2(0, -1)
	await frames(90)
	check("small jets move them (%.1f m/s)" % p.velocity.length(), p.velocity.length() > 4.0 and p.velocity.length() < 9.0)
	hand.stop()
	hand.look = Vector2(0, -0.02)
	var over := await until(400, func() -> bool: return p.global_basis.y.y < -0.3)
	hand.stop()
	check("they can be any way up", over)
	p.velocity = Vector3.ZERO
	p.global_position = f.global_position + f.global_basis.x * 2.6
	await frames(10)
	f.interact(p)
	await frames(10)
	check("and back in again", p.ride.on == f and not p.afloat.on)
	# somewhere with weight
	hand.held = ["frame_out"]
	await frames(6)
	hand.stop()
	p.global_position = Vector3(30, 4.5, 30)
	p.velocity = Vector3.ZERO
	var down := await until(240, func() -> bool: return not p.loose and p.is_on_floor())
	check("where there's weight they land on their feet", down and p.global_basis.y.y > 0.99)
	p.global_position = Vector3(30, 9, 30)
	await frames(20)
	check("and out of it they float off again", p.afloat.on)
	# no pod any more
	await void_()
	f.take_damage({"amount": 9999.0, "dir": Vector3(1, 0, 0), "point": f.global_position})
	f.take_damage({"amount": 9999.0, "dir": Vector3(1, 0, 0), "point": f.global_position})
	await frames(30)
	check("a pod that's shot to pieces throws them out alive, and not much the worse for it (%d of %d health)" % [p.hp, p.max_hp], f.wrecked and p.ride.on == null and p.hp > p.max_hp * 0.6 and p.afloat.on)
	# something for them out there
	var med := Drifter.make("try_med")
	med.position = p.global_position - p.global_basis.z * 1.8 + p.global_basis.y * 1.2
	level.entities.add_child(med)
	p.velocity = Vector3.ZERO
	p.hp = p.max_hp * 0.3
	await frames(8)
	hand.held = ["interact"]
	await frames(20)
	hand.stop()
	check("somebody in a suit takes a box of bandages as they float by (%d health)" % p.hp, p.hp > p.max_hp * 0.5 and not is_instance_valid(med))


# ------------------------------------------------------------------ who notices whom

func _senses() -> void:
	await void_()
	var e := foe("try_drone", START + Vector3(0, 0, -60))
	hand.held = ["frame_cold"]
	await frames(4)
	hand.stop()
	await frames(150)
	check("sixty metres off, engines cold: not noticed", e.state == "idle" and e.aware < 0.05)
	f.cold = false
	hand.held = ["sprint"]
	hand.move = Vector2(1, 0)
	var t := await until(300, func() -> bool: return e.state == "chase")
	check("with the engines on full it takes no time at all", t)
	hand.stop()
	# a rock between them
	await void_([], {"hulls": [{"hull": "try_hull", "pos": [30, 20, 10]}]})
	e = foe("try_drone", Vector3(30, 20, -40))
	hand.held = ["sprint", "jump"]
	hand.move = Vector2.ZERO
	await frames(14)
	hand.stop()
	f.velocity = Vector3.ZERO
	f.global_position = START
	await frames(120)
	check("with something big in between nobody hears anything", e.state == "idle")
	# word gets round
	await void_()
	var a := foe("try_drone", START + Vector3(0, 0, -50))
	var b := foe("try_drone", START + Vector3(30, 0, -90))
	hand.move = Vector2(0, -1)
	await until(300, func() -> bool: return a.state == "chase")
	hand.stop()
	await until(200, func() -> bool: return b.state == "chase")
	check("one tells the others", a.state == "chase" and b.state == "chase")
	a.queue_free()
	b.queue_free()
	# they shoot
	await void_()
	e = foe("try_gun", START + Vector3(0, 0, -50), {"up": [0, 1, 0]})
	hand.held = ["sprint"]
	hand.move = Vector2(0, 1)
	var was := f.shield + f.hp
	await until(200, func() -> bool: return e.state == "chase")
	hand.stop()
	var hit := await until(600, func() -> bool: return f.shield + f.hp < was - 10.0)
	check("a gun on a hull shoots, and hits", hit)
	e.queue_free()
	await frames(330)
	check("and the shield comes back after a while (%d of %d)" % [f.shield, f.max_shield()], f.shield > 60.0)
	# a mine
	await void_()
	e = foe("try_mine", START + Vector3(0, 0, -16))
	hand.move = Vector2(0, -1)
	await frames(20)
	hand.move = Vector2.ZERO
	was = f.shield + f.hp
	var boom := await until(500, func() -> bool: return not is_instance_valid(e) or not e.is_alive())
	check("a mine comes for whoever comes too close, and goes off", boom and f.shield + f.hp < was - 20.0)


# ------------------------------------------------------------------ doors and what opens them

func _doors() -> void:
	await void_([
		{"prop": "try_cell", "pos": [START.x - 0.8, START.y, START.z - 8]},
		{"socket": "try", "pos": [START.x, START.y, START.z - 24], "wire": "power"},
		{"panel": "lock", "pos": [START.x + 8, START.y, START.z - 24], "time": 1.0, "on": "power", "wire": "open", "says": "Lock"},
		{"hatch": [8, 8], "pos": [START.x, START.y, START.z - 40], "on": "open"},
		{"rip": "try_plate", "pos": [START.x - 14, START.y, START.z - 20], "time": 0.5, "wire": "ripped"}])
	var all: Dictionary = level.placed
	var panel: HackPanel = get_tree().get_first_node_in_group("hack_panel")
	var hatch: SpaceDoor = null
	for n: Variant in all.values():
		if n is SpaceDoor:
			hatch = n
	check("a socket, a panel and a door are there", panel != null and hatch != null)
	check("the panel is dark, and the door shut", not panel.powered and panel.grip_kind() == "" and not hatch.is_open())
	hand.held = ["fire"]
	await until(150, func() -> bool: return f.arms[0].state == FrameArm.HOLD)
	hand.move = Vector2(0, -1)
	await until(200, func() -> bool: return f.global_position.z < START.z - 17.0)
	hand.move = Vector2.ZERO
	f.velocity = Vector3.ZERO
	await frames(3)
	hand.stop()
	var lit := await until(200, func() -> bool: return level.wires.is_on("power"))
	check("a cell that's let go of in front of its socket goes in", lit and panel.powered)
	f.velocity = Vector3.ZERO
	f.place(START + Vector3(8, 0, -12), 0.0)
	await frames(10)
	check("the panel can be worked on now", f.arms[1].offer() == panel)
	hand.held = ["aim"]
	var open := await until(400, func() -> bool: return level.wires.is_on("open"))
	hand.stop()
	check("a claw that holds on to it hacks it", open and panel.finished)
	await until(300, func() -> bool: return hatch.is_open())
	check("and the door slides open", hatch.is_open())
	f.place(START + Vector3(-14, 0, -8), 0.0)
	f.velocity = Vector3.ZERO
	await frames(20)
	hand.held = ["fire"]
	var off := await until(400, func() -> bool: return level.wires.is_on("ripped"))
	check("a plate that's screwed on comes off", off and f.arms[0].thing is Drifter)
	hand.stop()
	# a screen of light, and what holds it up
	await void_([{"rip": "try_plate", "pos": [START.x - 9, START.y, START.z - 50], "hp": 60, "shoots": true, "wire": "up_1"}, {"rip": "try_plate", "pos": [START.x + 9, START.y, START.z - 50], "hp": 60, "shoots": true, "wire": "up_2"},
		{"hatch": [12, 12], "field": true, "pos": [START.x, START.y, START.z - 44], "on": ["up_1", "up_2"]}])
	for n: Variant in level.placed.values():
		if n is SpaceDoor:
			hatch = n
	var space := get_world_3d().direct_space_state
	var through := func() -> bool: return Combat.ray(space, START + Vector3(0, 0, -30), START + Vector3(0, 0, -49), []).is_empty()
	check("nothing goes through a screen", not through.call() and not hatch.is_open())
	hand.held = ["frame_switch"]
	await frames(4)
	hand.held = ["aim"]
	f.basis = Basis.looking_at(Vector3(-9, 0, -50))
	await until(120, func() -> bool: return not f.guns.locks.is_empty())
	check("rockets find what holds it up", not f.guns.locks.is_empty() and f.guns.locks[0] is TearOff)
	hand.held = []
	await until(240, func() -> bool: return level.wires.is_on("up_1"))
	await frames(70)
	check("with one of two gone it still stands", level.wires.is_on("up_1") and not through.call())
	f.basis = Basis.looking_at(Vector3(9, 0, -50))
	f.look = Vector2.ZERO
	hand.held = ["fire"]
	await until(240, func() -> bool: return level.wires.is_on("up_2"))
	hand.stop()
	await frames(80)
	check("with both gone there's nothing there", level.wires.is_on("up_2") and through.call() and hatch.is_open())
	# thrown instead of put in
	await void_([{"prop": "try_cell", "pos": [START.x - 0.8, START.y, START.z - 8]}, {"socket": "try", "pos": [START.x, START.y, START.z - 36], "wire": "power"}])
	hand.held = ["fire"]
	await until(150, func() -> bool: return f.arms[0].state == FrameArm.HOLD)
	hand.stop()
	check("a cell thrown at its socket goes in too", await until(240, func() -> bool: return level.wires.is_on("power")))
	# the same by hand, out of a suit
	await void_([{"panel": "lock", "pos": [START.x, START.y, START.z + 2], "time": 1.0, "wire": "open", "says": "Lock"}], {}, false)
	panel = get_tree().get_first_node_in_group("hack_panel")
	p.global_position = START + Vector3(0, -0.9, 4.2)
	p.velocity = Vector3.ZERO
	await frames(20)
	check("somebody who floats sees what it is", p.focus_prompt != "")
	hand.held = ["interact"]
	open = await until(300, func() -> bool: return level.wires.is_on("open"))
	hand.stop()
	check("and does it by hand", open)
	# fire out of an old engine
	await void_([{"cough": [9, 30], "pos": [START.x, START.y, START.z - 25], "yaw": 0, "every": 4, "lasts": 1.2, "damage": 120}])
	var was := f.hp + f.shield
	var burnt := await until(400, func() -> bool: return f.hp + f.shield < was - 20.0)
	await frames(12)
	check("an engine that coughs burns whoever is in front of it, and blows them back", burnt and f.velocity.z > 1.0)


# ------------------------------------------------------------------ what a checkpoint keeps

func _keep() -> void:
	await void_([{"prop": "try_crate", "pos": [START.x - 1.0, START.y, START.z - 8]}, {"panel": "lock", "pos": [0, 0, 0], "time": 1.0, "wire": "open"}])
	f.hp = 222.0
	f.guns.rockets = 3
	f.armed = true
	f.basis = Basis(Vector3.RIGHT, 0.7)
	(get_tree().get_first_node_in_group("hack_panel") as HackPanel).finish()
	var d := f.save_state()
	var c := thing("try_crate")
	c.global_position = Vector3(10, 30, 10)
	var k := c.save_state()
	await frames(3)
	var s := JSON.stringify(d).length()
	check("a pod writes down how it is (%d letters)" % s, s > 10)
	await void_([{"prop": "try_crate", "pos": [START.x - 1.0, START.y, START.z - 8]}], {}, false)
	f.load_state(d)
	thing("try_crate").load_state(k)
	await frames(3)
	check("and is like that again", absf(f.hp - 222.0) < 0.5 and f.guns.rockets == 3 and absf(f.basis.get_rotation_quaternion().angle_to(Quaternion(Vector3.RIGHT, 0.7))) < 0.05)
	check("so is what drifts about", thing("try_crate").global_position.distance_to(Vector3(10, 30, 10)) < 0.5)


# ------------------------------------------------------------------ something big

func _hull() -> void:
	await void_([], {"hulls": [{"hull": "try_hull", "pos": [30, 20, 0]}], "ways": [{"id": "front", "name": "Front", "at": [30, 20, -8], "size": [26, 16, 14]}],
		"zones": [{"trigger": "near", "at": [30, 20, 34], "size": [40, 40, 10]}], "rocks": [{"seed": 2, "count": 20, "from": 60, "to": 200}, {"seed": 3, "count": 6, "box": [[30, 90, 0], [80, 30, 80]], "sizes": [6, 10]}]})
	check("a hull stands there, and nothing is wrong with it", level.space.hulls.size() == 1 and HullKit.problems("try_hull").is_empty())
	check("with rocks round it, none of them in it (%d)" % level.space.rocks.size(), level.space.rocks.size() > 18 and level.space.rocks.all(func(r: Dictionary) -> bool: return not level.space.hulls[0].near(r.at, 2.0)))
	var space := get_world_3d().direct_space_state
	check("its wall is solid", not Combat.ray(space, Vector3(40, 20, 40), Vector3(40, 20, 0), []).is_empty())
	check("and the hole in it is a hole", Combat.ray(space, Vector3(30, 20, 40), Vector3(30, 20, 0), [f, f.hull, p]).is_empty())
	TriggerZone.get_bus().fired.connect(_on_zone)
	hand.move = Vector2(0, -1)
	var there := await until(500, func() -> bool: return not level.space.way_at(f.global_position).is_empty())
	hand.stop()
	check("it can be flown into", there and level.space.way_at(f.global_position).id == "front")
	check("past a place that tells of it", _events.has("near"))
	TriggerZone.get_bus().fired.disconnect(_on_zone)


func _on_zone(id: String, _b: Node, _z: TriggerZone) -> void:
	_events.append(id)


## Something that's meant to look huge.
func _ship() -> void:
	check("a hull that's put together wrongly says so", HullKit.problems("try_wrong").size() == 3 and HullKit.problems("try_ship").is_empty())
	await void_()
	var spot := Vector3(40, 30.5, 0)
	var k := HullKit.make("try_ship")
	k.clear.append(spot)
	k.position = Vector3(0, 300, 0)
	level.add_child(k)
	await frames(4)
	var space := get_world_3d().direct_space_state
	var hits := func(a: Vector3, b: Vector3) -> bool: return not Combat.ray(space, k.position + a, k.position + b, []).is_empty()
	check("its bow comes to a point", hits.call(Vector3(65, 20, -60), Vector3(65, 20, 60)) and not hits.call(Vector3(115, 20, -60), Vector3(115, 20, 60)))
	check("containers are solid, all through", hits.call(Vector3(-110, 0, -60), Vector3(-110, 0, 0)) and k.near(k.position + Vector3(-110, 0, 0)))
	check("there are floors where it's torn open", hits.call(Vector3(-35, 24, 2.2), Vector3(-35, -24, 2.2)))
	check("but none where something has to get through", not hits.call(Vector3(0, 9, 2.2), Vector3(0, -9, 2.2)))
	var over := 0
	var bits := 0
	for x in range(-58, 59):
		for y in range(-28, 29):
			if not k.near(k.position + Vector3(x, y, -30.5)):
				continue
			bits += 1
			if absf(x - 30.0) < 14.5 and absf(y) < 9.5:
				over += 1
	check("what grows on it leaves the way in free (%d places covered, %d of them in it)" % [bits, over], bits > 100 and over == 0)
	var at_spot := false
	for x in range(-3, 4):
		for z in range(-3, 4):
			at_spot = at_spot or k.near(k.position + spot + Vector3(x, 0.1, z))
	check("and what the level puts on it", not at_spot)
	check("its name can be read: nothing's over that", not hits.call(Vector3(-44, 5, -60), Vector3(-44, 5, -30.6)) and not hits.call(Vector3(-30, 0, -60), Vector3(-30, 0, -30.6)) and not hits.call(Vector3(-20, -5, -60), Vector3(-20, -5, -30.6)))
	check("all of it is drawn in few pieces (%d)" % k.get_child_count(), k.get_child_count() < 40)
	k.queue_free()
	# and somebody in a suit is quicker where the ways are long
	await void_([], {"suit": [1.5, 2.5]}, false)
	p.global_position = START + Vector3(0, 0, 30)
	hand.move = Vector2(0, -1)
	await frames(90)
	var slow := p.velocity.length()
	hand.held = ["sprint"]
	await frames(90)
	check("where the ways are long a suit is quicker (%.0f and %.0f m/s)" % [slow, p.velocity.length()], slow > 9.0 and p.velocity.length() > slow * 1.4)
	hand.stop()


# ------------------------------------------------------------------ inside something big

## A block at z -60 .. -180, with rooms in it: front (z -55 .. -105), neck, back (z -137 .. -173), and one to the side of that.
const DEN := Vector3(30, 20, -120)

func _den(more: Array = [], aboard := true) -> void:
	await void_(more, {"hulls": [{"hull": "try_den", "pos": [DEN.x, DEN.y, DEN.z]}]}, aboard)
	f.global_position = DEN + Vector3(0, 0, 50)
	f.velocity = Vector3.ZERO
	await frames(4)


func _halls() -> void:
	await _den([{"hatch": [10, 10], "pos": [DEN.x, DEN.y, DEN.z + 17], "near": 14}, {"hatch": [10, 10], "pos": [DEN.x + 18, DEN.y, DEN.z - 35], "yaw": 90, "near": 14, "on": "key", "says": "Locked"}])
	var h := level.space.halls
	check("a hull can have halls in it", HullKit.problems("try_den").is_empty() and h != null and h.all.size() == 5 and h.gaps.size() == 3)
	var space := get_world_3d().direct_space_state
	var free := func(x: Vector3, z: Vector3) -> bool: return Combat.ray(space, DEN + x, DEN + z, [f, f.hull, p], Layers.WORLD).is_empty()
	check("they're carved out of it", free.call(Vector3(0, 0, 60), Vector3(0, 0, 21)) and free.call(Vector3(-15, 9, -35), Vector3(15, 9, -35)) and free.call(Vector3(0, 0, 80), Vector3(0, 0, 50)))
	check("and the rest of it is still solid", not free.call(Vector3(-14, 0, 40), Vector3(-29, 0, 40)) and not free.call(Vector3(0, 9, 40), Vector3(0, 20, 40)) and not free.call(Vector3(4, 0, 0), Vector3(12, 0, 0)))
	check("what stands in them does", not free.call(Vector3(10, 0, 62), Vector3(10, 0, 40)))
	var doors := []
	for n: Variant in level.placed.values():
		if n is SpaceDoor:
			doors.append(n)
	check("a door knows which gap it's in", h.gaps.filter(func(g: Dictionary) -> bool: return g.door != null).size() == 2)
	var front := DEN + Vector3(0, 0, 50)
	var back := DEN + Vector3(0, 0, -35)
	var side := DEN + Vector3(45, 0, -35)
	check("there's a way from hall to hall (%d gaps)" % (h.route(front, back).size() - 1), h.route(front, back).size() == 3 and h.route(front, back)[2] == back)
	check("but not through a locked door, or a wall", h.route(front, side).is_empty() and not h.route(front, side, true).is_empty() and h.route(front, DEN + Vector3(-40, 0, 40), true).is_empty())
	check("nothing is heard through a wall", h.heard(front, DEN + Vector3(-40, 0, 40)) == INF and h.heard(front, back) < 100.0 and h.heard(front, back) > front.distance_to(back) - 0.5)
	# doors
	var a: SpaceDoor = doors[0]
	var b: SpaceDoor = doors[1]
	check("nobody's near, and the doors are shut", not a.is_open() and not b.is_open() and b.is_locked() and not a.is_locked())
	f.global_position = DEN + Vector3(0, 0, 25)
	check("one of them opens for whoever comes", await until(180, func() -> bool: return a.is_open()))
	f.global_position = DEN + Vector3(8, 0, -35)
	await frames(90)
	check("shuts behind them, and the other one is locked", not a.is_open() and not b.is_open())
	level.wires.turn("key", true)
	check("until its wire is on", await until(180, func() -> bool: return b.is_open()) and not h.route(front, side).is_empty())
	# lamps
	var lamps: Array = level.space.hulls[0].lamps()
	var bright := func(on: String) -> bool: return lamps.any(func(l: HullLamps) -> bool: return str(l.on) == on and l.lights.any(func(x: Array) -> bool: return (x[0] as Light3D).visible))
	check("its lamps go by a wire", bright.call("!lights") and not bright.call("lights"))
	level.wires.turn("lights", true)
	await frames(150)
	check("and come on with it", bright.call("lights") and not bright.call("!lights"))
	# what's known of it
	h.know([])
	check("nobody has been anywhere", h.known.is_empty())
	h.visit(front)
	h.visit(back)
	var kept := h.names_known()
	h.know([])
	h.know(kept)
	check("where somebody has been is kept", kept == ["front", "back"] and h.known.size() == 2 and h.name_at(front) == "Front room")
	var map := HallMap.open_for(h, null, p)
	await frames(6)
	var lines: Array = map._view._lines
	check("the map shows those, and hints at what's next to them (%d lines)" % lines.size(), lines.any(func(l: Array) -> bool: return l[2] == 1 or l[2] == 2) and lines.any(func(l: Array) -> bool: return l[2] == 0))
	check("but not what nobody can know of", not lines.any(func(l: Array) -> bool: return (l[0] as Vector3).x < DEN.x - 25.0))
	var was: Vector2 = map._view.at(back)
	map._view.turn(Vector2(0.6, 0.2))
	check("and it can be turned about", map._view.at(back).distance_to(was) > 10.0)
	map.close()
	await frames(3)
	check("then the game goes on", not get_tree().paused)


func _machines() -> void:
	# no power, and then it comes through the halls
	await _den()
	f.hp = 400.0
	var d := foe("try_drone", DEN + Vector3(0, 0, -40), {"on": "lights", "hunts": true}) as SpaceFoe
	await frames(60)
	check("what has no power hangs there", d.dormant and d.state == "idle" and d.velocity.length() < 1.0)
	level.wires.turn("lights", true)
	await frames(3)
	check("with power it wakes, and knows where they are", not d.dormant and d.state == "chase")
	var came := await until(900, func() -> bool: return not is_instance_valid(d) or d.global_position.z > DEN.z + 21.0)
	check("and finds its way to them, from hall to hall", came)
	# they call each other, but not through a deck
	await _den()
	f.global_position = DEN + Vector3(0, 0, 200)
	f.cold = true
	var near := foe("try_drone", DEN + Vector3(0, 0, 40)) as SpaceFoe
	var far := foe("try_drone", DEN + Vector3(0, 5, 55)) as SpaceFoe
	var shut := foe("try_drone", DEN + Vector3(-40, 0, 40)) as SpaceFoe
	await frames(4)
	near.target = p
	near.last_seen = f.global_position
	near._become_alert()
	var turns := near._my_turn() and not near._my_turn()
	await until(90, func() -> bool: return far.state == "chase")
	check("one that has seen somebody tells the others in the hall, and nobody behind a wall", far.state == "chase" and shut.state != "chase")
	check("and a crowd takes turns", turns)
	# the saw
	await void_()
	f.shield = 0.0
	var s := foe("try_saw", START + Vector3(0, 0, -22), {"hunts": true}) as SpaceCutter
	s._hunt()
	var stuck := await until(600, func() -> bool: return is_instance_valid(s._on))
	check("a cutter warns, comes, and holds on", stuck)
	var hp := f.hp
	await frames(40)
	check("and saws (%.0f)" % (hp - f.hp), hp - f.hp >= 8.0)
	s.take_damage({"amount": 10.0, "point": s.global_position, "dir": Vector3.FORWARD, "kind": "frame"})
	check("until it's hit", not is_instance_valid(s._on))
	s.queue_free()
	# what has a plate in front of it
	await void_()
	var g := foe("try_guard", START + Vector3(0, 0, -20)) as SpaceFoe
	g.frozen = true
	await frames(4)
	g.aim = Vector3.BACK
	var full := g.hp
	var hit := func(dir: Vector3, kind: String) -> float:
		var before := g.hp
		g.take_damage({"amount": 60.0, "point": g.global_position - dir, "dir": dir, "kind": kind})
		return before - g.hp
	check("a plate keeps bullets off", float(hit.call(Vector3.FORWARD, "energy")) < 20.0)
	check("but it only covers the front", float(hit.call(Vector3.BACK, "energy")) > 30.0 and g.hp < full)
	check("an arm can pull it off", g.grip_kind() != "")
	var bit := g.torn(f.arms[0])
	await frames(3)
	check("and then has it in its claw", bit is Drifter and g.is_alive() and float(hit.call(Vector3.FORWARD, "energy")) > 30.0)


func _keeper() -> void:
	var plates := []
	for s: String in ["over", "under", "left", "right"]:
		plates.append({"rip": "try_plate", "pos": [START.x, START.y + plates.size(), START.z - 34], "rides": "boss", "side": s, "time": 0.5, "hp": 200, "shoots": true, "plating": 0.6, "wire": "plate_" + s})
	await void_(plates)
	f.hp = 400.0
	var k := foe("try_keeper", START + Vector3(0, 0, -34), {"tag": "boss", "on": "up", "racks": [[START.x + 30, START.y, START.z - 50], [START.x - 30, START.y, START.z - 50]], "hunts": true}) as SpaceKeeper
	await frames(6)
	check("a keeper wears its plates (%d)" % k.shell.size(), k.shell.size() == 4 and k.dormant)
	check("they're on its sides", k.shell.all(func(t: TearOff) -> bool: return t.global_position.distance_to(k.global_position) < 9.0 and t.global_position.distance_to(k.global_position) > 1.0))
	var ears := Ears.new()
	OS.add_logger(ears)
	level.wires.turn("up", true)
	await frames(3)
	check("with power it wakes", k.state == "chase" and not k.dormant)
	var did := {}
	var hurt := 0.0
	for i in 1500:
		var was := f.hp + f.shield
		await frames(1)
		hurt += maxf(was - f.hp - f.shield, 0.0)
		f.hp = 400.0
		did[k._doing] = true
		if did.has("volley") and did.has("beam") and hurt > 60.0:
			break
		f.velocity *= 0.5
	check("it has rockets and a beam, and they hurt (%s, %.0f)" % [did.keys(), hurt], did.has("volley") and did.has("beam") and hurt > 20.0)
	f.global_position = k.global_position + Vector3(0, 0, 11)
	var pushed := await until(900, func() -> bool:
		if f.soft <= 0.0:
			f.global_position = k.global_position + Vector3(0, 0, 11)
			f.velocity = Vector3.ZERO
		f.hp = 400.0
		return f.soft > 0.0)
	await frames(6)
	check("who sits next to it is thrown off (%.0f m/s)" % f.velocity.length(), pushed and f.velocity.length() > 8.0)
	f.global_position = START + Vector3(0, 0, 60)
	var hp := k.hp
	k.take_damage({"amount": 100.0, "point": k.global_position, "dir": Vector3.FORWARD, "kind": "energy"})
	check("its plates keep nearly everything off", hp - k.hp < 15.0)
	var first: TearOff = k.shell[0]
	first.torn(null)
	await frames(3)
	check("one comes off, and its wire is on", k._plates() == 3 and level.wires.is_on(first.wire))
	for t: TearOff in k.shell.duplicate():
		t.torn(null)
	await frames(8)
	var called := get_tree().get_nodes_in_group("space_foe").filter(func(e: SpaceFoe) -> bool: return e.tag == "called").size()
	check("with the last of them off it's bare, and calls for help (%d)" % called, k.bared and called >= 2)
	hp = k.hp
	k.take_damage({"amount": 100.0, "point": k.global_position, "dir": Vector3.FORWARD, "kind": "energy"})
	check("and can be hurt", hp - k.hp > 80.0)
	for i in 40:
		if not is_instance_valid(k) or k.state == "dead":
			break
		k.take_damage({"amount": 200.0, "point": k.global_position, "dir": Vector3.FORWARD, "kind": "energy"})
		await frames(12)
	check("it can be beaten", not is_instance_valid(k) or k.state == "dead")
	await frames(300)
	check("and takes those it has called with it", get_tree().get_nodes_in_group("space_foe").filter(func(e: SpaceFoe) -> bool: return e.tag == "called" and e.is_alive()).is_empty())
	OS.remove_logger(ears)
	check("all without a complaint from the engine%s" % ("" if ears.heard.is_empty() else ": %d, %s" % [ears.heard.size(), ears.heard[0]]), ears.heard.is_empty())
	# and where a pod ends up
	await void_([{"dock": 12, "pos": [START.x, START.y, START.z - 30], "on": "free", "wire": "docked"}])
	f.global_position = START + Vector3(2, 1, -20)
	f.velocity = Vector3.ZERO
	await frames(90)
	check("an airlock that isn't free leaves them alone", not level.wires.is_on("docked") and f.velocity.length() < 1.0)
	level.wires.turn("free", true)
	check("one that is draws them in, and has them", await until(400, func() -> bool: return level.wires.is_on("docked")))
	await void_([{"dock": 12, "pos": [START.x, START.y, START.z - 30], "wire": "docked"}], {}, false)
	p.global_position = START + Vector3(2, 1, -19)
	p.velocity = Vector3.ZERO
	check("somebody in nothing but a suit, too", await until(500, func() -> bool: return level.wires.is_on("docked")))


# ------------------------------------------------------------------ the sample

const LEVEL := "res://game/levels/derelict.txt"
const HER := Vector3(401.7, 0, 29.7)        # where the freighter lies in it

## A place on the freighter, as her own plan has it: where she lies in her level doesn't matter to what's checked here.
func her(x: float, y: float, z: float) -> Vector3:
	return HER + Vector3(x, y, z)


func _mission(more := {}) -> MissionScene:
	await clear()
	Game.params = {"level": LEVEL, "mission": "derelict"}.merged(more)
	var m: MissionScene = (load(Registry.path("mission_scene", "res://game/scenes/mission.tscn")) as PackedScene).instantiate()
	add_child(m)
	await frames(30)
	level = m.level
	p = m.player
	hand = Pilot.new()
	p.brain = hand
	f = p.ride.on as Exoframe
	return m


func _sample() -> void:
	if TestKit.lacks("the freighter", {"levels": [LEVEL], "hulls": ["freighter"], "enemies": ["wreck_gun", "wreck_drone", "wreck_mine"]}):
		return
	check("the freighter is built of what there is", HullKit.problems("freighter").is_empty())
	var ears := Ears.new()
	OS.add_logger(ears)
	var m := await _mission()
	OS.remove_logger(ears)
	check("it begins without a complaint from the engine%s" % ("" if ears.heard.is_empty() else ": %d, %s" % [ears.heard.size(), ears.heard[0]]), ears.heard.is_empty())
	check("everybody begins in a pod of their own", f != null and f.driver() == p)
	check("and there's only one, for one player", level.vehicles.size() == 1)
	p.camera_mode = "fp"
	await frames(4)
	var bars := f.find_child("Cage", true, false) as Node3D
	check("from inside, nothing of the canopy is in the way", bars != null and not bars.visible)
	p.camera_mode = "tp"
	await frames(4)
	check("from outside it's there", bars != null and bars.visible)
	var ship := level.space.hulls[0].bounds().size
	check("she's well over a kilometre long (%d m)" % ship.x, ship.x > 1300.0)
	var foes := get_tree().get_nodes_in_group("space_foe")
	check("her guards are awake (%d)" % foes.size(), foes.size() > 25)
	check("there are four ways in", level.space.ways.size() == 4)
	check("and people on the deck of the hangar", get_tree().get_nodes_in_group("enemy").size() > foes.size() + 3)
	# is there room to fly through each of them, from outside to where it counts
	var routes := {"hangar": [[35, 18, -120], [35, 18, -30], [35, 20, 44]], "breach": [[330, 0, 260], [342, -5, 200], [343, -6, 165], [345, -8, 140], [338, -8, 106]],
		"lock": [[225, 130, 60], [225, 66, 60], [225, 50, 60], [236, 48, 60]], "exhaust": [[860, 15, 60], [700, 15, 60], [630, 15, 60], [552, 15, 60]]}
	for n: Variant in level.placed.values():                     # what has to be opened or torn off first
		if is_instance_valid(n) and (n is SpaceDoor or n is TearOff):
			(n as Node3D).position.y += 500.0
	for e in get_tree().get_nodes_in_group("enemy"):
		e.queue_free()
	for c in get_tree().get_nodes_in_group("drifter"):
		c.queue_free()
	await frames(5)
	for w in level.space.ways:
		var r: Array = routes[w.id]
		var blocked := ""
		for i in r.size() - 1:
			var q := PhysicsShapeQueryParameters3D.new()
			var s := SphereShape3D.new()
			s.radius = 2.0
			q.shape = s
			q.transform = Transform3D(Basis.IDENTITY, HER + Space.vec(r[i]))
			q.motion = Space.vec(r[i + 1]) - Space.vec(r[i])
			q.collision_mask = Layers.WORLD
			var go := get_world_3d().direct_space_state.cast_motion(q)
			if not go.is_empty() and go[1] < 1.0:
				blocked = "after %s, at %s" % [r[i], (q.transform.origin + q.motion * go[1]).snapped(Vector3.ONE * 0.1)]
				break
		check("there's room to fly in by the %s%s" % [w.name, "" if blocked == "" else ": blocked " + blocked], blocked == "")
		check("and then you're inside", level.space.way_at(HER + Space.vec(r[-1])).get("id", "") == w.id)
	# a tip about the arms is no use to somebody who has climbed out
	var tips := Hints.current
	tips.rows.clear()
	tips.now = {}
	Game.settings.hints = true
	tips.tell({"id": "try_tip", "on": "start", "text": "Grab it", "do": "claw", "riding": "exoframe", "again": true, "time": 20.0})
	p.ride.leave()
	await frames(90)
	check("a tip for pilots waits for them to get in", p.ride.on == null and tips.now.is_empty() and Hints.problem(tips.rows[0].row) == "")
	f.interact(p)
	await frames(60)
	check("comes then", p.ride.on == f and not tips.now.is_empty())
	p.ride.leave()
	await frames(20)
	check("and goes when they get out", tips.now.is_empty() and tips.rows[0].state == "due")
	check("it starts well clear of any rock", level.space.rocks.all(func(r: Dictionary) -> bool: return (r.at as Vector3).distance_to(f.global_position) > float(r.r) + 8.0))
	var things: Array = (level.data.meta.props as Array).filter(func(o: Dictionary) -> bool: return o.has("pos")).map(func(o: Dictionary) -> Vector3: return Space.vec(o.pos))
	check("and no rock has anything in it that somebody needs (%d things)" % things.size(), things.size() > 10 and things.all(func(at: Vector3) -> bool: return level.space.rocks.all(func(r: Dictionary) -> bool: return (r.at as Vector3).distance_to(at) > float(r.r))))
	m.queue_free()
	await frames(5)


## Flies there, wherever it is, by pushing the stick about.
func _go(at: Vector3, sec := 20.0) -> bool:
	return await until(int(sec * 60.0), func() -> bool:
		if f == null or f.wrecked:
			return true
		var to := at - f.global_position
		f.basis = f.basis.slerp(Basis.looking_at(to.normalized(), Vector3.UP if absf(to.normalized().y) < 0.95 else Vector3.BACK), 0.2).orthonormalized()
		hand.move = Vector2(0, -1)
		hand.held = ["sprint"] if to.length() > 60.0 else []
		return to.length() < 5.0)


func _way() -> void:
	if TestKit.lacks("the freighter, all the way in", {"levels": [LEVEL], "hulls": ["freighter"]}):
		return
	var m := await _mission()
	var one: Node = null
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		if one == null and e is SpaceFoe and (e as SpaceFoe).acts == "gun":
			one = e                                              # "silence her guns" isn't done, and doesn't have to be
			e.frozen = true
		else:
			e.queue_free()
	await frames(5)
	f.global_position = her(35, 18, -380)
	f.basis = Basis(Vector3.UP, PI)
	await _go(her(35, 18, -310))
	await frames(5)
	check("coming close is a checkpoint", not m.checkpoint.is_empty())
	var snap := m.checkpoint.duplicate(true)
	check("the front door is shut", not Combat.ray(get_world_3d().direct_space_state, her(35, 18, -70), her(35, 18, -20), []).is_empty())
	for i in range(1, 5):
		level.wires.turn("screen_%d" % i, true)
	await frames(80)
	await _go(her(35, 18, -20))
	await _go(her(35, 22, 44))
	hand.stop()
	await frames(60)
	check("flying in is the first of it, and it goes on inside", not m.director.finished and m.director.stage >= 1)
	check("and it's remembered which way that was", Campaign.kept("derelict:way_in") == "hangar" and Story.get_flag("way_in_hangar") == true)
	m.queue_free()
	await frames(5)
	# back at the checkpoint
	m = await _mission({"checkpoint": snap})
	check("back at the checkpoint they're in their pod, out there where it was", f != null and f.driver() == p and f.global_position.distance_to(her(35, 18, -325)) < 40.0)
	check("and the guards that had been beaten are gone", get_tree().get_nodes_in_group("space_foe").size() == 1)
	m.queue_free()
	await frames(5)


func _wire_of(kind: String) -> Array:
	return level.placed.values().filter(func(n: Variant) -> bool: return is_instance_valid(n) and (n is CellSocket and kind == "cell" or n is HackPanel and kind == "lock" or n is TearOff and kind == "plate" and str((n as TearOff).wire).begins_with("plate")))


## The ship's inside, in one go: power, the two locks.
func _inside() -> void:
	if TestKit.lacks("the inside of the freighter", {"levels": [LEVEL], "hulls": ["freighter"], "enemies": ["wreck_keeper", "wreck_warden", "wreck_cutter"]}):
		return
	var m := await _mission()
	var h := level.space.halls
	check("she has an inside (%d halls)" % h.all.size(), h.all.size() > 30)
	var lost: Array = []
	for i in h.all.size():
		if h.all[i].id == "drop":
			continue                                                 # the shaft behind the crew's decks: no pod gets there
		if h.route(her(35, 22, 30), (h.all[i].box as AABB).get_center(), true).is_empty():
			lost.append(h.all[i].id)
	check("every hall can be reached from the hangar%s" % ("" if lost.is_empty() else ", but not " + ", ".join(PackedStringArray(lost))), lost.is_empty())
	check("the crew's decks can't be, not yet", h.route(her(35, 22, 30), her(-256, 10, 60)).is_empty())
	var outside := level.data.meta.props.filter(func(o: Dictionary) -> bool: return o.has("socket") and str(o.wire).begins_with("cell_") or o.has("panel") and str(o.wire).begins_with("lock_") and o.on == "reactor") as Array
	check("its sockets and panels are in halls", outside.size() == 4 and outside.all(func(o: Dictionary) -> bool: return h.at(Space.vec(o.pos), 3.0) >= 0))
	var stuck := []
	for e: SpaceFoe in get_tree().get_nodes_in_group("space_foe"):
		if h.at(e.global_position) >= 0 and e.acts != "gun":
			var q := PhysicsShapeQueryParameters3D.new()
			var s := SphereShape3D.new()
			s.radius = float(e.def.radius) * 0.9
			q.shape = s
			q.transform = Transform3D(Basis.IDENTITY, e.global_position)
			q.collision_mask = Layers.WORLD
			if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
				stuck.append("%s at %s" % [e.kind, e.global_position.round()])
	check("nobody in there stands in a wall%s" % ("" if stuck.is_empty() else ": " + ", ".join(PackedStringArray(stuck))), stuck.is_empty())
	for e in get_tree().get_nodes_in_group("enemy"):
		if not (e is SpaceKeeper):
			e.queue_free()
	await frames(4)
	f.global_position = her(35, 22, 44)
	f.velocity = Vector3.ZERO
	await until(120, func() -> bool: return m.director.stage >= 1)
	await frames(20)
	check("inside, there's something else to do", m.director.stage == 1)
	m.way.look()
	var goals: Array = m.way.goals.filter(func(g: Dictionary) -> bool: return not (g.objective as ObjectiveBase).optional)
	check("the guide knows of the power cells (%d)" % goals.size(), goals.size() in [2, 3] and goals.all(func(g: Dictionary) -> bool: return g.node is Drifter))
	check("and names the place: %s" % [m.way.words()], str(m.way.words()[1]).contains(","))
	# one in each socket, by hand
	var sockets := _wire_of("cell")
	for s: CellSocket in sockets:
		var cells := get_tree().get_nodes_in_group("drifter").filter(func(d: Drifter) -> bool: return str(d.drift.get("plug", "")) == s.plug and not d.used and h.has(d.global_position))
		if cells.is_empty():
			break
		(cells[0] as Drifter).global_position = s.global_position + s.global_basis.z * 2.0
		(cells[0] as Drifter).linear_velocity = Vector3.ZERO
		await until(200, func() -> bool: return level.wires.is_on(s.wire))
	await frames(30)
	check("two cells, and she has power", level.wires.is_on("reactor") and m.director.stage == 2)
	m.way.look()
	check("now it's the panels", m.way.goals.filter(func(g: Dictionary) -> bool: return g.node is HackPanel).size() == 2)
	var snap := m.checkpoint.duplicate(true)
	for n: HackPanel in _wire_of("lock"):
		n.finish()
	await frames(30)
	check("both locks let go, and the gate isn't locked any more", m.director.stage == 3 and not h.route(her(35, 22, 30), her(-256, 10, 60)).is_empty())
	m.queue_free()
	await frames(5)
	m = await _mission({"checkpoint": snap})
	await frames(30)
	check("back at the checkpoint there's power, and the gate is shut", level.wires.is_on("reactor") and not level.wires.is_on("lock_1") and m.director.stage == 2)
	check("they're in there, and so is their map", level.space.halls.has(f.global_position) and level.space.halls.known.size() >= 1)
	m.queue_free()
	await frames(5)


## The last of it: what waits at the dock.
## Somewhere with weight, four storeys up in the middle of nowhere, and the way there.
func _decks() -> void:
	await clear()
	var d := LevelData.blank(24, 20, 6, "~")
	for x in 24:
		for y in 20:
			d.set_ch(x, y, 0, "~")
	for y in range(5, 14):
		for x in range(5, 18):
			d.set_ch(x, y, 4, "#" if x in [5, 17] or y in [5, 13] else ".")
	d.set_ch(6, 9, 4, "S")
	for y in [7, 8]:
		d.set_ch(11, y, 4, "b")
	d.meta = {"mode": "arena", "name": "Aboard", "id": "aboard", "roof_default": false, "walls": [{"rect": [5, 5, 17, 13], "theme": "try_here", "storey": 4}, {"rect": [5, 5, 17, 13], "theme": "try_not", "storey": 1}],
		"props": [{"prop": "try_frame", "pos": [90, 20, 60], "yaw": 0}, {"dock": 12, "pos": [90, 20, 30], "wire": "docked", "inside": [45.0, 18.0, 28.5], "facing": 90.0}],
		"space": {"radius": 300, "middle": [30, 0, 30], "dust": 0.0, "weight": [[[34.5, 20, 28.5], [39, 8, 27], {"ambient": "#ff0000", "energy": 0.5}]], "weightless": [[[22.5, 20, 34.5], [6, 8, 6]]]}}
	check("only the storeys with something on them count (%s)" % [d.used()], d.used() == [4])
	var mesher := LevelMesher.new(d)
	check("walls can have a look of their own on one storey", mesher._walls[mesher._wall_at[(4 * d.height + 5) * d.width + 5]] == "try_here" and mesher._walls[mesher._wall_at[(1 * d.height + 5) * d.width + 5]] == "try_not" and mesher._wall_at[(2 * d.height + 5) * d.width + 5] == 0)
	level = GridLevel.create(d)
	add_child(level)
	hand = Pilot.new()
	p = ForgePlayer.new()
	p.setup(TestKit.hero(), hand, true)
	p.position = Vector3(90, 20, 66)
	add_child(p)
	f = level.vehicles[0] as Exoframe
	await frames(4)
	var way := level.find_path(Vector3(28.5, 18.1, 22.5), Vector3(40.5, 18.1, 22.5))
	check("the way leads round what stands about, not through it", way.size() > 2 and not Array(way).any(func(x: Vector3) -> bool: return d.ch(floori(x.x / 3.0), floori(x.z / 3.0), 4) == "b"))
	f.interact(p)
	await frames(10)
	check("out here nothing has any weight", p.ride.on == f and not Space.on_deck(f.global_position))
	f.global_position = Vector3(91, 20, 38)
	f.velocity = Vector3.ZERO
	check("the airlock takes them in", await until(600, func() -> bool: return p.ride.on == null and p.global_position.distance_to(Vector3(45, 18, 28.5)) < 2.0))
	await frames(60)
	check("on their feet, looking where they should", p.is_on_floor() and not p.afloat.on and absf(wrapf(p.yaw - PI * 0.5, -PI, PI)) < 0.1)
	check("and then it's done", await until(120, func() -> bool: return level.wires.is_on("docked")))
	check("their pod stays outside", f.driver() == null and f.global_position.distance_to(p.global_position) > 20.0)
	hand.held = ["jump"]
	await frames(6)
	hand.stop()
	check("what goes up comes down again", await until(120, func() -> bool: return p.is_on_floor()))
	p.global_position = Vector3(22.5, 18.6, 34.5)
	hand.held = ["jump"]
	check("but not in a shaft without weight", await until(60, func() -> bool: return p.afloat.on) and not Space.on_deck(p.global_position))
	hand.stop()
	check("there's nothing to be hurt by where they came out of it", p.hp == p.max_hp)
	var two := LevelData.blank(12, 7, 4, "~")
	for x in 12:
		for y in 7:
			two.set_ch(x, y, 0, "~")
			for storey: int in [1, 3]:
				if x in range(1, 11) and y in range(1, 6) and (x != 6 or y != 3):
					two.set_ch(x, y, storey, ".")
	two.set_ch(10, 3, 3, "X")
	two.set_ch(1, 1, 1, "S")
	two.meta = {"mode": "mission", "name": "Two decks", "objectives": [{"type": "switch", "wire": "docked"}, {"type": "reach"}],
		"props": [{"dock": 12, "pos": [60, 6, 10], "wire": "docked", "inside": [7.5, 4.5, 10.5], "facing": 90.0}], "space": {"weight": true, "weightless": [[[19.5, 10.0, 10.5], [2.8, 12.0, 2.8]]]}}
	var report := LevelReport.make(two)
	check("the report walks from the airlock, and through the shaft (%.0f m)" % report.metres, report.route[0] == Vector3i(2, 3, 1) and report.route[-1] == Vector3i(10, 3, 3) and not LevelReport.text(report).contains("can't be reached"))
	two.meta.space.erase("weightless")
	check("with its weight it's a hole nobody gets up", LevelReport.text(LevelReport.make(two)).contains("can't be reached"))


## On foot through the crew's decks: cards, doors, what opens when, the shaft up, and who waits at the top.
func _aboard() -> void:
	if TestKit.lacks("the freighter's decks", {"levels": [LEVEL], "hulls": ["freighter"], "enemies": ["wreck_keeper", "steward", "duty_officer"]}):
		return
	var m := await _mission()
	var boss: Enemy = null
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		if e.kind == "duty_officer":
			boss = e
		else:
			e.queue_free()
	check("there's a staff on board, and somebody on the bridge", boss != null and boss.plates.size() == 4)
	f.global_position = her(35, 22, 44)
	f.velocity = Vector3.ZERO
	await until(120, func() -> bool: return m.director.stage >= 1)
	for w: String in ["cell_1", "cell_2", "lock_1", "lock_2", "dock_free"]:
		level.wires.turn(w, true)
		await frames(20)
	f.global_position = her(-272, 10, 60)
	f.velocity = Vector3.ZERO
	check("docking is the third part of it", await until(600, func() -> bool: return m.director.stage == 5 and p.is_on_floor()))
	await frames(20)
	check("with a checkpoint, where they stand now", not m.checkpoint.is_empty() and (m.checkpoint.player.pos as Vector3).distance_to(p.global_position) < 4.0)
	var snap := m.checkpoint.duplicate(true)
	m.way.look()
	check("and somewhere to go that isn't in space", m.way.goals.size() > 0 and Space.on_deck(m.way.goals[0].pos))
	var at := func(x: int, y: int, s: int) -> Vector3: return LevelData.cell_center(x, y, s) + Vector3.UP * 0.1
	var can := func(a: Vector3, b: Vector3) -> bool:
		var way := level.find_path(a, b, BotBrain.WAYS)
		return way.size() > 0 and way[-1].distance_to(b) < 1.5
	var lock: Vector3 = at.call(28, 28, 2)
	check("the captain's card can be reached from the airlock", can.call(lock, at.call(4, 35, 3)))
	check("the crew can't, before that", not can.call(lock, at.call(30, 8, 2)))
	check("nor can the garden", not can.call(lock, at.call(8, 26, 2)))
	# what a key does, as if they'd walked up with it
	for d: Door in get_tree().get_nodes_in_group("door"):
		if d.lock_color == "red":
			p.global_position = d.global_position + Vector3(-1.4, 0.1, 0)
	p.keys["red"] = true
	check("the card opens the berths", await until(120, func() -> bool: return m.director.stage == 6))
	p.global_position = at.call(30, 8, 2)
	check("eighty people, asleep", await until(120, func() -> bool: return m.director.stage == 7))
	await frames(10)
	check("with that the garden opens, and the way down to C deck", can.call(lock, at.call(27, 23, 1)))
	check("the officers' side is still locked", not can.call(lock, at.call(21, 20, 3)))
	for d: Door in get_tree().get_nodes_in_group("door"):
		if d.lock_color == "blue":
			p.global_position = d.global_position + Vector3(-1.4, 0.1, 0)
	p.keys["blue"] = true
	check("the blue card opens it", await until(120, func() -> bool: return m.director.stage == 8))
	p.global_position = at.call(28, 41, 3)
	await until(120, func() -> bool: return m.director.stage == 9)
	p.global_position = Vector3(100.5, 15.0, 124.5)
	await frames(6)
	hand.held = ["jump"]
	check("in the drop shaft they float, and up they go", await until(1500, func() -> bool:
		p.hp = p.max_hp
		return p.global_position.y > 100.0) and p.afloat.on)
	check("to the very top", await until(900, func() -> bool: return p.global_position.y > 126.2))
	hand.stop()
	p.global_position = at.call(38, 41, 28)
	check("a hundred metres up there's a floor again", await until(180, func() -> bool: return m.director.stage == 10 and p.is_on_floor()))
	p.global_position = at.call(34, 33, 28)
	await frames(30)
	check("the bridge doors shut behind them", level.areas.sealed("bridge"))
	for i in 80:
		if not is_instance_valid(boss) or not boss.is_alive():
			break
		p.hp = p.max_hp
		if boss.plates_left() > 0:
			boss.lose_plate(boss.plates_left() - 1)
		else:
			boss.take_damage({"amount": 300.0, "point": boss.global_position + Vector3.UP, "dir": Vector3.FORWARD, "kind": "energy"})
		await frames(12)
	check("the Duty Officer can be relieved", not is_instance_valid(boss) or not boss.is_alive())
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		e.queue_free()
	check("then there's the helm", await until(120, func() -> bool: return m.director.stage == 11))
	p.global_position = at.call(34, 10, 28)
	await frames(4)
	(m.director.objectives.filter(func(o: ObjectiveBase) -> bool: return str(o.def.id) == "wake")[0] as ObjectiveBase).complete()
	check("and with everybody awake it's done", await until(60, func() -> bool: return m.director.finished))
	m.queue_free()
	await frames(5)
	m = await _mission({"checkpoint": snap})
	await frames(20)
	check("from the checkpoint they begin on their feet, on deck, with nobody back in a pod", m.director.stage == 5 and p.ride.on == null and not p.afloat.on and p.is_on_floor() and Space.on_deck(p.global_position))
	m.queue_free()
	await frames(5)


func _end() -> void:
	if TestKit.lacks("the freighter's dock", {"levels": [LEVEL], "hulls": ["freighter"], "enemies": ["wreck_keeper"]}):
		return
	var m := await _mission()
	var boss: SpaceKeeper = null
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is SpaceKeeper:
			boss = e
		else:
			e.queue_free()
	f.global_position = her(35, 22, 44)
	f.velocity = Vector3.ZERO
	await until(120, func() -> bool: return m.director.stage >= 1)
	for w: String in ["cell_1", "cell_2"]:
		level.wires.turn(w, true)
	await frames(20)
	for w: String in ["lock_1", "lock_2"]:
		level.wires.turn(w, true)
	await frames(20)
	check("the Custodian waits, asleep, with four plates", boss != null and boss.dormant and boss.shell.size() == 4 and m.director.stage == 3)
	for e in get_tree().get_nodes_in_group("space_foe"):
		if e != boss:
			e.queue_free()
	f.global_position = her(-244, 10, 60)
	f.velocity = Vector3.ZERO
	check("it wakes when they come in", await until(240, func() -> bool:
		f.hp = f.max_hp()
		return not boss.dormant and boss.state == "chase"))
	var snap := m.checkpoint.duplicate(true)
	for t: TearOff in boss.shell.duplicate():
		t.torn(null)
	await frames(10)
	for i in 60:
		if not is_instance_valid(boss) or boss.state == "dead":
			break
		f.hp = f.max_hp()
		boss.take_damage({"amount": 300.0, "point": boss.global_position, "dir": Vector3.FORWARD, "kind": "energy"})
		await frames(10)
	await frames(30)
	check("with it gone the airlock is free", level.wires.is_on("dock_free") and m.director.stage == 4)
	f.global_position = her(-272, 10, 60)
	f.velocity = Vector3.ZERO
	check("and docking takes them aboard, on their feet", await until(600, func() -> bool:
		f.hp = f.max_hp()
		return m.director.stage == 5 and p.ride.on == null))
	m.queue_free()
	await frames(5)
	m = await _mission({"checkpoint": snap})
	await frames(20)
	var again := get_tree().get_nodes_in_group("space_foe").filter(func(e: Node) -> bool: return e is SpaceKeeper)
	check("back at the checkpoint it's all there again", again.size() == 1 and (again[0] as SpaceKeeper).shell.size() == 4 and (again[0] as SpaceKeeper).hp > 1000.0 * Difficulty.of("foe_hp"))
	m.queue_free()
	await frames(5)
