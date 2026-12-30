extends Node3D
## Scripted checks for the story, dialogue, life-sim, shop, save/load and mission systems, plus a
## cross-reference audit of the game's data tables (BERT-FORGE §14 --<feature>-test).
##   godot --path . res://forge/tools/systems_test.tscn
## Prints PASS / FAIL per check and exits 1 if any failed. Uses its own save file.
## The data audit, life-sim rules, save/load and the every-objective mission are generic; the story
## and dialogue checks walk the sample quests (main_01, Dr. Osei's coffee, Tink's servos). A game
## without them skips those (TestKit), or points them at its own.

const TEST_SAVE := "user://systems_test_save.json"

var results := []
var events: Array = []


func _ready() -> void:
	Story.save_path = TEST_SAVE
	Story.event_fired.connect(func(n: String, d: Dictionary) -> void: events.append([n, d]))
	_data_audit()
	_story()
	await _dialogue()
	_life()
	await _shop()
	_save_load()
	await _mission()
	await _mission_fail()
	await _leftovers()
	_gone()
	if FileAccess.file_exists(TEST_SAVE):
		SafeFile.remove(TEST_SAVE)
	for r in results:
		print(("PASS  " if r[1] else "FAIL  ") + str(r[0]))
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("systems test: %d checks, %d failed" % [results.size(), fails])
	if not Game.args.has("autoshot"):
		get_tree().quit(1 if fails > 0 else 0)


func check(what: String, ok: bool) -> void:
	results.append([what, ok])


func secs(t: float) -> void:
	await get_tree().create_timer(t, false, true).timeout


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _saw(what: String) -> bool:
	return events.any(func(e: Array) -> bool: return e[0] == what)


# ================================================================== data audit

## Every reference between tables resolves: dialogue jumps, actions and conditions, quest steps
## and rewards, jobs, shops, NPCs, characters, enemies and the files they point at.
func _data_audit() -> void:
	var bad: Array = []
	var actions := ["flag", "quest_start", "quest_advance", "quest_complete", "money", "item", "take_item",
		"affection", "shop", "jobs", "job", "sleep", "heal", "event", "buff", "cutscene", "goto", "end", "upgrades", "xp", "points", "join", "leave", "hint", "wire", "weather"]
	var conds := ["flag", "not_flag", "quest", "step", "money", "affection", "tier", "item", "time", "with", "without"]
	for did in Registry.dialogues:
		var tree: Dictionary = Registry.dialogues[did]
		if not tree.has("start"):
			bad.append("dialogue %s has no start node" % did)
		for nid in tree:
			var n: Dictionary = tree[nid]
			var jumps: Array = [n.get("next", ""), n.get("else", "")]
			var acts: Array = (n.get("do", []) as Array).duplicate()
			var ifs: Array = [n.get("if", {})]
			for c: Dictionary in n.get("choices", []):
				jumps.append(c.get("next", ""))
				acts.append_array(c.get("do", []))
				ifs.append(c.get("if", {}))
			for j in jumps:
				if str(j) != "" and str(j) != "end" and not tree.has(str(j)):
					bad.append("dialogue %s/%s jumps to missing node '%s'" % [did, nid, j])
			for a: Array in acts:
				var verb := str(a[0])
				if not actions.has(verb):
					bad.append("dialogue %s/%s: unknown action '%s'" % [did, nid, verb])
				elif verb.begins_with("quest_") and Registry.quest(str(a[1])).is_empty():
					bad.append("dialogue %s/%s: missing quest '%s'" % [did, nid, a[1]])
				elif (verb == "item" or verb == "take_item" or verb == "buff") and Registry.item(str(a[1])).is_empty():
					bad.append("dialogue %s/%s: missing item '%s'" % [did, nid, a[1]])
				elif verb == "shop" and not Registry.shops.has(str(a[1])):
					bad.append("dialogue %s/%s: missing shop '%s'" % [did, nid, a[1]])
				elif verb == "job" and Registry.job(str(a[1])).is_empty():
					bad.append("dialogue %s/%s: missing job '%s'" % [did, nid, a[1]])
				elif verb == "cutscene" and Registry.cutscene(str(a[1])).is_empty():
					bad.append("dialogue %s/%s: missing cutscene '%s'" % [did, nid, a[1]])
				elif verb in ["join", "leave"] and Registry.companion(str(a[1])).is_empty():
					bad.append("dialogue %s/%s: '%s' isn't a companion" % [did, nid, a[1]])
				elif verb == "affection" and Registry.npc(str(a[1])).is_empty():
					bad.append("dialogue %s/%s: missing npc '%s'" % [did, nid, a[1]])
			for cond: Dictionary in ifs:
				for k in cond:
					if not conds.has(k):
						bad.append("dialogue %s/%s: unknown condition '%s'" % [did, nid, k])
					elif (k == "quest" or k == "step") and Registry.quest(str(cond[k][0])).is_empty():
						bad.append("dialogue %s/%s: condition on missing quest '%s'" % [did, nid, cond[k][0]])
					elif k in ["with", "without"] and Registry.companion(str(cond[k])).is_empty():
						bad.append("dialogue %s/%s: '%s' isn't a companion" % [did, nid, cond[k]])
					elif k == "item" and Registry.item(str(cond[k])).is_empty():
						bad.append("dialogue %s/%s: condition on missing item '%s'" % [did, nid, cond[k]])
	for qid in Registry.quests:
		var q: Dictionary = Registry.quests[qid]
		for st: Dictionary in q.get("steps", []):
			var on: Dictionary = st.get("on", {})
			if str(on.get("event", "")) == "":
				bad.append("quest %s has a step with no event" % qid)
			if on.has("npc") and Registry.npc(str(on.npc)).is_empty():
				bad.append("quest %s waits on missing npc '%s'" % [qid, on.npc])
			if on.has("job") and Registry.job(str(on.job)).is_empty():
				bad.append("quest %s waits on missing job '%s'" % [qid, on.job])
			if on.has("item") and Registry.item(str(on.item)).is_empty():
				bad.append("quest %s waits on missing item '%s'" % [qid, on.item])
		var rw: Dictionary = q.get("reward", {})
		for it in rw.get("items", {}):
			if Registry.item(str(it)).is_empty():
				bad.append("quest %s rewards missing item '%s'" % [qid, it])
		for n in rw.get("affection", {}):
			if Registry.npc(str(n)).is_empty():
				bad.append("quest %s rewards affection with missing npc '%s'" % [qid, n])
		for nq in rw.get("start", []):
			if Registry.quest(str(nq)).is_empty():
				bad.append("quest %s starts missing quest '%s'" % [qid, nq])
	for jid in Registry.jobs:
		var j: Dictionary = Registry.jobs[jid]
		if not j.has("procgen") and not FileAccess.file_exists(str(j.get("level", ""))):
			bad.append("job %s: level file missing '%s'" % [jid, j.get("level", "")])
		var req: Dictionary = j.get("requires", {})
		if req.has("quest") and Registry.quest(str(req.quest)).is_empty():
			bad.append("job %s requires missing quest '%s'" % [jid, req.quest])
	for mid in Registry.missions:
		if not FileAccess.file_exists(str(Registry.missions[mid].get("level", ""))):
			bad.append("mission %s: level file missing" % mid)
	for sid in Registry.shops:
		for it in Registry.shops[sid].get("items", []):
			if Registry.item(str(it)).is_empty():
				bad.append("shop %s sells missing item '%s'" % [sid, it])
	for iid in Registry.items:
		for k in Registry.items[iid].get("effects", {}):
			if not ["hunger", "thirst", "warmth", "energy", "mood", "hp", "buff"].has(k):
				bad.append("item %s: unknown effect '%s'" % [iid, k])
	for nid in Registry.npcs:
		var n: Dictionary = Registry.npcs[nid]
		if n.has("dialogue") and not Registry.dialogues.has(str(n.dialogue)):
			bad.append("npc %s: missing dialogue '%s'" % [nid, n.dialogue])
		if n.has("shop") and not Registry.shops.has(str(n.shop)):
			bad.append("npc %s: missing shop '%s'" % [nid, n.shop])
		if n.has("model") and not BodyUtil.has_body("characters", str(n.model), str(n.get("rig", ""))):
			bad.append("npc %s: missing model '%s'" % [nid, n.model])
	for cid in Registry.characters:
		var c: Dictionary = Registry.characters[cid]
		for a in c.get("abilities", []):
			if str(a) != "" and Registry.ability(str(a)).is_empty():
				bad.append("character %s: missing ability '%s'" % [cid, a])
		for w in c.get("start_weapons", []) + [c.get("signature", "")]:
			if str(w) != "" and Registry.weapon(str(w)).is_empty():
				bad.append("character %s: missing weapon '%s'" % [cid, w])
		if not BodyUtil.has_body("characters", str(c.get("body", cid)), str(c.get("rig", ""))):
			bad.append("character %s: missing model" % cid)
	for bid in Registry.bodies:
		for p in AmericanoBody.problems(Registry.bodies[bid]):
			bad.append("body %s: %s" % [bid, p])
	for aid in Registry.abilities:
		var s: String = Registry.abilities[aid].get("script", "")
		if s != "" and not ResourceLoader.exists(s):
			bad.append("ability %s: missing script '%s'" % [aid, s])
		if Registry.ability_icons.has(aid) and (AbilityIcon.texture(aid) == null or AbilityIcon.texture(aid, true) == AbilityIcon.texture(aid)):
			bad.append("ability %s: its icon isn't painted yet (forge/tools/gen_icons.tscn)" % aid)
	for aid in Registry.ability_icons:
		if Registry.ability(aid).is_empty():
			bad.append("ability icon '%s' belongs to no ability" % aid)
	for eid in Registry.enemies:
		var e: Dictionary = Registry.enemies[eid]
		var w := str(e.get("weapon", ""))
		if w != "" and Registry.weapon(w).is_empty() and not Registry.enemy_weapons.has(w):
			bad.append("enemy %s: missing weapon '%s'" % [eid, w])
		if not Enemy.REACTION.has(str(e.get("rank", "minion"))):
			bad.append("enemy %s: unknown rank '%s'" % [eid, e.rank])
		if e.has("blood") and not Color.html_is_valid(str(e.blood)):
			bad.append("enemy %s: blood '%s' isn't a colour" % [eid, e.blood])
	for id: String in Registry.weather:
		for k: String in Registry.weather[id]:
			if not Weather.PLAIN.has(k) and not ["name", "glyph", "falls", "color", "tint", "cover_color", "thunder", "strikes", "say"].has(k):
				bad.append("weather %s: nothing reads '%s'" % [id, k])
	for tid: String in Registry.themes:
		var sky: Variant = Registry.themes[tid].get("weather", "")
		if sky is String and sky != "" and not Weather.rows().has(sky):
			bad.append("theme %s: there's no weather called '%s'" % [tid, sky])
	for k: String in Registry.survival:
		if not Survival.RULES.has(k) and not k in ["everywhere", "offer"]:
			bad.append("manifest SURVIVAL: there's no rule '%s'" % k)
	for t: String in RoyaleGame.wrong_rules(Registry.royale):
		bad.append("manifest ROYALE: " + t)
	bad.append_array(_upgrade_problems())
	var ids := []
	for h: Dictionary in Registry.hints:
		var wrong := Hints.problem(h)
		if wrong != "" or not h.has("id") or ids.has(h.id):
			bad.append("hint '%s': %s" % [h.get("id", h.get("text", "")), wrong if wrong != "" else "it needs an id of its own"])
		ids.append(h.get("id", ""))
	for id: String in Registry.companions:
		var c: Dictionary = Registry.companions[id]
		if Registry.character(str(c.get("character", id))).is_empty():
			bad.append("companion %s: missing character '%s'" % [id, c.get("character", id)])
		for w: String in c.get("start_weapons", []):
			if Registry.weapon(w).is_empty():
				bad.append("companion %s: missing weapon '%s'" % [id, w])
		for k: String in c.get("lines", {}):
			if not k in ["join", "fight", "down", "up", "wait", "come", "go", "leave"]:
				bad.append("companion %s: nobody ever says the '%s' lines" % [id, k])
	for id: String in Registry.npcs:
		if Registry.npcs[id].has("companion") and Registry.companion(str(Registry.npcs[id].companion)).is_empty():
			bad.append("npc %s: missing companion '%s'" % [id, Registry.npcs[id].companion])
	var sq: String = Registry.manifest.get_script_constant_map().get("START_QUEST", "") if Registry.manifest else ""
	if sq != "" and Registry.quest(sq).is_empty():
		bad.append("manifest START_QUEST '%s' is missing" % sq)
	for b in bad:
		print("   data: ", b)
	check("every data reference resolves (%d problems)" % bad.size(), bad.is_empty())


func _upgrade_problems() -> Array:
	var bad := []
	var keys := ["name", "desc", "group", "ranks", "cost", "money", "level", "needs", "who", "add", "mult", "set", "weapons", "abilities", "give", "perk"]
	var kinds := ["*", "hitscan", "projectile", "melee"] + Registry.max_reserve.keys()
	for id: String in Registry.upgrades:
		var u: Dictionary = Registry.upgrades[id]
		for k: String in u:
			if not keys.has(k):
				bad.append("upgrade %s: '%s' means nothing" % [id, k])
		for k: String in u.get("add", {}).keys() + u.get("mult", {}).keys():
			if not Progress.PLAIN.has(k):
				bad.append("upgrade %s: no number called '%s' in a character's row" % [id, k])
		for n: String in ([u.needs] if u.get("needs", []) is String else u.get("needs", [])):
			if not Registry.upgrades.has(n):
				bad.append("upgrade %s needs a missing one, '%s'" % [id, n])
		for w: String in u.get("weapons", {}).keys() + u.get("give", {}).get("weapons", []):
			if not kinds.has(w) and Registry.weapon(w).is_empty():
				bad.append("upgrade %s: missing weapon '%s'" % [id, w])
		for a: String in u.get("abilities", {}).keys() + ([u.perk] if u.has("perk") else []) + u.get("give", {}).get("ability", ["*"]).slice(0, 1):
			if a != "*" and Registry.ability(a).is_empty():
				bad.append("upgrade %s: missing ability '%s'" % [id, a])
		for c: String in u.get("who", []):
			if Registry.character(c).is_empty():
				bad.append("upgrade %s: missing character '%s'" % [id, c])
	return bad


# ================================================================== story

func _story() -> void:
	if TestKit.lacks("story", {"quests": ["main_01", "main_02"], "npcs": ["director"]}):
		return
	Story.new_game()
	check("New game starts the first main quest", Story.is_active("main_01") and Life.money == 200)
	Story.emit_event("talked", {"npc": "director"})
	check("talking to the right NPC advances a quest step", Story.quest_step("main_01") == 1)
	Story.emit_event("talked", {"npc": "osei"})
	check("an unrelated event doesn't", Story.quest_step("main_01") == 1)
	Story.emit_event("job_taken", {"job": "calibration"})
	Story.emit_event("mission_complete", {"mission": "calibration", "job": "calibration"})
	Story.emit_event("talked", {"npc": "director"})
	check("finishing every step completes the quest", Story.quest_state("main_01") == "done")
	check("quest rewards pay out: money, flag, affection (money %d)" % Life.money,
		Life.money == 500 and Story.get_flag("orientation_done") == true and Life.affection_of("director") == 10)
	check("a completed quest starts the next one", Story.is_active("main_02"))
	check("the HUD lead line follows the active main quest", Story.lead() == Story.current_step_text("main_02") and Story.lead() != "")


# ================================================================== dialogue

func _box() -> DialogueBox:
	for c in get_tree().current_scene.get_children():
		if c is DialogueBox and not c.is_queued_for_deletion():
			return c
	return null


func _choose(box: DialogueBox, text_prefix: String) -> bool:
	var node: Dictionary = box._node
	for c: Dictionary in node.get("choices", []):
		if str(c.get("text", "")).begins_with(text_prefix) and (not c.has("if") or DialogueRunner.check(c["if"])):
			box._choose(c)
			return true
	return false


## Talk to an NPC the way a player does; returns the dialogue node it opened on, then closes it.
func _hear(npc: ForgeNPC, who: Node3D) -> String:
	npc.interact(who)
	await frames(2)
	var box := _box()
	if box == null:
		return ""
	var key: Variant = box.tree_data.find_key(box._node)
	box.close()
	await frames(2)
	return str(key)


func _dialogue() -> void:
	if TestKit.lacks("dialogue", {"dialogues": ["osei", "tink", "director"], "quests": ["main_01", "main_02", "side_coffee", "side_parts"], "items": ["coffee", "servo"]}):
		return
	Story.new_game()
	# Dr. Osei: take the coffee quest in conversation, then hand the coffee over
	DialogueRunner.start("osei")
	await frames(2)
	var box := _box()
	check("a dialogue tree opens in the dialogue box", box != null)
	if box == null:
		return
	check("the quest offer shows while the quest is untaken", _choose(box, "I'll get you that coffee"))
	await frames(2)
	check("choosing it starts the quest and ends the talk", Story.is_active("side_coffee") and _box() == null)
	DialogueRunner.start("osei")
	await frames(2)
	box = _box()
	check("the coffee choice is hidden without a coffee", not _choose(box, "[Give coffee]"))
	box.close()
	await frames(2)
	Life.add_item("coffee")
	var aff := Life.affection_of("osei")
	DialogueRunner.start("osei")
	await frames(2)
	box = _box()
	var gave := _choose(box, "[Give coffee]")
	await frames(2)
	check("handing over the coffee takes it, completes the quest and pays affection",
		gave and not Life.has_item("coffee") and Story.quest_state("side_coffee") == "done" and Life.affection_of("osei") > aff)
	if _box():
		_box().close()
	await frames(2)
	# Tink: collect three servos, then hand them over in conversation
	DialogueRunner.start("tink")
	await frames(2)
	_choose(_box(), "I could bring you some servos")
	await frames(2)
	if _box():
		_box().close()
	for i in 3:
		Life.add_item("servo")
	check("three servo pickups advance the counted step", Story.quest_step("side_parts") == 1)
	Story.emit_event("talked", {"npc": "tink"})                 # walking up to her
	check("just talking to Tink doesn't finish Spare Parts", Story.is_active("side_parts"))
	DialogueRunner.start("tink")
	await frames(2)
	var handed := _choose(_box(), "Here are your servos")
	await frames(2)
	check("handing the servos over takes them and completes the quest", handed and not Life.has_item("servo") and Story.quest_state("side_parts") == "done")
	if _box():
		_box().close()
	await frames(2)
	# conditions and text fills
	check("dialogue conditions read money, flags, items and quests",
		DialogueRunner.check({"money": 1}) and not DialogueRunner.check({"money": 999999}) and DialogueRunner.check({"quest": ["side_parts", "done"]}))
	check("dialogue text fills in {money}", DialogueRunner.fill("{money}") == str(Life.money))
	# Director Hale, through the real NPC: the line follows the story, and the opening line is
	# chosen before the "talked" event moves the quest on
	Story.new_game()
	var hale := ForgeNPC.new()
	hale.npc_id = "director"
	add_child(hale)
	var visitor := Node3D.new()
	add_child(visitor)
	visitor.position = Vector3(0, 0, 2)
	check("first visit: the director's welcome, and the quest moves on",
		await _hear(hale, visitor) == "start" and Story.quest_step("main_01") == 1)
	check("before the job is done: the idle line", await _hear(hale, visitor) == "idle")
	Story.emit_event("job_taken", {"job": "calibration"})
	Story.emit_event("mission_complete", {"mission": "calibration", "job": "calibration"})
	check("after Calibration: the first debrief, and the quest completes",
		await _hear(hale, visitor) == "debrief1" and Story.quest_state("main_01") == "done")
	Story.emit_event("job_taken", {"job": "breach"})
	Story.emit_event("mission_complete", {"mission": "breach", "job": "breach"})
	check("after Containment Breach: the second debrief, and the quest completes",
		await _hear(hale, visitor) == "debrief2" and Story.quest_state("main_02") == "done")
	hale.queue_free()
	visitor.queue_free()


# ================================================================== life-sim

func _life() -> void:
	Life.reset()
	var n0: Dictionary = Life.needs.duplicate()
	Life.advance(60.0)
	check("an hour passes: needs decay at their rates (hunger %.1f -> %.1f)" % [n0.hunger, Life.needs.hunger],
		is_equal_approx(Life.needs.hunger, n0.hunger - 4.0) and is_equal_approx(Life.needs.energy, n0.energy - 3.0) and Life.hour() == 9)
	events.clear()
	Life.advance(16.0 * 60.0)
	check("midnight rolls over to day 2 and fires new_day", Life.day == 2 and _saw("new_day"))
	Life.minutes = 23.0 * 60.0
	Life.sleep()
	check("sleeping wakes you at 07:00 with full energy", Life.hour() == 7 and Life.needs.energy == 100.0 and Life.day == 3)
	check("night is 20:00 to 06:00", not Life.is_night())
	Life.money = 10
	check("you can't spend money you don't have", not Life.spend(50) and Life.money == 10)
	if not TestKit.lacks("food and drink", {"items": ["sandwich", "energy_drink"]}):
		Life.add_item("sandwich")
		var h: float = Life.needs.hunger
		check("eating a carried sandwich uses it and feeds you", Life.use_item("sandwich") and not Life.has_item("sandwich") and Life.needs.hunger > h)
		Life.apply_item("energy_drink")
		var b1 := Life.take_mission_buffs()
		var b2 := Life.take_mission_buffs()
		check("a one-mission buff applies to the next mission only", float(b1.get("gauge_mult", 1.0)) == 1.5 and not b2.has("gauge_mult"))
	Life.affection.clear()
	var tiers := []
	for a in [-5, 0, 30, 70]:
		Life.affection["tink"] = a
		tiers.append(Life.tier("tink"))
	check("relationship tiers: cold, acquaintance, friend, close", tiers == ["cold", "acquaintance", "friend", "close"])
	if TestKit.lacks("jobs", {"jobs": ["breach", "calibration"]}):
		return
	Story.flags.erase("orientation_done")
	var locked := not Life.job_available("breach")
	Story.set_flag("orientation_done", true)
	check("a job with requirements unlocks when they're met", locked and Life.job_available("breach"))
	Life.money = 0
	events.clear()
	Life.mission_finished({"success": true, "job": "calibration", "mission": "calibration"})
	check("finishing a job pays its reward and marks it done (money %d)" % Life.money,
		Life.money == int(Registry.job("calibration").get("reward", 0)) and Story.get_flag("job_done_calibration") == true and _saw("mission_complete"))


# ================================================================== shop

func _shop() -> void:
	if TestKit.lacks("the shop", {"shops": ["vending"]}):
		return
	Life.reset()
	events.clear()
	ShopUI.open("vending")
	await frames(3)
	var shop: ShopUI = null
	for c in get_tree().current_scene.get_children():
		if c is ShopUI:
			shop = c
	check("the shop opens", shop != null)
	if shop == null:
		return
	var buy: Button = null
	for btn in shop.find_children("*", "Button", true, false):
		if (btn as Button).text.begins_with("Buy 1") and buy == null:
			buy = btn
	var price := int(Registry.item(str(Registry.shops.vending.items[0])).get("price", 0))
	var m0 := Life.money
	if buy:
		buy.pressed.emit()
	await frames(2)
	check("buying takes the price and gives the item (money %d -> %d)" % [m0, Life.money],
		buy != null and Life.money == m0 - price and Life.has_item(str(Registry.shops.vending.items[0])) and _saw("bought"))
	shop.close()
	await frames(2)


# ================================================================== save / load

func _save_load() -> void:
	Story.new_game()
	Story.set_flag("test_flag", 7)
	Life.money = 1234
	Life.add_item("medkit", 2)
	Life.change_affection("bram", 33)
	Life.day = 4
	Story.save_game()
	Story.new_game()
	Life.money = 1
	var ok := Story.load_game()
	var first := str(Registry.manifest.get_script_constant_map().get("START_QUEST", ""))
	check("save and load bring back flags, quests, money, items, affection and the day",
		ok and int(Story.get_flag("test_flag", 0)) == 7 and (first == "" or Story.is_active(first)) and Life.money == 1234
		and Life.has_item("medkit", 2) and Life.affection_of("bram") == 33 and Life.day == 4)
	check("the test used its own save file, not the player's", Story.save_path == TEST_SAVE and FileAccess.file_exists(TEST_SAVE))


# ================================================================== missions

## A level with one of every objective type, one per stage, completed in order by acting on the
## world the way a player would (killing, talking, using, picking up, unlocking, destroying,
## hacking, holding, surviving, escorting, reaching the exit).
func _mission_level() -> LevelData:
	var d := LevelData.blank(22, 12, 1)
	for y in range(1, 11):
		for x in range(1, 21):
			d.set_ch(x, y, 0, ",")
	for y in range(1, 11):
		d.set_ch(11, y, 0, "#")
	d.set_ch(11, 5, 0, "1")                                  # red locked door in the wall
	d.set_ch(2, 5, 0, "S")
	d.set_ch(4, 9, 0, "L")
	d.set_ch(8, 9, 0, "?")
	d.set_opts(8, 9, 0, {"spot": "panel"})
	d.set_ch(6, 2, 0, "%")
	d.set_ch(14, 9, 0, "K")
	d.set_ch(17, 9, 0, "Z")
	d.set_ch(14, 2, 0, "H")
	d.set_opts(14, 2, 0, {"npc": "scientist"})
	d.set_ch(19, 5, 0, "X")
	return d


func _mission() -> void:
	var d := _mission_level()
	var types := ["exterminate", "talk", "interact", "collect", "unlock", "destroy", "hack", "hold", "survive", "escort", "reach"]
	var rows := []
	for i in types.size():
		rows.append({"type": types[i], "id": types[i], "stage": i})
	rows[1]["npc"] = "director"
	rows[2]["spot"] = "panel"
	rows[4]["color"] = "red"
	rows[6]["time"] = 1.0
	rows[6]["presence"] = false
	rows[7]["time"] = 1.0
	rows[8]["time"] = 1.0
	d.meta.merge({"name": "objective test", "id": "objtest", "mode": "mission", "fail_on_death": false, "objectives": rows,
		"radio": [{"on": "start", "lines": [["Control", "Radio check."]]}, {"on": "objective:destroy", "flag": "radio_saw_destroy"}]}, true)   # merge: cell opts live in meta
	var level := GridLevel.create(d)
	add_child(level)
	var p := ForgePlayer.new()
	p.setup(TestKit.hero(), null, false)
	p.position = LevelData.cell_center(2, 5, 0) + Vector3.UP * 0.05
	level.entities.add_child(p)
	await frames(3)
	p.max_hp = 1e6
	p.hp = 1e6
	var foe := Enemy.create(TestKit.enemy())
	foe.frozen = true
	level.entities.add_child(foe)
	foe.global_position = LevelData.cell_center(16, 6, 0)
	var subs := [0]
	Sfx.subtitle_requested.connect(func(_t: String, _s: float) -> void: subs[0] += 1)
	var dir := MissionDirector.new()
	add_child(dir)
	dir.setup(level, p)
	var done := [false]
	dir.mission_complete.connect(func() -> void: done[0] = true)
	dir.begin()
	await frames(2)
	check("mission radio plays its start lines", subs[0] > 0)
	var finished_in_order := true
	var heard := []
	# 0 exterminate
	Combat.apply(foe, {"amount": 9999.0, "point": foe.global_position + Vector3.UP})
	await _stage(dir, 1, heard)
	# 1 talk
	Story.emit_event("talked", {"npc": "director"})
	await _stage(dir, 2, heard)
	# 2 interact: use the spot like a player
	for n in level.entities.get_children():
		if n is InteractSpot:
			(n as InteractSpot).interact(p)
	await _stage(dir, 3, heard)
	# 3 collect: walk onto the collectible
	p.global_position = LevelData.cell_center(4, 9, 0) + Vector3.UP * 0.05
	await _stage(dir, 4, heard, 1.0)
	# 4 unlock: a red keycard carrier walks up to the red door
	p.keys["red"] = true
	p.global_position = LevelData.cell_center(11, 5, 0) + Vector3(-1.5, 0.05, 0)   # 1.5 m from the door
	await _stage(dir, 5, heard, 1.0)
	# 5 destroy
	for t in get_tree().get_nodes_in_group("destroy_target"):
		Combat.apply(t, {"amount": 99999.0, "point": (t as Node3D).global_position})
	await _stage(dir, 6, heard)
	# 6 hack: use the terminal, the upload runs
	for t in get_tree().get_nodes_in_group("terminal"):
		(t as Terminal).interact(p)
	await _stage(dir, 7, heard, 2.0)
	# 7 hold: stand in the zone
	p.global_position = LevelData.cell_center(17, 9, 0) + Vector3.UP * 0.05
	await _stage(dir, 8, heard, 2.0)
	# 8 survive
	await _stage(dir, 9, heard, 2.0)
	# 9 escort: free the researcher, bring them to the exit
	var npc: ForgeNPC = null
	for n in get_tree().get_nodes_in_group("escort"):
		npc = n
	if npc:
		npc.interact(p)
		await frames(2)
		npc.global_position = LevelData.cell_center(19, 5, 0) + Vector3(0.8, 0.05, 0)
	await _stage(dir, 10, heard, 1.0)
	# 10 reach the exit
	p.global_position = LevelData.cell_center(19, 5, 0) + Vector3.UP * 0.05
	for i in 60:
		await frames(1)
		if done[0]:
			break
	for i in heard.size():
		if not heard[i][1]:
			finished_in_order = false
			print("   mission: stage %d (%s) didn't complete" % [heard[i][0], types[heard[i][0]]])
	check("every objective type completes in order: " + ", ".join(types), finished_in_order and heard.size() == 10)
	check("finishing the last stage completes the mission", done[0] and dir.finished)
	check("radio entries fire on objective events (sets a flag)", Story.get_flag("radio_saw_destroy") == true)
	dir.queue_free()
	level.queue_free()
	await frames(3)


## Waits (up to `limit` s) for the director to reach `stage`, logging whether it did.
func _stage(dir: MissionDirector, stage: int, heard: Array, limit := 0.5) -> void:
	var t := 0.0
	while dir.stage < stage and t < limit + 1.0:
		await frames(6)
		t += 6.0 / 120.0
	heard.append([stage - 1, dir.stage >= stage])


## An escort who dies fails the mission with a reason.
func _mission_fail() -> void:
	var d := _mission_level()
	d.meta.merge({"name": "fail test", "mode": "mission", "fail_on_death": false, "objectives": [{"type": "escort"}]}, true)
	var level := GridLevel.create(d)
	add_child(level)
	var p := ForgePlayer.new()
	p.setup(TestKit.hero(), null, false)
	p.position = LevelData.cell_center(2, 5, 0) + Vector3.UP * 0.05
	level.entities.add_child(p)
	await frames(3)
	var dir := MissionDirector.new()
	add_child(dir)
	dir.setup(level, p)
	var why := [""]
	dir.mission_failed.connect(func(r: String) -> void: why[0] = r)
	dir.begin()
	await frames(2)
	for n in get_tree().get_nodes_in_group("escort"):
		Combat.apply(n, {"amount": 99999.0, "point": (n as Node3D).global_position})
	await frames(10)
	check("an escort's death fails the mission (\"%s\")" % why[0], why[0] != "" and dir.finished)
	dir.queue_free()
	level.queue_free()
	await frames(2)


## A level that's gone has let go of everything that outlives it. (One loose func on Story.notice put every
## quest line on screen once for each level played.)
func _leftovers() -> void:
	var before := _lasting()
	for i in 3:
		await _come_and_go(false)
	var after := _lasting()
	var kept := []
	for k: String in after:
		if after[k] > int(before.get(k, 0)):
			kept.append("%s +%d" % [k, after[k] - int(before.get(k, 0))])
	check("levels leave nothing listening behind (%s)" % ", ".join(kept), kept.is_empty())
	await _come_and_go(true)


## How many listen to each signal of the parts that stay for the whole game.
func _lasting() -> Dictionary:
	var out := {}
	for one: Node in [Game, Registry, Sfx, Story, Life, Net]:
		for s: Dictionary in one.get_signal_list():
			out["%s.%s" % [one.name, s.name]] = one.get_signal_connection_list(s.name).size()
	return out


func _come_and_go(look: bool) -> void:
	var d := _mission_level()
	d.meta.merge({"name": "come and go", "mode": "mission", "objectives": [{"type": "collect"}]}, true)
	var level := GridLevel.create(d)
	add_child(level)
	var p := ForgePlayer.new()
	p.setup(TestKit.hero(), null, false)
	p.position = LevelData.cell_center(2, 5, 0) + Vector3.UP * 0.05
	level.entities.add_child(p)
	var hud := HUD.new()
	hud.player = p
	add_child(hud)
	await frames(2)
	var dir := MissionDirector.new()
	add_child(dir)
	dir.setup(level, p)
	dir.begin()
	await frames(2)
	if look:
		for l in hud._toasts.get_children():
			l.free()
		Story.notice.emit("Once", UiKit.ACCENT)
		var lines := hud._toasts.get_children().map(func(l: Label) -> String: return l.text)
		check("a quest line shows once, however many levels came before (%d)" % lines.size(), lines == ["Once"])
		for i in 20:
			Story.notice.emit("Line %d" % i, UiKit.ACCENT)
		check("no more than %d at a time, the newest last" % HUD.MAX_TOASTS, hud._toasts.get_child_count() == HUD.MAX_TOASTS and (hud._toasts.get_child(-1) as Label).text == "Line 19")
	for n: Node in [dir, hud, level]:
		n.queue_free()
	await frames(3)


## Somebody who has been taken out of the game: whoever counts them or looks at them has to notice.
func _gone() -> void:
	var o := Objectives.Escort.new()
	var here := ForgeNPC.new()
	var gone := ForgeNPC.new()
	here.following = true
	o.npcs = [gone, here]
	gone.free()
	var said := Lang.open(o.progress_text())
	check("a survivor who's gone isn't counted, the others are (%s)" % said, said.contains("1/2"))
	here.free()
	var h := Hints.new()
	var p := ForgePlayer.new()
	var seen := Node3D.new()
	h.player = p
	p.focus = seen
	seen.free()
	check("nor does a prompt look at what isn't there any more", ["zipline", "hook", "behind", "body"].all(func(w: String) -> bool: return h._is(w) == false))
	h.free()
	p.free()
