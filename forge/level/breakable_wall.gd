class_name BreakableWall
extends StaticBody3D
signal broke
## Looks like a wall, falls to explosives and heavy hits (BERT-FORGE §6.11). The cell then becomes
## floor and the level's path / room graphs update live.

var cell := Vector3i.ZERO
var theme_id := ""
var hp := 160.0


func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	var size := Vector3(LevelData.CELL, LevelData.STOREY, LevelData.CELL)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = Vector3(0, size.y * 0.5, 0)
	add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = cs.position
	mi.material_override = LevelMesher.material(theme_id, "wall")
	add_child(mi)


func take_damage(info: Dictionary) -> Dictionary:
	var kind: String = info.get("kind", "")
	if kind != "blast" and kind != "heavy":
		Fx.dust(self, info.get("point", global_position), -info.get("dir", Vector3.FORWARD))
		return {"dealt": 0.0}
	hp -= float(info.get("amount", 0.0))
	if hp <= 0.0:
		_break(info.get("dir", Vector3.FORWARD))
		return {"killed": true, "dealt": info.amount}
	return {"dealt": info.amount}


## Worked by a switch (§10.11) it comes down when that is on.
func set_power(yes: bool) -> void:
	if yes and not is_queued_for_deletion():
		_break(global_basis.z)


## The host's has come down.
func net_gone() -> void:
	_break(global_basis.z)


func _break(dir: Vector3) -> void:
	Sfx.play_at("slam", global_position + Vector3.UP * 2.0, 3.0)
	Fx.burst(self, global_position + Vector3.UP * 2.0, dir, Color(0.55, 0.53, 0.5), 50, 7.0, 0.22, 0.0, 16.0, 1.4)
	Game.shake(0.6, global_position, 30.0)
	for lv in get_tree().get_nodes_in_group("level"):
		(lv as GridLevel).break_wall(cell)
	broke.emit()
	queue_free()
