class_name MissionDirector
extends Node
## Runs a mission's objectives, waves, response timer and in-mission dialogue from the level
## sidecar. Sidecar keys:
##   objectives: [{type, id, text, stage, optional, ...}]   (see Objectives.TYPES)
##   sequential: true   -> objectives without "stage" run one after another
##   waves: {name: {count, kinds [enemy ids], interval, at ("W" | "P" | "far")}}
##   response_eta: seconds after the first shot before the response squad spawns at P
##   response: wave name used for the response squad
##   radio: [{on, cutscene, lines [[speaker, text, seconds?]], dialogue, wave, flag, event, once}]
##       on: "start" | "objective:<id>" | "stage:<n>" | "trigger:<id>" | "time:<s>" |
##           "enemies_left:<n>" | "alarm" | "hack_start" | "complete" | "fail" | any radio_event()
##       a cutscene plays first; the rest of its row (and other radio lines) wait until it ends
##   fail_on_death: true (default)
## When there are no objectives: "reach" the exit if there is one, otherwise "exterminate".

signal mission_complete
signal mission_failed(reason: String)
signal objectives_changed

var level: GridLevel
var player: ForgePlayer
var objectives: Array = []
var sequential := true
var stage := 0
var finished := false
var elapsed := 0.0
var _radio: Array = []
var _fired_radio := {}
var _pending_waves: Array = []
var _spawning := 0
var _response_t := -1.0
var _alarm := false
var _timer := -1.0


func setup(lv: GridLevel, p: ForgePlayer) -> void:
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
	TriggerZone.get_bus().fired.connect(func(id: String, _b: Node, _z: TriggerZone) -> void: radio_event("trigger:" + id))
	if player:
		player.fired.connect(_on_player_fired)
		player.died.connect(func(_p: ForgePlayer, _k: Node) -> void:
			if bool(meta.get("fail_on_death", true)):
				_fail("You were killed"))


func begin() -> void:
	# "watch": true objectives run from the start (an escort can die early) but only count at their stage
	for o: ObjectiveBase in objectives:
		if bool(o.def.get("watch", false)):
			o.start()
	_start_stage(_first_stage())
	radio_event("start")
	_push_hud()


func _first_stage() -> int:
	var s := 9999
	for o: ObjectiveBase in objectives:
		s = mini(s, o.stage)
	return s if s != 9999 else 0


func _start_stage(s: int) -> void:
	stage = s
	for o: ObjectiveBase in objectives:
		if o.stage == s and not o.active and not o.done:
			o.start()
	radio_event("stage:%d" % s)


func _process(delta: float) -> void:
	if finished or Cutscene.active():
		return
	var real := Game.real_delta(delta) * Game.speed
	elapsed += real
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
	Story.emit_event("objective_done", {"id": o.id, "mission": level.data.meta.get("id", "")})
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
		if o.stage == stage and not o.optional and not o.done:
			return
	var next := 9999
	for o: ObjectiveBase in objectives:
		if o.stage > stage and not o.done:
			next = mini(next, o.stage)
	if next == 9999:
		_complete()
	else:
		_start_stage(next)


func _complete() -> void:
	if finished:
		return
	finished = true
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
		if o.stage > stage and not o.done:
			continue
		if o.active or o.done or (o.failed and not o.optional):
			lines.append({"text": o.progress_text() if o.active else o.text, "done": o.done, "failed": o.failed, "optional": o.optional})
	HUD.set_objectives(lines)


func hud_timer(t: float) -> void:
	if HUD.current:
		HUD.current.timer_value = t


# ------------------------------------------------------------------ waves & response (§7.3)

func _on_player_fired(_pos: Vector3) -> void:
	if _alarm:
		return
	_alarm = true
	var eta := float(level.data.meta.get("response_eta", 0.0))
	if eta > 0.0:
		_response_t = eta
		HUD.toast("Shots fired: response squad en route", UiKit.WARN)


func waves_pending() -> int:
	return _spawning


## Spawns a wave by name from the sidecar "waves" table at W markers (furthest from the player).
func spawn_wave(name: Variant, at := "") -> void:
	var waves: Dictionary = level.data.meta.get("waves", {})
	var w: Dictionary = waves.get(str(name), {}) if name is String else name
	if w.is_empty():
		w = {"count": 4, "kinds": Registry.enemies.keys().slice(0, 2)}
	var where: String = w.get("at", at if at != "" else "W")
	var points := level.spawn_points(where)
	if points.is_empty():
		points = level.spawn_points("W")
	if points.is_empty():
		return
	var ppos := player.global_position if player else Vector3.ZERO
	points.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.pos as Vector3).distance_to(ppos) > (b.pos as Vector3).distance_to(ppos))
	var kinds: Array = w.get("kinds", ["grunt"])
	var count := int(w.get("count", 4))
	var interval := float(w.get("interval", 0.8))
	_spawning += count
	for i in count:
		var pt: Dictionary = points[i % mini(points.size(), int(w.get("spread", 3)))]
		var kind: String = kinds[i % kinds.size()]
		get_tree().create_timer(interval * i, false).timeout.connect(func() -> void:
			_spawning -= 1
			if finished:
				return
			var e := Enemy.create(kind, {"tag": w.get("tag", "")})
			e.wave = true
			level.entities.add_child(e)
			e.global_position = (pt.pos as Vector3) + Vector3(randf_range(-0.8, 0.8), 0.1, randf_range(-0.8, 0.8))
			if player:
				e.alert_to(player.global_position)
			Fx.burst(e, e.global_position + Vector3.UP, Vector3.UP, Color(0.7, 0.4, 1.0), 14, 3.0, 0.06, 3.0, 0.0, 0.5)
			Sfx.play_at("spawn", e.global_position))
