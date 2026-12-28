class_name Terminal
extends StaticBody3D
## A terminal ("%" cells): hack it, then defend it while the upload runs (BERT-FORGE §7.4), or use
## it to unlock doors. Mission objectives connect to its signals. Enemies can shoot it.

signal activated(by: Node)
signal finished
signal destroyed

var tag := ""
var hp := 400.0
var max_hp := 400.0
var team := Combat.TEAM_PLAYER
var state := "idle"            # idle | running | paused | done | dead
var progress := 0.0            # 0..1 while running
var duration := 0.0            # set by an objective; 0 = instant
var require_presence := false  # progress pauses while no player is within range
var presence_range := 6.0
var unlocks := ""              # keycard colour this terminal opens, "" = none
var dialogue := ""
var material := "machine"
var _screen: MeshInstance3D
var _label: Label3D
var _beep := 0.0
var _off := false                # its wire is off (§10.11)


func _ready() -> void:
	add_to_group("terminal")
	add_to_group("interactable")
	add_to_group("damageable")
	max_hp = hp
	collision_layer = Layers.WORLD | Layers.BARRIER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.2, 1.4, 0.7)
	cs.shape = bs
	cs.position.y = 0.7
	add_child(cs)
	var path := Registry.vox("props", "terminal")
	if FileAccess.file_exists(path):
		var vm := VoxModel.make(path, 0.05)
		vm.rotation.y = PI               # face -z at rot 0, like every placeable
		add_child(vm)
	else:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = bs.size
		mi.mesh = bm
		mi.position.y = 0.7
		add_child(mi)
	_screen = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.8, 0.45)
	_screen.mesh = q
	_screen.position = Vector3(0, 1.15, -0.37)
	_screen.rotation = Vector3(-0.35, PI, 0.0)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 1.0, 0.9)
	m.emission_enabled = true
	m.emission = Color(0.2, 1.0, 0.9)
	m.emission_energy_multiplier = 2.0
	_screen.material_override = m
	add_child(_screen)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position.y = 2.1
	_label.pixel_size = 0.005
	_label.font_size = 30
	_label.outline_size = 6
	_label.no_depth_test = true
	add_child(_label)
	_refresh()


func _physics_process(delta: float) -> void:
	if state != "running" and state != "paused" or PlayScene.guest():
		return
	var real := Game.real_delta(delta)
	var present := true
	if require_presence:
		present = false
		for p in get_tree().get_nodes_in_group("player"):
			if (p as Node3D).global_position.distance_to(global_position) < presence_range:
				present = true
	state = "running" if present else "paused"
	if present and duration > 0.0:
		progress = minf(progress + real / duration, 1.0)
		_beep -= real
		if _beep <= 0.0:
			_beep = 1.0
			Sfx.play_at("beep", global_position + Vector3.UP, -6.0)
		if progress >= 1.0:
			_complete()
	_refresh()


func start(time: float) -> void:
	duration = time
	progress = 0.0
	state = "running"
	_refresh()


func _complete() -> void:
	state = "done"
	Sfx.play_at("objective", global_position + Vector3.UP)
	if unlocks != "":
		for d in get_tree().get_nodes_in_group("door"):
			if (d as Door).lock_color == unlocks:
				(d as Door).unlock()
		for el: Elevator in get_tree().get_nodes_in_group("elevator"):
			el.unlock(unlocks)
	finished.emit()
	_refresh()


## An upload that was still running starts over: only a finished one is worth remembering.
func save_state() -> Dictionary:
	return {"done": true} if state == "done" else {}


func load_state(_d: Dictionary) -> void:
	state = "done"
	_refresh()


## A copy only shows what the host's is doing (§16.2).
func net_state() -> Dictionary:
	return {} if state == "idle" else {"state": state, "progress": snappedf(progress, 0.01), "hp": roundf(hp), "max": max_hp}


func net_load(d: Dictionary) -> void:
	if d.is_empty():
		return
	if d.state == "dead" and state != "dead":
		Fx.explosion(self, global_position + Vector3.UP, 3.0)
		Sfx.play_at("explosion", global_position)
	elif d.state == "done" and state != "done":
		Sfx.play_at("objective", global_position + Vector3.UP)
	elif float(d.progress) > progress and state == "running":
		Sfx.play_at("beep", global_position + Vector3.UP, -6.0)
	state = d.state
	progress = float(d.progress)
	hp = float(d.hp)
	max_hp = float(d.max)
	_refresh()


func set_power(yes: bool) -> void:
	_off = not yes
	_refresh()


func _refresh() -> void:
	_screen.visible = not _off
	if _off and state == "idle":
		_label.text = "NO POWER"
		_label.modulate = Color(0.6, 0.65, 0.7)
		return
	match state:
		"idle": _label.text = "TERMINAL"
		"running": _label.text = Lang.t("UPLOAD %d%%", int(progress * 100.0))
		"paused": _label.text = Lang.t("PAUSED %d%%  (stay close)", int(progress * 100.0))
		"done": _label.text = "COMPLETE"
		"dead": _label.text = "OFFLINE"
	if state == "running" or state == "paused":
		_label.text += "\n" + "|".repeat(int(ceil(10.0 * hp / max_hp)))
	_label.modulate = Color(0.4, 1, 0.9) if state != "dead" else Color(1, 0.3, 0.3)


func take_damage(info: Dictionary) -> Dictionary:
	if state != "running" and state != "paused":
		return {}
	var src: Node = info.get("source", null)
	if src and Combat.team_of(src) == team:
		return {}
	hp -= float(info.get("amount", 0.0))
	Fx.sparks(self, info.get("point", global_position + Vector3.UP), Vector3.UP)
	if hp <= 0.0:
		state = "dead"
		Fx.explosion(self, global_position + Vector3.UP, 3.0)
		Sfx.play_at("explosion", global_position)
		destroyed.emit()
		_refresh()
		return {"killed": true}
	_refresh()
	return {"dealt": info.amount}


func interact_prompt(_actor: Node) -> String:
	match state:
		"idle": return Lang.later("It has no power") if _off else Lang.later("Use terminal")
		"done": return ""
	return ""


func interact(actor: Node) -> void:
	if state != "idle":
		return
	if _off:
		Sfx.play_at("door_locked", global_position + Vector3.UP)
		return
	Sfx.play_at("beep", global_position + Vector3.UP)
	activated.emit(actor)
	if dialogue != "":
		DialogueRunner.start(dialogue, self)
	if duration <= 0.0 and activated.get_connections().is_empty():
		_complete()
