class_name Falls
extends Node
## What becomes of whoever falls out of the level (BERT-FORGE §10.12): into a pit, or off its edge. A player is put back
## where they last stood on firm ground, a little the worse for it; the people with them come back unhurt; an enemy is
## gone, and whoever pushed it gets the credit. In an arena a fall is deadly for everybody.
## Sidecar "falls": what it costs a player: a number of health points (20), "free" or "deadly".

const DEPTH := 9.0              # of a pit, to look at
const LOST := -5.0              # this far down there's no way back
const COST := 20.0
const LEAST := 10.0             # a fall takes the last bit of health from nobody
const EVERY := 0.1
const FIRM := 0.45              # firm ground has floor this far round your feet

var level: GridLevel
var _safe := {}                 # who -> [where they last stood well, which way they looked]
var _t := 0.0
var _dark: ColorRect
var _back := {}                 # who -> true while the screen is dark


func setup(lv: GridLevel) -> void:
	level = lv
	name = "Falls"


## What a fall costs a player here: INF is their life.
func cost() -> float:
	var said: Variant = level.data.meta.get("falls", "deadly" if ArenaMatch.current or level.data.mode() == "arena" else "")
	if said is float or said is int:
		return float(said)
	return {"free": 0.0, "deadly": INF}.get(str(said), COST)


func _physics_process(delta: float) -> void:
	_t -= delta
	var look := _t <= 0.0
	if look:
		_t = EVERY
	for g: String in ["player", "companion", "npc", "enemy"]:
		for n: Node3D in get_tree().get_nodes_in_group(g):
			if n.global_position.y < LOST and not Space.adrift(n.global_position):
				_fell(n, g)
			elif look and g != "enemy" and n is CharacterBody3D and (n as CharacterBody3D).is_on_floor() and firm(n):
				_safe[n.get_instance_id()] = [n.global_position, n.rotation.y]


## Is this ground to come back to? Not a platform, an elevator or the very edge.
static func firm(n: Node3D) -> bool:
	var space := n.get_world_3d().direct_space_state
	for s: Vector3 in [Vector3(FIRM, 0, 0), Vector3(-FIRM, 0, 0), Vector3(0, 0, FIRM), Vector3(0, 0, -FIRM)]:
		var hit := Combat.ray(space, n.global_position + s + Vector3.UP * 0.5, n.global_position + s + Vector3.DOWN * 0.6, [n], Layers.WORLD)
		if hit.is_empty() or hit.collider is AnimatableBody3D:
			return false
	return true


func spot(n: Node3D) -> Array:
	return _safe.get(n.get_instance_id(), [level.nearest_floor(n.global_position), n.rotation.y])


func _fell(n: Node3D, group: String) -> void:
	if n is ForgePlayer:
		var p := n as ForgePlayer
		if p.puppet or _back.has(p):
			return
		if p.dead:
			p.global_position.y = LOST
			p.velocity = Vector3.ZERO
			return
		if group == "companion":
			_put_back(p)
			return
		var price := cost()
		if price == INF:
			if p.downs:                       # where their friends can get to them
				_put_back(p)
			p.die(p.last_foe())
			return
		_come_back(p, price)
	elif n.get("puppet") == true:
		return                                # the host sees to them (§16.2)
	elif n is Enemy:
		(n as Enemy).fall_out(level.nearest_floor(n.global_position))
	else:
		_put_back(n)


## The screen goes dark, and when it's light again they stand where they jumped from.
func _come_back(p: ForgePlayer, price: float) -> void:
	_back[p] = true
	Sfx.by(p, "dash", -6.0)
	if p.is_local:
		_curtain(1.0, 0.12)
		await get_tree().create_timer(0.22, false).timeout
	if not is_instance_valid(p):
		return
	_back.erase(p)
	if p.dead:
		return
	_put_back(p)
	Story.emit_event("fell", {"who": p.char_id})
	if price > 0.0 and p.hp > LEAST:
		p.fall_hurt(minf(price, p.hp - LEAST))
	if p.is_local:
		_curtain(0.0, 0.35)


func _put_back(n: Node3D) -> void:
	var s := spot(n)
	n.global_position = (s[0] as Vector3) + Vector3.UP * 0.05
	if n is ForgePlayer:
		(n as ForgePlayer).stand_still()
		(n as ForgePlayer).set_facing(float(s[1]))
	elif n is CharacterBody3D:
		(n as CharacterBody3D).velocity = Vector3.ZERO


func _curtain(to: float, secs: float) -> void:
	if _dark == null:
		var on := CanvasLayer.new()
		on.layer = 40
		add_child(on)
		_dark = ColorRect.new()
		_dark.color = Color(0, 0, 0, 0)
		_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
		_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		on.add_child(_dark)
	create_tween().tween_property(_dark, "color:a", to, secs)


## Is there nothing to stand on a step ahead, all the way down? For those who go by themselves and mustn't walk off.
static func edge_ahead(n: Node3D, way: Vector3, step := 0.75) -> bool:
	var to := n.global_position + Vector3(way.x, 0, way.z).normalized() * step
	return Combat.ray(n.get_world_3d().direct_space_state, to + Vector3.UP * 0.6, Vector3(to.x, minf(to.y - 3.0, LOST), to.z), [n], Layers.WORLD).is_empty()
