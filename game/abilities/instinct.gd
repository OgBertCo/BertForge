extends AbilityBase
## Instinct (passive, Pip and Ida): every 12 s a pulse shows every enemy within 40 m who's behind a
## wall, as a figure, for 3 s.

const REACH := 40.0
const LASTS := 3.0

var _told := false


func _setup() -> void:
	cooldown_left = 1.5            # let the level open first


func tick(_real: float) -> void:
	if cooldown_left > 0.0 or not player.is_inside_tree() or Cutscene.active():
		return
	start_cooldown()
	var n := 0
	for e in player.get_tree().get_nodes_in_group("enemy"):
		var en := e as Node3D
		if en.global_position.distance_to(player.global_position) <= REACH:
			Sensed.mark(en, LASTS)
			n += 1
	if n == 0:
		return
	if player.is_local:
		Sfx.play("beep", -8.0)
	if player.is_local and not _told:
		_told = true
		HUD.toast("Instinct: you can sense enemies behind walls", Color(row.get("color", "#ffc94a")), 3.5)


func info() -> Dictionary:
	return {"ready": cooldown_left <= 0.5}
