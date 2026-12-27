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

static var current: MissionDirector      # the mission being played, for whoever wants to send for a wave

var level: GridLevel
var player: ForgePlayer
var objectives: Array = []
var sequential := true
var stage := 0
var finished := false
var elapsed := 0.0
var _radio: Array = []
var _fired_radio := {}
var _queue: Array = []          # wave enemies still to come: {t, kind, tag, pos, area}
var _response_t := -1.0
var _alarm := false
var _timer := -1.0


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
		if o == null:
			push_warning("MissionDirector: unknown objective type %s" % r.get("type", ""))
			continue
		o.setup(self, r, i)
		objectives.append(o)
		i += 1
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
			if bool(meta.get("fail_on_death", true)):
				_fail("You were killed"))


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
	for o: ObjectiveBase in objectives:
		var was: Dictionary = s.objectives.get(o.id, {})
		o.done = was.get("done", false) == true
		o.failed = was.get("failed", false) == true
	for o: ObjectiveBase in objectives:
		var was: Dictionary = s.objectives.get(o.id, {})
		if was.get("active", false) == true:
			o.start()
			if o.active and was.has("state"):
				o.load_state(was.state)
	_push_hud()


func save_state() -> Dictionary:
	var objs := {}
	for o: ObjectiveBase in objectives:
		objs[o.id] = {"done": o.done, "failed": o.failed, "active": o.active}
		if o.active:
			objs[o.id]["state"] = o.save_state()
	return {"stage": stage, "elapsed": elapsed, "alarm": _alarm, "response": _response_t, "radio": _fired_radio.duplicate(),
		"queue": _queue.duplicate(true), "objectives": objs}


## Walking into an area: the checkpoint comes first, so going back to it plays everything after again.
func _on_area(a: Dictionary) -> void:
	if finished:
		return
	var id := str(a.id)
	if str(a.get("name", "")) != "":
		HUD.toast(str(a.name), UiKit.ACCENT, 3.5)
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
		if o.stage == s and not o.active and not o.done and not o.failed:
			o.start()
	radio_event("stage:%d" % s)
	if s != _first_stage():
		checkpoint_reached.emit("", "")


func _process(delta: float) -> void:
	if finished or Cutscene.active():
		return
	var real := Game.real_delta(delta) * Game.speed
	elapsed += real
	_send_waves(delta)
	for o: ObjectiveBase in objectives:
		if o.active:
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
		HUD.toast("Your map has something new", UiKit.ACCENT)
	if r.has("dialogue"):
		DialogueRunner.start(r.dialogue)
	var lines: Array = r.get("lines", [])
	var delay := float(r.get("delay", 0.0))
	for l in lines:
		var line: Array = l
		var secs := float(line[2]) if line.size() > 2 else clampf(str(line[1]).length() * 0.06, 2.5, 7.0)
		var spk := str(line[0])
		var txt := str(line[1])
		if delay <= 0.0:
			DialogueRunner.radio(spk, txt, secs)
		else:
			get_tree().create_timer(delay, false).timeout.connect(func() -> void: DialogueRunner.radio(spk, txt, secs))
		delay += secs


# ------------------------------------------------------------------ objectives

func on_objective_done(o: ObjectiveBase) -> void:
	Sfx.play("objective", -2.0, 0.0)
	HUD.toast("Objective complete: " + o.text, UiKit.OK)
	radio_event("objective:" + o.id)
	level.wires.turn(str(o.def.get("wire", "")) if o.def.get("type", "") != "switch" else "", true)
	Story.emit_event("objective_done", {"id": o.id, "mission": level.data.meta.get("id", ""), "optional": o.optional})
	_check_stage()
	objectives_changed.emit()


func on_objective_failed(o: ObjectiveBase, reason: String) -> void:
	if o.optional:
		HUD.toast("Optional objective failed: " + o.text, UiKit.WARN)
		_check_stage()
		return
	_fail(reason if reason != "" else "Objective failed: " + o.text)


func _check_stage() -> void:
	for o: ObjectiveBase in objectives:
		if o.stage == stage and not o.optional and not o.done and not o.at_end:
			return
	var next := 9999
	for o: ObjectiveBase in objectives:
		if o.stage > stage and not o.done and not o.at_end:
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
		if o.stage > stage and not o.done and not o.at_end:
			continue
		if o.active or o.done or (o.failed and not o.optional):
			lines.append({"text": o.progress_text() if o.active else o.text, "done": o.done, "failed": o.failed, "optional": o.optional})
	HUD.set_objectives(lines)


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
	if not _alarm and not level.stealth.on:          # where the point is to sneak, a shot is only as bad as who hears it
		_send_for_help()


func _send_for_help() -> void:
	_alarm = true
	var eta := float(level.data.meta.get("response_eta", 0.0))
	if eta > 0.0:
		_response_t = eta
		HUD.toast("Shots fired: response squad en route", UiKit.WARN)


func waves_pending() -> int:
	return _queue.size()


## Spawns a wave by name from the sidecar "waves" table: at the W markers of the area the player is in if
## it has any, otherwise at the ones furthest away. "at": "P" uses the response squad's markers.
## Returns how many are coming. `tag`: marks them all, whatever the wave says.
func spawn_wave(name: Variant, at := "", tag := "") -> int:
	var waves: Dictionary = level.data.meta.get("waves", {})
	var w: Dictionary = waves.get(str(name), {}) if name is String else name
	if w.is_empty():
		w = {"count": 4, "kinds": Registry.enemies.keys().slice(0, 2)}
	var where: String = w.get("at", at if at != "" else "W")
	var points := level.spawn_points(where)
	if points.is_empty():
		points = level.spawn_points("W")
	if points.is_empty():
		return 0
	var ppos := player.global_position if player else Vector3.ZERO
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
	var k := Difficulty.of("wave_size")
	if k < 1.0 and objectives.any(func(o: ObjectiveBase) -> bool: return o is Objectives.Exterminate and o.def.has("count") and not o.done):
		k = 1.0
	return maxi(roundi(count * k), 1) if count > 0 else 0


## Are any with this tag still on their way?
func expects(tag: String) -> bool:
	return _queue.any(func(q: Dictionary) -> bool: return q.tag == tag)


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
		if player:
			e.alert_to(player.global_position)
		Fx.burst(e, e.global_position + Vector3.UP, Vector3.UP, Color(0.7, 0.4, 1.0), 14, 3.0, 0.06, 3.0, 0.0, 0.5)
		Sfx.play_at("spawn", e.global_position)
	_expect()
