class_name Combat
extends RefCounted
## Shared combat helpers: the damage pipeline entry point, hitscan rays, blasts, melee sweeps and
## team rules. Every damageable node implements:
##     func take_damage(info: Dictionary) -> Dictionary   # returns {"headshot": bool, "killed": bool, "dealt": float}
## info keys: amount, point, dir, source (Node), kind ("bullet" | "pellet" | "melee" | "blast" |
## "kick" | "fire" | "energy" | "fall"), launch (Vector3), weapon (key), stun (s), crit (mult),
## status (Dictionary), headshot_ok (bool).

const TEAM_NEUTRAL := -1
const TEAM_PLAYER := 0
const TEAM_ENEMY := 1


## The node that takes damage for a collider (the collider itself or an ancestor).
static func damageable_of(n: Node) -> Node:
	var cur := n
	for i in 4:
		if cur == null:
			return null
		if cur.has_method("take_damage"):
			return cur
		cur = cur.get_parent()
	return null


static func team_of(n: Node) -> int:
	if n == null:
		return TEAM_NEUTRAL
	var t: Variant = n.get("team")
	return int(t) if t != null else TEAM_NEUTRAL


## Can `a` hurt `b`? Same team never (unless friendly fire), neutral things always.
static func hostile(a: Node, b: Node) -> bool:
	if a == null or b == null or a == b:
		return a != b
	var ta := team_of(a)
	var tb := team_of(b)
	if ta == TEAM_NEUTRAL or tb == TEAM_NEUTRAL:
		return true
	if ta >= 100 and tb >= 100:       # free-for-all: everyone on their own team id >= 100
		return ta != tb
	return ta != tb


## The player, their companions and what only looks like them (Decoy) don't get in each other's line of fire: what a shot of `a`'s
## should pass.
static func friends(a: Node) -> Array:
	if a == null or not is_instance_valid(a) or not a.is_inside_tree() or not (a.is_in_group("companion") or a.is_in_group("player")):
		return []
	var list := a.get_tree().get_nodes_in_group("companion") + a.get_tree().get_nodes_in_group("decoy")
	if list.is_empty() and not (PlayScene.here is MissionScene and PlayScene.here.online):
		return []
	return (list + a.get_tree().get_nodes_in_group("player")).filter(func(n: Node) -> bool: return n != a and not hostile(a, n))


static func apply(target: Node, info: Dictionary) -> Dictionary:
	if target == null or not is_instance_valid(target) or not target.has_method("take_damage"):
		return {}
	var src_v: Variant = info.get("source", null)
	if info.has("source") and not is_instance_valid(src_v):   # freed == null in Godot 4: test validity
		info = info.duplicate()                 # the attacker was freed (died, left): sourceless hit
		info.erase("source")
		src_v = null
	var src: Node = src_v
	if src != null and target != src and not hostile(src, target) and target.has_method("is_combatant"):
		return {}
	# an attacker's damage_scale (bot difficulty, handicaps) scales everything it deals to others
	var ds: Variant = src.get("damage_scale") if src != null and is_instance_valid(src) and target != src else null
	if ds != null and src is ForgePlayer and target is ForgePlayer and (target as ForgePlayer).brain is BotBrain:
		ds = float(ds) * (src as ForgePlayer).bot_scale
	if ds != null and float(ds) != 1.0 and info.has("amount"):
		info = info.duplicate()
		info["amount"] = float(info["amount"]) * float(ds)
	if src is ForgePlayer and (src as ForgePlayer).fury != 1.0 and target is Enemy and info.has("amount"):        # a power-up (WaveBoons)
		var foe := target as Enemy
		info = info.duplicate()
		info["amount"] = float(info["amount"]) * (minf((src as ForgePlayer).fury, 2.0) if foe.boss or foe.elite else (src as ForgePlayer).fury)
	if not PlayScene.mine(target):               # another machine decides about them (§16.2)
		return PlayScene.here.pass_on(target, info)
	var r: Variant = target.take_damage(info)
	if is_instance_valid(target):
		FireSystem.on_hit(target, info)
	return r if r is Dictionary else {}


## A ray from `from` along `dir`. Returns the hit dictionary (or empty).
static func ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array = [], mask := Layers.SHOT_MASK) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	var rids: Array[RID] = []
	for e in exclude:
		if e is CollisionObject3D:
			rids.append((e as CollisionObject3D).get_rid())
		elif e is RID:
			rids.append(e)
	q.exclude = rids
	q.collide_with_areas = false
	return space.intersect_ray(q)


static func line_clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array = []) -> bool:
	return ray(space, from, to, exclude, Layers.WORLD).is_empty()


## Radial damage with falloff, a line-of-sight check from the centre and a launch impulse.
static func blast(world: Node3D, pos: Vector3, radius: float, damage: float, source: Node = null, kind := "blast", self_mult := 0.35, spare: Array = []) -> void:
	if world == null or not world.is_inside_tree():
		return
	var space := world.get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), pos)
	q.collision_mask = Layers.PLAYER | Layers.ACTOR | Layers.WORLD | Layers.CORPSE | Layers.BARRIER | Layers.VEHICLE
	q.collide_with_areas = false
	var seen := {}
	for n: Node in spare:
		seen[n] = true
	var counts := PlayScene.counts(source)       # a guest sees many blasts, but only its own player's do anything
	for r in space.intersect_shape(q, 64):
		if is_instance_valid(r.collider) and r.collider.has_meta("corpse"):
			var bits: Vector3 = (r.collider as Node3D).global_position
			Blood.corpse_hit(r.collider, bits, bits - pos + Vector3.UP * 0.4, "blast", 9.0 * clampf(1.0 - pos.distance_to(bits) / radius, 0.1, 1.0))
			continue
		var t := damageable_of(r.collider)
		if t == null or seen.has(t) or not counts:
			continue
		seen[t] = true
		var tp: Vector3 = (t as Node3D).global_position + Vector3.UP * 0.9 if t is Node3D else pos
		if t is StaticBody3D or not (t is CharacterBody3D):
			tp = (t as Node3D).global_position if t is Node3D else pos
		var d := pos.distance_to(tp)
		var k := clampf(1.0 - d / radius, 0.15, 1.0)
		if t is CharacterBody3D and not line_clear(space, pos + Vector3.UP * 0.2, tp, [t]):
			k *= 0.25
		var amt := damage * k
		if t == source:
			amt *= self_mult
		var dir := (tp - pos).normalized() if d > 0.01 else Vector3.UP
		var info := {"amount": amt, "point": tp, "dir": dir, "source": source, "kind": kind,
			"launch": (dir + Vector3.UP * 0.6).normalized() * 14.0 * k, "headshot_ok": false}
		if t == source:
			t.take_damage(info)
		else:
			apply(t, info)
	if world.get_tree():
		for lv in world.get_tree().get_nodes_in_group("level"):
			(lv as GridLevel).alert_near(pos, radius * 6.0, source)
			break
	FireSystem.on_blast(world, pos, radius, source)
	Game.shake(clampf(radius * 0.12, 0.1, 0.9), pos, 10.0 + radius * 4.0)


## Melee sweep: a short sphere cast in front of `from`, returning damageable targets nearest first.
static func sweep(world: Node3D, from: Vector3, dir: Vector3, reach: float, radius := 0.55, exclude: Array = []) -> Array:
	var space := world.get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = Layers.PLAYER | Layers.ACTOR | Layers.CORPSE | Layers.WORLD | Layers.BARRIER | Layers.VEHICLE
	var rids: Array[RID] = []
	for e in exclude:
		if e is CollisionObject3D:
			rids.append((e as CollisionObject3D).get_rid())
	q.exclude = rids
	var found := {}
	var steps := 4
	for i in steps:
		var p := from + dir * (reach * float(i + 1) / steps)
		q.transform = Transform3D(Basis(), p)
		for r in space.intersect_shape(q, 16):
			var t := damageable_of(r.collider)
			if t != null and not found.has(t) and not exclude.has(t):
				found[t] = from.distance_to((t as Node3D).global_position if t is Node3D else p)
	var arr := found.keys()
	arr.sort_custom(func(a: Node, b: Node) -> bool: return found[a] < found[b])
	return arr


## Spread inside a cone, evenly filled (sqrt), around `forward` (§6.3).
static func spread_dir(basis: Basis, deg: float, rng: RandomNumberGenerator) -> Vector3:
	var ang := deg_to_rad(deg) * sqrt(rng.randf())
	var theta := rng.randf() * TAU
	var off := (basis.x * cos(theta) + basis.y * sin(theta)) * tan(ang)
	return (-basis.z + off).normalized()
