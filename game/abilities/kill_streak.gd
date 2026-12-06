extends AbilityBase
## Silas (passive): kills while cloaked refund gauge.

var stacks := 0


func on_kill(_e: Node) -> void:
	if player.kit.hides_player():
		player.gauge = minf(player.gauge + 8.0, player.gauge_max)
		stacks += 1


func info() -> Dictionary:
	return {"stacks": stacks, "ready": true}
