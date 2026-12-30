class_name EditorCatalog
extends RefCounted
## Builds the editor palette from the engine's core characters and the game registries, so new
## enemies, weapons, props and NPCs appear without editor changes (BERT-FORGE §11.2).
## Each entry: {id, label, cat, sub, kind ("cell" | "prop" | "light" | "hook" | "watch" | "mark" | "zone" | "room"), char, opts, model, color,
## desc, glyph}. model: {type: "terrain" | "character" | "vox" | "live" (what the game itself builds for that
## character) | "marker", path, rig, size, char, opts}.

const CATEGORY_ORDER := ["Rooms", "Terrain", "Gameplay", "Enemies", "Weapons & pickups", "Props on grid", "Decor (free placed)", "Lights", "NPCs", "Areas & zones", "Cutscene marks"]
const SUB_ORDER := {
	"Terrain": ["Structure", "Openings", "Vertical", "Platforms & pits", "Ropes & hooks", "Water", "Destructible"],
	"Gameplay": ["Spawns", "Objectives", "Switches", "Guards", "Logic"],
	"Weapons & pickups": ["Weapons", "Health & armour", "Ammo", "Hazards"],
	"Lights": ["Fixtures", "Free lights"],
}
const LIGHT_PRESETS := {"Warm white": [1.0, 0.9, 0.75], "Cool white": [0.85, 0.92, 1.0], "Cyan neon": [0.24, 0.88, 1.0],
	"Magenta neon": [1.0, 0.31, 0.64], "Alarm red": [1.0, 0.2, 0.15], "Toxic green": [0.4, 1.0, 0.35]}

static var _cache: Array = []


## Core characters whose rotation matters (spawns face their arrow, NPCs, terminals, dummies).
## Entries carry "facing": true; the editor draws a facing arrow for them.
const FACING_CORE := "SRBWPNH%T"


static func entries() -> Array:
	if not _cache.is_empty():
		return _cache
	var out: Array = []
	# --- saved rooms
	for path in LevelPiece.rooms():
		out.append(_room(path))
	# --- core characters
	for c: String in LevelData.CORE:
		if c in [Hazards.CHAR, Switch.CHAR, MovingPlatform.CHAR, Zipline.CHAR]:
			continue
		var d: Dictionary = LevelData.CORE[c]
		var cat: String = d.group
		var sub: String = d.sub
		if cat == "Pickups & hazards":
			cat = "Weapons & pickups"
		var model := {"type": "terrain", "char": c}
		if cat != "Terrain":
			model = _marker_model(c)
		out.append({"id": "core:" + c, "label": d.name, "cat": cat, "sub": sub, "kind": "cell", "char": c,
			"opts": {}, "model": model, "color": d.color, "glyph": c, "desc": _core_desc(c), "facing": FACING_CORE.contains(c)})
		if c == "D":
			out.append({"id": "door:gate", "label": "Gate", "cat": cat, "sub": sub, "kind": "cell", "char": c, "opts": {"door": "gate"}, "model": {"type": "terrain", "char": c, "opts": {"door": "gate"}},
				"color": d.color, "glyph": c, "desc": "Bars that lift. You can see and shoot through it. Connect it to a switch (select it, N) and only that opens it."})
		elif c == RoyaleGame.SPOT:
			for k: String in RoyaleGame.KINDS:
				out.append({"id": "loot:" + k, "label": d.name + ", " + k, "cat": cat, "sub": sub, "kind": "cell", "char": c, "opts": {"loot": k}, "model": model, "color": d.color, "glyph": c, "desc": RoyaleGame.KINDS[k]})
	# --- switches and platforms: one cell char each, the variant in opts
	for k: String in Switch.KINDS:
		var sw: Dictionary = Switch.KINDS[k]
		out.append({"id": "switch:" + k, "label": sw.name, "cat": "Gameplay", "sub": "Switches", "kind": "cell", "char": Switch.CHAR, "opts": {"switch": k}, "fallback": k == "lever",
			"model": {"type": "live", "char": Switch.CHAR, "opts": {"switch": k}}, "color": sw.color, "glyph": Switch.CHAR, "facing": k != "plate",
			"desc": sw.desc + " Select it and press N to connect it to doors, platforms, lights, traps..."})
	for k: String in MovingPlatform.KINDS:
		var pf: Dictionary = MovingPlatform.KINDS[k]
		out.append({"id": "platform:" + k, "label": pf.name, "cat": "Terrain", "sub": "Platforms & pits", "kind": "cell", "char": MovingPlatform.CHAR, "opts": {"platform": k}, "fallback": k == "moving",
			"model": {"type": "live", "char": MovingPlatform.CHAR, "opts": {"platform": k}}, "color": pf.color, "glyph": MovingPlatform.CHAR, "desc": pf.desc})
	# --- ziplines are cells, grapple points hang wherever you like
	for both: bool in [false, true]:
		out.append({"id": "zipline:both" if both else "zipline", "label": "Zipline, both ways" if both else "Zipline", "cat": "Terrain", "sub": "Ropes & hooks", "kind": "cell", "char": Zipline.CHAR,
			"opts": {"both": true} if both else {}, "model": {"type": "live", "char": Zipline.CHAR, "opts": {"to": [1.6, 0.0, -0.7 if not both else 0.0], "both": both}}, "color": LevelData.CORE[Zipline.CHAR].color, "glyph": Zipline.CHAR,
			"desc": "A cable to ride%s. Put it where it starts, then select it, press T and click where it ends, on another storey too." % (", there and back" if both else "")})
	for k: String in GrapplePoint.KINDS:
		var gp: Dictionary = GrapplePoint.KINDS[k]
		out.append({"id": "hook:" + k, "label": gp.name, "cat": "Terrain", "sub": "Ropes & hooks", "kind": "hook", "hook": k, "model": {"type": "hook", "hook": k}, "color": gp.color, "glyph": "",
			"desc": gp.desc})
	# --- what helps the guards of a level for sneaking
	for w: Dictionary in WatchCamera.palette():
		out.append({"id": w.id, "label": w.label, "cat": "Gameplay", "sub": "Guards", "kind": "watch", "row": w.row, "high": w.high, "model": {"type": "watch", "row": w.row}, "color": w.color, "glyph": "", "desc": w.desc})
	# --- flags, and what points buy in a game of waves
	for w: Dictionary in Stands.palette():
		out.append({"id": w.id, "label": w.label, "cat": "Gameplay", "sub": w.sub, "kind": "stand", "row": w.row, "model": {"type": "stand", "row": w.row}, "color": w.color, "glyph": "", "desc": w.desc})
	# --- enemies, sorted by group then hp
	var en_ids: Array = Registry.enemies.keys()
	en_ids.sort_custom(func(a: String, b: String) -> bool: return float(Registry.enemies[a].get("hp", 0)) < float(Registry.enemies[b].get("hp", 0)))
	var default_enemy_char: String = Registry.enemy_for.keys()[0] if not Registry.enemy_for.is_empty() else "e"
	for id: String in en_ids:
		var e: Dictionary = Registry.enemies[id]
		var ch := Registry.char_for("enemy", id)
		var opts := {}
		if ch == "":
			ch = default_enemy_char
			opts = {"role": id}
		var w: Dictionary = Registry.weapon(e.get("weapon", ""))
		var model := {"type": "character", "kind": "enemies", "body": e.get("model", id), "rig": e.get("rig", ""), "tint": e.get("tint", ""), "scale": e.get("scale", 1.0)}
		if bool(e.get("turret", false)):
			model = {"type": "vox", "path": Registry.vox("props", e.get("model", id)), "size": 0.05}
		out.append({"id": "enemy:" + id, "label": e.get("name", id), "cat": "Enemies", "sub": e.get("group", "Other"),
			"kind": "cell", "char": ch, "opts": opts, "model": model, "color": "#ff6060", "glyph": ch, "facing": true,
			"desc": "HP %d · speed %.1f · %s%s%s" % [int(e.get("hp", 0)), float(e.get("speed", 0)), w.get("name", e.get("weapon", "")),
				" · boss" if e.get("boss", false) else "", " · " + str(e.get("material", "")) if e.has("material") else ""]})
	# --- weapon pickups, by wheel slot
	var pk: Array = Registry.pickup_for.keys()
	pk.sort_custom(func(a: String, b: String) -> bool: return int(Registry.weapon(Registry.pickup_for[a]).get("slot", 0)) < int(Registry.weapon(Registry.pickup_for[b]).get("slot", 0)))
	for ch: String in pk:
		var id: String = Registry.pickup_for[ch]
		var w: Dictionary = Registry.weapon(id)
		if w.is_empty():
			continue
		var desc := "%s · " % str(w.get("type", "")).capitalize()
		if w.get("type", "") != "melee":
			desc += "%d dmg%s · %.2fs · mag %d %s" % [int(w.get("damage", 0)), (" x%d" % int(w.pellets)) if int(w.get("pellets", 1)) > 1 else "", float(w.get("rate", 0)), int(w.get("mag", 0)), w.get("ammo", "")]
		else:
			desc += "%d-hit combo%s" % [(w.get("combo", []) as Array).size(), " · charge" if w.has("charge") else ""]
		out.append({"id": "pickup:" + id, "label": w.get("name", id), "cat": "Weapons & pickups", "sub": "Weapons",
			"kind": "cell", "char": ch, "opts": {}, "model": {"type": "live", "char": ch},
			"color": "#d0e0ff", "glyph": ch, "desc": desc})
	# --- hazards: one cell char, the variant in opts
	for hk: String in Hazards.KINDS:
		var hz: Dictionary = Hazards.KINDS[hk]
		out.append({"id": "hazard:" + hk, "label": hz.name, "cat": "Weapons & pickups", "sub": "Hazards", "kind": "cell",
			"char": Hazards.CHAR, "opts": {"hazard": hk}, "model": {"type": "live", "char": Hazards.CHAR, "opts": {"hazard": hk}}, "color": hz.color, "glyph": "!", "desc": hz.desc, "facing": true})
	# --- props on the grid
	for ch: String in Registry.prop_for:
		var id: String = Registry.prop_for[ch]
		var p: Dictionary = Registry.prop(id)
		out.append({"id": "gridprop:" + id, "label": p.get("name", id), "cat": "Props on grid", "sub": p.get("group", "Other"),
			"kind": "cell", "char": ch, "opts": {}, "model": {"type": "vox", "path": Registry.vox("props", p.get("model", id)), "size": float(p.get("size", 0.05))},
			"color": p.get("color", "#a0a0a0"), "glyph": ch, "desc": _prop_desc(p) + " · one per cell", "facing": true})
	# --- free decor, by the game's group order
	var groups: Array = Registry.decor_groups.duplicate()
	var pids: Array = Registry.props.keys()
	pids.sort_custom(func(a: String, b: String) -> bool: return str(Registry.props[a].get("name", a)) < str(Registry.props[b].get("name", b)))
	for id: String in pids:
		var p: Dictionary = Registry.props[id]
		var g: String = p.get("group", "Other")
		if not groups.has(g):
			g = "Other"
		out.append({"id": "prop:" + id, "label": p.get("name", id), "cat": "Decor (free placed)", "sub": g,
			"kind": "prop", "prop": id, "model": {"type": "vehicle", "vehicle": id} if p.has("vehicle") else {"type": "vox", "path": Registry.vox("props", p.get("model", id)), "size": float(p.get("size", 0.05))},
			"color": p.get("color", "#a0a0a0"), "glyph": "", "desc": "Something to drive. It needs open ground, and doors are too narrow for it." if p.has("vehicle") else _prop_desc(p), "facing": true})
	# --- free lights
	for n: String in LIGHT_PRESETS:
		var col: Array = LIGHT_PRESETS[n]
		out.append({"id": "light:" + n, "label": n, "cat": "Lights", "sub": "Free lights", "kind": "light", "light": col,
			"model": {"type": "marker", "glyph": "*"}, "color": Color(col[0], col[1], col[2]).to_html(false), "glyph": "*",
			"desc": "A free-placed point light (sidecar). Height with [ and ]."})
	# --- NPCs
	for id: String in Registry.npcs:
		var n: Dictionary = Registry.npcs[id]
		if not n.has("model"):
			continue
		var model := {"type": "character", "kind": "characters", "body": n.model, "rig": n.get("rig", ""), "tint": n.get("tint", "")}
		out.append({"id": "npc:" + id, "label": n.get("name", id), "cat": "NPCs", "sub": "Talkers", "kind": "cell", "char": "N",
			"opts": {"npc": id}, "model": model, "color": n.get("color", "#ffd0f0"), "glyph": "N", "facing": true,
			"desc": "Dialogue: %s" % n.get("dialogue", "-")})
		out.append({"id": "escort:" + id, "label": "%s (escort)" % n.get("name", id), "cat": "NPCs", "sub": "Escorts / hostages", "kind": "cell", "char": "H",
			"opts": {"npc": id}, "model": model, "color": n.get("color", "#ffd0f0"), "glyph": "H", "facing": true,
			"desc": "Follows the player once freed; must reach the exit."})
	# --- areas and music zones
	out.append({"id": "zone:areas", "label": "Area", "cat": "Areas & zones", "sub": "Zones", "kind": "zone", "table": "areas",
		"model": {"type": "marker", "glyph": "A"}, "color": "#7dff8a", "glyph": "A",
		"desc": "A named part of the level. Enemies in it wait until the player arrives, the first visit saves a checkpoint, and its doors can lock until the fight is won."})
	out.append({"id": "zone:music_zones", "label": "Music zone", "cat": "Areas & zones", "sub": "Zones", "kind": "zone", "table": "music_zones",
		"model": {"type": "marker", "glyph": "M"}, "color": "#d48cff", "glyph": "M", "desc": "Plays its own track while the player is inside."})
	# --- cutscene marks
	out.append({"id": "mark:actor", "label": "Actor mark", "cat": "Cutscene marks", "sub": "Marks", "kind": "mark", "mark": "actor",
		"model": {"type": "mark", "mark": "actor"}, "color": "#ffb84f", "glyph": "A", "facing": true,
		"desc": "A named spot for a cutscene: actors walk to it or appear on it, facing its arrow."})
	out.append({"id": "mark:camera", "label": "Camera mark", "cat": "Cutscene marks", "sub": "Marks", "kind": "mark", "mark": "camera",
		"model": {"type": "mark", "mark": "camera"}, "color": "#4fd0ff", "glyph": "C", "facing": true,
		"desc": "A named camera for a cutscene. Select it and press Look through to fly it into place."})
	_cache = out
	return out


static func clear_cache() -> void:
	_cache.clear()


## A saved room (§11.4). Its sidecar says what it's called, which folder of the palette it's in and what it's for.
static func _room(path: String) -> Dictionary:
	var said: Variant = JSON.parse_string(FileAccess.get_file_as_string(LevelData.sidecar_path(path))) if FileAccess.file_exists(LevelData.sidecar_path(path)) else {}
	var meta: Dictionary = said if said is Dictionary else {}
	var file := path.get_file().get_basename()
	return {"id": "room:" + ("own/" if path.begins_with(LevelPiece.OWN) else "") + file, "label": str(meta.get("name", file.capitalize())), "cat": "Rooms",
		"sub": str(meta.get("group", "Saved rooms")), "kind": "room", "model": {"type": "room", "path": path}, "color": "#8fe0ff", "glyph": "",
		"desc": str(meta.get("about", "")), "meta": meta}


static func _marker_model(c: String) -> Dictionary:
	match c:
		"x": return {"type": "vox", "path": Registry.vox("props", "explosive_barrel"), "size": 0.05}
		"%": return {"type": "vox", "path": Registry.vox("props", "terminal"), "size": 0.05}
		"K": return {"type": "vox", "path": Registry.vox("props", "reactor_core"), "size": 0.05}
		"T": return {"type": "vox", "path": Registry.vox("props", "training_dummy"), "size": 0.05}
		"S", "R", "B":
			var ch: String = Registry.character_order[0] if not Registry.character_order.is_empty() else ""
			var p: Dictionary = Registry.character(ch)
			return {"type": "character", "kind": "characters", "body": p.get("body", ch), "rig": p.get("rig", ""), "tint": {"R": "#ff8080", "B": "#80a0ff"}.get(c, "")}
		"h", "+", "a", "s", "*", "c", "!", "@", "$", "L", "l":
			return {"type": "live", "char": c}
	return {"type": "marker", "glyph": c}


static func _prop_desc(p: Dictionary) -> String:
	var bits := []
	bits.append("collides" if bool(p.get("collide", true)) else "no collision")
	if float(p.get("hp", 0)) > 0.0:
		bits.append("breakable (%d hp)" % int(p.hp))
	if bool(p.get("cover", false)):
		bits.append("cover")
	if p.has("light"):
		bits.append("light")
	if p.has("interact"):
		bits.append("interact: " + str(p.interact.get("action", p.interact.get("prompt", ""))))
	return ", ".join(bits)


static func _core_desc(c: String) -> String:
	match c:
		"#": return "3 m wall, full storey height (4.5 m)."
		".": return "Floor with a ceiling over it."
		",": return "Open-air floor: sky above, rooftop yard upstairs."
		"~": return "No floor. Upper storeys start as open air."
		"=": return "Waist-high cover (1.1 m). Z / X turns it."
		"`": return "A pit: no floor, and a long way down. Whoever falls in is back where they last stood well, a little the worse for it (sidecar \"falls\"). For the lowest storey; further up it's a hole into the one below."
		"_": return "No floor: the hole above a ramp (ramp brushes add it for you)."
		">", "<", "V", "^": return "Ramp up one storey over two cells. Places both halves, the holes above and the landing."
		"D": return "Door. Swing or slide (cell options). Kick it open with Jump."
		"1", "2", "3": return "Locked door: opens for a carrier of the matching keycard, or from a terminal."
		"(", "[", "{": return "Window. Glass breaks; low sills can be hurdled."
		"&": return "Looks like a wall; explosives and heavy hits break it."
		"S": return "Player start (mission / hub) or free-for-all spawn (arena). Cell options: runner."
		"R", "B": return "Team spawn for team arena modes."
		"W": return "Reinforcement wave spawn (waves table in Objectives)."
		"P": return "Response squad / boss spawn."
		"X": return "Exit: the 'reach' objective and escorts' destination. Options: dx, dz (metres off the middle of the cell)."
		";": return "Trigger volume: fires trigger:<id> for radio dialogue and quests; can play a cutscene or switch the music."
		"?": return "E-to-interact spot: prompt, dialogue or action (sleep, eat:<item>, shop:<id>, job_board, save, cutscene:<id>)."
		"N": return "NPC (pick one in the NPCs category)."
		"H": return "Escort / hostage (pick one in the NPCs category)."
		"%": return "Terminal: hack / defend objectives, can unlock a keycard colour."
		"K": return "Destroy target with health (destroy objective). Options: hp, tag."
		"Z": return "Hold / defend zone. Options: zone id, w, d (cells), dx, dz (metres off the middle of the cell)."
		"L": return "Collectible (collect objective)."
		"!", "@", "$": return "Keycard."
		"T": return "Training dummy: shows damage numbers."
		"J": return "Jump pad. Option: power."
		"E": return "Elevator: a car, and doors on every storey of the column. Z / X picks the side they're on; cell options lock a floor or pass it by."
		"O": return "In a battle royale something to find lies here, another thing every time: a gun with rounds for it, armour, health. Nothing in other modes."
		"l": return "Hanging light. Options: color, energy, range."
		"x": return "Explosive barrel: chain reactions."
	return ""


static func by_id(id: String) -> Dictionary:
	for e: Dictionary in entries():
		if e.id == id:
			return e
	return {}


## The palette entry that best describes what's in a cell (for the eyedropper and inspector).
static func for_cell(c: String, opts: Dictionary) -> Dictionary:
	var best := {}
	for e: Dictionary in entries():
		if e.get("kind", "") != "cell" or e.get("char", "") != c:
			continue
		var eo: Dictionary = e.get("opts", {})
		var ok := true
		for k in eo:
			if str(opts.get(k, "")) != str(eo[k]) and not (e.get("fallback", false) == true and not opts.has(k)):
				ok = false
		if ok and (best.is_empty() or eo.size() > (best.get("opts", {}) as Dictionary).size()):
			best = e
	return best
