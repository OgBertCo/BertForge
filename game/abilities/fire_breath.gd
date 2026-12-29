extends AbilityBase
## Bert: the last mouthful goes out over a flame. It costs a cup, reaches further and burns harder the more he has had, and sets
## alight whoever stands in it.

const WIDE := 0.80             # cosine of half the cone
const MOUTH := Vector3(0, -0.14, -0.45)
var _cups := 0.0
var _hit := {}


func use() -> void:
	if not ready_to_use() or player.hands_busy():
		return
	_cups = player.tipsy.level * 5.0
	if _cups < 0.9:
		Sfx.by(player, "dry_fire", -6.0)
		return
	player.tipsy.level = maxf(player.tipsy.level - 0.2, 0.0)
	_hit.clear()
	start_active()
	Sfx.play_at("flame", _mouth(), 3.0)
	Fx.flames(player.head, reach(), active_left, MOUTH)
	if PlayScene.here:
		PlayScene.here.send_built("flames", [PlayScene.id_of(player), reach(), active_left, MOUTH])
	Game.shake(0.2, player)
	if player.level:
		player.level.alert_near(_mouth(), 14.0, player)


func reach() -> float:
	return 4.5 + 0.8 * _cups


func _mouth() -> Vector3:
	return player.head.global_position + Vector3.DOWN * 0.12


func tick(_real: float) -> void:
	if active_left <= 0.0:
		return
	var dir: Vector3 = -player.aim_transform().basis.z
	var from := _mouth() + dir * 0.45
	var done := 1.0 - active_left / float(row.get("active", 0.5))
	var far := reach() * minf(0.35 + done * 1.3, 1.0)               # it takes a moment to get there
	for e in player.get_tree().get_nodes_in_group("combatant"):
		if e == player or _hit.has(e) or not Combat.hostile(player, e) or not e.has_method("is_alive") or not e.is_alive():
			continue
		var at: Vector3 = (e as Node3D).global_position + Vector3.UP * 1.0
		var to := at - from
		if to.length() > far or to.length() > 1.0 and to.normalized().dot(dir) < WIDE:
			continue
		if not Combat.line_clear(player.get_world_3d().direct_space_state, _mouth(), at, [player, e]):
			continue
		_hit[e] = true
		var r := Combat.apply(e, {"amount": float(row.get("damage", 24.0)) + 9.0 * _cups, "point": at, "dir": dir, "source": player, "kind": "fire",
			"launch": dir * 4.0 + Vector3.UP})
		player.report_hit(e, r)
		FireSystem.ignite(e, player, from)
	if done > 0.4 and not _hit.has("ground"):                       # what's spilled there burns too
		_hit["ground"] = true
		FireSystem.on_blast(player, from + dir * reach() * 0.55, reach() * 0.45, player)


func info() -> Dictionary:
	var has: bool = player.tipsy.level >= 0.18
	return {"ready": ready_to_use() and has, "label": "" if has else Lang.t("drink first")}
