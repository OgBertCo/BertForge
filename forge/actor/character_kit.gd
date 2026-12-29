class_name CharacterKit
extends RefCounted
## A character's five ability slots and the hook fan-out the player asks about (BERT-FORGE §8).

var player: Node3D
var slots: Array = [null, null, null, null, null]     # AbilityBase or null
var perks: Array = []                                 # abilities without a slot, from upgrades (Progress)
var _slots := []                                      # as they were when _all was made
var _perks := []
var _all := []


func setup(p: Node3D, ability_ids: Array) -> void:
	player = p
	for i in 5:
		slots[i] = _make(str(ability_ids[i]), i) if i < ability_ids.size() and str(ability_ids[i]) != "" else null
	perks = []
	for k: Array in _profile().get("perks", []):
		var a := _make(str(k[0]), -1)
		if a:
			a.row["rank"] = k[1]
			perks.append(a)


## One more ability that runs by itself.
func add_perk(id: String) -> void:
	if perks.any(func(perk: AbilityBase) -> bool: return perk.row.get("key", "") == id):
		return
	var a := _make(id, -1)
	if a:
		perks.append(a)


## The player's row has changed: the abilities' numbers with it.
func retune() -> void:
	for a: AbilityBase in slots.filter(func(s: Variant) -> bool: return s != null):
		a.row.merge(Progress.tuned_ability(Registry.ability(str(a.row.get("key", ""))), _profile()), true)


func _profile() -> Dictionary:
	var d: Variant = player.get("profile")
	return d if d is Dictionary else {}


func _make(id: String, slot: int) -> AbilityBase:
	var row := Progress.tuned_ability(Registry.ability(id), _profile())
	if row.is_empty():
		push_warning("CharacterKit: unknown ability %s" % id)
		return null
	var script_path: String = row.get("script", "")
	var a: AbilityBase = (load(script_path) as GDScript).new() if script_path != "" and ResourceLoader.exists(script_path) else AbilityBase.new()
	a.setup(player, row, slot)
	return a


## All of them that are there. Asked many times in every step, so the list is only made anew when one comes or goes.
func each() -> Array:
	if slots != _slots or perks != _perks:
		_slots = slots.duplicate()
		_perks = perks.duplicate()
		_all = slots.filter(func(a: Variant) -> bool: return a != null) + perks
	return _all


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
