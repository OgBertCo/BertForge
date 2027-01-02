class_name LevelReport
extends RefCounted
## How long is this level, really? (BERT-FORGE §11.3) Walks from the start through every objective in order,
## fetching the keycards and throwing the switches it needs on the way, and measures it: metres, a rough play time, fights,
## stretches where nothing happens, gaps between checkpoints and floor nobody has a reason to visit.
## Grid size says little about any of that: a big level can be a ten-second walk.
## The play time is an estimate for a first visit. Use it to compare levels, not to promise anything.

const NEAR := 4                 # cells: this close to the route, something counts as met
const PACE := 0.6               # share of the walking speed left once people look around
const EMPTY := 45.0             # metres with nothing in them before it's worth a note
const CHASE := 60.0             # metres a wave keeps you busy for
const SHOT := 14                # cells: from how far you hit a target
const GAP := 180.0              # seconds between checkpoints before it's worth a note

var d: LevelData
var _next := {}                 # cell -> cells you can step to
var _gates := {}                # [cell, cell] -> the options of the zipline or grapple point between them that needs power
var _keys := {}                 # colours in hand, and "wire:<name>" for those that are on
var _free := {}                 # cells in which nothing has any weight (§10.19): up and down are ways like any other
var _found := {}                # what the level offers: cell -> {kind, ...}


static func make(data: LevelData) -> Dictionary:
	var r := LevelReport.new()
	r.d = data
	return r._run()


func _run() -> Dictionary:
	var out := {"name": d.meta.get("name", ""), "cells": [d.width, d.height, d.floors()], "route": [], "metres": 0.0, "seconds": 0.0, "enemies": 0,
		"wave_enemies": 0, "bosses": 0, "stretches": [], "gap": 0.0, "checkpoints": 0, "areas": [], "health": 0, "off_route": 0.0, "notes": []}
	var notes: Array = out.notes
	var starts := d.find_all("S")
	if d.mode() != "mission" or starts.is_empty():
		notes.append("Not a mission: there's nothing to walk." if d.mode() != "mission" else "No player start (S), so there's no route to measure.")
		return out
	var begin: Vector3i = starts[0]
	if d.meta.has("space"):
		begin = _out_there(begin)
	_link()
	var ways := Ways.all(d)
	_gates = Ways.gates(d)
	for c: Vector3i in ways:
		_next[c] = _next.get(c, []) + ways[c]
	var wires := Wires.of(d)
	var told := {}
	Wires._told(Registry.dialogues, told)
	for w: String in wires:              # what turns itself, or comes with the story, holds nobody up
		if Wires.turned_elsewhere(d, w) or told.has(w):
			_keys["wire:" + w] = true
	_look_round(out)
	var stops := _stops(out)
	# --- the walk
	var route: Array = [begin]
	var marks := {}                 # index in the route -> what's done there
	for s: Dictionary in stops:
		if s.has("wait"):
			_add_mark(marks, route.size() - 1, s)
			continue
		var todo: Array = s.cells.duplicate()
		var left := int(s.get("count", 0))
		while not todo.is_empty():
			var leg := _leg(route[-1], todo)
			if leg.is_empty():
				var key := _fetch(route[-1])
				if key.is_empty():
					notes.append("'%s' can't be reached on foot from where the objective before it ends." % s.what)
					break
				route.append_array(key.path)
				for k: String in key.keys:
					_keys[k] = true
				continue
			var goal: Vector3i = leg[-1]
			if s.has("range"):          # you shoot them, you don't walk up and shake hands
				leg = leg.slice(0, maxi(leg.size() - int(s.range), 1))
			route.append_array(leg)
			var before := todo.size()
			_turn(goal)
			todo = todo.filter(func(c: Vector3i) -> bool: return c != goal and not (s.has("range") and leg.any(func(p: Vector3i) -> bool: return p.z == c.z and maxi(absi(p.x - c.x), absi(p.y - c.y)) <= int(s.range))))
			left -= before - todo.size()
			if int(s.get("count", 0)) > 0 and left <= 0:
				break
		for w: String in s.get("wires", []):
			_keys["wire:" + w] = true
		_add_mark(marks, route.size() - 1, s)
	out.route = route
	if stops.all(func(s: Dictionary) -> bool: return s.has("wait")):
		notes.append("Out in space: nothing here is walked to, so there's no route to measure." if d.meta.has("space") else "No objective sends you anywhere, so there's no route to measure.")
		out.route = []
		return out
	_time_it(out, route, marks)
	_floor_use(out, route)
	_comment(out)
	return out


# ------------------------------------------------------------------ what's in the level

## A level that is flown first: the walk begins where an airlock lets them in, with everything done that is done out there.
func _out_there(start: Vector3i) -> Vector3i:
	for b: Array in (d.meta.space as Dictionary).get("weightless", []):
		var half := Space.vec(b[1]) * 0.5
		var lo := LevelData.world_to_cell(Space.vec(b[0]) - half)
		var hi := LevelData.world_to_cell(Space.vec(b[0]) + half)
		for f in range(maxi(lo.z, 0), mini(hi.z, d.floors() - 1) + 1):
			for y in range(lo.y, hi.y + 1):
				for x in range(lo.x, hi.x + 1):
					if d.inside(x, y, f) and not d.blocks(x, y, f):
						_free[Vector3i(x, y, f)] = true
	for p: Dictionary in d.meta.get("props", []):
		if p.has("pos") and p.has("wire"):
			_keys["wire:" + str(p.wire)] = true
	for p: Dictionary in d.meta.get("props", []):
		if p.has("dock") and p.has("inside"):
			return LevelData.world_to_cell(Space.vec(p.inside) + Vector3.UP * 0.5)
	return start


func _open(c: Vector3i) -> bool:
	if not d.inside(c.x, c.y, c.z):
		return false
	if _free.has(c):
		return true
	var ch := d.ch(c.x, c.y, c.z)
	return ch == "&" or not (d.blocks(c.x, c.y, c.z) or LevelData.is_void(ch) or ch == "=")


## Which cells lead where: neighbours, ramps, ladders, elevators, and off a ledge to the floor below.
func _link() -> void:
	for f in d.floors():
		for y in d.height:
			for x in d.width:
				var c := Vector3i(x, y, f)
				if not _open(c) and d.ch(x, y, f) != "K":
					continue
				var to: Array = []
				var ch := d.ch(x, y, f)
				for s: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0)]:
					var n: Vector3i = c + s
					if not d.elevator_lets(c, n):
						continue
					if _open(n):
						to.append(n)
					elif f > 0 and LevelData.is_void(d.ch(n.x, n.y, f)) and d.inside(n.x, n.y, f):
						for g in range(f - 1, -1, -1):
							if _open(Vector3i(n.x, n.y, g)):
								to.append(Vector3i(n.x, n.y, g))
							if not LevelData.is_void(d.ch(n.x, n.y, g)):
								break
				if _free.has(c):
					for g in [f - 1, f + 1]:
						if _free.has(Vector3i(x, y, g)):
							to.append(Vector3i(x, y, g))
				if LevelData.is_ramp(ch):
					var dir: Vector2i = LevelData.RAMP_DIR[ch]
					var top := Vector3i(x + dir.x, y + dir.y, f + 1)
					if d.ch(x - dir.x, y - dir.y, f) == ch and _open(top):
						to.append(top)
						if not _next.has(top):
							_next[top] = []
						_next[top].append(c)
				if ch == "|" and (f == 0 or d.ch(x, y, f - 1) != "|"):
					for top: Vector3i in Ladder.new(d, c).exits:
						to.append(top)
						if not _next.has(top):
							_next[top] = []
						_next[top].append(c)
				if ch == "E":
					for g: int in d.elevator_stops(x, y, d.elevator_foot(x, y, f)):
						if g != f:
							to.append(Vector3i(x, y, g))
				if ch == "/":
					for g in [f - 1, f + 1]:
						if d.ch(x, y, g) == ch and d.inside(x, y, g):
							to.append(Vector3i(x, y, g))
				_next[c] = _next.get(c, []) + to


func _look_round(out: Dictionary) -> void:
	var radio_waves := {}
	for row: Dictionary in d.meta.get("radio", []):
		if row.has("wave"):
			radio_waves[str(row.get("on", ""))] = row.wave
	for f in d.floors():
		for y in d.height:
			for x in d.width:
				var c := d.ch(x, y, f)
				var cell := Vector3i(x, y, f)
				var lc := Registry.level_char(c)
				match lc.get("kind", ""):
					"enemy":
						var def := Registry.enemy(lc.id)
						_found[cell] = {"kind": "enemy", "sec": fight_time(def), "tag": str(d.opts(x, y, f).get("tag", "")), "id": lc.id}
						out.enemies += 1
						if def.get("boss", false) == true or str(def.get("rank", "")) == "boss":
							out.bosses += 1
					"pickup":
						_found[cell] = {"kind": "pickup", "sec": 1.0}
				if c in ["h", "+"]:
					out.health += 1
				if c == Switch.CHAR or c == MovingPlatform.CHAR or c == Zipline.CHAR:
					_found[cell] = {"kind": "thing", "sec": 1.5}
				elif c in ["h", "+", "a", "s", "*", "c", "!", "@", "$", "L"]:
					_found[cell] = {"kind": "pickup", "sec": 1.0}
				elif c == ";" and radio_waves.has("trigger:" + str(d.opts(x, y, f).get("trigger", ""))):
					_found[cell] = {"kind": "wave", "sec": _wave_time(radio_waves["trigger:" + str(d.opts(x, y, f).trigger)]).sec * 0.5}
				elif c in ["%", "K", "Z", "N", "H", ";", "?", "X", ":", "x"]:
					_found[cell] = {"kind": "thing", "sec": 4.0 if c in ["%", "K", "N", "H"] else 0.0}


## Rough seconds to deal with one of these: finding cover, aiming, and its health at a middling gun's pace.
static func fight_time(def: Dictionary) -> float:
	return 2.0 + float(def.get("hp", 40.0)) / 25.0


func _wave_time(name: Variant) -> Dictionary:
	var w: Dictionary = d.meta.get("waves", {}).get(str(name), {}) if name is String else (name if name is Dictionary else {})
	var n := int(w.get("count", 4)) if not w.is_empty() else 0
	var kinds: Array = w.get("kinds", [])
	var sec := 0.0
	for i in n:
		sec += fight_time(Registry.enemy(str(kinds[i % kinds.size()]))) if not kinds.is_empty() else 4.0
	return {"count": n, "sec": sec}


# ------------------------------------------------------------------ where the mission sends you

func _cells(c: String, opt := "", want := "") -> Array:
	return Array(d.find_all(c)).filter(func(p: Vector3i) -> bool: return opt == "" or want == "" or str(d.opts(p.x, p.y, p.z).get(opt, "")) == want)


func _enemies(row: Dictionary) -> Array:
	return _found.keys().filter(func(c: Vector3i) -> bool: return _found[c].kind == "enemy" and (not row.has("tag") or _found[c].tag == str(row.tag)) and (not row.has("kind") or _found[c].id == str(row.kind)))


func _stops(out: Dictionary) -> Array:
	var rows: Array = d.meta.get("objectives", [])
	if rows.is_empty():
		rows = [{"type": "reach"}] if not d.find_all("X").is_empty() else [{"type": "exterminate"}]
	var seq: bool = d.meta.get("sequential", true) != false
	var staged := []
	for i in rows.size():
		var r: Dictionary = rows[i]
		if r.get("optional", false) == true:
			continue
		staged.append([int(r.get("stage", i if seq else 0)), i, r])
	staged.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var stops := []
	var last := -1
	for s: Array in staged:
		var r: Dictionary = s[2]
		var type := str(r.get("type", ""))
		var stop := {"what": str(r.get("text", type.capitalize())), "cells": [], "sec": 0.0, "id": str(r.get("id", "")), "checkpoint": last >= 0 and s[0] != last}
		last = s[0]
		var tag := str(r.get("tag", ""))
		match type:
			"exterminate", "kill", "boss":
				stop.cells = _enemies(r)
				stop["range"] = 3
				stop["count"] = int(r.get("count", 0))
			"escort":
				stop.cells = _cells("H", "tag", tag)
				stops.append(stop)
				stop = {"what": stop.what + " (to the exit)", "cells": _cells("X"), "sec": 0.0, "count": 1, "checkpoint": false}
			"hack", "defend":
				stop.cells = _cells("%", "tag", tag).slice(0, 1)
				stop.sec = float(r.get("time", 45.0))
				_waves(r, stop.sec, 15.0, out)
			"hold":
				stop.cells = _cells("Z", "zone", str(r.get("zone", ""))).slice(0, 1)
				stop.sec = float(r.get("time", 30.0)) * 1.3
				_waves(r, stop.sec, 15.0, out)
			"survive":
				stop.sec = float(r.get("time", 60.0))
				_waves(r, stop.sec, 12.0, out)
			"destroy":
				stop.cells = _cells("K", "tag", tag)
			"collect":
				stop.cells = _cells("L", "item", str(r.get("item", "")))
				stop["count"] = int(r.get("count", 0))
			"unlock":
				for k: String in ["1", "2", "3"]:
					if str(r.get("color", LevelData.KEY_COLORS[k])) == LevelData.KEY_COLORS[k]:
						stop.cells.append_array(_cells(k))
				stop["count"] = 1
			"reach":
				stop.cells = _cells(";", "trigger", str(r.trigger)) if r.has("trigger") and str(r.trigger) != "exit" else _cells("X")
				stop["count"] = 1
			"talk":
				stop.cells = _cells("N", "npc", str(r.get("npc", ""))).slice(0, 1)
				stop.sec = 10.0
			"interact":
				stop.cells = _cells("?", "spot", str(r.get("spot", ""))).slice(0, 1)
			"switch":
				var all: Array = r.wires if r.get("wires") is Array else [r.get("wire", "")]
				for i in all.size():
					stop.cells = [] if _flown(str(all[i])) else _sources(str(all[i]))
					stop["count"] = 1
					stop["wires"] = [str(all[i])]
					if i + 1 < all.size():
						if (stop.cells as Array).is_empty():
							stop["wait"] = true
						stops.append(stop)
						stop = {"what": stop.what, "cells": [], "sec": 0.0, "id": stop.id, "checkpoint": false}
		if (stop.cells as Array).is_empty():
			stop["wait"] = true
		stops.append(stop)
	return stops


func _waves(r: Dictionary, sec: float, every: float, out: Dictionary) -> void:
	var names: Array = r.get("waves", [])
	if not names.is_empty():
		var n := mini(int(sec / float(r.get("wave_every", every))) + 1, int(r.get("max_waves", 99)))
		for i in n:
			out.wave_enemies += _wave_time(names[i % names.size()]).count
	if r.has("wave_on_start"):
		out.wave_enemies += _wave_time(r.wave_on_start).count


# ------------------------------------------------------------------ walking

func _passable(c: Vector3i) -> bool:
	var ch := d.ch(c.x, c.y, c.z)
	if ch == "E":
		var lock := str(d.opts(c.x, c.y, c.z).get("lock", ""))
		return (lock == "" or _keys.has(lock)) and _powered(c)
	if ch == "D" and d.opts(c.x, c.y, c.z).has("on"):
		return _powered(c)
	return not (ch in ["1", "2", "3"]) or _keys.has(LevelData.KEY_COLORS[ch])


## The shortest way to the nearest of `goals`, without the cell you're standing on. A goal you can't stand
## on (a reactor) counts once you're next to it. [] = no way there.
func _leg(from: Vector3i, goals: Array) -> Array:
	var want := {}
	for g: Vector3i in goals:
		want[g] = true
	if want.has(from):
		return [from]
	var came := {from: from}
	var cost := {from: 0}
	var rings := {0: [from]}             # what's that many steps away; a jump or a ride is as many as it's long, and one more
	var at := 0
	while at <= rings.keys().max():
		var ring: Array = rings.get(at, [])
		rings.erase(at)
		for c: Vector3i in ring:
			if cost[c] < at:
				continue                 # got there quicker another way
			for s: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0)]:
				if want.has(c + s) and not came.has(c + s) and _passable(c + s):     # a locked door wants its card first
					came[c + s] = c
					cost[c + s] = at
			for n: Vector3i in _next.get(c, []):
				if not _gates.is_empty() and _gates.has([c, n]) and not _on(_gates[[c, n]]):
					continue                 # a zipline without power
				var far := ceili(Vector2(n.x - c.x, n.y - c.y).length())
				var then := at + (1 if far <= 1 else far + 1)
				if then < int(cost.get(n, 1 << 30)) and _passable(n):
					came[n] = c
					cost[n] = then
					rings.get_or_add(then, []).append(n)
		for g: Vector3i in goals:
			if came.has(g) and cost[g] <= at + 1:
				var path := [g]
				while came[path[0]] != from:
					path.push_front(came[path[0]])
				return path
		if rings.is_empty():
			break
		at += 1
	return []


## Do the switches that work a cell stand right? One that has to be off is no trouble: it was, to begin with.
func _powered(c: Vector3i) -> bool:
	return _on(d.opts(c.x, c.y, c.z))


func _on(o: Dictionary) -> bool:
	var on: Array = o.get("on", []) if o.get("on") is Array else ([o.on] if str(o.get("on", "")) != "" else [])
	var yes := func(w: Variant) -> bool: return str(w).begins_with("!") or _keys.has("wire:" + str(w))
	return on.is_empty() or (on.any(yes) if o.get("any", false) == true else on.all(yes))


## Been there: whatever switch is in that cell is on now.
func _turn(c: Vector3i) -> void:
	var w := str(d.opts(c.x, c.y, c.z).get("wire", ""))
	if w != "":
		_keys["wire:" + w] = true


## Where you turn a wire on: at its switch, or wherever you can shoot its target from.
func _sources(w: String) -> Array:
	var out: Array = []
	for c: Vector3i in Wires.of(d).get(w, {"from": []}).from:
		if d.ch(c.x, c.y, c.z) != Switch.CHAR or str(d.opts(c.x, c.y, c.z).get("switch", "lever")) != "target":
			out.append(c)
			continue
		var front := Vector2(0, -1).rotated(d.rot(c.x, c.y, c.z) * PI / 2.0)
		for y in range(c.y - SHOT, c.y + SHOT + 1):
			for x in range(c.x - SHOT, c.x + SHOT + 1):
				var n := Vector3i(x, y, c.z)
				var to := Vector2(x - c.x, y - c.y)
				if to.length() > SHOT or to.dot(front) < 1.0 or not _open(n):
					continue
				var steps := ceili(to.length() * 2.0)
				if range(1, steps).all(func(i: int) -> bool:
						var p := Vector2(c.x + 0.5, c.y + 0.5) + to * i / steps
						return not d.blocks(floori(p.x), floori(p.y), c.z)):
					out.append(n)
	return out


## The nearest keycard, terminal that opens a door or switch, for what's not in hand yet: {path, keys}.
func _fetch(from: Vector3i) -> Dictionary:
	var colors := {}
	for k: String in ["!", "@", "$"]:
		if not _keys.has(LevelData.KEY_COLORS[k]):
			for c: Vector3i in d.find_all(k):
				colors[c] = LevelData.KEY_COLORS[k]
	for c: Vector3i in d.find_all("%"):
		var u := str(d.opts(c.x, c.y, c.z).get("unlocks", ""))
		if u != "" and not _keys.has(u):
			colors[c] = u
	var wires := Wires.of(d)
	for w: String in wires:
		if not _keys.has("wire:" + w) and not (wires[w].to as Array).is_empty():
			for c: Vector3i in _sources(w):
				if not colors.has(c):
					colors[c] = "wire:" + w
	var path := _leg(from, colors.keys())
	return {} if path.is_empty() else {"path": path, "keys": [colors[path[-1]]]}


static func _add_mark(marks: Dictionary, at: int, s: Dictionary) -> void:
	marks[at] = marks.get(at, []) + [s]


# ------------------------------------------------------------------ measuring

## Walks the route with a clock. Everything near it is met once: going back through a cleared room is as
## empty as it feels.
func _time_it(out: Dictionary, route: Array, marks: Dictionary) -> void:
	var per_cell := LevelData.CELL / (float(Registry.movement.get("walk", 8.0)) * PACE)
	var auto: bool = d.meta.get("checkpoints", true) == true
	var t := 0.0
	var walked := 0.0
	var saved := 0.0
	var quiet := 0.0
	var quiet_from: Vector3i = route[0]
	var visited := {}
	var by_area := {}
	var met := {}
	var waves: Array = d.meta.get("radio", []).filter(func(r: Dictionary) -> bool: return r.has("wave")).map(func(r: Dictionary) -> String: return str(r.get("on", "")))
	for i in route.size():
		var c: Vector3i = route[i]
		var step := 0.0
		if i > 0 and c != route[i - 1]:
			var by: Vector3i = (c - route[i - 1]).abs()        # a jump, or a ride on a platform, can be longer than a step
			step = maxf(Vector2(by.x, by.y).length(), 1.0)
			t += per_cell * step
			walked += LevelData.CELL * step
			quiet += LevelData.CELL * step
		var a := LevelAreas.of(d, c)
		var id := str(a.get("id", ""))
		if id != "":
			by_area[id] = by_area.get(id, 0.0) + LevelData.CELL * maxf(step, 1.0)
			if not visited.has(id):
				visited[id] = true
				if auto and a.get("checkpoint", true) == true:
					out.gap = maxf(out.gap, t - saved)
					saved = t
					out.checkpoints += 1
				if str(a.get("wave", "")) != "":
					var w := _wave_time(str(a.wave))
					out.wave_enemies += w.count
					t += w.sec * 0.5
					quiet = -CHASE
		for y in range(c.y - NEAR, c.y + NEAR + 1):
			for x in range(c.x - NEAR, c.x + NEAR + 1):
				var n := Vector3i(x, y, c.z)
				if _found.has(n) and not met.has(n):
					met[n] = true
					t += float(_found[n].sec)
					if quiet > EMPTY:
						out.stretches.append({"metres": quiet, "from": quiet_from, "to": c})
					quiet = -CHASE if _found[n].kind == "wave" else minf(quiet, 0.0)
					quiet_from = c
		for s: Dictionary in marks.get(i, []):
			t += float(s.sec)
			if waves.has("objective:" + str(s.get("id", ""))):
				quiet = -CHASE                                  # doing it brings somebody
				quiet_from = c
			if auto and s != marks.values()[-1][-1]:       # the next stage begins here
				out.gap = maxf(out.gap, t - saved)
				saved = t
				out.checkpoints += 1
	if quiet > EMPTY:
		out.stretches.append({"metres": quiet, "from": quiet_from, "to": route[-1]})
	out.stretches.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.metres > b.metres)
	out.gap = maxf(out.gap, t - saved)
	out.metres = walked
	for row: Dictionary in d.meta.get("radio", []):
		if row.has("wave"):
			var w := _wave_time(row.wave)
			out.wave_enemies += w.count
			if not str(row.get("on", "")).begins_with("trigger:"):       # those were met on the way
				t += w.sec * 0.5
	if float(d.meta.get("response_eta", 0.0)) > 0.0:
		var w := _wave_time(d.meta.get("response", "response"))
		out.wave_enemies += w.count
		t += w.sec * 0.5
	out.seconds = t
	for a: Dictionary in d.meta.get("areas", []):
		var foes := 0
		for c: Vector3i in _found:
			if _found[c].kind == "enemy" and str(LevelAreas.of(d, c).get("id", "")) == str(a.id):
				foes += 1
		out.areas.append({"id": str(a.id), "name": str(a.get("name", a.id)), "enemies": foes, "metres": by_area.get(str(a.id), 0.0), "wave": str(a.get("wave", "")) != ""})


## The share of the floor that's further from the route than you'd ever wander.
func _floor_use(out: Dictionary, route: Array) -> void:
	var close := {}
	for c: Vector3i in route:
		if close.has(c):
			continue
		for y in range(c.y - 6, c.y + 7):
			for x in range(c.x - 6, c.x + 7):
				close[Vector3i(x, y, c.z)] = true
	var total := 0
	var off := 0
	for c: Vector3i in _next:
		total += 1
		if not close.has(c):
			off += 1
	out.off_route = float(off) / maxf(total, 1.0)


## Something out in space turns it on (§10.19): nobody walks there.
func _flown(w: String) -> bool:
	return d.meta.has("space") and (d.meta.get("props", []) as Array).any(func(o: Dictionary) -> bool: return o.has("pos") and str(o.get("wire", "")) == w)


func _comment(out: Dictionary) -> void:
	var notes: Array = out.notes
	if d.meta.has("space"):
		notes.append("Out in space: this only measures what's walked on its decks, not what's flown.")
		return
	var walk := float(Registry.movement.get("walk", 8.0))
	if out.metres < 100.0:
		notes.append("Short: the whole route is %d m, %d seconds at a run. Add rooms along the way, or send the player back through with a key." % [out.metres, out.metres / walk])
	for s: Dictionary in out.stretches.slice(0, 3):
		notes.append("Nothing happens for %d m, from %s to %s. Put a fight, a find or a view in it, or cut it." % [s.metres, _at(s.from), _at(s.to)])
	if out.gap > GAP:
		notes.append("About %s between checkpoints at the longest. An area (or a trigger with \"checkpoint\") in the middle would spare people the walk." % clock(out.gap))
	if out.metres > 250.0 and out.areas.is_empty():
		notes.append("Long enough to split into areas: they save checkpoints, name the place and keep enemies waiting until you get there.")
	for a: Dictionary in out.areas:
		if a.metres <= 0.0:
			notes.append("The route never enters the area '%s'." % a.name)
		elif a.enemies > 14:
			notes.append("'%s' has %d enemies at once. More than a dozen reads as a crowd: hold some back as a wave." % [a.name, a.enemies])
	var foes: int = out.enemies + out.wave_enemies
	if foes >= 8 and out.health * 8 < foes:
		notes.append("%d enemies and %d health or armour pickups: about one for every six is comfortable." % [foes, out.health])
	if out.off_route > 0.4:
		notes.append("%d%% of the floor is nowhere near the route. Good for secrets, otherwise it's floor nobody sees." % int(out.off_route * 100.0))


static func _at(c: Vector3i) -> String:
	return "(%d, %d%s)" % [c.x, c.y, "" if c.z == 0 else ", storey %d" % (c.z + 1)]


static func clock(sec: float) -> String:
	return "%d:%02d" % [int(sec) / 60, int(sec) % 60]


## A word for the length, from the estimated play time.
static func size_word(sec: float) -> String:
	if sec < 120.0:
		return "a skirmish"
	if sec < 300.0:
		return "short"
	if sec < 600.0:
		return "a full mission"
	return "long"


static func text(r: Dictionary) -> String:
	var l := PackedStringArray()
	l.append("%s: %d x %d cells, %d storey%s" % [r.name, r.cells[0], r.cells[1], r.cells[2], "" if r.cells[2] == 1 else "s"])
	if not (r.route as Array).is_empty():
		l.append("Route: %d m from start to finish, by way of every objective" % r.metres)
		l.append("Play time: about %s on a first visit (%s)" % [clock(r.seconds), size_word(r.seconds)])
		l.append("Enemies: %d placed%s%s" % [r.enemies, ", about %d more in waves" % r.wave_enemies if r.wave_enemies > 0 else "", ", %d of them bosses" % r.bosses if r.bosses > 1 else (", one a boss" if r.bosses == 1 else "")])
		l.append("Checkpoints: %d, at most %s apart" % [r.checkpoints, clock(r.gap)])
		if not (r.areas as Array).is_empty():
			l.append("Areas:")
			for a: Dictionary in r.areas:
				l.append("   %s: %d enemies%s, %d m of the route" % [a.name, a.enemies, " and a wave" if a.wave else "", a.metres])
	for n: String in r.notes:
		l.append("- " + n)
	if (r.notes as Array).is_empty():
		l.append("Nothing to complain about.")
	return "\n".join(l)
