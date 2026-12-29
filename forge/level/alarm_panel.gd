class_name AlarmPanel
extends StaticBody3D
## An alarm on the wall (BERT-FORGE §7.13): a row {"alarm": "panel"} in the sidecar's "props". Somebody who has found the
## player out runs to the nearest one and rings it, unless they're stopped on the way. It rings for as long as the rule "alarm"
## says; its wire ("wire") is on that long. The player can cut it beforehand, turn it off, or shoot it to pieces.

var level: GridLevel
var row := {}
var wire := ""
var team := Combat.TEAM_ENEMY
var material := "machine"
var cut := false                  # it will never ring again
var hp := 25.0
var _on := true
var _beat := 0.0
var _lamp: StandardMaterial3D
var _light: OmniLight3D


static func make(p: Dictionary) -> AlarmPanel:
	var a := AlarmPanel.new()
	a.row = p
	a.wire = str(p.get("wire", ""))
	return a


## What's wrong with this one, "" for nothing.
static func problem(d: LevelData, p: Dictionary) -> String:
	var pos := GrapplePoint.at(p)
	if WatchCamera.place(d, pos, 0.0).wall != true:
		return "This alarm isn't on a wall."
	var c := LevelData.world_to_cell(pos)
	if c.z >= d.floors() or not Ladder.stands(d, c):
		return "Nobody can get to this alarm: there's no floor in front of it."
	return ""


func _ready() -> void:
	add_to_group("alarm_panel")
	add_to_group("damageable")
	add_to_group("electric")
	collision_layer = Layers.BARRIER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.5, 0.7, 0.22)
	cs.shape = bs
	add_child(cs)
	_lamp = Elevator._lamp(WatchCamera.FOUND, 0.6)
	model(self, _lamp)
	_light = OmniLight3D.new()
	_light.light_color = WatchCamera.FOUND
	_light.omni_range = 9.0
	_light.light_energy = 0.0
	_light.position = Vector3(0, 0.45, -0.5)
	_light.set_meta("no_shine", true)
	add_child(_light)
	var h := Hand.new()
	h.panel = self
	h.position.y = -0.9                        # what they reach for is looked for a bit higher (ForgePlayer)
	add_child(h)
	if level:
		level.stealth.panels.append(self)


func works() -> bool:
	return _on and not cut


func set_power(yes: bool) -> void:
	_on = yes
	_show(0.6)


func emp(sec: float) -> void:
	if works():
		set_power(false)
		get_tree().create_timer(sec, false).timeout.connect(func() -> void: set_power(true))


## Where to stand to press it.
func stand() -> Vector3:
	var p := global_position - global_basis.z * 0.9
	var up := LevelData.rise(p.x, p.z)
	p.y = floorf((p.y - up) / LevelData.STOREY + 0.01) * LevelData.STOREY + up
	return p


## `at`: where they saw somebody.
func ring(at: Vector3) -> void:
	if works() and level:
		level.stealth.ring(at)


func _ringing() -> bool:
	return level != null and level.stealth.alarm and works()


func _process(delta: float) -> void:
	if not _ringing():
		if _light.light_energy > 0.0:
			_light.light_energy = 0.0
			_show(0.6)
		_beat = 0.0
		return
	_beat -= delta
	if _beat <= 0.0:
		_beat = 0.9
		Sfx.play_at("alarm", global_position, -4.0, 45.0, 0.0)
	var k := 0.5 + 0.5 * sin(_beat * TAU / 0.9)
	_light.light_energy = k * 3.0
	_show(0.6 + k * 4.0)


func _show(strength: float) -> void:
	_lamp.emission_enabled = works()
	_lamp.emission_energy_multiplier = strength
	_lamp.albedo_color = WatchCamera.FOUND if works() else Color("#33211f")


func disable() -> void:
	cut = true
	_show(0.0)
	if level.stealth.alarm and not level.stealth.panels.any(func(p: AlarmPanel) -> bool: return is_instance_valid(p) and p.works()):
		level.stealth.stop_alarm()


func take_damage(info: Dictionary) -> Dictionary:
	if cut:
		return {}
	Fx.sparks(self, info.get("point", global_position), -(info.get("dir", Vector3.FORWARD) as Vector3))
	Sfx.play_at("hit_metal", global_position)
	hp -= float(info.get("amount", 0.0))
	if hp <= 0.0:
		disable()
		Sfx.play_at("robot_die", global_position, -8.0)
	return {"dealt": float(info.get("amount", 0.0)), "killed": cut}


func save_state() -> Dictionary:
	return {"cut": true} if cut else {}


func load_state(_d: Dictionary) -> void:
	cut = true
	_show(0.0)


## The button, the bell over it and the lamp on top.
static func model(on: Node3D, lamp: Material) -> void:
	var dark := Elevator._metal(Color("#2b2f38"))
	var red := Elevator._metal(Color("#a8322a"))
	Elevator._box(on, Vector3(0.42, 0.6, 0.1), Vector3.ZERO, dark)
	Elevator._box(on, Vector3(0.34, 0.3, 0.05), Vector3(0, -0.1, -0.06), red)
	Elevator._box(on, Vector3(0.13, 0.13, 0.05), Vector3(0, -0.1, -0.1), Elevator._metal(Color("#e8e3d8")))
	Elevator._box(on, Vector3(0.26, 0.09, 0.06), Vector3(0, 0.16, -0.06), lamp)
	Switch._ball(on, 0.1, Vector3(0, 0.36, -0.04), lamp)


static func stand_in() -> Node3D:
	var root := Node3D.new()
	model(root, Elevator._lamp(WatchCamera.FOUND, 1.5))
	return root


class Hand:
	extends Node3D
	var panel: AlarmPanel

	func _ready() -> void:
		add_to_group("interactable")

	func interact_prompt(_who: Node) -> String:
		if not panel.works():
			return ""
		return Lang.later("Turn off the alarm") if panel._ringing() else Lang.later("Cut the alarm's wires")

	func interact(_who: Node) -> void:
		if panel._ringing():
			panel.level.stealth.stop_alarm()
			Sfx.play_at("beep", panel.global_position, 2.0)
			return
		panel.disable()
		Sfx.play_at("reload_out", panel.global_position, 2.0)
		Fx.sparks(panel, panel.global_position - panel.global_basis.z * 0.15, -panel.global_basis.z)
