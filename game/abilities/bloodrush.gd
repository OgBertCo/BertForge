extends AbilityBase
## Pip (passive): melee kills stack health regen (2 hp/s per stack, up to 5, for 6 s).

var stacks := 0
var _t := 0.0


func on_kill(_e: Node) -> void:
	if player.weapons and player.weapons.is_melee():
		stacks = mini(stacks + 1, 5)
		_t = 6.0


func tick(real: float) -> void:
	if stacks <= 0:
		return
	_t -= real
	player.heal(stacks * 2.0 * real)
	if _t <= 0.0:
		stacks = 0


func info() -> Dictionary:
	return {"stacks": stacks, "ready": stacks > 0}
