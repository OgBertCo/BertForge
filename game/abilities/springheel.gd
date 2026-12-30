extends AbilityBase
## Orbit (passive): anybody in his way is something to jump off. Where others kick people across the room he only gives them a shove and is
## off, higher and faster, the way he's steering; coming down on somebody's head does the same by itself. Every one before he touches
## the ground hits harder than the last, and gives him a Moon Hop back.

const UP := 8.8
const ALONG := 7.0
const MOST := 5

var chain := 0
var _wait := 0.0


func on_enemy_kick(enemy: Node) -> bool:
	_spring(enemy as Node3D, false)
	return true


func tick(real: float) -> void:
	_wait = maxf(_wait - real, 0.0)
	if player.is_on_floor():
		chain = 0
		return
	if _wait > 0.0 or player.velocity.y > -2.5 or player.hands_busy():
		return
	for e: Node3D in player._kick_targets():
		var to := player.global_position - e.global_position
		if Vector2(to.x, to.z).length() < 0.75 and to.y > 1.0 and to.y < 2.5:
			_spring(e, true)
			return


func _spring(e: Node3D, above: bool) -> void:
	chain = mini(chain + 1, MOST)
	_wait = 0.2
	var away: Vector3 = player.global_position - e.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.05 else player.global_basis.z
	var go := away
	var m: Vector2 = player.input.move
	if m.length() > 0.2:
		var dir: Vector3 = player.global_basis * Vector3(m.x, 0, m.y)
		dir.y = 0.0
		dir = dir.normalized()
		go = dir if above or dir.dot(away) > -0.2 else (dir.bounce(away) + away * 0.4).normalized()
	if e.get("armored") != true:
		var shove := float(row.get("shove", 5.0))
		var r := Combat.apply(e, {"amount": float(player.profile.get("kick", 16.0)) * (1.0 + 0.25 * (chain - 1)), "point": e.global_position + Vector3.UP * (1.7 if above else 1.0),
			"dir": Vector3.DOWN if above else -away, "source": player, "kind": "kick", "shove": Vector3.ZERO if above else -away * shove, "stun": 0.4})
		player.report_hit(e, r)
	player.velocity = go * maxf(ALONG, player.hspeed() * 0.9) + Vector3.UP * UP
	player.momentum = true
	player.sliding = false
	player.coyote_t = 0.0
	player.kicks += 1
	for a: AbilityBase in player.kit.each():
		if a.has_method("refund"):
			a.call("refund")
	Sfx.play_at("boing", player.global_position, 0.0)
	Sfx.play_at("kick", player.global_position, -4.0)
	Fx.ring(player, player.global_position, 0.9, Color(1.0, 0.96, 0.86), 0.2)
	Game.hitstop(0.04, player)
	Game.shake(0.25, player)


func info() -> Dictionary:
	return {"stacks": chain, "ready": true, "on": chain > 0}
