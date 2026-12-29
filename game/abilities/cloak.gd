extends AbilityBase
## Silas: cloak (toggle). Needs 5 gauge to start, drains 6/s with no regen. Unseen past 1.3 m,
## silent shots, and blade kills on non-bosses are instant.


func use() -> void:
	if on:
		_toggle(false)
	elif pay():
		_toggle(true)


func tick(_real: float) -> void:
	if on and player.gauge <= 0.5:
		_toggle(false)


func _toggle(v: bool) -> void:
	on = v
	Sfx.by(player, "cloak", -2.0)
	if player.body_model:
		player.body_model.set_fade(0.7 if v else 0.0)
	if player.weapons and player.weapons.viewmodel:
		player.weapons.viewmodel.modulate_overlay(Color(0.6, 0.8, 1.0, 0.45) if v else Color.WHITE)


func gauge_drain() -> float:
	return 6.0 if on else 0.0


func hides_player() -> bool:
	return on


func damage_mult_vs(t: Node) -> float:
	if on and player.weapons.is_melee() and t and not (t.get("boss") == true):
		return 20.0
	return 1.0


func info() -> Dictionary:
	return {"ready": player.gauge >= cost(), "label": "ON" if on else ""}
