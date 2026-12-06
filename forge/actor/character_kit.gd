class_name CharacterKit
extends RefCounted
## A character's five ability slots and the hook fan-out the player asks about (BERT-FORGE §8).

var player: Node3D
var slots: Array = [null, null, null, null, null]     # AbilityBase or null


func setup(p: Node3D, ability_ids: Array) -> void:
	player = p
	for i in 5:
		slots[i] = null
		if i >= ability_ids.size() or str(ability_ids[i]) == "":
			continue
		var row: Dictionary = Registry.ability(str(ability_ids[i]))
		if row.is_empty():
			push_warning("CharacterKit: unknown ability %s" % ability_ids[i])
			continue
		var script_path: String = row.get("script", "")
		var a: AbilityBase
		if script_path != "" and ResourceLoader.exists(script_path):
			a = (load(script_path) as GDScript).new()
		else:
			a = AbilityBase.new()
		a.setup(p, row, i)
		slots[i] = a


func each() -> Array:
	return slots.filter(func(a: Variant) -> bool: return a != null)


func use(i: int) -> void:
	var a: AbilityBase = slots[i] if i >= 0 and i < 5 else null
	if a == null or a.is_passive():
		return
	a.held = true
	a.use()


func release(i: int) -> void:
	var a: AbilityBase = slots[i] if i >= 0 and i < 5 else null
	if a == null:
		return
	a.held = false
	a.release()


func tick(real: float) -> void:
	for a: AbilityBase in each():
		a._tick_timers(real)
		a.tick(real)


func info(i: int) -> Dictionary:
	var a: AbilityBase = slots[i]
	return a.base_info() if a else {}


func move_mult() -> float:
	var m := 1.0
	for a: AbilityBase in each():
		m *= a.move_mult()
	return m


func damage_mult_vs(t: Node) -> float:
	var m := 1.0
	for a: AbilityBase in each():
		m *= a.damage_mult_vs(t)
	return m


func damage_taken_mult() -> float:
	var m := 1.0
	for a: AbilityBase in each():
		m *= a.damage_taken_mult()
	return m


func on_kill(e: Node) -> void:
	for a: AbilityBase in each():
		a.on_kill(e)


func on_hit(e: Node, r: Dictionary) -> void:
	for a: AbilityBase in each():
		a.on_hit(e, r)


func on_damaged(amount: float, from_pos: Vector3) -> float:
	var amt := amount
	for a: AbilityBase in each():
		amt = a.on_damaged(amt, from_pos)
	return amt


func on_lethal(amount: float, from_pos: Vector3) -> bool:
	for a: AbilityBase in each():
		if a.on_lethal(amount, from_pos):
			return true
	return false


func on_enemy_kick(e: Node) -> bool:
	for a: AbilityBase in each():
		if a.on_enemy_kick(e):
			return true
	return false


func on_jump_pressed() -> bool:
	for a: AbilityBase in each():
		if a.on_jump_pressed():
			return true
	return false


func gauge_drain() -> float:
	var d := 0.0
	for a: AbilityBase in each():
		d += a.gauge_drain()
	return d


func wants_reflex() -> bool:
	for a: AbilityBase in each():
		if a.wants_reflex():
			return true
	return false


func hides_player() -> bool:
	for a: AbilityBase in each():
		if a.hides_player():
			return true
	return false
