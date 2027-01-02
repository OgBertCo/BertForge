class_name Objectives
extends RefCounted
## The built-in objective types (BERT-FORGE §7.4): extermination, bosses, escort, hack-and-defend,
## hold, unlock, destroy, collect, reach, survive, talk, interact and custom events.
## Games add their own by registering a script in Objectives.TYPES or by giving an objective row a "script" path to a class extending ObjectiveBase.

const TYPES := {
	"exterminate": Exterminate, "kill": Exterminate, "boss": KillBoss, "escort": Escort,
	"defend": Defend, "hack": Defend, "hold": HoldZone, "unlock": Unlock, "destroy": Destroy,
	"collect": Collect, "reach": Reach, "survive": Survive, "talk": Talk, "interact": Interact,
	"event": EventObjective, "switch": ThrowSwitch, "unseen": Unseen, "waves": "res://forge/missions/wave_game.gd",
	"way_in": "res://forge/missions/way_in.gd",
}


static func create(type: String) -> ObjectiveBase:
	var c: Variant = TYPES.get(type, null)
	if c == null:
		return null
	if c is String:
		c = load(c)
	return (c as GDScript).new() if c is GDScript else c.new()


## A guest's copy of an objective (§16.4): the host says how it stands and where it is.
class Told:
	extends ObjectiveBase
	var now := ""
	var where: Array = []

	func progress_text() -> String:
		return now if now != "" else text

	func default_text() -> String:
		var o := Objectives.create(str(def.get("type", "")))
		if o == null:
			return super()
		o.def = def
		return o.default_text()

	func spots() -> Array:
		return where


## Kill every enemy (or those with a tag, or a count of them).
class Exterminate:
	extends ObjectiveBase
	var total := 0
	var killed := 0

	func default_text() -> String:
		return Lang.later("Eliminate all hostiles") if not def.has("tag") else Lang.later("Eliminate the %s", def.tag)

	func _start() -> void:
		total = int(def.get("count", 0))
		if total <= 0:
			total = tagged("enemy").size()
		Story.event_fired.connect(_on_event)
		if total == 0 and director.waves_pending() == 0:
			complete()

	func _on_event(name: String, data: Dictionary) -> void:
		if not active or name != "enemy_killed":
			return
		if def.has("tag") and data.get("tag", "") != def.tag:
			return
		if def.has("kind") and data.get("kind", "") != def.kind:
			return
		killed += 1

	func tick(real: float) -> void:
		var left := tagged("enemy").filter(func(e: Node) -> bool: return e.is_alive()).size()
		if def.has("count"):
			if killed >= total:
				complete()
		elif left == 0 and director.waves_pending() == 0:
			complete()

	func save_state() -> Dictionary:
		return {"killed": killed}

	func load_state(d: Dictionary) -> void:
		killed = int(d.killed)

	func spots() -> Array:
		return at_nodes(tagged("enemy").filter(func(e: Node) -> bool: return e.is_alive() and (not def.has("kind") or e.kind == def.kind)))

	func progress_text() -> String:
		var left := tagged("enemy").size()
		if def.has("count"):
			return Lang.later("%s (%d/%d)", [text, mini(killed, total), total])
		return Lang.later("%s (%d left)", [text, left])


## Kill one tagged boss; shows its bar via the enemy itself.
class KillBoss:
	extends Exterminate

	func default_text() -> String:
		return Lang.later("Defeat the boss")

	func progress_text() -> String:
		return text


## Free every escort (H) and get them to the exit alive.
class Escort:
	extends ObjectiveBase
	var npcs: Array = []

	func default_text() -> String:
		return Lang.later("Escort the survivors to the exit")

	func _start() -> void:
		npcs = tagged("escort")
		for n in npcs:
			(n as ForgeNPC).npc_died.connect(func(_x: ForgeNPC) -> void: fail("A survivor was killed"))
		if npcs.is_empty():
			complete()

	func tick(real: float) -> void:
		var all_in := true
		for n in npcs:
			if not is_instance_valid(n) or not (n as ForgeNPC).arrived_exit:
				all_in = false
		if all_in:
			complete()

	## Whoever still has to be found, and then the way out with them.
	func spots() -> Array:
		var waiting := npcs.filter(func(n: Variant) -> bool: return is_instance_valid(n) and not n.following and not n.arrived_exit)
		return at_nodes(waiting if not waiting.is_empty() else tree().get_nodes_in_group("exit"))

	func progress_text() -> String:
		var freed := npcs.filter(func(n: Variant) -> bool: return is_instance_valid(n) and (n.following or n.arrived_exit)).size()
		var safe := npcs.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.arrived_exit).size()
		return Lang.later("%s (freed %d/%d, safe %d)", [text, freed, npcs.size(), safe])


## Activate a terminal, then keep it alive while the upload runs; waves come at it.
class Defend:
	extends ObjectiveBase
	var term: Terminal
	var _wave_t := 0.0
	var _waves_sent := 0

	func default_text() -> String:
		return Lang.later("Hack the terminal and defend it") if def.get("type") == "defend" else Lang.later("Hack the terminal")

	func _start() -> void:
		var ts := tagged("terminal")
		if ts.is_empty():
			complete()
			return
		term = ts[0]
		term.duration = float(def.get("time", 45.0))
		term.require_presence = bool(def.get("presence", true))
		term.activated.connect(func(_by: Node) -> void:
			term.start(float(def.get("time", 45.0)))
			director.radio_event("hack_start")
			if def.has("wave_on_start"):
				director.spawn_wave(def.wave_on_start))
		term.finished.connect(complete)
		term.destroyed.connect(func() -> void: fail("The terminal was destroyed"))

	func tick(real: float) -> void:
		if term == null or term.state != "running":
			return
		var every := float(def.get("wave_every", 15.0))
		var waves: Array = def.get("waves", [])
		if waves.is_empty() or _waves_sent >= int(def.get("max_waves", 99)):
			return
		_wave_t -= real
		if _wave_t <= 0.0:
			_wave_t = every
			director.spawn_wave(waves[_waves_sent % waves.size()])
			_waves_sent += 1

	func spots() -> Array:
		return at_nodes([term])

	func progress_text() -> String:
		if term and (term.state == "running" or term.state == "paused"):
			return "%s (%d%%)" % [text, int(term.progress * 100.0)]
		return text


## Stand in a zone (Z) for a total time; enemies inside stop the clock.
class HoldZone:
	extends ObjectiveBase
	var held := 0.0
	var zone: TriggerZone
	var _wave_t := 0.0

	func default_text() -> String:
		return Lang.later("Hold the zone")

	func _start() -> void:
		var z := tree().get_nodes_in_group("zone").filter(func(n: Node) -> bool: return not def.has("zone") or n.trigger_id == def.zone)
		if z.is_empty():
			complete()
			return
		zone = z[0]

	func tick(real: float) -> void:
		if zone == null:
			return
		if not zone.players_inside().is_empty() and zone.enemies_inside().is_empty():
			held += real
		if def.has("waves"):
			_wave_t -= real
			if _wave_t <= 0.0:
				_wave_t = float(def.get("wave_every", 15.0))
				var w: Array = def.waves
				director.spawn_wave(w[randi() % w.size()])
		if held >= float(def.get("time", 30.0)):
			complete()

	func save_state() -> Dictionary:
		return {"held": held}

	func load_state(d: Dictionary) -> void:
		held = float(d.held)

	func spots() -> Array:
		return at_nodes([zone])

	func progress_text() -> String:
		return Lang.later("%s (%d/%ds)", [text, int(held), int(def.get("time", 30.0))])


## Open locked doors of a colour (keycard or terminal).
class Unlock:
	extends ObjectiveBase

	func default_text() -> String:
		return Lang.later("Unlock the %s door", Lang.later_c("door", def.get("color", "locked")))

	func tick(real: float) -> void:
		var col: String = def.get("color", "")
		for d in tree().get_nodes_in_group("door"):
			var door := d as Door
			if door.lock_color != "" and (col == "" or door.lock_color == col) and not door.unlocked:
				return
		for el: Elevator in tree().get_nodes_in_group("elevator"):
			if not el.locks.is_empty() and (col == "" or el.locks.values().has(col)):
				return
		complete()

	## The keycard, or the terminal that does it, until they have it; then the door.
	func spots() -> Array:
		var col: String = def.get("color", "")
		if director.player and (col == "" or director.player.keys.has(col)) and not director.player.keys.is_empty():
			return at_nodes(tree().get_nodes_in_group("door").filter(func(d: Door) -> bool: return d.lock_color != "" and not d.unlocked and (col == "" or d.lock_color == col)))
		return at_nodes(tree().get_nodes_in_group("pickup").filter(func(p: Pickup) -> bool: return p.kind == "key" and (col == "" or p.id == col))
			+ tree().get_nodes_in_group("terminal").filter(func(t: Terminal) -> bool: return t.unlocks != "" and (col == "" or t.unlocks == col) and t.state != "done"))


## Blow up every destroy target (K) with the tag.
class Destroy:
	extends ObjectiveBase
	var targets: Array = []

	func default_text() -> String:
		return Lang.later("Destroy the targets")

	func _start() -> void:
		targets = tagged("destroy_target")
		if targets.is_empty():
			complete()

	func tick(real: float) -> void:
		for t in targets:
			if is_instance_valid(t) and not t.dead:
				return
		complete()

	func spots() -> Array:
		return at_nodes(targets.filter(func(t: Variant) -> bool: return is_instance_valid(t) and not t.dead))

	func progress_text() -> String:
		var left := targets.filter(func(t: Variant) -> bool: return is_instance_valid(t) and not t.dead).size()
		return Lang.later("%s (%d/%d)", [text, targets.size() - left, targets.size()])


## Pick up collectibles (L), or a count of "collect" events.
class Collect:
	extends ObjectiveBase
	var total := 0
	var got := 0

	func default_text() -> String:
		return Lang.later("Recover the data drives")

	func _start() -> void:
		total = int(def.get("count", 0))
		if total <= 0:
			total = tree().get_nodes_in_group("pickup").filter(func(p: Pickup) -> bool: return p.kind == "collectible" and (not def.has("item") or p.id == def.item)).size()
		Story.event_fired.connect(_on_event)
		if total == 0:
			complete()

	func _on_event(n: String, d: Dictionary) -> void:
		if active and n == "collect" and (not def.has("item") or d.get("id", "") == def.item):
			got += 1

	func tick(real: float) -> void:
		if got >= total:
			complete()

	func save_state() -> Dictionary:
		return {"got": got, "total": total}

	func load_state(d: Dictionary) -> void:
		got = int(d.got)
		total = int(d.total)

	func spots() -> Array:
		return at_nodes(tree().get_nodes_in_group("pickup").filter(func(p: Pickup) -> bool: return p.kind == "collectible" and (not def.has("item") or p.id == def.item)))

	func progress_text() -> String:
		return Lang.later("%s (%d/%d)", [text, got, total])


## Nobody finds you out, from the beginning to the end of the mission, or, with "what": "alarm", the alarm never rings; "most"
## is how often they may (0). It counts when the mission is over, whatever its stage. Usually "optional" (§7.13).
class Unseen:
	extends ObjectiveBase

	func _init() -> void:
		at_end = true

	func default_text() -> String:
		return Lang.later("Don't set off the alarm") if def.get("what", "seen") == "alarm" else Lang.later("Don't be seen")

	func _count() -> int:
		return level().stealth.alarms if def.get("what", "seen") == "alarm" else level().stealth.seen

	func tick(_real: float) -> void:
		if _count() > int(def.get("most", 0)):
			fail(Lang.later("The alarm was raised") if def.get("what", "seen") == "alarm" else Lang.later("You were seen"))

	func progress_text() -> String:
		var most := int(def.get("most", 0))
		return text if most == 0 else Lang.later("%s (%d of %d)", [text, _count(), most])


## Turn on a wire ("wire") or several ("wires", all on at once), however that is done (§10.11).
class ThrowSwitch:
	extends ObjectiveBase
	var wires: Array = []

	func default_text() -> String:
		return Lang.later("Throw the switches") if def.get("wires") is Array else Lang.later("Throw the switch")

	func _start() -> void:
		wires = def.get("wires") if def.get("wires") is Array else [str(def.get("wire", ""))]

	func _on() -> int:
		return wires.filter(func(w: Variant) -> bool: return level().wires.is_on(str(w))).size()

	func tick(_real: float) -> void:
		if _on() == wires.size():
			complete()

	func progress_text() -> String:
		return Lang.later("%s (%d/%d)", [text, _on(), wires.size()]) if wires.size() > 1 else text

	## Whatever turns the ones that are still off.
	func spots() -> Array:
		var out := []
		var all := Wires.of(level().data)
		for w: Variant in wires:
			if not level().wires.is_on(str(w)):
				for c: Vector3i in all.get(str(w), {}).get("from", []):
					out.append({"pos": LevelData.cell_center(c.x, c.y, c.z), "node": level().placed.get(LevelData.key(c.z, c.x, c.y))})
				for n: Variant in level().placed.values():
					if is_instance_valid(n) and (n is CellSocket or n is HackPanel or n is TearOff or n is DockRing) and n.wire == str(w):
						for s: Dictionary in _out_there(n):
							if not out.any(func(o: Dictionary) -> bool: return o.get("node") == s.node):
								out.append(s)
		return out

	## Out in space it's a thing of the sidecar. One that wants a cell: where there are some, too, as long as nobody has one.
	func _out_there(n: Node3D) -> Array:
		if not n is CellSocket:
			return at_nodes([n])
		var loose := n.get_tree().get_nodes_in_group("drifter").filter(func(d: Drifter) -> bool: return str(d.drift.get("plug", "")) == (n as CellSocket).plug and not d.used)
		if loose.any(func(d: Drifter) -> bool: return d.held != null):
			return at_nodes([n])
		if Space.here and Space.here.halls and Space.here.halls.has(n.global_position):
			loose = loose.filter(func(d: Drifter) -> bool: return Space.here.halls.has(d.global_position))
		loose.sort_custom(func(a: Drifter, b: Drifter) -> bool: return a.global_position.distance_to(n.global_position) < b.global_position.distance_to(n.global_position))
		var out := at_nodes(loose.slice(0, 2))
		for s: Dictionary in out:
			s["text"] = str((s.node as Drifter).def.get("name", ""))
		return out if not out.is_empty() else at_nodes([n])


class Reach:
	extends ObjectiveBase

	func default_text() -> String:
		return Lang.later("Get to the exit")

	func _start() -> void:
		TriggerZone.get_bus().fired.connect(_on_trigger)
		# an exit you're already standing in counts
		for z in tree().get_nodes_in_group("exit"):
			if director.all_in(z):
				_on_trigger("exit", null, z)

	func spots() -> Array:
		return at_nodes(tree().get_nodes_in_group("trigger").filter(func(z: TriggerZone) -> bool: return z.trigger_id == def.get("trigger", "exit")))

	func _on_trigger(tid: String, _b: Node, z: TriggerZone) -> void:
		if active and tid == def.get("trigger", "exit") and (tid != "exit" or director.all_in(z)):
			complete()

	## Nobody is left behind: with others it takes everybody who can still stand.
	func progress_text() -> String:
		var up := director.crowd().size()
		if up < 2 or def.get("trigger", "exit") != "exit":
			return text
		var there := 0
		for z in tree().get_nodes_in_group("exit"):
			there = maxi(there, (z as TriggerZone).players_inside().size())
		return Lang.later("%s (%d of %d there)", [text, there, up]) if there > 0 else text

	func tick(real: float) -> void:
		if def.get("trigger", "exit") == "exit":
			for z in tree().get_nodes_in_group("exit"):
				if director.all_in(z):
					complete()


## Stay alive for a time while waves come.
class Survive:
	extends ObjectiveBase
	var left := 0.0
	var _wave_t := 0.0

	func default_text() -> String:
		return Lang.later("Survive")

	func _start() -> void:
		left = float(def.get("time", 60.0))

	func tick(real: float) -> void:
		left -= real
		director.hud_timer(left)
		if def.has("waves"):
			_wave_t -= real
			if _wave_t <= 0.0:
				_wave_t = float(def.get("wave_every", 12.0))
				var w: Array = def.waves
				director.spawn_wave(w[randi() % w.size()])
		if left <= 0.0:
			director.hud_timer(-1.0)
			complete()

	func save_state() -> Dictionary:
		return {"left": left}

	func load_state(d: Dictionary) -> void:
		left = float(d.left)

	func progress_text() -> String:
		return Lang.later("%s (%ds)", [text, ceili(maxf(left, 0.0))])


## Talk to an NPC.
class Talk:
	extends EventObjective

	func default_text() -> String:
		return Lang.later("Talk to %s", Registry.npc(def.get("npc", "")).get("name", Lang.later("the contact")))

	func _start() -> void:
		def["event"] = "talked"
		def["match"] = {"npc": def.get("npc", "")}
		super()

	func spots() -> Array:
		return at_nodes(tree().get_nodes_in_group("npc").filter(func(n: ForgeNPC) -> bool: return n.npc_id == def.get("npc", "")))


## Use an interact spot / terminal by id.
class Interact:
	extends EventObjective

	func default_text() -> String:
		return Lang.later("Use the %s", def.get("spot", Lang.later("console")))

	func _start() -> void:
		def["event"] = "interact"
		def["match"] = {"id": def.get("spot", "")}
		super()

	func spots() -> Array:
		return at_nodes(tree().get_nodes_in_group("interactable").filter(func(n: Node) -> bool: return n is InteractSpot and (n as InteractSpot).spot_id == def.get("spot", "")))


## Completes when Story.emit_event(event) fires with matching data (count times).
class EventObjective:
	extends ObjectiveBase
	var got := 0

	func _start() -> void:
		Story.event_fired.connect(_on_event)

	func _on_event(n: String, d: Dictionary) -> void:
		if not active or n != def.get("event", ""):
			return
		var m: Dictionary = def.get("match", {})
		for k in m:
			if str(d.get(k, "")) != str(m[k]):
				return
		got += 1
		if got >= int(def.get("count", 1)):
			complete()

	## The engine's own events have a place; a game's own need "at" or "area" in the sidecar.
	func spots() -> Array:
		var m: Dictionary = def.get("match", {})
		match str(def.get("event", "")):
			"trigger":
				return at_nodes(tree().get_nodes_in_group("trigger").filter(func(z: TriggerZone) -> bool: return z.trigger_id == str(m.get("id", ""))))
			"npc_freed":
				return at_nodes(tree().get_nodes_in_group("escort").filter(func(n: Node) -> bool: return not n.following and not n.arrived_exit))
			"elevator":
				var here := LevelData.world_to_cell(director.player.global_position).z if director.player else 0
				return level().elevators.values().filter(func(e: Elevator) -> bool: return e.stops.has(here)).map(func(e: Elevator) -> Dictionary:
					return {"pos": LevelData.cell_center(e.cell.x, e.cell.y, here), "on_map": true})
		return []

	func save_state() -> Dictionary:
		return {"got": got}

	func load_state(d: Dictionary) -> void:
		got = int(d.got)
