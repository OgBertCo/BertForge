class_name SpaceKeeper
extends SpaceFoe
## A big machine that looks after a hall (BERT-FORGE §10.19). Four plates cover it, and as long as one is on, hardly anything gets
## through: an arm tears them off, rockets do it too, and bullets in their own time. Then its core is bare.
## The plates are props of the sidecar that ride on it (TearOff): {"rip": "keeper_plate", "rides": "its tag", "side": "left" | "right" |
## "over" | "under", "time", "hp", "plating", "wire"}, so a mission can count their wires.
##
## It does three things, and warns of each: a volley of rockets that come after you (shoot them down), a beam that turns after
## you (get behind something, or go faster than it turns), and a pulse that throws off whoever is close.
## Its "space" in the row:
##   speed, near, far (m), within [x, y, z] (m from its place it may go)
##   volley {count, gap, shot {...}}   beam {warns, lasts, damage (each second), turn (rad/s), wide}
##   pulse {radius, warns, damage, throws (m/s), rest}   rest (s between two)   shelled (what gets through, 0..1)
##   calls [kinds]      who comes to help when its plates are off, and at every phase: as many as there are, two more for
##                      everybody else who plays. They come from `opts.racks` [[x, y, z], ...]
##   bare {...}         what changes in all that once its plates are off

const SUITS := 0.45                # of the beam and the pulse, for somebody in nothing but a suit

const SIDES := {"left": Vector3.LEFT, "right": Vector3.RIGHT, "over": Vector3.UP, "under": Vector3.DOWN}

var shell: Array[TearOff] = []      # what's still on it
var bared := false
var _doing := ""
var _do_t := 0.0
var _wait := 2.5
var _last := ""
var _round_n := 0
var _close := 0.0                  # seconds somebody has been near
var _pulse_rest := 2.0
var _glare: OmniLight3D
var _bite := 0.0
var _shell_was := -1


func _ready() -> void:
	super()
	aim = Basis(Vector3.UP, deg_to_rad(float(opts.get("yaw", 0.0)))) * Vector3.FORWARD
	_beam = BeamLight.make(Color((how.get("beam", {}) as Dictionary).get("color", "#ff4a2a")))
	add_child(_beam)
	_glare = OmniLight3D.new()
	_glare.light_color = Color((how.get("beam", {}) as Dictionary).get("color", "#ff4a2a"))
	_glare.omni_range = 26.0
	_glare.light_energy = 0.0
	_glare.position = Vector3(0, 0, -float(def.get("radius", 4.0)) - 1.0)
	add_child(_glare)


## One of its settings, as it is now.
func _num(part: String, key: String, other: float) -> float:
	var d: Dictionary = how.get(part, {}) if part != "" else how
	var bare: Dictionary = how.get("bare", {})
	if bared:
		d = bare.get(part, d) if part != "" and bare.has(part) and (bare[part] as Dictionary).has(key) else bare if part == "" and bare.has(key) else d
	return float(d.get(key, other))


## A plate says that it's on.
func wears(p: TearOff) -> void:
	if not shell.has(p):
		shell.append(p)
		add_collision_exception_with(p)
		p.add_collision_exception_with(self)


func _plates() -> int:
	shell = shell.filter(func(p: Variant) -> bool: return is_instance_valid(p) and not p.gone)
	return shell.size()


func _physics_process(delta: float) -> void:
	if state != "dead":
		var n := _plates()
		if n != _shell_was:
			var was := _shell_was
			_shell_was = n
			if was > n and not puppet:
				_lost_one(n)
			bared = n == 0 and was != -1
	super(delta)


func _lost_one(left: int) -> void:
	if state != "chase":
		_hunt()
	_stun = maxf(_stun, 0.9)
	_end()
	_wait = 0.8
	_bar()
	if MissionDirector.current:
		MissionDirector.current.radio_event("plate:%d" % left)
	if left == 0:
		_wait = 2.0
		_help()
	elif left == 2:
		_help(1)


## Its racks let go of some more.
func _help(less := 0) -> void:
	var kinds: Array = how.get("calls", [])
	var racks: Array = opts.get("racks", [])
	if kinds.is_empty() or racks.is_empty() or level == null or puppet:
		return
	var n := kinds.size() - less + (Net.roster.size() - 1) * 2 if PlayScene.here and PlayScene.here.online else kinds.size() - less
	for i in maxi(n, 1):
		var e := Enemy.create(str(kinds[i % kinds.size()]), {"hunts": true, "tag": "called"})
		e.position = Space.vec(racks[(i + _round_n) % racks.size()])
		level.entities.add_child(e)
		(e as SpaceFoe)._hunt.call_deferred()
	_round_n += n


func _enter_phase(p: Dictionary) -> void:
	super(p)
	_end()
	_wait = float(p.get("pause", 1.2)) + 0.6
	_help()


func _become_alert() -> void:
	super()
	if not _boss_bar_shown:
		_boss_bar_shown = true
		_bar()


func _bar() -> void:
	HUD.boss(self, str(def.get("name", kind)), maxf(hp, 0.0) / max_hp, UiKit.DANGER if _plates() == 0 and not untouchable() else Color(0.55, 0.6, 0.7),
		(def.get("phases", []) as Array).map(func(p: Dictionary) -> float: return float(p.at)))


# ------------------------------------------------------------------ what it does

func _fly_about(delta: float) -> void:
	_laser.visible = false
	if state != "chase" or not is_instance_valid(target) or not target.is_alive():
		_hunt()
		if state != "chase" or not is_instance_valid(target) or not target.is_alive():
			_end()
			state = "idle"
			_fly_to(post, 4.0, delta)
			move_and_slide()
			return
	var at := FrameArm.middle(target)
	var far := at.distance_to(global_position)
	_drift(at, delta)
	_pulse_rest = maxf(_pulse_rest - delta, 0.0)
	_close = _close + delta if far < _num("pulse", "radius", 18.0) * 0.85 else 0.0
	_do_t -= delta
	match _doing:
		"":
			_turn_to((at - global_position).normalized(), float(how.get("turn", 1.6)), delta)
			_wait -= delta
			if _close > 1.3 and _pulse_rest <= 0.0:
				_do("pulse", _num("pulse", "warns", 1.1))
				_pulse_rest = _num("pulse", "rest", 7.0)
				_show_pulse()
			elif _wait <= 0.0 and aim.angle_to(at - global_position) < 0.5:
				if _last == "beam" or _seen_t > 0.6:
					_left = int(_num("volley", "count", 6.0)) + (2 if PlayScene.here and PlayScene.here.online and Net.roster.size() > 2 else 0)
					_do("volley", 0.5)
					_say("lock_on*0.6", 4.0)
				elif _seen_t < 0.6:
					_do("warns", _num("beam", "warns", 1.5))
					_say("beam_wind", 6.0)
					_tell_beam(_num("beam", "warns", 1.5), 0.0)
		"volley":
			_turn_to((at - global_position).normalized(), float(how.get("turn", 1.6)), delta)
			if _do_t <= 0.0:
				_do_t = _num("volley", "gap", 0.18)
				_left -= 1
				_launch()
				if _left <= 0:
					_end()
		"warns":                                                       # it has made up its mind where: a little behind you
			_turn_to((at - global_position).normalized(), _num("beam", "turn", 0.4) * (1.6 if _do_t > 0.45 else 0.0), delta)
			if _do_t <= 0.0:
				_do("beam", _num("beam", "lasts", 2.8))
				_say("beam", 8.0)
				_tell_beam(0.0, _num("beam", "lasts", 2.8))
		"beam":
			_turn_to((at - global_position).normalized(), _num("beam", "turn", 0.4), delta)
			_sear(delta)
			if _do_t <= 0.0:
				_end()
		"pulse":
			if _do_t <= 0.0:
				_burst_out()
				_end()
				_wait = maxf(_wait, 1.0)


func _do(what: String, lasts: float) -> void:
	_doing = what
	_do_t = lasts
	if what in ["volley", "warns", "pulse"]:
		_last = "beam" if what == "warns" else what


func _end() -> void:
	if _doing in ["warns", "beam"]:
		_tell_beam(0.0, 0.0)
	_doing = ""
	_wait = _num("", "rest", 2.2) * randf_range(0.85, 1.2) * Difficulty.of("foe_react")


## It keeps its distance, and never leaves its place by more than it may.
func _drift(at: Vector3, delta: float) -> void:
	_at_t -= delta
	if _at_t <= 0.0 or global_position.distance_to(_at) < 2.0:
		_at_t = randf_range(2.0, 4.0)
		var far := randf_range(_num("", "near", 22.0), _num("", "far", 40.0))
		_at = at + ((global_position - at).normalized() + Vector3(randf_range(-0.8, 0.8), randf_range(-0.6, 0.6), randf_range(-0.8, 0.8))).normalized() * far
	var box := Space.vec(how.get("within", [16, 20, 30]))
	var to := post + (_at - post).clamp(-box, box)
	var top := _num("", "speed", 8.0) * (0.25 if _doing in ["beam", "warns", "pulse"] else 1.0)
	velocity += ((to - global_position).limit_length(top) - velocity) * (1.0 - exp(-1.3 * delta))
	move_and_slide()


func _launch() -> void:
	var v: Dictionary = how.get("volley", {})
	var shot: Dictionary = v.get("shot", {})
	var b := _face_to()
	var turn := TAU * float(_left) / 6.0 + 0.4
	var out := (b.x * cos(turn) + b.y * sin(turn)).normalized()
	var from := global_position + out * (float(def.get("radius", 4.0)) * 0.75) - b.z * float(def.get("radius", 4.0)) * 1.15
	var dir := (aim + out * 0.55).normalized()
	var pr := Projectile.spawn(self, from, dir, shot, self, float(def.get("damage", 10.0)))
	pr.homing_target = body_of(target)
	Sfx.play_at("frame_rocket", from, 2.0, 160.0)
	if PlayScene.hosting():
		PlayScene.here.show_all("noise", ["frame_rocket", from, 2.0, 160.0])
		PlayScene.here.show_all("flies", [from, PackedVector3Array([dir]), shot, 0.0, PlayScene.id_of(target)])


func muzzle() -> Vector3:
	return global_position + aim * (float(def.get("radius", 4.0)) + 0.6)


func _reaches() -> Vector3:
	var a := muzzle()
	var skip: Array = [self]
	skip.append_array(shell)
	var hit := Combat.ray(get_world_3d().direct_space_state, a, a + aim * 260.0, skip, Layers.WORLD)
	return hit.position if not hit.is_empty() else a + aim * 260.0


func _sear(delta: float) -> void:
	_bite -= delta
	if _bite > 0.0:
		return
	_bite = 0.1
	var a := muzzle()
	var b := _reaches()
	for t: Node3D in _targets():
		var at := FrameArm.middle(t)
		var on := Geometry3D.get_closest_point_to_segment(at, a, b)
		var body := body_of(t)
		if on.distance_to(at) < _num("beam", "wide", 1.0) + (1.5 if body is Exoframe else 0.5):
			Combat.apply(body, {"amount": _num("beam", "damage", 150.0) * 0.1 * (1.0 if body is Exoframe else SUITS), "point": on, "dir": aim, "source": self, "kind": "energy", "headshot_ok": false})


func _say(what: String, loudness: float) -> void:
	Sfx.play_at(what, global_position, loudness, 220.0)
	if PlayScene.hosting():
		PlayScene.here.show_all("noise", [what, global_position, loudness, 220.0])


# ------------------------------------------------------------------ the pulse

func _show_pulse() -> void:
	var a := [global_position, _num("pulse", "radius", 18.0), _num("pulse", "warns", 1.1), _num("pulse", "throws", 34.0), PlayScene.id_of(self)]
	pulse_here(get_tree().current_scene, a, self)
	if PlayScene.hosting():
		PlayScene.here.show_all("pulse", a)


func _burst_out() -> void:
	for t: Node3D in _targets():
		if FrameArm.middle(t).distance_to(global_position) < _num("pulse", "radius", 18.0):
			Combat.apply(body_of(t), {"amount": _num("pulse", "damage", 45.0) * (1.0 if body_of(t) is Exoframe else SUITS), "point": FrameArm.middle(t), "dir": global_position.direction_to(FrameArm.middle(t)), "source": self, "kind": "energy", "headshot_ok": false})


## A shell of light that draws in, and then goes out past everybody. Each machine throws its own player.
static func pulse_here(root: Node, a: Array, who: Node3D) -> void:
	var off: Vector3 = a[0] - who.global_position if who else Vector3.ZERO
	var tight := minf(6.0, float(a[1]) * 0.33)                # how small it gets before it goes off
	var ball := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 28
	s.rings = 14
	ball.mesh = s
	var m := ShaderMaterial.new()
	m.shader = preload("res://forge/shaders/pulse.gdshader")
	ball.material_override = m
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ball)
	ball.global_position = a[0]
	var r := float(a[1])
	Sfx.play_at("pulse_wind", a[0], 4.0, 120.0)
	var tw := ball.create_tween()
	var it: WeakRef = weakref(who)                  # it may be gone before that's over
	tw.tween_method(func(k: float) -> void:
		var from: Node3D = it.get_ref()
		if from:
			ball.global_position = from.global_position + off
		ball.scale = Vector3.ONE * lerpf(r, tight, k)
		m.set_shader_parameter("power", k * 0.7), 0.0, 1.0, float(a[2]))
	tw.tween_callback(_thrown.bind(ball, r, float(a[3]), it))
	tw.tween_method(func(k: float) -> void:
		ball.scale = Vector3.ONE * lerpf(tight, r * 1.15, sqrt(k))
		m.set_shader_parameter("power", (1.0 - k) * 1.6), 0.0, 1.0, 0.4)
	tw.tween_callback(ball.queue_free)


static func _thrown(ball: Node3D, r: float, speed: float, it: WeakRef) -> void:
	var who := it.get_ref() as Enemy
	if who and who.state == "dead":
		return
	Sfx.play_at("pulse", ball.global_position, 8.0, 200.0)
	for p: ForgePlayer in ball.get_tree().get_nodes_in_group("player"):
		var body := body_of(p)
		if p.puppet or body == null or body.global_position.distance_to(ball.global_position) > r:
			continue
		var out := ball.global_position.direction_to(body.global_position)
		var k := 1.0 - 0.5 * body.global_position.distance_to(ball.global_position) / r
		if body is Exoframe:
			(body as Exoframe).soft = 1.6                     # it's the pulse that hurts, not the wall behind them
			for arm in (body as Exoframe).arms:
				arm.let_go()
			if not (body as Exoframe).runs_here():
				continue
		if body is ForgePlayer and Space.pull(body.global_position) > 0.0:             # on their feet: along the floor, and off it
			out.y = 0.0
			(body as ForgePlayer).momentum = true
			(body as ForgePlayer).velocity = out.normalized() * speed * k + Vector3.UP * 5.5
		elif body.get("velocity") is Vector3:
			body.set("velocity", out * speed * k)
		Game.shake(0.5)


# ------------------------------------------------------------------ what it takes

func take_damage(info: Dictionary) -> Dictionary:
	if state == "dead" or puppet:
		return super(info)
	var hit := info.duplicate()
	for k in ["stun", "launch", "shove"]:
		hit.erase(k)
	if _plates() > 0:
		hit.amount = float(info.get("amount", 0.0)) * float(how.get("shelled", 0.08))
		if randf() < 0.3:
			Sfx.play_at("ricochet", info.get("point", global_position), -4.0, 50.0)
	return super(hit)


func grip_kind() -> String:
	return ""


func _dozes(_delta: float) -> bool:
	return false


func _smashed(_hard: float) -> void:
	pass


func _die(killer: Node, launch: Vector3) -> void:
	var at := global_position
	var root := get_tree().current_scene
	show_beam(0.0, 0.0)
	super(killer, launch)
	Game.shake(0.9, at, 90.0)
	if not puppet:
		for e in get_tree().get_nodes_in_group("space_foe"):           # what it has called doesn't outlive it
			var c := e as SpaceFoe
			if c.tag == "called" and c.is_alive():
				c.create_tween().tween_callback(c.go_off).set_delay(randf_range(0.6, 2.4))
	for i in 7:                                    # it goes up bit by bit
		var tw := root.create_tween()
		tw.tween_interval(0.12 + i * 0.17)
		tw.tween_callback(func() -> void:
			var p := at + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 5.0
			Fx.explosion(root, p, randf_range(3.0, 7.0))
			Sfx.play_at("explosion", p, 4.0, 220.0))


# ------------------------------------------------------------------ what it looks like

func _lay() -> void:
	super()
	var delta := get_physics_process_delta_time()
	_beam.visible = _beam.shows() and state != "dead"
	_glare.light_energy = lerpf(_glare.light_energy, 9.0 if _beam.is_on() else 3.0 if _beam.shows() else 0.4, 1.0 - exp(-8.0 * delta))
	if _beam.visible:
		_beam.wide = _num("beam", "wide", 1.0)
		_beam.lay(muzzle(), _reaches(), delta)
	_beam.count(delta)
