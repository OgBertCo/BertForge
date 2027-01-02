class_name Vehicle
extends CharacterBody3D
## Something to drive (BERT-FORGE §4.14): a row of the game's `vehicles` table. It's placed like a prop, by its id, and
## anybody can get in with the interact key. It has a way of driving of its own rather than a simulated suspension: it always
## stands on its wheels, turns the way its speed allows, and slides when it's asked to. Whoever drives is moved by Riding.
##
## Row keys, all lengths in metres and the front towards +z, as in a model:
##   name, hp, model ("size": metres per voxel) and/or a sculpt by that name, "<model>_wheel" for its wheels
##   top, back (m/s forwards and backwards), accel, brake (m/s²), steer (degrees), corner (m/s² sideways before it slides)
##   bite (how fast a slide ends), rough (share of its speed off the road), wade (water it can stand in), weight (1 = a car)
##   hull [[middle, size], ...] what shots hit, roll [radius, length] what rolls over the ground
##   glass: above this height, whoever sits behind it can be hit
##   room [middle, size]: what's inside of it. Nothing is drawn beyond that of whoever sits in there: no horns through the
##   roof
##   wheels [{at, r, steers}], seats [{at (where they sit), eye, pose "sit" | "ride" | "stand", drives, shoots, open}]
##   lean (radians into a bend), camera [distance, height], sound, horn, boom {radius, damage, riders, spares: true = its blast leaves out who was in it}, group (in the editor)
##   common (how often it is among those that Wilds.park leaves on a map), road (true: only by a road)
## Online the driver's machine says where it is, the host who sits in it and how much is left of it (PlayScene).

const FALL := 19.0                 # m/s²
const ROLL := 1.5                  # m/s² it loses by itself
const RAM := 4.5                   # m/s from which it hurts people
const CRASH := 7.0                 # m/s lost at once from which it hurts the vehicle
const SPIN := 1.75                # rad/s: quicker than this nobody steers it, however tight it could go
const SCRUB := 0.15               # how much of what the tyres hold in a bend comes off its speed
const SMOKES := 0.4                # share of its health from which it smokes
const BURNS := 0.16                # and from which it burns, until it goes up
const BURN := 0.035                # share of its health that costs, a second
const ASLEEP := 0.4                # seconds of standing still until it stops thinking
const REACH := 1.7                 # metres from its side that somebody can get in from

var id := ""
var row := {}
var hp := 1.0
var team := Combat.TEAM_NEUTRAL
var net_use := true
var level: GridLevel
var riders: Array = []             # one place each: a ForgePlayer or null
var wrecked := false
var away := false                  # played by numbers (FarPlay)

# --- what the driver wants (Riding)
var throttle := 0.0                # 1 on, -1 brakes and goes backwards
var steering := 0.0                # 1 right
var handbrake := false

var heading := 0.0                 # radians, 0 = -z
var turned := 0.0                  # how far it has turned in the last tick
var speed := 0.0                   # m/s along its heading
var slip := 0.0                    # m/s sideways
var art: Node3D                    # body and wheels; tilts and leans by itself
var hull: AnimatableBody3D

var _wheels: Array[Node3D] = []
var _spins: Array[Node3D] = []
var _turn := 0.0                   # where the front wheels are, -1..1
var _tilt := Basis.IDENTITY
var _lean := 0.0
var _rise := 0.0                   # m/s up it had on its last bit of ground
var _air := 0.0
var _still := 0.0
var _hit := {}                     # who has just been run over -> when
var _source: Node                  # who has done most lately
var _engine: AudioStreamPlayer3D
var _dust_t := 0.0
var _smoke_t := 0.0
var _skid_t := 0.0
var _beep_t := 0.0
var _horn_t := 0.0
var _look_t := 0.0
var _start := Transform3D()
var _good := []                    # where it was, and which way it pointed, when all of that was still numbers
var _net := {}                     # where another machine has it: {t, v}
var booked: ForgePlayer            # the bot that is on its way to it


static func of(node_id: String) -> Dictionary:
	return Registry.vehicle(node_id)


static func make(vehicle_id: String, _opts := {}) -> Vehicle:
	var r := Registry.vehicle(vehicle_id)
	var v: Vehicle = Exoframe.new() if r.get("flies", false) == true else Vehicle.new()
	v.id = vehicle_id
	v.row = r
	v.name = "Vehicle_" + vehicle_id
	return v


## A point of the table, in a node whose front is -z.
static func spot(a: Array) -> Vector3:
	return Vector3(-float(a[0]), float(a[1]), -float(a[2]))


## The whole thing to look at, front towards +z like every model: for the editor, and for the game itself. `stands`: on y = 0,
## as in the editor; what flies has its own middle there when it's for the game.
static func build_model(vehicle_id: String, stands := true) -> Node3D:
	var r := Registry.vehicle(vehicle_id)
	var out := Node3D.new()
	var name_ := str(r.get("model", vehicle_id))
	var body := Prop.build_model({"model": name_, "size": r.get("size", 0.05), "box": [1.8, 1.2, 4.0], "color": r.get("color", "#8a8f9a")})
	body.name = "Body"
	body.position.y = 0.0 if stands else float(r.get("base", 0.0))
	out.add_child(body)
	for w: Dictionary in r.get("wheels", []):
		var hold := Node3D.new()                 # turns with the steering
		hold.name = "Wheel"
		hold.position = Vector3(float(w.at[0]), float(w.at[1]), float(w.at[2]))
		var spin := Node3D.new()                 # and this one round its axle
		var m := Prop.build_model({"model": str(w.get("model", name_ + "_wheel")), "size": r.get("size", 0.05), "box": [0.24, 0.7, 0.7], "color": "#26262c"})
		m.position.y = -float(w.r) if m is VoxModel else 0.0
		if float(w.at[0]) < -0.01:
			m.rotation.y = PI                    # its outside is on the other side here
		spin.add_child(m)
		hold.add_child(spin)
		out.add_child(hold)
	return out


## What's wrong with a row, for the level check and the tests.
static func problems(vehicle_id: String) -> Array:
	var r := Registry.vehicle(vehicle_id)
	var out := []
	if r.is_empty():
		return ["There's no vehicle \"%s\"." % vehicle_id]
	if r.get("flies", false) == true:
		out.append_array(Exoframe.problems_of(vehicle_id, r))
	elif (r.get("wheels", []) as Array).size() < 2:
		out.append("\"%s\" needs two wheels at least." % vehicle_id)
	var seats: Array = r.get("seats", [])
	if seats.is_empty() or (seats[0] as Dictionary).get("drives", false) != true:
		out.append("The first of the seats of \"%s\" has to be the driver's: \"drives\": true." % vehicle_id)
	if (r.get("hull", []) as Array).is_empty():
		out.append("\"%s\" has no \"hull\": nothing could hit it." % vehicle_id)
	return out


func _ready() -> void:
	add_to_group("vehicle")
	add_to_group("interactable")
	add_to_group("damageable")
	process_physics_priority = -5              # before everybody who sits in it
	hp = max_hp()
	riders.resize((row.get("seats", []) as Array).size())
	collision_layer = 0
	collision_mask = Layers.WORLD | Layers.BARRIER | Layers.VEHICLE
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.45
	floor_constant_speed = true
	floor_stop_on_slope = true
	max_slides = 5
	safe_margin = 0.03
	add_child(_shape())
	hull = AnimatableBody3D.new()
	hull.sync_to_physics = false
	hull.collision_layer = Layers.VEHICLE
	hull.collision_mask = 0
	for b: Array in row.get("hull", []):
		var hs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(float(b[1][0]), float(b[1][1]), float(b[1][2]))
		hs.shape = box
		hs.position = spot(b[0])
		hull.add_child(hs)
	add_child(hull)
	add_collision_exception_with(hull)
	art = build_model(id, row.get("flies", false) != true)
	Still.make(art)
	art.rotation.y = PI
	add_child(art)
	for n in art.get_children():
		if n.name.begins_with("Wheel"):
			_wheels.append(n)
			_spins.append(n.get_child(0))
	heading = rotation.y
	_tilt = Basis(Vector3.UP, heading)
	_start = transform
	for g in get_tree().get_nodes_in_group("level"):
		level = g
	if level:
		level.vehicles.append(self)
		tree_exiting.connect(func() -> void: level.vehicles.erase(self))


## What rolls over the ground.
func _shape() -> CollisionShape3D:
	var r: Array = row.get("roll", [0.8, 4.0])
	var cap := CapsuleShape3D.new()
	cap.radius = float(r[0])
	cap.height = maxf(float(r[1]), cap.radius * 2.0 + 0.01)
	var cs := CollisionShape3D.new()
	cs.shape = cap
	cs.position.y = cap.radius + 0.02
	cs.rotation.x = PI * 0.5
	return cs


func max_hp() -> float:
	return float(row.get("hp", 400.0))


func title() -> String:
	return Lang.t(str(row.get("name", id)))


func seat(i: int) -> Dictionary:
	return (row.get("seats", []) as Array)[i]


func forward() -> Vector3:
	return Vector3(-sin(heading), 0, -cos(heading))


## Where a place in the table is just now, with the body lying into a bend (in this node's space).
func leant(a: Variant) -> Vector3:
	return art.transform * Vector3(float(a[0]), float(a[1]), float(a[2])) if art else spot(a)


## The box round whoever sits inside, in the world (VoxelCharacter.keep_inside). `reaches`: they hold something out of the
## window. An empty transform if the table doesn't say.
func room(i := 0, reaches := false) -> Transform3D:
	var r: Array = row.get("room", [])
	if r.is_empty() or seat(i).get("open", false) == true:
		return Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
	var half := Vector3(float(r[1][0]), float(r[1][1]), float(r[1][2])) * 0.5
	if reaches:
		half += Vector3(1.0, 0.0, 0.6)
	return global_transform * Transform3D(Basis.IDENTITY if art == null else art.transform.basis.orthonormalized(), leant(r[0])) * Transform3D(Basis.from_scale(half), Vector3.ZERO)


# ------------------------------------------------------------------ who sits in it

func rider(i: int) -> ForgePlayer:
	var p: Variant = riders[i] if i < riders.size() else null
	return p if is_instance_valid(p) else null


func driver() -> ForgePlayer:
	return rider(0)


func aboard() -> Array[ForgePlayer]:
	var out: Array[ForgePlayer] = []
	for i in riders.size():
		if rider(i):
			out.append(rider(i))
	return out


## The place somebody would get, -1 for none: the wheel if it's free, else one to shoot from.
func free_seat(who: ForgePlayer) -> int:
	if wrecked:
		return -1
	for p in aboard():
		if Combat.hostile(p, who):
			return -1
	for i in riders.size():
		if rider(i) == null:
			return i
	return -1


## Where they'd reach for it: the nearest bit of its side.
func interact_at(who: Node3D) -> Vector3:
	var l := to_local(who.global_position)
	var half := size() * 0.5
	return to_global(Vector3(clampf(l.x, -half.x, half.x), 0.0, clampf(l.z, -half.z, half.z)))


## The same at the height of their hand, for the one who looks for something to use.
func hand_at(who: Node3D) -> Vector3:
	return interact_at(who) + Vector3.UP * 0.9


func size() -> Vector3:
	var b := AABB()
	for h: Array in row.get("hull", []):
		var s := Vector3(float(h[1][0]), float(h[1][1]), float(h[1][2]))
		var one := AABB(spot(h[0]) - s * 0.5, s)
		b = one if b.size == Vector3.ZERO else b.merge(one)
	return b.size


func interact_prompt(who: Node) -> String:
	var p := who as ForgePlayer
	if p == null or p.ride.on or velocity.length() > 9.0:
		return ""
	var i := free_seat(p)
	if i < 0:
		return ""
	return Lang.t("Drive the %s", [title()]) if seat(i).get("drives", false) == true else Lang.t("Get in, beside the driver") if row.get("closed", true) == true else Lang.t("Get on behind")


## The host decides who gets which place; the others are told (net_state).
func interact(who: Node) -> void:
	var p := who as ForgePlayer
	if p == null or p.dead or p.ride.on:
		return
	var i := free_seat(p)
	if i >= 0:
		put_in(i, p)


func put_in(i: int, p: ForgePlayer) -> void:
	if i >= riders.size() or rider(i) == p:
		return
	if p.ride.on == self:
		riders[p.ride.seat] = null
	riders[i] = p
	p.ride.take(self, i)
	_wake()
	Sfx.play_at("car_door" if row.get("closed", true) == true else "land", global_position + Vector3.UP, 0.0)
	if i == 0:
		Sfx.play_at("engine_start", global_position + Vector3.UP, 0.0, 40.0)


## They've got out (Riding does the rest).
func let_out(p: ForgePlayer) -> void:
	for i in riders.size():
		if riders[i] == p or not is_instance_valid(riders[i]):
			riders[i] = null
	if driver() == null:
		throttle = 0.0
		steering = 0.0
		handbrake = false
	if away and aboard().is_empty():
		set_away(false)
	_wake()


## Nobody sees it, or those in it: whoever drives moves it by numbers (BotDriver.far). Back again it stands on the ground.
func set_away(off: bool) -> void:
	if away == off:
		return
	away = off
	visible = not off
	if not off:
		var v := forward() * (8.0 if driver() else 0.0)
		place(global_position + Vector3.UP * 0.25, heading)
		velocity = v


func slide_to(at: Vector3) -> void:
	global_position = at
	basis = Basis(Vector3.UP, heading)
	_tilt = basis
	for p in aboard():
		p.global_position = at


## Beside it, on the side they sat on, with room to stand; on top of it if there's none.
func beside(p: ForgePlayer, i: int) -> Vector3:
	var at := spot(seat(i).at)
	var half := size() * 0.5
	var side := signf(at.x) if absf(at.x) > 0.1 else -1.0
	var space := get_world_3d().direct_space_state
	var from := global_transform * Vector3(0, half.y * 1.3 + 0.3, clampf(at.z, -half.z, half.z))
	for l: Vector3 in [Vector3(side * (half.x + 0.55), 0, at.z), Vector3(-side * (half.x + 0.55), 0, at.z), Vector3(side * (half.x + 0.55), 0, half.z * 0.8),
			Vector3(-side * (half.x + 0.55), 0, half.z * 0.8), Vector3(0, 0, half.z + 0.7), Vector3(0, 0, -half.z - 0.7), Vector3(side * (half.x + 1.4), 0, 0), Vector3(-side * (half.x + 1.4), 0, 0)]:
		var spot_ := global_transform * l
		var down := Combat.ray(space, spot_ + Vector3.UP * 1.6, spot_ + Vector3.DOWN * 2.5, [p, hull], Layers.WORLD)
		if down.is_empty() or (down.normal as Vector3).y < 0.6:
			continue
		var stand: Vector3 = (down.position as Vector3) + Vector3.UP * 0.06
		if not Combat.line_clear(space, from, stand + Vector3.UP * 1.1, [p, hull]):
			continue
		var free := p._room_at(stand)
		if free != Vector3.INF:
			return free
	return global_transform * Vector3(0, size().y + 0.15, 0)


# ------------------------------------------------------------------ driving

## Whoever drives moves it on their own machine, and the host does when nobody does.
func runs_here() -> bool:
	var d := driver()
	return not d.puppet if d else not PlayScene.guest()


func _wake() -> void:
	_still = 0.0
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	turned = 0.0
	if away:
		return
	if wrecked and is_on_floor() and velocity.length() < 0.3:
		set_physics_process(false)
		return
	for i in riders.size():
		if riders[i] != null and not is_instance_valid(riders[i]):
			riders[i] = null
	if not runs_here():
		_follow(delta)
	else:
		_net = {}
		_step(delta)
	_dress(delta)
	_ail(delta)
	_look_t -= delta
	if driver() == null and is_on_floor() and velocity.length() < 0.2 and hp > max_hp() * SMOKES:
		_still += delta
		if _still > ASLEEP and runs_here():
			velocity = Vector3.ZERO
			speed = 0.0
			set_physics_process(false)
	else:
		_still = 0.0


## What the ground is like under it: {grip, pace}.
func ground() -> Dictionary:
	var grip := 1.0
	var pace := 1.0
	if level and level.land:
		var look := level.land.look_at(global_position.x, global_position.z)
		grip = float(Land.ground(look).get("grip", 0.85))
		if not level.land.on_road(global_position.x, global_position.z):
			pace = float(row.get("rough", 0.7))
	if level and level.weather and level.weather.on:
		grip *= lerpf(1.0, level.weather.grip(global_position), 0.6)
	return {"grip": grip, "pace": pace}


func water() -> float:
	if level == null or level.water == null or level.water.is_empty():
		return 0.0
	var w := level.water.at(global_position + Vector3.UP * 0.1)
	return 0.0 if w.is_empty() else float(w.hi) - global_position.y


func _step(delta: float) -> void:
	var on := is_on_floor()
	var g := ground()
	var deep := water()
	var wade := float(row.get("wade", 0.7))
	var fwd := forward()
	var right := Vector3(-fwd.z, 0, fwd.x)
	var flat := Vector3(velocity.x, 0, velocity.z)
	speed = flat.dot(fwd)
	slip = flat.dot(right)
	var on_wheels := on or _air < 0.12
	var gas := throttle if driver() and deep < wade else 0.0
	if on_wheels:
		var top := float(row.get("top", 25.0)) * float(g.pace)
		if deep > 0.15:
			top *= lerpf(1.0, 0.3, clampf(deep / wade, 0.0, 1.0))
		var push := float(row.get("accel", 9.0)) * lerpf(0.6, 1.0, float(g.grip))
		var brake := float(row.get("brake", 20.0)) * float(g.grip)
		if gas > 0.05 and speed > -0.6:
			if speed < top * gas:
				speed += push * gas * (1.0 - pow(maxf(speed, 0.0) / top, 2.0) * 0.85) * delta
			else:
				speed = move_toward(speed, top * gas, 5.0 * delta)
		elif gas < -0.05 and speed < 0.6:
			speed = move_toward(speed, float(row.get("back", 6.0)) * gas, push * 0.8 * delta)
		elif absf(gas) > 0.05:
			speed = move_toward(speed, 0.0, brake * absf(gas) * delta)
		else:
			speed = move_toward(speed, 0.0, (ROLL + absf(speed) * 0.05 + (7.0 if driver() == null else 0.0) + (12.0 if deep >= wade else 0.0)) * delta)
		if handbrake:
			speed = move_toward(speed, 0.0, brake * 0.4 * delta)
		if driver() or absf(speed) > 1.5:
			speed -= 9.8 * get_floor_normal_ahead(fwd) * 0.75 * delta          # uphill costs, downhill gives
	# over it goes by and by, sooner when it's slow, and straight again at once when they let go
	var eager := 9.0 if steering * _turn < 0.0 or absf(steering) < absf(_turn) else lerpf(5.0, 3.4, clampf(absf(speed) / 25.0, 0.0, 1.0))
	_turn = move_toward(_turn, steering, delta * eager / lerpf(1.0, maxf(weight(), 1.0), 0.25))
	# all the way over is as tight as it can go at this speed: by its front wheels when it's slow, by its tyres when it's fast
	var most := minf(absf(speed) * tan(deg_to_rad(float(row.get("steer", 32.0)))) / wheel_base(), float(row.get("corner", 11.0)) * float(g.grip) * (1.7 if handbrake else 1.0) / maxf(absf(speed), 2.5))
	most = minf(most, SPIN * (1.6 if handbrake else 1.0))
	var rate := _turn * most * signf(speed)
	if not on_wheels:
		rate *= 0.35
	else:
		speed = move_toward(speed, 0.0, absf(rate * speed) * SCRUB * delta)          # a bend taken hard costs speed
	turned = -rate * delta
	heading = wrapf(heading + turned, -PI, PI)
	if on_wheels:
		# in its new direction, what it had in the old one is partly sideways, and the tyres take that off
		var old := fwd * speed + right * slip
		fwd = forward()
		right = Vector3(-fwd.z, 0, fwd.x)
		speed = old.dot(fwd)
		slip = old.dot(right)
		var was := absf(slip)
		slip *= exp(-float(row.get("bite", 9.0)) * float(g.grip) * (0.22 if handbrake else 1.0) * delta)
		speed += signf(speed) * (was - absf(slip)) * 0.45       # and give some of it back
		velocity = fwd * speed + right * slip + Vector3.UP * (minf(velocity.y, 0.0) if on else velocity.y - FALL * delta)
	else:
		velocity.y -= FALL * delta
	_air = 0.0 if on else _air + delta
	floor_snap_length = 0.45 if absf(speed) < 15.0 else 0.2
	rotation = Vector3.ZERO
	if not _sane():
		return
	_align(delta, on)
	var before := velocity
	var y := global_position.y
	move_and_slide()
	if not _sane():
		return
	if on and not is_on_floor() and _rise > 1.0:
		velocity.y = minf(_rise, 9.0)                         # off the top of a hill it goes on up
	elif is_on_floor():
		_rise = lerpf(_rise, (global_position.y - y) / maxf(delta, 0.001), 0.4)
		if not on and before.y < -11.0:
			_suffer((-before.y - 11.0) * 9.0, null)
			Sfx.play_at("crash", global_position, -4.0)
	_bump(before)
	if absf(speed) > RAM or slip > RAM:
		_ram()


## A speed, a heading or a place that isn't a number stops the whole game dead inside the physics engine, wherever it came
## from: a row in the table, an ability, a push from somebody's script. So it's never handed on: back to where it last was right.
func _sane() -> bool:
	if velocity.is_finite() and global_position.is_finite() and basis.is_finite() and is_finite(heading) and is_finite(speed):
		_good = [global_position, heading]
		return true
	push_warning("Vehicle \"%s\": speed %s, heading %s, place %s. Put back to where it was." % [id, velocity, heading, global_position])
	turned = 0.0                    # whoever sits in it looks round by as much
	if not (is_finite(_turn) and is_finite(steering) and is_finite(_lean)):
		steering = 0.0
		_turn = 0.0
		_lean = 0.0
	place(_good[0] if not _good.is_empty() else _start.origin, _good[1] if not _good.is_empty() else 0.0)
	return false


func wheel_base() -> float:
	var w: Array = row.get("wheels", [])
	var a := -INF
	var b := INF
	for x: Dictionary in w:
		a = maxf(a, float(x.at[2]))
		b = minf(b, float(x.at[2]))
	return maxf(a - b, 0.8)


## The sine of the slope in front of it: more than nothing is uphill.
func get_floor_normal_ahead(fwd: Vector3) -> float:
	if not is_on_floor():
		return 0.0
	var n := get_floor_normal()
	return clampf(-n.dot(fwd), -0.7, 0.7)


## Its wheels feel for the ground, and it lies the way they stand.
func _align(delta: float, on: bool) -> void:
	var want := Basis(Vector3.UP, heading)
	if on or _air < 0.3:
		var space := get_world_3d().direct_space_state
		var at := PackedVector3Array()
		var flat := Basis(Vector3.UP, heading)
		for w: Dictionary in row.get("wheels", []):
			var p := global_position + flat * Vector3(-float(w.at[0]), 0, -float(w.at[2]))
			var hit := Combat.ray(space, p + Vector3.UP * 1.3, p + Vector3.DOWN * 1.3, [hull], Layers.WORLD)
			at.append(hit.position if not hit.is_empty() else Vector3(p.x, INF, p.z))
		want = _lie(at, flat)
	_tilt = _tilt.orthonormalized().slerp(want.orthonormalized(), 1.0 - exp(-(14.0 if on else 2.0) * delta))
	basis = _tilt
	heading_fix()


## slerp takes the short way; what it's called stays the heading.
func heading_fix() -> void:
	var f := -basis.z
	if absf(f.y) < 0.95:
		var off := wrapf(heading - atan2(-f.x, -f.z), -PI, PI)
		basis = Basis(Vector3.UP, off) * basis
		_tilt = basis


func _lie(at: PackedVector3Array, flat: Basis) -> Basis:
	var front := Vector3.ZERO
	var back := Vector3.ZERO
	var left := Vector3.ZERO
	var right := Vector3.ZERO
	var n := PackedInt32Array([0, 0, 0, 0])
	var rows: Array = row.get("wheels", [])
	for i in at.size():
		if at[i].y == INF:
			continue
		var a: Array = rows[i].at
		if float(a[2]) > 0.0:
			front += at[i]
			n[0] += 1
		else:
			back += at[i]
			n[1] += 1
		if float(a[0]) > 0.05:
			left += at[i]
			n[2] += 1
		elif float(a[0]) < -0.05:
			right += at[i]
			n[3] += 1
	var ahead := -flat.z
	if n[0] > 0 and n[1] > 0:
		var d := front / n[0] - back / n[1]
		if absf(d.y) < 1.2 * Vector2(d.x, d.z).length():
			ahead = d.normalized()
	var side := flat.x
	if n[2] > 0 and n[3] > 0:
		var d := right / n[3] - left / n[2]
		if absf(d.y) < 1.2 * Vector2(d.x, d.z).length():
			side = d.normalized()
	var up := side.cross(ahead).normalized()
	if up.y < 0.3:
		return flat
	return Basis(ahead.cross(up).normalized(), up, -ahead)


## Into something. What can break breaks, and it goes on; into the rest it goes with a bang.
func _bump(before: Vector3) -> void:
	var fast := Vector2(before.x, before.z).length()
	if fast < 3.0:
		return
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y > 0.6:
			continue
		var into := -before.dot(c.get_normal())
		if into < 3.0:
			continue
		var what := Combat.damageable_of(c.get_collider())
		if what is Vehicle:
			var o := what as Vehicle
			if o.runs_here():
				o._wake()
				o.velocity += before * 0.45 * clampf(weight() / o.weight(), 0.3, 1.6)
			if into > CRASH:
				Combat.apply(o, {"amount": (into - CRASH) * 14.0 * weight(), "point": c.get_position(), "dir": before.normalized(), "source": driver(), "kind": "crash"})
		elif what != null and into > 5.0:
			var r := Combat.apply(what, {"amount": into * 14.0 * weight(), "point": c.get_position(), "dir": before.normalized(), "source": driver(), "kind": "crash"})
			if r.get("killed", false) == true or what.is_queued_for_deletion():
				velocity = before * 0.88
				Game.shake(0.15 if _with_us() else 0.0)
				return
	var lost := before.length() - velocity.length()
	var hard := Vector2(before.x - velocity.x, before.z - velocity.z).length()
	if lost > 2.0 and hard > CRASH:
		_suffer((hard - CRASH) * 9.0, driver())
		Sfx.play_at("crash", global_position + Vector3.UP * 0.6, clampf((hard - CRASH) * 0.7 - 6.0, -6.0, 6.0), 60.0)
		Fx.sparks(self, global_position + before.normalized() * size().z * 0.45 + Vector3.UP * 0.6, -before.normalized())
		if _with_us():
			Game.shake(clampf(hard * 0.03, 0.2, 0.9))
			Rumble.play(0.6, 0.8, 0.2)
		if hard > 17.0:
			for p in aboard():
				if not p.puppet:
					p.take_damage({"amount": (hard - 17.0) * (3.0 if row.get("closed", true) != true else 1.4), "kind": "crash", "point": p.global_position, "dir": before.normalized()})


func weight() -> float:
	return float(row.get("weight", 1.0))


## Does the player at this machine sit in it?
func _with_us() -> bool:
	for p in aboard():
		if p.is_local and not p.puppet:
			return true
	return false


## Whoever is in front of it.
func _ram() -> void:
	var flat := Vector3(velocity.x, 0, velocity.z)
	var fast := flat.length()
	if fast < RAM:
		return
	var way := flat / fast
	var s := size()
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(s.x + 0.15, maxf(s.y * 0.8, 1.0), s.z + 0.5)
	q.shape = box
	q.transform = global_transform * Transform3D(Basis(), Vector3(0, s.y * 0.5 + 0.1, 0))
	q.transform.origin += way * fast * 0.03
	q.collision_mask = Layers.PLAYER | Layers.ACTOR
	q.exclude = [hull.get_rid()]
	var now := Time.get_ticks_msec()
	for h in get_world_3d().direct_space_state.intersect_shape(q, 12):
		var who := Combat.damageable_of(h.collider) as Node3D
		if who == null or riders.has(who) or now - int(_hit.get(who.get_instance_id(), -9999)) < 700:
			continue
		if (who.global_position - global_position).dot(way) < -s.z * 0.3:
			continue
		_hit[who.get_instance_id()] = now
		var d := driver()
		if d != null and not Combat.hostile(d, who):
			if who is ForgePlayer and not (who as ForgePlayer).puppet:
				(who as ForgePlayer).velocity += (way * 0.5 + Vector3.UP * 0.5) * 7.0
			continue
		var hurt := (fast - RAM + 1.5) * 5.2 * lerpf(1.0, weight(), 0.35)
		var r := Combat.apply(who, {"amount": hurt, "point": who.global_position + Vector3.UP * 0.8, "dir": way, "source": d, "kind": "ram",
			"launch": way * minf(fast * 0.9, 18.0) + Vector3.UP * minf(3.0 + fast * 0.2, 8.0)})
		if d and not r.is_empty():
			d.report_hit(who, r)
		Sfx.play_at("kick", who.global_position + Vector3.UP, 5.0)
		velocity *= lerpf(0.72, 0.97, clampf(weight() * 0.6, 0.0, 1.0))
		_suffer(fast * 0.6, null)
		if _with_us():
			Game.shake(0.3)


# ------------------------------------------------------------------ on somebody else's machine

func net_move(t: Transform3D, v: Vector3, turn: float) -> void:
	if runs_here():
		return
	if _net.is_empty() or global_position.distance_to(t.origin) > 12.0:
		global_transform = t
	_net = {"t": t, "v": v, "at": Time.get_ticks_msec()}
	steering = turn
	_wake()


func _follow(delta: float) -> void:
	steering = clampf(steering, -1.0, 1.0)
	_turn = move_toward(_turn, steering, delta * 4.0)
	if _net.is_empty():
		return
	velocity = _net.v
	var t: Transform3D = _net.t
	# where it is by now, going by its speed
	t.origin += velocity * minf((Time.get_ticks_msec() - int(_net.at)) * 0.001, 0.25)
	var was := heading
	global_transform = global_transform.interpolate_with(t, minf(delta * 14.0, 1.0)).orthonormalized()
	_tilt = basis
	var f := -basis.z
	heading = atan2(-f.x, -f.z)
	turned = wrapf(heading - was, -PI, PI)
	speed = velocity.dot(forward())
	slip = velocity.dot(basis.x)


## What the host tells about it. Where it stands is only said once it does.
func net_state() -> Dictionary:
	var d := {}
	if riders.any(func(p: Variant) -> bool: return is_instance_valid(p)):
		d["in"] = riders.map(func(p: Variant) -> int: return PlayScene.id_of(p))
	elif velocity.length() < 0.3 and global_position.distance_to(_start.origin) > 0.3:
		d["at"] = global_position.snapped(Vector3.ONE * 0.01)
		d["yaw"] = snappedf(heading, 0.01)
	if hp < max_hp():
		d["hp"] = ceili(hp / max_hp() * 40.0)
	if wrecked:
		d["wreck"] = true
	return d


func net_load(d: Dictionary) -> void:
	hp = max_hp() * float(d.get("hp", 40)) / 40.0
	if d.get("wreck", false) == true:
		if not wrecked:
			_burst()
		return
	var who: Array = d.get("in", [])
	for i in riders.size():
		var n: ForgePlayer = PlayScene.here.body_of(int(who[i])) if i < who.size() and int(who[i]) != -1 and PlayScene.here else null
		var has := rider(i)
		if has and has != n and not (not has.puppet and has.ride.fresh()):
			has.ride.leave()
		if n and n != has and not (not n.puppet and n.ride.just_left(self)):
			if n.ride.on and n.ride.on != self:
				n.ride.leave()
			put_in(i, n)
	if d.has("at") and driver() == null:
		_wake()
		_net = {"t": Transform3D(Basis(Vector3.UP, float(d.yaw)), d.at), "v": Vector3.ZERO, "at": Time.get_ticks_msec()}


## For a checkpoint.
func save_state() -> Dictionary:
	var d := {"hp": hp, "wreck": wrecked, "yaw": heading, "at": [global_position.x, global_position.y, global_position.z]}
	return d


func load_state(d: Dictionary) -> void:
	for p in aboard():
		p.ride.leave()
	hp = float(d.get("hp", max_hp()))
	velocity = Vector3.ZERO
	speed = 0.0
	if d.has("at"):
		global_position = Vector3(float(d.at[0]), float(d.at[1]), float(d.at[2]))
	place(global_position, float(d.get("yaw", heading)))
	if d.get("wreck", false) == true:
		if not wrecked:
			_char()
	elif wrecked:
		_mend()


## Somewhere else, all at once.
func place(at: Vector3, face: float) -> void:
	global_position = at
	heading = face
	basis = Basis(Vector3.UP, face)
	_tilt = basis
	velocity = Vector3.ZERO
	speed = 0.0
	slip = 0.0
	_rise = 0.0
	_net = {}
	_wake()


# ------------------------------------------------------------------ what it takes

func is_alive() -> bool:
	return not wrecked


## What's behind the glass can be hit. The rest goes into the bodywork.
func take_damage(info: Dictionary) -> Dictionary:
	if wrecked:
		return {}
	var src: Variant = info.get("source")
	if is_instance_valid(src) and src is ForgePlayer:
		if (src as ForgePlayer).ride.on == self and info.get("kind", "") != "blast":
			return {}
		if driver() and not Combat.hostile(driver(), src):
			return {}
	var amt := float(info.get("amount", 0.0))
	var at: Vector3 = info.get("point", global_position)
	var dir: Vector3 = info.get("dir", Vector3.ZERO)
	if info.get("kind", "") in ["bullet", "pellet", "energy"] and dir != Vector3.ZERO:
		var who := _behind(at, dir)
		if who:
			var through := info.duplicate()
			through["amount"] = amt * 0.75
			through["headshot_ok"] = false
			through["point"] = who.global_position + Vector3.UP * 0.8
			var r := Combat.apply(who, through)
			_suffer(amt * 0.25, src)
			Fx.burst(self, at, -dir, Color(0.8, 0.9, 1.0), 6, 3.0, 0.05, 0.0, 14.0, 0.5)
			return r if not r.is_empty() else {"dealt": amt * 0.25}
	if info.get("kind", "") == "blast":
		amt *= 1.6
	elif info.get("kind", "") in ["melee", "kick", "fire"]:
		amt *= 0.5
	Fx.sparks(self, at, -dir if dir != Vector3.ZERO else Vector3.UP)
	if info.get("kind", "") in ["bullet", "pellet"]:
		Sfx.play_at("hit_metal", at, -6.0)
	_suffer(amt, src)
	return {"dealt": amt, "killed": false}


## The one a shot through the glass here gets to.
func _behind(at: Vector3, dir: Vector3) -> ForgePlayer:
	if not row.has("glass") or to_local(at).y < float(row.glass):
		return null
	var best: ForgePlayer = null
	var near := 0.42
	for i in riders.size():
		var p := rider(i)
		if p == null or seat(i).get("open", false) == true:
			continue
		var chest := global_transform * (spot(seat(i).at) + Vector3.UP * 0.5)
		var d := (chest - at).cross(dir.normalized()).length()
		if d < near and (chest - at).dot(dir) > 0.0:
			near = d
			best = p
	return best


## Only whoever decides about it takes anything off (the host, §16.2).
func _suffer(amount: float, src: Variant) -> void:
	if amount <= 0.0 or wrecked:
		return
	if not PlayScene.mine(self):
		PlayScene.here.ask(&"_wears", [PlayScene.here.ref_of(self), amount])
		return
	if is_instance_valid(src) and src is Node:
		_source = src
	hp -= amount
	_wake()
	if hp <= 0.0:
		explode()


## Smoke first, then fire, and then there isn't much time.
func _ail(delta: float) -> void:
	if wrecked:
		return
	var left := hp / max_hp()
	if left < BURNS:
		if PlayScene.mine(self):
			_suffer(max_hp() * BURN * delta, _source)
		if _with_us():
			_beep_t -= delta
			if _beep_t <= 0.0:
				_beep_t = 0.5
				Sfx.play("beep", -4.0, 0.0)
	if left < SMOKES:
		_smoke_t -= delta
		if _smoke_t <= 0.0:
			_smoke_t = 0.12 if left < BURNS else 0.22
			var bonnet := global_transform * Vector3(0, size().y * 0.65, -size().z * 0.3)
			Fx.burst(self, bonnet, Vector3.UP, Color(0.12, 0.11, 0.12) if left < BURNS else Color(0.5, 0.5, 0.52), 2, 1.6, 0.26, 0.0, -2.2, 1.3)
			if left < BURNS:
				Fx.burst(self, bonnet, Vector3.UP, Color(1.0, 0.5, 0.12), 3, 2.4, 0.16, 5.0, -3.0, 0.5)


func explode() -> void:
	if wrecked:
		return
	var src: Node = _source if is_instance_valid(_source) else null
	var had := aboard()
	_burst()
	var b: Dictionary = row.get("boom", {})
	for p in had:
		Combat.apply(p, {"amount": float(b.get("riders", 75.0)), "point": global_position, "dir": Vector3.UP, "kind": "blast", "launch": Vector3.UP * 9.0}.merged({"source": src} if src and Combat.hostile(src, p) else {}))
	Combat.blast(self, global_position + Vector3.UP * 0.7, float(b.get("radius", 6.0)), float(b.get("damage", 85.0)), src, "blast", 0.35, had if b.get("spares", false) == true else [])


## How that looks, on every machine: they're thrown out of it, and there it stands.
func _burst() -> void:
	hp = 0.0
	for p in aboard():
		p.ride.leave(true)
	riders.fill(null)
	var at := global_position + Vector3.UP * 0.7
	Sfx.play_at("explosion", at, 7.0, 90.0)
	Fx.explosion(self, at, float((row.get("boom", {}) as Dictionary).get("radius", 6.0)))
	velocity += Vector3.UP * 5.0
	_char()


## Burnt out.
func _char() -> void:
	wrecked = true
	hp = 0.0
	throttle = 0.0
	steering = 0.0
	remove_from_group("interactable")
	var soot := StandardMaterial3D.new()
	soot.albedo_color = Color(0.05, 0.045, 0.05, 0.86)
	soot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	soot.roughness = 1.0
	Fx.keep(soot)
	for m in art.find_children("*", "MeshInstance3D", true, false):
		if m.name != "Ink":
			(m as MeshInstance3D).material_overlay = soot
	if _engine:
		_engine.stop()
	_wake()


func _mend() -> void:
	wrecked = false
	add_to_group("interactable")
	for m in art.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_overlay = null


# ------------------------------------------------------------------ what it looks and sounds like

func _dress(delta: float) -> void:
	var fast := absf(speed)
	# it lies into a bend, or away from it
	var lean := float(row.get("lean", -0.05))
	var bend := clampf(turned / maxf(delta, 0.001) * speed / float(row.get("corner", 11.0)), -1.0, 1.0)
	_lean = lerpf(_lean, bend * lean, 1.0 - exp(-8.0 * delta))
	art.rotation = Vector3(0, PI, -_lean)
	for i in _wheels.size():
		var w: Dictionary = (row.wheels as Array)[i]
		var r := float(w.r)
		if w.get("steers", false) == true:
			_wheels[i].rotation.y = -_turn * deg_to_rad(float(row.get("steer", 32.0))) * lerpf(0.9, 0.35, clampf(fast / 25.0, 0.0, 1.0))
		_spins[i].rotate_x(speed / r * delta)
	_sound(delta)
	if wrecked or get_viewport().get_camera_3d() == null or get_viewport().get_camera_3d().global_position.distance_squared_to(global_position) > 14000.0:
		return
	var slides := absf(slip) > 2.6 and is_on_floor() or handbrake and fast > 6.0
	_dust_t -= delta
	if _dust_t <= 0.0 and (fast > 7.0 or slides) and _air < 0.1 and level:
		_dust_t = 0.07 if slides else 0.13
		var c := Color(0.62, 0.6, 0.57)
		var paved := true
		if level.land:
			c = Land.tint(level.land.look_at(global_position.x, global_position.z)).lerp(Color(0.8, 0.76, 0.68), 0.45)
			paved = level.land.on_road(global_position.x, global_position.z)
		if not paved or slides:
			for i in _wheels.size():
				if (row.wheels as Array)[i].get("steers", false) != true:
					Fx.burst(self, _wheels[i].global_position + Vector3.DOWN * float((row.wheels as Array)[i].r) * 0.8, Vector3.UP - velocity.normalized() * 0.4, Color(c, 0.8), 1, 1.6, 0.2, 0.0, -0.6, 0.7)
	_skid_t -= delta
	if slides and _skid_t <= 0.0:
		_skid_t = 0.22
		Sfx.play_at("skid", global_position, clampf(absf(slip) - 9.0, -9.0, -2.0), 45.0)


func _sound(delta: float) -> void:
	if driver() == null or wrecked:
		if _engine and _engine.playing:
			_engine.volume_db -= 50.0 * delta
			if _engine.volume_db < -45.0:
				_engine.stop()
		return
	if _engine == null:
		_engine = AudioStreamPlayer3D.new()
		_engine.bus = "World"
		_engine.unit_size = 7.0
		_engine.max_distance = 70.0
		_engine.position.y = 0.7
		add_child(_engine)
	if _engine.stream == null:
		_engine.stream = Sfx.loop(str(row.get("sound", "engine_car")))
		if _engine.stream == null:
			return                                  # it's being made
	if not _engine.playing:
		_engine.volume_db = -30.0
		_engine.play()
	# four gears: up it goes, and down again
	var t := clampf(absf(speed) / float(row.get("top", 25.0)), 0.0, 1.15)
	var gears := float(row.get("gears", 4))
	var gear := minf(floorf(t * gears), gears - 1.0)
	var revs := (t * gears - gear) * 0.75 + 0.25 + gear * 0.06 if t > 0.02 else 0.12
	if absf(throttle) > 0.1:
		revs += 0.12
	_engine.pitch_scale = lerpf(_engine.pitch_scale, 0.75 + revs * 0.95, 1.0 - exp(-9.0 * delta))
	_engine.volume_db = lerpf(_engine.volume_db, -7.0 + absf(throttle) * 4.0 + minf(absf(speed) * 0.1, 2.0), 1.0 - exp(-8.0 * delta))
	if level and _look_t <= 0.0 and absf(speed) > 4.0 and PlayScene.counts(driver()):
		_look_t = 0.6
		level.alert_near(global_position, float(row.get("noise", 28.0)), driver())


func sound_horn() -> void:
	var now := Time.get_ticks_msec() * 0.001
	if now - _horn_t < 0.45:
		return
	_horn_t = now
	Sfx.play_at(str(row.get("horn", "horn")), global_position + Vector3.UP, 4.0, 80.0, 0.0)
	if level:
		level.alert_near(global_position, 45.0, driver())
