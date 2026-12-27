class_name LadderRide
extends RefCounted
## Takes an enemy or an NPC up or down a ladder that lies on their path: to it, along it, and off it. (ZipRide: a zipline.)
## One at a time; the next waits. Being thrown or stunned knocks them off (let_go).

var body: CharacterBody3D
var ladder: Ladder
var to := Vector3.ZERO
var stage := 0                   # 0 going to it, 1 on it, 2 stepping off


## If a -> b goes by ladder or zipline, the ride. null if not.
static func between(b: CharacterBody3D, level: GridLevel, a: Vector3, to_: Vector3) -> LadderRide:
	if level == null:
		return null
	var l := level.ladder_between(a, to_)
	if l == null:
		var z := level.zip_between(a, to_)
		return ZipRide.on_line(b, z, a) if z else null
	var r := LadderRide.new()
	r.body = b
	r.ladder = l
	r.to = to_
	return r


## Moves the body; false once it's off again.
func tick(delta: float, speed: float) -> bool:
	body.velocity = Vector3.ZERO
	var at := body.global_position
	match stage:
		0:
			var line := ladder.point(at.y)
			if ladder.ride and ladder.ride != self and is_instance_valid(ladder.ride.body) and ladder.ride.body.is_alive() and at.distance_to(line) < 1.6:
				return true
			ladder.ride = self
			body.global_position = at.move_toward(line, maxf(speed, 2.0) * delta)
			if at.distance_to(line) < 0.05:
				stage = 1
		1:
			var goal := ladder.point(to.y)
			body.global_position = at.move_toward(goal, (2.8 if to.y > at.y else 3.6) * delta)
			if at.distance_to(goal) < 0.03:
				stage = 2
		2:
			var end := Vector3(to.x, at.y, to.z)
			body.global_position = at.move_toward(end, maxf(speed, 2.0) * delta)
			if at.distance_to(end) < 0.5:
				let_go()
				return false
	return true


## Which way to look on the way.
func facing() -> Vector3:
	return ladder.dir


func let_go() -> void:
	if ladder.ride == self:
		ladder.ride = null


## The body's pose while it's on the rungs.
func pose(model: VoxelCharacter) -> void:
	if model == null:
		return
	model.stance = "climb" if stage == 1 else ""
	model.climb_step = body.global_position.y - ladder.foot.y
