class_name DialogueRunner
extends RefCounted
## Runs data-driven dialogue trees (Registry.dialogues) through the DialogueBox.
## A dialogue is {node_id: node}; it starts at "start". Node keys:
##   speaker, text, color, choices [{text, next, if, do}], next (auto-continue), do [actions], if
## Conditions ("if", every key must pass): flag, not_flag, quest [id, state], step [id, n],
##   money (>=), affection [npc, min], item, time ("day" | "night"), tier [npc, tier],
##   with (companion id: they've joined), without
## Actions ("do", list of arrays): [flag, k, v] [quest_start, id] [quest_advance, id]
##   [quest_complete, id] [money, n] [item, id, n] [take_item, id, n] [affection, npc, n]
##   [shop, id] [jobs, giver] [job, id] [sleep] [heal, n] [event, name, {data}] [buff, item]
##   [hint, text, do?] [join, companion] [leave, companion] [upgrades] [xp, n] [points, n] [cutscene, id] [goto, scene] [end]
## Text can use {name} {money} {time} {player}.


static func start(id: String, speaker: Node = null) -> void:
	var d: Dictionary = Registry.dialogues.get(id, {})
	if d.is_empty():
		push_warning("DialogueRunner: no dialogue %s" % id)
		return
	var box := DialogueBox.new()
	box.tree_data = d
	box.dialogue_id = id
	box.speaker_node = speaker
	var root := ModalPanel.scene_root()
	if root:
		root.add_child(box)


## What there is to hear of a dialogue when nobody can stop and answer (a mission with others, §16.4): the way through
## it that needs no choice, or the first one, as [[speaker, text]]. What its nodes do happens.
static func aloud(id: String) -> Array:
	var d: Dictionary = Registry.dialogues.get(id, {})
	var out := []
	var at := "start"
	for i in 12:
		var n: Dictionary = d.get(at, {})
		if n.is_empty() or not check(n.get("if", {})):
			break
		if str(n.get("text", "")) != "":
			out.append([str(n.get("speaker", "")), str(n.text)])
		run((n.get("do", []) as Array).filter(func(a: Array) -> bool: return str(a[0]) in ["flag", "event", "wire", "weather", "heal", "xp", "points"]))
		at = str(n.get("next", ""))
		for c: Dictionary in n.get("choices", []):
			if at == "" and check(c.get("if", {})):
				at = str(c.get("next", ""))
		if at == "" or at == "end":
			break
	return out


## A single line in the box, with a Continue button.
static func say(speaker: String, text: String) -> void:
	var box := DialogueBox.new()
	box.tree_data = {"start": {"speaker": speaker, "text": text}}
	var root := ModalPanel.scene_root()
	if root:
		root.add_child(box)


## Radio chatter / barks: a subtitle that doesn't stop the game (FPS missions).
static func radio(speaker: String, text: String, seconds := 0.0) -> void:
	if Cutscene.active():
		await Cutscene.current.finished      # its subtitles are the only ones on screen
	text = Lang.t(text)
	speaker = Lang.t(speaker)
	var t := seconds if seconds > 0.0 else clampf(text.length() * 0.06, 2.5, 7.0)
	Sfx.play("talk", -4.0)
	Sfx.subtitle_requested.emit(Lang.t("[%s] %s", [speaker, text]) if speaker != "" else text, t)


static func check(cond: Dictionary) -> bool:
	for k in cond:
		var v: Variant = cond[k]
		match k:
			"flag":
				if not Story.get_flag(str(v)):
					return false
			"not_flag":
				if Story.get_flag(str(v)):
					return false
			"quest":
				if Story.quest_state(str(v[0])) != str(v[1]):
					return false
			"step":
				if not Story.is_active(str(v[0])) or Story.quest_step(str(v[0])) != int(v[1]):
					return false
			"money":
				if Life.money < int(v):
					return false
			"affection":
				if Life.affection_of(str(v[0])) < int(v[1]):
					return false
			"tier":
				if Life.tier(str(v[0])) != str(v[1]):
					return false
			"item":
				if not Life.has_item(str(v)):
					return false
			"with":
				if not Party.has(str(v)):
					return false
			"without":
				if Party.has(str(v)):
					return false
			"time":
				if (v == "night") != Life.is_night():
					return false
	return true


## Runs actions. Returns false if one of them ends the conversation.
static func run(actions: Array) -> bool:
	var keep := true
	for a in actions:
		var act: Array = a
		match str(act[0]):
			"flag": Story.set_flag(str(act[1]), act[2] if act.size() > 2 else true)
			"quest_start": Story.start_quest(str(act[1]))
			"quest_advance": Story.advance(str(act[1]))
			"quest_complete": Story.complete(str(act[1]))
			"money":
				if int(act[1]) < 0:
					Life.spend(-int(act[1]))
				else:
					Life.add_money(int(act[1]))
			"item": Life.add_item(str(act[1]), int(act[2]) if act.size() > 2 else 1)
			"take_item": Life.remove_item(str(act[1]), int(act[2]) if act.size() > 2 else 1)
			"affection": Life.change_affection(str(act[1]), int(act[2]))
			"shop":
				ShopUI.open(str(act[1]))
				keep = false
			"jobs":
				JobBoardUI.open(str(act[1]) if act.size() > 1 else "")
				keep = false
			"job":
				Life.take_job(str(act[1]))
				keep = false
			"upgrades":
				UpgradesUI.open()
				keep = false
			"xp": Progress.add_xp(Game.runner, int(act[1]))
			"points": Progress.add_points(Game.runner, int(act[1]))
			"hint":
				if Hints.current:
					Hints.current.tell({"text": str(act[1]), "do": act[2] if act.size() > 2 else "", "again": true})
			"join": Party.recruit(str(act[1]))
			"leave": Party.dismiss(str(act[1]))
			"sleep": Life.sleep()
			"heal":
				for p in (Engine.get_main_loop() as SceneTree).get_nodes_in_group("player"):
					if p.has_method("heal"):
						p.heal(float(act[1]))
			"event": Story.emit_event(str(act[1]), act[2] if act.size() > 2 else {})
			"wire": Life.do_action("wire:" + str(act[1]))      # ["wire", "gate"], or "!gate" for off (§10.11)
			"weather": Life.do_action("weather:" + str(act[1]))      # ["weather", "storm"] (§10.14)
			"buff": Life.apply_item(str(act[1]))
			"cutscene":
				Cutscene.play(str(act[1]))      # it starts once the box has closed
				keep = false
			"goto":
				Game.goto(str(act[1]))
				keep = false
			"end": keep = false
	return keep


static func fill(text: String) -> String:
	return Keys.fill(text).format({"money": Life.money, "time": Life.time_string(), "player": Game.settings.player_name,
		"name": Lang.t(Registry.character(Game.runner).get("name", ""))})
