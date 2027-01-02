class_name TearOff
extends StaticBody3D
## Something screwed on that an arm of an Exoframe can rip off (BERT-FORGE §10.19): a grille, a plate. What comes off is a Drifter of
## the same prop, in the claw. In the sidecar's props: {"rip": "engine_grille", "pos", "yaw", "pitch", "time": 2.5, "size": 0.2, "wire": "grille"}.
## Blasts get it off too, if it has "hp"; with "plating": 0.3 bullets do that much of what they'd do elsewhere. "rides": "a tag": it's on
## that SpaceKeeper, on its "side" (left, right, over, under), and goes where it goes.

var row := {}
var wire := ""
var gone := false
var hp := 0.0
var level: GridLevel
var _model: Node3D
var _half := 1.0
var _on: SpaceKeeper
var _deep := 0.0


static func make(r: Dictionary) -> TearOff:
	var t := TearOff.new()
	t.row = r
	t.wire = str(r.get("wire", ""))
	t.hp = float(r.get("hp", 0.0))
	t.name = "TearOff"
	return t


func _ready() -> void:
	add_to_group("grippable")
	if row.get("shoots", false) == true:
		add_to_group("lockable")                          # rockets find it, and a HUD marks it
	add_to_group("damageable")
	collision_layer = Layers.WORLD
	collision_mask = 0
	rotation.x = -deg_to_rad(float(row.get("pitch", 0.0)))
	_model = Prop.build_model(_look())
	Still.make(_model)
	var box := Drifter._bounds(_model)
	_model.position = -box.get_center()
	add_child(_model)
	_half = maxf(box.size.x, box.size.y) * 0.5
	_deep = box.size.z * 0.5
	set_physics_process(row.has("rides"))
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = box.size
	cs.shape = b
	add_child(cs)


## On something that moves.
func _physics_process(_delta: float) -> void:
	if gone:
		return
	if not is_instance_valid(_on):
		_on = null
		for e in get_tree().get_nodes_in_group("space_foe"):
			if e is SpaceKeeper and (e as SpaceKeeper).tag == str(row.rides) and (e as SpaceKeeper).is_alive():
				_on = e
				_on.wears(self)
		if _on == null:
			visible = false                                    # it isn't there yet, or not any more
			collision_layer = 0
			return
		visible = true
		collision_layer = Layers.WORLD
	if not _on.is_alive():
		_on = null
		return
	var b := _on.global_basis.orthonormalized()
	var out := b * (SpaceKeeper.SIDES.get(str(row.get("side", "over")), Vector3.UP) as Vector3)
	var along := b.z
	global_transform = Transform3D(Basis(along.cross(out), along, out), _on.global_position + out * (float(_on.def.get("radius", 4.0)) + _deep * 0.8))


func _look() -> Dictionary:
	var r := Registry.prop(str(row.rip))
	if row.has("size"):
		r["size"] = row.size
	return r


func grip_kind() -> String:
	return "" if gone else "tear"


func grip_size() -> float:
	return _half * 0.7


func grip_middle() -> Vector3:
	return global_position


func tear_time() -> float:
	return float(row.get("time", 2.5))


## The host's machine, or the only one.
func torn(_arm: FrameArm) -> Node3D:
	if gone:
		return null
	if level == null or level.space == null:
		_off()
		return null
	var d := level.space.loosen(str(row.rip), {"size": row.size} if row.has("size") else {}, global_transform)
	_off()
	return d


func _off() -> void:
	gone = true
	Sfx.play_at("tear_off", global_position, 3.0, 70.0)
	Fx.burst(self, global_position, global_basis.z, Color("#ffb25a"), 26, 9.0, 0.08, 3.0, 0.0, 0.7)
	collision_layer = 0
	visible = false
	remove_from_group("grippable")
	remove_from_group("lockable")
	if wire != "" and level and not PlayScene.guest():
		level.wires.turn(wire, true)


func take_damage(info: Dictionary) -> Dictionary:
	var at: Vector3 = info.get("point", global_position)
	Fx.sparks(self, at, -(info.get("dir", -global_basis.z) as Vector3))
	var heavy: bool = info.get("kind", "") in ["blast", "frame", "thrown"]
	if hp <= 0.0 or gone or row.get("shoots", false) != true and not heavy:
		return {"dealt": 0.0}
	hp -= float(info.get("amount", 0.0)) * (1.0 if heavy else float(row.get("plating", 1.0)))
	if hp <= 0.0:
		var d := torn(null)
		if d is Drifter:
			(d as Drifter).linear_velocity = (info.get("dir", Vector3.ZERO) as Vector3) * 5.0
		return {"dealt": info.amount, "killed": true}
	return {"dealt": info.amount}


func net_state() -> Dictionary:
	return {"gone": true} if gone else {}


func net_load(d: Dictionary) -> void:
	if d.get("gone", false) == true and not gone:
		_off()


func save_state() -> Dictionary:
	return {"gone": gone}


func load_state(d: Dictionary) -> void:
	if d.get("gone", false) == true and not gone:
		gone = true
		collision_layer = 0
		visible = false
		remove_from_group("grippable")
		remove_from_group("lockable")
