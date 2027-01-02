class_name LevelValidator
extends RefCounted
## Checks a level before save and playtest (BERT-FORGE §11.2): missing start, unreachable exit,
## ramps without holes, keycards without doors, unknown characters, objective requirements,
## arena spawns. A saved room (§11.4) needs none of that, only cells that make sense. Returns [{level: "error" | "warn", text, cell}].


## The directions a player gets (Wayfinder): can the game tell them where this is?
static func _check_place(d: LevelData, o: Dictionary, t: String) -> Array:
	var out: Array = []
	var id := str(o.get("id", t))
	var none := Vector3i(-1, -1, -1)
	if d.meta.get("guide", true) == false:
		return out
	if t == "event" and not str(o.get("event", "")) in ["trigger", "elevator", "npc_freed"] and not (o.has("at") or o.has("area") or o.has("guide")):
		out.append(_w("Nobody can tell the player where it is: objective '%s'. Give it \"at\": [x, y, storey], \"area\": id or \"guide\": \"none\"." % id, none))
	if o.has("at"):
		var c: Array = o.at if o.at is Array else []
		if c.size() < 2 or not d.inside(int(c[0]), int(c[1]), int(c[2]) if c.size() > 2 else 0):
			out.append(_w("Objective '%s': \"at\" is [x, y, storey] of a cell in the level." % id, none))
	if o.has("area") and not (d.meta.get("areas", []) as Array).any(func(a: Dictionary) -> bool: return str(a.get("id", "")) == str(o.area)):
		out.append(_w("Objective '%s' is in area '%s', which isn't in the areas table." % [id, o.area], none))
	if o.has("guide") and not str(o.guide) in ["exact", "none"]:
		out.append(_w("Objective '%s': \"guide\" is \"exact\" or \"none\"." % id, none))
	return out


static func check(d: LevelData) -> Array:
	var out: Array = []
	if not str(d.meta.get("map", "seen")) in ["seen", "whole", "off"]:
		out.append(_w("\"map\" is \"seen\", \"whole\" or \"off\".", Vector3i(-1, -1, -1)))
	for t: String in Land.problems(d) + DriveMap.problems(d):
		out.append(_w(t, Vector3i(-1, -1, -1)))
	var mode := d.mode()
	var starts := d.find_all("S")
	if not mode in ["arena", "room"] and starts.is_empty():
		out.append(_e("No player start (S).", Vector3i(-1, -1, -1)))
	if mode == "arena":
		var teams := d.find_all("R").size() > 0 and d.find_all("B").size() > 0
		if starts.size() < 2 and not teams:
			out.append(_e("An arena needs at least two spawns (S), or red and blue team spawns (R / B).", Vector3i(-1, -1, -1)))
		if d.find_all("R").size() != d.find_all("B").size():
			out.append(_w("Red and blue have different numbers of team spawns.", Vector3i(-1, -1, -1)))
	# unknown characters
	for f in d.floors():
		for y in d.height:
			for x in d.width:
				var c := d.ch(x, y, f)
				if not LevelData.CORE.has(c) and Registry.level_char(c).is_empty():
					out.append(_e("Unknown character '%s'." % c, Vector3i(x, y, f)))
				if LevelData.is_ramp(c):
					_check_ramp(d, x, y, f, c, out)
				if c == "|" and (f == 0 or d.ch(x, y, f - 1) != "|"):
					var wrong := Ladder.new(d, Vector3i(x, y, f)).problem(d)
					if wrong != "":
						out.append(_e(wrong, Vector3i(x, y, f)))
				if c == "/" and f > 0 and d.ch(x, y, f - 1) != "/" and d.ch(x, y, f - 1) != "#":
					out.append(_w("Deep water hangs %.1f m into the room below: put walls (#) under it, or more water." % WaterMap.DEEP, Vector3i(x, y, f)))
				if c == "E":
					_check_elevator(d, x, y, f, out)
				if c == Hazards.CHAR and not Hazards.KINDS.has(str(d.opts(x, y, f).get("hazard", "oil"))):
					out.append(_e("Unknown hazard '%s'." % d.opts(x, y, f).get("hazard", ""), Vector3i(x, y, f)))
	_check_water(d, out)
	# keycards and locked doors
	for k in [["1", "!", "red"], ["2", "@", "blue"], ["3", "$", "gold"]]:
		var doors := d.find_all(k[0]) + d.find_all("E").filter(func(c: Vector3i) -> bool: return str(d.opts(c.x, c.y, c.z).get("lock", "")) == k[2])
		var cards := d.find_all(k[1])
		if mode == "room":
			continue                     # the other half is somewhere in the level it's put in
		if not cards.is_empty() and doors.is_empty():
			out.append(_w("A %s keycard but no %s door." % [k[2], k[2]], cards[0]))
		if not doors.is_empty() and cards.is_empty() and not _terminal_unlocks(d, k[2]):
			out.append(_w("A %s door but no %s keycard (or terminal that unlocks it)." % [k[2], k[2]], doors[0]))
	# reachability on the walk graph (approximate: ignores locked doors; of the jumps it knows those over pits and to platforms)
	if not starts.is_empty():
		var reach := _flood(d, starts[0])
		for ex in d.find_all("X"):
			if not reach.has(ex):
				out.append(_w("The exit can't be reached on foot from the start.", ex))
		for h in d.find_all("H"):
			if not reach.has(h):
				out.append(_w("An escort can't be reached from the start.", h))
	# objectives
	for o: Dictionary in d.meta.get("objectives", []):
		var t: String = o.get("type", "")
		var need := {"escort": "H", "destroy": "K", "defend": "%", "hack": "%", "hold": "Z", "reach": "X", "collect": "L"}
		if need.has(t) and d.find_all(need[t]).is_empty() and not (t == "reach" and o.has("trigger")) and not (t == "collect" and o.has("count")):
			out.append(_e("Objective '%s' (%s) needs a '%s' cell." % [o.get("id", t), t, need[t]], Vector3i(-1, -1, -1)))
		if not Objectives.TYPES.has(t) and not o.has("script"):
			out.append(_e("Unknown objective type '%s'." % t, Vector3i(-1, -1, -1)))
		out.append_array(_check_place(d, o, t))
		for w in o.get("waves", []):
			if not d.meta.get("waves", {}).has(w):
				out.append(_w("Objective '%s' uses wave '%s', which isn't in the waves table." % [o.get("id", t), w], Vector3i(-1, -1, -1)))
	if not d.meta.get("waves", {}).is_empty() and d.find_all("W").is_empty() and d.find_all("P").is_empty():
		out.append(_w("Waves are defined but there are no wave spawns (W).", Vector3i(-1, -1, -1)))
	for r: Dictionary in d.meta.get("radio", []):
		var on: String = r.get("on", "")
		if on.begins_with("trigger:"):
			var tid := on.substr(8)
			var found := false
			for k in d.meta.get("opts", {}):
				if str(d.meta.opts[k].get("trigger", "")) == tid:
					found = true
			for z: Dictionary in (d.meta.get("space", {}) as Dictionary).get("zones", []):
				if str(z.get("trigger", "")) == tid:
					found = true
			if not found:
				out.append(_w("Radio line listens for trigger '%s' but no trigger cell has that id." % tid, Vector3i(-1, -1, -1)))
	for h: Dictionary in Hints.of_level(d):
		var bad := Hints.problem(h)
		if bad != "":
			out.append(_w("The prompt '%s': %s." % [str(h.get("text", "")).left(40), bad], LevelData.parse_key(str(h.id).get_slice("@", 1)) if str(h.id).contains("@") else Vector3i(-1, -1, -1)))
	if d.meta.get("companions") is Array:
		for c: Variant in d.meta.companions:
			for id: String in (c if c is Array else [c]):
				if Registry.companion(id).is_empty():
					out.append(_w("Nobody called '%s' in the companions table." % id, Vector3i(-1, -1, -1)))
	_check_doors(d, out)
	_check_areas(d, out)
	_check_cutscenes(d, out)
	_check_wires(d, out)
	_check_platforms(d, out)
	_check_ropes(d, out)
	_check_guards(d, out)
	_check_games(d, out)
	_check_sky(d, out)
	_check_music(d, out)
	return out


## A locker right behind a door, and nobody gets through it.
static func _check_doors(d: LevelData, out: Array) -> void:
	var things := GridLevel.furniture(d)
	for c: String in ["D", "1", "2", "3"]:
		for at in d.find_all(c):
			for s: Vector2i in LevelData.SIDES.values():
				var n := Vector3i(at.x + s.x, at.y + s.y, at.z)
				if d.inside(n.x, n.y, n.z) and (things.has(d.ch(n.x, n.y, n.z)) or things.has(n)) and not LevelData.is_solid(d.ch(at.x - s.x, at.y - s.y, at.z)):
					out.append(_w("Something stands right in front of this door. It's hard to get past.", n))


## Music that isn't there would only be silence (§13.2).
static func _check_music(d: LevelData, out: Array) -> void:
	var named := [d.meta.get("music", ""), d.meta.get("combat_music", "")]
	if not WaveGame.row_in(d).is_empty():
		named.append_array((WaveGame.rules_of(WaveGame.row_in(d)).get("music", {}) as Dictionary).values())
	for z: Dictionary in d.meta.get("music_zones", []):
		named.append(z.get("track", ""))
	for k: Variant in (d.meta.get("opts", {}) as Dictionary).values():
		if k is Dictionary:
			named.append((k as Dictionary).get("music", ""))
	var known := EditorZones.tracks()
	for t: Variant in named:
		var track := str(t)
		if track == "" or known.has(track) or track.begins_with("res://") and ResourceLoader.exists(track) or track.begins_with("list:") and not Sfx.music_list(track.substr(5)).is_empty():
			continue
		out.append(_w("There's no music called '%s'." % track, Vector3i(-1, -1, -1)))


## Weather nobody has heard of, and cold with nowhere to get warm (§10.14, §7.15).
static func _check_sky(d: LevelData, out: Array) -> void:
	const NOWHERE := Vector3i(-1, -1, -1)
	for c in d.find_all("L"):
		var gives := str(d.opts(c.x, c.y, c.z).get("give", ""))
		if gives != "" and Registry.item(gives).is_empty():
			out.append(_w("There's no item called '%s' to find here." % gives, c))
	var kinds := Weather.rows()
	var named := []
	var sky := Weather.of(d)
	named.append(sky.get("kind", "clear"))
	named.append(sky.get("start", "clear"))
	named.append_array(sky.get("cycle", []) if sky.get("cycle", []) is Array else [])
	named.append_array((sky.get("when", {}) as Dictionary).values())
	for a: Dictionary in d.meta.get("areas", []):
		named.append(a.get("weather", "clear"))
	for k: Variant in named:
		if str(k) != "" and not kinds.has(str(k)):
			out.append(_w("There's no weather called '%s'. There is: %s." % [k, ", ".join(kinds.keys())], NOWHERE))
	if not Survival.wanted(d):
		return
	var rules := Survival.rules_of(d)
	if d.meta.get("survival") is Dictionary:
		for k: String in d.meta.survival:
			if not Survival.RULES.has(k):
				out.append(_w("There's no rule '%s' for cold, hunger and thirst. There are: %s." % [k, ", ".join(Survival.RULES.keys())], NOWHERE))
	var coldest := float(sky.get("degrees", Weather.OUTSIDE))
	for k: Variant in named:
		coldest = minf(coldest, float(sky.get("degrees", Weather.OUTSIDE)) + float((kinds.get(str(k), {}) as Dictionary).get("degrees", 0.0)))
	var fires := (d.meta.get("props", []) as Array).filter(func(p: Dictionary) -> bool: return p.has("prop") and Registry.prop(str(p.prop)).has("warm"))
	if not sky.is_empty() and rules.get("warmth") == true and coldest < float(rules.comfort[0]) and fires.is_empty() and float(sky.get("inside", d.meta.get("inside", Weather.INSIDE))) < float(rules.comfort[0]):
		out.append(_w("It gets down to %d degrees here and there's nowhere to warm up: put a fire or a stove somewhere." % roundi(coldest), NOWHERE))


## Switches that work nothing, and things that wait for a switch nobody made (§10.11).
static func _check_wires(d: LevelData, out: Array) -> void:
	var nowhere := Vector3i(-1, -1, -1)
	for c in d.find_all(Switch.CHAR):
		var o := d.opts(c.x, c.y, c.z)
		if not Switch.KINDS.has(str(o.get("switch", "lever"))):
			out.append(_e("Unknown switch '%s'." % o.get("switch", ""), c))
		if str(o.get("wire", "")) == "":
			out.append(_w("This switch works nothing yet: select it, press N and click what it should work.", c))
		var front: Vector2i = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)][d.rot(c.x, c.y, c.z)]
		if str(o.get("switch", "lever")) != "plate" and d.ch(c.x + front.x, c.y + front.y, c.z) == "#":
			out.append(_w("This switch faces a wall. Z / X turn it.", c))
	if d.mode() == "room":
		return                           # the other end can be in the level it's put in
	var wanted := {}                     # those that somebody waits for: a radio row, an objective, a prompt
	for r: Dictionary in d.meta.get("radio", []) + d.meta.get("hints", []):
		for k: String in ["on", "do"]:
			for what: Variant in (r[k] if r.get(k) is Array else [r.get(k, "")]):
				if str(what).begins_with("switch:"):
					wanted[str(what).substr(7)] = true
	for r: Dictionary in d.meta.get("objectives", []):
		if str(r.get("type", "")) == "switch":
			for w: Variant in (r.wires if r.get("wires") is Array else [r.get("wire", "")]):
				wanted[str(w)] = true
				if str(w) == "":
					out.append(_e("Objective '%s' needs a \"wire\": the one it wants on." % r.get("id", "switch"), nowhere))
	for p: Dictionary in d.meta.get("props", []):        # what an arm tears off has done its work by being gone (TearOff)
		if p.has("rip"):
			wanted[str(p.get("wire", ""))] = true
	for w: String in Weather.of(d).get("when", {}):      # weather of its own (§10.14)
		wanted[w] = true
	var all := Wires.of(d)
	var told := {}
	Wires._told(Registry.dialogues, told)
	for w: String in all.keys() + wanted.keys().filter(func(x: String) -> bool: return x != "" and not all.has(x)):
		var ends: Dictionary = all.get(w, {"from": [], "to": []})
		var turned: bool = not ends.from.is_empty() or Wires.turned_elsewhere(d, w) or told.has(w)
		if not turned:
			out.append(_w("Nothing turns '%s' on: %s." % [w, "what waits for it never will" if not ends.to.is_empty() else "whoever listens for it waits forever"], ends.to[0] if not ends.to.is_empty() else nowhere))
		elif ends.to.is_empty() and not wanted.has(w):
			out.append(_w("Nothing is worked by '%s'." % w, ends.from[0] if not ends.from.is_empty() else nowhere))


## Platforms that go nowhere, or somewhere they can't, and pits where there's no room for one (§10.12).
static func _check_platforms(d: LevelData, out: Array) -> void:
	for c in d.find_all("`"):
		if c.z > 0:
			out.append(_w("A pit up here is only a hole into the storey below.", c))
	for c in d.find_all(MovingPlatform.CHAR):
		var o := d.opts(c.x, c.y, c.z)
		var kind := str(o.get("platform", "moving"))
		if not MovingPlatform.KINDS.has(kind):
			out.append(_e("Unknown platform '%s'." % kind, c))
		if kind != "moving":
			continue
		if not str(o.get("travel", "back")) in MovingPlatform.TRAVEL:
			out.append(_e("A platform travels %s, not '%s'." % [", ".join(MovingPlatform.TRAVEL), o.travel], c))
		if str(o.get("travel", "back")) == "switch" and not o.has("on"):
			out.append(_w("This platform goes when a switch says so, but none works it.", c))
		var stops := MovingPlatform.stops_of(o)
		if stops.size() < 2:
			out.append(_w("This platform has no route: select it, press T and click where it goes.", c))
			continue
		var home := LevelData.cell_center(c.x, c.y, c.z)
		var round_ := str(o.get("travel", "back")) == "round" and stops.size() > 2
		var bad := ""
		for i in stops.size() - (0 if round_ else 1):
			var a := home + stops[i]
			var b := home + stops[(i + 1) % stops.size()]
			var n := maxi(ceili(a.distance_to(b)), 1)
			var was := LevelData.world_to_cell(a + Vector3.UP * 0.05)
			for k in range(0, n + 1):
				var at := LevelData.world_to_cell(a.lerp(b, float(k) / n) + Vector3.UP * 0.05)
				if not d.inside(at.x, at.y, 0):
					bad = "outside the level"
				elif d.inside(at.x, at.y, at.z) and d.ch(at.x, at.y, at.z) == "#":
					bad = "through a wall"
				elif at.z != was.z and d.inside(at.x, at.y, maxi(at.z, was.z)) and not d.no_floor(at.x, at.y, maxi(at.z, was.z)):
					bad = "through the floor of storey %d: put a stairwell hole (_) there" % (maxi(at.z, was.z) + 1)
				was = at
		if bad != "":
			out.append(_w("This platform's route goes %s." % bad, c))


## Ziplines that lead nowhere, and grapple points out of everybody's reach (§10.13).
static func _check_ropes(d: LevelData, out: Array) -> void:
	for c in d.find_all(Zipline.CHAR):
		var bad := Zipline.problem(d, c)
		if bad != "":
			out.append(_w(bad, c))
	var hooks := (d.meta.get("props", []) as Array).filter(func(p: Dictionary) -> bool: return p.has("grapple"))
	for p: Dictionary in hooks:
		var bad := GrapplePoint.problem(d, p)
		if bad != "":
			out.append(_w(bad, LevelPiece.cell_of(d, p)))
	if not hooks.is_empty() and not Ways.hooks(d):
		out.append(_w("There are grapple points here, but not everybody has a hook (\"grapple\" in MOVEMENT or the character's row): don't let the way through depend on them.", LevelPiece.cell_of(d, hooks[0])))


## Flags and buying points that don't work, waves with nowhere to come from (§16.3, §7.14).
static func _check_games(d: LevelData, out: Array) -> void:
	var flags := {}
	for p: Dictionary in d.meta.get("props", []):
		var bad := Stands.problem(d, p)
		if bad != "":
			out.append(_w(bad, LevelPiece.cell_of(d, p)))
		if p.has("flag"):
			flags[str(p.flag)] = LevelPiece.cell_of(d, p)
	if flags.size() == 1:
		out.append(_w("Only one team has a flag here.", flags.values()[0]))
	var modes: Variant = d.meta.get("modes")
	if modes is Array:
		for m: Variant in modes:
			if not ArenaMatch.MODES.has(m):
				out.append(_w("\"modes\" has \"%s\", which is none of %s." % [m, ", ".join(ArenaMatch.MODES.keys())], Vector3i(-1, -1, -1)))
		if (modes as Array).any(func(m: Variant) -> bool: return ArenaMatch.MODES.get(m, {}).get("teams", false)) and (d.find_all("R").is_empty() or d.find_all("B").is_empty()):
			out.append(_w("Teams play here, but there aren't places to start for both (R and B).", Vector3i(-1, -1, -1)))
		if (modes as Array).any(RoyaleGame.in_mode):
			for bad: String in RoyaleGame.problems(d):
				out.append(_w(bad, Vector3i(-1, -1, -1)))
	if not WaveGame.row_in(d).is_empty() and d.find_all("W").is_empty():
		out.append(_w("This is a game in waves, but there is no place for them to come from (W).", Vector3i(-1, -1, -1)))


## Cameras that see nothing, alarms nobody gets to, and patrols that lead nowhere (§7.13).
static func _check_guards(d: LevelData, out: Array) -> void:
	for p: Dictionary in d.meta.get("props", []):
		var bad := WatchCamera.problem(d, p) if p.has("camera") else (AlarmPanel.problem(d, p) if p.has("alarm") else "")
		if bad != "":
			out.append(_w(bad, LevelPiece.cell_of(d, p)))
	for k: String in d.meta.get("opts", {}):
		var c := LevelData.parse_key(k)
		if Registry.level_char(d.ch(c.x, c.y, c.z)).get("kind", "") != "enemy":
			continue
		for s in MovingPlatform.stops_of(d.opts(c.x, c.y, c.z)).slice(1):
			if not Ladder.stands(d, LevelData.world_to_cell(LevelData.cell_center(c.x, c.y, c.z) + s + Vector3.UP * 0.1)):
				out.append(_w("This patrol goes to a cell nobody can stand in.", c))
				break
	var said: Variant = d.meta.get("stealth")
	if said is Dictionary:
		for k: String in said:
			if not Stealth.RULES.has(k):
				out.append(_w("There's no rule '%s' for sneaking. There are: %s." % [k, ", ".join(Stealth.RULES.keys())], Vector3i(-1, -1, -1)))


## Areas that share an id, lie outside the level, lock doors they don't have or ask for a wave nobody wrote.
static func _check_areas(d: LevelData, out: Array) -> void:
	var seen := {}
	for a: Dictionary in d.meta.get("areas", []):
		var id := str(a.get("id", ""))
		var r: Array = a.get("rect", [])
		if r.size() != 4 or int(r[2]) < int(r[0]) or int(r[3]) < int(r[1]):
			out.append(_e("The area '%s' has no proper rectangle." % id, Vector3i(-1, -1, -1)))
			continue
		var at := Vector3i(clampi(int(r[0]), 0, d.width - 1), clampi(int(r[1]), 0, d.height - 1), maxi(int(a.get("storey", 0)), 0))
		if id == "" or seen.has(id):
			out.append(_e("Two areas have the id '%s'." % id if id != "" else "An area has no id.", at))
		seen[id] = true
		if int(r[0]) < 0 or int(r[1]) < 0 or int(r[2]) >= d.width or int(r[3]) >= d.height or int(a.get("storey", -1)) >= d.floors():
			out.append(_w("The area '%s' reaches outside the level." % id, at))
		var wave := str(a.get("wave", ""))
		if wave != "" and not d.meta.get("waves", {}).has(wave):
			out.append(_w("The area '%s' sends the wave '%s', which isn't in the waves table." % [id, wave], at))
		if a.get("seal", false) == true:
			var foes := false
			var door := false
			for f in d.floors():
				for y in range(int(r[1]) - 1, int(r[3]) + 2):
					for x in range(int(r[0]) - 1, int(r[2]) + 2):
						var c := Vector3i(x, y, f)
						door = door or (LevelData.is_door(d.ch(x, y, f)) and LevelAreas.holds(a, c, 1))
						foes = foes or (Registry.level_char(d.ch(x, y, f)).get("kind", "") == "enemy" and LevelAreas.holds(a, c))
			if not door:
				out.append(_w("The area '%s' locks its doors but has none." % id, at))
			elif not foes and wave == "":
				out.append(_w("The area '%s' locks its doors but has nobody in it to fight, so it never will." % id, at))
	for r: Dictionary in d.meta.get("radio", []):
		var on := str(r.get("on", ""))
		if (on.begins_with("area:") or on.begins_with("cleared:")) and not seen.has(on.get_slice(":", 1)):
			out.append(_w("A radio line listens for '%s' but there's no such area." % on, Vector3i(-1, -1, -1)))
		var part := str(r.get("map", "all"))
		if part != "all" and not seen.has(part) and not (part.is_valid_int() and int(part) >= 0 and int(part) < d.floors()):
			out.append(_w("A radio line puts '%s' on the map: that's \"all\", a storey (\"0\") or an area's id." % part, Vector3i(-1, -1, -1)))


## Marks with the same name, scenes whose steps don't add up, and triggers and radio rows that ask
## for a scene nobody wrote.
static func _check_cutscenes(d: LevelData, out: Array) -> void:
	var nowhere := Vector3i(-1, -1, -1)
	var seen := {}
	for m: Dictionary in d.meta.get("marks", []):
		var n := str(m.get("name", ""))
		if seen.has(n):
			out.append(_w("Two cutscene marks are called '%s'." % n, nowhere))
		seen[n] = true
	var ids: Array = (d.meta.get("cutscenes", {}) as Dictionary).keys()
	for id in Registry.cutscenes:
		if d.path != "" and Registry.cutscenes[id].get("level", "") == d.path and not ids.has(id):
			ids.append(id)
	for id: String in ids:
		for p: String in Cutscene.problems(Cutscene.find(id, d), d):
			out.append(_w("Cutscene '%s': %s." % [id, p], nowhere))
	var wants := {}
	for k in d.meta.get("opts", {}):
		var o: Dictionary = d.meta.opts[k]
		if str(o.get("cutscene", "")) != "":
			wants[str(o.cutscene)] = LevelData.parse_key(k)
		if str(o.get("action", "")).begins_with("cutscene:"):
			wants[str(o.action).substr(9)] = LevelData.parse_key(k)
	for r: Dictionary in d.meta.get("radio", []):
		if r.has("cutscene"):
			wants[str(r.cutscene)] = nowhere
	for w: String in wants:
		if Cutscene.find(w, d).is_empty():
			out.append(_e("Nothing called '%s' in the cutscenes." % w, wants[w]))


static func _check_ramp(d: LevelData, x: int, y: int, f: int, c: String, out: Array) -> void:
	var dir: Vector2i = LevelData.RAMP_DIR[c]
	var prev := d.ch(x - dir.x, y - dir.y, f)
	var nxt := d.ch(x + dir.x, y + dir.y, f)
	if prev != c and nxt != c:
		out.append(_e("A ramp needs two cells in a row.", Vector3i(x, y, f)))
		return
	if f + 1 >= d.floors():
		out.append(_e("A ramp on the top storey has nowhere to go (add a storey).", Vector3i(x, y, f)))
		return
	if d.ch(x, y, f + 1) != "_":
		out.append(_w("The cell above a ramp should be a stairwell hole (_).", Vector3i(x, y, f)))
	if prev == c:
		var land := d.ch(x + dir.x, y + dir.y, f + 1)
		if LevelData.is_void(land) or land == "#":
			out.append(_w("The ramp's top has no landing on the storey above.", Vector3i(x, y, f)))


static func _check_elevator(d: LevelData, x: int, y: int, f: int, out: Array) -> void:
	var c := Vector3i(x, y, f)
	if d.ch(x, y, f - 1) != "E" and d.elevator_stops(x, y, f).size() < 2:
		out.append(_w("An elevator shaft needs E on at least two storeys in a column.", c))
	if d.opts(x, y, f).get("stop", true) == false or d.elevator_is_platform(x, y, f):
		return
	var doors := d.elevator_doors(x, y, f)
	if doors.is_empty():
		out.append(_w("This elevator stop has no way out: put floor beside it, or switch its \"stop\" off.", c))
	for s in doors:
		if not Ladder.stands(d, Vector3i(x + s.x, y + s.y, f)):
			out.append(_w("An elevator door opens to where nobody can stand (its \"doors\" option).", c))


## Water that fills a storey to the ceiling has to be shut in.
static func _check_water(d: LevelData, out: Array) -> void:
	var w := WaterMap.new(d)
	for c: Vector3i in w.cells:
		if not w.cells[c].full:
			continue
		for s: Vector2i in WaterMap.SIDES:
			var n := c + Vector3i(s.x, s.y, 0)
			var ch := d.ch(n.x, n.y, n.z)
			if ch != "#" and not w.is_deep(n) and ch != "(":
				out.append(_w("This water goes up to the storey above, so it stands open like a wall here: close it off with walls (#) or a full window.", c))
				return


static func _terminal_unlocks(d: LevelData, color: String) -> bool:
	for k in d.meta.get("opts", {}):
		if str(d.meta.opts[k].get("unlocks", "")) == color:
			return true
	return false


static func _flood(d: LevelData, from: Vector3i) -> Dictionary:
	var seen := {from: true}
	var stack: Array[Vector3i] = [from]
	var ways := Ways.all(d)
	while not stack.is_empty():
		var c: Vector3i = stack.pop_back()
		var ch := d.ch(c.x, c.y, c.z)
		var nbrs: Array[Vector3i] = [Vector3i(c.x + 1, c.y, c.z), Vector3i(c.x - 1, c.y, c.z), Vector3i(c.x, c.y + 1, c.z), Vector3i(c.x, c.y - 1, c.z)]
		if LevelData.is_ramp(ch):
			var dir: Vector2i = LevelData.RAMP_DIR[ch]
			if d.ch(c.x - dir.x, c.y - dir.y, c.z) == ch:
				nbrs.append(Vector3i(c.x + dir.x, c.y + dir.y, c.z + 1))
		if ch == "|":
			nbrs.append_array(Ladder.new(d, c).exits)
		if ch == "/":
			for up in [1, -1]:
				if d.ch(c.x, c.y, c.z + up) == "/":
					nbrs.append(Vector3i(c.x, c.y, c.z + up))
		if ch == "E":
			nbrs.append(Vector3i(c.x, c.y, c.z + 1))
			nbrs.append(Vector3i(c.x, c.y, c.z - 1))
		for n in nbrs:
			if seen.has(n) or not d.inside(n.x, n.y, n.z) or not d.elevator_lets(c, n):
				continue
			var nc := d.ch(n.x, n.y, n.z)
			if d.blocks(n.x, n.y, n.z) or LevelData.is_void(nc) or nc == "=":
				continue
			if nc == "_":
				continue
			seen[n] = true
			stack.append(n)
		for n: Vector3i in ways.get(c, []):
			if not seen.has(n):
				seen[n] = true
				stack.append(n)
	return seen


static func _e(t: String, c: Vector3i) -> Dictionary:
	return {"level": "error", "text": t, "cell": c}


static func _w(t: String, c: Vector3i) -> Dictionary:
	return {"level": "warn", "text": t, "cell": c}
