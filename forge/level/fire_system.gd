class_name FireSystem
extends RefCounted
## Fire and liquid rules (BERT-FORGE §6.11). Non-metal props ignite: they burn for 14 s losing
## 4 hp/s and spread to flammable things within 1.8 m after 1.6 s alight, never more than 6 m from
## where the fire started (metal props are firebreaks). Liquid soaks targets for 15 s and leaves
## puddles; gunfire, blasts or fire into a soaked target or a puddle ignites it, and fire spreads
## puddle to puddle and person to person. Burning people panic for 6 s at 10 dps; bosses and
## machines don't panic but burn for 2 % of max hp per second.

const SOAK_TIME := 15.0
const PROP_BURN := 14.0
const PROP_DPS := 4.0
const ACTOR_BURN := 6.0
const ACTOR_DPS := 10.0
const SPREAD_DELAY := 1.6
const SPREAD_RANGE := 1.8
const MAX_SPREAD := 6.0
const IGNITERS := ["bullet", "pellet", "energy", "blast", "fire", "heavy"]


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Sets a target alight (or refreshes its fire). `origin` limits how far a spreading fire travels.
static func ignite(target: Node, source: Node = null, origin := Vector3.INF) -> void:
	if target == null or not is_instance_valid(target) or not (target is Node3D):
		return
	if not can_burn(target):
		return
	if not PlayScene.mine(target):
		if PlayScene.counts(source):
			PlayScene.here.send_fire("burn", target, source)
		return
	var b := burning_of(target)
	var o: Vector3 = (target as Node3D).global_position if origin == Vector3.INF else origin
	if b:
		b.refresh()
		return
	b = Burning.new()
	b.source = source if source != target else null
	b.origin = o
	target.add_child(b)
	clear_soak(target)


## The flames on a copy of something that burns on another machine (§16.2): they do nothing.
static func light_copy(target: Node) -> void:
	if is_burning(target) or not target is Node3D:
		return
	var b := Burning.new()
	b.copy = true
	target.add_child(b)


static func burning_of(n: Node) -> Burning:
	if n == null or not is_instance_valid(n):
		return null
	for c in n.get_children():
		if c is Burning and not c.is_queued_for_deletion():
			return c
	return null


static func is_burning(n: Node) -> bool:
	return burning_of(n) != null


static func can_burn(n: Node) -> bool:
	if n.has_method("flammable"):
		return n.flammable()
	if n is ForgePlayer or n is Enemy or n is ForgeNPC:
		return n.has_method("is_alive") and n.is_alive()
	if n is LiquidPuddle:
		return true
	return false


static func extinguish(n: Node) -> void:
	var b := burning_of(n)
	if b:
		b.queue_free()


# ------------------------------------------------------------------ liquid

static func soak(target: Node, sec := SOAK_TIME) -> void:
	if target == null or not is_instance_valid(target):
		return
	if not PlayScene.mine(target):
		PlayScene.here.send_fire("soak", target, null)
		return
	target.set_meta("soaked_until", _now() + sec)
	var bm: Variant = target.get("body_model")
	if bm is VoxelCharacter:
		(bm as VoxelCharacter).set_tint(Color(0.55, 0.5, 0.42))
	if target.is_in_group("player") and target.get("is_local"):
		HUD.toast("Soaked: keep away from fire", UiKit.WARN, 2.0)


static func is_soaked(n: Node) -> bool:
	return n != null and is_instance_valid(n) and n.has_meta("soaked_until") and float(n.get_meta("soaked_until")) > _now()


static func clear_soak(n: Node) -> void:
	if n.has_meta("soaked_until"):
		n.remove_meta("soaked_until")
		var bm: Variant = n.get("body_model")
		if bm is VoxelCharacter:
			(bm as VoxelCharacter).set_tint(Color.WHITE)


static func spawn_puddle(world: Node, pos: Vector3, life := 45.0, radius := 1.7) -> LiquidPuddle:
	var key := ""
	if PlayScene.here and PlayScene.here.online:
		key = PlayScene.here.new_key()
		PlayScene.here.send_built("puddle", [key, pos, life, radius])
	return make_puddle(world, key, pos, life, radius)


## `key`: what it's called on every machine, "" if there's only this one.
static func make_puddle(world: Node, key: String, pos: Vector3, life: float, radius: float) -> LiquidPuddle:
	var root := world.get_tree().current_scene if world.is_inside_tree() else world
	var p := LiquidPuddle.new()
	p.life = life
	p.radius = radius
	root.add_child(p)
	p.global_position = pos
	if key != "":
		p.set_meta("key", key)
		PlayScene.here.level.placed[key] = p
	return p


# ------------------------------------------------------------------ hooks from combat

## A hit landed: soaked targets go up when shot, burned or blasted.
static func on_hit(target: Node, info: Dictionary) -> void:
	var kind: String = info.get("kind", "")
	if not IGNITERS.has(kind):
		return
	if is_soaked(target):
		ignite(target, info.get("source", null))
	elif kind == "fire" and target is Prop and target.flammable():
		ignite(target, info.get("source", null))


## A shot or projectile struck the world here: puddles under it ignite.
static func on_impact(world: Node, pos: Vector3, kind := "bullet", source: Node = null) -> void:
	if not IGNITERS.has(kind) or world == null or not world.is_inside_tree() or not PlayScene.counts(source):
		return
	for p in world.get_tree().get_nodes_in_group("puddle"):
		var pu := p as LiquidPuddle
		if not pu.lit and Vector2(pu.global_position.x - pos.x, pu.global_position.z - pos.z).length() < pu.radius + 0.3 and absf(pu.global_position.y - pos.y) < 1.0:
			if PlayScene.guest():
				PlayScene.here.send_spark(pos, 0.0)
				return
			pu.light(source)


## Explosions light puddles and soaked people, and often set flammable props going.
static func on_blast(world: Node, pos: Vector3, radius: float, source: Node = null) -> void:
	if world == null or not world.is_inside_tree() or not PlayScene.counts(source):
		return
	if PlayScene.guest():
		PlayScene.here.send_spark(pos, radius)
		return
	var tree := world.get_tree()
	for p in tree.get_nodes_in_group("puddle"):
		if (p as Node3D).global_position.distance_to(pos) < radius + 1.0:
			(p as LiquidPuddle).light(source)
	for n in tree.get_nodes_in_group("prop"):
		var pr := n as Prop
		if pr.flammable() and pr.global_position.distance_to(pos) < radius * 0.7 and randf() < 0.6:
			ignite(pr, source)
	for c in tree.get_nodes_in_group("combatant"):
		if is_soaked(c) and (c as Node3D).global_position.distance_to(pos) < radius:
			ignite(c, source)
