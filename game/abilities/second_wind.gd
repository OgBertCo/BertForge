extends AbilityBase
## A perk (game/defs/upgrades.gd): the first hit that would have killed you doesn't.

var _spent := false


func on_lethal(_amount: float, _from_pos: Vector3) -> bool:
	if _spent:
		return false
	_spent = true
	player.hp = player.max_hp * float(row.get("back", 0.33))
	player.iframe_t = 1.0
	Sfx.play_at("charge", player.global_position)
	HUD.toast("Second wind", UiKit.OK)
	return true
