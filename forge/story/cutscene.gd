class_name Cutscene
extends Node
## Plays an in-engine cutscene from a list of steps (BERT-FORGE §15.1): cuts and camera moves, spoken
## lines, walks, poses, fades, sound, and story actions, with the real level and the real characters.
## While it runs the player can't move or be hurt, enemies hold still and the HUD is hidden; then
## everything is handed back.
##
## Scenes live in Registry.cutscenes (game/defs/cutscenes.gd) or in a level's own sidecar
## ("cutscenes": {id: {...}}, which wins). Keys:
##   steps      the list below
##   on, if     start by itself on a Story event ({"event": "entered", "scene": "hub"}), if the
##              DialogueRunner conditions pass
##   once       never twice in one save (default: true for scenes with "on", else false)
##   level      the level it plays in; from anywhere else the game goes there and comes back
##   runner     who plays "player" when the scene is watched from the Scenes page (default: the chosen character)
##   skip       Esc skips (default true). Skipping still runs every story step.
##   manual     lines wait for E instead of moving on by themselves
##   bars, hud, freeze, restore   letterbox (true), keep the HUD (false), hold enemies (true), put the
##              actors back where they were at the end (false)
##   enemies    false hides the level's enemies while it plays, for a scene set after the fight
##   handheld   camera sway, 0 (default) to 1
##
## Steps are arrays, [verb, arguments..., {options}]:
##   ["cut", VIEW, {to, time, push, fov, look, follow, after}]   ["move", VIEW, seconds, {wait}]
##       look turns the camera to keep someone in the picture; follow carries it along with them,
##       walls or not, so give it a clear run
##   ["zoom", fov, seconds]  ["look", ACTOR]  ["shake", amount]  ["bars", on]
##   ["say", who, text, {time, voice, mood, wait}]  ["caption", text, seconds]  ["title", text, sub, seconds]
##   ["walk", ACTOR, PLACE, {speed, wait, direct}]  ["run", ...]  ["place", ACTOR, PLACE]
##   ["face", ACTOR, PLACE, seconds]  ["gaze", ACTOR, ACTOR | ""]  ["pose", ACTOR, name | {parts}]
##   ["anim", ACTOR, {sitting, crouching, aiming...}]  ["mood", ACTOR, name]  ["emote", ACTOR, "!"]
##   ["hold", ACTOR, {weapon | prop | vox}]  ["drop", ACTOR]  ["show", ACTOR]  ["hide", ACTOR]
##   ["spawn", name, {npc | character | enemy | model, at}]  ["remove", ACTOR]
##   ["fade", "out" | "in", seconds, color]  ["flash", seconds, color]
##   ["sound", key, {at}]  ["music", path]  ["wait", seconds]  ["together", [steps], [steps]...]
##   ["weather", kind, seconds]   (§10.14: the level needs a "weather" of some kind, "clear" will do)
##   ["if", {conditions}, [steps], [else steps]]  ["do", [dialogue actions]]  ["dialogue", id]
##   ["script", "res://my_step.gd", {options}]   (its run(scene, options) is awaited)
##   ["mission", id]  ["goto", scene path, {params}]  ["end"]
## ACTOR: "player", an NPC id, an enemy's tag, or a name given to "spawn".
## PLACE: a mark's name, "cell:x,y[,storey]", an actor (stops beside them) or [x, y, z] in metres.
## VIEW: a camera mark's name, {"at": PLACE, "look": PLACE}, or framed on people with no marks:
##   {"on": ACTOR, "size": "close" | "medium" | "full" | "wide", "angle": degrees, "height": m},
##   {"over": ACTOR, "on": ACTOR}, {"two": [ACTOR, ACTOR]}.

signal finished(skipped: bool)
signal tick                        # once a frame while running; actors and waits step on it

## Verb -> how many arguments it needs.
const VERBS := {"cut": 1, "move": 2, "zoom": 2, "look": 1, "shake": 1, "bars": 1, "say": 2, "caption": 1,
	"title": 1, "walk": 2, "run": 2, "place": 2, "face": 2, "gaze": 2, "pose": 2, "anim": 2, "mood": 2,
	"emote": 2, "hold": 2, "drop": 1, "show": 1, "hide": 1, "spawn": 2, "remove": 1, "fade": 1, "flash": 0,
	"sound": 1, "music": 1, "weather": 1, "wait": 1, "together": 1, "if": 2, "do": 1, "dialogue": 1, "script": 1,
	"mission": 1, "goto": 1, "end": 0}
## Which arguments of a step are words somebody reads (LangTexts).
const TEXT_STEPS := {"say": [2], "caption": [1], "title": [1, 2]}
## Shot sizes: how many metres of picture height they show ("close" goes by the head instead), fov.
const SIZES := {"close": [0.0, 32.0], "medium": [1.15, 34.0], "full": [2.4, 38.0], "wide": [5.2, 44.0]}
const DEFAULT_FOV := 42.0
## The longest step a scene takes in one frame, in seconds: a hitch (a first load compiling its
## shaders) holds the picture for a moment instead of swallowing a fade or a line.
const MAX_STEP := 0.1

static var current: Cutscene
static var _queue: Array = []

var id := ""
var def := {}
var replay := false                # from the scene viewer: story steps don't touch the save
var dt := 0.0
var overlay: CutsceneOverlay
var camera: Camera3D
var level: GridLevel
var actors := {}                   # name -> CutsceneActor
var clock := 0.0
var _params := {}
var _begun := false
var _skip := false
var _skip_t := -1.0
var _ended := false
var _over := false
var _advance := false
var _frozen := {}                  # enemy -> what `frozen` was
var _hidden: Array[Node3D] = []
var _hud_was := true
var _clock_was := false
var _music_was := ""
var _music_changed := false
var going := ""                    # the scene path a "goto" or "mission" step left for
# camera
var _from := {}
var _to := {}
var _cam_t := 0.0
var _cam_len := 0.0
var _look: CutsceneActor
var _follow: CutsceneActor
var _follow_at := Vector3.ZERO
var _aim := Vector3.ZERO
var _handheld := 0.0
var _shake := 0.0
var _timed: Array = []             # cuts waiting on "after": [seconds, VIEW, options]


# ================================================================== starting one

static func active() -> bool:
	return current != null and is_instance_valid(current)


static func level_now() -> GridLevel:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("level") as GridLevel if tree else null


## A scene by id: the current level's own ones first, then the game's table.
static func find(scene_id: String, lv: LevelData = null) -> Dictionary:
	if lv == null:
		var g := level_now()
		lv = g.data if g else null
	if lv:
		var own: Dictionary = lv.meta.get("cutscenes", {})
		if own.has(scene_id):
			var d: Dictionary = (own[scene_id] as Dictionary).duplicate(true)
			d["key"] = scene_id
			return d
	return Registry.cutscene(scene_id)


## Plays a scene. Returns it (await scene.finished), or null if it doesn't apply: seen already and
## "once", its "if" fails, no such scene, or an online match. While another one runs it waits its turn.
static func play(scene_id: String, params := {}) -> Cutscene:
	var d := find(scene_id)
	if d.is_empty():
		push_warning("Cutscene: no scene '%s'" % scene_id)
		return null
	if Game.flag("no-cutscenes") or Net.is_online():
		return null
	var is_replay: bool = params.get("replay", false) == true
	if not is_replay:
		if bool(d.get("once", d.has("on"))) and Story.get_flag("seen:" + scene_id) == true:
			return null
		if d.has("if") and not DialogueRunner.check(d["if"]):
			return null
	if active():
		_queue.append([scene_id, params])
		return null
	var where := str(d.get("level", ""))
	var lv := level_now()
	if where != "" and params.get("here", false) != true and (lv == null or lv.data.path != where):
		visit(scene_id, params)
		return null
	return play_data(d, params)


## Plays steps that aren't in any table.
static func play_data(d: Dictionary, params := {}) -> Cutscene:
	if active():
		return null
	var c := Cutscene.new()
	c.name = "Cutscene"
	c.id = str(d.get("key", ""))
	c.def = d
	c.replay = params.get("replay", false) == true
	c._params = params
	current = c
	var root := ModalPanel.scene_root()
	if root == null:
		root = (Engine.get_main_loop() as SceneTree).root
	root.add_child(c)
	# a scene that opens a place starts a frame later than the place does: don't let that frame show
	var lv := level_now()
	if params.get("covered", false) == true or (lv and lv.built_on == Engine.get_frames_drawn()):
		c._make_overlay()
		c.overlay.cover(true)
	return c


## Story calls this for every event: scenes with a matching "on" start by themselves.
static func on_event(event: String, data: Dictionary) -> void:
	var ids: Array = Registry.cutscene_starts.get(event, [])
	var lv := level_now()
	if lv:
		for k: String in lv.data.meta.get("cutscenes", {}):
			var od: Dictionary = lv.data.meta.cutscenes[k].get("on", {})
			if od.get("event", "") == event and not ids.has(k):
				ids = ids + [k]
	for k: String in ids:
		var on: Dictionary = find(k).get("on", {})
		if on.get("event", "") != event:
			continue
		if on.keys().all(func(q: String) -> bool: return q == "event" or str(data.get(q, "")) == str(on[q])):
			play(k)


## Goes to the scene's own level, plays it there, then goes on to params.then (a scene path) with
## params.then_params. Without them it comes back to the place we left. "replay": nothing it does
## touches the save.
static func visit(scene_id: String, params := {}) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var here := tree.current_scene
	if here is MissionScene and not params.has("then"):
		push_warning("Cutscene '%s' plays in another level: starting it here would drop the mission in progress" % scene_id)
		return
	var p := {"cutscene": scene_id, "level": str(params.get("level", find(scene_id).get("level", ""))), "replay": params.get("replay", false)}
	if params.has("runner"):
		p["runner"] = params.runner
	if params.has("then"):
		p["then"] = params.then
		p["then_params"] = params.get("then_params", {})
	elif here:
		p["then"] = here.scene_file_path
		var back := {}
		if here is HubScene:
			back = {"returning": true, "level": (here as HubScene).data.path}
		p["then_params"] = back
	Game.goto(Registry.path("cutscene_scene", "res://game/scenes/cutscene.tscn"), p)


# ================================================================== running

func _init() -> void:
	process_priority = 50          # after the characters have moved and posed


func _exit_tree() -> void:
	if current == self:
		current = null
		_queue.clear()


func _process(delta: float) -> void:
	delta = minf(delta, MAX_STEP * maxf(Engine.time_scale, 1.0))
	dt = delta
	if _over:
		overlay.advance(delta)
		if overlay.idle():
			queue_free()
		return
	if not _begun:
		_begun = true
		_perform()
		overlay.cover(false)          # the first steps have run: the shot, the places, a black start
		return
	clock += delta
	if _skip_t >= 0.0:
		_skip_t -= delta
		if _skip_t < 0.0:
			_skip = true
	for t: Array in _timed.duplicate():
		t[0] = float(t[0]) - delta
		if t[0] <= 0.0 and _timed.has(t):
			_cut(t[1], t[2])
	for a: CutsceneActor in actors.values():
		a.update()
	_hold_enemies()
	tick.emit()
	if _over:
		return
	_advance = false
	_update_camera(delta)
	overlay.advance(delta)


func _perform() -> void:
	_enter()
	await run(def.get("steps", []))
	if not _over:
		_leave()


func skipping() -> bool:
	return _skip


## Runs the rest at once behind a short dip to black. Story steps still happen, walks land where
## they were going, and a dialogue with choices still opens.
func skip() -> void:
	if _skip or _skip_t >= 0.0 or def.get("skip", true) == false:
		return
	_skip_t = 0.16
	overlay.hint(false)
	overlay.fade_to(1.0, 0.15)


func _input(e: InputEvent) -> void:
	Keys.notice(e)                # it keeps events from everyone else, Game included
	if _over or not _begun or get_tree().paused:
		return
	if e.is_action_pressed("pause") or (e.is_action_pressed("ui_cancel") and not e is InputEventJoypadButton):      # B is too easily pressed
		if def.get("skip", true) != false:
			get_viewport().set_input_as_handled()
			skip()
		return
	var go := e.is_action_pressed("interact") or e.is_action_pressed("jump") or e.is_action_pressed("ui_accept")
	if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		go = true
	if go:
		_advance = true
	# the game underneath gets no keys, apart from the function keys (editor, speed, screenshot)
	if e is InputEventKey and (e as InputEventKey).physical_keycode >= KEY_F1 and (e as InputEventKey).physical_keycode <= KEY_F12:
		return
	if e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton:
		get_viewport().set_input_as_handled()


func _make_overlay() -> void:
	if overlay == null:
		overlay = CutsceneOverlay.new()
		add_child(overlay)


func _enter() -> void:
	level = level_now()
	Game.set_reflex_scale(1.0)
	_make_overlay()
	overlay.show_bars(def.get("bars", true) != false)
	overlay.hint(def.get("skip", true) != false)
	_handheld = float(def.get("handheld", 0.0))
	if HUD.current and is_instance_valid(HUD.current):
		_hud_was = HUD.current.visible
		HUD.current.visible = def.get("hud", false) == true
	_clock_was = Life.clock_running
	Life.clock_running = false
	_music_was = Sfx.music_id()
	var old := get_viewport().get_camera_3d()
	camera = Camera3D.new()
	camera.near = 0.05
	camera.far = 800.0
	camera.cull_mask = 0xFFFFF & ~Layers.R_VIEWMODEL
	add_child(camera)
	var v := {"pos": Vector3(0, 2, 0), "basis": Basis(), "fov": DEFAULT_FOV}
	if old:
		v = {"pos": old.global_position, "basis": old.global_basis.orthonormalized(), "fov": old.fov}
	_from = v
	_to = v
	_apply(v)
	camera.current = true
	for p in get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("companion"):
		if p.has_method("enter_cutscene"):
			p.enter_cutscene()
	_hold_enemies()
	if def.get("enemies", true) == false:
		for e: Node3D in get_tree().get_nodes_in_group("enemy"):
			if e.visible:
				e.visible = false
				_hidden.append(e)


func _hold_enemies() -> void:
	if def.get("freeze", true) == false:
		return
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Enemy and not _frozen.has(e):
			_frozen[e] = (e as Enemy).frozen
			(e as Enemy).frozen = true


func _leave() -> void:
	_over = true
	_timed.clear()
	for a: CutsceneActor in actors.values():
		a.release(def.get("restore", false) == true)
		if a.spawned and a.alive():
			a.node.queue_free()
	for n in _hidden:
		if is_instance_valid(n):
			n.visible = true
	for e in _frozen:
		if is_instance_valid(e):
			(e as Enemy).frozen = _frozen[e]
	if HUD.current and is_instance_valid(HUD.current):
		HUD.current.visible = _hud_was
	Life.clock_running = _clock_was
	if _music_changed and def.get("keep_music", false) != true:
		if _music_was == "":
			Sfx.stop_music()
		else:
			Sfx.play_music(_music_was)
	for p in get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("companion"):
		if p.has_method("leave_cutscene"):
			p.leave_cutscene()
	camera.current = false
	overlay.close()
	current = null
	if not replay and id != "":
		Story.set_flag("seen:" + id)
	finished.emit(_skip)
	if not replay:
		Story.emit_event("cutscene", {"id": id, "skipped": _skip})
	while not active() and not _queue.is_empty():
		var q: Array = _queue.pop_front()
		play(q[0], q[1])


# ================================================================== steps

func run(steps: Array) -> void:
	for s in steps:
		if _ended or _over:
			return
		if s is Array and not (s as Array).is_empty():
			await _step(s)


## The options dictionary at the end of a step: only counts after the arguments the step needs.
static func options(s: Array) -> Dictionary:
	var need := int(VERBS.get(str(s[0]), 1))
	return s[s.size() - 1] if s.size() - 1 > need and s[s.size() - 1] is Dictionary else {}


## An argument by position, or `d` when it's missing or is the options dictionary.
static func _arg(s: Array, i: int, d: Variant = null) -> Variant:
	if i >= s.size() or (i == s.size() - 1 and s[i] is Dictionary and i > int(VERBS.get(str(s[0]), 1))):
		return d
	return s[i]


func _step(s: Array) -> void:
	var o := options(s)
	match str(s[0]):
		"cut":
			if o.has("after"):
				_timed.append([float(o.after), s[1], o])
			else:
				_cut(s[1], o)
		"move":
			_glide(view(s[1]), float(_arg(s, 2, 2.0)), o)
			if o.get("wait", true) != false:
				await wait(float(_arg(s, 2, 2.0)))
		"zoom":
			var v := _now()
			v["fov"] = float(s[1])
			_from = _now()
			_to = v
			_cam_t = 0.0
			_cam_len = float(_arg(s, 2, 1.0))
			if o.get("wait", true) != false:
				await wait(_cam_len)
		"look":
			_look = actor(str(s[1])) if str(s[1]) != "" else null
			if _look:
				_aim = _look.head()
		"shake":
			_shake = maxf(_shake, float(s[1]))
		"bars":
			overlay.show_bars(s[1] == true)
		"say":
			if o.get("wait", true) == false:
				_say(str(s[1]), str(s[2]), o)
			else:
				await _say(str(s[1]), str(s[2]), o)
		"caption":
			if not _skip:
				overlay.caption(DialogueRunner.fill(str(s[1])), float(_arg(s, 2, 3.0)))
		"title":
			if not _skip:
				var t := float(_arg(s, 3, 3.0))
				overlay.title(DialogueRunner.fill(str(s[1])), DialogueRunner.fill(str(_arg(s, 2, ""))), t, Color(o.get("color", "#ffffff")))
				if o.get("wait", true) != false:
					await wait(t)
		"walk", "run":
			var a := actor(str(s[1]))
			if a:
				var speed := float(o.get("speed", CutsceneActor.WALK if s[0] == "walk" else CutsceneActor.RUN))
				if o.get("wait", true) == false:
					_walk(a, s[2], speed, o)
				else:
					await _walk(a, s[2], speed, o)
		"place":
			var a := actor(str(s[1]))
			if a:
				var p := place(s[2], a)
				a.place(p.pos, float(p.yaw) if p.has("yaw") else a.yaw)
		"face":
			var a := actor(str(s[1]))
			if a:
				var time := float(_arg(s, 3, 0.4))
				var p := place(s[2], a, true)
				if o.get("wait", true) == false:
					a.turn_to(p.pos, time)
				else:
					await a.turn_to(p.pos, time)
		"gaze":
			var a := actor(str(s[1]))
			if a:
				a.take()
				a.look = actor(str(s[2])) if str(s[2]) != "" else null
		"pose":
			var a := actor(str(s[1]))
			if a:
				a.pose(s[2])
		"anim":
			var a := actor(str(s[1]))
			if a:
				a.flags(s[2])
		"mood":
			var a := actor(str(s[1]))
			if a and a.body:
				a.take()
				a.body.set_mood(str(s[2]))
		"emote":
			var a := actor(str(s[1]))
			if a:
				a.emote(str(s[2]), Color(o.get("color", "#ffc94a")), float(o.get("time", 1.2)))
		"hold":
			var a := actor(str(s[1]))
			if a:
				a.hold(s[2], str((s[2] as Dictionary).get("socket", "hand_r")))
		"drop":
			var a := actor(str(s[1]))
			if a:
				a.drop()
		"show", "hide":
			var a := actor(str(s[1]))
			if a:
				a.node.visible = s[0] == "show"
				if s[0] == "hide" and not _hidden.has(a.node):
					_hidden.append(a.node)
				elif s[0] == "show":
					_hidden.erase(a.node)
		"spawn":
			_spawn(str(s[1]), s[2])
		"remove":
			var a := actor(str(s[1]))
			if a and a.spawned:
				a.node.queue_free()
				actors.erase(str(s[1]))
		"fade":
			if not _skip:                  # skipping has its own dip to black, and _leave eases out of it
				var time := float(_arg(s, 2, 0.6))
				var a := 1.0 if str(s[1]) == "out" else 0.0
				overlay.fade_to(a, time, Color(str(_arg(s, 3, "#000000"))))
				if o.get("wait", true) != false:
					await wait(time)
					if not _skip and not _over:
						overlay.finish_fade(a)
		"flash":
			if not _skip:
				overlay.flash(Color(str(_arg(s, 2, "#ffffff"))), float(_arg(s, 1, 0.3)))
		"sound":
			if not _skip:
				if o.has("at"):
					Sfx.play_at(str(s[1]), place(o.at).pos, float(o.get("db", 0.0)))
				else:
					Sfx.play(str(s[1]), float(o.get("db", 0.0)))
		"music":
			_music_changed = true
			if str(s[1]) == "":
				Sfx.stop_music(float(_arg(s, 2, 1.0)))
			elif not _skip or def.get("keep_music", false) == true:
				Sfx.play_music(str(s[1]), float(_arg(s, 2, 1.0)))
		"weather":
			if level and level.weather and level.weather.on:
				level.weather.change(str(s[1]), float(_arg(s, 2, 4.0)))
		"wait":
			await wait(float(s[1]))
		"together":
			var left := [0]
			for i in range(1, s.size()):
				if s[i] is Array:
					left[0] += 1
			for i in range(1, s.size()):
				if s[i] is Array:
					_branch(s[i], left)
			while left[0] > 0 and not _over:
				await tick
		"if":
			if DialogueRunner.check(s[1]):
				await run(s[2])
			elif s.size() > 3 and s[3] is Array:
				await run(s[3])
		"do":
			if not replay:
				DialogueRunner.run(s[1])
		"dialogue":
			await _dialogue(str(s[1]))
		"script":
			var h: Object = (load(str(s[1])) as GDScript).new()
			await h.run(self, o)
		"mission":
			_ended = true
			if replay:
				return
			var m := Registry.mission(str(s[1]))
			_go(Registry.path("mission_scene", "res://game/scenes/mission.tscn"), {"level": m.get("level", str(s[1])), "runner": Game.runner})
		"goto":
			_ended = true
			if not replay:
				_go(str(s[1]), o)
		"end":
			_ended = true
		_:
			push_warning("Cutscene '%s': unknown step '%s'" % [id, s[0]])


func _branch(steps: Array, left: Array) -> void:
	await run(steps)
	left[0] -= 1


## Finishes the scene, then changes to another one.
func _go(path: String, params: Dictionary) -> void:
	going = path
	_leave()
	Game.goto(path, params)


## Seconds of scene time (follows the F7 / F8 speed and pausing).
func wait(t: float) -> void:
	while t > 0.0 and not _skip and not _over:
		await tick
		t -= dt


func _say(who: String, text: String, o: Dictionary) -> void:
	if _skip:
		return
	var a := actor(who, false)
	var row := Registry.npc(who)
	var nm := a.display_name() if a else str(row.get("name", who))
	var col := a.color() if a else Color(str(row.get("color", "#e8ecf4")))
	var full := DialogueRunner.fill(text)
	var manual: bool = o.get("manual", def.get("manual", false)) == true
	overlay.say(nm, col, full, manual)
	if a:
		a.take()
		if a.body:
			a.body.talking = true
			if o.has("mood"):
				a.body.set_mood(str(o.mood))
	if o.has("voice"):
		Sfx.play_voice(str(o.voice))
	var said := 0.0
	var blip := 0.0
	while overlay.line_typing and not _skip and not _over:
		await tick
		said += dt
		blip -= dt
		if blip <= 0.0 and not o.has("voice"):
			blip = 0.13
			Sfx.play("talk", -10.0)
		if _advance:
			_advance = false
			overlay.finish_typing()
	if a and a.alive() and a.body:
		a.body.talking = false
	var hold := float(o.time) - said if o.has("time") else clampf(full.length() * 0.036 + 0.7, 1.3, 5.5)
	while (manual or hold > 0.0) and not _skip and not _over:
		await tick
		hold -= dt
		if _advance:
			_advance = false
			break
	overlay.hide_line()
	if not _over:
		await wait(0.12)


## Opens a dialogue tree, choices and all, and waits for it to close. Skipping stops here: a choice
## is the player's to make.
func _dialogue(did: String) -> void:
	if replay:
		return
	overlay.hide_line()
	if _skip:
		_skip = false
		_skip_t = -1.0
		overlay.fade_to(0.0, 0.2)
		overlay.hint(def.get("skip", true) != false)
	DialogueRunner.start(did)
	while ModalPanel.any_open():
		await get_tree().process_frame


func _walk(a: CutsceneActor, where: Variant, speed: float, o: Dictionary) -> void:
	var p := place(where, a)
	await a.walk(p.pos, speed, o.get("direct", false) == true)
	if o.has("face"):
		await a.turn_to(place(o.face, a, true).pos, 0.3)
	elif p.has("yaw") and a.alive():
		await a.turn(float(p.yaw), 0.3)


# ================================================================== people and places

## A performer by name. `warn` off: a speaker who isn't in the level (a voice on the radio) is fine.
func actor(who: String, warn := true) -> CutsceneActor:
	if actors.has(who) and (actors[who] as CutsceneActor).alive():
		return actors[who]
	var n := _find_node(who)
	if n == null:
		if warn:
			push_warning("Cutscene '%s': no actor '%s' in this level" % [id, who])
		return null
	for k in actors:
		if (actors[k] as CutsceneActor).node == n:
			return actors[k]
	var a := CutsceneActor.new(self, who, n)
	actors[who] = a
	return a


func _find_node(who: String) -> Node3D:
	if who == "player":
		return get_tree().get_first_node_in_group("player") as Node3D
	for n in get_tree().get_nodes_in_group("npc"):
		if n is ForgeNPC and ((n as ForgeNPC).npc_id == who or str((n as ForgeNPC).opts.get("tag", "")) == who or (n as ForgeNPC).speaker_name() == who):
			return n
	for c: Companion in get_tree().get_nodes_in_group("companion"):
		if c.id == who:
			return c
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Enemy and (e as Enemy).tag == who and (e as Enemy).is_alive():
			return e
	return null


func stage() -> Node:
	return level.entities if level else get_parent()


func _spawn(who: String, o: Dictionary) -> void:
	var n := CutsceneStandIn.create(o)
	if n == null:
		push_warning("Cutscene '%s': can't build '%s' from %s" % [id, who, o])
		return
	n.name = "Actor_" + who
	stage().add_child(n)
	var a := CutsceneActor.new(self, who, n)
	a.spawned = true
	actors[who] = a
	a.take()
	var p := place(o.get("at", [0, 0, 0]), a)
	a.place(p.pos, float(p.yaw) if p.has("yaw") else 0.0)


func pose_def(pose: String) -> Dictionary:
	if pose == "":
		return {}
	var own: Dictionary = Registry.cutscene_poses
	if own.has(pose):
		return own[pose]
	if not CutsceneActor.POSES.has(pose):
		push_warning("Cutscene '%s': no pose '%s'" % [id, pose])
	return CutsceneActor.POSES.get(pose, {})


## Where a PLACE is: {pos, yaw?}. `who` is the actor going there: another actor's place is a step
## short of them, unless `exact` (to face them).
func place(v: Variant, who: CutsceneActor = null, exact := false) -> Dictionary:
	if v is Vector3:
		return {"pos": v}
	if v is Array and (v as Array).size() >= 3:
		return {"pos": Vector3(float(v[0]), float(v[1]), float(v[2]))}
	var s := str(v)
	if s.begins_with("cell:"):
		var c := s.substr(5).split(",")
		return {"pos": LevelData.cell_center(int(c[0]), int(c[1]), int(c[2]) if c.size() > 2 else 0)}
	var m := mark(s)
	if not m.is_empty():
		return {"pos": m.pos, "yaw": m.yaw}
	var a := actor(s, false)
	if a:
		if exact or who == null:
			return {"pos": a.pos()}
		var gap := who.pos() - a.pos()
		gap.y = 0
		gap = a.forward() if gap.length() < 0.1 else gap.normalized()
		return {"pos": a.pos() + gap * CutsceneActor.ARRIVE_GAP, "yaw": atan2(gap.x, gap.z)}
	push_warning("Cutscene '%s': no place '%s'" % [id, s])
	return {"pos": who.pos() if who else Vector3.ZERO}


## A mark placed in the level editor: {pos, yaw, pitch, fov, kind}, angles in radians.
func mark(called: String) -> Dictionary:
	return find_mark(level.data, called) if level else {}


static func find_mark(d: LevelData, called: String) -> Dictionary:
	for m: Dictionary in d.meta.get("marks", []):
		if str(m.get("name", "")) == called:
			var p: Array = m.get("pos", [0, 0, 0])
			return {"pos": Vector3(float(p[0]), float(p[1]), float(p[2])), "yaw": deg_to_rad(float(m.get("yaw", 0.0))),
				"pitch": deg_to_rad(float(m.get("pitch", 0.0))), "fov": float(m.get("fov", DEFAULT_FOV)), "kind": str(m.get("kind", "actor"))}
	return {}


## The floor under a point (so walks follow ramps and nobody floats).
func ground(p: Vector3) -> Vector3:
	if level == null:
		return p
	var hit := Combat.ray(level.get_world_3d().direct_space_state, p + Vector3.UP * 0.9, p + Vector3.DOWN * 1.4, [], Layers.WORLD)
	return Vector3(p.x, (hit.position as Vector3).y, p.z) if not hit.is_empty() else p


## The level's path from a to b, with the corners it doesn't need cut off.
func route(a: Vector3, b: Vector3) -> PackedVector3Array:
	if level == null or _clear(a, b):
		return PackedVector3Array([b])
	var path := level.find_path(a, b)
	if not path.is_empty():
		path[path.size() - 1] = b
	var out := PackedVector3Array()
	var at := a
	var i := 0
	while i < path.size():
		var j := path.size() - 1
		while j > i and not _clear(at, path[j]):
			j -= 1
		out.append(path[j])
		at = path[j]
		i = j + 1
	if out.is_empty():
		out.append(b)
	return out


func _clear(a: Vector3, b: Vector3) -> bool:
	if absf(a.y - b.y) > 0.4:
		return false
	var space := level.get_world_3d().direct_space_state
	var d := b - a
	d.y = 0
	var side := d.normalized().cross(Vector3.UP) * 0.4
	for h in [0.35, 1.2]:
		for k in [-1.0, 1.0]:
			var off: Vector3 = side * k + Vector3.UP * h
			if not Combat.ray(space, a + off, b + off, [], Layers.WORLD | Layers.SNAG).is_empty():
				return false
	return true


# ================================================================== camera

func _now() -> Dictionary:
	return {"pos": camera.global_position, "basis": camera.global_basis, "fov": camera.fov}


func _cut(v: Variant, o: Dictionary) -> void:
	_timed.clear()
	_look = null
	_follow = null
	_from = view(v)
	if o.has("fov"):
		_from["fov"] = float(o.fov)
	_to = _from
	_cam_t = 0.0
	_cam_len = float(o.get("time", 4.0))
	if o.has("to"):
		_to = view(o.to)
	elif o.has("push"):
		_to = _from.duplicate()
		_to["pos"] = (_from.pos as Vector3) - (_from.basis as Basis).z * float(o.push)
	_attach(o)
	_apply(_from)


func _glide(v: Dictionary, time: float, o: Dictionary) -> void:
	_timed.clear()
	_from = _now()
	_look = null
	_follow = null
	if o.has("fov"):
		v["fov"] = float(o.fov)
	_to = v
	_cam_t = 0.0
	_cam_len = time
	_attach(o)
	if _skip:
		_cam_t = _cam_len


func _attach(o: Dictionary) -> void:
	if o.has("look"):
		_look = actor(str(o.look))
		if _look:
			_aim = _look.head()
	if o.has("follow"):
		_follow = actor(str(o.follow))
		if _follow:
			_follow_at = _follow.pos()


func _update_camera(delta: float) -> void:
	_cam_t += delta
	var u := 1.0 if _cam_len <= 0.0 else smoothstep(0.0, 1.0, minf(_cam_t / _cam_len, 1.0))
	var v := {"pos": (_from.pos as Vector3).lerp(_to.pos, u), "basis": (_from.basis as Basis).slerp(_to.basis, u),
		"fov": lerpf(float(_from.fov), float(_to.fov), u)}
	if _follow and _follow.alive():
		v.pos += _follow.pos() - _follow_at
	if _look and _look.alive():
		_aim = _aim.lerp(_look.head(), 1.0 - exp(-9.0 * delta))
		if v.pos.distance_to(_aim) > 0.1:
			v.basis = Basis.looking_at(_aim - (v.pos as Vector3))
	if _handheld > 0.0:
		var s := Vector2(sin(clock * 0.9) + sin(clock * 2.3) * 0.4, sin(clock * 1.2 + 1.0) + sin(clock * 1.9) * 0.4) * 0.006 * _handheld
		v.basis = (v.basis as Basis) * Basis.from_euler(Vector3(s.y, s.x, 0))
	_shake = maxf(_shake - delta * 1.8, 0.0)
	var k := maxf(_shake, Game.shake_amount)
	if k > 0.0:
		v.pos += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * k * 0.07
	_apply(v)


func _apply(v: Dictionary) -> void:
	camera.global_transform = Transform3D(v.basis, v.pos)
	camera.fov = clampf(float(v.fov), 5.0, 120.0)


## Works out a VIEW: {pos, basis, fov}.
func view(v: Variant) -> Dictionary:
	if v is String:
		var m := mark(v)
		if m.is_empty():
			push_warning("Cutscene '%s': no camera mark '%s'" % [id, v])
			return _now()
		var eye: Vector3 = m.pos
		if m.kind == "actor":
			eye += Vector3.UP * 1.6
		return {"pos": eye, "basis": Basis.from_euler(Vector3(m.pitch, m.yaw, 0)), "fov": m.fov}
	var d: Dictionary = v if v is Dictionary else {}
	if d.has("at"):
		var p: Vector3 = place(d.at).pos
		var fov := float(d.get("fov", DEFAULT_FOV))
		if d.has("look"):
			var target: Vector3 = place(d.look, null, true).pos
			if d.look is String and actor(str(d.look), false):
				target = actor(str(d.look)).head()
			return _aimed(p, target, fov)
		return {"pos": p, "basis": Basis.from_euler(Vector3(deg_to_rad(float(d.get("pitch", 0.0))), deg_to_rad(float(d.get("yaw", 0.0))), 0)), "fov": fov}
	if d.has("over"):
		return _over_shoulder(d)
	if d.has("two"):
		return _two_shot(d)
	if d.has("on"):
		return _framed(d)
	return _now()


static func _aimed(from: Vector3, at: Vector3, fov: float) -> Dictionary:
	var dir := at - from
	if dir.length() < 0.01:
		dir = Vector3.FORWARD
	return {"pos": from, "basis": Basis.looking_at(dir, Vector3.UP if absf(dir.normalized().y) < 0.99 else Vector3.FORWARD), "fov": fov}


## One person: "angle" turns the camera around them from straight ahead, "height" lifts it. When
## someone else or a wall is in the way it tries further round before settling.
func _framed(d: Dictionary) -> Dictionary:
	var a := actor(str(d.on))
	if a == null:
		return _now()
	var sz: Array = SIZES.get(str(d.get("size", "medium")), SIZES.medium)
	var fov := float(d.get("fov", sz[1]))
	var hh := a.head_height()
	var show := float(sz[0]) if float(sz[0]) > 0.0 else hh * 1.9
	show = maxf(show, hh * 1.5)
	var head := a.head()
	var top := head.y + hh * 0.5
	# the target sits below the head so there's a little air above it
	var target := Vector3(head.x, top + show * 0.09 - show * 0.5, head.z)
	var dist := show / (2.0 * tan(deg_to_rad(fov * 0.5))) / (1.0 - CutsceneOverlay.BAR * 2.0)
	var angle := float(d.get("angle", 22.0))
	var best := target
	var best_score := -INF
	for off: float in [0.0, 18.0, -18.0, 36.0, -36.0, 54.0, -54.0, 75.0, -75.0]:
		var dir := a.forward().rotated(Vector3.UP, deg_to_rad(angle + off))
		var want := target + dir * dist + Vector3.UP * float(d.get("height", 0.05))
		var spot := _open_spot(target, want)
		var score := spot.distance_to(target) / dist * 2.0 - absf(off) * 0.004 - (1.5 if _blocked(spot, target, a) else 0.0)
		if score > best_score + 0.001:
			best_score = score
			best = spot
	return _aimed(best, target, fov)


## Someone other than `a` stands between the camera and what it films.
func _blocked(from: Vector3, to: Vector3, a: CutsceneActor) -> bool:
	var who: Array = get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("npc") + get_tree().get_nodes_in_group("enemy") + get_tree().get_nodes_in_group("companion")
	for o: CutsceneActor in actors.values():
		if o.alive() and not who.has(o.node):
			who.append(o.node)
	for n in who:
		var n3 := n as Node3D
		if n3 == null or n3 == a.node or not n3.is_visible_in_tree():
			continue
		var p := Geometry2D.get_closest_point_to_segment(Vector2(n3.global_position.x, n3.global_position.z), Vector2(from.x, from.z), Vector2(to.x, to.z))
		if p.distance_to(Vector2(n3.global_position.x, n3.global_position.z)) < 0.6 and absf(n3.global_position.y - a.pos().y) < 2.0:
			return true
	return false


## Past one person's shoulder to another. "side": -1 swaps shoulders. The camera moves out far enough
## that the near head never covers the far one.
func _over_shoulder(d: Dictionary) -> Dictionary:
	var a := actor(str(d.over))
	var b := actor(str(d.get("on", "")))
	if a == null or b == null:
		return _now()
	var to := b.head() - a.head()
	to.y = 0
	var gap := maxf(to.length(), 0.6)
	to = to.normalized() if to.length() > 0.05 else a.forward()
	var right := to.cross(Vector3.UP) * (-1.0 if float(d.get("side", 1.0)) < 0.0 else 1.0)
	var back := a.head_height() * 1.3 + 0.55
	var out := (a.head_width() * 0.5 + b.head_width() * 0.42 + 0.05) * (gap + back) / gap
	out = minf(out, back * 1.5)
	var from := a.head() - to * back + right * out + Vector3.UP * (a.head_height() * 0.15 + float(d.get("height", 0.0)))
	var target := b.head() + Vector3.DOWN * b.head_height() * 0.25 - right * b.head_width() * 0.35
	return _aimed(_open_spot(a.head(), from), target, float(d.get("fov", 36.0)))


## Two people side on, from whichever side has room.
func _two_shot(d: Dictionary) -> Dictionary:
	var pair: Array = d.two
	var a := actor(str(pair[0]))
	var b := actor(str(pair[1]))
	if a == null or b == null:
		return _now()
	var fov := float(d.get("fov", 34.0))
	var mid := (a.head() + b.head()) * 0.5 + Vector3.DOWN * 0.35
	var gap := a.pos() - b.pos()
	gap.y = 0
	var along := gap.normalized() if gap.length() > 0.1 else a.forward()
	var side := along.cross(Vector3.UP)
	var wide := gap.length() + maxf(a.head_height(), b.head_height()) * 1.5 + 1.0
	var aspect := 16.0 / 9.0
	var dist := maxf(wide / (2.0 * tan(deg_to_rad(fov * 0.5)) * aspect), 1.7 / (2.0 * tan(deg_to_rad(fov * 0.5))) * 1.3)
	var up := Vector3.UP * float(d.get("height", 0.15))
	var turn := deg_to_rad(float(d.get("angle", 0.0)))
	var one := mid + side.rotated(Vector3.UP, turn) * dist + up
	var two := mid - side.rotated(Vector3.UP, -turn) * dist + up
	var p1 := _open_spot(mid, one)
	var p2 := _open_spot(mid, two)
	var first: bool = p1.distance_to(mid) >= p2.distance_to(mid) - 0.05
	if d.get("side", 0) != 0:
		first = float(d.side) > 0.0
	return _aimed(p1 if first else p2, mid, fov)


## Pulls a camera spot in front of any wall between it and what it films.
func _open_spot(from: Vector3, want: Vector3) -> Vector3:
	if level == null:
		return want
	var hit := Combat.ray(level.get_world_3d().direct_space_state, from, want, [], Layers.WORLD)
	if hit.is_empty():
		return want
	return (hit.position as Vector3) - (want - from).normalized() * 0.22


# ================================================================== checking the data

## Problems in a scene's data, as sentences: unknown steps, missing arguments, marks, people,
## dialogues. `d` is the level it plays in (null: skip the checks that need one).
static func problems(scene: Dictionary, d: LevelData = null) -> Array[String]:
	var out: Array[String] = []
	if not scene.get("steps", null) is Array or (scene.steps as Array).is_empty():
		out.append("it has no steps")
		return out
	var cast := {"player": true}
	if d:
		for ch in ["N", "H"]:
			for c: Vector3i in d.find_all(ch):
				var op := d.opts(c.x, c.y, c.z)
				for k in ["npc", "tag", "name"]:
					if op.has(k):
						cast[str(op[k])] = true
		for k in d.meta.get("opts", {}):
			if (d.meta.opts[k] as Dictionary).has("tag"):
				cast[str(d.meta.opts[k].tag)] = true
	_check_steps(scene.steps, d, cast, out)
	return out


static func _check_mood(m: String, out: Array[String]) -> void:
	if not AmericanoCharacter.MOODS.has(m):
		out.append("no mood '%s'" % m)


static func _check_steps(steps: Array, d: LevelData, cast: Dictionary, out: Array[String]) -> void:
	for s in steps:
		if not s is Array or (s as Array).is_empty():
			out.append("a step isn't a list: %s" % str(s))
			continue
		var verb := str(s[0])
		if s[-1] is Dictionary and (s[-1] as Dictionary).has("mood"):
			_check_mood(str(s[-1].mood), out)
		if not VERBS.has(verb):
			out.append("unknown step '%s'" % verb)
			continue
		if (s as Array).size() - 1 < int(VERBS[verb]):
			out.append("'%s' needs %d argument%s" % [verb, VERBS[verb], "" if VERBS[verb] == 1 else "s"])
			continue
		var o := options(s)
		match verb:
			"spawn":
				cast[str(s[1])] = true
				if s[2] is Dictionary and not CutsceneStandIn.known(s[2]):
					out.append("'spawn %s' names nobody the game knows" % s[1])
				if s[2] is Dictionary and s[2].has("at"):
					_check_place(s[2].at, d, cast, out)
			"cut", "move":
				_check_view(s[1], d, cast, out)
				if o.has("to"):
					_check_view(o.to, d, cast, out)
				for k in ["look", "follow"]:
					if o.has(k):
						_check_actor(str(o[k]), d, cast, out)
			"walk", "run", "place", "face":
				_check_actor(str(s[1]), d, cast, out)
				_check_place(s[2], d, cast, out)
			"pose":
				_check_actor(str(s[1]), d, cast, out)
				if s[2] is String and s[2] != "" and not CutsceneActor.POSES.has(s[2]) and not Registry.cutscene_poses.has(s[2]):
					out.append("no pose '%s'" % s[2])
			"gaze", "anim", "mood", "emote", "hold", "drop", "show", "hide", "remove", "look":
				if str(s[1]) != "":
					_check_actor(str(s[1]), d, cast, out)
				if verb == "mood":
					_check_mood(str(s[2]), out)
			"dialogue":
				if not Registry.dialogues.has(str(s[1])):
					out.append("no dialogue '%s'" % s[1])
			"mission":
				if not Registry.missions.has(str(s[1])):
					out.append("no mission '%s'" % s[1])
			"script":
				if not ResourceLoader.exists(str(s[1])):
					out.append("no script %s" % s[1])
			"do":
				if not s[1] is Array:
					out.append("'do' needs a list of actions")
			"together":
				for i in range(1, (s as Array).size()):
					if s[i] is Array:
						_check_steps(s[i], d, cast, out)
			"if":
				for i in range(2, (s as Array).size()):
					if s[i] is Array:
						_check_steps(s[i], d, cast, out)


static func _check_actor(who: String, d: LevelData, cast: Dictionary, out: Array[String]) -> void:
	if d and not cast.has(who):
		out.append("no actor '%s' in the level" % who)


static func _check_place(v: Variant, d: LevelData, cast: Dictionary, out: Array[String]) -> void:
	if d == null or not v is String or (v as String).begins_with("cell:") or cast.has(v):
		return
	if find_mark(d, v).is_empty():
		out.append("no mark or actor '%s'" % v)


static func _check_view(v: Variant, d: LevelData, cast: Dictionary, out: Array[String]) -> void:
	if d == null:
		return
	if v is String:
		if find_mark(d, v).is_empty():
			out.append("no camera mark '%s'" % v)
		return
	if v is Dictionary:
		for k in ["on", "over"]:
			if v.has(k):
				_check_actor(str(v[k]), d, cast, out)
		for n in v.get("two", []):
			_check_actor(str(n), d, cast, out)
		for k in ["at", "look"]:
			if v.has(k):
				_check_place(v[k], d, cast, out)
