class_name CompanionBrain
extends BotBrain
## Keeps a Companion near the player, and makes it fight once there is a fight (BERT-FORGE §7.11). It never
## starts one: it shoots at enemies who are after somebody, at anybody just after the player has fired, and at
## whoever it's been told to get. If it's left behind it comes in from where the player isn't looking.

const FIRED := 3.0              # seconds after a shot of the player's in which any enemy in sight will do
const LOST := 6.0               # seconds out of reach before it takes the short way
const FAR := 9.0

var ordered: Node3D             # whom the player has pointed at
var _lead_fired := 0.0
var _behind := 0.0
var _heard: ForgePlayer
var _fought := false
var _aid := 0.0                 # how long it has been kneeling beside somebody


func think(input: ActorInput, real: float) -> void:
	var c := body as Companion
	if c.leader != _heard and is_instance_valid(c.leader):
		_heard = c.leader
		_heard.fired.connect(func(_p: Vector3) -> void: _lead_fired = FIRED)
	_lead_fired -= real
	if ordered != null and (not is_instance_valid(ordered) or not ordered.is_alive()):
		ordered = null
	repath_every = 0.4
	super(input, real)
	if c.dead or not enabled or c.ride.on:
		return
	_help_up(c, real)
	_keep_loaded(c)
	_catch_up(c, real)
	var fighting := target != null and _seen_t > 0.0
	if fighting and not _fought:
		c.say("fight")
	_fought = fighting


func _wants(p: ForgePlayer, n: Node3D, d: float) -> float:
	if n == ordered:
		return -1.0
	var e := n as Enemy
	var lead := (body as Companion).leader
	if e == null or d > 40.0 or not is_instance_valid(lead):
		return INF
	if not e.state in ["chase", "search"] and _lead_fired <= 0.0:
		return INF
	if n.global_position.distance_to(lead.global_position) > (p as Companion).num("leash", 14.0) * 2.0:
		return INF
	return d * (0.6 if e.target == lead else 1.0)


## The nearest player who is on the floor and can still be helped (§7.14).
static func _hurt(c: Companion) -> ForgePlayer:
	var best: ForgePlayer = null
	for p: ForgePlayer in c.get_tree().get_nodes_in_group("player").filter(func(n: Node) -> bool: return n is ForgePlayer and n.down):
		if best == null or p.global_position.distance_to(c.global_position) < best.global_position.distance_to(c.global_position):
			best = p
	return best


func _help_up(c: Companion, real: float) -> void:
	var who := _hurt(c)
	if who == null or who.global_position.distance_to(c.global_position) > 2.0:
		_aid = 0.0
		return
	_aid += real
	if _aid < Coop.num("help") * 1.5:
		return
	_aid = 0.0
	if who.puppet:
		PlayScene.here.send_help(who, c)
	else:
		who.helped(c)


## INF: stay where you are.
func _choose_goal(p: ForgePlayer, fighting: bool) -> Vector3:
	var c := p as Companion
	var at := c.global_position
	var hurt := _hurt(c)
	if hurt:
		eager = 2.0
		return hurt.global_position if at.distance_to(hurt.global_position) > 1.3 else Vector3.INF
	if not is_instance_valid(c.leader):
		return Vector3.INF
	var lift := Elevator.waiting_for(c.level, c)
	if lift:
		return lift.place_for(c)      # the player is in the elevator, with the doors open
	var away := at.distance_to(c.leader.global_position)
	if ordered != null:
		return ordered.global_position if not fighting or c.weapons.is_melee() else Vector3.INF
	if c.waiting:
		return c.post if at.distance_to(c.post) > 1.4 else Vector3.INF
	var leash := c.num("leash", 14.0)
	eager = 0.4 if away < leash * 0.6 else 1.6
	if fighting and away < leash * (1.0 if c.weapons.is_melee() else 0.6):
		return target.global_position if c.weapons.is_melee() else Vector3.INF
	if away < c.num("near", 3.0) and absf(at.y - c.leader.global_position.y) < 1.5:
		return Vector3.INF
	return c.leader.global_position


## Onto the platform the player stands on, if it can be reached from here, and there they stay with them.
func _straight(p: ForgePlayer) -> Vector3:
	var c := p as Companion
	if driver.want:                      # and into the vehicle they're at the wheel of
		return driver.last_steps(p)
	if c.waiting or ordered != null or not is_instance_valid(c.leader) or c.level == null or not c.level.drops and MovingPlatform.under(c.leader) == null:
		return Vector3.INF
	return MovingPlatform.place_beside(c, c.leader)


## Walks when the player walks, and looks where they look while standing about.
func _calm(p: ForgePlayer, input: ActorInput, going: bool) -> float:
	var lead := (p as Companion).leader
	if not is_instance_valid(lead):
		return p.yaw
	input.set_held("sprint", going and (p.global_position.distance_to(lead.global_position) > 6.0 or lead.sprint_on()))
	input.set_held("crouch", not going and lead.crouch_amt > 0.5 and not lead.sliding)
	return p.yaw if going else lead.yaw + sin(Time.get_ticks_msec() * 0.0004 + p.get_instance_id() % 7) * 0.7


func _aside(p: ForgePlayer) -> Vector3:
	var away := Vector3.ZERO
	for o: Node3D in p.get_tree().get_nodes_in_group("companion") + p.get_tree().get_nodes_in_group("player"):
		var d := p.global_position - o.global_position
		d.y = 0.0
		if o == p or d.length() > 1.5:
			continue
		away += d.normalized() if d.length() > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, float(p.get_instance_id() % 6))
	if away == Vector3.ZERO:
		return away
	away = away.normalized()
	var at := p.global_position + Vector3.UP * 0.4
	if not Combat.line_clear(p.get_world_3d().direct_space_state, at, at + away * 0.8, [p]):
		return Vector3.ZERO
	return away * 0.45


## They carry enough. Nobody wants to share a clip with a friend who can't shoot straight.
func _keep_loaded(c: Companion) -> void:
	var w := c.weapons
	if w.is_melee():
		return
	var ammo := str(w.wr().get("ammo", ""))
	if ammo != "":
		w.reserve[ammo] = maxi(int(w.reserve.get(ammo, 0)), int(w.wr().get("mag", 1)) * 2)


func _catch_up(c: Companion, real: float) -> void:
	if not is_instance_valid(c.leader) or c.waiting or ordered != null or c.leader.dead or Cutscene.active():
		_behind = 0.0
		return
	var to := c.global_position - c.leader.global_position
	if to.length() < FAR and absf(to.y) < 2.0:
		_behind = 0.0
		return
	_behind += real * (3.0 if to.length() > 40.0 else 1.0)
	if _behind < LOST:
		return
	if _behind < LOST * 2.0 and c.leader.is_on_floor() == false or MovingPlatform.under(c.leader):
		return
	var spot := beside(c.level, c.leader)
	if spot == Vector3.INF:
		return
	_behind = 0.0
	c.global_position = spot + Vector3.UP * 0.05
	c.velocity = Vector3.ZERO
	c.set_facing(c.leader.yaw)
	_path = PackedVector3Array()


## Somewhere to stand near `who`, out of their sight if there is such a place.
static func beside(level: GridLevel, who: ForgePlayer, distance := 2.6) -> Vector3:
	var at := who.global_position
	if level == null:
		return at
	var back := who.global_basis.z
	for d: float in [distance, distance * 0.5]:
		for a: float in [0.0, 0.7, -0.7, 1.3, -1.3, 2.0, -2.0]:
			var p := at + back.rotated(Vector3.UP, a) * d
			var hit := Combat.ray(who.get_world_3d().direct_space_state, p + Vector3.UP * 1.2, p + Vector3.DOWN * 1.2, [who], Layers.WORLD)
			if hit.is_empty() or (hit.normal as Vector3).y < 0.6:
				continue
			if Combat.line_clear(who.get_world_3d().direct_space_state, at + Vector3.UP * 1.2, (hit.position as Vector3) + Vector3.UP * 1.0, [who]):
				return hit.position
	return at
