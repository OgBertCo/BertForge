class_name TriggerZone
extends Area3D
## Trigger volumes (";"), hold zones ("Z") and exits ("X"). Fires through the level-wide signal
## bus `TriggerZone.fired` so missions, dialogue and quests can listen without wiring.

signal entered_zone(body: Node)
signal left_zone(body: Node)

static var bus: TriggerBus

var trigger_id := ""
var size := Vector3(3, 4.5, 3)
var once := true
var is_zone := false
var mark: MeshInstance3D         # the disc on the floor of a hold zone or an exit
var is_exit := false
var cutscene := ""              # a scene to play when it fires
var checkpoint := false          # a mission saves its checkpoint when it fires (§7.8)
var used := false
var inside: Array = []


class TriggerBus:
	extends RefCounted
	signal fired(id: String, body: Node, zone: TriggerZone)


static func get_bus() -> TriggerBus:
	if bus == null:
		bus = TriggerBus.new()
	return bus


func _ready() -> void:
	add_to_group("trigger")
	if is_zone:
		add_to_group("zone")
	if is_exit:
		add_to_group("exit")
	collision_layer = 0
	collision_mask = Layers.PLAYER | Layers.ACTOR
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position.y = size.y * 0.5
	add_child(cs)
	if is_exit or is_zone:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = minf(size.x, size.z) * 0.45
		cm.bottom_radius = cm.top_radius
		cm.height = 0.05
		mi.mesh = cm
		var m := StandardMaterial3D.new()
		var col := Color(1, 1, 1, 0.35) if is_exit else Color(0.5, 1.0, 0.3, 0.3)
		m.albedo_color = col
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = m
		mi.position.y = 0.03
		add_child(mi)
		mark = mi
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)


## Worked by a switch (§10.11) it isn't there while that is off: an exit that has to be opened first.
func set_power(yes: bool) -> void:
	visible = yes
	set_deferred("monitoring", yes)


func _on_enter(b: Node) -> void:
	if not inside.has(b):
		inside.append(b)
	entered_zone.emit(b)
	if not b.is_in_group("player"):
		return
	if once and used:
		return
	used = true
	get_bus().fired.emit(trigger_id, b, self)
	Story.emit_event("trigger", {"id": trigger_id})
	if cutscene != "":
		Cutscene.play(cutscene)


func _on_exit(b: Node) -> void:
	inside.erase(b)
	left_zone.emit(b)


func save_state() -> Dictionary:
	return {"used": true} if used and once else {}


func load_state(_d: Dictionary) -> void:
	used = true


func players_inside() -> Array:
	return inside.filter(func(b: Variant) -> bool: return is_instance_valid(b) and b.is_in_group("player") and (not b.has_method("is_alive") or b.is_alive()))


func enemies_inside() -> Array:
	return inside.filter(func(b: Variant) -> bool: return is_instance_valid(b) and b.is_in_group("enemy") and b.is_alive())
