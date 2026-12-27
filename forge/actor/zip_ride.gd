class_name ZipRide
extends LadderRide
## Takes an enemy or an NPC along a zipline that lies on their path: under it, along it, and down at the other end. They
## go one after the other. Being thrown or stunned makes them let go, wherever they are.

const PACE := 0.75               # of the speed a player gets
const APART := 3.5               # metres between two of them

var zip: Zipline
var way := 1
var _s := 0.0
var _up := 0.0


static func on_line(b: CharacterBody3D, z: Zipline, a: Vector3) -> ZipRide:
	var r := ZipRide.new()
	r.body = b
	r.zip = z
	r.way = 1 if a.distance_to(z.global_position) < a.distance_to(z.global_position + z.to) else -1
	r._s = 0.0 if r.way > 0 else z.length
	return r


func facing() -> Vector3:
	return zip.dir * way


func tick(delta: float, speed: float) -> bool:
	body.velocity = Vector3.ZERO
	if not is_instance_valid(zip):
		return false
	var at := body.global_position
	if stage == 0:
		var foot := zip.global_position + (Vector3.ZERO if way > 0 else zip.to)
		foot.y = at.y
		if at.distance_to(foot) > 0.1:
			body.global_position = at.move_toward(foot, maxf(speed, 2.0) * delta)
			return true
		if not zip.runs():
			return false
		if zip.last and zip.last != self and zip.last.hangs() and is_instance_valid(zip.last.body) and absf(zip.last._s - _s) < APART:
			return true
		zip.last = self
		stage = 1
		Sfx.play_at("rung", at)
	var goal := zip.point(_s) + Vector3.DOWN * Zipline.HANG
	if _up < 1.0:
		_up = minf(_up + delta * 4.0, 1.0)
		body.global_position = at.lerp(goal, _up)
		return true
	_s = move_toward(_s, zip.length if way > 0 else 0.0, zip.speed * PACE * delta)
	body.global_position = zip.point(_s) + Vector3.DOWN * Zipline.HANG
	if (_s >= zip.length - 0.01) if way > 0 else (_s <= 0.01):
		let_go()
		return false
	return true


func hangs() -> bool:
	return stage == 1


func let_go() -> void:
	stage = 2
	if is_instance_valid(zip) and zip.last == self:
		zip.last = null


func pose(model: VoxelCharacter) -> void:
	if model:
		model.stance = "hang" if stage == 1 else ""
