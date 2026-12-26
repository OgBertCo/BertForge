class_name TrainingDummy
extends StaticBody3D
## A target that never dies: shows damage numbers and headshots, for the firing range.

var team := Combat.TEAM_NEUTRAL
var material := "organic"
var _body: Node3D
var _flash := 0.0
var _total := 0.0
var _label: Label3D
var _reset := 0.0


func _ready() -> void:
	add_to_group("damageable")
	add_to_group("aim_target")
	collision_layer = Layers.ACTOR
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	var path := Registry.vox("props", "training_dummy")
	if FileAccess.file_exists(path):
		_body = VoxModel.make(path, 0.05)
	else:
		var mi := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.38
		cm.height = 1.8
		mi.mesh = cm
		mi.position.y = 0.9
		_body = mi
	_body.rotation.y = PI             # face -z at rot 0, like every placeable
	add_child(_body)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position.y = 2.3
	_label.pixel_size = 0.005
	_label.font_size = 26
	_label.outline_size = 6
	add_child(_label)


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta * 6.0, 0.0)
	_body.rotation.z = sin(Time.get_ticks_msec() * 0.02) * 0.08 * _flash
	if _reset > 0.0:
		_reset -= delta
		if _reset <= 0.0:
			_total = 0.0
			_label.text = ""


func take_damage(info: Dictionary) -> Dictionary:
	var amt := float(info.get("amount", 0.0))
	var p: Vector3 = info.get("point", global_position)
	var head := bool(info.get("headshot_ok", true)) and p.y - global_position.y > 1.45
	if head:
		amt *= 2.0
	_total += amt
	_flash = 1.0
	_reset = 3.0
	_label.text = "%d  (%d)" % [int(amt), int(_total)]
	Fx.damage_number(self, p, amt, head)
	Fx.dust(self, p, -info.get("dir", Vector3.FORWARD), Color(0.7, 0.55, 0.35))
	return {"headshot": head, "killed": false, "dealt": amt}
