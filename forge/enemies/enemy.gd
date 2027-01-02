class_name Enemy
extends CharacterBody3D
## Boomer-shooter AI (BERT-FORGE §7): idle / patrol -> curious (noticed something, §7.13) -> alert (sees or hears) -> chase along the
## level graph -> stop and shoot in bursts -> search -> calm down. Nobody shoots on sight:
## whoever comes into view gets a moment first, a long one from minions, a short one from bosses.
## Hearing travels by room, chases go to where the target was last seen (no cheating), marksmen
## telegraph with a laser, melee rushers close in, turrets traverse slowly. Damage follows §6.8
## (shields, headshots, marks, armour, machine plating), deaths become ragdolls. Those with nothing
## to do sleep: far from every player, or in an area nobody has reached yet (§10.8). "moves" in a row are
## special attacks with a warning (EnemyMove), and "phases" change a boss as its health goes down (§7.12).

signal died(enemy: Enemy, killer: Node)
signal alerted(enemy: Enemy)
signal phase_changed(enemy: Enemy, phase: int)

const GRAVITY := 20.0
const THROWN := 0.6              # of a launch is what they get
const LEASH := 16.0
const CALM_TIME := 10.0
const HEAD_H := 1.5
## Seconds between seeing somebody and doing something about it, by rank; "reaction" in a row overrides
## it. A boss is as quick as a good player, everyone else gives you the first move (§7.3).
const REACTION := {"minion": 0.80, "miniboss": 0.50, "boss": 0.28}
const BLINK := 0.25                 # out of sight for less than this doesn't count
const FAR := 60.0                   # metres from every player before an idle enemy goes to sleep
const ELITE := {"hp": 2.6, "damage": 1.3, "scale": 1.14}

var kind := ""
var def := {}
var opts := {}
var team := Combat.TEAM_ENEMY
var tag := ""
var hp := 30.0
var max_hp := 30.0
var damage_scale: float:            # everything it does to others (Combat.apply)
	get:
		return Difficulty.of("foe_damage") * (float(ELITE.damage) if elite else 1.0)
var _tough := 1.0                   # the difficulty its health was made for
var material := "organic"           # organic | synthetic | machine
var armored := false                # kicks bounce off (mechs)
var state := "idle"
var target: Node3D
var last_seen := Vector3.ZERO
var post := Vector3.ZERO
var post_yaw := 0.0
var level: GridLevel
var weapon := {}
var frozen := false
var wave := false
var boss := false
var elite := false                  # one of the best they have ("elite" in its options): ELITE, and a crown to know it by
var by_trap: Node                   # the trap that has just hurt it, until something else does
var _held_t := 0.0                  # up against something that has to come down first (Boards)
var _held_by: Node3D
var _over := 0.0                    # how high it's stepping, over a window sill
var _over_to := 0.0
var _over_t := 0.0
var placed := Vector3i(-1, -1, -1)  # the cell of the level it was placed in, if it was
var area := ""                      # the level area it was placed in (§10.8)
var phase := 1                      # 1 from the start, 2 after the first of its "phases", and so on
var asleep := false                 # not thinking or moving; hurting it, or waking its area, ends that

var _path := PackedVector3Array()
var _path_i := 0
var _ride: LadderRide
var wading: Wading
var _drown := 0.0
var _pushed_by: Node            # whoever hit it last, for what drowning counts as
var _repath := 0.0
var _burst_left := 0
var _burst_t := 0.0
var _cool := 0.0
var _calm := 0.0
var _search := 0.0
var _wander := 0.0
var _stun := 0.0
var _lost := false               # it fell out of the level: what it had is gone with it
var _blind := 0.0
var _mark_t := 0.0
var _mark_mult := 1.0
var _bleed_t := 0.0
var _bleed_dps := 0.0
var _bleed_src: Node
var _shield := 0.0
var _flinch := 0.0
var _laser_t := 0.0
var _laser: MeshInstance3D
var _melee_t := 0.0
var _stuck_t := 0.0
var _through_t := 0.0            # in a window or a boarded-up doorway: on it goes
var _line_t := 0.0
var _line := false               # room to run straight at somebody
var _going := Vector3.ZERO       # where it's off to in this tick, and how fast
var _aside := Vector3.ZERO       # round something that stands in the way, for...
var _aside_t := 0.0              # ...so many seconds
var _asides := 0
var _last_pos := Vector3.ZERO
var _sight_t := 0.0
var _strafe := 1.0
var _strafe_t := 0.0
var _yaw := 0.0
var body_model: VoxelCharacter
var _muzzle: Node3D                # the end of the gun in their hand
var _model_root: Node3D
var _boss_bar_shown := false
var _slow_t := 0.0
var _slow_k := 1.0
var _panic_t := 0.0
var _panic_goal := Vector3.ZERO
var _react_t := 0.0                 # still taking in what it sees
var _unseen := 99.0                 # seconds since the target was last in view
var _startled := false              # was minding its own business a moment ago
var _nap_t := 0.0
var aware := 0.0                    # how much of somebody it has noticed: 1 = found them out (Stealth, §7.13)
var _looked := 0.0                  # seconds since it last looked
var _stage := 0                     # curious: 0 stops and listens, 1 goes there, 2 looks round
var _huh := 0.0
var _shout := 0.0                   # until it tells the others
var _errand: AlarmPanel             # the alarm it's running to
var _errand_t := 0.0
var _ask := 0.0                     # until it thinks of the alarm again
var _seized := false                # somebody has it from behind
var puppet := false                 # a copy: the enemy itself is on the host's machine (§16.2)
var last_head := false              # the last hit was one to the head
var _net := []                      # what the host last said: [where, yaw, speed, flags, pitch]
var _round: PackedVector3Array      # the stops of its patrol, from its options
var _leg := 0
var _back := false
var _rest := 0.0                    # at a stop
var _glance := randf() * TAU
var _moves: Array = []              # of EnemyMove
var _move: EnemyMove                # the one it's busy with
var _shift_t := 0.0                 # changing phase: standing there, and nothing gets through
var in_claw: FrameArm                # an arm of an Exoframe has hold of it (§4.16)
var _flung := 0.0                    # seconds it's still on its way from one
var _flung_by: Node
var plates: Array[BossPlate] = []  # what covers it ("plates" in its row), on or off
var stripped := false              # it had some, and the last of them is off
var _beam: BeamLight
var beam_pitch := 0.0              # how far up its beam points
var _guard := ""                   # the tag of the people who have to go before it can be hurt again
var _guard_t := 0.0
var _bubble: MeshInstance3D
var _gun: Node3D

static var _hunted: Array = []      # everyone an enemy may go after, gathered once a tick for all of them
static var _hunted_at := -1


static func create(id: String, o := {}) -> Enemy:
	var row := Registry.enemy(id)
	var e: Enemy = SpaceFoe.of(row) if row.has("space") else Enemy.new()
	e.kind = id
	e.def = row
	e.opts = o
	e.name = "Enemy_" + id
	return e


func _ready() -> void:
	add_to_group("enemy")
	add_to_group("combatant")
	collision_layer = Layers.ACTOR
	collision_mask = Layers.WORLD | Layers.ACTOR | Layers.BARRIER | Layers.PLAYER | Layers.VEHICLE | Layers.BOARDS
	platform_floor_layers = Layers.WORLD | Layers.VEHICLE      # nobody rides along on somebody's head
	if opts.has("role"):
		var rd: Dictionary = Registry.enemy(opts.role)
		if not rd.is_empty():
			def = rd
			kind = opts.role
	elite = opts.get("elite", false) == true
	_tough = _toughness()
	hp = float(def.get("hp", 30.0)) * float(opts.get("hp_mult", 1.0)) * (float(ELITE.hp) if elite else 1.0) * _tough
	max_hp = hp
	material = def.get("material", "organic")
	armored = bool(def.get("mech", false)) or bool(def.get("armored", false))
	boss = bool(def.get("boss", false))
	_shield = float(def.get("shield_hp", 0.0))
	tag = opts.get("tag", def.get("tag", ""))
	weapon = Registry.weapon(def.get("weapon", ""))
	_learn(def.get("moves", []))
	add_child(_body_shape())
	if grip_kind() != "":
		add_to_group("grippable")
	_build_model()
	_put_on_plates()
	post = global_position
	post_yaw = rotation.y
	_yaw = rotation.y
	for s in MovingPlatform.stops_of(opts):
		_round.append(post + s)
	for g in get_tree().get_nodes_in_group("level"):
		level = g
	if level and not puppet:
		level.noise.connect(_on_noise)
	frozen = bool(Game.params.get("freeze_enemies", false))
	if wave:
		state = "chase"
		_calm = CALM_TIME * 2.0
	_laser = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.012, 0.012, 1.0)
	_laser.mesh = bm
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(Palette.of("laser"), 0.8)
	lm.emission_enabled = true
	lm.emission = Palette.of("laser")
	lm.emission_energy_multiplier = 4.0
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_laser.material_override = lm
	_laser.visible = false
	_laser.top_level = true
	add_child(_laser)
	if PlayScene.hosting() and PlayScene.here.foes:
		PlayScene.here.foes.enter(self)


func _body_shape() -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = float(def.get("radius", 0.38))
	cap.height = float(def.get("height", 1.8))
	cs.shape = cap
	cs.position.y = cap.height * 0.5
	return cs


func _build_model() -> void:
	_model_root = Node3D.new()
	_model_root.rotation.y = PI
	add_child(_model_root)
	var model: String = def.get("model", kind)
	var vk: String = def.get("vox_kind", "enemies")
	if bool(def.get("turret", false)):
		var tp := Registry.vox("props", model)
		if FileAccess.file_exists(tp):
			_model_root.add_child(VoxModel.make(tp, 0.05))
		else:
			_model_root.add_child(BodyUtil.placeholder(Color(0.5, 0.5, 0.55), 1.2))
		return
	body_model = BodyUtil.make_body(vk, model, def.get("rig", ""))
	if body_model:
		_model_root.add_child(body_model)
		if float(def.get("scale", 1.0)) != 1.0 or elite:
			_model_root.scale = Vector3.ONE * float(def.get("scale", 1.0)) * (float(ELITE.scale) if elite else 1.0)
		if elite:
			_crown()
		if def.has("tint"):
			body_model.call_deferred("set_tint", Color(def.tint))
		_arm()
	else:
		_model_root.add_child(BodyUtil.placeholder(Color(def.get("color", "#a04040")), float(def.get("height", 1.8))))


## Five points of gold over its head.
func _crown() -> void:
	var c := Node3D.new()
	c.position.y = float(def.get("height", 1.8)) * float(ELITE.scale) + 0.28
	add_child(c)
	var gold := Elevator._lamp(Color("#ffcf4a"), 1.4)
	for i in 5:
		var tip := MeshInstance3D.new()
		var m := PrismMesh.new()
		m.size = Vector3(0.12, 0.2, 0.05)
		tip.mesh = m
		tip.material_override = gold
		tip.position = Vector3(0, 0, 0.17).rotated(Vector3.UP, TAU * i / 5.0)
		tip.rotation.y = TAU * i / 5.0
		tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.add_child(tip)


## Puts its weapon in its hand, and what was there before away.
func _arm() -> void:
	if body_model == null:
		return
	if is_instance_valid(_gun):
		_gun.queue_free()
	_gun = null
	if weapon.is_empty() or weapon.get("type", "") == "melee" and not weapon.has("model"):
		return
	_gun = Node3D.new()
	var gun := BodyUtil.gun_for(body_model, weapon)
	_gun.add_child(gun)
	_muzzle = Node3D.new()
	_muzzle.position = gun.transform * (BodyUtil.gun_points(gun, weapon).muzzle as Vector3)
	_gun.add_child(_muzzle)
	body_model.call_deferred("attach", "hand_r", _gun)


# ------------------------------------------------------------------ per frame

func _physics_process(delta: float) -> void:
	if state == "dead":
		return
	if _over_t > 0.0 or _over > 0.0:
		_step(delta)
	if _beam and not self is SpaceFoe:
		_beam.visible = _beam.shows()
		if _beam.visible:
			_beam.lay(beam_from(), beam_end(), delta)
		_beam.count(delta)
	if puppet:
		_puppet(delta)
		return
	if in_claw != null or _flung > 0.0 or Space.here != null and Space.adrift(global_position) and not bool(def.get("turret", false)):
		_carried(delta)
		return
	_wet(delta)
	if frozen:
		velocity.x = 0
		velocity.z = 0
		_slide()
		return
	_timers(delta)
	if not is_instance_valid(target):          # who they were after can be gone altogether (Decoy)
		target = null
	if _ride and _on_ladder(delta):
		return
	if _sleeping(delta):
		return
	if _shift_t > 0.0 and _stun <= 0.0:
		_stand(delta)
		_slide()
		_animate(delta)
		return
	if _stun > 0.0:
		if _move and _move.stage == "windup" and _move.row.get("steady", false) != true:
			_move.cancel()
			_move = null
		velocity.x = move_toward(velocity.x, 0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0, 12.0 * delta)
		_slide()
		_animate(delta)
		return
	if _panic_t > 0.0:
		_panic(delta)
		_mind_the_edge()
		_slide()
		_animate(delta)
		return
	_perceive(delta)
	if _move:
		if not _move.tick(delta):
			_move = null
		_mind_the_edge()
		_slide()
		_animate(delta)
		return
	if _held_t > 0.0 and state == "chase":
		_held(delta)
		_mind_the_edge()
		_slide()
		_animate(delta)
		return
	_going = Vector3.ZERO
	match state:
		"idle", "patrol":
			_idle(delta)
		"chase":
			_chase(delta)
		"curious":
			_look_into(delta)
		"search":
			_do_search(delta)
		"return":
			_go_home(delta)
	if bool(def.get("turret", false)):
		velocity.x = 0
		velocity.z = 0
	_mind_the_edge()
	_slide()
	_unstick(delta)
	_animate(delta)


## move_and_slide(), but not out over somebody's head: two at the very same spot would push each other up by a whole body's
## height every tick, and be gone in the sky. They're put side by side instead.
func _slide() -> void:
	var was := global_position
	move_and_slide()
	if global_position.y - was.y > 0.9 + maxf(velocity.y, 0.0) * get_physics_process_delta_time() * 2.0:
		global_position = was + Vector3(randf_range(-0.35, 0.35), 0, randf_range(-0.35, 0.35))
		velocity.y = 0.0


## A level can hold hundreds of enemies because only the ones near the action cost anything. Checked a
## few times a second, each on its own beat.
func _sleeping(delta: float) -> bool:
	if (state != "idle" and state != "patrol") or _stun > 0.0 or _panic_t > 0.0 or _bleed_t > 0.0:
		if asleep:
			_nap(false, false)
		return false
	_nap_t -= delta
	if _nap_t > 0.0:
		return asleep
	_nap_t = randf_range(0.2, 0.3)
	if not is_on_floor() and not asleep:
		return false
	var d := INF
	for p in _all_hunted():
		if is_instance_valid(p):
			d = minf(d, (p as Node3D).global_position.distance_to(global_position))
	var far := d != INF and d > maxf(FAR, float(def.get("sight", 42.0)) + 10.0)
	_nap(far or not _area_awake(), far)
	return asleep


func _nap(yes: bool, far: bool) -> void:
	asleep = yes
	if yes:
		velocity = Vector3.ZERO
		if body_model:
			body_model.move_speed = 0.0
	if body_model:                   # too far to see it breathe
		body_model.process_mode = Node.PROCESS_MODE_DISABLED if yes and far else Node.PROCESS_MODE_INHERIT


func _area_awake() -> bool:
	return area == "" or level == null or level.areas == null or level.areas.awake(area)


func _timers(delta: float) -> void:
	_cool = maxf(_cool - delta, 0.0)
	_stun = maxf(_stun - delta, 0.0)
	_blind = maxf(_blind - delta, 0.0)
	_through_t = maxf(_through_t - delta, 0.0)
	_flinch = maxf(_flinch - delta, 0.0)
	_slow_t = maxf(_slow_t - delta, 0.0)
	_panic_t = maxf(_panic_t - delta, 0.0)
	if _shift_t > 0.0:
		_shift_t -= delta
		if _shift_t <= 0.0 and body_model:
			body_model.stance = ""
	if _guard != "":
		_check_guard(delta)
	if state == "chase":
		for m: EnemyMove in _moves:
			m.cool = maxf(m.cool - delta, 0.0)
	_unseen += delta
	_repath -= delta
	if _shout > 0.0 and _stun <= 0.0:
		_shout -= delta
		if _shout <= 0.0:
			_tell_others()
	if _mark_t > 0.0:
		_mark_t -= delta
		if _mark_t <= 0.0:
			_mark_mult = 1.0
	if _bleed_t > 0.0:
		_bleed_t -= delta
		if int(_bleed_t * 3.0) != int((_bleed_t + delta) * 3.0):       # a trail behind them
			Blood.splatter(self, aim_point(), Vector3.DOWN, 0.1, "fists", blood_color())
		_apply_raw(_bleed_dps * delta, _bleed_src if is_instance_valid(_bleed_src) else null, Vector3.ZERO)


## The player changed how hard this is: the same share of its health is left.
## With every other player in the mission they take a bit more (§16.4).
static func _toughness() -> float:
	return Difficulty.of("foe_hp") * (Coop.toughness(Net.roster.size()) if PlayScene.here is MissionScene and PlayScene.here.online else 1.0)


func fit_difficulty() -> void:
	var k := _toughness() / _tough
	_tough *= k
	hp *= k
	max_hp *= k


func is_alive() -> bool:
	return state != "dead"


func is_combatant() -> bool:
	return true


func aim_point() -> Vector3:
	return global_position + Vector3.UP * float(def.get("height", 1.8)) * 0.65


func eye() -> Vector3:
	return global_position + Vector3.UP * float(def.get("height", 1.8)) * 0.88


# ------------------------------------------------------------------ perception

func _targets() -> Array:
	return _all_hunted().filter(func(p: Variant) -> bool:
		return is_instance_valid(p) and p.is_alive() and (p.is_in_group("npc") or Combat.hostile(self, p)))


func _all_hunted() -> Array:
	var now := Engine.get_physics_frames()
	if _hunted_at != now:
		_hunted_at = now
		_hunted = get_tree().get_nodes_in_group("combatant").filter(func(p: Node) -> bool: return p.has_method("is_alive") and not p.is_in_group("enemy"))
		for n in get_tree().get_nodes_in_group("npc"):
			if n.get("escort") and n.get("following"):
				_hunted.append(n)
	return _hunted


func _can_see(t: Node3D) -> bool:
	if _blind > 0.0:
		return false
	var tp: Vector3 = t.aim_point() if t.has_method("aim_point") else t.global_position + Vector3.UP
	var to := tp - eye()
	var d := to.length()
	var hidden := false
	if t.get("kit") != null and t.kit.hides_player():
		hidden = true
	if hidden and d > 1.3:
		return false
	var rules := level.stealth if level else null
	var far := float(def.get("sight", 42.0))
	if level and level.weather and level.weather.on:
		far *= level.weather.sees(global_position, t.global_position)
	if d > (rules.sight(t, far) if rules and state != "chase" else far):
		return false
	var fwd := -global_basis.z
	var alert := state == "chase" or state == "search" and not (rules and rules.on)
	if not alert and (d > 3.0 or Stealth.low(t)) and fwd.dot(to.normalized()) < 0.35:      # who creeps can be right behind them
		return false
	if HazardCloud.blocks(get_tree(), eye(), tp):
		return false
	return Combat.line_clear(get_world_3d().direct_space_state, eye(), tp, [self, t])


func _perceive(delta: float) -> void:
	_sight_t -= delta
	_looked += delta
	if _sight_t > 0.0:
		return
	_sight_t = 0.12 if target != null else randf_range(0.10, 0.14)      # not all on the same tick
	var since := _looked
	_looked = 0.0
	var sneaking := level != null and level.stealth.on and state != "chase"
	var best: Node3D = null
	var bd := INF
	for t in _targets():
		var tn := t as Node3D
		if sneaking and not tn.is_in_group("player"):          # friends of yours don't give you away
			continue
		var d := tn.global_position.distance_to(global_position)
		if d < bd and _can_see(tn):
			bd = d
			best = tn
	if best and state != "chase" and not _notices(best, bd, since):
		return
	if best == null and state != "chase" and level:
		aware = maxf(aware - since * 0.4, 0.0)
		level.stealth.lost_sight(self, aware)
		if sneaking and level.stealth.rules.get("bodies") == true:
			var b := level.stealth.body_in_sight(self)
			if not b.is_empty():
				level.stealth.find_body(self, b)
				level.stealth.say(self, "body")
				look_for(Stealth.middle(b.rag))
	if best:
		target = best
		last_seen = best.global_position
		_calm = CALM_TIME
		if state != "chase":
			_become_alert()
	elif target and not is_instance_valid(target):
		target = null


## Takes in a little more of somebody it sees. True once it has found them out.
func _notices(who: Node3D, d: float, sec: float) -> bool:
	if level == null:
		return true
	var to := who.global_position - global_position
	to.y = 0.0
	var ahead := 1.0 if to.length() < 0.3 else ((-global_basis.z).dot(to.normalized()) - 0.35) / 0.5
	aware += level.stealth.look(who, d, ahead, sec, {"search": 2.5, "curious": 1.5}.get(state, 1.0))
	if aware >= 1.0:
		return true
	level.stealth.watching(self, who, aware)
	if aware >= Stealth.WONDER:
		wonder(who.global_position)
	return false


func _become_alert() -> void:
	var was := state
	state = "chase"
	aware = 0.0
	if was != "chase" and level:
		level.stealth.found_out(self, target)
	if area != "" and level and level.areas:
		level.areas.wake(area)
	_calm = CALM_TIME
	_repath = 0.0
	var sneaking := level != null and level.stealth.on
	if was in Stealth.CALM:
		_startled = true
		Sfx.play_at("enemy_alert", eye(), -2.0)
		alerted.emit(self)
		if level and not sneaking:
			level.alert_near(global_position, 18.0, self)
	if sneaking and was != "chase":
		_ask = 6.0
		if is_instance_valid(target) and _can_see(target):         # who has only been told doesn't tell it on
			_shout = maxf(level.stealth.num("shout"), 0.01)
	if was in Stealth.CALM:
		if boss and not _boss_bar_shown:
			_boss_bar_shown = true
			_bar()


func _on_noise(pos: Vector3, radius: float, source: Node) -> void:
	if state == "dead" or state == "chase" or frozen or not _area_awake():
		return
	if source == self or (source != null and source.is_in_group("enemy") and source != null and source.get("state") != "chase"):
		return
	var d := pos.distance_to(global_position)
	if d > radius:
		return
	var hops := level.room_hops(pos, global_position) if level else 0
	if hops <= 1 or d < radius * 0.35:
		if source != null and source.is_in_group("enemy"):
			last_seen = pos
			_become_alert()
		else:
			look_for(pos)


## Knows somebody is about, and looks for them around `pos`.
func look_for(pos: Vector3) -> void:
	if state == "dead" or state == "chase" or frozen:
		return
	last_seen = pos
	state = "search"
	_search = _search_time()
	_repath = 0.0
	_path = PackedVector3Array()
	Sfx.play_at("enemy_alert", eye(), -8.0)


## Noticed something, but not what: it stops, looks that way, and then goes to see.
func wonder(pos: Vector3) -> void:
	if state == "dead" or state == "chase" or frozen or not _area_awake():
		return
	last_seen = pos
	if state == "search":
		_wander = 0.0
		return
	if state == "curious":
		if _stage == 2:
			_stage = 0
			_huh = 0.4
		_repath = 0.0
		return
	state = "curious"
	_stage = 0
	_huh = 1.1
	if level:
		level.stealth.say(self, "wonder")
	Sfx.play_at("wonder", eye(), -8.0)


func _search_time() -> float:
	return level.stealth.num("search") if level else float(Stealth.RULES.search)


## It has found somebody out and had time to say so.
func _tell_others() -> void:
	if state != "chase" or level == null:
		return
	_errand = level.stealth.panel_for(self)
	level.stealth.say(self, "alarm" if _errand else "shout")
	level.alert_near(global_position, 18.0, self)


# ------------------------------------------------------------------ behaviour

func rank() -> String:
	return "boss" if boss else str(def.get("rank", "minion"))


## How long this one takes to react to somebody coming into view.
func reaction_time() -> float:
	return float(def.get("reaction", REACTION.get(rank(), REACTION.minion))) * Difficulty.of("foe_react")


## Called every frame of a chase. True once it has had its moment: seen the target, turned to it, and
## taken it in. Round a corner or through a door it starts again, sooner over if it was only a glimpse.
func _ready_for(seeing: bool, delta: float) -> bool:
	if not seeing:
		return false
	if _unseen > BLINK:
		_react_t = reaction_time() * lerpf(0.5, 1.0, clampf(_unseen / 2.0, 0.0, 1.0)) * randf_range(0.9, 1.1)
		_burst_left = 0
		_laser_t = 0.0
	_unseen = 0.0
	if _react_t > 0.0 and _facing_target() > 0.6:
		_react_t -= delta
	if _react_t > 0.0:
		return false
	_startled = false
	return true


## 1 = looking straight at the target, 0 = side on, -1 = back turned.
func _facing_target() -> float:
	var to := target.global_position - global_position
	to.y = 0.0
	return 1.0 if to.length() < 0.3 else (-global_basis.z).dot(to.normalized())


func _stand(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0, 25.0 * delta)
	velocity.z = move_toward(velocity.z, 0, 25.0 * delta)


func _idle(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0, 20.0 * delta)
	velocity.z = move_toward(velocity.z, 0, 20.0 * delta)
	if _round.size() > 1:
		_walk_round(delta)
	elif opts.get("patrol", bool(def.get("patrol", false)) and not (level and level.stealth.on)):
		_wander -= delta
		if _wander <= 0.0 and level:
			_wander = randf_range(3.0, 6.0)
			_set_path(level.random_point_near(post, 8.0))
		_follow_path(_spd() * 0.4, delta)
	elif level and level.stealth.on and opts.get("still", false) != true:
		_glance += delta * 0.55
		var a := post_yaw + clampf(sin(_glance) * 1.5, -1.0, 1.0) * 0.85         # looks one way for a while, then the other
		_face(global_position + Vector3(-sin(a), 0, -cos(a)), delta, 2.5)


## Its patrol: from stop to stop, there and back or round and round, with a rest at each (§7.13).
func _walk_round(delta: float) -> void:
	var goal := _round[_leg]
	if Vector2(goal.x - global_position.x, goal.z - global_position.z).length() < 0.8 and absf(goal.y - global_position.y) < 2.0:
		if _rest <= 0.0:
			_rest = maxf(float(opts.get("wait", 2.0)), 0.05)
			_path = PackedVector3Array()
			_glance = 0.0
		_rest -= delta
		_glance += delta
		if _rest > 0.6:                                       # a look to either side
			var a := _yaw + cos(_glance * 1.6) * 1.2 * delta
			_face(global_position + Vector3(-sin(a), 0, -cos(a)), delta, 60.0)
		if _rest <= 0.0:
			_next_leg()
			_repath = 0.0
			_set_path(_round[_leg])
		return
	if _path.is_empty() or _path_i >= _path.size():
		if _repath > 0.0:
			return
		_repath = 1.0
		_set_path(goal)
	_follow_path(_spd() * float(opts.get("pace", 0.4)), delta)


func _next_leg() -> void:
	if str(opts.get("travel", "back")) == "round":
		_leg = (_leg + 1) % _round.size()
		return
	if _leg >= _round.size() - 1:
		_back = true
	elif _leg <= 0:
		_back = false
	_leg += -1 if _back else 1


## Curious: a moment to listen, there at a walk, and a good look round.
func _look_into(delta: float) -> void:
	_huh -= delta
	match _stage:
		0:
			_stand(delta)
			_face(last_seen, delta, 4.0)
			if _huh <= 0.0:
				_stage = 1 if _spd() > 0.5 and not bool(def.get("turret", false)) else 2
				_huh = 14.0 if _stage == 1 else 3.0
				_repath = 0.0
				_path = PackedVector3Array()
		1:
			var off := last_seen - global_position
			_set_path_throttled(last_seen)
			if Vector2(off.x, off.z).length() < 1.4 and absf(off.y) < 2.0 or _huh <= 0.0 or _path.is_empty() or _path_i >= _path.size():
				_stage = 2
				_huh = 3.5
				_glance = 0.0
				return
			_follow_path(_spd() * 0.5, delta)
		2:
			_stand(delta)
			_glance += delta
			var a := _yaw + cos(_glance * 2.0) * 1.6 * delta
			_face(global_position + Vector3(-sin(a), 0, -cos(a)), delta, 60.0)
			if _huh <= 0.0:
				if level:
					level.stealth.say(self, "lost")
				state = "return"
				_set_path(_home())


## Where it goes back to: its post, or the stop of its patrol it was on the way to.
func _home() -> Vector3:
	return _round[_leg] if _round.size() > 1 else post


## On the way to the alarm, or pressing it. False once that's over.
func _raise(delta: float) -> bool:
	if not is_instance_valid(_errand) or not _errand.works() or level.stealth.alarm:
		_errand = null
		return false
	var to := _errand.stand()
	if Vector2(to.x - global_position.x, to.z - global_position.z).length() > 1.0:
		_errand_t = 0.0
		_set_path_throttled(to)
		if _path.is_empty():
			_errand = null
			return false
		_follow_path(_spd() * 1.15, delta)
		return true
	_stand(delta)
	_face(_errand.global_position, delta, 10.0)
	_errand_t += delta
	if _errand_t > 0.8:
		_errand.ring(last_seen)
		_errand = null
		_repath = 0.0
	return _errand != null


func _chase(delta: float) -> void:
	_calm -= delta
	if level and _errand == null and not level.stealth.panels.is_empty():
		_ask -= delta
		if _ask <= 0.0:
			_ask = 6.0
			_errand = level.stealth.panel_for(self)
	if _errand and _raise(delta):
		_laser.visible = false
		return
	var seeing := target != null and is_instance_valid(target) and _sight_t <= 0.12 and _can_see_cached()
	var is_ready := _ready_for(seeing, delta)
	var speed := _spd()
	if is_ready and _pick_move():
		return
	if bool(def.get("melee", false)):
		_melee_behaviour(delta, speed, seeing, is_ready)
		return
	if seeing:
		var tp := target.global_position
		var d := tp.distance_to(global_position)
		_face(tp, delta, 8.0)
		if _startled:
			_stand(delta)          # taken by surprise: it stops and looks before anything else
			return
		var rng := float(def.get("range", 24.0))
		if d <= rng and _through_t <= 0.0:
			# in range: strafe a little and shoot in bursts
			_strafe_t -= delta
			if _strafe_t <= 0.0:
				_strafe_t = randf_range(0.8, 2.0)
				_strafe = [-1.0, 0.0, 1.0][randi() % 3]
			var side := global_basis.x * _strafe * speed * 0.35
			if d < rng * 0.3 and not bool(def.get("turret", false)):
				side += (global_position - tp).normalized() * speed * 0.4
			velocity.x = move_toward(velocity.x, side.x, 20.0 * delta)
			velocity.z = move_toward(velocity.z, side.z, 20.0 * delta)
			if is_ready and _facing_target() > 0.9:
				_shoot_logic(delta)
			else:
				_laser.visible = false
		else:
			_set_path_throttled(tp)
			_follow_path(speed, delta)
	else:
		_laser.visible = false
		_go_look(speed, delta)


## Something is in the way that it's taking apart. Whoever has a gun and sees somebody goes on shooting meanwhile.
func _held(delta: float) -> void:
	_held_t -= delta
	_stand(delta)
	_set_path_throttled(target.global_position if is_instance_valid(target) else last_seen)
	var seeing := target != null and is_instance_valid(target) and _sight_t <= 0.12 and _can_see_cached()
	var is_ready := _ready_for(seeing, delta)
	if seeing and def.get("melee", false) != true:
		_face(target.global_position, delta, 8.0)
		if is_ready and _facing_target() > 0.9:
			_shoot_logic(delta)
	elif is_instance_valid(_held_by):
		_laser.visible = false
		_face(_held_by.global_position, delta, 10.0)


## Boards say so, again and again while it's up against them.
func held_up(by: Node3D, sec: float) -> void:
	_held_by = by
	_held_t = maxf(_held_t, sec)


## Boards say this one: it's in the opening. It doesn't stop there to shoot, or nobody else gets in.
func go_through() -> void:
	_through_t = 0.3


## It has a plank off.
func claw() -> void:
	if body_model:
		body_model.slash("slash_r" if randf() < 0.5 else "slash_l")
	if PlayScene.hosting():
		PlayScene.here.show_all("claw", [PlayScene.id_of(self)])


## How much room it takes, from its middle.
func wide() -> float:
	return float(def.get("radius", 0.38))


## Where it's on its way to: the next few points of its path, or straight at somebody.
func way_ahead() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in range(_path_i, mini(_path_i + 3, _path.size())):
		out.append(_path[i])
	if out.is_empty() and is_instance_valid(target):
		out.append(target.global_position)
	elif def.get("melee", false) == true and is_instance_valid(target) and _seen_now():
		out = [target.global_position]
	return out


func _seen_now() -> bool:
	return Combat.line_clear(get_world_3d().direct_space_state, eye(), target.global_position + Vector3.UP, [self, target])


## Up and over something as high as this, for as long as it's said.
func step_over(h: float) -> void:
	_over_to = h
	_over_t = 0.2


func _step(delta: float) -> void:
	_over_t -= delta
	_over = move_toward(_over, _over_to if _over_t > 0.0 else 0.0, delta * 4.0)
	if _model_root:
		_model_root.position.y = _over


## To where they were last seen, or where somebody said they are.
func _go_look(speed: float, delta: float) -> void:
	_set_path_throttled(last_seen)
	_follow_path(speed, delta)
	if global_position.distance_to(last_seen) < 2.0 or _path.is_empty() or _calm <= 0.0:
		state = "search"
		_search = _search_time()
		_wander = 0.0


var _seen_cache := false
func _can_see_cached() -> bool:
	_seen_cache = _can_see(target)
	return _seen_cache


func _do_search(delta: float) -> void:
	_search -= delta
	_wander -= delta
	if _wander <= 0.0 and level:
		_wander = randf_range(2.0, 4.0)
		_set_path(level.random_point_near(last_seen, 7.0))
	_follow_path(_spd() * 0.6, delta)
	if _search <= 0.0:
		if level and level.stealth.on:
			level.stealth.say(self, "lost")
		state = "return"
		_set_path(_home())


func _go_home(delta: float) -> void:
	if global_position.distance_to(_home()) >= 1.0 and not _path.is_empty() and _path_i < _path.size():
		_follow_path(_spd() * 0.5, delta)
	else:
		_stand(delta)
		_face(global_position + Vector3(-sin(post_yaw), 0, -cos(post_yaw)), delta, 6.0)      # the way it stood before
		if _round.size() > 1 or absf(wrapf(_yaw - post_yaw, -PI, PI)) < 0.12:
			state = "idle"


func _melee_behaviour(delta: float, speed: float, seeing: bool, is_ready: bool) -> void:
	if target == null or not is_instance_valid(target):          # told, and hasn't seen anybody yet
		_go_look(speed, delta)
		return
	var tp := target.global_position
	var d := tp.distance_to(global_position)
	var reach := float(def.get("range", 2.1))
	if _melee_t > 0.0:
		_melee_t -= delta
		velocity.x = move_toward(velocity.x, 0, 30.0 * delta)
		velocity.z = move_toward(velocity.z, 0, 30.0 * delta)
		if _melee_t <= 0.0:
			_melee_strike()
		return
	if _startled and seeing:
		_face(tp, delta, 10.0)
		_stand(delta)
		return
	if d <= reach and _cool <= 0.0 and is_ready:
		_melee_t = float(def.get("windup", 0.35))
		_face(tp, delta, 30.0)
		if body_model:
			body_model.slash("slash_r")
		Sfx.play_at("swing", eye(), -4.0)
		return
	_face(tp, delta, 10.0)
	if _straight_there(tp, delta):
		var dir: Vector3 = (tp - global_position)
		dir.y = 0
		_head(dir.normalized(), speed, 30.0 * delta)
	else:
		_set_path_throttled(tp)
		_follow_path(speed, delta)


## Is there room to run straight at them, for the whole of its width? Otherwise it goes by the path: through the door, not at its frame.
func _straight_there(to: Vector3, delta: float) -> bool:
	_line_t -= delta
	if _line_t <= 0.0:
		_line_t = 0.12
		var space := get_world_3d().direct_space_state
		var side := (to - global_position).cross(Vector3.UP).normalized() * (wide() + 0.08)
		_line = Combat.line_clear(space, eye(), to + Vector3.UP, [self, target])
		for k: float in ([-1.0, 1.0] if global_position.distance_to(to) > 2.5 else []):      # nearly there: whoever has their back to a wall is no way round
			_line = _line and Combat.ray(space, global_position + Vector3.UP * 0.6 + side * k, to + Vector3.UP * 0.6 + side * k, [self, target], Layers.WORLD | Layers.BOARDS).is_empty()
	return _line


func _melee_strike() -> void:
	_cool = float(def.get("cooldown", 1.0))
	if target == null or not is_instance_valid(target):
		return
	var to := target.global_position - global_position
	if to.length() > float(def.get("range", 2.1)) + 0.6:
		return
	var dir: Vector3 = to.normalized()
	Combat.apply(target, {"amount": float(def.get("damage", 15.0)), "point": target.global_position + Vector3.UP,
		"dir": dir, "source": self, "kind": "melee", "launch": dir * 6.0 + Vector3.UP * 2.0})
	Sfx.play_at("punch", eye(), 2.0)


func _shoot_logic(delta: float) -> void:
	var marksman := bool(def.get("marksman", false))
	if _burst_left <= 0:
		if _cool > 0.0:
			_laser.visible = false
			return
		if marksman and _laser_t <= 0.0:
			_laser_t = float(def.get("telegraph", 0.7))
		if marksman:
			_laser_t -= delta
			_draw_laser()
			if _laser_t > 0.0:
				return
			_laser.visible = false
		_burst_left = int(def.get("burst", 1))
		_burst_t = 0.0
	_burst_t -= delta
	if _burst_t <= 0.0:
		_fire_once()
		_burst_left -= 1
		_burst_t = float(weapon.get("rate", 0.2))
		if _burst_left <= 0:
			_cool = float(def.get("cooldown", 1.2)) * randf_range(0.8, 1.25)


func _draw_laser() -> void:
	if not is_instance_valid(target):
		return
	var a := eye()
	_laser.visible = true
	_lay_laser(a, target.aim_point() if target.has_method("aim_point") else target.global_position)


func _lay_laser(a: Vector3, b: Vector3) -> void:
	_laser.global_position = (a + b) * 0.5
	_laser.scale = Vector3(1, 1, a.distance_to(b))
	_laser.look_at(b, Vector3.UP)


func _fire_once() -> void:
	if target == null or not is_instance_valid(target):
		return
	var muzzle := eye() + (-global_basis.z) * 0.5 + global_basis.x * 0.2 - Vector3.UP * 0.25
	var tp: Vector3 = target.aim_point() if target.has_method("aim_point") else target.global_position + Vector3.UP
	var acc := minf(float(def.get("accuracy", 0.5)) * Difficulty.of("foe_aim"), 0.97)
	var ts: float = target.hspeed() if target.has_method("hspeed") else 0.0
	if ts > 8.0:
		acc *= 0.75
	if target.get("kit") != null and target.kit.hides_player():
		acc *= 0.12
	if weapon.get("type", "hitscan") == "projectile":
		var pr: Dictionary = weapon.get("projectile", {})
		var lead: Vector3 = tp + (target.velocity if target is CharacterBody3D else Vector3.ZERO) * (muzzle.distance_to(tp) / float(pr.get("speed", 40.0))) * acc
		var spread := (1.0 - acc) * 0.12
		# shells that fall need an arc to land on the target (a mortar lobs high)
		var aim_dir := Projectile.ballistic_dir(muzzle, lead, float(pr.get("speed", 40.0)), float(pr.get("gravity", 0.0)), bool(pr.get("lob", false)))
		var dir: Vector3 = aim_dir + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))
		Projectile.spawn(self, muzzle, dir, weapon.get("projectile", {}), self, float(def.get("damage", 8.0)))
		show_shot(muzzle, PackedVector3Array())
		if PlayScene.hosting():
			PlayScene.here.foe_shot(self, muzzle, PackedVector3Array())
			PlayScene.here.show_all("flies", [muzzle, PackedVector3Array([dir.normalized()]), pr, 0.0])
		return
	var ends := PackedVector3Array()
	var struck := []
	var pellets := int(weapon.get("pellets", 1))
	for i in pellets:
		var hit_it := randf() < acc
		var aim := tp
		if not hit_it:
			aim += Vector3(randf_range(-1, 1), randf_range(-0.6, 0.9), randf_range(-1, 1)).normalized() * randf_range(0.6, 1.6)
		var dir: Vector3 = (aim - muzzle).normalized()
		var hit := Combat.ray(get_world_3d().direct_space_state, muzzle, muzzle + dir * float(weapon.get("range", 60.0)), _not_me())
		ends.append(hit.position if not hit.is_empty() else muzzle + dir * 60.0)
		if hit.is_empty():
			continue
		var t := Combat.damageable_of(hit.collider)
		if t != null and t != self:
			struck.append([t, {"amount": float(def.get("damage", 8.0)) / pellets * (1.0 if pellets == 1 else 2.0), "point": hit.position, "dir": dir,
				"source": self, "kind": "bullet", "launch": dir * 1.0}])
		else:
			Fx.sparks(self, hit.position, hit.normal)
	show_shot(muzzle, ends)
	if PlayScene.hosting():
		PlayScene.here.foe_shot(self, muzzle, ends)
	for s: Array in struck:
		if is_instance_valid(s[0]):
			Combat.apply(s[0], s[1])


## What a shot looks and sounds like. `ends`: where its bullets went.
func show_shot(muzzle: Vector3, ends: PackedVector3Array) -> void:
	Sfx.shot(weapon.get("sound", "pistol"), muzzle, muzzle.direction_to(ends[0]) if not ends.is_empty() else -global_basis.z, float(weapon.get("range", 60.0)), -2.0)
	if is_instance_valid(_muzzle):
		Fx.muzzle_flash(_muzzle, Color(weapon.get("flash", "#ffb060")), 0.2, true)
	for end in ends:
		Fx.tracer(self, muzzle, end, Color(weapon.get("tracer", "#ff9a6a")))


# ------------------------------------------------------------------ movement helpers

func _set_path(to: Vector3) -> void:
	if level == null:
		_path = PackedVector3Array([to])
	else:
		_path = level.find_path(global_position, to, _can_do())
		if _path.size() > 0:
			_path[_path.size() - 1] = to if level.astar.get_point_count() > 0 and to.distance_to(_path[_path.size() - 1]) < 2.5 else _path[_path.size() - 1]
	_path_i = 0


func _set_path_throttled(to: Vector3) -> void:
	if _repath <= 0.0 or _path.is_empty():
		_repath = 0.6
		_set_path(to)


func _follow_path(speed: float, delta: float) -> void:
	if level and level.ai_elevators:
		var lift := Elevator.on_path(level, _path, _path_i)
		if not lift.is_empty():
			_ride_elevator(lift, speed, delta)
			return
	while _path_i < _path.size() and Vector2(_path[_path_i].x - global_position.x, _path[_path_i].z - global_position.z).length() < 0.7:
		_path_i += 1
	if _path_i >= _path.size():
		velocity.x = move_toward(velocity.x, 0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0, 20.0 * delta)
		return
	if _path_i > 0 and is_on_floor():
		_ride = LadderRide.between(self, level, _path[_path_i - 1], _path[_path_i])
		if _ride:
			velocity = Vector3.ZERO              # or running would count as being thrown (_on_ladder)
			return
	var wp := _path[_path_i]
	var dir := wp - global_position
	dir.y = 0
	dir = _head(dir.normalized(), speed, 25.0 * delta)
	_face(global_position + dir, delta, 8.0)


## Off that way, or round what's there. Returns the way it takes.
func _head(dir: Vector3, speed: float, more: float) -> Vector3:
	_going = dir * speed
	if _aside_t > 0.0:
		dir = (_aside + dir * 0.25).normalized()
	velocity.x = move_toward(velocity.x, dir.x * speed, more)
	velocity.z = move_toward(velocity.z, dir.z * speed, more)
	return dir


## What it can do to get somewhere: climb ladders and take ziplines (unless its row says "climbs": false), swim ("swims": true).
func _can_do() -> int:
	return GridLevel.BREAK | (GridLevel.CLIMB | GridLevel.ZIP if def.get("climbs", true) == true else 0) | (GridLevel.SWIM if def.get("swims", false) == true else 0) | (GridLevel.RIDE if level.ai_elevators else 0)


## True while it's busy with a ladder or a zipline. A blow that stuns or throws it knocks it off.
func _on_ladder(delta: float) -> bool:
	if _stun > 0.0 or velocity.length() > 4.0:
		_ride.let_go()
		_ride = null
	elif not _ride.tick(delta, _spd()):
		_ride = null
		_path_i += 1
	if body_model:
		if _ride:
			_ride.pose(body_model)
		else:
			body_model.stance = ""
	if _ride:
		_yaw = lerp_angle(_yaw, atan2(-_ride.facing().x, -_ride.facing().z), minf(delta * 10.0, 1.0))
		rotation.y = _yaw
	return _ride != null


## Gravity, or water: those who swim float, the rest go under and drown.
func _wet(delta: float) -> void:
	if wading == null:
		wading = Wading.new(self, level)
	var was := wading.depth
	wading.tick(delta)
	var deep := wading.depth > Wading.OVER
	if deep:
		wading.float_up(delta)
	elif not is_on_floor():
		velocity.y -= GRAVITY * delta
	if body_model and _move == null and _ride == null and (deep or was > Wading.OVER):
		body_model.stance = "swim" if deep else ""
	if deep and not def.get("swims", false) == true and not boss and not str(def.get("rank", "")) in ["boss", "miniboss"]:
		_stun = maxf(_stun, 0.3)
		_drown -= delta
		if _drown <= 0.0:
			_drown = 0.6
			take_damage({"amount": max_hp * 0.25, "kind": "drown", "point": global_position + Vector3.UP, "dir": Vector3.UP, "source": _pushed_by if is_instance_valid(_pushed_by) else null})
	elif wading.level and not wading.level.water.is_empty() and not deep and is_on_floor():
		_keep_out()


## Dodging about on foot, it doesn't step into water it can't stand in.
func _keep_out() -> void:
	var flat := Vector3(velocity.x, 0, velocity.z)
	if flat.length() < 0.3 or flat.length() > 9.0 or def.get("swims", false) == true:
		return
	var c := LevelData.world_to_cell(global_position + flat.normalized() * 0.9 + Vector3.UP * 0.6)
	if level.water.is_deep(c):
		velocity.x = 0.0
		velocity.z = 0.0


## Nor over an edge with nothing below it. Thrown, stunned or charging it can't help it.
func _mind_the_edge() -> void:
	if level == null or not level.drops or _stun > 0.0 or not is_on_floor():
		return
	var flat := Vector3(velocity.x, 0, velocity.z)
	if flat.length() > 0.3 and flat.length() < 9.0 and Falls.edge_ahead(self, flat):
		velocity.x = 0.0
		velocity.z = 0.0


## It has dropped out of the level (Falls). A boss is back at once; for anybody else that was it, and whoever hit it last
## did it.
func fall_out(back: Vector3) -> void:
	if state == "dead":
		return
	if boss:
		global_position = back + Vector3.UP * 0.1
		velocity = Vector3.ZERO
		_stun = 1.0
		return
	var by: Node = _pushed_by if is_instance_valid(_pushed_by) else null
	if by and by.has_method("report_hit"):
		by.report_hit(self, {"killed": true, "dealt": hp})
	hp = 0.0
	_lost = true
	_die(by, Vector3.ZERO)


func _face(p: Vector3, delta: float, rate: float) -> void:
	var to := p - global_position
	to.y = 0
	if to.length() < 0.05:
		return
	var want := atan2(-to.x, -to.z)
	if bool(def.get("turret", false)):
		rate = float(def.get("traverse", 0.85))
		_yaw = move_toward_angle(_yaw, want, rate * delta)
	else:
		_yaw = lerp_angle(_yaw, want, minf(rate * delta, 1.0))
	rotation.y = _yaw


static func move_toward_angle(a: float, b: float, step: float) -> float:
	var d := wrapf(b - a, -PI, PI)
	return a + clampf(d, -step, step)


func facing() -> float:
	return rotation.y


func set_facing(y: float) -> void:
	_yaw = y
	rotation.y = y


func _unstick(delta: float) -> void:
	var moved := global_position.distance_to(_last_pos)
	_last_pos = global_position
	var push := _going if _going != Vector3.ZERO else Vector3(velocity.x, 0, velocity.z)      # head on into something there's no speed left to go by
	var want := push.length()
	_aside_t = maxf(_aside_t - delta, 0.0)
	if want > 1.0 and moved < want * delta * 0.2:
		_stuck_t += delta
		if _stuck_t > 0.25 and _aside_t <= 0.0 and _asides < 3:
			_stuck_t = 0.0
			_step_aside(push.normalized())
		elif _stuck_t > 0.8:
			_stuck_t = 0.0
			_asides = 0
			_repath = 0.0
			velocity += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 3.0
			if is_on_floor():
				velocity.y = 4.5
	else:
		_stuck_t = 0.0
		if _aside_t <= 0.0:
			_asides = 0


## Something the path knows nothing about is in the way (a planter, a barrel, somebody else): a few steps to the side there's
## room on, and then on. The third time it goes the other way.
func _step_aside(on: Vector3) -> void:
	var side := Vector3(-on.z, 0, on.x)
	if _asides == 0:
		_aside = side * (1.0 if randf() < 0.5 else -1.0)
		if test_move(global_transform.translated(Vector3.UP * 0.1), _aside * 0.9):
			_aside = -_aside
	elif _asides == 2:
		_aside = -_aside
	_asides += 1
	_aside_t = 0.35 + 0.25 * _asides


func _animate(delta: float) -> void:
	if body_model == null:
		return
	body_model.move_speed = Vector2(velocity.x, velocity.z).length()
	body_model.airborne = not is_on_floor()
	body_model.aiming = state == "chase" and not bool(def.get("melee", false)) and target != null and _seen_cache and _react_t < reaction_time() * 0.6     # the gun coming up is the warning
	body_model.combat = bool(def.get("melee", false)) and state == "chase"


# ------------------------------------------------------------------ on several machines (§16.2)

const NET_STATES := ["idle", "chase", "search", "curious"]
const NET_STANCES := ["", "raise", "swim", "climb"]


## What a copy has to know besides where it is.
func net_flags() -> int:
	var f := maxi(NET_STATES.find(state), 0)
	if body_model:
		f |= maxi(NET_STANCES.find(body_model.stance), 0) << 2
		f |= int(body_model.aiming) << 4 | int(body_model.combat) << 5 | int(body_model.airborne) << 6
	return f | int(_laser.visible) << 7 | int(_shift_t > 0.0) << 8 | int(_guard != "") << 9 | int(FireSystem.is_burning(self)) << 10 | int(_boss_bar_shown) << 11


## How far up or down it aims.
func net_yaw() -> float:
	return rotation.y


func net_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func aim_pitch() -> float:
	if _beam and _beam.shows():
		return beam_pitch
	if not is_instance_valid(target):
		return 0.0
	var to := (target.aim_point() if target.has_method("aim_point") else target.global_position + Vector3.UP) as Vector3 - eye()
	return atan2(to.y, Vector2(to.x, to.z).length())


func set_net_state(at: Vector3, yaw: float, speed: float, flags: int, health: float, pitch: float) -> void:
	if _net.is_empty() or global_position.distance_to(at) > 6.0:
		global_position = at
	_net = [at, yaw, speed, flags, pitch]
	state = NET_STATES[flags & 3]
	var changed := not is_equal_approx(hp, health) or (_guard != "") != bool(flags >> 9 & 1) or (flags >> 11 & 1 == 1) != _boss_bar_shown
	hp = health
	if (_guard != "") != bool(flags >> 9 & 1):
		_guard = "host" if _guard == "" else ""
		_show_bubble(_guard != "")
	_shift_t = 1.0 if flags >> 8 & 1 else 0.0
	_boss_bar_shown = flags >> 11 & 1 == 1
	if boss and _boss_bar_shown and changed:
		_bar()
	if bool(flags >> 10 & 1) != FireSystem.is_burning(self):
		if FireSystem.is_burning(self):
			FireSystem.extinguish(self)
		else:
			FireSystem.light_copy(self)


## A copy walks to where the host says it is.
func _puppet(delta: float) -> void:
	_flinch = maxf(_flinch - delta, 0.0)
	if _net.is_empty() or in_claw != null:
		return
	var was := global_position
	global_position = was.lerp(_net[0], minf(delta * 12.0, 1.0))
	velocity = (global_position - was) / maxf(delta, 0.001)
	_yaw = lerp_angle(rotation.y, _net[1], minf(delta * 14.0, 1.0))
	rotation.y = _yaw
	var f: int = _net[3]
	_laser.visible = f >> 7 & 1 == 1
	if _laser.visible:
		var a := eye()
		var dir := Vector3.FORWARD.rotated(Vector3.RIGHT, _net[4]).rotated(Vector3.UP, _yaw)
		var hit := Combat.ray(get_world_3d().direct_space_state, a, a + dir * 60.0, _not_me())
		_lay_laser(a, hit.position if not hit.is_empty() else a + dir * 60.0)
	if body_model:
		body_model.stance = NET_STANCES[f >> 2 & 3]
		body_model.climb_step = global_position.y
		body_model.move_speed = _net[2]
		body_model.aiming = f >> 4 & 1 == 1
		body_model.combat = f >> 5 & 1 == 1
		body_model.airborne = f >> 6 & 1 == 1


## A copy has been hit by our own player: it shows, and this is our guess at what it did. The host has the last word.
func show_hit(info: Dictionary) -> Dictionary:
	if state == "dead":
		return {}
	var p: Vector3 = info.get("point", aim_point())
	var dir: Vector3 = info.get("dir", Vector3.FORWARD)
	if untouchable():
		Fx.sparks(self, p, -dir)
		Sfx.play_at("hit_metal", p, -6.0)
		return {"dealt": 0.0}
	var amt := float(info.get("amount", 0.0))
	if plates_left() > 0:
		_rings(p, dir)
		return {"headshot": false, "dealt": amt * (1.0 if info.has("plate") else _shelled()), "killed": false}
	var head := _is_head(info, p)
	_react(p, dir, amt * (2.0 if head else 1.0), head, info)
	return {"headshot": head, "dealt": amt, "killed": false}


func _is_head(info: Dictionary, p: Vector3) -> bool:
	return bool(info.get("headshot_ok", true)) and material != "machine" and p.y - global_position.y > HEAD_H * float(def.get("scale", 1.0)) and (info.get("launch", Vector3.ZERO) as Vector3).length() < 6.0


## True if this is a copy: then the host has been told instead.
func _elsewhere(what: StringName, args: Array) -> bool:
	if puppet and PlayScene.here:
		PlayScene.here.send_touch(self, what, args)
	return puppet


# ------------------------------------------------------------------ damage (§6.8)

func take_damage(info: Dictionary) -> Dictionary:
	if state == "dead":
		return {}
	if puppet:
		return PlayScene.here.pass_on(self, info) if PlayScene.here else {}
	if untouchable():
		Fx.sparks(self, info.get("point", aim_point()), -(info.get("dir", Vector3.FORWARD) as Vector3))
		Sfx.play_at("hit_metal", info.get("point", aim_point()), -6.0)
		return {"dealt": 0.0}
	if plates_left() > 0:
		if info.has("plate"):
			return _hit_plate(info)
		info = info.duplicate()
		info.amount = float(info.get("amount", 0.0)) * _shelled()
		info["headshot_ok"] = false
		for k in ["stun", "launch", "shove", "bleed"]:
			info.erase(k)
		_rings(info.get("point", aim_point()), info.get("dir", Vector3.FORWARD))
	var amt := float(info.get("amount", 0.0))
	var kind_d: String = info.get("kind", "bullet")
	var dir: Vector3 = info.get("dir", Vector3.FORWARD)
	var p: Vector3 = info.get("point", aim_point())
	var src: Node = info.get("source", null)
	if src != null:
		_pushed_by = src
	by_trap = info.get("trap")
	# 1. shield from the front, except blasts and kicks
	if _shield > 0.0 and kind_d != "blast" and kind_d != "kick" and (-global_basis.z).dot(dir) < -0.3:
		_shield -= amt
		Fx.sparks(self, p, -dir)
		Sfx.play_at("hit_metal", p, -2.0)
		return {"dealt": 0.0}
	# 2. headshots on humanoids
	var head := _is_head(info, p)
	last_head = head
	if head:
		amt *= 2.0
	# 3. taken by surprise
	var sneaky := level != null and state in Stealth.CALM and src != null and src.is_in_group("player")
	if sneaky:
		amt *= level.stealth.num("surprise")
	# 4. marks / debuffs
	amt *= _mark_mult
	if info.has("mark"):
		var mk: Dictionary = info.mark
		_mark_mult = float(mk.get("mult", 1.5))
		_mark_t = float(mk.get("time", 12.0))
	# 5. armour (not vs blasts)
	if kind_d != "blast":
		amt *= float(def.get("armor", 1.0))
	# 6. machine plating
	if material == "machine":
		if kind_d == "bullet" or kind_d == "pellet" or kind_d == "melee":
			amt *= float(def.get("plating", 0.25))
			if randf() < 0.35:
				Fx.sparks(self, p, -dir)
		elif kind_d == "blast":
			amt *= 2.4
	if info.has("stun"):
		var st := float(info.stun)
		if material == "synthetic" and info.get("kind", "") == "melee":
			st *= 1.0
		_stun = maxf(_stun, st)
	if info.has("bleed") and material == "organic":
		_bleed_t = 5.0
		_bleed_dps = float(info.bleed)
		_bleed_src = src
	_react(p, dir, amt, head, info)
	if src != null and is_instance_valid(src) and src is Node3D and Combat.hostile(self, src) and src.has_method("is_alive"):
		target = src
		last_seen = (src as Node3D).global_position
		if state != "chase":
			_become_alert()
	var killed := _apply_raw(amt, src, info.get("launch", Vector3.ZERO))
	if info.has("shove") and not killed and not armored and not bool(def.get("dazable", false)):
		velocity += info.shove as Vector3          # out of the way, and no more than that
	return {"headshot": head, "killed": killed, "dealt": amt, "surprised": sneaky}


# ------------------------------------------------------------------ plates, and a beam (§7.12)

func _put_on_plates() -> void:
	var r: Dictionary = def.get("plates", {})
	for at: Array in r.get("at", []):
		var p := BossPlate.make(self, plates.size(), r, at, _tough)
		plates.append(p)
		add_child(p)


## What its own shots go past.
func _not_me() -> Array:
	var out: Array = [self]
	out.append_array(plates)
	return out


func plates_left() -> int:
	var n := 0
	for p in plates:
		n += int(not p.gone)
	return n


func plates_off() -> Array:
	return plates.filter(func(p: BossPlate) -> bool: return p.gone).map(func(p: BossPlate) -> int: return p.which)


## How much still gets through to it while one is on.
func _shelled() -> float:
	return float((def.get("plates", {}) as Dictionary).get("shelled", 0.1))


func _rings(at: Vector3, dir: Vector3) -> void:
	Fx.sparks(self, at, -dir)
	if randf() < 0.3:
		Sfx.play_at("ricochet", at, -4.0, 50.0)


func _hit_plate(info: Dictionary) -> Dictionary:
	var p := plates[int(info.plate)]
	if p.gone:
		return {"dealt": 0.0}
	var amt := float(info.get("amount", 0.0)) * (1.5 if info.get("kind", "") == "blast" else 1.0)
	_rings(info.get("point", p.global_position), info.get("dir", Vector3.FORWARD))
	var src: Variant = info.get("source")
	if is_instance_valid(src) and src is Node3D and Combat.hostile(self, src) and src.has_method("is_alive") and state != "chase":
		target = src
		last_seen = (src as Node3D).global_position
		_become_alert()
	if p.wear(amt):
		lose_plate(p.which)
	return {"dealt": amt, "killed": p.gone, "headshot": false}


## One comes off, and with the last of them it changes, as in a phase: "bare" in the row's "plates".
func lose_plate(n: int, quietly := false) -> void:
	if n >= plates.size() or plates[n].gone:
		return
	plates[n].drop(quietly)
	var left := plates_left()
	stripped = left == 0
	var r: Dictionary = (def.get("plates", {}) as Dictionary).get("bare", {}) if stripped else {}
	for k: String in r:
		if not k in ["wave", "say"]:
			def[k] = r[k]
	if r.has("moves"):
		_learn(def.moves)
	if quietly:
		return
	if stripped and r.has("say"):
		DialogueRunner.radio(str((Registry.enemies.get(kind, def) as Dictionary).get("name", kind)), str(r.say))
	if puppet:
		return
	if PlayScene.hosting():
		PlayScene.here.show_all("plate", [PlayScene.id_of(self), n])
	if _move:
		_move.cancel()
		_move = null
	_stun = maxf(_stun, float((def.get("plates", {}) as Dictionary).get("stun", 0.9)))
	Story.emit_event("boss_plate", {"kind": kind, "tag": tag, "left": left})
	if MissionDirector.current:
		MissionDirector.current.radio_event("plate:%s:%d" % [kind, left])
	if r.has("wave"):
		call_wave(r.wave)
	if boss and _boss_bar_shown:
		_bar()


## Everybody sees it: first thin, then not.
func _tell_beam(warns: float, lasts: float) -> void:
	show_beam(warns, lasts)
	if PlayScene.hosting():
		PlayScene.here.show_all("beam", [PlayScene.id_of(self), warns, lasts])


func show_beam(warns: float, lasts: float) -> void:
	if _beam == null:
		var r := {}
		for m: EnemyMove in _moves:
			if str(m.row.get("move", "")) == "beam":
				r = m.row
		_beam = BeamLight.make(Color(r.get("color", "#ff4a2a")))
		_beam.wide = float(r.get("wide", 0.35))
		add_child(_beam)
	_beam.tell(warns, lasts)


func beam_dir() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.RIGHT, _net[4] if puppet and not _net.is_empty() else beam_pitch).rotated(Vector3.UP, rotation.y)


func beam_from() -> Vector3:
	return global_position + Vector3.UP * float(def.get("height", 1.8)) * 0.62 + beam_dir() * (float(def.get("radius", 0.4)) + 0.45)


## Where it meets a wall.
func beam_end() -> Vector3:
	var a := beam_from()
	var b := a + beam_dir() * 120.0
	var hit := Combat.ray(get_world_3d().direct_space_state, a, b, [self], Layers.WORLD)
	return hit.position if not hit.is_empty() else b


# ------------------------------------------------------------------ in a claw (§4.16)

## Anybody who isn't too big for it.
func grip_kind() -> String:
	return "haul" if state != "dead" and in_claw == null and not boss and not armored and not bool(def.get("turret", false)) else ""


func grip_size() -> float:
	return 0.5


func can_be_squeezed() -> bool:
	return true


func gripped(arm: FrameArm) -> void:
	in_claw = arm
	_flung = 0.0
	_flung_by = arm.frame.driver()
	_laser.visible = false
	if _move:
		_move.cancel()
		_move = null
	FrameArm.pass_by(self, arm.frame, true)


func grip_to(at: Vector3, way: Basis, v: Vector3) -> void:
	global_position = at + (global_position - aim_point())
	if body_model:
		rotation.y = atan2(-way.z.x, -way.z.z) + PI
		body_model.stance = "swim"                        # kicking
	velocity = v


func freed(arm: FrameArm, v: Vector3, thrown: bool) -> void:
	in_claw = null
	if arm.is_inside_tree():
		get_tree().create_timer(0.5).timeout.connect(_past.bind(arm.frame))
	if body_model:
		body_model.stance = ""
	if puppet:
		return
	velocity = v
	_flung = 5.0 if thrown else 1.0
	_stun = maxf(_stun, 0.8)


func _past(f: Exoframe) -> void:
	if in_claw == null and is_instance_valid(f):
		FrameArm.pass_by(self, f, false)


## In the hand, or on the way out of it. What it meets then hurts.
func _carried(delta: float) -> void:
	_timers(delta)
	_animate(delta)
	if body_model and state != "dead":
		body_model.stance = "swim"
	if in_claw != null:
		if not is_instance_valid(in_claw) or in_claw.thing != self and in_claw.frame.runs_here():
			in_claw = null
			_flung = 1.0
		return
	var adrift := Space.adrift(global_position)
	_flung = maxf(_flung - delta, 0.0)
	_drift_t = _drift_t + delta if adrift else 0.0
	velocity.y -= GRAVITY * Space.pull(global_position) * delta
	var was := velocity
	var hit := move_and_collide(velocity * delta)
	if hit:
		var hard := -was.dot(hit.get_normal())
		velocity = was.bounce(hit.get_normal()) * 0.25
		if hard > 6.0:
			_flung = 0.0
			var who := Combat.damageable_of(hit.get_collider())
			var by: Node = _flung_by if is_instance_valid(_flung_by) else null
			if who is Enemy and who != self:
				Combat.apply(who, {"amount": hard * 5.0, "point": hit.get_position(), "dir": was.normalized(), "source": by, "kind": "thrown", "launch": was * 0.5, "headshot_ok": false})
			_smashed(hard)
			return
	elif _flung <= 0.0 and adrift and _drift_t > 6.0 and not self is SpaceFoe:
		_apply_raw(99999.0, _flung_by if is_instance_valid(_flung_by) else null, Vector3.ZERO)          # nobody comes back from there
		return
	if _flung <= 0.0 and not adrift and body_model:
		body_model.stance = ""


var _drift_t := 0.0


## Against something, at so many m/s.
func _smashed(hard: float) -> void:
	var by: Node = _flung_by if is_instance_valid(_flung_by) else null
	Sfx.play_at("kick", global_position, 4.0, 60.0)
	var r := Combat.apply(self, {"amount": hard * 7.0, "point": aim_point(), "dir": velocity.normalized(), "source": by, "kind": "thrown", "headshot_ok": false})
	if by and by.has_method("report_hit") and not r.is_empty():
		by.report_hit(self, r)


# ------------------------------------------------------------------ from behind (§7.13)

## Can `p` take it down from where they stand? From behind or beside, while it knows nothing of them.
func can_be_taken(p: Node3D) -> bool:
	if not state in Stealth.CALM or _seized or level == null or level.stealth.rules.get("takedown") != true or untouchable():
		return false
	if takedown_share() <= 0.0:
		return false
	var to := p.global_position - global_position
	if absf(to.y) > 1.3 or Vector2(to.x, to.z).length() > 2.1:
		return false
	to.y = 0.0
	return to.length() < 0.2 or (-global_basis.z).dot(to.normalized()) < 0.2


## How much of its health a blow from behind takes: 1 = all of it. "takedown" in its row: true, false or a share. By itself
## only minions with a neck go down.
func takedown_share() -> float:
	var said: Variant = def.get("takedown", rank() == "minion" and material != "machine" and not armored and not bool(def.get("turret", false)))
	return float(said) if said is float or said is int else (1.0 if said == true else 0.0)


func interact_prompt(_who: Node) -> String:
	return Lang.later("Take down") if takedown_share() >= 1.0 else Lang.later("Strike from behind")


func interact(who: Node) -> void:
	if who is ForgePlayer and can_be_taken(who):
		(who as ForgePlayer).take_down(self)


## Held from behind: it can't move or call out, and a moment later it's over.
func seize(by: Node) -> void:
	if _elsewhere(&"seize", [by]):
		return
	_seized = true
	velocity = Vector3.ZERO
	_stun = maxf(_stun, 1.0)
	_shout = 0.0
	if body_model:
		body_model.flinch()
	Sfx.play_at("swing", eye(), -10.0, 12.0)
	await get_tree().create_timer(0.28, false).timeout
	if state == "dead":
		return
	_seized = false
	if not is_instance_valid(by):              # gone in that moment
		by = null
	var share := takedown_share()
	Sfx.play_at("punch", eye(), -8.0, 14.0)
	level.stealth.takedowns += 1
	Story.emit_event("takedown", {"kind": kind, "tag": tag})
	if share < 1.0:
		_stun = maxf(_stun, 1.2)
		if by is Node3D:
			target = by
			last_seen = (by as Node3D).global_position
			_become_alert()
	var killed := _apply_raw(max_hp * share + (1.0 if share >= 1.0 else 0.0), by, Vector3.ZERO)
	if is_instance_valid(by) and by.has_method("report_hit"):
		by.report_hit(self, {"killed": killed, "dealt": max_hp * share})


func _apply_raw(amt: float, src: Node, launch: Vector3) -> bool:
	if state == "dead" or untouchable():
		return false
	hp -= amt
	var next := _next_phase()
	if not next.is_empty() and hp <= max_hp * float(next.at):
		hp = max_hp * float(next.at)          # one big hit can't skip a phase
		_enter_phase(next)
		return false
	if boss:
		_bar()
	if hp <= 0.0:
		_die(src, launch)
		return true
	if launch.length() > 9.0 and not armored and not bool(def.get("dazable", false)):
		velocity += launch * THROWN
		_stun = maxf(_stun, 0.8)
	elif launch.length() > 9.0 and bool(def.get("dazable", false)):
		_stun = maxf(_stun, 1.2)
	return false


func _react(p: Vector3, dir: Vector3, amt: float, head: bool, info := {}) -> void:
	_flinch = 0.25
	if body_model:
		body_model.flash(0.45 if info.get("light") == true else 1.0)
		if amt > 10.0:
			body_model.flinch()
	match material:
		"organic":
			Blood.hit(self, info, amt, amt >= 18.0 or head or amt >= hp, blood_color())
			Sfx.play_at("hit_flesh", p, -2.0)
		"synthetic":
			Fx.coolant(self, p, dir, amt >= 18.0 or head)
			if Blood.on():
				Blood.hit(self, info, amt, amt >= 18.0 or head or amt >= hp, blood_color())
			Sfx.play_at("hit_metal", p, -4.0)
		_:
			Fx.sparks(self, p, -dir)
			Sfx.play_at("hit_metal", p, -2.0)


## What comes out of this one: "blood" in its row, or red for the living and coolant for machines.
func blood_color() -> Color:
	if def.has("blood"):
		return Color(def.blood)
	return Blood.RED if material == "organic" else Blood.COOLANT


func _die(killer: Node, launch: Vector3) -> void:
	state = "dead"
	if not puppet:
		Wires.fire(self, str(opts.get("wire", "")))
		if PlayScene.hosting() and PlayScene.here.foes:
			PlayScene.here.foes.left(self, killer, launch)
	if level:
		level.stealth.lost_sight(self, 0.0)
	_laser.visible = false
	if _move:
		_move.cancel()
		_move = null
	if _beam:
		_beam.visible = false
	for p in plates:
		p.drop(_lost)
	collision_layer = 0
	collision_mask = 0
	Sfx.play_at("robot_die" if material != "organic" else "death", eye(), 0.0)
	var vel := velocity + launch.limit_length(16.0) * 0.8
	if _lost:
		pass                          # nobody sees it land
	elif body_model:
		var rag := body_model.make_ragdoll(vel, 3.0)
		if level:
			level.stealth.fell(self, rag)
		if material == "machine":
			Blood.fallen(rag, blood_color(), 0.0, 0)      # shoved about, but dry
		else:
			Blood.fallen(rag, blood_color(), randf_range(1.4, 2.0) * float(def.get("scale", 1.0)))
	elif material == "machine":
		_gone_up()
	if not _lost and randf() < float(def.get("drop_chance", 0.35)) and not weapon.is_empty() and Registry.weapons.has(weapon.key):
		var pk := Pickup.new()
		pk.kind = "weapon"
		pk.id = weapon.key
		get_tree().current_scene.add_child(pk)
		pk.global_position = global_position + Vector3.UP * 0.1
	for l: Dictionary in def.get("loot", []):
		if (not _lost or l.has("quest")) and randf() < float(l.get("chance", 0.25)) and (not l.has("quest") or Story.is_active(l.quest)):
			var li := Pickup.new()
			li.kind = str(l.get("kind", "item"))                  # or ammunition, health, armour: everybody finds their own
			li.id = l.get("item", "")
			li.amount = float(l.get("count", 1))
			get_tree().current_scene.add_child(li)
			li.global_position = (level.falls.spot(self)[0] if _lost and level else global_position) + Vector3(randf_range(-0.5, 0.5), 0.1, randf_range(-0.5, 0.5))
	if boss:
		HUD.boss(self, "", -1.0)
	for e in (get_tree().get_nodes_in_group("enemy") if not puppet and (level == null or level.stealth.rules.get("bodies") != true) else []):       # or else they have to find it
		var en := e as Enemy
		if en != self and en.state != "dead" and en.state != "chase" and en.global_position.distance_to(global_position) < 20.0:
			if en._can_see_point(global_position + Vector3.UP):
				en.last_seen = global_position
				en.state = "search"
				en._search = en._search_time()
	Story.emit_event("enemy_killed", {"kind": kind, "tag": tag})
	died.emit(self, killer)
	remove_from_group("combatant")
	queue_free()


func _gone_up() -> void:
	Fx.explosion(self, global_position + Vector3.UP, 2.5)


func _can_see_point(p: Vector3) -> bool:
	return Combat.line_clear(get_world_3d().direct_space_state, eye(), p, [self])


## Impairments other code can call (§7.3).
func stun(sec: float) -> void:
	if _elsewhere(&"stun", [sec]):
		return
	_stun = maxf(_stun, sec)


func blind(sec: float) -> void:
	if _elsewhere(&"blind", [sec]):
		return
	_blind = maxf(_blind, sec)


func emp(sec: float) -> void:
	if _elsewhere(&"emp", [sec]):
		return
	if material != "organic":
		_stun = maxf(_stun, sec)
	else:
		_blind = maxf(_blind, sec * 0.4)


func alert_to(pos: Vector3) -> void:
	if _elsewhere(&"alert_to", [pos]):
		return
	last_seen = pos
	_become_alert()


func _spd() -> float:
	return float(def.get("speed", 4.0)) * float(opts.get("quick", 1.0)) * (_slow_k if _slow_t > 0.0 else 1.0) * (wading.mult() if wading and def.get("swims", false) != true else 1.0) * (level.weather.pace(global_position) if level and level.weather else 1.0)


func slow(sec: float, k: float) -> void:
	if _elsewhere(&"slow", [sec, k]):
		return
	_slow_t = maxf(_slow_t, sec)
	_slow_k = k


## Burning people run around in a panic (§6.11). Bosses and machines don't.
func panic(sec: float) -> void:
	if boss or material == "machine" or bool(def.get("turret", false)) or puppet:
		return
	_panic_t = maxf(_panic_t, sec)
	_laser.visible = false
	_burst_left = 0
	_panic_goal = global_position


func _panic(delta: float) -> void:
	if global_position.distance_to(_panic_goal) < 1.2 or _path.is_empty():
		_panic_goal = level.random_point_near(global_position, 7.0) if level else global_position + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
		_set_path(_panic_goal)
	_follow_path(_spd() * 1.2, delta)
	if body_model:
		body_model.flinch()
	if _panic_t <= 0.0:
		state = "chase" if target else "search"


# ------------------------------------------------------------------ moves and phases (§7.12)

func _learn(rows: Array) -> void:
	if _move:
		_move.cancel()
		_move = null
	_moves = rows.map(func(r: Dictionary) -> EnemyMove: return EnemyMove.create(self, r))


## Starts one of its special moves if one is ready and the target is where it wants them.
func _pick_move() -> bool:
	if _moves.is_empty() or _melee_t > 0.0 or not is_on_floor():
		return false
	var d := target.global_position.distance_to(global_position)
	var can := _moves.filter(func(m: EnemyMove) -> bool: return m.fits(d))
	if can.is_empty():
		return false
	_move = can.pick_random()
	_burst_left = 0
	_laser_t = 0.0
	_laser.visible = false
	_move.start()
	return true


## Nothing hurts it now: it's changing phase, or somebody is still guarding it.
func untouchable() -> bool:
	return _shift_t > 0.0 or _guard != ""


func _next_phase() -> Dictionary:
	var list: Array = def.get("phases", [])
	return list[phase - 1] if phase - 1 < list.size() else {}


func _bar() -> void:
	HUD.boss(self, str(def.get("name", kind)), maxf(hp, 0.0) / max_hp, Color(0.55, 0.6, 0.7) if untouchable() or plates_left() > 0 else UiKit.DANGER,
		(def.get("phases", []) as Array).map(func(p: Dictionary) -> float: return float(p.at)))


## Its health is down to a phase's "at": it stops, takes in what the row says, and goes on differently.
func _enter_phase(p: Dictionary) -> void:
	show_phase(phase + 1)
	if PlayScene.hosting():
		PlayScene.here.show_all("phase", [PlayScene.id_of(self), phase])
	_shift_t = float(p.get("pause", 1.2))
	_stun = 0.0
	_burst_left = 0
	_cool = 0.5
	if p.has("wave"):
		var guards := call_wave(p.wave, "guard:%d" % get_instance_id() if p.get("guard", false) == true else "")
		if p.get("guard", false) == true and guards > 0:
			_guard = "guard:%d" % get_instance_id()
			_guard_t = 1.0
			_show_bubble(true)
	if str(p.get("event", "")) != "":
		Story.emit_event(str(p.event), {})
	Story.emit_event("boss_phase", {"kind": kind, "tag": tag, "phase": phase})
	if MissionDirector.current:
		MissionDirector.current.radio_event("phase:%s:%d" % [kind, phase])
	phase_changed.emit(self, phase)
	if boss:
		_bar()


## What a phase changes about it, and how that looks. `quietly`: it had happened before we came.
func show_phase(n: int, quietly := false) -> void:
	phase = n
	var p: Dictionary = (def.get("phases", []) as Array)[n - 2]
	_laser.visible = false
	for k: String in p:
		if not k in ["at", "pause", "wave", "guard", "say", "shove", "event"]:
			def[k] = p[k]
	material = def.get("material", "organic")
	_shield = maxf(_shield, float(p.get("shield_hp", 0.0)))
	if p.has("weapon"):
		weapon = Registry.weapon(str(p.weapon))
		_arm()
	if p.has("tint") and body_model:
		body_model.set_tint(Color(p.tint))
	if p.has("moves") or _move:
		_learn(def.get("moves", []))
	if quietly:
		return
	if body_model:
		body_model.flash()
		body_model.stance = "raise"
	Sfx.play_at("enemy_alert", eye(), 4.0)
	Game.shake(0.4, global_position, 30.0)
	_shove(float(p.get("shove", 5.0)))
	if p.has("say"):
		DialogueRunner.radio(str((Registry.enemies.get(kind, def) as Dictionary).get("name", kind)), str(p.say))


## Whoever is close is pushed out of the way, unhurt.
func _shove(radius: float) -> void:
	if radius <= 0.0:
		return
	Fx.ring(self, global_position, radius, Color(1.0, 0.9, 0.7), 0.3)
	for t: Node3D in _targets():
		var away := t.global_position - global_position
		away.y = 0.0
		if away.length() < radius and t is CharacterBody3D and PlayScene.mine(t):
			(t as CharacterBody3D).velocity += away.normalized() * 9.0 + Vector3.UP * 4.0
			if t.get("momentum") != null:
				t.set("momentum", true)


## Sends for help: a wave of the level's by name, or one described here. In a mission it comes from the wave
## spawns, elsewhere from round about. Returns how many are coming.
func call_wave(wave_: Variant, tag_ := "") -> int:
	if MissionDirector.current:
		var waves := MissionDirector.current.wave_game()
		if waves and wave_ is Dictionary:                # there they belong to the wave that's on, and it isn't over without them
			return waves.call_in(wave_, tag_)
		return MissionDirector.current.spawn_wave(wave_, "", tag_)
	if not wave_ is Dictionary or level == null:
		return 0
	var kinds: Array = wave_.get("kinds", [kind])
	for i in int(wave_.get("count", 3)):
		var e := Enemy.create(str(kinds[i % kinds.size()]), {"tag": tag_})
		e.wave = true
		e.area = area
		level.entities.add_child(e)
		e.global_position = level.random_point_near(global_position, 8.0) + Vector3.UP * 0.1
		if is_instance_valid(target):
			e.alert_to(target.global_position)
	return int(wave_.get("count", 3))


func _check_guard(delta: float) -> void:
	_guard_t -= delta
	if _guard_t > 0.0:
		return
	_guard_t = 0.3
	if MissionDirector.current and MissionDirector.current.expects(_guard):
		return
	if get_tree().get_nodes_in_group("enemy").any(func(e: Enemy) -> bool: return e.is_alive() and e.tag == _guard):
		return
	_guard = ""
	_show_bubble(false)
	Sfx.play_at("glass", eye(), 2.0)
	if boss:
		_bar()


## The shell around it while it's guarded.
func _show_bubble(yes: bool) -> void:
	if is_instance_valid(_bubble):
		_bubble.queue_free()
	_bubble = null
	if not yes:
		return
	_bubble = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = float(def.get("height", 1.8)) * 0.62
	s.height = s.radius * 2.0
	s.radial_segments = 16
	s.rings = 8
	_bubble.mesh = s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.6, 0.85, 1.0, 0.22)
	m.rim_enabled = true
	_bubble.material_override = Fx.keep(m)
	_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bubble.position.y = float(def.get("height", 1.8)) * 0.5
	add_child(_bubble)


## Elevators, in a level that lets enemies use them (GridLevel.ai_elevators): wait for it, get in, ride.
func _ride_elevator(lift: Dictionary, speed: float, delta: float) -> void:
	var el: Elevator = lift.el
	if el.done(self, lift.to):
		_path_i = lift.after
		return
	var to := el.lead(self, lift.from, lift.to)
	if to == Vector3.INF:
		velocity.x = move_toward(velocity.x, 0, 25.0 * delta)
		velocity.z = move_toward(velocity.z, 0, 25.0 * delta)
		if not el.holds(self):
			_face(el.global_position, delta, 8.0)
		return
	var dir := to - global_position
	dir.y = 0
	dir = dir.normalized()
	velocity.x = move_toward(velocity.x, dir.x * speed * 0.6, 25.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed * 0.6, 25.0 * delta)
	_face(global_position + dir, delta, 8.0)
