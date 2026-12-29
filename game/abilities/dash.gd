extends AbilityBase
## Nova: a burst dash along the move direction (or the way you face). Two charges.

var charges := 2
var _recharge := 0.0


func _setup() -> void:
	charges = int(row.get("charges", 2))


func use() -> void:
	if charges <= 0:
		Sfx.by(player, "dry_fire", -6.0)
		return
	charges -= 1
	var m: Vector2 = player.input.move
	var dir: Vector3 = player.global_basis * Vector3(m.x, 0, m.y) if m.length() > 0.2 else -player.global_basis.z
	dir.y = 0
	dir = dir.normalized()
	player.velocity = dir * 19.0 + Vector3.UP * (2.0 if not player.is_on_floor() else 1.0)
	player.momentum = true
	player.iframe_t = maxf(player.iframe_t, 0.15)
	player.sliding = false
	Sfx.play_at("dash", player.global_position)
	Game.shake(0.12, player)


func tick(real: float) -> void:
	var cap := int(row.get("charges", 2))
	if charges < cap:
		_recharge += real
		if _recharge >= float(row.get("cooldown", 4.0)):
			_recharge = 0.0
			charges += 1
	cooldown_left = 0.0 if charges > 0 else float(row.get("cooldown", 4.0)) - _recharge


func info() -> Dictionary:
	return {"stacks": charges, "ready": charges > 0}
