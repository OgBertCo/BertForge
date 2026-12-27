class_name RoyaleBots
extends RefCounted
## What bots do in a battle royale (BERT-FORGE §16.5): choose somewhere to come down, find a gun, and whatever else they
## lack, look for the others, and be inside the ring in time. BotBrain does the walking and the shooting.

const PACE := 5.6                  # m/s they get along at, corners and all
const SIGHT := [18.0, 28.0, 42.0, 60.0]  # metres they notice somebody at, by how far the ring has come: at first there's enough else to do
const NEAR := 9.0                  # and closer than this whichever way they look
const EARLY := 8.0                 # seconds they like to have left
const PATIENCE := 14.0             # seconds they try to get to one thing

var game: RoyaleGame
var minds := {}                    # id -> {drop, leave, stage, inside, roam, roam_t, loot, loot_t, skip}


func _init(g: RoyaleGame) -> void:
	game = g


func enter(id: int, p: ForgePlayer) -> void:
	if not p.brain is BotBrain:
		return
	p.bot_scale = float(game.rules.spare)
	minds[id] = {"drop": Vector3.INF, "leave": 0.0, "stage": -1, "inside": Vector3.INF, "roam": Vector3.INF, "roam_t": 0.0, "loot": null, "loot_t": 0.0, "skip": {}}
	if game.ship:
		_choose_drop(id)


## One of the places with loot that can be reached from the airship's way, and not where everybody goes. Mates stay together.
func _choose_drop(id: int) -> void:
	var m: Dictionary = minds[id]
	var spots := game.scene.level.spawn_points(RoyaleGame.SPOT)
	var best := Vector3.INF
	var fewest := INF
	for mate: int in game.side_of(id):
		if mate != id and minds.has(mate) and minds[mate].drop != Vector3.INF:
			best = (minds[mate].drop as Vector3) + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
	if best == Vector3.INF:
		for i in 20:
			if spots.is_empty():
				break
			var at: Vector3 = spots[randi() % spots.size()].pos
			if game.ship.nearest(at).y > 95.0:
				continue
			var n := 0.0
			for other: int in minds:
				n += clampf(1.6 - (minds[other].drop as Vector3).distance_to(at) / 50.0, 0.0, 1.0) if other != id else 0.0
			if n + randf() * 0.5 < fewest:
				fewest = n
				best = at
	if best == Vector3.INF:
		best = game.ship.at(game.ship.over * randf_range(0.3, 0.9))
		best.y = 0.0
	var open := game.scene.level.open_near(best)        # beside the house, not on its roof
	m.drop = open if open != Vector3.INF else best
	m.leave = game.ship.nearest(best).x + randf_range(-0.8, 0.4)


## In the air.
func steer(p: ForgePlayer, input: ActorInput, real: float) -> void:
	var m: Dictionary = minds.get(PlayScene.id_of(p), {})
	if m.is_empty():
		return
	if p.dive.how == SkyDive.ABOARD:
		if game.ship and not game.ship.closed and game.t >= float(m.leave):
			input.tap("jump")
		return
	var to: Vector3 = (m.drop as Vector3) - p.global_position
	to.y = 0.0
	if to.length() > 1.5:
		var way := p.global_basis.inverse() * (to.normalized() * clampf(to.length() / 6.0, 0.15, 1.0))
		input.move = Vector2(way.x, way.z)
		input.look.x = -clampf(wrapf(atan2(-to.x, -to.z) - p.yaw, -PI, PI), -3.0 * real, 3.0 * real)


# ------------------------------------------------------------------ on the ground

## What it's after lies right there: as the crow flies. INF: not yet.
func last_steps(p: ForgePlayer) -> Vector3:
	var m: Dictionary = minds.get(PlayScene.id_of(p), {})
	if m.is_empty() or not is_instance_valid(m.loot):
		return Vector3.INF
	var at: Vector3 = (m.loot as Pickup).global_position
	if Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length() > 3.4 or absf(at.y - p.global_position.y) > 1.2:
		return Vector3.INF
	return at if Combat.line_clear(p.get_world_3d().direct_space_state, p.global_position + Vector3.UP * 0.6, at + Vector3.UP * 0.6, [p]) else Vector3.INF

static func armed(p: ForgePlayer) -> bool:
	for k: String in p.weapons.owned:
		if not p.weapons.is_melee_key(k) and (int(p.weapons.mags.get(k + "|r", 0)) > 0 or int(p.weapons.reserve.get(str(p.weapons.def_of(k).get("ammo", "")), 0)) > 0):
			return true
	return false


## How much it wants somebody it could see for a target. With bare hands only whoever is close; with a gun whoever is in
## front of it and not too far off, and whoever has just hit it from anywhere.
func wants(p: ForgePlayer, n: Node3D, d: float) -> float:
	if d < NEAR:
		return d
	if not armed(p):
		return INF
	if n == p.last_foe():
		return d * 0.7
	var to := n.global_position - p.global_position
	var ahead := (-p.global_basis.z).dot(to) > 0.35 * d
	return d if ahead and d < float(SIGHT[mini(int(game.ring.now.stage), SIGHT.size() - 1)]) else INF


## Has it got to be somewhere else soon?
func late(p: ForgePlayer) -> bool:
	var now := game.ring.now
	var way := ClosingRing.beyond(p.global_position, now.next_at, float(now.next_r) * 0.85)
	if way <= 0.0:
		return false
	return now.closing or ClosingRing.beyond(p.global_position, now.at, now.r) > -4.0 or way / PACE * 1.3 + EARLY > float(now.left)


## It fights on the way when it has the time.
func hurry(p: ForgePlayer) -> float:
	return 3.0 if late(p) else 1.0


## Where to, INF: nowhere.
func goal_for(p: ForgePlayer, brain: BotBrain, fighting: bool) -> Vector3:
	var id := PlayScene.id_of(p)
	if not minds.has(id):
		return Vector3.INF
	var m: Dictionary = minds[id]
	var now := game.ring.now
	if int(m.stage) != int(now.stage) or m.inside == Vector3.INF:
		m.stage = int(now.stage)
		m.inside = _inside(p.global_position)
		m.roam = Vector3.INF
	if game.squad > 1:
		for i: int in game.side_of(id):
			var n := game.scene.body_of(i)
			if n and n.down and n != p and n.global_position.distance_to(p.global_position) < 70.0:
				_help(p, n, m)
				return n.global_position if n.global_position.distance_to(p.global_position) > 1.6 else Vector3.INF
	if late(p):
		return m.inside
	var gun := armed(p)
	if fighting and gun and p.hp > p.max_hp * 0.45:
		return brain.target.global_position
	var loot := _loot_for(p, m, gun)
	if loot:
		return loot.global_position
	if fighting:
		return brain.target.global_position if gun or brain.target.global_position.distance_to(p.global_position) < 9.0 else m.inside
	# nothing wrong with it: stay near a mate, or have a look round
	for i: int in game.side_of(id):
		var n := game.scene.body_of(i)
		if i != id and n and n.is_alive() and n.dive.how == SkyDive.NONE and (not n.brain is BotBrain or i < id):
			return n.global_position + Vector3(3.2, 0, 0).rotated(Vector3.UP, id * 2.1) if n.global_position.distance_to(p.global_position) > 7.0 else Vector3.INF
	if m.roam == Vector3.INF or game.t > float(m.roam_t) or (m.roam as Vector3).distance_to(p.global_position) < 4.0:
		m.roam = _somewhere(p.global_position)
		m.roam_t = game.t + 30.0
	return m.roam


## A mate is down: once it has been with them for as long as that takes, they're up again.
func _help(p: ForgePlayer, mate: ForgePlayer, m: Dictionary) -> void:
	if mate.global_position.distance_to(p.global_position) > 2.8 or game.t - float(m.get("near_t", -9.0)) > 2.0:
		m.help_t = game.t
	m.near_t = game.t
	if game.t - float(m.help_t) > Coop.num("help") * 1.5:
		m.help_t = game.t
		if mate.puppet:
			game.scene.send_help(mate, p)
		else:
			mate.helped(p)


## A place to stand in the next circle.
func _inside(from: Vector3) -> Vector3:
	var now := game.ring.now
	var level := game.scene.level
	for i in 10:
		var at: Vector2 = now.next_at + Vector2.from_angle(randf() * TAU) * float(now.next_r) * 0.7 * sqrt(randf())
		var spot := level.nearest_floor(Vector3(at.x, 0.0, at.y))
		if ClosingRing.beyond(spot, now.next_at, maxf(float(now.next_r) * 0.85, 2.0)) <= 0.0 and level.reachable(from if not level.wide() else _near_loot(spot), spot):
			return spot
	return level.nearest_floor(Vector3((now.next_at as Vector2).x, 0.0, (now.next_at as Vector2).y))


## The nearest place for loot. On a big level that will do to find out whether a spot is shut in: everybody can get to those.
func _near_loot(at: Vector3) -> Vector3:
	var best := at
	var bd := INF
	for s: Dictionary in game.scene.level.spawn_points(RoyaleGame.SPOT):
		var d := (s.pos as Vector3).distance_squared_to(at)
		if d < bd and absf((s.pos as Vector3).y - at.y) < 1.0:
			bd = d
			best = s.pos
	return best


## Where there's loot there may be somebody, or something they've left.
func _somewhere(from: Vector3) -> Vector3:
	var now := game.ring.now
	var spots := game.scene.level.spawn_points(RoyaleGame.SPOT).filter(func(s: Dictionary) -> bool:
		return ClosingRing.beyond(s.pos, now.next_at, now.next_r) < 0.0 and (s.pos as Vector3).distance_to(from) > 12.0)
	return (spots[randi() % spots.size()] as Dictionary).pos if not spots.is_empty() else _inside(from)


## The nearest thing it has a use for, and that nobody else is about to take.
func _loot_for(p: ForgePlayer, m: Dictionary, gun: bool) -> Pickup:
	var secs := game.t
	var had: Pickup = m.loot if is_instance_valid(m.loot) else null
	if had and secs > float(m.loot_t):
		m.skip[had.get_instance_id()] = true          # it can't get there
		had = null
	var now := game.ring.now
	var count: int = p.weapons.owned.keys().filter(func(k: String) -> bool: return not p.weapons.is_melee_key(k)).size()
	var best: Pickup = null
	var bd := INF
	var there := game.scene.level.pickups.near(p.global_position, 45.0, INF)
	if not gun and not there.any(func(k: Pickup) -> bool: return k.kind == "weapon" and not m.skip.has(k.get_instance_id())):
		there = game.scene.level.pickups.near(p.global_position, 160.0, INF)
	for k in there:
		if m.skip.has(k.get_instance_id()):
			continue
		var want := _use(p, k, gun, count)
		if want <= 0.0:
			continue
		var d := k.global_position.distance_to(p.global_position)
		if d > (160.0 if not gun and k.kind == "weapon" else 45.0) or ClosingRing.beyond(k.global_position, now.at, now.r) > -3.0:
			continue
		if ClosingRing.beyond(k.global_position, now.next_at, now.next_r) > 0.0:
			d += 25.0
		d = (d + absf(k.global_position.y - p.global_position.y) * 4.0) / want * (0.7 if k == had else 1.0)
		if d < bd and not _claimed(k, PlayScene.id_of(p), k.global_position.distance_to(p.global_position)):
			bd = d
			best = k
	if best != had:
		m.loot = best
		m.loot_t = secs + PATIENCE + (best.global_position.distance_to(p.global_position) / PACE if best else 0.0)
	return best


## 0: none at all.
func _use(p: ForgePlayer, k: Pickup, gun: bool, count: int) -> float:
	match k.kind:
		"weapon":
			if p.weapons.owned.has(k.id):
				return 0.0
			return 3.0 if not gun else 1.4 if count < 2 else 0.6 if count < 4 else 0.0
		"health":
			return 0.0 if p.hp > p.max_hp - 20.0 else 1.0 + 2.0 * (1.0 - p.hp / p.max_hp)
		"armor":
			return 1.2 if p.armor < 60.0 else 0.0
		"ammo":
			if not p.weapons.owned.keys().any(func(w: String) -> bool: return str(p.weapons.def_of(w).get("ammo", "")) == k.id):
				return 0.0
			var full := float(Registry.max_reserve.get(k.id, 100))
			var has := float(p.weapons.reserve.get(k.id, 0)) / maxf(full, 1.0)
			return 2.0 if has < 0.08 else 0.9 if has < 0.4 else 0.0
	return 0.0


func _claimed(k: Pickup, by: int, d: float) -> bool:
	for id: int in minds:
		if id == by or not is_instance_valid(minds[id].loot) or minds[id].loot != k:
			continue
		var n := game.scene.body_of(id)
		if n and n.is_alive() and n.global_position.distance_to(k.global_position) < d:
			return true
	return false
