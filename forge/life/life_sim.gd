extends Node
## Life: the life-sim layer shared between hubs and missions: money, the clock and day cycle,
## needs (hunger / energy / mood), inventory and stash, relationships (affection), buffs that
## carry into the next mission, shops and the job board. Item rows (Registry.items): name, price,
## color, model, effects {hunger, energy, mood, hp, buff {id, gauge_mult, damage_mult, missions}}.
## Job rows (Registry.jobs): name, giver, level, desc, reward, requires {flags, day, affection}.

signal money_changed(v: int)
signal time_changed(day: int, minutes: float)
signal needs_changed
signal inventory_changed
signal affection_changed(npc: String, v: int)

const HOUR := 60.0

var money := 200
var day := 1
var minutes := 8.0 * HOUR
var minutes_per_second := 1.0      # game minutes per real second while the clock runs
var clock_running := false
var needs := {"hunger": 80.0, "energy": 80.0, "mood": 70.0}
var decay := {"hunger": -4.0, "energy": -3.0, "mood": -1.0}   # per game hour
var carried := {}
var stash := {}
var affection := {}
var buffs := {}
var sky := {}                    # the weather outside, for levels that share it (Weather)
var party: Array = []             # ids of the companions who come along on jobs (Party)
var current_job := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func reset() -> void:
	money = 200
	day = 1
	minutes = 8.0 * HOUR
	needs = {"hunger": 80.0, "energy": 80.0, "mood": 70.0}
	carried.clear()
	stash.clear()
	affection.clear()
	buffs.clear()
	party.clear()
	sky.clear()
	current_job = ""


func _process(delta: float) -> void:
	if clock_running:
		advance(Game.real_delta(delta) * minutes_per_second)


# ------------------------------------------------------------------ clock & needs

func advance(mins: float) -> void:
	var hours := mins / HOUR
	for k in needs:
		needs[k] = clampf(needs[k] + decay.get(k, 0.0) * hours, 0.0, 100.0)
	minutes += mins
	while minutes >= 24.0 * HOUR:
		minutes -= 24.0 * HOUR
		day += 1
		Story.emit_event("new_day", {"day": day})
	time_changed.emit(day, minutes)
	needs_changed.emit()


func hour() -> int:
	return int(minutes / HOUR)


func is_night() -> bool:
	return hour() >= 20 or hour() < 6


func time_string() -> String:
	return Lang.t("Day %d  %02d:%02d", [day, int(minutes / HOUR), int(fmod(minutes, HOUR))])


## Sleep until 07:00: full energy, a bit hungrier.
func sleep() -> void:
	var to := 7.0 * HOUR
	var mins := (24.0 * HOUR - minutes + to) if minutes > to else (to - minutes)
	advance(mins)
	needs.energy = 100.0
	needs.mood = minf(needs.mood + 10.0, 100.0)
	needs_changed.emit()
	Story.notice.emit(Lang.t("You slept until morning. %s", time_string()), UiKit.ACCENT)
	Story.emit_event("slept", {"day": day})


func rest(hours := 1.0) -> void:
	advance(hours * HOUR)
	needs.energy = minf(needs.energy + 12.0 * hours, 100.0)
	needs_changed.emit()


# ------------------------------------------------------------------ money

func add_money(n: int) -> void:
	money += n
	money_changed.emit(money)
	if n > 0:
		Sfx.play("coin", -6.0, 0.0)


func spend(n: int) -> bool:
	if money < n:
		Story.notice.emit(Lang.t("Not enough money (need %d)", n), UiKit.DANGER)
		return false
	money -= n
	money_changed.emit(money)
	return true


# ------------------------------------------------------------------ inventory

func add_item(id: String, n := 1) -> void:
	carried[id] = int(carried.get(id, 0)) + n
	inventory_changed.emit()
	Story.emit_event("item_got", {"item": id})


func remove_item(id: String, n := 1) -> bool:
	if int(carried.get(id, 0)) < n:
		return false
	carried[id] = int(carried[id]) - n
	if carried[id] <= 0:
		carried.erase(id)
	inventory_changed.emit()
	return true


func has_item(id: String, n := 1) -> bool:
	return int(carried.get(id, 0)) >= n


## Applies an item's effects (eating, drinking, medkits, buffs) without needing to carry it.
func apply_item(id: String) -> void:
	var it: Dictionary = Registry.item(id)
	var fx: Dictionary = it.get("effects", {})
	for k: String in ["hunger", "energy", "mood", "thirst"]:
		if fx.has(k) and needs.has(k):
			needs[k] = clampf(needs[k] + float(fx[k]), 0.0, 100.0)
	for p in get_tree().get_nodes_in_group("player"):
		if p is ForgePlayer and p.is_local and p.survival.on:
			p.survival.take(fx)
	if fx.has("hp"):
		for p in get_tree().get_nodes_in_group("player"):
			if p.has_method("heal"):
				p.heal(float(fx.hp))
		var st := Game.state_for(Game.runner)
		var full := Progress.full_hp(Game.runner)
		st["hp"] = minf(float(st.get("hp", full)) + float(fx.hp), full)
	if fx.has("buff"):
		var b: Dictionary = fx.buff
		buffs[b.get("id", id)] = b.duplicate()
		Story.notice.emit(Lang.t("Buff: %s", b.get("label", it.get("name", id))), UiKit.GOLD)
	needs_changed.emit()
	Story.emit_event("item_used", {"item": id})


func use_item(id: String) -> bool:
	if not remove_item(id):
		return false
	apply_item(id)
	return true


## Buffs for the next mission (e.g. a drink doubling the Reflex gauge). Consumed by missions.
func take_mission_buffs() -> Dictionary:
	var out := {}
	for k in buffs.keys():
		var b: Dictionary = buffs[k]
		for stat in ["gauge_mult", "damage_mult", "armor_mult", "speed_mult"]:
			if b.has(stat):
				out[stat] = float(out.get(stat, 1.0)) * float(b[stat])
		b["missions"] = int(b.get("missions", 1)) - 1
		if int(b.missions) <= 0:
			buffs.erase(k)
	return out


# ------------------------------------------------------------------ relationships

func affection_of(npc: String) -> int:
	return int(affection.get(npc, 0))


func change_affection(npc: String, d: int) -> void:
	affection[npc] = clampi(affection_of(npc) + d, -100, 100)
	affection_changed.emit(npc, affection[npc])
	if d != 0:
		var nm: String = Registry.npc(npc).get("name", npc)
		Story.notice.emit(Lang.t("%s likes that.", nm) if d > 0 else Lang.t("%s didn't like that.", nm), UiKit.ACCENT2 if d > 0 else UiKit.DIM)
	Story.emit_event("affection", {"npc": npc, "value": affection[npc]})


func tier(npc: String) -> String:
	var a := affection_of(npc)
	if a >= 60:
		return "close"
	if a >= 25:
		return "friend"
	if a >= 0:
		return "acquaintance"
	return "cold"


# ------------------------------------------------------------------ actions (spots, props, dialogue)

func do_action(action: String, from: Node = null) -> void:
	var parts := action.split(":")
	match parts[0]:
		"sleep":
			sleep()
		"rest":
			rest(1.0)
		"eat":
			if parts.size() > 1:
				apply_item(parts[1])
			else:
				open_inventory()
		"shop":
			ShopUI.open(parts[1] if parts.size() > 1 else "")
		"job_board", "jobs":
			JobBoardUI.open(parts[1] if parts.size() > 1 else "")
		"save":
			Story.save_game()
		"inventory":
			open_inventory()
		"upgrades":
			UpgradesUI.open()
		"event":
			Story.emit_event(parts[1] if parts.size() > 1 else "action", {})
		"cutscene":
			Cutscene.play(parts[1] if parts.size() > 1 else "")
		"drink":                         # as much as they like: a tap, a well
			for p in get_tree().get_nodes_in_group("player"):
				if p is ForgePlayer and p.is_local and p.survival.on:
					p.survival.take({"thirst": 100.0})
			if needs.has("thirst"):
				needs["thirst"] = 100.0
			Sfx.play("wade", -4.0)
		"weather":                       # "weather:storm"
			var w := Weather.here(get_tree())
			if w and parts.size() > 1:
				w.change(parts[1])
		"wire":                          # "wire:gate" turns it on, "wire:!gate" off
			var w := parts[1] if parts.size() > 1 else ""
			var all := Wires.here(get_tree())
			if all:
				all.turn(w.trim_prefix("!"), not w.begins_with("!"))
		_:
			Story.emit_event("action", {"action": action})


func open_inventory() -> void:
	InventoryUI.open()


# ------------------------------------------------------------------ jobs

func job_available(id: String) -> bool:
	var j: Dictionary = Registry.job(id)
	var req: Dictionary = j.get("requires", {})
	for f in req.get("flags", {}):
		if Story.get_flag(f) != req.flags[f]:
			return false
	if req.has("quest") and not Story.is_active(req.quest):
		return false
	if req.has("day") and day < int(req.day):
		return false
	for n in req.get("affection", {}):
		if affection_of(n) < int(req.affection[n]):
			return false
	if bool(j.get("once", false)) and Story.get_flag("job_done_" + id):
		return false
	return true


func available_jobs(giver := "") -> Array:
	var out := []
	for id in Registry.jobs:
		var j: Dictionary = Registry.jobs[id]
		if giver != "" and j.get("giver", "") != giver:
			continue
		if job_available(id):
			out.append(id)
	return out


## Takes a job and launches its mission. The mission reports back through mission_finished().
func take_job(id: String) -> void:
	var j: Dictionary = Registry.job(id)
	if j.is_empty():
		return
	current_job = id
	Story.emit_event("job_taken", {"job": id})
	var ret := get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
	var p := {"level": j.get("level", ""), "job": id, "runner": j.get("runner", Game.runner),
		"return_scene": ret, "story": true, "buffs": take_mission_buffs()}
	if j.has("procgen"):
		var pg: Dictionary = (j.procgen as Dictionary).duplicate()
		pg["seed"] = randi() % 100000
		if not pg.has("storeys"):
			pg["storeys"] = 1 + randi() % mini(1 + day / 2, 3)
		pg["difficulty"] = int(pg.get("difficulty", mini(day / 3, 2)))
		p["procgen"] = pg
	Game.goto(Registry.path("mission_scene", "res://game/scenes/mission.tscn"), p)


func mission_finished(result: Dictionary) -> void:
	var job_id: String = result.get("job", current_job)
	if bool(result.get("success", false)):
		var j: Dictionary = Registry.job(job_id) if job_id != "" else {}
		var reward := int(result.get("reward", j.get("reward", 0)))
		if reward > 0:
			add_money(reward)
		if job_id != "":
			Story.set_flag("job_done_" + job_id, true)
		Story.emit_event("mission_complete", {"mission": result.get("mission", ""), "job": job_id})
	else:
		Story.emit_event("mission_failed", {"mission": result.get("mission", ""), "job": job_id})
	current_job = ""
	advance(float(result.get("minutes", 90.0)))


# ------------------------------------------------------------------ save

func to_dict() -> Dictionary:
	var out_there := Weather.here(get_tree())
	if out_there:
		out_there.remember()
	return {"money": money, "day": day, "minutes": minutes, "needs": needs, "carried": carried,
		"stash": stash, "affection": affection, "buffs": buffs, "party": party, "sky": sky}


func from_dict(d: Dictionary) -> void:
	money = int(d.get("money", 200))
	day = int(d.get("day", 1))
	minutes = float(d.get("minutes", 8.0 * HOUR))
	needs = d.get("needs", needs)
	carried = d.get("carried", {})
	stash = d.get("stash", {})
	affection = d.get("affection", {})
	buffs = d.get("buffs", {})
	party = d.get("party", [])
	sky = d.get("sky", {})
	money_changed.emit(money)
	time_changed.emit(day, minutes)
