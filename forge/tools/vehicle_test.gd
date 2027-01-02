extends Node3D
## Scripted checks for vehicles (BERT-FORGE §4.14): getting in and out, driving, hills and water, who gets run over, what
## shots do to it, checkpoints, where they stand on a map, and bots at the wheel.
##   godot --path . res://forge/tools/vehicle_test.tscn [-- --only=seats,drive,land,hurt,keep,maps,view,sample,bots,friends]

## Two of our own, so that this runs in a game that has none.
const TRIES := {
	"try_car": {"name": "Try car", "hp": 400.0, "color": "#c04a4a", "top": 30.0, "back": 7.0, "accel": 12.0, "brake": 22.0, "steer": 32.0, "corner": 12.0, "bite": 9.0, "rough": 0.7, "wade": 0.7,
		"weight": 1.0, "lean": -0.05, "roll": [0.6, 4.0], "hull": [[[0, 0.65, 0], [1.9, 0.8, 4.2]], [[0, 1.4, -0.2], [1.5, 0.7, 1.9]]], "glass": 1.05,
		"wheels": [{"at": [0.8, 0.36, 1.3], "r": 0.36, "steers": true}, {"at": [-0.8, 0.36, 1.3], "r": 0.36, "steers": true}, {"at": [0.8, 0.36, -1.3], "r": 0.36}, {"at": [-0.8, 0.36, -1.3], "r": 0.36}],
		"seats": [{"at": [0.4, 0.6, 0.0], "eye": [0.4, 1.4, 0.3], "drives": true}, {"at": [-0.4, 0.6, 0.0], "eye": [-0.4, 1.4, 0.3], "shoots": true}],
		"camera": [6.5, 1.9], "sound": "engine_car", "boom": {"radius": 6.0, "damage": 80.0, "riders": 70.0}, "common": 50},
	"try_bike": {"name": "Try bike", "hp": 200.0, "color": "#4a6ac0", "closed": false, "top": 32.0, "accel": 14.0, "brake": 24.0, "steer": 34.0, "corner": 13.0, "rough": 0.9, "wade": 0.5, "weight": 0.3, "lean": 0.7,
		"roll": [0.36, 2.0], "hull": [[[0, 0.5, 0], [0.4, 0.7, 1.9]]], "wheels": [{"at": [0, 0.34, 0.7], "r": 0.34, "steers": true}, {"at": [0, 0.34, -0.7], "r": 0.34}],
		"seats": [{"at": [0, 0.85, -0.2], "eye": [0, 1.5, 0.1], "pose": "ride", "drives": true, "open": true}, {"at": [0, 0.92, -0.62], "eye": [0, 1.6, -0.5], "pose": "ride", "shoots": true, "open": true}], "common": 50},
}

class Keys_:
	extends ActorBrain
	var move := Vector2.ZERO
	var on := {}
	var look := Vector2.ZERO

	func think(input: ActorInput, _real: float) -> void:
		for b in ActorInput.BUTTONS:
			input.set_held(b, on.get(b, false) == true)
		input.move = move
		input.look = look
		input.commit()


var results := []
var level: GridLevel


func _ready() -> void:
	Registry.add_vehicles(TRIES)
	var only := str(Game.args.get("only", "")).split(",", false)
	for part: Array in [["seats", _seats], ["drive", _drive], ["land", _land], ["hurt", _hurt], ["keep", _keep], ["maps", _maps], ["view", _view], ["sample", _sample], ["bots", _bots], ["friends", _friends]]:
		if only.is_empty() or only.has(part[0]):
			await (part[1] as Callable).call()
	Engine.time_scale = 1.0
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("vehicle test: %d checks, %d failed" % [results.size(), fails])
	get_tree().quit(1 if fails > 0 else 0)


func check(what: String, ok: bool) -> void:
	results.append([what, ok])
	print(("PASS  " if ok else "FAIL  ") + what)


## What only a picture shows: a run without a screen has nothing to say about it.
func seen(what: String, ok: bool) -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP  " + what + ": there's no picture")
	else:
		check(what, ok)


## So many sixtieths of a second, however often the game counts.
func frames(n: int) -> void:
	for i in n * Engine.physics_ticks_per_second / 60:
		await get_tree().physics_frame


## An open field, 90 x 40 cells, with a wall across its far end; `more` is put on it like props.
func field(more: Array, land := {}, change := Callable()) -> void:
	await clear()
	var d := LevelData.blank(90, 40, 1, "~")
	for y in 40:
		for x in 90:
			d.set_ch(x, y, 0, "#" if x == 86 else ",")
	d.set_ch(2, 2, 0, "S")
	d.meta = {"mode": "arena", "name": "Field", "ground": true, "roof_default": false, "props": more}
	if not land.is_empty():
		d.meta["land"] = land
	if change.is_valid():
		change.call(d)
	level = GridLevel.create(d)
	add_child(level)
	await frames(30)


func clear() -> void:
	for p in get_children():
		p.queue_free()
	level = null
	await frames(3)


func somebody(at: Vector3, team := 1, ours := false) -> ForgePlayer:
	var p := ForgePlayer.new()
	p.setup(TestKit.hero(), Keys_.new(), ours)
	p.team = team
	p.position = at + Vector3.UP * LevelData.rise(at.x, at.z)
	add_child(p)
	return p


func keys(p: ForgePlayer) -> Keys_:
	return p.brain


# ------------------------------------------------------------------ the parts

func _seats() -> void:
	await field([{"prop": "try_car", "pos": [30, 0, 60], "yaw": -90}, {"prop": "try_bike", "pos": [30, 0, 80], "yaw": 0}])
	var v := level.vehicles[0]
	check("a level's vehicles stand on their wheels (%.2f)" % v.global_position.y, level.vehicles.size() == 2 and v.is_on_floor() and absf(v.global_position.y) < 0.2 and Vehicle.problems("try_car").is_empty())
	var a := somebody(Vector3(30, 0.1, 57), 1, true)
	var b := somebody(Vector3(31, 0.1, 57))
	var c := somebody(Vector3(32, 0.1, 57))
	var foe := somebody(Vector3(28, 0.1, 57), 2)
	await frames(5)
	check("it says what they'd do", v.interact_prompt(a).contains(v.title()))
	var walked := a.camera_mode
	v.interact(a)
	await frames(3)
	check("the first gets the wheel, and sits in it", a.ride.on == v and a.ride.drives() and v.driver() == a and a.global_position.distance_to(v.global_position) < 1.2)
	check("and looks at it from outside", a.camera_mode == "tp" and a.tp_cam.boom > 5.0)
	check("nobody shoots and steers at once", a.ride.skip().has(v.hull) and not a.ride.shoots() and a.hands_busy())
	check("an enemy doesn't get in beside them", v.free_seat(foe) == -1 and v.interact_prompt(foe) == "")
	v.interact(b)
	await frames(2)
	check("a friend gets the other seat, with their hands free", b.ride.on == v and b.ride.shoots() and not b.ride.drives())
	v.interact(c)
	check("and then it's full", c.ride.on == null and v.interact_prompt(c) == "")
	keys(b).on["jump"] = true
	await frames(3)
	check("who sits beside the driver doesn't take the wheel from them", v.driver() == a)
	keys(b).on.clear()
	keys(a).on["interact"] = true
	await frames(3)
	keys(a).on.clear()
	await frames(20)
	check("the key that got them in gets them out, on their feet beside it", a.ride.on == null and v.rider(0) == null and a.is_on_floor() and a.global_position.distance_to(v.global_position) < 3.5 and a.global_position.distance_to(v.global_position) > 1.2)
	check("with the view they had", a.camera_mode == walked and is_equal_approx(a.head.position.y, ForgePlayer.HEAD_STAND))
	keys(b).on["jump"] = true
	await frames(3)
	keys(b).on.clear()
	check("now the other one can slide over", v.driver() == b and b.ride.drives())
	b.ride.leave()
	var bike := level.vehicles[1]
	bike.interact(c)
	await frames(3)
	check("on a bike they sit astride, and in the open", c.ride.stance() == "ride" and not c.ride.covered())
	c.take_damage({"amount": 9999.0, "kind": "bullet", "source": foe, "point": c.global_position, "dir": Vector3.FORWARD})
	await frames(3)
	check("whoever dies on it lets go of it", c.ride.on == null and bike.driver() == null)


func _drive() -> void:
	await field([{"prop": "try_car", "pos": [20, 0, 60], "yaw": -90}])
	var v := level.vehicles[0]
	var p := somebody(Vector3(20, 0.1, 57), 1, true)
	await frames(5)
	v.interact(p)
	keys(p).move = Vector2(0, -1)
	await frames(60 * 3)
	var fast := v.speed
	check("it goes where its nose points (%.0f m/s)" % fast, fast > 14.0 and fast < 31.0 and absf(v.global_position.z - 60.0) < 1.0 and v.global_position.x > 40.0)
	check("and takes them along", p.global_position.distance_to(v.global_position) < 1.6 and p.velocity.length() > 10.0)
	keys(p).move = Vector2(1, -1)
	await frames(40)
	check("right is right (%.2f)" % v.heading, wrapf(v.heading + PI / 2.0, -PI, PI) < -0.12 and v.global_position.z > 60.0)
	keys(p).move = Vector2(-1, -1)
	await frames(40)
	var was := v.heading
	await frames(40)
	check("and left is left", wrapf(v.heading - was, -PI, PI) > 0.12)
	keys(p).move = Vector2(0, 1)
	var at := v.global_position
	for i in 200:
		await frames(1)
		if v.speed < 0.3:
			break
	check("it brakes (%.0f m)" % at.distance_to(v.global_position), v.speed < 0.5 and at.distance_to(v.global_position) < 26.0)
	await frames(50)
	check("and then goes backwards, but not fast (%.1f)" % v.speed, v.speed < -2.0 and v.speed > -8.0)
	v.place(Vector3(100, 0.2, 60), -PI / 2.0)
	keys(p).move = Vector2(0, -1)
	await frames(100)
	keys(p).move = Vector2(1, 0)
	keys(p).on["jump"] = true
	var most := 0.0
	var turned := v.heading
	for i in 40:
		await frames(1)
		most = maxf(most, absf(v.slip))
	check("the handbrake lets it slide round a bend (%.1f m/s sideways, %.1f round)" % [most, absf(wrapf(v.heading - turned, -PI, PI))], most > 2.5)
	keys(p).on.clear()
	await _steering(v, p)
	v.place(Vector3(205, 0.2, 60), -PI / 2.0)
	keys(p).move = Vector2(0, -1)
	var before := v.hp
	await frames(60 * 4)
	check("a wall stops it, and that costs it something (%.0f of %.0f)" % [v.hp, before], v.global_position.x < 86 * 3.0 and v.hp < before - 5.0 and not v.wrecked and v.speed < 3.0)
	keys(p).move = Vector2.ZERO
	v.place(Vector3(60, 0.2, 60), -PI / 2.0)
	v.speed = 0.0
	keys(p).move = Vector2(0, -1)
	await frames(110)
	keys(p).move = Vector2.ZERO
	var quick := v.velocity.length()
	var hp := p.hp
	p.ride.leave()
	await frames(3)
	check("getting out at %.0f m/s hurts, and it rolls on" % quick, p.hp < hp and p.velocity.length() > 4.0 and v.velocity.length() > 5.0)
	for i in 60 * 9:
		await frames(1)
		if not v.is_physics_processing():
			break
	check("until it stands, and then costs nothing", not v.is_physics_processing())


## The keys know only all or nothing, so it's up to the vehicle to come in gently and to stop turning when they're let go.
func _steering(v: Vehicle, p: ForgePlayer) -> void:
	var turns := func() -> float: return absf(v.turned) * Engine.physics_ticks_per_second
	v.place(Vector3(40, 0.2, 40), -PI / 2.0)
	keys(p).move = Vector2(0, -1)
	await frames(10)
	v.velocity = v.forward() * 24.0
	keys(p).move = Vector2(1, -0.8)
	await frames(3)
	var first: float = turns.call()
	await frames(37)
	var full: float = turns.call()
	check("at speed it comes round by and by, not all at once (%.2f, then %.2f a second)" % [first, full], full > 0.3 and first < full * 0.45)
	keys(p).move = Vector2(0, -0.8)
	await frames(9)
	check("and goes straight on as soon as the key is let go (%.3f)" % turns.call(), turns.call() < full * 0.05)
	v.place(Vector3(40, 0.2, 40), -PI / 2.0)
	v.velocity = v.forward() * 24.0
	v.speed = 24.0
	keys(p).move = Vector2(1, -0.8)
	await frames(6)
	keys(p).move = Vector2(0, -0.8)
	await frames(30)
	var tap := rad_to_deg(absf(wrapf(v.heading + PI / 2.0, -PI, PI)))
	check("a tap on it is a small correction (%.1f degrees)" % tap, tap > 0.2 and tap < 2.0)
	keys(p).move = Vector2.ZERO


func _land() -> void:
	await field([{"prop": "try_car", "pos": [15, 0, 60], "yaw": -90}, {"prop": "try_bike", "pos": [15, 0, 30], "yaw": -90}],
		{"seed": 3, "rough": [0.0, 20.0], "shapes": [{"kind": "hill", "at": [40, 20], "r": 18, "up": 12}], "looks": ["grass"], "roads": [{"line": [[2, 10], [80, 10]], "wide": 3, "look": "asphalt"}]},
		func(d: LevelData) -> void:
			for y in range(28, 36):
				for x in range(60, 74):
					d.set_ch(x, y, 0, "/"))
	var v := level.vehicles[0]
	var p := somebody(Vector3(15, 0.1, 57), 1, true)
	await frames(5)
	v.interact(p)
	keys(p).move = Vector2(0, -1)
	var top := 0.0
	var tilt := 0.0
	var under := 0.0
	for i in 60 * 7:
		await frames(1)
		top = maxf(top, v.global_position.y)
		tilt = maxf(tilt, v.global_basis.get_euler().x)
		under = minf(under, v.global_position.y - LevelData.rise(v.global_position.x, v.global_position.z))
		if v.global_position.x > 150.0:
			break
	check("it climbs a hill (%.1f m up), lying the way the ground does (%.2f)" % [top, tilt], top > 6.0 and tilt > 0.1)
	check("and doesn't sink into it (%.2f)" % under, under > -0.5)
	var bike := level.vehicles[1]
	check("a road is quicker than a field", float(bike.ground().pace) == 1.0 and float(v.ground().pace) < 1.0)
	p.ride.leave()
	bike.place(Vector3(20, 0.2, 30), -PI / 2.0)
	bike.interact(p)
	await frames(5)
	bike.velocity = bike.forward() * 12.0
	keys(p).move = Vector2(1, -0.6)
	await frames(40)
	var eye := p.tp_cam.global_position - bike.global_position
	check("a bike lies into the bend, and the camera behind it stays upright (%.2f, %.2f)" % [bike._lean, Vector2(eye.x, eye.z).length()], bike._lean < -0.3 and Vector2(eye.x, eye.z).length() < 0.25 and p.ride.tilt() == 0.0)
	p.toggle_view()
	await frames(3)
	check("from the seat the picture tilts with it (%.2f)" % p.ride.tilt(), p.camera_mode == "fp" and p.ride.tilt() < -0.1)
	p.toggle_view()
	keys(p).move = Vector2.ZERO
	p.ride.leave()
	check("and on foot it's the old camera again", p.tp_cam.rides == Vector3.INF)
	v.place(Vector3(170, 0.4, 96), -PI / 2.0)
	v.interact(p)
	keys(p).move = Vector2(0, -1)
	await frames(60 * 6)
	check("deep water is the end of the way, and nobody stays in it", v.global_position.x < 74 * 3.0 and p.ride.on == null and p.swim.active)
	keys(p).move = Vector2.ZERO


## Numbers that aren't any more: handed on to the physics engine they'd stop the game for good.
func _nonsense(v: Vehicle, p: ForgePlayer) -> void:
	for what: String in ["velocity", "heading", "global_position"]:
		var was := v.global_position
		var broken: Variant = NAN
		v.set(what, broken if what == "heading" else Vector3(NAN, 0, 0))
		await frames(3)
		check("a %s that isn't a number is put right" % what, v.velocity.is_finite() and is_finite(v.heading) and v.global_position.distance_to(was) < 1.0 and is_finite(p.yaw) and p.global_position.is_finite() and p.ride.on == v)


func _hurt() -> void:
	await field([{"prop": "try_car", "pos": [30, 0, 60], "yaw": -90}, {"prop": "try_bike", "pos": [30, 0, 90], "yaw": -90}])
	var v := level.vehicles[0]
	var a := somebody(Vector3(30, 0.1, 57), 1, true)
	var foe := somebody(Vector3(60, 0.1, 60), 2)
	var mate := somebody(Vector3(75, 0.1, 60), 1)
	await frames(5)
	v.interact(a)
	await _nonsense(v, a)
	keys(a).move = Vector2(0, -1)
	var hp := foe.hp
	for i in 60 * 5:
		await frames(1)
		if v.global_position.x > 90.0:
			break
	check("an enemy in its way is run over", foe.hp < hp - 20.0 or foe.dead)
	check("a friend only gets out of the way", is_equal_approx(mate.hp, mate.max_hp) and not mate.dead)
	check("and those in it aren't hurt by it", is_equal_approx(a.hp, a.max_hp))
	keys(a).move = Vector2.ZERO
	v.place(Vector3(30, 0.2, 60), -PI / 2.0)
	await frames(10)
	if not foe.dead:
		foe.take_damage({"amount": 9999.0, "kind": "bullet", "source": a, "point": foe.global_position, "dir": Vector3.FORWARD})
	foe = somebody(Vector3(30, 0.1, 48), 2)
	await frames(5)
	var space := get_world_3d().direct_space_state
	var shoot := func(y: float, x := 30.0) -> Dictionary:
		var from := Vector3(x, y, 50)
		var hit := Combat.ray(space, from, from + Vector3.BACK * 30.0, [foe], Layers.SHOT_MASK)
		if hit.is_empty():
			return {}
		var what := Combat.damageable_of(hit.collider)
		return {"what": what, "r": Combat.apply(what, {"amount": 20.0, "kind": "bullet", "source": foe, "point": hit.position, "dir": Vector3.BACK}) if what else {}}
	var left := v.hp
	hp = a.hp
	var r: Dictionary = shoot.call(0.6)
	check("a shot at the door is the car's (%s, %.0f of %.0f)" % [r.get("what"), v.hp, left], r.get("what") == v and is_equal_approx(v.hp, left - 20.0) and is_equal_approx(a.hp, hp))
	r = shoot.call(1.35)
	check("one through the window is the driver's (%s, %.0f of %.0f)" % [r.get("what"), a.hp, hp], r.get("what") == v and a.hp < hp and v.hp > left - 30.0)
	left = v.hp
	Combat.apply(v, {"amount": 50.0, "kind": "bullet", "source": a, "point": v.global_position, "dir": Vector3.BACK})
	check("their own don't count", is_equal_approx(v.hp, left))
	hp = a.hp
	Combat.blast(self, v.global_position + Vector3(0, 0.5, -3.0), 6.0, 60.0, foe)
	check("a blast is the car's more than theirs", v.hp < left - 20.0 and a.hp > hp - 30.0)
	v.hp = v.max_hp() * 0.3
	v._wake()
	check("then it says how bad it is", VehicleView.state(v)[0] != "" and VehicleView.state(v)[0] != VehicleView.state(level.vehicles[1])[0])
	var by := somebody(v.global_position + Vector3(0, 0, 4.0), 1)
	await frames(3)
	hp = a.hp
	v.hp = v.max_hp() * 0.05
	for i in 60 * 8:
		await frames(1)
		if v.wrecked:
			break
	check("one that burns blows up", v.wrecked and v.driver() == null)
	await frames(3)
	check("with who's in it (%.0f of %.0f) and who's near it (%.0f)" % [a.hp, hp, by.hp], a.hp < hp and by.hp < by.max_hp)
	check("and nobody drives a wreck", v.interact_prompt(by) == "" and v.free_seat(by) == -1)


func _keep() -> void:
	await field([{"prop": "try_car", "pos": [30, 0, 60], "yaw": -90}, {"prop": "try_bike", "pos": [30, 0, 90], "yaw": -90}])
	var v := level.vehicles[0]
	v.place(Vector3(50, 0.1, 70), 0.4)
	v.hp = 123.0
	await frames(10)
	var kept: Dictionary = JSON.parse_string(JSON.stringify(v.save_state()))
	v.place(Vector3(80, 0.1, 40), 2.0)
	v.explode()
	await frames(3)
	v.load_state(kept)
	await frames(10)
	check("a checkpoint puts it back where it was, and as good as it was", v.global_position.distance_to(Vector3(50, 0, 70)) < 0.6 and absf(v.heading - 0.4) < 0.05 and is_equal_approx(v.hp, 123.0) and not v.wrecked)
	var p := somebody(Vector3(50, 0.1, 66), 1, true)
	await frames(3)
	v.interact(p)
	p.respawn(Vector3(10, 0.1, 10), 0.0)
	await frames(3)
	check("and whoever starts again there isn't in it", p.ride.on == null and p.global_position.distance_to(Vector3(10, 0, 10)) < 2.0)
	var told := v.net_state()
	level.vehicles[1].net_load(told.merged({"in": []}, true))
	check("another machine hears where it is and how it is", (level.vehicles[1]._net.get("t", Transform3D()) as Transform3D).origin.distance_to(v.global_position) < 0.1 and level.vehicles[1].hp < level.vehicles[1].max_hp())


## Where they stand on a map, and the way from there.
func _maps() -> void:
	var d := LevelData.blank(60, 60, 1, "~")
	for y in 60:
		for x in 60:
			d.set_ch(x, y, 0, "=" if x in [0, 59] or y in [0, 59] or x == 30 and y != 10 else ",")
	for y in range(40, 50):                       # a yard without a gate
		for x in range(40, 50):
			d.set_ch(x, y, 0, "#" if x in [40, 49] or y in [40, 49] else ",")
	d.meta = {"mode": "arena", "name": "Two fields", "ground": true, "props": [], "areas": [{"id": "yard", "name": "Yard", "rect": [40, 40, 49, 49]}]}
	var m := DriveMap.new(d)
	check("a map knows where wheels go", m.can(5, 5) and not m.can(30, 20) and m.gets_away(5, 5) and m.can(44, 44) and not m.gets_away(44, 44))
	var way := m.way(Vector3(15, 0, 150), Vector3(150, 0, 150))
	var through := false
	for at in way:
		through = through or at.distance_to(LevelData.cell_center(30, 10, 0)) < 0.1
	check("and finds the only gap in a wall", through and way[way.size() - 1].distance_to(Vector3(150, 0, 150)) < 4.0)
	Wilds.park(d, 5, 8)
	var parked: Array = (d.meta.props as Array).filter(func(p: Dictionary) -> bool: return Registry.vehicles.has(p.prop))
	check("vehicles are left where they can get away (%d)" % parked.size(), parked.size() >= 6 and DriveMap.problems(d).is_empty())
	var same := d.duplicate_data()
	same.meta["props"] = []
	Wilds.park(same, 5, 8)
	check("and the same ones for the same number", JSON.stringify(same.meta.props) == JSON.stringify(d.meta.props))
	d.meta.props = [{"prop": "try_car", "pos": [44.5 * 3, 0, 44.5 * 3], "yaw": 0}]
	check("the level check knows one that's shut in", LevelValidator.check(d).any(func(i: Dictionary) -> bool: return str(i.text).contains("Try car")))
	check("the editor has them among its things", EditorCatalog.entries().any(func(e: Dictionary) -> bool: return JSON.stringify(e).contains("\"try_car\"")))


func _view() -> void:
	await field([{"prop": "try_car", "pos": [30, 0, 60], "yaw": -90}])
	var v := level.vehicles[0]
	var p := somebody(Vector3(30, 0.1, 57), 1, true)
	var hud := HUD.new()
	add_child(hud)
	hud.bind(p)
	hud.set_mode("arena")
	await frames(4)
	check("on foot there's nothing about vehicles", not hud._wheels.visible and hud._ammo_box.visible)
	v.interact(p)
	await frames(4)
	check("the driver sees how fast it is instead of the ammunition", hud._wheels.visible and not hud._ammo_box.visible)
	v.put_in(1, p)
	await frames(4)
	check("who can shoot sees both", hud._wheels.visible and hud._ammo_box.visible and hud._wheels.position.y + VehicleView.SIZE.y < hud._ammo_box.position.y + 30.0)
	p.ride.leave()
	await frames(4)
	check("and out of it all is as before", not hud._wheels.visible and hud._ammo_box.visible)


func _sample() -> void:
	if TestKit.lacks("the sample's vehicles", {"vehicles": ["motorcycle", "sports_car", "diesel_truck"]}):
		return
	for id: String in ["motorcycle", "sports_car", "diesel_truck"]:
		var r := Registry.vehicle(id)
		check("%s: in both styles, wheels and all" % r.name, Vehicle.problems(id).is_empty() and AmericanoProp.has(id) and AmericanoProp.has(id + "_wheel")
			and FileAccess.file_exists(Registry.vox("props", id)) and FileAccess.file_exists(Registry.vox("props", id + "_wheel")))
	await field([{"prop": "motorcycle", "pos": [15, 0, 30], "yaw": -90}, {"prop": "sports_car", "pos": [15, 0, 50], "yaw": -90}, {"prop": "diesel_truck", "pos": [15, 0, 70], "yaw": -90}])
	var riders := []
	for v in level.vehicles:
		var p := somebody(v.global_position + Vector3(0, 0.1, 3.0))
		await frames(2)
		v.interact(p)
		keys(p).move = Vector2(0, -1)
		riders.append(p)
	await frames(60 * 4)
	var x := level.vehicles.map(func(v: Vehicle) -> float: return v.global_position.x)
	var truck := level.vehicles[2]
	var box := truck.room(0)
	var inside: VoxelCharacter = truck.riders[0].body_model
	check("nobody's head sticks out of the truck's roof", box.basis.determinant() > 0.1 and inside._kept_in and truck.to_local(box * Vector3.UP).y < 2.35)
	check("and nothing is cut off somebody in the open", truck.room(2).basis.determinant() == 0.0 and level.vehicles[0].room(0).basis.determinant() == 0.0)
	check("the truck is the slowest of them (%s)" % str(x.map(func(f: float) -> int: return int(f))), x[2] < x[0] - 8.0 and x[2] < x[1] - 8.0 and x[2] > 40.0)
	check("and takes the most", level.vehicles[2].hp > level.vehicles[1].hp and level.vehicles[1].hp > level.vehicles[0].hp and level.vehicles[2].riders.size() == 4)
	for v in level.vehicles:
		v.explode()
	await frames(5)
	check("all of them can be blown up", level.vehicles.all(func(v: Vehicle) -> bool: return v.wrecked and v.aboard().is_empty()))


func _bots() -> void:
	# a wall across the field with one gap in it, and what the bot wants is on the other side
	await field([{"prop": "try_car", "pos": [30, 0, 100], "yaw": -90}, {"prop": "try_bike", "pos": [60, 0, 100], "yaw": -90}], {}, func(d: LevelData) -> void:
		for y in 40:
			if y < 4 or y > 7:
				d.set_ch(44, y, 0, "#"))
	var p := somebody(Vector3(24, 0.1, 96))
	p.brain.queue_free()
	var b := Goes.new()
	b.to = Vector3(230, 0, 100)
	b.body = p
	p.brain = b
	p.add_child(b)
	p.weapons.give("fists")
	await frames(5)
	check("a bot with far to go takes what stands there", b.driver.toward(p, b.to) != b.to and b.driver.want == level.vehicles[0])
	check("and walks when it's near", b.driver.toward(p, p.global_position + Vector3(40, 0, 0)) == p.global_position + Vector3(40, 0, 0))
	var drove := false
	var most := 0
	for i in 60 * 40:
		await frames(1)
		drove = drove or p.ride.drives()
		most = maxi(most, b.driver._tries)
		if drove and p.ride.on == null:
			break
	check("it gets in and drives through the gap (%s, backed %d times)" % [level.vehicles[0].global_position.round(), most], drove and level.vehicles[0].global_position.x > 200.0)
	check("and gets out where it wanted to be (%.0f m)" % p.global_position.distance_to(b.to), p.ride.on == null and p.global_position.distance_to(b.to) < BotDriver.THERE + 12.0)
	# by numbers
	var v := level.vehicles[0]
	v.place(Vector3(30, 0.1, 100), -PI / 2.0)
	p.global_position = Vector3(30, 0.1, 97)
	await frames(5)
	b.enabled = false
	b.driver._skip.clear()
	b.driver.toward(p, b.to)
	check("nobody has to see it do that", b.driver.want == v and b.driver.board(p))
	p.set_away(true)
	v.set_away(true)
	check("then it isn't there to look at, and they stay in it", not v.visible and p.ride.on == v)
	var secs := 0.0
	while p.ride.on and secs < 60.0:
		b.driver.far(p, 0.25)
		secs += 0.25
	check("it takes about as long (%.0f s), and stands there for all to see" % secs, secs > 8.0 and secs < 40.0 and v.visible and not v.away and p.global_position.distance_to(b.to) < BotDriver.THERE + 12.0)
	p.set_away(false)
	await frames(20)
	check("on its feet again", p.is_on_floor() and v.is_on_floor())
	# one that burns
	v.interact(p)
	b.enabled = true
	b.driver.goal = Vector3(20, 0, 100)
	v.hp = v.max_hp() * 0.2
	await frames(60)
	check("out of one that's about to go up it gets", p.ride.on == null)
	# whom it was after can be gone altogether, not only out of sight: a copy of somebody (Decoy)
	v.hp = v.max_hp()
	v.place(Vector3(150, 0.1, 100), -PI / 2.0)
	p.global_position = Vector3(150, 0.1, 97)
	await frames(5)
	b.driver._skip.clear()
	v.interact(p)
	b.driver.goal = b.to
	b.driver._t = 0.0                          # it plans its way at once
	b.driver._hp = p.hp
	var copy := Node3D.new()
	level.entities.add_child(copy)
	b.target = copy
	b._seen_t = 1.0
	copy.free()
	await frames(240)
	check("somebody it was after has vanished: it drives on (%.0f m)" % (v.global_position.x - 150.0), v.global_position.x > 165.0)


## Companions go where the player goes, so they get in as well.
func _friends() -> void:
	var who := "test_other"                    # they can't be the same as the player: somebody with the same body
	Registry.characters = Registry.characters.merged({who: Registry.character(TestKit.hero())})
	await field([{"prop": "try_car", "pos": [30, 0, 60], "yaw": -90}])
	var v := level.vehicles[0]
	var me := somebody(Vector3(30, 0.1, 56), 0, true)
	Registry.companions = Registry.companions.merged({"test_friend": {"name": "Tester", "character": who, "near": 3.0, "hp": 90.0}}, true)
	var party := Party.new()
	add_child(party)
	party.setup(level, me)
	var c := party.join("test_friend", Vector3(24, 0, 54), 0.0, true)
	(c.brain as CompanionBrain).enabled = true
	await frames(40)
	v.interact(me)
	for i in 60 * 8:
		await frames(1)
		if c.ride.on:
			break
	check("a companion gets in beside the player", c.ride.on == v and me.ride.drives())
	keys(me).move = Vector2(0, -1)
	await frames(150)
	check("and comes along (%.0f m)" % (v.global_position.x - 30.0), v.global_position.x > 45.0 and c.global_position.distance_to(v.global_position) < 2.0)
	keys(me).move = Vector2.ZERO
	keys(me).on["jump"] = true
	await frames(180)
	keys(me).on["jump"] = false
	me.ride.leave()
	for i in 60 * 6:
		await frames(1)
		if c.ride.on == null:
			break
	await frames(60)
	check("and gets out when the player has", c.ride.on == null and c.is_on_floor() and c.global_position.distance_to(me.global_position) < 8.0)


class Goes:
	extends BotBrain
	var to := Vector3.INF

	func _choose_goal(p: ForgePlayer, _fighting: bool) -> Vector3:
		return to if BotDriver.flat(p.global_position, to) > 4.0 else Vector3.INF
