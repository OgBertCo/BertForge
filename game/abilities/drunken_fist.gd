extends AbilityBase
## Bert (passive): his blows are worth a fifth more for every cup he has had, twice as much at five, and what hits him matters less.
## A blow that lands keeps him in the mood: nothing wears off for a moment.


func _cups() -> float:
	return player.tipsy.level * 5.0


func damage_mult_vs(_target: Node) -> float:
	return 1.0 + float(row.get("per_cup", 0.2)) * _cups() if player.weapons.strikes() else 1.0


func damage_taken_mult() -> float:
	return 1.0 - float(row.get("numb", 0.05)) * _cups()


func on_hit(_enemy: Node, _result: Dictionary) -> void:
	if player.weapons.strikes():
		player.tipsy.keep(3.0)


func info() -> Dictionary:
	return {"ready": player.tipsy.level > 0.0, "label": "+%d%%" % roundi(float(row.get("per_cup", 0.2)) * _cups() * 100.0)}
