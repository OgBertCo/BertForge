extends AbilityBase
## Nova (passive): every kill refills some Reflex gauge; headshot kills refill more.

var stacks := 0


func on_hit(_e: Node, r: Dictionary) -> void:
	if r.get("killed", false):
		var gain := 18.0 if r.get("headshot", false) else 10.0
		player.gauge = minf(player.gauge + gain, player.gauge_max)
		stacks += 1


func info() -> Dictionary:
	return {"stacks": stacks, "ready": true}
