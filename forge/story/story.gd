extends Node
## Story: flags, the main story and side quests, and the game-wide event bus that advances them.
## Quest rows (Registry.quests): name, type ("main" | "side"), steps [{text, on: {event, ...match},
## count}], reward {money, xp, points, items {id: n}, flags {k: v}, affection {npc: n}, start [quest ids]},
## requires {flags...}. Anything can call Story.emit_event(name, data); a quest step completes
## when its "on" matches (every key in "on" except "event" must equal the same key in data).
## Saves story and life-sim state together in the slot's save.json (SaveSlots).

signal flag_changed(flag: String, value: Variant)
signal quest_changed(id: String)
signal quest_completed(id: String)
signal event_fired(name: String, data: Dictionary)
signal notice(text: String, color: Color)

const SAVE_PATH := "user://save.json"
var save_path := SAVE_PATH      # tests point this elsewhere so they never touch the real save

var flags := {}
var quests := {}               # id -> {state: active|done|failed, step, count}
var started := false


func set_flag(f: String, v: Variant = true) -> void:
	if flags.get(f) == v:
		return
	flags[f] = v
	flag_changed.emit(f, v)
	emit_event("flag", {"flag": f, "value": v})


func get_flag(f: String, default: Variant = false) -> Variant:
	return flags.get(f, default)


# ------------------------------------------------------------------ quests

func quest_state(id: String) -> String:
	return quests.get(id, {}).get("state", "inactive")


func quest_step(id: String) -> int:
	return int(quests.get(id, {}).get("step", 0))


func is_active(id: String) -> bool:
	return quest_state(id) == "active"


func start_quest(id: String) -> void:
	var q: Dictionary = Registry.quest(id)
	if q.is_empty() or quest_state(id) != "inactive":
		return
	quests[id] = {"state": "active", "step": 0, "count": 0}
	notice.emit(Lang.t("New story mission: %s", q.get("name", id)) if q.get("type", "side") == "main" else Lang.t("New side quest: %s", q.get("name", id)), UiKit.GOLD)
	Sfx.play("objective", -4.0, 0.0)
	quest_changed.emit(id)
	emit_event("quest_step", {"quest": id, "step": 0})


func advance(id: String) -> void:
	if not is_active(id):
		return
	var q: Dictionary = Registry.quest(id)
	var steps: Array = q.get("steps", [])
	quests[id].step = int(quests[id].step) + 1
	quests[id].count = 0
	if int(quests[id].step) >= steps.size():
		complete(id)
	else:
		notice.emit(str(steps[quests[id].step].get("text", "")), UiKit.ACCENT)
		quest_changed.emit(id)
		emit_event("quest_step", {"quest": id, "step": int(quests[id].step)})


func complete(id: String) -> void:
	if quest_state(id) == "done":
		return
	if not quests.has(id):
		quests[id] = {}
	quests[id].state = "done"
	var q: Dictionary = Registry.quest(id)
	var r: Dictionary = q.get("reward", {})
	if r.has("money"):
		Life.add_money(int(r.money))
	if r.has("xp"):
		Progress.add_xp(Game.runner, int(r.xp))
	if r.has("points"):
		Progress.add_points(Game.runner, int(r.points))
	for it in r.get("items", {}):
		Life.add_item(it, int(r.items[it]))
	for f in r.get("flags", {}):
		set_flag(f, r.flags[f])
	for n in r.get("affection", {}):
		Life.change_affection(n, int(r.affection[n]))
	notice.emit(Lang.t("Completed: %s", q.get("name", id)), UiKit.OK)
	Sfx.play("objective", 0.0, 0.0)
	quest_completed.emit(id)
	quest_changed.emit(id)
	emit_event("quest_done", {"quest": id})
	for nxt in r.get("start", []):
		start_quest(nxt)


func fail(id: String) -> void:
	if not is_active(id):
		return
	quests[id].state = "failed"
	notice.emit(Lang.t("Failed: %s", Registry.quest(id).get("name", id)), UiKit.DANGER)
	quest_changed.emit(id)


func current_step_text(id: String) -> String:
	var steps: Array = Registry.quest(id).get("steps", [])
	var s := quest_step(id)
	if s >= steps.size():
		return ""
	var st: Dictionary = steps[s]
	var t: String = st.get("text", "")
	return Lang.later("%s (%d/%d)", [t, int(quests[id].get("count", 0)), int(st.count)]) if st.has("count") else t


func active_quests(type := "") -> Array:
	var out := []
	for id in quests:
		if quests[id].state == "active" and (type == "" or Registry.quest(id).get("type", "side") == type):
			out.append(id)
	return out


## The HUD lead line: the current main-story step, else the newest side quest step.
func lead() -> String:
	for id in active_quests("main"):
		return current_step_text(id)
	for id in active_quests("side"):
		return current_step_text(id)
	return ""


# ------------------------------------------------------------------ events

func emit_event(event: String, data := {}) -> void:
	event_fired.emit(event, data)
	for id in quests.keys():
		if quests[id].state != "active":
			continue
		var steps: Array = Registry.quest(id).get("steps", [])
		var s := int(quests[id].step)
		if s >= steps.size():
			continue
		var st: Dictionary = steps[s]
		var on: Dictionary = st.get("on", {})
		if on.get("event", "") != event:
			continue
		var ok := true
		for k in on:
			if k == "event":
				continue
			if str(data.get(k, "")) != str(on[k]):
				ok = false
				break
		if not ok:
			continue
		if st.has("count"):
			quests[id].count = int(quests[id].get("count", 0)) + 1
			quest_changed.emit(id)
			if int(quests[id].count) < int(st.count):
				continue
		advance(id)
	Cutscene.on_event(event, data)      # after the quests, so a scene's "if" sees the new step


# ------------------------------------------------------------------ save / load

func new_game() -> void:
	flags.clear()
	quests.clear()
	Life.reset()
	Progress.story_book = {}
	started = true
	var first: String = Registry.manifest.get_script_constant_map().get("START_QUEST", "") if Registry.manifest else ""
	if first != "":
		start_quest(first)


func has_save() -> bool:
	return SafeFile.exists(save_path)


## Nothing of the story stays in memory: the next one starts or is read from its file.
func forget() -> void:
	flags.clear()
	quests.clear()
	Life.reset()
	Progress.story_book = {}
	Game.char_state = {}
	started = false


## `quiet`: only a short word about it (autosaves).
func save_game(quiet := false) -> bool:
	var d := {"flags": flags, "quests": quests, "life": Life.to_dict(), "chars": Game.char_state, "runner": Game.runner, "progress": Progress.story_book}
	var ok := SafeFile.write(save_path, d)
	SaveSlots.touch()
	if ok:
		notice.emit("Saved" if quiet else "Game saved", UiKit.DIM if quiet else UiKit.OK)
	else:
		notice.emit("The game couldn't be saved. Is the disk full?", UiKit.DANGER)
	return ok


## When the player comes back to the hub and when they leave it, unless they'd rather do it themselves (Settings).
func autosave() -> void:
	if started and Game.settings.get("autosave", true) == true:
		save_game(true)


func load_game() -> bool:
	if not has_save():
		return false
	var d := SafeFile.read(save_path)
	if d.is_empty():
		return false
	flags = d.get("flags", {})
	quests = d.get("quests", {})
	Life.from_dict(d.get("life", {}))
	Game.char_state = d.get("chars", {})
	Progress.story_book = d.get("progress", {})
	Game.runner = d.get("runner", Game.runner)
	started = true
	return true
