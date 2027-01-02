class_name MissionDirector
extends Node
## Runs a mission's objectives, waves, response timer and in-mission dialogue from the level
## sidecar. Sidecar keys:
##   objectives: [{type, id, text, stage, optional, ...}]   (see Objectives.TYPES)
##   sequential: true   -> objectives without "stage" run one after another
##   waves: {name: {count, kinds [enemy ids], interval, at ("W" | "P" | "far")}}
##   response_eta: seconds after the first shot before the response squad spawns at P
##   response: wave name used for the response squad
##   radio: [{on, cutscene, lines [[speaker, text, seconds?]], dialogue, wave, flag, event, map, once}]
##       on: "start" | "objective:<id>" | "stage:<n>" | "trigger:<id>" | "time:<s>" |
##           "area:<id>" (first visit) | "cleared:<id>" (everyone in it is dead) |
##           "phase:<enemy>:<n>" (a boss enters its second, third... phase) |
##           "down:<companion>" |
##           "enemies_left:<n>" | "alarm" | "hack_start" | "complete" | "fail" | any radio_event()
##           "switch:<wire>" (somebody has turned it on, §10.11) |
##       "wire": "gate" (or "!gate") turns that wire on (or off)
##       "map": "all", a storey ("0") or an area's id: that part goes on the player's map (§13.8)
##       a cutscene plays first; the rest of its row (and other radio lines) wait until it ends
##   fail_on_death: true (default)
##   checkpoints: true (default)   -> dying goes back to the last one: each new stage, area (§10.8) and
##       trigger cell with "checkpoint": true saves one
## When there are no objectives: "reach" the exit if there is one, otherwise "exterminate".

signal mission_complete
signal mission_failed(reason: String)
signal objectives_changed
## Somewhere worth going back to. `area` is the one just walked into, if that's what it is.
signal checkpoint_reached(label: String, area: String)
## A game in waves (WaveGame): wave `n` is dead.
signal wave_cleared(n: int)
## Something there was to do in a game of waves is done: what it pays, and which power-up comes with it.
signal goal_reached(o: ObjectiveBase)

static var current: MissionDirector      # the mission being played, for whoever wants to send for a wave

var level: GridLevel
var player: ForgePlayer          # the one at this machine
var mirror := false              # a guest's: the host runs the mission and says how it stands (take)
var objectives: Array = []
var wave := 0                    # in a game of waves: which it is...
var round_id := ""               # ...what's different about it (WaveRounds)...
var got_out := false             # ...and whether they've found the way out
var _resting := false            # a guest's: it's between two waves
var sequential := true
var stage := 0
var finished := false
var elapsed := 0.0
var _radio: Array = []
var _fired_radio := {}
var _queue: Array = []          # wave enemies still to come: {t, kind, tag, pos, area}
var _response_t := -1.0
var _alarm := false
var _hush := 0.0                # seconds before another goal is announced
var _news: Array[ObjectiveBase] = []


func _exit_tree() -> void:
	if current == self:
		current = null


func setup(lv: GridLevel, p: ForgePlayer) -> void:
	current = self
	level = lv
	player = p
	var meta := level.data.meta
	sequential = bool(meta.get("sequential", true))
	var rows: Array = meta.get("objectives", [])
	if rows.is_empty():
		rows = [{"type": "reach"}] if not level.markers.get("X", []).is_empty() else [{"type": "exterminate"}]
	var i := 0
	for r: Dictionary in rows:
		var o: ObjectiveBase
		if r.has("script") and ResourceLoader.exists(r.script):
			o = (load(r.script) as GDScript).new()
		else:
			o = Objectives.create(r.get("type", ""))
		if mirror and o:
			o = Objectives.Told.new()
		if o == null:
			push_warning("MissionDirector: unknown objective type %s" % r.get("type", ""))
			continue
		o.setup(self, r, i)
		objectives.append(o)
		i += 1
	var held: Array = rows.filter(func(r: Dictionary) -> bool: return r.get("type", "") == "waves")
	for o: ObjectiveBase in objectives:
		o.is_goal = not held.is_empty() and o.def.get("type", "") != "waves" and (o.def.has("wave") or o.def.has("after") or o.def.has("pay") or o.def.has("boon") or o.def.get("ends", false) == true)
		if o.is_goal:
			for w: ObjectiveBase in objectives:
				if w.def.get("type", "") == "waves":
					o.stage = w.stage
	_radio = (meta.get("radio", []) as Array).duplicate(true)
	TriggerZone.get_bus().fired.connect(func(id: String, _b: Node, z: TriggerZone) -> void:
		if z.checkpoint:
			checkpoint_reached.emit("", "")
		radio_event("trigger:" + id))
	if level.areas:
		level.areas.entered.connect(_on_area)
		level.areas.cleared.connect(func(a: Dictionary) -> void: radio_event("cleared:" + str(a.id)))
	level.wires.changed.connect(func(w: String, on: bool) -> void:
		if on:
			radio_event("switch:" + w))
	if player:
		player.fired.connect(_on_player_fired)
		player.died.connect(func(_p: ForgePlayer, _k: Node) -> void:
			if not player.downs:                        # with others about, MissionScene watches over who still stands
				everybody_is_dead())


func everybody_is_dead() -> void:
	if level.data.meta.get("fail_on_death", true) == true:
		_fail(Lang.later("You were killed") if not player.downs else Lang.later("Nobody is left standing"))


# ------------------------------------------------------------------ several players (§16.4)

## Everybody who plays and still stands.
func crowd() -> Array[ForgePlayer]:
	var all: Array[ForgePlayer] = [player]
	if PlayScene.here and PlayScene.here.online:
		all = PlayScene.here.people()
	return all.filter(func(p: ForgePlayer) -> bool: return is_instance_valid(p) and p.is_alive())


## Is everybody who still stands in there?
func all_in(z: TriggerZone) -> bool:
	var there := z.players_inside()
	var up := crowd()
	return not up.is_empty() and up.all(func(p: ForgePlayer) -> bool: return there.has(p))


## Something for every player's screen or ears.
func _everywhere(method: StringName, args: Array) -> void:
	if PlayScene.hosting():
		PlayScene.here.tell(method, args)


func say(text: String, color := UiKit.TEXT, time := 3.5) -> void:
	HUD.toast(text, color, time)
	_everywhere(&"_toast", [text, color, time])


func banner(big: String, small := "", color := UiKit.TEXT) -> void:
	HUD.banner(big, small, color)
	_everywhere(&"_banner", [big, small, color])


func sound(key: String) -> void:
	Sfx.play(key, -2.0, 0.0)
	_everywhere(&"_sound", [key])


func radio_line(speaker: String, text: String, secs: float) -> void:
	DialogueRunner.radio(speaker, text, secs)
	_everywhere(&"_radio", [speaker, text, secs])


func wave_over(n: int) -> void:
	round_id = ""
	wave_cleared.emit(n)
	for o: ObjectiveBase in objectives:
		if o.is_goal and o.active and o.due_wave >= 0 and n >= o.due_wave:
			o.active = false
			o.failed = true
			say(Lang.later("Too late: %s", o.text), UiKit.WARN)
			_comes_back(o)


func wave_starts(n: int, round_: String) -> void:
	wave = n
	round_id = round_
	_hush = 3.5


## The objectives that wait for a wave, or for another to be done first. What's new is said one after another, and once the
## wave has had its say.
func _start_waiting(real: float) -> void:
	_hush -= real
	if _hush <= 0.0 and not _news.is_empty():
		_hush = 3.5
		var o: ObjectiveBase = _news.pop_front()
		if o.active:
			sound("goal")
			banner(Lang.later("New goal"), o.text, UiKit.ACCENT)
	for o: ObjectiveBase in objectives:
		if o.active or o.done or o.failed or o.at_end or o.stage != stage or not _waits(o) or not _may_start(o):
			continue
		if o.def.has("within"):
			o.due_wave = maxi(wave, int(o.def.get("wave", 0))) + int(o.def.within) - 1
		o.start()
		if o.active:
			radio_event("goal:" + o.id)
			if o.is_goal:
				_news.append(o)


func _waits(o: ObjectiveBase) -> bool:
	return o.def.has("after") or o.is_goal and o.def.has("wave")


func _may_start(o: ObjectiveBase) -> bool:
	if o.is_goal and wave < int(o.def.get("wave", 0)):
		return false
	var first := str(o.def.get("after", ""))
	return first == "" or objectives.any(func(b: ObjectiveBase) -> bool: return b.id == first and b.done)


## A goal with "again" is there once more after so many waves: a new one takes its place.
func _comes_back(o: ObjectiveBase) -> void:
	if not o.def.has("again"):
		return
	var row := o.def.duplicate()
	row["wave"] = wave + int(o.def.again)
	var i := objectives.find(o)
	var n: ObjectiveBase = (load(row.script) as GDScript).new() if row.has("script") else Objectives.create(row.get("type", ""))
	n.setup(self, row, i)
	n.id = o.id
	n.stage = o.stage
	n.is_goal = true
	objectives[i] = n


## How the mission stands, for the guests.
func told() -> Dictionary:
	var list := []
	for o: ObjectiveBase in objectives:
		list.append([o.active, o.done, o.failed, _with_due(o), _told_spots(o) if o.active else []])
	var out := {"stage": stage, "timer": ceilf(HUD.current.timer_value) if HUD.current else -1.0, "objectives": list}
	if wave > 0:
		out["wave"] = wave
		out["round"] = round_id
	if wave_game() and wave_game().pause > 0.0:
		out["rest"] = true
	if got_out:
		out["out"] = true
	return out


static func _told_spots(o: ObjectiveBase) -> Array:
	if o.def.has("at") or o.def.has("area"):
		return []                     # it's in the level file, they can see for themselves
	var out := []
	for s: Dictionary in o.spots():
		if s.has("node") and not is_instance_valid(s.node):
			continue
		var t := s.duplicate()
		if t.has("node"):
			t["node"] = PlayScene.here.ref_of(s.node)
			if t.node == null:
				t.erase("node")
			else:
				t.erase("pos")            # they have one of their own to look at
		out.append(t)
	return out


## The same on a guest's side.
func take(d: Dictionary) -> void:
	stage = int(d.stage)
	wave = int(d.get("wave", 0))
	round_id = str(d.get("round", ""))
	got_out = d.get("out", false) == true
	_resting = d.get("rest", false) == true
	hud_timer(float(d.timer))
	for i in mini(objectives.size(), (d.objectives as Array).size()):
		var o := objectives[i] as Objectives.Told
		var s: Array = d.objectives[i]
		o.active = s[0]
		o.done = s[1]
		o.failed = s[2]
		o.now = s[3]
		o.where = []
		for w: Dictionary in s[4]:
			var n := PlayScene.here.deref(w.node) as Node3D if w.has("node") else null
			var r := w.duplicate()
			r.erase("node")
			if n:
				r["node"] = n
				r["pos"] = n.global_position
			if r.has("pos"):
				o.where.append(r)
	_push_hud()


func begin() -> void:
	# "watch": true objectives run from the start (an escort can die early) but only count at their stage
	for o: ObjectiveBase in objectives:
		if bool(o.def.get("watch", false)) or o.at_end:
			o.start()
	_start_stage(_first_stage())
	radio_event("start")
	_push_hud()


## Picks the mission up from a checkpoint instead of begin().
func resume(s: Dictionary) -> void:
	elapsed = float(s.elapsed)
	_alarm = s.alarm == true
	_response_t = float(s.response)
	_fired_radio = (s.radio as Dictionary).duplicate()
	_queue = (s.queue as Array).duplicate(true)
	stage = int(s.stage)
	wave = int(s.get("wave", 0))
	for o: ObjectiveBase in objectives:
		var was: Dictionary = s.objectives.get(o.id, {})
		o.done = was.get("done", false) == true
		o.failed = was.get("failed", false) == true
	for o: ObjectiveBase in objectives:
		var was: Dictionary = s.objectives.get(o.id, {})
		if was.get("active", false) == true:
			o.start()
			o.due_wave = int(was.get("due", -1))
			if o.active and was.has("state"):
				o.load_state(was.state)
	_push_hud()


func save_state() -> Dictionary:
	var objs := {}
	for o: ObjectiveBase in objectives:
		objs[o.id] = {"done": o.done, "failed": o.failed, "active": o.active}
		if o.active:
			objs[o.id]["state"] = o.save_state()
			objs[o.id]["due"] = o.due_wave
	return {"stage": stage, "wave": wave, "elapsed": elapsed, "alarm": _alarm, "response": _response_t, "radio": _fired_radio.duplicate(),
		"queue": _queue.duplicate(true), "objectives": objs}


## Walking into an area: the checkpoint comes first, so going back to it plays everything after again.
func _on_area(a: Dictionary) -> void:
	if finished:
		return
	var id := str(a.id)
	if str(a.get("name", "")) != "":
		say(str(a.name), UiKit.ACCENT, 3.5)
	if a.get("checkpoint", true) == true:
		checkpoint_reached.emit(str(a.get("name", "")), id)
	if str(a.get("wave", "")) != "":
		spawn_wave(str(a.wave))
	radio_event("area:" + id)


func _first_stage() -> int:
	var s := 9999
	for o: ObjectiveBase in objectives:
		if not o.at_end:
			s = mini(s, o.stage)
	return s if s != 9999 else 0


func _start_stage(s: int) -> void:
	stage = s
	for o: ObjectiveBase in objectives:
		if o.stage == s and not o.active and not o.done and not o.failed and not _waits(o):
			o.start()
	radio_event("stage:%d" % s)
	if s != _first_stage():
		checkpoint_reached.emit("", "")


func _process(delta: float) -> void:
	if finished or Cutscene.active():
		return
	var real := Game.real_delta(delta) * Game.speed
	elapsed += real
	if mirror:
		return
	_send_waves(delta)
	_start_waiting(real)
	for o: ObjectiveBase in objectives.duplicate():
		if o.active and not finished:
			o.tick(real)
	_tick_radio_timers()
	if _response_t > 0.0:
		_response_t -= real
		hud_timer(_response_t)
		if _response_t <= 0.0:
			hud_timer(-1.0)
			radio_event("alarm")
			spawn_wave(level.data.meta.get("response", "response"), "P")
	_push_hud()


func _tick_radio_timers() -> void:
	for i in _radio.size():
		var r: Dictionary = _radio[i]
		var on: String = r.get("on", "")
		if on.begins_with("time:") and elapsed >= float(on.substr(5)):
			_fire_radio(i)
		elif on.begins_with("enemies_left:"):
			var n := int(on.substr(13))
			if get_tree().get_nodes_in_group("enemy").size() <= n and elapsed > 1.0:
				_fire_radio(i)


## Fires every radio entry listening for this event.
func radio_event(ev: String) -> void:
	if mirror:
		return
	for i in _radio.size():
		if (_radio[i] as Dictionary).get("on", "") == ev:
			_fire_radio(i)
	Story.emit_event("mission_radio", {"on": ev})


func _fire_radio(i: int) -> void:
	var r: Dictionary = _radio[i]
	if bool(r.get("once", true)) and _fired_radio.has(i):
		return
	_fired_radio[i] = true
	if r.has("cutscene"):
		Cutscene.play(str(r.cutscene))
	if Cutscene.active():
		await Cutscene.current.finished
	if r.has("flag"):
		Story.set_flag(r.flag)
	if r.has("event"):
		Story.emit_event(r.event, {})
	if r.has("wave"):
		spawn_wave(r.wave)
	if r.has("wire"):
		level.wires.turn(str(r.wire).trim_prefix("!"), not str(r.wire).begins_with("!"))
	if r.has("map") and Wayfinder.current:
		Wayfinder.current.seen.reveal(str(r.map))
		say("Your map has something new", UiKit.ACCENT)
		_everywhere(&"_reveal", [str(r.map)])
	var lines: Array = r.get("lines", [])
	if r.has("dialogue"):
		if PlayScene.here and PlayScene.here.online:         # nobody stops to talk while the others are being shot at
			lines = DialogueRunner.aloud(str(r.dialogue)) + lines
		else:
			DialogueRunner.start(r.dialogue)
	var delay := float(r.get("delay", 0.0))
	for l in lines:
		var line: Array = l
		var secs := float(line[2]) if line.size() > 2 else clampf(str(line[1]).length() * 0.06, 2.5, 7.0)
		var spk := str(line[0])
		var txt := str(line[1])
		if delay <= 0.0:
			radio_line(spk, txt, secs)
		else:
			get_tree().create_timer(delay, false).timeout.connect(func() -> void: radio_line(spk, txt, secs))
		delay += secs


# ------------------------------------------------------------------ objectives

func on_objective_done(o: ObjectiveBase) -> void:
	sound("objective")
	say(Lang.later("Objective complete: %s", o.text), UiKit.OK)
	radio_event("objective:" + o.id)
	level.wires.turn(str(o.def.get("wire", "")) if o.def.get("type", "") != "switch" else "", true)
	Story.emit_event("objective_done", {"id": o.id, "mission": level.data.meta.get("id", ""), "optional": o.optional or o.is_goal})
	_everywhere(&"_done", [o.id, o.optional or o.is_goal])
	if o.is_goal:
		goal_reached.emit(o)
		if o.def.get("ends", false) == true:
			got_out = true
			_complete()
			return
		_comes_back(o)
	_check_stage()
	objectives_changed.emit()


func on_objective_failed(o: ObjectiveBase, reason: String) -> void:
	if o.optional or o.is_goal:
		say(Lang.later("Optional objective failed: %s", o.text) if not o.is_goal else Lang.later("Too late: %s", o.text), UiKit.WARN)
		_comes_back(o)
		_check_stage()
		return
	_fail(reason if reason != "" else Lang.later("Objective failed: %s", o.text))


func _check_stage() -> void:
	for o: ObjectiveBase in objectives:
		if o.stage == stage and not o.optional and not o.is_goal and not o.done and not o.at_end:
			return
	var next := 9999
	for o: ObjectiveBase in objectives:
		if o.stage > stage and not o.optional and not o.done and not o.at_end and not o.is_goal:
			next = mini(next, o.stage)
	if next == 9999:
		_complete()
	else:
		_start_stage(next)


func _complete() -> void:
	if finished:
		return
	finished = true
	for o: ObjectiveBase in objectives:
		if o.at_end and o.active:
			o.complete()
	radio_event("complete")
	if Cutscene.active():           # an ending scene comes before the results screen
		await Cutscene.current.finished
	mission_complete.emit()


func _fail(reason: String) -> void:
	if finished:
		return
	finished = true
	Sfx.play("fail", 0.0, 0.0)
	radio_event("fail")
	if Cutscene.active():
		await Cutscene.current.finished
	mission_failed.emit(reason)


func _push_hud() -> void:
	var lines := []
	for o: ObjectiveBase in objectives:
		if o.stage > stage and not o.done and not o.at_end or o.is_goal and not o.active:
			continue
		if o.done and o.stage < stage - 1:          # long done: the list would fill half the screen
			continue
		if o.active or o.done or (o.failed and not o.optional):
			lines.append({"text": _with_due(o), "done": o.done, "failed": o.failed, "optional": o.optional or o.is_goal})
	HUD.set_objectives(lines)


func _with_due(o: ObjectiveBase) -> String:
	var t := o.progress_text() if o.active else o.text
	if o.due_wave < 0 or not o.active:
		return t
	return Lang.later("%s (until wave %d is over)", [t, o.due_wave])


func hud_timer(t: float) -> void:
	if HUD.current:
		HUD.current.timer_value = t


# ------------------------------------------------------------------ waves & response (§7.3)

## The alarm rings (Stealth): the radio lines on "alarm", and the response squad if there is one and it isn't coming already.
func raise_alarm() -> void:
	radio_event("alarm")
	if not _alarm:
		_send_for_help()


func _on_player_fired(_pos: Vector3) -> void:
	if not mirror and not _alarm and not level.stealth.on:          # where the point is to sneak, a shot is only as bad as who hears it
		_send_for_help()


func _send_for_help() -> void:
	_alarm = true
	var eta := float(level.data.meta.get("response_eta", 0.0))
	if eta > 0.0:
		_response_t = eta
		say("Shots fired: response squad en route", UiKit.WARN)


func waves_pending() -> int:
	return _queue.size()


## The game of waves that's being played here, null in any other mission.
func wave_game() -> WaveGame:
	for o in objectives:
		if o is WaveGame and o.active:
			return o
	return null


## How a game of waves stands: {"rest": seconds until the next one comes, 0 in the middle of one}. {} in any other mission, or once it's over.
func wave_stands() -> Dictionary:
	if mirror:
		return {"rest": maxf(HUD.current.timer_value - 0.5, 0.05) if _resting and HUD.current else 0.0} if _resting or wave > 0 else {}
	var w := wave_game()
	return {"rest": w.pause} if w else {}


## Spawns a wave by name from the sidecar "waves" table: at the W markers of the area the player is in if
## it has any, otherwise at the ones furthest away. "at": "P" uses the response squad's markers.
## Returns how many are coming. `tag`: marks them all, whatever the wave says.
func spawn_wave(which: Variant, at := "", tag := "") -> int:
	if mirror:
		return 0
	var waves: Dictionary = level.data.meta.get("waves", {})
	var w: Dictionary = waves.get(str(which), {}) if which is String else which
	if w.is_empty():
		w = {"count": 4, "kinds": Registry.enemies.keys().slice(0, 2)}
	var where: String = w.get("at", at if at != "" else "W")
	var points := level.spawn_points(where)
	if points.is_empty():
		points = level.spawn_points("W")
	if points.is_empty():
		return 0
	var up := crowd()
	var ppos: Vector3 = up.pick_random().global_position if not up.is_empty() else (player.global_position if player else Vector3.ZERO)
	points = _near_the_action(points, ppos)
	points.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.pos as Vector3).distance_to(ppos) > (b.pos as Vector3).distance_to(ppos))
	var kinds: Array = w.get("kinds", ["grunt"])
	var interval := float(w.get("interval", 0.8))
	var many := _how_many(int(w.get("count", 4)))
	for i in many:
		var pt: Dictionary = points[i % mini(points.size(), int(w.get("spread", 3)))]
		_queue.append({"t": interval * i, "kind": kinds[i % kinds.size()], "tag": tag if tag != "" else str(w.get("tag", "")), "pos": pt.pos,
			"area": str(LevelAreas.of(level.data, pt.cell).get("id", ""))})
	_expect()
	return many


## The size of a wave, as hard as the player wants it. Never fewer where a count has to be killed: there might
## not be enough to go round.
func _how_many(count: int) -> int:
	var k := Difficulty.of("wave_size") * Coop.toughness(PlayScene.here.people().size() if PlayScene.here and PlayScene.here.online else 1)
	if k < 1.0 and objectives.any(func(o: ObjectiveBase) -> bool: return o is Objectives.Exterminate and o.def.has("count") and not o.done):
		k = 1.0
	return maxi(roundi(count * k), 1) if count > 0 else 0


## Are any with this tag still on their way?
func expects(tag: String) -> bool:
	var w := wave_game()
	return _queue.any(func(q: Dictionary) -> bool: return q.tag == tag) or w != null and w.coming.any(func(c: Dictionary) -> bool: return c.get("tag", "") == tag)


## A wave that has to cross a long level to reach you is no wave: once a level has areas, the one you're
## in comes first, and failing that whatever is close by.
func _near_the_action(points: Array, ppos: Vector3) -> Array:
	var here := LevelAreas.of(level.data, LevelData.world_to_cell(ppos))
	if not here.is_empty():
		var inside := points.filter(func(p: Dictionary) -> bool: return LevelAreas.holds(here, p.cell))
		if not inside.is_empty():
			return inside
	if level.areas == null or level.areas.list.is_empty():
		return points
	var close := points.filter(func(p: Dictionary) -> bool: return (p.pos as Vector3).distance_to(ppos) < 60.0)
	if not close.is_empty():
		return close
	var by_distance := points.duplicate()
	by_distance.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.pos as Vector3).distance_to(ppos) < (b.pos as Vector3).distance_to(ppos))
	return by_distance.slice(0, 3)


## A sealed area stays shut while part of its wave is still to come.
func _expect() -> void:
	if level.areas == null:
		return
	for a: Dictionary in level.areas.list:
		var id := str(a.id)
		level.areas.expect(id, _queue.any(func(q: Dictionary) -> bool: return q.area == id))


func _send_waves(delta: float) -> void:
	if _queue.is_empty():
		return
	for q: Dictionary in _queue:
		q.t = float(q.t) - delta
	for q: Dictionary in _queue.filter(func(q: Dictionary) -> bool: return q.t <= 0.0):
		_queue.erase(q)
		var e := Enemy.create(q.kind, {"tag": q.tag})
		e.wave = true
		e.area = q.area
		level.entities.add_child(e)
		e.global_position = (q.pos as Vector3) + Vector3(randf_range(-0.8, 0.8), 0.1, randf_range(-0.8, 0.8))
		var up := crowd()
		if player:
			e.alert_to((up.pick_random() as ForgePlayer).global_position if not up.is_empty() else player.global_position)
		Fx.burst(e, e.global_position + Vector3.UP, Vector3.UP, Color(0.7, 0.4, 1.0), 14, 3.0, 0.06, 3.0, 0.0, 0.5)
		Sfx.play_at("spawn", e.global_position)
	_expect()
