extends AbilityBase
## Pip (passive): every melee hit heals 4 hp; melee kills stack health regen
## (4 hp/s per stack, up to 5, for 6 s).

var stacks := 0
var _t := 0.0


func on_hit(_e: Node, result: Dictionary) -> void:
	if player.weapons and player.weapons.is_melee() and float(result.get("dealt", 0.0)) > 0.0:
		player.heal(4.0)


func on_kill(_e: Node) -> void:
	if player.weapons and player.weapons.is_melee():
		stacks = mini(stacks + 1, 5)
		_t = 6.0


func tick(real: float) -> void:
	if stacks <= 0:
		return
	_t -= real
	player.heal(stacks * 4.0 * real)
	if _t <= 0.0:
		stacks = 0


func info() -> Dictionary:
	return {"stacks": stacks, "ready": stacks > 0}
