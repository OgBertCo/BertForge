extends AbilityBase
## A perk (game/defs/upgrades.gd): a few rounds back for every kill.

func on_kill(_enemy: Node) -> void:
	var d: Dictionary = player.weapons.wr()
	if str(d.get("ammo", "")) != "":
		player.weapons.add_ammo(d.ammo, maxi(roundi(float(d.get("mag", 0)) * float(row.get("share", 0.2))), 1))
