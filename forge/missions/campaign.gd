class_name Campaign
extends RefCounted
## Missions in a row (BERT-FORGE §7.9): which are done, which is next, what the player carries from one to
## the next, and the checkpoint to come back to after closing the game. Rows are the game's CAMPAIGNS
## table (beside MISSIONS): {id: {name, desc, missions [ids], carry (keep weapons and ammo between
## missions), free (play them in any order)}}. Progress is kept in the slot's campaign.dat (SaveSlots).

const SAVE_PATH := "user://campaign.dat"
static var save_path := SAVE_PATH      # tests point this elsewhere so they never touch the real one
static var _data := {}


static func _load() -> Dictionary:
	if _data.is_empty():
		_data = {"best": {}, "kits": {}, "done": {}, "saved": {}}
		_data.merge(SafeFile.read(save_path), true)
	return _data


static func _save() -> void:
	SafeFile.write(save_path, _data)
	SaveSlots.touch()


## Reads the file again (after pointing save_path somewhere else). Not called reload(): scripts have one of their own,
## which would be the one that runs, and it puts save_path back.
static func read_again() -> void:
	_data = {}


# ------------------------------------------------------------------ playing

## Starts a mission from the table, on its own or as part of a campaign.
static func play(mission: String, campaign := "") -> void:
	Game.goto(Registry.path("mission_scene", "res://game/scenes/mission.tscn"), params_for(mission, campaign))


static func params_for(mission: String, campaign := "") -> Dictionary:
	var p := {"level": Registry.mission(mission).get("level", ""), "runner": Game.runner, "mission": mission}
	if campaign != "":
		p["campaign"] = campaign
	return p


static func of(p: Dictionary) -> String:
	return str(p.get("campaign", ""))


static func missions(campaign: String) -> Array:
	return Registry.campaign(campaign).get("missions", [])


## The mission after this one, "" at the end or outside a campaign.
static func next(p: Dictionary) -> String:
	var list := missions(of(p))
	var i := list.find(str(p.get("mission", "")))
	return str(list[i + 1]) if i >= 0 and i + 1 < list.size() else ""


# ------------------------------------------------------------------ progress

static func is_done(campaign: String, mission: String) -> bool:
	return (_load().done.get(campaign, []) as Array).has(mission)


## Can it be played yet? The first can, and each one once the one before is done.
static func is_open(campaign: String, mission: String) -> bool:
	var list := missions(campaign)
	var i := list.find(mission)
	return i == 0 or (i > 0 and (Registry.campaign(campaign).get("free", false) == true or is_done(campaign, mission) or is_done(campaign, list[i - 1])))


## Where to go on: the first mission not done yet, "" when they all are.
static func upcoming(campaign: String) -> String:
	for m: String in missions(campaign):
		if not is_done(campaign, m):
			return m
	return ""


## {time, kills} of the quickest run, {} if it was never finished.
static func best(mission: String) -> Dictionary:
	return _load().best.get(mission, {})


## The furthest anybody here has come in a game of waves (§7.14). `key`: the mission's id, or the level's file name.
static func wave_best(key: String) -> int:
	return int((_load().get("waves", {}) as Dictionary).get(key, 0))


static func note_wave(key: String, n: int) -> void:
	var d := _load()
	if not d.has("waves"):
		d["waves"] = {}
	if n > int(d.waves.get(key, 0)):
		d.waves[key] = n
		_save()


## They've found the way out of a game of waves: in which wave the first time, and how often. {}: never yet.
static func escapes(key: String) -> Dictionary:
	return (_load().get("escapes", {}) as Dictionary).get(key, {})


static func note_escape(key: String, n: int) -> void:
	var d := _load()
	if not d.has("escapes"):
		d["escapes"] = {}
	var was: Dictionary = d.escapes.get(key, {})
	d.escapes[key] = {"times": int(was.get("times", 0)) + 1, "wave": mini(n, int(was.get("wave", n)))}
	_save()


## Something one mission has to tell the next: which way in they took (WayIn). `key`: "<mission>:<what>".
static func remember(key: String, value: Variant) -> void:
	var d := _load()
	if not d.has("kept"):
		d["kept"] = {}
	d.kept[key] = value
	_save()


static func kept(key: String, default: Variant = "") -> Variant:
	return (_load().get("kept", {}) as Dictionary).get(key, default)


## What a mission is called there: its id in the table, or the name of its level's file.
static func key_of(p: Dictionary, lv: GridLevel = null) -> String:
	var m := str(p.get("mission", ""))
	if m == "":
		m = str(p.get("level", Game.args.get("level", ""))).get_file().get_basename()
	return m if m != "" or lv == null else str(lv.data.meta.get("id", lv.data.meta.get("name", "")))


## A mission was won: called by the mission scene.
static func finished(p: Dictionary, stats: Dictionary, player: Dictionary) -> void:
	var m := str(p.get("mission", ""))
	if m == "":
		return
	var d := _load()
	var was: Dictionary = d.best.get(m, {})
	if was.is_empty() or float(stats.time) < float(was.time):
		d.best[m] = stats
	var c := of(p)
	if c != "":
		if not is_done(c, m):
			d.done[c] = (d.done.get(c, []) as Array) + [m]
		if Registry.campaign(c).get("carry", false) == true and next(p) != "":
			d.kits[c + "/" + next(p)] = player
	d.saved = {}
	_save()


## What the player starts this mission with: what they had at the end of the one before, if the campaign
## carries weapons over. {} = the character's own start kit.
static func kit_for(p: Dictionary) -> Dictionary:
	return _load().kits.get(of(p) + "/" + str(p.get("mission", "")), {}) if of(p) != "" else {}


## Forgets a campaign, to start it again.
static func reset(campaign: String) -> void:
	var d := _load()
	d.done.erase(campaign)
	for k: String in d.kits.keys():
		if k.begins_with(campaign + "/"):
			d.kits.erase(k)
	if of(d.saved.get("params", {})) == campaign:
		d.saved = {}
	_save()


# ------------------------------------------------------------------ the checkpoint on disk

## Keeps the last checkpoint for the next time the game is started ({} drops it). Story missions belong
## to the story's own save and the editor's to nobody.
static func keep_checkpoint(p: Dictionary, snap: Dictionary) -> void:
	if p.get("story", false) == true or p.get("from_editor", false) == true or p.has("level_data"):
		return
	var d := _load()
	if snap.is_empty():
		if d.saved.is_empty():
			return
		d.saved = {}
	else:
		var keep := p.duplicate()
		keep.erase("checkpoint")
		d.saved = {"params": keep, "checkpoint": snap}
	_save()


static func has_saved() -> bool:
	return not (_load().saved as Dictionary).is_empty()


## "Deep Storage: the loading dock", for the Continue button.
static func saved_name() -> String:
	return name_of(_load().saved)


static func name_of(s: Dictionary) -> String:
	if s.is_empty():
		return ""
	var p: Dictionary = s.params
	var n: String = Registry.mission(str(p.get("mission", ""))).get("name", "")
	if n == "":
		n = Lang.later("Procedural contract") if p.has("procgen") else str(p.get("level", "")).get_file().get_basename().capitalize()
	var where := str(s.checkpoint.get("label", ""))
	return n + (": " + where if where != "" else "")


static func resume() -> void:
	var s: Dictionary = _load().saved
	if s.is_empty():
		return
	var p: Dictionary = (s.params as Dictionary).duplicate(true)
	p["checkpoint"] = s.checkpoint
	Game.runner = str(p.get("runner", Game.runner))
	Game.goto(Registry.path("mission_scene", "res://game/scenes/mission.tscn"), p)
