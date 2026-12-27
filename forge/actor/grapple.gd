class_name Grapple
extends RefCounted
## A ForgePlayer's grapple hook (BERT-FORGE §4.12). MOVEMENT or the profile says what it bites ("grapple"): "points", the
## GrapplePoints of a level; "all", any wall, ceiling or enemy as well, with a key of its own; "none", they have none.
## It pulls them to what it holds, or they swing on it. Jump lets go with a leap, crouch just lets go.

const REACH := 20.0              # metres, from the eyes
const LEAST := 2.2               # nearer than this there's nothing to pull
const CONE := 0.21               # rad off the middle of the view and still meant
const FLIES := 95.0              # m/s, the hook
const PULL := 80.0               # m/s² up to
const SPEED := 21.0              # m/s, being pulled
const HANDS := 1.75              # above the feet
const PUSH := 15.0               # m/s² while swinging, the way they want to go
const FAST := 15.0               # and how fast that gets them
const REEL := 16.0               # m/s the rope gets shorter on a swing at most, to keep the feet off the ground
const CLEAR := 0.6               # by this much
const REST := 0.2

var p: ForgePlayer
var how := "points"
var reach := REACH
var on := false                  # the hook's out
var holds := false               # and has bitten
var kind := "pull"
var at := Vector3.ZERO           # where it is, or is going
var point: GrapplePoint          # null: it's in a wall, or somebody
var aimed: GrapplePoint          # the one it would go for now
var _rope: GrappleRope
var _out := 0.0                  # metres it has flown
var _long := 0.0                 # the rope of a swing
var _reeled := Vector3.ZERO      # the part of their speed that's only the rope getting shorter
var _goal := Vector3.ZERO        # where the feet go
var _lip := Vector3.INF          # an edge to be pulled over, on the way to _top
var _top := Vector3.ZERO
var _speed := 0.0
var _stuck := 0.0
var _floor := 0.0                # height of the ground they last stood on
var _rest := 0.0
var _was: Array = []             # the points that were lit


func _init(player: ForgePlayer) -> void:
	p = player


# ------------------------------------------------------------------ what it would go for

## The point they're looking at, if the hook can reach it. The points around light up to say so.
func offer() -> GrapplePoint:
	aimed = null
	var lit: Array = []
	if how != "none" and p.level and not p.level.grapples.is_empty() and not p.hands_busy() and not p.dead:
		var eye := p.aim_transform()
		var best := INF
		for g in p.level.grapples:
			if not is_instance_valid(g) or not g.runs() or on and g == point:
				continue
			var from := p.head.global_position
			var far := from.distance_to(g.global_position)
			if far > (g.reach if g.reach > 0.0 else reach) or far < LEAST:
				continue
			var off := (-eye.basis.z).angle_to(g.global_position - eye.origin)
			if off > 0.9 or not Combat.line_clear(p.get_world_3d().direct_space_state, from, g.global_position, [p]):
				continue
			lit.append(g)
			var score := off + far * 0.004
			if off < CONE + 1.0 / far and score < best:
				best = score
				aimed = g
	if p.is_local:
		for g: Variant in _was:
			if is_instance_valid(g) and not lit.has(g):
				(g as GrapplePoint).show_as(0)
		for g: GrapplePoint in lit:
			g.show_as(2 if g == aimed else 1)
		_was = lit
	return aimed


## What a character's row says it bites, or the game's MOVEMENT for everybody.
static func of(profile: Dictionary) -> String:
	var said := str(profile.get("grapple", Registry.movement.get("grapple", "points")))
	return said if said in ["points", "all", "none"] else "points"


# ------------------------------------------------------------------ out and in

func hook(g: GrapplePoint) -> bool:
	if how == "none" or not g.runs() or p.dead:
		return false
	point = g
	kind = g.kind
	_throw(g.global_position)
	return true


## The hook of its own key: at what they look at, whatever that is.
func fire() -> void:
	if aimed:
		hook(aimed)
		return
	if how != "all" or p.hands_busy() or _rest > 0.0:
		return
	var eye := p.aim_transform()
	var from := eye.origin
	var way := -eye.basis.z
	var hit := Combat.ray(p.get_world_3d().direct_space_state, from, from + way * (reach + from.distance_to(p.head.global_position)), [p], Layers.WORLD | Layers.ACTOR | Layers.BARRIER)
	_rest = REST
	if hit.is_empty() or (hit.position as Vector3).distance_to(p.head.global_position) < LEAST:
		Sfx.play_at("dry_fire", p.global_position)
		return
	point = null
	kind = "pull"
	var who := hit.collider as Node3D
	if who and who.is_in_group("combatant"):
		if Combat.hostile(p, who):
			_yank(who)
		return
	_throw(hit.position)
	_aim_at_wall(hit.position, hit.normal)


func _throw(where: Vector3) -> void:
	at = where
	on = true
	holds = false
	_out = 0.0
	_stuck = 0.0
	_lip = Vector3.INF
	_show()
	_tell()
	Sfx.play_at("hook", p.global_position + Vector3.UP * 1.4, 0.0)


## Somebody light comes flying; somebody armoured doesn't, so it's the other way round.
func _yank(who: Node3D) -> void:
	if who.get("armored") == true or who is Enemy and (who as Enemy).def.get("dazable", false) == true:
		_throw(who.global_position + Vector3.UP * 1.2)
		_goal = who.global_position + (p.global_position - who.global_position).normalized() * 1.7 + Vector3.UP * 0.3
		return
	var to := p.global_position - who.global_position
	to.y = 0.0
	var up := 4.0 + to.length() * 0.2                  # high enough to land in front of them
	var away := maxf(to.length() - 1.6, 0.0) / (2.0 * up / Enemy.GRAVITY)
	var r := Combat.apply(who, {"amount": 4.0, "point": who.global_position + Vector3.UP, "dir": to.normalized(), "source": p, "kind": "kick",
		"stun": 0.7, "launch": (to.normalized() * minf(away, 24.0) + Vector3.UP * up) / Enemy.THROWN})
	p._on_hit_result(who, r)
	Sfx.play_at("hook", p.global_position + Vector3.UP * 1.4, 0.0)
	Sfx.play_at("hook_bite", who.global_position, 0.0)
	_show()
	_rope.flick(who)


## Where the feet have to go for a hook in the bare wall: up over its top if that's near, else in front of it.
func _aim_at_wall(where: Vector3, n: Vector3) -> void:
	if n.y > 0.7:                                     # a floor
		_goal = where + Vector3.UP * 0.1
		return
	if n.y < -0.5:                                    # a ceiling
		_goal = where + Vector3.DOWN * (ForgePlayer.HEIGHT + 0.3)
		return
	var out := Vector3(n.x, 0, n.z).normalized()
	_goal = where + out * 0.55 + Vector3.DOWN * HANDS
	var space := p.get_world_3d().direct_space_state
	var in_ := where - out * 0.6
	var top := Combat.ray(space, in_ + Vector3.UP * 2.6, in_ + Vector3.DOWN * 0.3, [p], Layers.WORLD)
	if top.is_empty() or (top.normal as Vector3).y < 0.7:
		return
	var up: Vector3 = top.position
	if (p.level == null or p.level.is_ledge_floor(up)) and Combat.line_clear(space, up + Vector3.UP * 0.1, up + Vector3.UP * 1.8, [p]):
		_lip = Vector3(where.x, up.y + 0.06, where.z) + out * 0.5
		_top = up + Vector3.UP * 0.05
		_goal = Vector3(_lip.x, minf(up.y - 1.2, maxf(_goal.y, up.y - 1.9)), _lip.z)


## And for a point: onto the ledge beside it, over the edge that's nearest, or as far as the ring.
func _aim_at_point() -> void:
	_goal = at + Vector3.DOWN * (HANDS - 0.2)
	if not point.lands:
		return
	var land := point.land
	var here := p.global_position
	var side := Vector3.ZERO
	var near := INF
	for s in point.sides:
		var d := here.distance_to(land + s * LevelData.CELL)
		if d < near:
			near = d
			side = s
	if here.y > land.y - 0.4 or side == Vector3.ZERO:
		var to := here - land
		to.y = 0.0
		_goal = land + to.limit_length(0.7) + Vector3.UP * 0.35
		return
	_lip = land + side * (LevelData.CELL * 0.5 + 0.45) + Vector3.UP * 0.06
	_top = land + side * 0.75 + Vector3.UP * 0.05
	_goal = _lip + Vector3.DOWN * 1.1


func _bite() -> void:
	holds = true
	p.sliding = false
	p.rolling = false
	p.charging = false
	p.momentum = false
	p.climb.on = null
	p.kicks = 0
	p.kick_bonus = 0
	p.zip.let_go(p.velocity)
	var to := at - (p.global_position + Vector3.UP * HANDS)
	_reeled = Vector3.ZERO
	if kind == "swing":
		_long = maxf(to.length(), 2.5)
		var flat := Vector3(to.x, 0, to.z).normalized()
		p.velocity = p.velocity + flat * maxf(8.5 - p.velocity.dot(flat), 0.0)
		p.velocity.y = maxf(p.velocity.y, 3.0)
	else:
		if point:
			_aim_at_point()
		_speed = maxf(p.velocity.dot(to.normalized()), 7.0)
	Sfx.play_at("hook_bite", at, 2.0)
	if p.is_local:
		Rumble.play(0.4, 0.3, 0.08)


func let_go() -> void:
	if not on:
		return
	on = false
	holds = false
	point = null
	_rest = REST
	if _rope:
		_rope.away()
	_tell()


## Lets go with this speed, flying.
func _fly(push: Vector3) -> void:
	let_go()
	p.velocity = push
	p.momentum = true
	p._was_floor = false
	p._left_y = p.global_position.y
	p._carried = Vector3.ZERO


# ------------------------------------------------------------------ every tick

## Takes over the frame's movement while it returns true.
func tick(delta: float, real: float) -> bool:
	_rest = maxf(_rest - real, 0.0)
	if p.is_on_floor() and not holds and p.zip.on == null:
		_floor = p.global_position.y
	if p.input.just_pressed("grapple"):
		fire()
	if not on:
		return false
	if point != null and (not is_instance_valid(point) or not point.runs()) or p.dead:
		let_go()
		return false
	if not holds:
		_out += FLIES * delta
		if _out < at.distance_to(p.global_position + Vector3.UP * HANDS):
			return false                       # still on its way: they go on running
		_bite()
	if p.input.just_pressed("jump"):
		_leap()
		return false
	if p.input.just_pressed("crouch"):
		_fly(p.velocity)
		return false
	return _swing(delta) if kind == "swing" else _pull(delta)


func _leap() -> void:
	var v := p.velocity * (1.1 if kind == "swing" else 0.8)
	v.y = maxf(v.y, 0.0) * 0.6 + p.jump_velocity * 0.9
	_fly(v)
	Sfx.play_at("jump", p.global_position, -4.0)


func _pull(delta: float) -> bool:
	var to := _goal - p.global_position
	_speed = move_toward(_speed, SPEED, PULL * delta)
	var was := p.global_position
	p.velocity = to.normalized() * minf(_speed, to.length() / maxf(delta, 0.0001))
	p.move_and_slide()
	_stuck = _stuck + delta if was.distance_to(p.global_position) < _speed * delta * 0.3 else 0.0
	if p.global_position.distance_to(_goal) < 0.45 or _stuck > 0.12:
		_arrive(to.normalized())
		return false
	return true


func _arrive(way: Vector3) -> void:
	var here := p.global_position
	if _lip != Vector3.INF and here.y > _lip.y - 2.4 and Vector2(here.x - _lip.x, here.z - _lip.z).length() < 1.6:
		var lip := _lip
		var top := _top
		let_go()
		p._start_scripted(here, lip, top, 0.34)
		p.mantling = true
		Sfx.play_at("land", here, -4.0)
	elif point and not point.lands:
		var flat := Vector3(way.x, 0, way.z)
		_fly(flat * SPEED * 0.75 + Vector3.UP * clampf(way.y * SPEED * 0.55, 5.0, 9.0))
		Sfx.play_at("dash", here, -6.0)
	else:
		let_go()
		p.velocity = Vector3(way.x, 0, way.z) * 4.0 if point else Vector3.UP * 2.0
		p._was_floor = false
		p._left_y = here.y


## A weight on a rope that they can push. The rope gets shorter until they clear the floor they came from.
func _swing(delta: float) -> bool:
	var hands := p.global_position + Vector3.UP * HANDS
	var r := hands - at
	var high := maxf(at.y - HANDS - _floor - CLEAR, 2.5)
	var v := p.velocity - _reeled
	v.y -= p.gravity * 0.85 * delta
	var wish := p._wish_dir()
	if wish != Vector3.ZERO and Vector2(p.velocity.x, p.velocity.z).dot(Vector2(wish.x, wish.z)) < FAST:
		v += wish * PUSH * delta
	if v.y > 0.0 and r.y > -_long * 0.45:              # high enough: it goes back rather than round
		v *= exp(-7.0 * delta)
	_long = move_toward(_long, minf(_long, Vector2(Vector2(r.x, r.z).length(), high).length()), REEL * delta)
	_reeled = Vector3.ZERO
	if r.length() > _long:
		var n := r.normalized()
		v -= n * maxf(v.dot(n), 0.0)
		_reeled = -n * minf((r.length() - _long) / maxf(delta, 0.0001), REEL + 4.0)
	p.velocity = v + _reeled
	p.move_and_slide()
	_stuck = _stuck + delta if p.is_on_floor() or not Combat.line_clear(p.get_world_3d().direct_space_state, hands, at.move_toward(hands, 0.6), [p]) else 0.0
	if _stuck > 0.25:                              # back on the ground, or round a corner
		_fly(p.velocity)
		return false
	return true


# ------------------------------------------------------------------ the rope, here and on other machines

func _show() -> void:
	if not is_instance_valid(_rope):
		_rope = GrappleRope.new()
		_rope.who = p
		p.add_sibling(_rope)
	_rope.out(at)


func _tell() -> void:
	if ArenaMatch.current and not p.puppet:
		ArenaMatch.current.send_rope(p, at if on else Vector3.INF)


## What the machine says that plays them.
func set_net(where: Vector3) -> void:
	on = where != Vector3.INF
	if on:
		at = where
		_show()
		Sfx.play_at("hook", p.global_position + Vector3.UP * 1.4, -4.0)
	elif is_instance_valid(_rope):
		_rope.away()
