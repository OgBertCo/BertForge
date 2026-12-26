class_name AimHelp
extends RefCounted
## Help with aiming for whoever plays with a controller (BERT-FORGE §13.9). It never touches the mouse, and it never
## bends a shot: bullets go where the crosshair is. What it does, by the setting "aim_help":
##   slow     the stick turns more slowly over a body, so you don't shoot past it
##   follow   the view keeps up with part of how a body moves past you
##   settle   it drifts to the middle of the body, from hip to chest and no higher
##   snap     raising your sights near somebody turns you to them, once
## The head is the player's own business. Pushing the stick up lets go of the settling, and once the crosshair is on a
## head it stays off until it leaves: a headshot is always a flick of theirs. Recoil that climbs there isn't one.
##
## Nobody is helped to find who they can't see, or who is cloaked, and nothing happens with hands off the controller.

## cone: degrees round a body where it begins, settle: degrees a second, snap: degrees, reach: metres
const LEVELS := {
	"light": {"cone": 2.0, "slow": 0.70, "follow": 0.25, "settle": 7.0, "snap": 0.0, "reach": 35.0},
	"normal": {"cone": 3.5, "slow": 0.50, "follow": 0.50, "settle": 16.0, "snap": 7.0, "reach": 45.0},
	"strong": {"cone": 5.5, "slow": 0.38, "follow": 0.70, "settle": 30.0, "snap": 13.0, "reach": 60.0},
}
const MELEE_REACH := 7.0
const HIP := 0.45                  # of their height
const CHEST := 0.72
const FLICK := 0.35                # how far up the stick has to go to be a flick
const FLICK_TIME := 0.7            # to get from the body to the head
const SNAP_TIME := 0.11
const SNAP_REST := 0.6
const KEEP := 1.5                  # degrees: whoever is helped with already goes first

var target: Node3D
var over := 0.0                    # 0..1, how much the crosshair is on them
var heads := false                 # the crosshair is on their head, and the player put it there
var _was := Vector2.ZERO           # where they were seen last: yaw, pitch
var _flick := 0.0
var _aimed := false
var _snap_t := 0.0
var _snap := Vector2.ZERO          # turn still to go
var _rest := 0.0


## Changes `look` (as in ActorInput: right and down are positive) for one tick. `stick`: the right one.
func steer(p: ForgePlayer, look: Vector2, stick: Vector2, input: ActorInput, real: float) -> Vector2:
	var l: Dictionary = LEVELS.get(str(Game.settings.get("aim_help", "normal")), {})
	if l.is_empty() or p.dead or p.weapons == null or p.hands_busy():
		target = null
		return look
	var eye := p.aim_transform()
	var melee := p.weapons.is_melee()
	var zoom := clampf(p.active_camera().fov / maxf(float(Game.settings.fov), 1.0), 0.2, 1.0) if p.active_camera() else 1.0
	var cone := deg_to_rad(float(l.cone)) * zoom * (2.0 if melee else 1.0)
	var snap := 0.0 if melee else deg_to_rad(float(l.snap))
	var old := target
	target = _pick(p, eye, maxf(cone, snap), MELEE_REACH if melee else float(l.reach))
	_flick = maxf(_flick - real, 0.0)
	_rest = maxf(_rest - real, 0.0)
	var raised := p.aiming and not _aimed
	_aimed = p.aiming
	if target == null:
		over = 0.0
		heads = false
		_snap_t = 0.0
		return look
	var b := body(target, eye)
	var view := angles(-eye.basis.z)
	if target != old:
		_was = b.mid
		heads = false
		_snap_t = 0.0
	var moved := Vector2(angle_difference(_was.x, b.mid.x), b.mid.y - _was.y)
	_was = b.mid
	over = 1.0 - smoothstep(0.0, cone, _outside(b, view))
	if stick.y < -FLICK:
		_flick = FLICK_TIME
	heads = view.y > b.neck and view.y < b.top + cone * 0.5 and (heads or _flick > 0.0)
	var free := heads or _flick > 0.0
	# hands off: nothing turns by itself
	if stick.length() < 0.05 and input.move.length() < 0.1 and not input.is_held("fire") and not p.aiming:
		return look
	# 1. slower over a body, less so far over or right up close, and hardly at all on the way up to a head
	var slow := lerpf(1.0, float(l.slow), over * smoothstep(1.2, 4.0, b.far) * (1.0 - 0.5 * smoothstep(0.85, 1.0, stick.length())))
	look.x *= slow
	look.y *= lerpf(slow, 1.0, 0.6) if _flick > 0.0 and not heads else slow
	# 2. keeping up with them
	var turn := moved * float(l.follow) * over
	# 3. settling on the body. Somebody on the move is the player's to track: it hardly settles then
	var want := Vector2(angle_difference(view.x, b.mid.x), clampf(view.y, b.hip, b.chest) - view.y)
	if over > 0.0 and _snap_t <= 0.0:
		var calm := 1.0 - 0.9 * smoothstep(deg_to_rad(1.0), deg_to_rad(7.0), moved.length() / maxf(real, 0.0001))
		var rate := deg_to_rad(float(l.settle)) * zoom * over * calm * real
		turn.x += clampf(want.x * 0.5, -rate, rate)
		if not free:
			turn.y += clampf(want.y * 0.5, -rate, rate)
	# 4. raising the sights
	if raised and snap > 0.0 and _rest <= 0.0 and want.length() < snap + b.wide:
		_snap_t = SNAP_TIME
		_snap = Vector2(want.x, 0.0 if free else want.y)
		_rest = SNAP_REST
	if _snap_t > 0.0:
		var part := _snap * minf(real / _snap_t, 1.0)
		_snap -= part
		_snap_t -= real
		turn += part
	return look - turn


## Yaw and pitch of a direction, as the player's own.
static func angles(to: Vector3) -> Vector2:
	return Vector2(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))


## How somebody looks from here, in angles: {mid (yaw, pitch of the chest), hip, chest, neck, top, foot, wide, far}.
static func body(t: Node3D, eye: Transform3D) -> Dictionary:
	var def: Variant = t.get("def")
	var h := float((def as Dictionary).get("height", 1.8)) if def is Dictionary else 1.8
	var r := float((def as Dictionary).get("radius", 0.38)) if def is Dictionary else 0.38
	if t is ForgePlayer:
		h = (t as ForgePlayer).capsule.height
	var neck := Enemy.HEAD_H * float((def as Dictionary).get("scale", 1.0)) if t is Enemy else h * 0.82
	var to := t.global_position - eye.origin
	var flat := maxf(Vector2(to.x, to.z).length(), 0.3)
	var up := func(k: float) -> float: return atan2(to.y + k, flat)
	return {"mid": Vector2(atan2(-to.x, -to.z), up.call(h * CHEST * 0.9)), "hip": up.call(h * HIP), "chest": up.call(minf(h * CHEST, neck - 0.15)),
		"neck": up.call(neck), "top": up.call(maxf(h, neck + 0.25)), "foot": up.call(0.1), "wide": atan(r / flat), "far": flat}


## How far beside a body the view is, in radians. 0: on it.
static func _outside(b: Dictionary, view: Vector2) -> float:
	var x := maxf(absf(angle_difference(view.x, b.mid.x)) - float(b.wide), 0.0)
	var y := maxf(maxf(float(b.foot) - view.y, view.y - float(b.top)), 0.0)
	return Vector2(x * cos(view.y), y).length()


func _pick(p: ForgePlayer, eye: Transform3D, wide: float, reach: float) -> Node3D:
	var view := angles(-eye.basis.z)
	var found := []
	for n: Node in p.get_tree().get_nodes_in_group("combatant") + p.get_tree().get_nodes_in_group("aim_target"):
		var t := n as Node3D
		if t == null or t == p or not Combat.hostile(p, t) or (t.has_method("is_alive") and not t.is_alive()):
			continue
		if t.global_position.distance_to(eye.origin) > reach or (t.get("kit") != null and t.kit.hides_player()):
			continue
		var off := _outside(body(t, eye), view)
		if off > wide:
			continue
		found.append([off + deg_to_rad(eye.origin.distance_to(t.global_position) * 0.02 - (KEEP if t == target else 0.0)), t])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for f: Array in found.slice(0, 3):
		var t: Node3D = f[1]
		var at := SeenMap._middle(t)
		if Combat.line_clear(p.get_world_3d().direct_space_state, eye.origin, at, [p, t]) and not HazardCloud.blocks(p.get_tree(), eye.origin, at):
			return t
	return null
