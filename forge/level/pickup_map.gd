class_name PickupMap
extends Node
## Knows where everything lies that can be picked up (BERT-FORGE §10.6), so that nobody has to go through all of it to find
## what's near, and lets it rest while the camera is too far away to make it out: no turning, no glow, not drawn. A big
## level has a thousand such things.

const LOT := 24.0                  # metres: the level is divided into squares of this size
const SEEN := 90.0                 # from further off nobody can tell what it is
const EVERY := 0.25                # seconds

var _lots := {}                    # Vector2i -> Array of Pickup
var _awake := {}                   # the lots around the camera
var _t := 0.0


static func lot(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / LOT), floori(pos.z / LOT))


func add(p: Pickup) -> void:
	var at := lot(p.global_position)
	if not _lots.has(at):
		_lots[at] = []
	(_lots[at] as Array).append(p)
	p.rest(not _awake.has(at))


## What lies within so many metres, and not much higher or lower than `tall`.
func near(pos: Vector3, metres: float, tall := 2.0) -> Array[Pickup]:
	var out: Array[Pickup] = []
	var a := lot(pos - Vector3(metres, 0, metres))
	var b := lot(pos + Vector3(metres, 0, metres))
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			for k in _there(Vector2i(x, y)):
				var to := k.global_position - pos
				if k.visible and absf(to.y) < tall and to.x * to.x + to.z * to.z < metres * metres:
					out.append(k)
	return out


func _there(at: Vector2i) -> Array[Pickup]:
	var out: Array[Pickup] = []
	var all: Array = _lots.get(at, [])
	for i in range(all.size() - 1, -1, -1):
		if not is_instance_valid(all[i]) or (all[i] as Pickup).is_queued_for_deletion():
			all.remove_at(i)
		else:
			out.append(all[i])
	return out


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = EVERY
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var now := {}
	var a := lot(eye - Vector3(SEEN, 0, SEEN))
	var b := lot(eye + Vector3(SEEN, 0, SEEN))
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var at := Vector2i(x, y)
			var mid := Vector3((x + 0.5) * LOT, minf(eye.y, 12.0), (y + 0.5) * LOT)      # from the air it's further
			if _lots.has(at) and eye.distance_to(mid) < SEEN + LOT * 0.5:
				now[at] = true
	for at: Vector2i in now:
		if not _awake.has(at):
			for k in _there(at):
				k.rest(false)
	for at: Vector2i in _awake:
		if not now.has(at):
			for k in _there(at):
				k.rest(true)
	_awake = now
