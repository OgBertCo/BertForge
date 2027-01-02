class_name Checkpoint
extends RefCounted
## A snapshot of a mission in progress (BERT-FORGE §7.8): who's dead, what's been taken, opened, broken
## and done, and what the player carries. Going back to one builds the level afresh and then puts all
## that back, so nothing has to know how to rewind itself.
##
## Anything a level cell or a sidecar prop makes is covered: if it's gone when the snapshot is taken it's
## gone again afterwards. A node with more to remember than that has save_state() -> Dictionary (empty:
## nothing to say) and load_state(d). Objectives have the same two.

const MIN_HP := 0.5             # of max: nobody is sent back to a checkpoint to die on the doorstep


## `area`: the area whose entrance this is. It's left out of the visited ones, so going back plays its
## arrival again: its wave, its doors, its radio lines.
static func take(m: MissionScene, label := "", area := "") -> Dictionary:
	var lv := m.level
	var gone := []
	var states := {}
	for k: String in lv.placed:
		var n: Variant = lv.placed[k]
		if not is_instance_valid(n) or (n as Node).is_queued_for_deletion():
			gone.append(k)
		elif n.has_method("save_state"):
			var s: Dictionary = n.save_state()
			if not s.is_empty():
				states[k] = s
	var alive := []
	var others := []
	for e: Enemy in m.get_tree().get_nodes_in_group("enemy"):
		if not e.is_alive():
			continue
		if e.opts.has("guard"):
			alive.append("space:%d" % int(e.opts.guard))
		elif e.placed.x >= 0:
			alive.append(LevelData.key(e.placed.z, e.placed.x, e.placed.y))
		else:
			others.append({"kind": e.kind, "opts": e.opts, "pos": e.global_position, "area": e.area})
	return {"level": stamp(m.data), "label": label, "gone": gone, "states": states, "broken": lv._broken.keys(), "alive": alive,
		"others": others, "areas": lv.areas.save_state(area) if lv.areas else {}, "player": player_state(m.player),
		"mission": m.director.save_state(), "earned": m.earned, "party": m.party.save_state(), "hints": m.hints.save_state(), "way": m.way.save_state(),
		"wires": lv.wires.save_state(), "stealth": lv.stealth.save_state(), "weather": lv.weather.save_state()}


## Tells one version of a level from another: a snapshot of a level that has been edited since is no use.
static func stamp(d: LevelData) -> int:
	return d.to_text().hash()


static func fits(snap: Dictionary, d: LevelData) -> bool:
	return not snap.is_empty() and int(snap.get("level", 0)) == stamp(d)


static func player_state(p: ForgePlayer) -> Dictionary:
	var at := p.global_position
	if not p.is_on_floor() and p.level and not Space.adrift(at):            # mid-jump: the nearest ground
		at = p.level.nearest_floor(at)
	return {"who": p.char_id, "pos": at, "yaw": p.facing(), "hp": p.hp, "armor": p.armor, "keys": p.keys.duplicate(),
		"gauge": p.gauge, "meter": p.meter, "kills": p.kills, "weapons": p.weapons.save_state(), "needs": p.survival.save_state()}


## Hands back what they were carrying. `kit_only`: just the weapons, ammo and armour, for the next mission
## of a campaign.
static func restore_player(p: ForgePlayer, s: Dictionary, kit_only := false) -> void:
	if s.is_empty() or s.get("who", "") != p.char_id:
		return
	p.weapons.load_state(s.get("weapons", {}))
	p.armor = float(s.get("armor", 0.0))
	if kit_only:
		return
	p.hp = clampf(float(s.hp), p.max_hp * MIN_HP, maxf(p.max_hp, float(s.hp)))
	p.keys = (s.keys as Dictionary).duplicate()
	p.gauge = minf(float(s.gauge), p.gauge_max)
	p.meter = float(s.meter)
	p.kills = int(s.kills)
	p.survival.load_state(s.get("needs", {}))


## Takes away what was gone and puts the rest in the state it was in. Call once the level is built.
static func restore_level(lv: GridLevel, snap: Dictionary) -> void:
	lv.wires.load_state(snap.get("wires", {}))
	lv.stealth.load_state(snap.get("stealth", {}))
	lv.weather.load_state(snap.get("weather", {}))
	for k: String in snap.broken:
		lv._broken[k] = true
	for k: String in snap.gone:
		var n: Variant = lv.placed.get(k)
		if is_instance_valid(n):
			(n as Node).get_parent().remove_child(n)
			(n as Node).queue_free()
	for k: String in snap.states:
		var n: Variant = lv.placed.get(k)
		if is_instance_valid(n) and n.has_method("load_state"):
			n.load_state(snap.states[k])
	if not (snap.broken as Array).is_empty():
		lv.build_graph()
	if lv.areas:
		lv.areas.load_state(snap.areas)
