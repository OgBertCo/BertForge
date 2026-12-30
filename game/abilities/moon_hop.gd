extends AbilityBase
## Orbit: up he goes, a long way for his size, and down again as if the moon was pulling and not the earth. Two of them, the second in
## mid-air if he likes. Holding the key bounces him on when he lands, twice, each a little lower.

const UP := 10.5
const ALONG := 7.5
const FLOATS := 0.38           # how much of the way down he doesn't fall
const BOUNCES := [0.86, 0.74]

var charges := 2
var hopping := false
var _recharge := 0.0
var _bounced := 0
var _up_t := 0.0


func _setup() -> void:
	charges = int(row.get("charges", 2))


func use() -> void:
	if charges <= 0 or player.hands_busy():
		Sfx.by(player, "dry_fire", -6.0)
		return
	charges -= 1
	_bounced = 0
	_leap(1.0)


func _leap(k: float) -> void:
	var m: Vector2 = player.input.move
	var v := Vector3(player.velocity.x, 0, player.velocity.z)
	if m.length() > 0.2:
		var dir: Vector3 = player.global_basis * Vector3(m.x, 0, m.y)
		dir.y = 0.0
		v = dir.normalized() * maxf(ALONG, v.length() * 0.9)
	player.velocity = v + Vector3.UP * UP * k
	player.momentum = true
	player.sliding = false
	player.coyote_t = 0.0
	hopping = true
	_up_t = 0.12
	Sfx.play_at("boing", player.global_position, -2.0 - 3.0 * (1.0 - k))
	Fx.ring(player, player.global_position, 1.1, Color(1.0, 0.96, 0.86), 0.25)


func tick(real: float) -> void:
	var cap := int(row.get("charges", 2))
	if charges < cap:
		_recharge += real
		if _recharge >= float(row.get("cooldown", 5.0)):
			_recharge = 0.0
			charges += 1
	cooldown_left = 0.0 if charges > 0 else float(row.get("cooldown", 5.0)) - _recharge
	if not hopping:
		return
	_up_t -= real
	if player.hands_busy():
		hopping = false
	elif player.is_on_floor() and _up_t <= 0.0:
		if held and _bounced < BOUNCES.size() and player.crouch_amt < 0.5:
			_bounced += 1
			_leap(BOUNCES[_bounced - 1])
		else:
			hopping = false
	elif player.velocity.y < 0.0:
		player.velocity.y += player.gravity * FLOATS * real


## Another one, for having jumped off somebody (springheel.gd).
func refund() -> void:
	charges = mini(charges + 1, int(row.get("charges", 2)))


func info() -> Dictionary:
	return {"stacks": charges, "ready": charges > 0, "on": hopping}
