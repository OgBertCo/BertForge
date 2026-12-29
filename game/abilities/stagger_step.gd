extends AbilityBase
## Bert: he stumbles out of the way, or seems to. Nothing hits him for the first moment, and a blow within the next second and a half
## lands harder. Two of them. Without a direction he falls to one side or the other.

const SPEED := 13.5
const OPENING := 1.5

var charges := 2
var _recharge := 0.0
var _opening := 0.0


func _setup() -> void:
	charges = int(row.get("charges", 2))


func use() -> void:
	if charges <= 0 or player.hands_busy():
		Sfx.by(player, "dry_fire", -6.0)
		return
	charges -= 1
	var m: Vector2 = player.input.move
	if m.length() < 0.2:
		m = Vector2(1.0 if randf() < 0.5 else -1.0, 0.25)
	var dir: Vector3 = player.global_basis * Vector3(m.x, 0, m.y)
	dir.y = 0.0
	dir = dir.normalized().rotated(Vector3.UP, randf_range(-0.12, 0.12) * player.tipsy.level)
	player.velocity = dir * SPEED + Vector3.UP * 1.0
	player.momentum = true
	player.sliding = false
	player.iframe_t = maxf(player.iframe_t, 0.35)
	_opening = OPENING
	Sfx.play_at("dash", player.global_position, -2.0)


func tick(real: float) -> void:
	_opening = maxf(_opening - real, 0.0)
	var cap := int(row.get("charges", 2))
	if charges < cap:
		_recharge += real
		if _recharge >= float(row.get("cooldown", 5.0)):
			_recharge = 0.0
			charges += 1
	cooldown_left = 0.0 if charges > 0 else float(row.get("cooldown", 5.0)) - _recharge


func damage_mult_vs(_target: Node) -> float:
	return float(row.get("counter", 1.5)) if _opening > 0.0 and player.weapons.strikes() else 1.0


func on_hit(_enemy: Node, _result: Dictionary) -> void:
	if player.weapons.strikes():
		_opening = 0.0


func info() -> Dictionary:
	return {"stacks": charges, "ready": charges > 0, "on": _opening > 0.0}
