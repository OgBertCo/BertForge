class_name ForgeNPC
extends CharacterBody3D
## A non-combat character ("N" and "H" cells): talks (dialogue tree), idles / sits / wanders, and
## as an escort ("H") follows the player once freed, cowers under fire, and must reach the exit
## (BERT-FORGE §7.5). NPC rows (Registry.npcs): name, model, rig, dialogue, color, pose, wander,
## hp, voice, shop, companion (an id: they can come along and fight, §7.11).

signal freed(npc: ForgeNPC)
signal arrived(npc: ForgeNPC)
signal npc_died(npc: ForgeNPC)

var npc_id := ""
var def := {}
var opts := {}
var escort := false
var companion := ""             # who they become if they come along
var following := false
var arrived_exit := false
var leader: Node3D
var team := Combat.TEAM_PLAYER
var hp := 60.0
var max_hp := 60.0
var material := "organic"
var dead := false
var puppet := false              # a guest's copy: the host's does the walking (FoeSync, §16.2)
var _net_at := Vector3.INF
var _net_speed := 0.0
var body_model: VoxelCharacter
var level: GridLevel
var _path := PackedVector3Array()
var _path_i := 0
var _ride: LadderRide
var wading: Wading
var _repath := 0.0
var _cower := 0.0
var _wander := 0.0
var _home := Vector3.ZERO
var _yaw := 0.0
var _talk_t := 0.0
var _behind := 0.0               # seconds they haven't been able to keep up with whoever they follow
var _name_tag: Label3D

const GRAVITY := 20.0


func _ready() -> void:
	add_to_group("npc")
	add_to_group("interactable")
	if escort:
		add_to_group("escort")
	def = Registry.npc(npc_id) if npc_id != "" else {}
	companion = str(opts.get("companion", def.get("companion", "")))
	if def.is_empty() and companion != "":
		var p := Registry.character(Party.character_of(companion))
		def = {"name": Party.name_of(companion), "model": p.get("body", ""), "rig": p.get("rig", ""), "color": p.get("color", "#ffd0f0")}
	if def.is_empty():
		def = {"name": opts.get("name", "Hostage" if escort else "Stranger"), "model": opts.get("model", "")}
	hp = float(def.get("hp", opts.get("hp", 60.0)))
	max_hp = hp
	collision_layer = Layers.ACTOR
	collision_mask = Layers.WORLD | Layers.BARRIER | Layers.VEHICLE | Layers.BOARDS
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.875
	add_child(cs)
	var model: String = opts.get("model", def.get("model", ""))
	var kind: String = def.get("vox_kind", "characters")
	body_model = BodyUtil.make_body(kind, model, def.get("rig", "")) if model != "" else null
	var root := Node3D.new()
	root.rotation.y = PI
	add_child(root)
	if body_model:
		root.add_child(body_model)
		if def.has("tint"):
			body_model.call_deferred("set_tint", Color(def.tint))
	else:
		root.add_child(BodyUtil.placeholder(Color(def.get("color", "#d0a0e0")), 1.75))
	var label := Label3D.new()
	_name_tag = label
	label.text = str(def.get("name", ""))
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 2.15
	label.pixel_size = 0.004
	label.font_size = 26
	label.outline_size = 6
	label.modulate = Color(def.get("color", "#ffd0f0"))
	add_child(label)
	_home = global_position
	_yaw = rotation.y
	for g in get_tree().get_nodes_in_group("level"):
		level = g
	if body_model:
		var pose: String = opts.get("pose", def.get("pose", ""))
		body_model.sitting = pose == "sit"


func _process(_delta: float) -> void:
	_name_tag.visible = not Cutscene.active()      # scenes name people in the subtitles


func _physics_process(delta: float) -> void:
	if dead:
		return
	if puppet:
		if _net_at != Vector3.INF:
			global_position = global_position.lerp(_net_at, minf(delta * 12.0, 1.0)) if global_position.distance_to(_net_at) < 4.0 else _net_at
			rotation.y = lerp_angle(rotation.y, _yaw, minf(delta * 12.0, 1.0))
		_talk_t = maxf(_talk_t - delta, 0.0)
		if body_model:
			body_model.talking = _talk_t > 0.0
			body_model.crouching = _cower > 0.0
			body_model.move_speed = _net_speed
		return
	if _ride:
		var on_it := _ride.tick(delta, 3.0)
		_ride.pose(body_model)
		_yaw = atan2(-_ride.facing().x, -_ride.facing().z)
		rotation.y = _yaw
		if not on_it:
			_ride = null
			_path_i += 1
			if body_model:
				body_model.stance = ""
		return
	if wading == null:
		wading = Wading.new(self, level)
	wading.tick(delta)
	if wading.depth > Wading.OVER:
		wading.float_up(delta)
	elif not is_on_floor():
		velocity.y -= GRAVITY * delta
	if body_model:
		body_model.stance = "swim" if wading.depth > Wading.OVER else ""
	_cower = maxf(_cower - delta, 0.0)
	_talk_t = maxf(_talk_t - delta, 0.0)
	if body_model:
		body_model.talking = _talk_t > 0.0
		body_model.crouching = _cower > 0.0
	if following and leader and is_instance_valid(leader) and _cower <= 0.0:
		var d := leader.global_position.distance_to(global_position)
		var lift := Elevator.waiting_for(level, self)
		var deck := MovingPlatform.place_beside(self, leader)
		_catch_up(d, delta)
		if deck != Vector3.INF:
			_path = PackedVector3Array([deck])
			_path_i = 0
			_repath = 0.0
			_follow(4.0, delta)
		elif lift:
			var spot := lift.place_for(self)
			_path = PackedVector3Array([spot] if lift.holds(self) else [Vector3(lift.global_position.x, spot.y, lift.global_position.z), spot])
			_path_i = 0
			_repath = 0.0
			_follow(4.5, delta)
		elif d > 2.6 or not Elevator.on_path(level, _path, _path_i).is_empty():
			_repath -= delta
			if _repath <= 0.0:
				_repath = 0.5
				_path = level.find_path(global_position, leader.global_position, GridLevel.CLIMB | GridLevel.RIDE | GridLevel.ZIP) if level else PackedVector3Array([leader.global_position])
				_path_i = 0
			_follow(5.5 if d > 6.0 else 3.6, delta)
		else:
			_stop(delta)
			_face(leader.global_position, delta)
	elif bool(def.get("wander", false)) and not escort:
		_wander -= delta
		if _wander <= 0.0 and level:
			_wander = randf_range(4.0, 9.0)
			_path = level.find_path(global_position, level.random_point_near(_home, 6.0))
			_path_i = 0
		_follow(1.6, delta)
	else:
		_stop(delta)
	if level and level.drops and is_on_floor() and Vector2(velocity.x, velocity.z).length() > 0.3 and MovingPlatform.under(self) == null and MovingPlatform.under(leader if following and is_instance_valid(leader) else self) == null and Falls.edge_ahead(self, velocity):
		velocity.x = 0
		velocity.z = 0
	move_and_slide()
	if body_model:
		body_model.move_speed = Vector2(velocity.x, velocity.z).length()
	if escort and following and not arrived_exit:
		for ex in get_tree().get_nodes_in_group("exit"):
			if (ex as Node3D).global_position.distance_to(global_position) < 2.5:
				arrived_exit = true
				following = false
				arrived.emit(self)
				Sfx.play_at("objective", global_position)


func _follow(speed: float, delta: float) -> void:
	var lift := Elevator.on_path(level, _path, _path_i)
	if not lift.is_empty():
		if (lift.el as Elevator).done(self, lift.to):
			_path_i = lift.after
			return
		var to := (lift.el as Elevator).lead(self, lift.from, lift.to)
		if to == Vector3.INF:
			_stop(delta)
		else:
			var way := to - global_position
			way.y = 0
			velocity.x = move_toward(velocity.x, way.normalized().x * speed * 0.7, 20.0 * delta)
			velocity.z = move_toward(velocity.z, way.normalized().z * speed * 0.7, 20.0 * delta)
			_face(to, delta)
		return
	while _path_i < _path.size() and Vector2(_path[_path_i].x - global_position.x, _path[_path_i].z - global_position.z).length() < 0.6:
		_path_i += 1
	if _path_i >= _path.size():
		_stop(delta)
		return
	if _path_i > 0:
		_ride = LadderRide.between(self, level, _path[_path_i - 1], _path[_path_i])
		if _ride:
			return
	speed *= wading.mult()
	var dir := _path[_path_i] - global_position
	dir.y = 0
	dir = dir.normalized()
	velocity.x = move_toward(velocity.x, dir.x * speed, 20.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, 20.0 * delta)
	_face(global_position + dir, delta)


## Where there are gaps to jump, somebody who only walks can't always follow: they come in behind the player's back.
func _catch_up(d: float, delta: float) -> void:
	if level == null or not level.drops or d < 9.0 and absf(leader.global_position.y - global_position.y) < 2.0:
		_behind = 0.0
		return
	_behind += delta
	if _behind < CompanionBrain.LOST or not leader is ForgePlayer or not (leader as ForgePlayer).is_on_floor() or MovingPlatform.under(leader):
		return
	_behind = 0.0
	global_position = CompanionBrain.beside(level, leader) + Vector3.UP * 0.05
	velocity = Vector3.ZERO
	_path = PackedVector3Array()


func _stop(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0, 20.0 * delta)
	velocity.z = move_toward(velocity.z, 0, 20.0 * delta)


func _face(p: Vector3, delta: float) -> void:
	var to := p - global_position
	to.y = 0
	if to.length() < 0.05:
		return
	_yaw = lerp_angle(_yaw, atan2(-to.x, -to.z), minf(8.0 * delta, 1.0))
	rotation.y = _yaw


# ------------------------------------------------------------------ on other machines (§16.2)

func net_flags() -> int:
	return int(following) | int(arrived_exit) << 1 | int(_cower > 0.0) << 2 | int(_talk_t > 0.0) << 3 | int(wading != null and wading.depth > Wading.OVER) << 4


func aim_pitch() -> float:
	return 0.0


func set_net_state(at: Vector3, yaw: float, speed: float, flags: int, health: float, _pitch: float) -> void:
	_net_at = at
	_yaw = yaw
	_net_speed = speed
	following = bool(flags & 1)
	arrived_exit = bool(flags & 2)
	_cower = 1.0 if flags & 4 else 0.0
	if flags & 8:
		_talk_t = 0.3
	if body_model:
		body_model.stance = "swim" if flags & 16 else ""
	hp = health


## The host's is gone.
func net_gone() -> void:
	if dead:
		return
	_fall(Vector3.ZERO)


func show_hit(info: Dictionary) -> Dictionary:
	var amt := float(info.get("amount", 0.0))
	Blood.hit(self, info, amt, amt > 15.0, blood_color())
	return {"dealt": amt, "killed": false}


func is_alive() -> bool:
	return not dead


func aim_point() -> Vector3:
	return global_position + Vector3.UP * 1.2


func take_damage(info: Dictionary) -> Dictionary:
	if dead:
		return {}
	var src: Node = info.get("source", null)
	if src and Combat.team_of(src) == team:
		return {}
	if Cutscene.active():
		return {}
	if not escort:
		return {}
	var amt := float(info.get("amount", 0.0))
	hp -= amt
	_cower = 2.0
	Blood.hit(self, info, amt, amt > 15.0 or hp <= 0.0, blood_color())
	if body_model:
		body_model.flash()
	if hp <= 0.0:
		_fall(velocity)
		return {"killed": true, "dealt": amt}
	return {"dealt": amt}


func _fall(v: Vector3) -> void:
	dead = true
	if body_model:
		Blood.fallen(body_model.make_ragdoll(v + Vector3.UP), blood_color(), 1.6)
	npc_died.emit(self)
	Story.emit_event("npc_died", {"id": npc_id})
	remove_from_group("interactable")
	collision_layer = 0
	get_tree().create_timer(0.1, false).timeout.connect(queue_free)


func blood_color() -> Color:
	return Color(def.get("blood", Blood.RED))


func interact_prompt(actor: Node) -> String:
	if dead:
		return ""
	if escort and not following and not arrived_exit:
		return Lang.t("Free %s", def.get("name", "Hostage"))
	if escort and following:
		return Lang.t("Tell %s to wait", def.get("name", "Stranger"))
	var dlg: String = opts.get("dialogue", def.get("dialogue", ""))
	if dlg != "":
		return Lang.t("Talk to %s", def.get("name", ""))
	if companion != "":
		return Lang.t("Ask %s to stay here", def.get("name", "")) if Party.has(companion) else Lang.t("Ask %s to come along", def.get("name", ""))
	return ""


func interact(actor: Node) -> void:
	_face((actor as Node3D).global_position, 1.0)
	if escort:
		if not following and not arrived_exit:
			following = true
			leader = actor as Node3D
			freed.emit(self)
			Story.emit_event("npc_freed", {"id": npc_id})
			var fd: String = opts.get("dialogue", "")
			if fd != "":
				DialogueRunner.start(fd, self)
			else:
				bark(opts.get("freed_line", def.get("freed_line", Lang.later("Thank you! I'll stay close."))))
		elif following:
			following = false
			bark(Lang.later("Okay, I'll wait here."))
		return
	var dlg: String = opts.get("dialogue", def.get("dialogue", ""))
	if dlg != "":
		_talk_t = 2.0
		DialogueRunner.start(dlg, self)
		# after start(): the box has picked its opening line, so a quest step waiting on this talk
		# still counts as current while the "step" conditions are read
		Story.emit_event("talked", {"npc": npc_id})
	elif companion != "":
		if Party.has(companion):
			Party.dismiss(companion)
		else:
			Party.recruit(companion)


## A line over the head plus a subtitle, without stopping the game.
func bark(text: String) -> void:
	_talk_t = 2.0
	Sfx.play_at("talk", global_position + Vector3.UP * 1.6)
	Sfx.subtitle_requested.emit(Lang.t("%s: %s", [def.get("name", ""), text]), 3.0)


func facing() -> float:
	return rotation.y


func set_facing(y: float) -> void:
	_yaw = y
	rotation.y = y


## A cutscene let go of us: this is where we live now (wandering stays around here).
func cutscene_moved() -> void:
	_home = global_position
	_path = PackedVector3Array()


func speaker_name() -> String:
	return def.get("name", "")


func speaker_color() -> Color:
	return Color(def.get("color", "#ffd0f0"))


func save_state() -> Dictionary:
	return {"pos": global_position, "yaw": rotation.y, "hp": hp, "following": following, "arrived": arrived_exit} if escort and (following or arrived_exit or hp < max_hp) else {}


## Someone who was following comes along: the mission gives them their leader back.
func load_state(d: Dictionary) -> void:
	position = d.pos
	set_facing(float(d.yaw))
	hp = maxf(float(d.hp), max_hp * Checkpoint.MIN_HP)
	following = d.following == true
	arrived_exit = d.arrived == true
