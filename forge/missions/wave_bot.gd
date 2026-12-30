class_name WaveBot
extends RefCounted
## What a bot does in a game of waves when there's nobody in front of it (BERT-FORGE §7.14): it spends its points, puts
## planks back up, goes after the goals, and gives ground when too many come at once. It's what plays with --autoplay.

const AT := 1.9                  # metres from something it wants to use
const CROWD := 3                 # this many this close, and it's time to be somewhere else
const CLOSE := 5.5

var _to: Node3D                  # what it's on its way to
var _run := Vector3.INF
var _run_t := 0.0
var _cross := {}                 # instance id -> not again before this second


## Where to go, or Vector3.INF for "whatever you'd do otherwise".
func goal_for(p: ForgePlayer, fighting: bool) -> Vector3:
	var foes := p.get_tree().get_nodes_in_group("enemy").filter(func(e: Enemy) -> bool: return e.is_alive())
	var near := foes.filter(func(e: Enemy) -> bool: return e.global_position.distance_to(p.global_position) < CLOSE)
	if near.size() >= CROWD or near.size() > 0 and p.hp < p.max_hp * 0.4:
		return _away(p, foes)
	_run = Vector3.INF
	if fighting and p.hp >= p.max_hp * 0.4:
		return Vector3.INF
	if _to == null or not is_instance_valid(_to) or not _still(p, _to):
		_to = _pick(p)
	if _to:
		return stand_at(_to, p.global_position)
	var goal := _goal(p)
	if goal != Vector3.INF:
		return goal
	var best := Vector3.INF
	for e: Enemy in foes:
		if (best == Vector3.INF or e.global_position.distance_to(p.global_position) < best.distance_to(p.global_position)) and p.level.reachable(p.global_position, e.global_position):
			best = e.global_position
	return best if best != Vector3.INF else p.global_position


## Called every tick: it has got there, so it uses the thing.
func use(p: ForgePlayer) -> void:
	if _to == null or not is_instance_valid(_to) or p.global_position.distance_to(stand_at(_to, p.global_position)) > AT or absf(p.global_position.y - _to.global_position.y) > 1.5:
		return
	if not _still(p, _to):
		_to = null
		return
	_to.call("interact", p)
	if _to is BuySpot:
		_cross[_to.get_instance_id()] = Time.get_ticks_msec() + int(3000.0 / maxf(Engine.time_scale, 0.1))
		_to = null


## In front of a buying point; on this side of an opening.
static func stand_at(n: Node3D, from: Vector3) -> Vector3:
	var out := -n.global_basis.z
	if n is Boards and n.to_local(from).z > 0.0:
		out = -out
	return n.global_position + out * 1.1


func _still(p: ForgePlayer, n: Node3D) -> bool:
	if n is BuySpot:
		return _worth(p, n as BuySpot) > 0.0
	return n is Boards and (n as Boards).up < (n as Boards).most and _quiet(p, n)


func _quiet(p: ForgePlayer, n: Node3D) -> bool:
	return not p.get_tree().get_nodes_in_group("enemy").any(func(e: Enemy) -> bool: return e.is_alive() and e.global_position.distance_to(n.global_position) < 2.5)


func _pick(p: ForgePlayer) -> Node3D:
	var best: Node3D = null
	var worth := 0.0
	var now := Time.get_ticks_msec()
	for b: BuySpot in p.get_tree().get_nodes_in_group("buy_spot"):
		if int(_cross.get(b.get_instance_id(), 0)) > now:
			continue
		var v := _worth(p, b)
		if v > 0.0:
			v -= b.global_position.distance_to(p.global_position) * 0.4
		if v > worth and p.level.reachable(p.global_position, stand_at(b, p.global_position)):
			worth = v
			best = b
	if best:
		return best
	var far := 14.0
	for b: Boards in p.get_tree().get_nodes_in_group("boards"):
		var d := b.global_position.distance_to(p.global_position)
		if b.window and b.up < b.most - 1 and d < far and _quiet(p, b) and p.level.reachable(p.global_position, stand_at(b, p.global_position)):
			far = d
			best = b
	return best


## How much it wants what's for sale there, 0 for not at all.
func _worth(p: ForgePlayer, b: BuySpot) -> float:
	if not b.works() or b.refusal(p) != "":
		return 0.0
	var cost := b.price_for(p)
	match b.sell:
		"health":
			return 200.0 if p.hp < p.max_hp * 0.45 else 0.0
		"ammo":
			return 150.0 if not p.weapons.is_melee() and p.weapons.reserve_for("r") < 25 else 0.0
		"weapon":
			var id := str(b.row.get("id", ""))
			if p.weapons.variant(id) != "":
				return 0.0
			var have := 0
			for k: String in p.weapons.owned:
				if not p.weapons.is_melee_key(k):
					have = maxi(have, int(Registry.weapon(Tiers.base(k)).get("price", 600)))
			return 100.0 if cost > have and cost >= 700 else 0.0
		"perk":
			return 80.0
		"upgrade":
			return 90.0 if p.weapons.is_melee() == false else 0.0
		"wire":
			return 60.0 if p.score >= cost + 300 and not b.level.wires.is_on(str(b.row.get("wire", ""))) else 0.0
		"armor":
			return 40.0 if p.armor < 20.0 and p.score > cost + 1500 else 0.0
		"trap":
			return 30.0 if p.score > cost + 2500 else 0.0
	return 0.0


## A goal that's on, and can be got to.
func _goal(p: ForgePlayer) -> Vector3:
	var scene := MissionScene.current
	if scene == null:
		return Vector3.INF
	for o: ObjectiveBase in scene.director.objectives:
		if not o.is_goal or not o.active or o.def.get("ends", false) == true:
			continue
		for s: Dictionary in o.spots():
			var at: Vector3 = s.pos
			if p.level.reachable(p.global_position, at):
				var n: Variant = s.get("node")
				if n is Node3D and is_instance_valid(n) and (n as Node3D).has_method("interact") and at.distance_to(p.global_position) < 2.6:
					(n as Node3D).call("interact", p)
				return at
	return Vector3.INF


## Somewhere they aren't.
func _away(p: ForgePlayer, foes: Array) -> Vector3:
	var now := Time.get_ticks_msec() * 0.001 * Engine.time_scale
	if _run != Vector3.INF and now < _run_t and _run.distance_to(p.global_position) > 2.0:
		return _run
	_run_t = now + 2.5
	var most := -INF
	for i in 8:
		var at := p.level.random_point_near(p.global_position, 18.0)
		if at.distance_to(p.global_position) < 5.0 or not p.level.reachable(p.global_position, at):
			continue
		var room := 99.0
		for e: Enemy in foes:
			room = minf(room, e.global_position.distance_to(at))
		if room > most:
			most = room
			_run = at
	return _run
