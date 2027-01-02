class_name ForgePlayer
extends CharacterBody3D
## The playable body (BERT-FORGE §4, §5, §8, §12): boomer-shooter movement with the parkour layer
## (latched sprint, slide, slide-jump momentum, wall kicks with wall memory, enemy / door kicks,
## window hurdles, mantling, charged jump and dodge roll flags), Reflex Time, damage, interaction,
## and first / third-person presentation. Driven by an ActorBrain, so bots use it too.

@warning_ignore("unused_signal")     # the weapon handler says it
signal fired(pos: Vector3)
signal died(who: ForgePlayer, killer: Node)
signal hit_confirmed(headshot: bool, killed: bool)
signal damaged(amount: float, from_pos: Vector3)
signal interact_pressed
signal respawned
signal view_changed(mode: String)
signal struck(target: Node, result: Dictionary)        # a hit of ours has done something
signal went_down(who: ForgePlayer)
signal got_up(who: ForgePlayer)
signal helped_up(who: ForgePlayer)                     # we have got somebody back on their feet
signal earned(points: int)                             # or spent, below 0

# --- tuning (§4.1). Keep these as defaults; profiles scale them.
const WALK := 8.0
const SPRINT := 10.5
const ADS_SPEED := 4.8
const JUMP := 6.2
const GRAVITY := 20.0
const ACCEL := 70.0
const AIR_ACCEL := 22.0
const HIP_FOV := 82.0
const ADS_FOV := 58.0
const RADIUS := 0.35
const HEIGHT := 1.8
const HEIGHT_CROUCH := 1.2
const HEAD_STAND := 1.62
const HEAD_CROUCH := 1.02
const SLIDE_TIME := 1.7
const SLIDE_BOOST := 1.25
const SLIDE_FRICTION := 4.2
const MAX_KICKS := 3
const KICK_MIN := 9.5
const WALL_MEMORY := 0.25
const MANTLE_REACH := 2.7
const MANTLE_TIME := 0.5
const REFLEX_SCALE := 0.3
const REFLEX_DRAIN := 16.0
const REFLEX_REGEN := 4.0
const COYOTE := 0.12
const REACH_BUFFER := 300        # ms
const JUMP_BUFFER := 0.12
const CATCH := 0.25              # an edge is caught if it's no higher than this above where they jumped from
const CATCH_HIGH := 2.3          # and that much if it's a platform's
const GRUDGE := 6.0              # seconds after a hit in which a fall counts for whoever dealt it
const CRAWL := 1.3               # m/s, on the floor
const SKIPS := 4                 # whoever goes on for so many steps between two turns (light) moves only at every other one of them
const ABILITIES: Array[String] = ["ability_1", "ability_2", "ability_3", "ability_4", "ability_5"]
const HURDLE_SIDE := LevelData.CELL * 0.5 - RADIUS - 0.15      # how far from the middle of a window they can go through it

# --- identity
var char_id := ""
var profile := {}
var team := Combat.TEAM_PLAYER
var display_name := "Player"
var brain: ActorBrain
var input := ActorInput.new()
var is_local := true               # has the camera, HUD and drives Reflex Time
var puppet := false                # network copy: transform is set from outside
var reflex_enabled := true
var can_reflex := true             # the game or the character has it at all
var camera_mode := "fp"            # current view
var allowed_views := "toggle"      # fp | tp | toggle
var look_mult := 1.0

# --- tuning that games set from data (manifest MOVEMENT, overridden per character profile)
var walk := WALK
var sprint := SPRINT
var ads_speed := ADS_SPEED
var jump_velocity := JUMP
var gravity := GRAVITY
var can_slide := true
var can_wall_kick := true
var can_mantle := true
var can_kick := true            # jump-kicks off enemies and kicking doors open
var can_hurdle := true
var ledges := "jumps"            # what they pull themselves up on in a fall: jumps (an edge they nearly made) | all | none

# --- vitals
var max_hp := 100.0
var hp := 100.0
var damage_scale := 1.0          # scales all damage this body deals to others (bot difficulty)
var bot_scale := 1.0             # and once more what it does to a bot
var away := false                # a bot nobody can see: played by numbers, without a body (FarPlay)
var light := 0                   # a bot that isn't close to anybody: so many steps it goes on as it was between two turns of its own (FarPlay)
var _idle := 0                   # how many of them are left
var _owed := 0                   # and how many of them it hasn't moved for yet
var _fell := 0.0                 # seconds of falling it has had in them already
var _rest := 0.0                 # seconds of steps without a turn
var armor := 0.0
var keys := {}
var gauge := 100.0
var gauge_max := 100.0
var meter := 0.0                   # optional second meter (profile "meter")
var dead := false
var kills := 0
var deaths := 0
var score := 0                     # points to spend (a wave game)
var fury := 1.0                    # how many times as much what they do hurts enemies, for a while (WaveBoons)
var _using := INF                  # seconds until the key that's held uses the same thing again
var perks := {}                    # what they've bought with them: id -> row
var recover := 0.0                 # health a second that comes back by itself...
var recover_after := 5.0           # ...once nothing has hurt them for so many seconds (a wave game)
var _calm := 0.0
var downs := false                 # what would kill them only puts them on the floor, for a friend to help up (§7.14)
var down := false                  # that's where they are: dead for everybody else, but not for good
var down_t := 0.0                  # seconds left of that (a Companion's: until they get up)
var helping: ForgePlayer           # who we're getting back on their feet
var help_t := 0.0

# --- movement state
var yaw := 0.0
var pitch := 0.0
var sprinting := false
var aiming := false
var crouch_amt := 0.0
var sliding := false
var slide_t := 0.0
var slide_speed := 0.0
var slide_dir := Vector3.ZERO
var slide_air := 0.0
var momentum := false
var kicks := 0
var kick_bonus := 0
var wall_n := Vector3.ZERO
var wall_v := Vector3.ZERO
var wall_t := 0.0
var _stood := Vector3.INF          # where they last stood with nothing wrong (_out_of_walls)
var _walled := 0
var _wall_look := randf() * 0.25
var idle_t := 0.0
var coyote_t := 0.0
var jump_buffer := 0.0
var rolling := false
var roll_t := 0.0
var _roll_speed := 9.2
var _roll_len := 0.38
var roll_dir := Vector3.ZERO
var iframe_t := 0.0
var stun_t := 0.0
var slow_t := 0.0
var slow_k := 1.0
var flash_t := 0.0
var charging := false
var charge_t := 0.0
var mantling := false
var hurdling := false
var _move_t := 0.0
var _move_from := Vector3.ZERO
var _move_mid := Vector3.ZERO
var _move_to := Vector3.ZERO
var _move_len := 0.5
var _tap_dir := Vector2.ZERO
var _tap_time := 0
var _prev_move := Vector2.ZERO
var _was_floor := true
var _air_t := 0.0
var _carried := Vector3.ZERO     # how fast the floor they last stood on was moving
var _left_y := 0.0               # and how high it was
var _hold: MovingPlatform        # the platform they're pulling themselves up on
var _hold_at := Vector3.ZERO
var _foe: Node                   # who hit them last, and when
var _foe_at := -99999
var _reached := -99999           # when they last reached for something
var _grip := 0.0                 # s they still stand there with an arm round somebody's neck
var _tossed := 0.0

# --- view
var cam_roll := 0.0
var _roll_kick := 0.0
var _rushing := 0.0
var bob_t := 0.0
var step_t := 0.0
var reflex_ts := 1.0
var reflex_on := false
var focus: Node = null
var focus_prompt := ""
var hurt_flash := 0.0
var _dead_t := 0.0
var _body_yaw := 0.0
var _net_target := Transform3D()

# --- nodes
var shape: CollisionShape3D
var capsule: CapsuleShape3D
var head: Node3D
var cam: Camera3D
var body_model: VoxelCharacter
var weapons: WeaponHandler
var kit := CharacterKit.new()
var wading := Wading.new(self, null)
var climb := LadderClimb.new(self)
var swim := Swimmer.new(self)
var zip := ZipGlide.new(self)
var grapple := Grapple.new(self)
var dive := SkyDive.new(self)
var ride := Riding.new(self)
var afloat := Afloat.new(self)     # where nothing falls (§4.17)
var loose := false                 # turned any way up, in an Exoframe or afloat: where they look is their whole body's basis, and `yaw` and `pitch` only say what that would be on the ground
var carry := BodyCarry.new(self)
var survival := Survival.new(self)
var tipsy := Tipsy.new(self)       # how drunk they are, and what that does (§4.15)
var tp_cam: TPCamera
var level: GridLevel


## Sets up the character before the node enters the tree.
func setup(id: String, b: ActorBrain, local := true) -> void:
	char_id = id
	profile = Registry.character(id)
	if profile.is_empty():
		push_error("ForgePlayer: unknown character %s" % id)
	brain = b
	is_local = local
	display_name = profile.get("name", id)


func _ready() -> void:
	for g: String in _groups():
		add_to_group(g)
	collision_layer = Layers.PLAYER
	collision_mask = Layers.MOVE_MASK
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.35
	max_slides = 6
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_ADD_UPWARD_VELOCITY
	capsule = CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = HEIGHT
	shape = CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = HEIGHT * 0.5
	add_child(shape)
	head = Node3D.new()
	head.name = "Head"
	head.position.y = HEAD_STAND
	add_child(head)
	_apply_tuning()
	gauge_max = float(profile.get("gauge", 100.0))
	gauge = gauge_max
	max_hp = float(profile.get("hp", 100.0))
	hp = max_hp
	_build_body()
	if brain == null:
		brain = ActorBrain.new()
	brain.body = self
	if brain.get_parent() == null:
		add_child(brain)
	weapons = WeaponHandler.new()
	weapons.name = "Weapons"
	weapons.player = self
	add_child(weapons)
	kit.setup(self, profile.get("abilities", []))
	for g in get_tree().get_nodes_in_group("level"):
		level = g
	if level:
		survival.begin(level.data)
	if is_local and not puppet:
		_setup_cameras()
	weapons.give_start_kit(profile)
	yaw = rotation.y


func _groups() -> Array:
	return ["player", "combatant"]


func _build_body() -> void:
	var model: String = profile.get("body", char_id)
	body_model = BodyUtil.make_body("characters", model, profile.get("rig", ""))
	if body_model:
		body_model.name = "Body"
		body_model.rotation.y = PI
		add_child(body_model)
	else:
		push_warning("ForgePlayer: no body '%s' (voxel models: run game/tools/gen_assets.gd)" % model)
		var mi := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = RADIUS
		cm.height = HEIGHT
		mi.mesh = cm
		mi.position.y = HEIGHT * 0.5
		add_child(mi)


func _setup_cameras() -> void:
	cam = Camera3D.new()
	cam.name = "Camera"
	cam.fov = float(Game.settings.fov)
	cam.near = 0.04
	cam.far = GridLevel.sight(get_tree())
	cam.cull_mask = 0xFFFFF & ~Layers.R_VIEWMODEL
	head.add_child(cam)
	camera_mode = "fp"
	_allow_views()
	_apply_view()
	if is_local:
		Game.settings_changed.connect(func() -> void:
			if _allow_views():
				_apply_view())


## Which cameras this player may use: the level says, or the character, the game, or the player's setting.
## Returns true if the one in use had to change.
func _allow_views() -> bool:
	allowed_views = profile.get("camera", Registry.camera_mode if Registry.camera_mode != "" else Game.settings.camera_mode)
	if level and level.data.meta.has("camera"):
		allowed_views = level.data.meta.camera
	if allowed_views != "fp" and tp_cam == null:
		tp_cam = TPCamera.new()
		tp_cam.target = self
		add_child(tp_cam)
	var was := camera_mode
	if allowed_views != "toggle":
		camera_mode = allowed_views
	return camera_mode != was


func _apply_view() -> void:
	var tp := camera_mode == "tp" and tp_cam != null
	if cam:
		cam.current = not tp
	if tp_cam:
		tp_cam.set_active(tp)
	if body_model:
		_set_body_visible(tp or not is_local)
	if weapons:
		weapons.on_view_changed(tp)
	view_changed.emit(camera_mode)


func _set_body_visible(v: bool) -> void:
	if body_model == null:
		return
	body_model.show_body(v)


func toggle_view() -> void:
	if allowed_views != "toggle" or tp_cam == null:
		return
	camera_mode = "tp" if camera_mode == "fp" else "fp"
	_apply_view()


func active_camera() -> Camera3D:
	if camera_mode == "tp" and tp_cam:
		return tp_cam.camera
	return cam


# ------------------------------------------------------------------ cutscenes

## Which way the body faces (radians, 0 = -z).
func facing() -> float:
	return rotation.y


func set_facing(y: float) -> void:
	yaw = y
	rotation.y = y
	_body_yaw = 0.0
	if body_model:
		body_model.rotation.y = PI


## A cutscene takes over: no input, weapons or movement of our own, and the body shows even in
## first person. take_damage() ignores hits while one runs.
func enter_cutscene() -> void:
	velocity = Vector3.ZERO
	sprinting = false
	sliding = false
	rolling = false
	momentum = false
	mantling = false
	hurdling = false
	aiming = false
	crouch_amt = 0.0
	climb.on = null
	zip.let_go()
	grapple.let_go()
	carry.drop()
	focus = null
	focus_prompt = ""
	input.clear()
	set_physics_process(false)
	if tp_cam:
		tp_cam.set_active(false)
	if weapons:
		weapons.on_view_changed(true)
	_set_body_visible(true)
	if body_model:
		body_model.move_speed = 0.0
		body_model.crouching = false
		body_model.aiming = false
		body_model.aim_both = false
		body_model.combat = false


## Back to the player, looking the way the scene left them facing.
func leave_cutscene() -> void:
	set_physics_process(true)
	yaw = rotation.y
	pitch = 0.0
	head.rotation.x = 0.0
	input.clear()
	_apply_view()


## Where shots come from and which way they go: the camera in first person, the third-person
## camera's ray in third person, the head for bots (crosshair is always the truth, §6.3 / §12.3).
func aim_transform() -> Transform3D:
	var c := active_camera()
	if c and is_local:
		return c.global_transform
	return head.global_transform


# ------------------------------------------------------------------ main loop (§4.9)

func world_scale() -> float:
	return Game.world_time_scale() if is_local and reflex_enabled else 1.0


func _physics_process(delta: float) -> void:
	if puppet:
		_puppet_update(delta)
		return
	if _idle > 0 and not dead and not mantling and not hurdling:      # on as they were: looking about and deciding can wait
		_go_on(delta)
		return
	delta += _rest
	_rest = 0.0
	_idle = 0
	var fell := _fell
	_fell = 0.0
	var real := delta / maxf(Game.world_time_scale(), 0.01)
	brain.think(input, real)
	if dead:
		_dead_update(delta, real)
		return
	_apply_look()
	if input.just_pressed("toggle_view"):
		toggle_view()
	if input.just_pressed("swap_shoulder") and tp_cam:
		tp_cam.shoulder_side *= -1.0
	if mantling or hurdling:
		_update_scripted_move(real)
		weapons.update(delta, real)
		_update_camera(real)
		return
	_update_status(real)
	wading.level = level if is_instance_valid(level) else null
	wading.tick(real)
	survival.tick(real)
	var sky := level.weather if wading.level and level.weather and level.weather.on else null
	if ride.tick(delta, real) or afloat.tick(delta, real) or dive.tick(delta, real) or grapple.tick(delta, real) or climb.tick(delta, real) or swim.tick(delta, real) or zip.tick(delta, real):
		_held_up(delta, real)
		if swim.active:
			_idle = light
		return
	carry.tick(real)
	aiming = input.is_held("aim") and weapons.can_aim() and not rolling and carry.rag == null
	_update_sprint(real)
	_update_reflex(real)
	var boost := reflex_move_boost()
	var dir := tipsy.wander(_wish_dir())
	_maybe_start_slide()
	_update_crouch(real)
	_detect_dodge(real)
	var speed := _base_speed() * boost * lerpf(1.0, 0.5, crouch_amt if not sliding else 0.0) * _status_mult() * kit.move_mult() * wading.mult() * survival.pace()
	if sky and is_on_floor():
		speed *= sky.pace(global_position)
	if charging:
		speed *= 0.35
	var on_floor := is_on_floor()
	if rolling:
		_update_roll(real, boost)
	elif sliding:
		_update_slide(dir, real, boost)
	elif momentum and not on_floor:
		_bend_momentum(dir, real)
	else:
		var push := sky.push(global_position, not on_floor) if sky and (dir != Vector3.ZERO or not on_floor) else Vector3.ZERO
		_accelerate(dir * speed + push + (Vector3.ZERO if on_floor else _carried), (ACCEL * (sky.grip(global_position) if sky else 1.0) if on_floor else AIR_ACCEL) * boost, delta)
	kit.tick(real)
	if not hands_busy():
		_ability_input()
		_toss(real)
	_contextual_jump(real)
	if not on_floor:
		velocity.y -= gravity * (delta - fell)
		_air_t += real
	else:
		_air_t = 0.0
	_crash_through_windows()
	if on_floor:
		_carried = Vector3(get_platform_velocity().x, 0, get_platform_velocity().z)
		_left_y = global_position.y
	var pre_vel := velocity
	move_and_slide()
	_remember_wall(pre_vel, real)
	if can_mantle and not is_on_floor() and kicks >= 2:
		_try_mantle(pre_vel)
	elif ledges != "none" and not is_on_floor() and velocity.y < 1.0 and _wish_dir() != Vector3.ZERO:
		_catch_ledge()
	_landing(pre_vel)
	_out_of_walls(real)
	_update_camera(real)
	_footsteps(real)
	weapons.update(_weapon_delta(delta), real)
	if is_local:
		_update_interact()
	_update_body_model(real)
	_idle = 0 if sliding or rolling or mantling or hurdling else light


## A step between two turns: nothing but moving, and falling (light).
func _go_on(delta: float) -> void:
	_idle -= 1
	_rest += delta
	_owed += 1
	if light >= SKIPS and _owed < 2 and _idle > 0:
		return
	if not is_on_floor() and not swim.active:
		velocity.y -= gravity * delta * _owed
		_fell += delta * _owed
	var pre_vel := velocity
	velocity *= _owed
	move_and_slide()
	velocity /= _owed
	_owed = 0
	if is_on_floor() != _was_floor and not swim.active:
		_landing(pre_vel)


## The rest of a frame on a ladder, a zipline or a rope, swimming or in a vehicle, where they move by themselves.
func _held_up(delta: float, real: float) -> void:
	carry.drop()
	aiming = input.is_held("aim") and weapons.can_aim() and not hands_busy()
	_update_sprint(real)
	_update_reflex(real)
	_update_crouch(real, false)
	kit.tick(real)
	if not hands_busy() and ride.on == null:
		_ability_input()
		if afloat.on:
			_toss(real)
	_air_t = 0.0
	coyote_t = 0.0
	_update_camera(real)
	weapons.update(_weapon_delta(delta), real)
	if is_local:
		_update_interact()
	_update_body_model(real)


## Hanging from something, with a hand free.
func hangs() -> bool:
	return zip.on != null or grapple.holds


## Holding on to a ladder, under water, in the air under a canopy, carrying somebody, or at the wheel: no weapons, no abilities.
func hands_busy() -> bool:
	return climb.on != null or swim.under or carry.rag != null or dive.how != SkyDive.NONE or ride.on != null and not ride.shoots()


func _apply_look() -> void:
	if loose:                                 # Riding and Afloat do that
		return
	yaw -= input.look.x
	pitch = clampf(pitch - input.look.y, -1.5, 1.5)
	if stun_t > 0.0:
		yaw += randf_range(-0.004, 0.004)
	rotation.y = yaw
	head.rotation.x = pitch


func _wish_dir() -> Vector3:
	var m := input.move
	if m.length() > 1.0:
		m = m.normalized()
	return (global_basis * Vector3(m.x, 0, m.y))


func hspeed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func _base_speed() -> float:
	var s := sprint if sprint_on() else walk
	if aiming and not weapons.is_melee():
		s = ads_speed
	return s * float(profile.get("speed", 1.0))


func _status_mult() -> float:
	var m := 1.0
	if stun_t > 0.0:
		m *= 0.35
	if slow_t > 0.0:
		m *= slow_k
	if carry.rag:
		m *= BodyCarry.PACE
	return m if _grip <= 0.0 else 0.0


# ------------------------------------------------------------------ sprint (§4.2)

func sprint_on() -> bool:
	return (sprinting or input.is_held("sprint")) and carry.rag == null


func _update_sprint(real: float) -> void:
	if not input.latch_sprint:
		sprinting = false             # sprint_on() goes by the key alone
	elif input.just_pressed("sprint"):
		sprinting = true
	if input.move.y > 0.5 and not aiming:
		sprinting = false
	if input.move.length() < 0.1:
		idle_t += real
		if idle_t > 0.25 and not aiming and not sliding and not momentum:
			sprinting = false
	else:
		idle_t = 0.0


# ------------------------------------------------------------------ crouch & slide (§4.3)

func _maybe_start_slide() -> void:
	if sliding or not can_slide or not input.just_pressed("crouch"):
		return
	if (sprint_on() or rolling) and is_on_floor() and hspeed() > 4.0 and wading.depth < 0.6:
		sliding = true
		rolling = false
		slide_t = SLIDE_TIME
		slide_speed = maxf(hspeed(), sprint * float(profile.get("speed", 1.0))) * SLIDE_BOOST
		slide_dir = Vector3(velocity.x, 0, velocity.z).normalized()
		slide_air = 0.0
		if iframe_t > 0.0:
			iframe_t += 0.35
		Sfx.play_at("slide", global_position, -4.0)
		if level:
			level.stealth.step(self, 2.0)


func _update_crouch(real: float, may := true) -> void:
	if ride.on:                               # their head is where their seat has it
		crouch_amt = 0.0
		_stands(ride.tall(), 0.1)
		return
	var want := 1.0 if may and (input.is_held("crouch") or sliding) else 0.0
	if want < crouch_amt and _ceiling_blocked():
		want = crouch_amt
	var rate := 12.0 if sliding else 7.0
	crouch_amt = move_toward(crouch_amt, want, rate * real)
	_stands(lerpf(HEIGHT, HEIGHT_CROUCH, crouch_amt))
	head.position.y = lerpf(HEAD_STAND, HEAD_CROUCH, crouch_amt) - (0.14 if sliding else 0.0)


## How tall they are for everything that runs into them. Told only when it changes: the shape is built anew every time.
func _stands(h: float, above := 0.0) -> void:
	if not is_equal_approx(capsule.height, h):
		capsule.height = h
	if not is_equal_approx(shape.position.y, h * 0.5 + above):
		shape.position.y = h * 0.5 + above


func _ceiling_blocked() -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * (capsule.height - 0.1)
	return not Combat.ray(space, from, global_position + Vector3.UP * (HEIGHT + 0.05), [self], Layers.WORLD).is_empty()


func _update_slide(dir: Vector3, real: float, boost: float) -> void:
	slide_t -= real
	slide_speed = maxf(slide_speed - SLIDE_FRICTION * real, 0.0)
	if dir.length() > 0.1:
		slide_dir = slide_dir.slerp(dir.normalized(), minf(1.5 * real, 1.0)).normalized()
	velocity.x = slide_dir.x * slide_speed * boost
	velocity.z = slide_dir.z * slide_speed * boost
	if not is_on_floor():
		slide_air += real
	else:
		slide_air = 0.0
	if slide_air > 0.15:
		sliding = false
		momentum = true            # off a ledge: keep flying at slide speed
	elif slide_t <= 0.0 or slide_speed < 3.0:
		sliding = false
	elif is_on_wall() and slide_dir.dot(-get_wall_normal()) > 0.5:
		sliding = false


# ------------------------------------------------------------------ momentum (§4.4)

func _bend_momentum(dir: Vector3, real: float) -> void:
	var hv := Vector3(velocity.x, 0, velocity.z)
	if dir.length() > 0.1 and hv.length() > 0.1:
		hv = hv.normalized().slerp(dir.normalized(), minf(1.4 * real, 1.0)).normalized() * hv.length()
		velocity.x = hv.x
		velocity.z = hv.z


func _accelerate(target: Vector3, accel: float, delta: float) -> void:
	var hv := Vector2(velocity.x, velocity.z)
	hv = hv.move_toward(Vector2(target.x, target.z), accel * delta)
	velocity.x = hv.x
	velocity.z = hv.y


# ------------------------------------------------------------------ dodge roll (profile flag)

func _detect_dodge(real: float) -> void:
	if not _has_flag("dodge_roll") or brain is BotBrain:         # a bot that stops and goes on hasn't tapped anything twice
		_prev_move = input.move
		return
	var m := input.move
	var was_idle := _prev_move.length() < 0.2
	_prev_move = m
	if m.length() < 0.6 or not was_idle:
		return
	var d := Vector2(signf(m.x) if absf(m.x) > absf(m.y) else 0.0, signf(m.y) if absf(m.y) >= absf(m.x) else 0.0)
	var now := Time.get_ticks_msec()
	if d == _tap_dir and now - _tap_time < 260 and is_on_floor() and not rolling and not sliding:
		start_roll((global_basis * Vector3(d.x, 0, d.y)).normalized())
		_tap_time = 0
	else:
		_tap_dir = d
		_tap_time = now


## Over the ground in a ball, for `sec` seconds; nothing hurts for the first `safe` of them.
func start_roll(way: Vector3, sec := 0.38, speed := 9.2, safe := 0.38) -> void:
	rolling = true
	roll_t = sec
	_roll_len = sec
	roll_dir = way
	_roll_speed = speed
	iframe_t = maxf(iframe_t, safe)
	Sfx.play_at("dash", global_position, -2.0)


func _update_roll(real: float, boost: float) -> void:
	roll_t -= real
	velocity.x = roll_dir.x * _roll_speed * boost
	velocity.z = roll_dir.z * _roll_speed * boost
	crouch_amt = 0.8
	if roll_t <= 0.0:
		rolling = false


# ------------------------------------------------------------------ abilities

func _ability_input() -> void:
	for i in 5:
		var b := ABILITIES[i]
		if input.just_pressed(b):
			if input.is_held("pair") and weapons:
				weapons.pair_slot(i + 1)
			else:
				kit.use(i)
		if input.just_released(b):
			kit.release(i)


func _has_flag(f: String) -> bool:
	return bool(profile.get(f, false))


# ------------------------------------------------------------------ jumps (§4.5 - §4.8)

func _contextual_jump(real: float) -> void:
	coyote_t = COYOTE if is_on_floor() else maxf(coyote_t - real, 0.0)
	jump_buffer = maxf(jump_buffer - real, 0.0)
	if charging:
		charge_t += real
		if not input.is_held("jump") or not is_on_floor():
			_release_charge()
		return
	var pressed := input.just_pressed("jump")
	if pressed:
		jump_buffer = JUMP_BUFFER
	if jump_buffer <= 0.0:
		return
	if pressed and kit.on_jump_pressed():
		jump_buffer = 0.0
		return
	if pressed and _has_flag("charge_jump") and is_on_floor() and not sliding:
		charging = true
		charge_t = 0.0
		jump_buffer = 0.0
		return
	if pressed and ((can_kick and _try_enemy_kick()) or (can_kick and _try_door_kick()) or (can_hurdle and _try_window()) or (can_wall_kick and _try_wall_kick())):
		jump_buffer = 0.0
		return
	if coyote_t > 0.0 and (crouch_amt < 0.5 or sliding):
		_jump()
		jump_buffer = 0.0


func _jump() -> void:
	velocity.y = jump_velocity
	coyote_t = 0.0
	if sliding:
		sliding = false
		momentum = true
	Sfx.play_at("jump", global_position, -6.0)


## Charged jump (§8.4 Striker): launch the way you're looking, up to two cells at full charge.
func _release_charge() -> void:
	charging = false
	if charge_t < 0.18:
		_jump()
		return
	var k := clampf(charge_t / 1.5, 0.0, 1.0)
	var dir := -head.global_basis.z
	var power := lerpf(jump_velocity * 1.2, 17.0, k)
	velocity = dir * power
	velocity.y = maxf(velocity.y, jump_velocity * (0.6 + k * 0.6))
	momentum = true
	kick_bonus = 3
	Sfx.play_at("kick", global_position, -2.0)
	Game.shake(0.2 + k * 0.3, self)


func charge_ratio() -> float:
	return clampf(charge_t / 1.5, 0.0, 1.0) if charging else 0.0


func _facing() -> Vector3:
	var f := -global_basis.z
	f.y = 0
	return f.normalized()


func _try_enemy_kick() -> bool:
	var me := global_position
	var fwd := _facing()
	var hv := Vector3(velocity.x, 0, velocity.z)
	var ref := hv.normalized() if hv.length() > 2.0 else fwd
	for e in _kick_targets():
		var n3 := e as Node3D
		var to := n3.global_position - me
		if absf(to.y) > 1.6:
			continue
		to.y = 0
		if to.length() > 1.8 or to.length() < 0.01:
			continue
		if to.normalized().dot(fwd) < 0.5 and to.normalized().dot(ref) < 0.5:
			continue
		if kit.on_enemy_kick(e):
			return true
		var n := -to.normalized()
		var push := float(profile.get("kick_push", 1.0))
		var launch := -n * 16.0 + Vector3.UP * 4.0
		if push > 1.0:
			launch = -head.global_basis.z * 16.0 * push * clampf(hspeed() / walk, 0.8, 1.6) + Vector3.UP * 4.0
		if e.get("armored") != true:
			var r := Combat.apply(e, {"amount": float(profile.get("kick", 16.0)), "point": n3.global_position + Vector3.UP,
				"dir": -n, "source": self, "kind": "kick", "launch": launch})
			_on_hit_result(e, r)
		var spd := maxf(hspeed() * 1.05, KICK_MIN)
		var out := (hv.bounce(n).normalized() + n * 0.6).normalized() if hv.length() > 0.5 else n
		velocity = out * spd * 0.6
		velocity.y = jump_velocity * 1.05
		momentum = true
		kicks += 1
		Game.hitstop(0.06, self)
		Game.shake(0.45, self)
		Sfx.play_at("kick", me, 4.0)
		return true
	return false


func _kick_targets() -> Array:
	var out := []
	for e in get_tree().get_nodes_in_group("combatant"):
		if e != self and is_instance_valid(e) and e.has_method("is_alive") and e.is_alive() and Combat.hostile(self, e):
			out.append(e)
	return out


func _try_door_kick() -> bool:
	if level == null:
		return false
	var d := level.door_ahead(global_position, _facing(), 2.0)
	if d and d.kick(self):
		velocity.x *= 0.4
		velocity.z *= 0.4
		velocity.y = jump_velocity * 0.5
		return true
	return false


## Low-sill windows are hurdled (glass breaks, frame stays); full ones crash open as you fly in.
func _try_window() -> bool:
	if level == null:
		return false
	var w := level.window_near(global_position, _facing(), 2.2)
	if w == null:
		return false
	var sill_rel := w.global_position.y + w.sill - global_position.y
	if w.sill <= 0.01:
		return false
	if sill_rel < 0.45 or sill_rel > 1.7:
		return false
	# straight across it, whichever way they came: in a corner of the room there's a wall beside it
	var across := w.global_basis.z * signf((w.global_position - global_position).dot(w.global_basis.z))
	var along := w.global_basis.x
	var side := clampf((global_position - w.global_position).dot(along), -HURDLE_SIDE, HURDLE_SIDE)
	var over := w.global_position + along * side
	over.y = global_position.y
	var to := _room_at(over + across * 2.0)
	if to == Vector3.INF:
		return false
	w.shatter(_facing())
	_start_scripted(global_position, over + across * 0.1 + Vector3.UP * (sill_rel + 0.5), to, 0.45)
	hurdling = true
	return true


## Somewhere they can stand, there or half a step beside it. INF: it's taken, or in a wall.
func _room_at(at: Vector3) -> Vector3:
	var q := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = RADIUS - 0.05
	body.height = HEIGHT - 0.2
	q.shape = body
	q.collision_mask = Layers.WORLD | Layers.VEHICLE
	q.exclude = [get_rid()]
	var space := get_world_3d().direct_space_state
	for i in 9:
		var p := at + (Vector3(0.4, 0, 0).rotated(Vector3.UP, (i - 1) * TAU / 8.0) if i > 0 else Vector3.ZERO)
		q.transform.origin = p + Vector3.UP * (HEIGHT * 0.5 + 0.08)
		if not (level and level.in_wall(p)) and space.intersect_shape(q, 1).is_empty():
			return p
	return Vector3.INF


## Nobody stays inside a wall, however they got there: back to where they last stood.
func _out_of_walls(real: float) -> void:
	_wall_look -= real
	if _wall_look > 0.0 or level == null:
		return
	_wall_look = 0.25
	if not level.in_wall(global_position):
		_walled = 0
		if is_on_floor():
			_stood = global_position
		return
	_walled += 1
	if _walled < 2:
		return
	_walled = 0
	velocity = Vector3.ZERO
	global_position = (_stood if _stood != Vector3.INF and _stood.distance_to(global_position) < 12.0 and not level.in_wall(_stood) else level.nearest_floor(global_position)) + Vector3.UP * 0.05


func _try_wall_kick() -> bool:
	if kicks >= MAX_KICKS + kick_bonus:
		return false
	var n := Vector3.ZERO
	var vin := Vector3.ZERO
	if wall_t > 0.0:
		n = wall_n
		vin = wall_v
	else:
		var hv := Vector3(velocity.x, 0, velocity.z)
		if hv.length() < 4.0:
			return false
		var from := global_position + Vector3.UP * 0.9
		var hit := Combat.ray(get_world_3d().direct_space_state, from, from + hv.normalized() * 1.6, [self], Layers.WORLD)
		if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.3:
			return false
		n = Vector3(hit.normal.x, 0, hit.normal.z).normalized()
		vin = hv
	if kick_bonus > 0 and vin.length() < 4.0:
		vin = _facing() * 6.0               # charged-jump kicks work off anything you face
	if vin.length() < 4.0 or vin.normalized().dot(-n) < 0.2:
		return false
	var spd := maxf(vin.length() * 1.05, KICK_MIN)
	var out := (vin.bounce(n).normalized() + n * 0.25).normalized()
	velocity = out * spd
	velocity.y = jump_velocity * 0.95
	var side := signf(global_basis.x.dot(n))
	_roll_kick = 0.12 * side
	Game.shake(0.15, self)
	Sfx.play_at("kick", global_position, -2.0)
	momentum = true
	kicks += 1
	sliding = false
	wall_t = 0.0
	return true


## Wall memory (§4.5): remember the wall normal and what you hit it at, not the zero after.
func _remember_wall(pre_vel: Vector3, real: float) -> void:
	wall_t = maxf(wall_t - real, 0.0)
	if is_on_wall():
		var n := get_wall_normal()
		n.y = 0
		if n.length() > 0.5:
			var hv := Vector3(pre_vel.x, 0, pre_vel.z)
			if wall_t <= 0.0 or hv.length() > wall_v.length():
				wall_v = hv
			wall_n = n.normalized()
			wall_t = WALL_MEMORY


func _crash_through_windows() -> void:
	if hspeed() < 5.5 or level == null:
		return
	var w := level.window_near(global_position, Vector3(velocity.x, 0, velocity.z).normalized(), 1.2)
	if w and not w.broken:
		var top := w.global_position.y + LevelData.DOOR_H
		var bottom := w.global_position.y + w.sill
		var y := global_position.y + 1.0
		if y > bottom and y < top:
			w.shatter(velocity.normalized())


# ------------------------------------------------------------------ mantle (§4.7)

func _try_mantle(pre_vel: Vector3) -> void:
	if velocity.y > 4.0:
		return
	var space := get_world_3d().direct_space_state
	var fwd := _facing()
	var feet := global_position
	var hit_lo := Combat.ray(space, feet + Vector3.UP * 1.0, feet + Vector3.UP * 1.0 + fwd * 0.9, [self], Layers.WORLD)
	if hit_lo.is_empty() or absf((hit_lo.normal as Vector3).y) > 0.3:
		return
	var face_d := (hit_lo.position as Vector3).distance_to(feet + Vector3.UP * 1.0)
	var probe := feet + fwd * (face_d + 0.6)
	var below := Combat.ray(space, probe + Vector3.UP * (MANTLE_REACH + 0.2), probe, [self], Layers.WORLD)
	if below.is_empty() or (below.normal as Vector3).y < 0.7:
		return
	var ledge: Vector3 = below.position
	if ledge.y - feet.y < 0.6:
		return
	if level and not level.is_ledge_floor(ledge):
		return
	if not Combat.ray(space, ledge + Vector3.UP * 0.1, ledge + Vector3.UP * 1.8, [self], Layers.WORLD).is_empty():
		return
	if not Combat.ray(space, feet + Vector3.UP * 1.7, Vector3(feet.x, ledge.y + 1.7, feet.z), [self], Layers.WORLD).is_empty():
		return
	var lip := Vector3(feet.x, ledge.y + 0.05, feet.z) + fwd * maxf(face_d - RADIUS - 0.05, 0.0)
	var to := _room_at(ledge + fwd * 0.45 + Vector3.UP * 0.05)
	if to == Vector3.INF:
		return
	_start_scripted(feet, lip, to, MANTLE_TIME)
	mantling = true
	Sfx.play_at("land", global_position, -4.0)


## Nearly made it: whoever falls short of an edge they jumped for, and keeps pushing towards it, pulls themselves up. Only
## what the jump was good for: an edge about as high as the one they left, or a platform a little higher.
func _catch_ledge() -> void:
	var fwd := _wish_dir()
	var feet := global_position
	var space := get_world_3d().direct_space_state
	for ahead: float in [RADIUS + 0.2, RADIUS + 0.5]:
		var p := feet + fwd * ahead
		var below := Combat.ray(space, p + Vector3.UP * 1.5, p + Vector3.UP * 0.05, [self], Layers.WORLD)
		if below.is_empty() or (below.normal as Vector3).y < 0.7:
			continue
		var ledge: Vector3 = below.position
		var deck := below.collider as MovingPlatform
		if ledge.y > _left_y + (CATCH_HIGH if deck or ledges == "all" else CATCH):
			continue
		if deck == null and level and not level.is_ledge_floor(ledge):
			continue
		if not Combat.ray(space, ledge + Vector3.UP * 0.1, ledge + Vector3.UP * 1.8, [self], Layers.WORLD).is_empty() \
				or not Combat.ray(space, feet + Vector3.UP * 1.7, Vector3(feet.x, ledge.y + 1.75, feet.z), [self], Layers.WORLD).is_empty():
			continue
		var face := Combat.ray(space, Vector3(feet.x, ledge.y - 0.1, feet.z), Vector3(p.x, ledge.y - 0.1, p.z), [self], Layers.WORLD)
		var gap := (face.position as Vector3).distance_to(Vector3(feet.x, ledge.y - 0.1, feet.z)) if not face.is_empty() else ahead
		var to := Vector3(feet.x, ledge.y + 0.05, feet.z) + fwd * (gap + 0.4)
		if deck == null:
			to = _room_at(to)
			if to == Vector3.INF:
				continue
		_start_scripted(feet, Vector3(feet.x, ledge.y + 0.05, feet.z) + fwd * maxf(gap - RADIUS - 0.05, 0.0), to, 0.2 + 0.2 * (ledge.y - feet.y))
		_hold = deck
		_hold_at = deck.place() if deck else Vector3.ZERO
		mantling = true
		Sfx.play_at("land", feet, -4.0)
		return


func _start_scripted(from: Vector3, mid: Vector3, to: Vector3, length: float) -> void:
	_hold = null
	_move_from = from
	_move_mid = mid
	_move_to = to
	_move_t = 0.0
	_move_len = length
	velocity = Vector3.ZERO
	shape.disabled = true
	sliding = false


## Mantle: 60 % hauled up the wall to the lip (ease-out), 40 % rolled forward onto the ledge.
## Hurdles use the same path with the lip over the sill.
func _update_scripted_move(real: float) -> void:
	_move_t += real / _move_len
	var u := clampf(_move_t, 0.0, 1.0)
	if u < 0.6:
		var k := u / 0.6
		k = 1.0 - (1.0 - k) * (1.0 - k)
		global_position = _move_from.lerp(_move_mid, k)
	else:
		global_position = _move_mid.lerp(_move_to, (u - 0.6) / 0.4)
	if is_instance_valid(_hold):               # it may be on its way somewhere
		global_position += _hold.place() - _hold_at
	crouch_amt = 0.7 if mantling else 0.3
	head.position.y = lerpf(HEAD_STAND, HEAD_CROUCH, crouch_amt)
	if u >= 1.0:
		shape.disabled = false
		var was_hurdle := hurdling
		mantling = false
		hurdling = false
		if was_hurdle:
			velocity = _facing() * sprint
			momentum = true
		kicks = 0


# ------------------------------------------------------------------ landing, footsteps

func _landing(pre_vel: Vector3) -> void:
	var on := is_on_floor()
	if on and not _was_floor:
		if pre_vel.y < -4.0 and wading.depth < 0.2:
			Sfx.play_at("land", global_position, clampf((-pre_vel.y - 4.0) * 0.8 - 6.0, -8.0, 4.0))
			Sfx.play_at(_step_sound(), global_position, clampf((-pre_vel.y - 4.0) * 0.8, 0.0, 6.0))
			if level:
				level.stealth.step(self, 1.5)
		if pre_vel.y < -14.0 and level:
			Game.shake(0.25, self)
		var fall := -pre_vel.y
		if fall > 22.0 and not bool(level.data.meta.get("no_fall_damage", false) if level else false):
			take_damage({"amount": (fall - 22.0) * 4.0, "kind": "fall", "point": global_position, "dir": Vector3.DOWN})
	if on and velocity.y <= 0.0:
		momentum = false
		kicks = 0
		kick_bonus = 0
	_was_floor = on


## By what they stand on: the floor of the level, or something that moves and is made of metal.
func _step_sound() -> String:
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		if hit.get_normal().y > 0.7:
			var on := hit.get_collider()
			if on is AnimatableBody3D or on is RigidBody3D or on is Vehicle:
				return Sfx.step("metal")
	return Sfx.step(level.underfoot(global_position)) if level else "footstep"


func _footsteps(real: float) -> void:
	var s := hspeed()
	if is_on_floor() and not sliding and s > 1.0:
		step_t -= real
		bob_t += real * s * 1.2
		if step_t <= 0.0:
			step_t = 3.0 / maxf(s, 1.0)
			Sfx.play_at(_step_sound(), global_position, (-4.0 if not sprint_on() else -1.0) - 7.0 * crouch_amt)
			if level:
				level.stealth.step(self, 2.0 if sprint_on() else 1.0)


# ------------------------------------------------------------------ Reflex Time (§5)

func _update_reflex(real: float) -> void:
	var want := false
	if reflex_enabled:
		var moving_fast := sprint_on() and hspeed() > 3.0
		want = (aiming and (moving_fast or sliding or hangs() or (momentum and not is_on_floor()))) or kit.wants_reflex()
		want = want and gauge > 1.0
	var drain := kit.gauge_drain()
	if want:
		gauge -= REFLEX_DRAIN * real
	elif drain <= 0.0:
		gauge = minf(gauge + REFLEX_REGEN * real, gauge_max)
	gauge = clampf(gauge - drain * real, 0.0, gauge_max)
	if want != reflex_on:
		reflex_on = want
		if is_local:
			Sfx.play("slowmo_in" if want else "slowmo_out", -4.0, 0.0)
	reflex_ts = move_toward(reflex_ts, REFLEX_SCALE if want else 1.0, 4.0 * real)
	if is_local and reflex_enabled:
		_show_reflex()


## The world's speed, its sound and its colours, as deep in Reflex Time as reflex_ts says.
func _show_reflex() -> void:
	Game.set_reflex_scale(reflex_ts)
	var depth := (1.0 - reflex_ts) / (1.0 - REFLEX_SCALE)
	AudioServer.playback_speed_scale = lerpf(1.0, 0.62, depth)
	if level and level.env:
		level.env.environment.adjustment_saturation = lerpf(1.0, 0.35, depth)
		level.env.environment.adjustment_contrast = lerpf(1.06, 1.25, depth)


## Back to normal at once (switched off in the settings while it was on).
func stop_reflex() -> void:
	if reflex_ts < 1.0:
		reflex_ts = 1.0
		_show_reflex()
	reflex_on = false


## The player keeps ~55 % of full speed in world terms while the world runs at 30 %.
func reflex_move_boost() -> float:
	if not reflex_enabled or reflex_ts >= 0.999:
		return 1.0
	var depth := (1.0 - reflex_ts) / (1.0 - REFLEX_SCALE)
	return lerpf(1.0, 0.55 / reflex_ts, depth)


## Guns cycle a bit faster than the world in Reflex Time.
func _weapon_delta(delta: float) -> float:
	if not reflex_enabled or reflex_ts >= 0.999:
		return delta
	return delta * (1.0 + (1.0 / reflex_ts - 1.0) * 0.6)


# ------------------------------------------------------------------ camera & presentation

func _update_camera(real: float) -> void:
	var target_roll := 0.0
	if ride.on:
		target_roll = ride.tilt()
	elif sliding:
		target_roll = 0.05
	elif hspeed() > 2.0:
		target_roll = -input.move.x * 0.012
	target_roll += tipsy.roll()
	_roll_kick = move_toward(_roll_kick, 0.0, real * 0.6)
	cam_roll = lerpf(cam_roll, target_roll + _roll_kick, minf(real * 10.0, 1.0))
	var ads := weapons.ads_t if weapons else 0.0
	var bob := sin(bob_t * 2.0) * 0.035 * float(Game.settings.bob) * clampf(hspeed() / 8.0, 0.0, 1.0) * (0.3 if aiming else 1.0)
	if not is_on_floor() or sliding:
		bob = 0.0
	var shake := Game.shake_amount
	var sh := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.06 if shake > 0.0 else Vector3.ZERO
	if stun_t > 0.0:
		sh += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.02
	hurt_flash = maxf(hurt_flash - real * 2.5, 0.0)
	flash_t = maxf(flash_t - real, 0.0)
	if cam:
		cam.position = Vector3(0, bob, 0) + sh
		cam.rotation.z = cam_roll
		cam.rotation.x = -weapons.viewmodel.nod() if weapons and weapons.viewmodel else 0.0
		var fov_base := float(Game.settings.fov)
		var zoom: float = weapons.ads_fov() if weapons else ADS_FOV
		cam.fov = lerpf(fov_base, zoom, ads) + (6.0 if sliding else _rush()) * (1.0 - ads)
	if tp_cam:
		tp_cam.roll = cam_roll
		tp_cam.ads = ads


## A little wider the faster they fly along a line.
func _rush() -> float:
	_rushing = lerpf(_rushing, clampf((velocity.length() - 8.0) * (0.45 if ride.on else 0.9), 0.0, 11.0 if ride.on else 7.0) if hangs() or ride.on or dive.how != SkyDive.NONE else 0.0, 0.08)
	return _rushing


func _update_body_model(real: float) -> void:
	if body_model == null:
		return
	body_model.move_speed = hspeed() if not loose else velocity.length()
	if not puppet:                             # a network copy is told what it does (set_net_state)
		body_model.stance = "float" if afloat.on else "swim" if swim.active else ("hang" if hangs() or dive.how in [SkyDive.ABOARD, SkyDive.GLIDING] else "")
	SpaceSuit.wear(body_model, body_model.stance == "float")
	body_model.airborne = not is_on_floor() and _air_t > 0.1
	body_model.crouching = (crouch_amt > 0.5 and not sliding) or sliding
	var gun := weapons != null and not weapons.is_melee()
	var firing := weapons != null and weapons.recently_fired()
	body_model.aiming = gun and (aiming or firing) and not weapons.is_dual()
	body_model.aim_both = gun and (aiming or firing) and weapons.is_dual()
	body_model.combat = weapons != null and weapons.is_melee()
	# the body faces the aim while aiming / firing, otherwise the way it moves (§12.3)
	var want := 0.0
	var hv := Vector3(velocity.x, 0, velocity.z) if not loose else Vector3.ZERO
	if not (aiming or firing or camera_mode == "fp") and hv.length() > 1.0:
		var local := global_basis.inverse() * hv
		want = atan2(-local.x, -local.z)
	_body_yaw = lerp_angle(_body_yaw, want, minf(real * 12.0, 1.0))
	body_model.rotation.y = PI + _body_yaw
	body_model.tipsy = tipsy.seen
	body_model.rotation.z = tipsy.lean() if not ride.on and climb.on == null and not swim.active else 0.0
	if not puppet:
		body_model.drinks = weapons != null and weapons.at_mouth()
	_tuck()
	if climb.on:
		climb.pose(body_model)
	if ride.on:
		ride.pose(body_model)
	if body_model.parts.has("head"):
		var hp_node: Node3D = body_model.parts.head
		hp_node.rotation.x = lerpf(hp_node.rotation.x, 0.0 if loose else -pitch * 0.5, 0.3)


## Head over heels the way they roll, round the middle of the ball they make.
func _tuck() -> void:
	body_model.position = Vector3.ZERO
	if not rolling:
		if body_model.stance == "ball":
			body_model.stance = ""
		return
	body_model.stance = "ball"
	var done := 1.0 - clampf(roll_t / _roll_len, 0.0, 1.0)
	var over := Basis(Vector3.UP.cross(global_basis.inverse() * roll_dir).normalized(), done * TAU * maxf(1.0, roundf(_roll_len / 0.45)))
	var mid := Vector3.UP * 0.5
	body_model.transform = Transform3D(over * Basis(Vector3.UP, body_model.rotation.y), mid - over * mid)


func _update_status(real: float) -> void:
	tipsy.tick(real)
	iframe_t = maxf(iframe_t - real, 0.0)
	stun_t = maxf(stun_t - real, 0.0)
	slow_t = maxf(slow_t - real, 0.0)
	_grip = maxf(_grip - real, 0.0)
	_calm += real
	if recover > 0.0 and hp < max_hp and _calm >= recover_after and survival.recovers():
		hp = minf(hp + recover * real, max_hp)


## True if this is a copy: then their own machine has been told instead.
func _elsewhere(what: StringName, args: Array) -> bool:
	if puppet and PlayScene.here:
		PlayScene.here.send_touch(self, what, args)
	return puppet


func stun(sec: float) -> void:
	if _elsewhere(&"stun", [sec]):
		return
	stun_t = maxf(stun_t, sec)


func slow(sec: float, k: float) -> void:
	if _elsewhere(&"slow", [sec, k]):
		return
	slow_t = maxf(slow_t, sec)
	slow_k = k


func flashbang(sec: float) -> void:
	if _elsewhere(&"flashbang", [sec]):
		return
	flash_t = maxf(flash_t, sec)
	if is_local:
		Sfx.muffle(sec)


# ------------------------------------------------------------------ interaction

func _update_interact() -> void:
	var best: Node = null
	var best_score := -INF
	var at := aim_transform()
	var from := head.global_position
	var fwd := -at.basis.z
	if carry.rag:                             # both hands full: all they can do is put it down
		focus = null
		focus_prompt = Lang.later("Put the body down")
		if input.just_pressed("interact"):
			interact_pressed.emit()
			carry.drop()
		return
	if ride.on:                               # out of it again, once the key has been let go
		focus = null
		focus_prompt = ""
		if input.just_pressed("frame_out" if ride.on is Exoframe else "interact"):
			interact_pressed.emit()
			ride.leave()
		return
	for n in get_tree().get_nodes_in_group("interactable"):
		var n3 := n as Node3D
		if n3 == null or not n3.is_visible_in_tree():
			continue
		var p: Vector3 = n3.hand_at(self) if n3.has_method("hand_at") else n3.global_position + Vector3.UP * 0.9
		var d := from.distance_to(p)
		if d > 2.6:
			continue
		var dot := fwd.dot((p - from).normalized())
		if dot < 0.35 and d > 1.3:
			continue
		var s := dot * 2.0 - d
		if s > best_score and n.has_method("interact_prompt") and n.interact_prompt(self) != "":
			best_score = s
			best = n
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		if e.global_position.distance_squared_to(global_position) < 6.0 and not hands_busy() and _grip <= 0.0 and e.can_be_taken(self) and fwd.dot((e.eye() - Vector3.UP * 0.3 - from).normalized()) > 0.5:
			best = e
	var line := grapple.offer()              # lights them up, whatever else is near
	if best == null and not hands_busy():
		best = zip.offer()
		if best == null:
			best = line
	if weapons and weapons.belt and is_local:                  # with a full bar: this for that
		var find := weapons.belt.offer()
		if find and (best == null or fwd.dot((find.global_position + Vector3.UP * 0.5 - from).normalized()) > 0.5):
			best = find
	focus = best
	focus_prompt = best.interact_prompt(self) if best else ""
	_using -= Game.real_delta(get_physics_process_delta_time())
	if input.just_pressed("interact"):
		interact_pressed.emit()
		_reached = Time.get_ticks_msec()
		if focus:
			_use(focus)
			_using = float(focus.keep_using) if "keep_using" in focus else INF
	elif focus and "keep_using" in focus and _using <= 0.0 and input.is_held("interact"):         # planks go up one after another
		_use(focus)
		_using = float(focus.keep_using)
	elif focus is Zipline and not is_on_floor() and Time.get_ticks_msec() - _reached < REACH_BUFFER:
		focus.interact(self)                  # a moment too early is early enough
	_keep_helping(Game.real_delta(get_physics_process_delta_time()))


## What the level belongs to another machine for is asked of that one (§16.2).
func _use(n: Node) -> void:
	if n is Pickup:                      # that's between them and their bar; the host hears that it's gone
		n.interact(self)
	elif PlayScene.here and PlayScene.here.asks_host(n):
		PlayScene.here.ask_use(n)
	else:
		n.interact(self)


## From behind, before they know (Enemy.seize).
func take_down(e: Enemy) -> void:
	_grip = 0.45
	velocity.x = 0.0
	velocity.z = 0.0
	weapons.grab(0.45)
	e.seize(self)


func _toss(real: float) -> void:
	_tossed = maxf(_tossed - real, 0.0)
	if _tossed <= 0.0 and level and level.stealth.rules.get("pebbles") == true and input.just_pressed("throw"):
		_tossed = Stealth.PEBBLE_EVERY
		level.stealth.toss(self)


# ------------------------------------------------------------------ damage (§6.8)

func is_alive() -> bool:
	return not dead


func is_combatant() -> bool:
	return true


func aim_point() -> Vector3:
	if ride.on:
		return global_position + global_basis.y * 0.85
	return global_position + global_basis.y * (1.2 if crouch_amt < 0.5 else 0.8)


func damage_mult_vs(target: Node) -> float:
	var m := kit.damage_mult_vs(target)
	var mat: Variant = target.get("material") if target else null
	if mat != null and (mat == "synthetic" or mat == "machine"):
		m *= float(profile.get("synth_bonus", 1.0))
	return m


func damage_taken_mult() -> float:
	var m := float(profile.get("armor", 1.0)) * kit.damage_taken_mult()
	if weapons and weapons.is_melee():
		m *= float(profile.get("melee_armor", 1.0))
	return m


## A network copy of us has been hit: our own machine decides, this only shows it (PlayScene.route_damage).
func show_hit(info: Dictionary) -> void:
	_bleed(info, float(info.get("amount", 0.0)))


func take_damage(info: Dictionary) -> Dictionary:
	if puppet:
		return PlayScene.here.route_damage(self, info) if PlayScene.here else {}
	if dead or iframe_t > 0.0 or Cutscene.active():
		return {}
	var src: Node = info.get("source", null)
	if src != null and src != self and is_instance_valid(src) and not Combat.hostile(src, self):
		return {}
	var amt := float(info.get("amount", 0.0)) * damage_taken_mult()
	if ride.on and ride.covered() and info.get("kind", "") in ["blast", "fire", "melee", "kick"]:
		amt *= 0.35
	var from: Vector3 = info.get("point", global_position) - (info.get("dir", Vector3.ZERO) as Vector3) * 3.0
	if src is Node3D and is_instance_valid(src):
		from = (src as Node3D).global_position
	if weapons:
		amt = weapons.block(amt, info)
	amt = kit.on_damaged(amt, from)
	if amt <= 0.0:
		return {"dealt": 0.0}
	if armor > 0.0 and not info.get("kind", "") in ["fall", "drown"]:
		var absorbed := minf(armor, amt * 0.66)
		armor -= absorbed
		amt -= absorbed
	if hp - amt <= 0.0 and kit.on_lethal(amt, from):
		return {"dealt": 0.0}
	hp -= amt
	_calm = 0.0
	var launch: Vector3 = info.get("launch", Vector3.ZERO)
	if launch.length() > 0.1:
		velocity += launch.limit_length(18.0) * 0.45
		momentum = true
	if info.has("shove"):
		velocity += info.shove as Vector3
		momentum = true
	if info.has("stun"):
		stun(float(info.stun))
	if src != null and src != self:
		_foe = src
		_foe_at = Time.get_ticks_msec()
	hurt_flash = minf(hurt_flash + amt / 40.0, 1.0)
	damaged.emit(amt, from)
	_bleed(info, amt)
	if body_model:
		body_model.flash(0.45 if info.get("light") == true else 1.0)
		body_model.flinch()
	if is_local:
		Sfx.play("hurt", -4.0)
		Game.shake(clampf(amt / 60.0, 0.05, 0.5))
	if hp <= 0.0:
		die(src)
		return {"killed": true, "dealt": amt}
	return {"killed": false, "dealt": amt}


func blood_color() -> Color:
	return Color(profile.get("blood", Blood.RED))


## Everyone sees it but the player looking out of these eyes: they have the red edges of the screen.
func _bleed(info: Dictionary, amt: float) -> void:
	if (not is_local or camera_mode == "tp") and not away:
		Blood.hit(self, info, amt, amt >= 25.0 or hp <= 0.0, blood_color())


func heal(amount: float, over_max := false) -> bool:
	var cap := max_hp * (2.0 if over_max else 1.0)
	if hp >= cap:
		return false
	hp = minf(hp + amount, cap)
	return true


## Whoever gets the credit if they fall now, null if nobody has touched them for a while.
func last_foe() -> Node:
	return _foe if is_instance_valid(_foe) and Time.get_ticks_msec() - _foe_at < GRUDGE * 1000.0 else null


## What a fall out of the level costs (Falls): never the last of it.
func fall_hurt(amount: float) -> void:
	var was := hp
	hp = clampf(hp - amount * damage_taken_mult(), minf(hp, Falls.LEAST), hp)
	hurt_flash = minf(hurt_flash + 0.4, 1.0)
	damaged.emit(was - hp, global_position)
	if body_model:
		body_model.flash()
	if is_local:
		Sfx.play("hurt", -4.0)


## Cold, hunger and thirst (Survival): no armour helps, and nobody dodges it.
func need_hurt(amount: float) -> void:
	hp -= amount
	_calm = 0.0
	hurt_flash = minf(hurt_flash + 0.2, 1.0)
	damaged.emit(amount, global_position)
	if is_local:
		Sfx.play("hurt", -10.0)
	if hp <= 0.0:
		die(null)


## A bot goes out of everybody's sight, or comes back into it. The body is still there, but it does nothing and nobody bumps into it.
func set_away(off: bool) -> void:
	if away == off:
		return
	away = off
	if off:
		if ride.on == null:                # in a vehicle they stay in it (FarPlay)
			stand_still()
		iframe_t = 0.0                     # nothing counts down from here on: they'd never be hurt again
	visible = not off
	process_mode = Node.PROCESS_MODE_DISABLED if off else Node.PROCESS_MODE_INHERIT
	if not off:
		if ride.on == null:
			settle()
		if weapons and weapons.stale:
			weapons._refresh_models()


## They've been put somewhere by numbers: onto the floor that is there, and out of whatever they'd be standing in.
func settle() -> void:
	if level == null or not is_inside_tree():
		return
	var at := global_position
	var hit := Combat.ray(get_world_3d().direct_space_state, at + Vector3.UP * 1.4, at + Vector3.DOWN * 1.2, [self], Layers.WORLD)
	if not hit.is_empty():
		at.y = (hit.position as Vector3).y
	var free := _room_at(at + Vector3.UP * 0.05)
	global_position = free if free != Vector3.INF else level.nearest_floor(at) + Vector3.UP * 0.05


## Out of whatever they were doing: they've been put somewhere.
func stand_still() -> void:
	ride.leave()
	velocity = Vector3.ZERO
	mantling = false
	hurdling = false
	shape.disabled = false
	sliding = false
	rolling = false
	charging = false
	momentum = false
	climb.on = null
	zip.let_go()
	grapple.let_go()
	dive.stop()
	velocity = Vector3.ZERO
	_carried = Vector3.ZERO
	_was_floor = true


# ------------------------------------------------------------------ down, and up again (§7.14)

## On the floor: out of the fight, but a friend can get them back on their feet before their time is up.
func _go_down() -> void:
	dead = true
	down = true
	deaths += 1
	down_t = Coop.num("down")
	hp = 0.0
	carry.drop()
	stand_still()
	helping = null
	if is_local:
		Sfx.muffle(1.0)
		Game.set_reflex_scale(1.0)
		AudioServer.playback_speed_scale = 1.0
		HUD.banner("You're down", "Somebody has to help you up", UiKit.DANGER)
	show_down()


## What that looks like, on every machine.
func show_down() -> void:
	dead = true
	down = true
	collision_layer = 0
	add_to_group("interactable")
	if body_model:
		body_model.move_speed = 0.0
		body_model.stance = "down"
	if weapons and weapons.viewmodel:
		weapons.viewmodel.visible_fp = false
	Sfx.play_at("death", global_position, -4.0)
	went_down.emit(self)


## They can look about and drag themselves along, and that's all.
func _down_update(delta: float, real: float) -> void:
	down_t -= real
	_apply_look()
	var dir := _wish_dir()
	velocity.x = move_toward(velocity.x, dir.x * CRAWL, 20.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * CRAWL, 20.0 * delta)
	velocity.y -= gravity * delta
	move_and_slide()
	head.position.y = lerpf(head.position.y, 0.55, minf(real * 4.0, 1.0))
	if cam:
		cam.position = Vector3.ZERO
		cam.rotation.z = lerpf(cam.rotation.z, 0.18, minf(real * 3.0, 1.0))
	if down_t <= 0.0:
		die(last_foe())


## Back on their feet, by themselves or with help.
func get_up(health := 0.4) -> void:
	if not down or puppet:
		return
	hp = max_hp * health
	iframe_t = 2.0
	head.position.y = HEAD_STAND
	show_up()
	Sfx.play_at("heal", global_position)


## Back in the game after they were out of it, somewhere else.
func come_back(at: Vector3, face: float, health := 0.7) -> void:
	if not dead or puppet:
		return
	stand_still()
	global_position = at + Vector3.UP * 0.1
	set_facing(face)
	down = true
	get_up(health)


## `by` has helped them.
func helped(by: ForgePlayer) -> void:
	if down:
		get_up(Coop.num("health"))
		if is_local and is_instance_valid(by):
			HUD.toast(Lang.t("%s has helped you up", by.display_name), UiKit.OK)


func show_up() -> void:
	tipsy.sober()
	dead = false
	down = false
	collision_layer = Layers.PLAYER
	remove_from_group("interactable")
	_stand_again()
	_apply_view()
	got_up.emit(self)


## A body to look at again, after a fall.
func _stand_again() -> void:
	if body_model == null:
		return
	body_model.visible = true
	body_model.stance = ""
	if body_model.parts.is_empty() or body_model.dead:
		body_model.dead = false
		body_model.build()
		body_model.rotation = Vector3(0, PI, 0)
		if weapons:
			weapons._refresh_models()


## Holding the key beside somebody who is down.
func help(who: ForgePlayer) -> void:
	helping = who
	help_t = 0.0


func _keep_helping(real: float) -> void:
	if helping == null:
		return
	if not is_instance_valid(helping) or not helping.down or not input.is_held("interact") or helping.global_position.distance_to(global_position) > 2.8:
		helping = null
		return
	help_t += real
	focus = helping
	focus_prompt = Lang.t("Helping %s up  %d%%", [helping.display_name, mini(int(100.0 * help_t / Coop.num("help")), 100)])
	if help_t < Coop.num("help"):
		return
	var who := helping
	helping = null
	if who.puppet:
		PlayScene.here.send_help(who, self)
	else:
		who.helped(self)
	helped_up.emit(who)


func interact_prompt(_actor: Node) -> String:
	return Lang.t("Help %s up (hold)", display_name) if down else ""


func interact(actor: Node) -> void:
	if down and actor is ForgePlayer:
		(actor as ForgePlayer).help(self)


func die(killer: Node = null) -> void:
	if dead and not down:
		return
	if downs and not down:
		_go_down()
		return
	if down:
		down = false
		remove_from_group("interactable")
	else:
		deaths += 1
	dead = true
	sliding = false
	charging = false
	climb.on = null
	ride.leave()
	zip.let_go(velocity)
	grapple.let_go()
	dive.stop()
	carry.drop()
	Sfx.play_at("death", global_position)
	if is_local:
		Sfx.muffle(2.0)
		Game.set_reflex_scale(1.0)
		AudioServer.playback_speed_scale = 1.0
	if body_model and (camera_mode == "tp" or not is_local) and not away:
		Blood.fallen(body_model.make_ragdoll(velocity * 0.5 + Vector3.UP * 2.0), blood_color(), 1.6)
		body_model.visible = false
	if weapons:
		weapons.on_death()
	collision_layer = 0
	_dead_t = 0.0
	died.emit(self, killer)


func _dead_update(delta: float, real: float) -> void:
	_dead_t += real
	if down:
		_down_update(delta, real)
		return
	velocity.x = move_toward(velocity.x, 0, 20.0 * delta)
	velocity.z = move_toward(velocity.z, 0, 20.0 * delta)
	velocity.y -= gravity * Space.pull(global_position) * delta
	move_and_slide()
	head.position.y = lerpf(head.position.y, 0.3, minf(real * 3.0, 1.0))
	if cam:
		cam.rotation.z = lerpf(cam.rotation.z, 0.6, minf(real * 2.0, 1.0))


## Brings the body back (arena respawn, mission retry).
func respawn(pos: Vector3, face := 0.0) -> void:
	tipsy.sober()
	ride.leave()
	if afloat.on:
		afloat.stop()
	dead = false
	down = false
	hp = max_hp
	armor = 0.0
	gauge = gauge_max
	global_position = pos
	velocity = Vector3.ZERO
	climb.on = null
	dive.stop()
	_foe = null
	swim.active = false
	swim.breath = swim.breath_max
	survival.reset()
	yaw = face
	pitch = 0.0
	rotation.y = yaw
	collision_layer = Layers.PLAYER
	head.position.y = HEAD_STAND
	iframe_t = 1.0
	keys.clear()
	remove_from_group("interactable")
	_stand_again()
	if weapons:
		weapons.reset_for_respawn(profile)
	_apply_view()
	respawned.emit()


# ------------------------------------------------------------------ pickups

## `rounds`: what's left in a gun that somebody has put down, -1 in a new one.
func give_pickup(kind: String, id: String, amount: float, rounds := -1) -> bool:
	match kind:
		"health":
			return heal(amount, amount >= 100.0)
		"armor":
			if armor >= 100.0:
				return false
			armor = minf(armor + amount, 100.0 if amount < 100.0 else 200.0)
			return true
		"ammo":
			return weapons.add_ammo(id, int(amount) if ArenaMatch.current else maxi(roundi(amount * Difficulty.of("ammo_found")), 1))
		"key":
			keys[id] = true
			return true
		"weapon":
			if not weapons.give(id, true, rounds):
				return false
			var row := weapons.def_of(id)
			if is_local and weapons.belt and row.has("desc") and weapons.owned.has(id):
				HUD.banner(Lang.t(str(row.name)), Lang.t(str(row.desc)), Tiers.color(Tiers.of(id)), 4.5)
			return true
		"collectible":
			Story.emit_event("collect", {"id": id})
			return true
		"item":
			if weapons.belt and Belt.is_aid(id):
				return weapons.belt.take(id, int(amount))
			var fx: Dictionary = Registry.item(id).get("effects", {})
			if amount <= 1.0 and survival.wants(fx):          # eaten on the spot
				Life.apply_item(id)
				if is_local:
					HUD.toast(str(Registry.item(id).get("name", id)), UiKit.OK, 2.0)
				return true
			Life.add_item(id, int(maxf(amount, 1.0)))
			return true
	return false


## Hit feedback from any of our damage sources (weapons, abilities, kicks).
func _on_hit_result(target: Node, r: Dictionary) -> void:
	if r.is_empty() or puppet:
		return
	var killed := bool(r.get("killed", false))
	hit_confirmed.emit(bool(r.get("headshot", false)), killed)
	struck.emit(target, r)
	kit.on_hit(target, r)
	if killed:
		kit.on_kill(target)
		kills += 1
	if is_local:
		Sfx.play("killmarker" if killed else "hitmarker", -6.0, 0.0)
		if killed:
			Rumble.play(0.1, 0.6, 0.07)


func report_hit(target: Node, r: Dictionary) -> void:
	_on_hit_result(target, r)


# ------------------------------------------------------------------ points, and what they buy (§7.14)

func earn(points: int) -> void:
	if points != 0:
		score = maxi(score + points, 0)
		earned.emit(points)


## Something bought for this game only: a row like an upgrade's (Progress), from the manifest's "waves" table.
func give_perk(id: String) -> void:
	var row := Registry.perk(id)
	if row.is_empty() or perks.has(id):
		return
	perks[id] = row
	var was := float(profile.get("hp", 100.0))
	Progress.add_to(profile, row, 1)
	_retune(float(profile.get("hp", 100.0)) - was)
	if str(row.get("perk", "")) != "":
		kit.add_perk(str(row.perk))


func lose_perks() -> void:
	if perks.is_empty():
		return
	perks.clear()
	profile = Registry.character(char_id)
	Progress.equip(profile, char_id)
	kit.setup(self, profile.get("abilities", []))
	_retune(0.0)


func _retune(more_hp: float) -> void:
	max_hp = float(profile.get("hp", 100.0))
	hp = minf(hp + more_hp, max_hp)
	gauge_max = float(profile.get("gauge", 100.0))
	_apply_tuning()
	kit.retune()
	weapons.defs.clear()
	weapons.ammo_changed.emit()


# ------------------------------------------------------------------ network puppets

func set_net_state(t: Transform3D, p: float, vel: Vector3, flags: int) -> void:
	_net_target = t
	pitch = p
	velocity = vel
	crouch_amt = 1.0 if flags & 1 else 0.0
	sliding = bool(flags & 2)
	aiming = bool(flags & 4)
	if body_model:
		body_model.stance = "float" if flags & 65536 else "climb" if flags & 8 else ("swim" if flags & 16 else ("hang" if flags & 32 or (flags >> 9 & 3) in [SkyDive.ABOARD, SkyDive.GLIDING] else ""))
		body_model.climb_step = global_position.y
	swim.active = bool(flags & 16)
	loose = bool(flags & 65536)
	if bool(flags & 64) != FireSystem.is_burning(self):
		if flags & 64:
			FireSystem.light_copy(self)
		else:
			FireSystem.extinguish(self)
	dive.show(flags >> 9 & 3)
	tipsy.level = (flags >> 12 & 3) / 3.0
	if bool(flags & 32768) and not rolling and Vector2(vel.x, vel.z).length() > 1.0:
		roll_t = _roll_len
		roll_dir = Vector3(vel.x, 0, vel.z).normalized()
	rolling = bool(flags & 32768)
	if body_model:
		body_model.drinks = bool(flags & 16384)
	if weapons:
		weapons.copy_drink(bool(flags & 16384))
	if puppet and visible == bool(flags & 2048):         # the host plays them by numbers: nobody is near
		visible = not visible
	if downs:
		_show_state(flags >> 7 & 3)


## 0 on their feet, 1 down, 2 gone until they're brought back. Another machine says so.
func _show_state(what: int) -> void:
	if what == (0 if not dead else (1 if down else 2)):
		if down and body_model:
			body_model.stance = "down"
		return
	match what:
		0:
			show_up()
		1:
			show_down()
		2:
			down = true                    # for good, whether we've seen them go down or not
			die()


func _puppet_update(delta: float) -> void:
	global_transform = global_transform.interpolate_with(_net_target, minf(delta * 15.0, 1.0))
	head.rotation.x = pitch
	roll_t = maxf(roll_t - delta, 0.0)
	tipsy.tick(delta)
	if ride.on and is_instance_valid(ride.on):
		if not ride.on is Exoframe:
			yaw = _net_target.basis.get_euler().y
			rotation = Vector3(0, yaw, 0)
		ride.carry()
	else:
		ride.on = null
	_update_body_model(delta)


func net_flags() -> int:
	return int(crouch_amt > 0.5) | (int(sliding) << 1) | (int(aiming) << 2) | (int(climb.on != null) << 3) | (int(swim.active) << 4) | (int(hangs()) << 5) | (int(FireSystem.is_burning(self)) << 6) | ((0 if not dead else (1 if down else 2)) << 7) | (dive.how << 9) | (int(away) << 11) | (roundi(tipsy.level * 3.0) << 12) | (int(weapons != null and weapons.at_mouth()) << 14) | (int(rolling) << 15) | (int(afloat.on) << 16)


## Movement tuning from data: the game manifest's MOVEMENT table, overridden by the character
## profile. Keys: walk, sprint, ads_speed, jump, gravity, climb, swim (m/s), breath (seconds under water, 0 = no need to breathe); slide, wall_kick, mantle,
## kick, hurdle, reflex (true / false); ledge: which edges they pull themselves up on in mid-air, "jumps" (one they
## nearly made), "all" (any within reach) or "none"; grapple: what their hook bites, "points" (the level's), "all" (anything)
## or "none"; grapple_reach (m). Anything missing keeps the engine default.
func _apply_tuning() -> void:
	var t: Dictionary = Registry.movement.duplicate()
	for k in ["walk", "sprint", "ads_speed", "jump", "gravity", "climb", "swim", "breath", "slide", "wall_kick", "mantle", "kick", "hurdle", "reflex", "ledge", "grapple", "grapple_reach", "float", "float_fast"]:
		if profile.has(k):
			t[k] = profile[k]
	walk = float(t.get("walk", WALK))
	sprint = float(t.get("sprint", SPRINT))
	ads_speed = float(t.get("ads_speed", ADS_SPEED))
	jump_velocity = float(t.get("jump", JUMP))
	gravity = float(t.get("gravity", GRAVITY))
	climb.speed = float(t.get("climb", 3.6))
	swim.speed = float(t.get("swim", 4.4))
	swim.breath_max = float(t.get("breath", 18.0))
	swim.breath = swim.breath_max
	afloat.jets = not t.get("float") is bool or t.float == true
	afloat.top = float(t.get("float", Afloat.TOP)) if afloat.jets and not t.get("float") is bool else Afloat.TOP
	afloat.fast = float(t.get("float_fast", Afloat.FAST))
	can_slide = bool(t.get("slide", true))
	can_wall_kick = bool(t.get("wall_kick", true))
	can_mantle = bool(t.get("mantle", true))
	ledges = str(t.get("ledge", "jumps" if can_mantle else "none"))
	grapple.how = Grapple.of(t)
	grapple.reach = float(t.get("grapple_reach", Grapple.REACH))
	can_kick = bool(t.get("kick", true))
	can_hurdle = bool(t.get("hurdle", true))
	can_reflex = bool(t.get("reflex", true))
	if not can_reflex:
		reflex_enabled = false
