class_name Hints
extends Node
## Tutorial prompts (BERT-FORGE §13.7): a line with the player's own keys in it, shown when it's of use and
## gone as soon as they have done what it says. Whoever knows something already is never told.
##
## Rows come from the level's sidecar ("hints": [...]), from trigger cells ("hint": text, "hint_do": ...), and
## for the whole game from the manifest's "hints" table (HINTS):
##   text    "Hold {key:sprint} to run". \n starts a second line
##   on      when to show it, one of the mission's events: "start" | "trigger:<id>" | "area:<id>" |
##           "objective:<id>" | "stage:<n>"... (the "on" of a radio line)
##   when    or a situation instead: see WHEN. A game-wide row needs one of these
##   do      what the player has to do, one or a list: a key's action ("jump", "interact", "ability_1"), one of
##           DOING, "kill", "trigger:<id>", "objective:<id>", "switch:<wire>" or "event:<story event>". Nothing: it goes by itself
##   count   how many times (1)             late   seconds to wait first; done by then, it never shows
##   time    seconds it stays up at most    again  true: shown every time, not only until the player has got it
##   riding  a vehicle's id: it waits until they sit in one of those, and goes away when they get out
##   id      its name in the file of what this player knows; made up from the level and its place if left out

const SETTING := "hints"
## Doing these for so long, or so far, counts as having done them: metres, radians, seconds. The rest is once.
const DOING := {"move": 4.0, "look": 1.2, "sprint": 0.6, "aim": 0.4, "swim": 0.6, "climb": 0.5,
	"slide": 1.0, "mantle": 1.0, "hurdle": 1.0, "roll": 1.0, "wall_kick": 1.0, "reflex": 1.0, "dive": 1.0, "zipline": 1.0, "hook": 1.0, "takedown": 1.0, "carry": 1.0,
	"claw": 1.0, "claw_throw": 1.0, "claw_tear": 1.0, "lock": 1.0}
const WHEN := ["hurt", "empty", "dry", "hunted", "ladder", "zipline", "hook", "water", "under_water", "companion", "companion_down", "lost", "noticed", "behind", "body", "alarm", "cold", "hot", "hungry", "thirsty"]
const GAP := 0.5                 # between one prompt and the next
const STAYS := {true: 14.0, false: 6.0}       # with something to do, and without

static var current: Hints
static var save_path := "user://hints.dat"
static var _known := {}
static var _read_from := ""

var player: Node3D
var level: GridLevel
var card: HintCard
var rows: Array = []             # of {row, id, sidecar, state: "" | "due" | "over", late, did {}, shown}
var now := {}
var _t := 0.0
var _gap := 0.0
var _events := {}                # what has happened since the last look
var _was := {}
var _look_t := 0.0


# ------------------------------------------------------------------ what this player knows

static func known(id: String) -> bool:
	_load()
	return _known.has(id)


static func learn(id: String) -> void:
	_load()
	_known[id] = true
	SafeFile.write(save_path, _known)


## Everything from the beginning.
static func forget_all() -> void:
	_known = {}
	_read_from = save_path
	SafeFile.remove(save_path)


## Reads the file again (another slot).
static func read_again() -> void:
	_read_from = ""


static func _load() -> void:
	if _read_from == save_path:
		return
	_read_from = save_path
	_known = SafeFile.read(save_path)


# ------------------------------------------------------------------ setting up

func _exit_tree() -> void:
	if current == self:
		current = null
	if is_instance_valid(card):
		card.queue_free()


## `done`: ids this mission has already been through (a checkpoint).
func setup(lv: GridLevel, p: Node3D, hud: HUD, done: Array = []) -> void:
	current = self
	level = lv
	player = p
	card = HintCard.new()
	hud.root.add_child(card)
	for r: Dictionary in of_level(lv.data):
		_add(r, true, done)
	var place := "hub" if lv.data.mode() == "hub" else "mission"
	for r: Dictionary in Registry.hints:
		if str(r.get("in", "mission")) == place:
			_add(r, false, done)
	Story.event_fired.connect(_on_story)
	TriggerZone.get_bus().fired.connect(_on_trigger)


## The sidecar's rows and those of its trigger cells, each with an id.
static func of_level(d: LevelData) -> Array:
	var level_id := str(d.meta.get("id", d.path.get_file().get_basename()))
	var out := []
	var i := 0
	for r: Dictionary in d.meta.get("hints", []):
		out.append(({"id": "%s#%d" % [level_id, i]} as Dictionary).merged(r, true))
		i += 1
	for k: String in d.meta.get("opts", {}):
		var o: Dictionary = d.meta.opts[k]
		if str(o.get("hint", "")) != "":
			var c := LevelData.parse_key(k)
			var r := {"id": "%s@%s" % [level_id, k], "text": o.hint, "on": "trigger:" + str(o.get("trigger", "t_%d_%d_%d" % [c.z, c.x, c.y]))}
			if str(o.get("hint_do", "")) != "":
				r["do"] = o.hint_do
			out.append(r)
	return out


func _add(r: Dictionary, sidecar: bool, done: Array) -> void:
	var id := str(r.get("id", r.get("text", "")))
	var over: bool = done.has(id) or (r.get("again", false) != true and known(id))
	rows.append({"row": r, "id": id, "sidecar": sidecar, "state": "over" if over else "", "late": float(r.get("late", 0.0)), "did": {}, "shown": 0})


## One that isn't in any table, right now.
func tell(r: Dictionary) -> void:
	_add(r, true, [])
	rows[-1].state = "due"


## They did something no key of the character's own does (looking for the way, opening the map).
func did(what: String) -> void:
	_events[what] = 1.0


func save_state() -> Array:
	return rows.filter(func(h: Dictionary) -> bool: return h.state == "over").map(func(h: Dictionary) -> String: return h.id)


## What's wrong with a row, "" if nothing. For the validator and the tests.
static func problem(r: Dictionary) -> String:
	if str(r.get("text", "")) == "":
		return "it has no text"
	for k: String in r:
		if not k in ["id", "text", "on", "when", "do", "count", "late", "time", "again", "in", "riding"]:
			return "'%s' means nothing here" % k
	if r.has("riding") and Registry.vehicle(str(r.riding)).is_empty():
		return "there's no vehicle '%s'" % r.riding
	var when := str(r.get("when", ""))
	if when != "" and not WHEN.has(when) and not when.begins_with("flag:"):
		return "there's no situation called '%s'" % when
	if when == "" and str(r.get("on", "")) == "":
		return "nothing says when to show it (\"on\" or \"when\")"
	for d: String in _things(r):
		if not (DOING.has(d) or d == "kill" or Keys.actions().has(d) or d.get_slice(":", 0) in ["trigger", "objective", "switch", "event"]):
			return "nobody can do '%s'" % d
	var m := RegEx.create_from_string("\\{key:(\\w+)\\}")
	for hit in m.search_all(str(r.text)):
		if hit.get_string(1) != "move" and not Keys.actions().has(hit.get_string(1)):
			return "there's no key for '%s'" % hit.get_string(1)
	return ""


static func _things(r: Dictionary) -> Array:
	var d: Variant = r.get("do", [])
	return d if d is Array else ([] if str(d) == "" else [str(d)])


# ------------------------------------------------------------------ what happens

func _on_story(ev: String, d: Dictionary) -> void:
	_events["event:" + ev] = 1.0
	if ev == "enemy_killed":
		_events["kill"] = float(_events.get("kill", 0.0)) + 1.0
	elif ev == "switch" and d.get("on", false) == true:
		_events["switch:" + str(d.id)] = 1.0
	elif ev == "mission_radio":
		_events[str(d.on)] = 1.0


func _on_trigger(id: String, _b: Node, _z: TriggerZone) -> void:
	_events["trigger:" + id] = 1.0


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var on: bool = Game.settings.get(SETTING, true) == true
	if not on or player.get("dead") == true or Cutscene.active() or ModalPanel.any_open() or (MissionDirector.current and MissionDirector.current.finished):
		card.show_up(false)
		_watch(delta)
		_events.clear()
		return
	var real := delta / maxf(Game.world_time_scale(), 0.01)
	var done := _watch(real)
	done.merge(_events)
	_events = {}
	_look_t -= real
	for h: Dictionary in rows:
		if h.state == "over":
			continue
		var r: Dictionary = h.row
		if h.state == "" and r.has("on") and done.has(str(r.on)):
			h.state = "due"
		if h.state == "due" and h != now:
			h.late -= real
		# a level's prompt is about something here and now; a general one is about knowing how
		if h.state == "due" or not h.sidecar:
			for d: String in done:
				h.did[d] = float(h.did.get(d, 0.0)) + float(done[d])
			if _has_done(h):
				_finish(h, h == now)
	if not now.is_empty() and not _fits(now.row):
		now.late = 1.0                   # later, when they're back in
		now = {}
		_gap = GAP
		card.goodbye(false)
	if not now.is_empty():
		_t -= real
		if _t <= 0.0:
			_finish(now, false)
	else:
		_gap -= real
		if _gap <= 0.0:
			_next()
	card.show_up(not now.is_empty())


func _has_done(h: Dictionary) -> bool:
	var things := _things(h.row)
	if things.is_empty():
		return false
	for d: String in things:
		if float(h.did.get(d, 0.0)) < float(DOING.get(d, 1.0)) * float(h.row.get("count", 1)):
			return false
	return true


func _next() -> void:
	for h: Dictionary in rows:
		if h.state == "due" and h.late <= 0.0 and _fits(h.row):
			_show(h)
			return
	if _look_t > 0.0:
		return
	_look_t = 0.25
	for h: Dictionary in rows:
		if h.state == "" and h.row.has("when") and _is(str(h.row.when)) and _fits(h.row):
			_show(h)
			return


func _fits(r: Dictionary) -> bool:
	if not r.has("riding"):
		return true
	var p := player as ForgePlayer
	return p != null and p.ride.on != null and p.ride.on.id == str(r.riding)


func _show(h: Dictionary) -> void:
	now = h
	h.shown += 1
	h.state = "due"
	_t = float(h.row.get("time", STAYS[not _things(h.row).is_empty()]))
	card.say(str(h.row.text))
	Sfx.play("ui_hover", -2.0, 0.0)


## `got`: they did it, so it goes with a tick. Otherwise its time ran out: a general one may come once more.
func _finish(h: Dictionary, got: bool) -> void:
	var knows := got or _has_done(h) or _things(h.row).is_empty()
	h.state = "over" if knows or h.sidecar or h.shown >= 2 else ""
	h.did = {}
	if knows and h.row.get("again", false) != true:
		learn(h.id)
	if h == now:
		now = {}
		_gap = GAP + (0.5 if got else 0.0)
		card.goodbye(got)
		if got:
			Sfx.play("beep", -10.0, 0.0)


# ------------------------------------------------------------------ watching the player

func _watch(real: float) -> Dictionary:
	var out := {}
	var p := player
	var at := p.global_position
	var facing := Vector2(float(p.get("yaw")), float(p.get("pitch")))
	if _was.has("at"):
		var step := Vector2(at.x - _was.at.x, at.z - _was.at.z).length()
		if step > 0.0 and step < 1.0:
			out["move"] = step
		var turn := (facing - (_was.facing as Vector2)).length()
		if turn > 0.0 and turn < 1.0:
			out["look"] = turn
	_was["at"] = at
	_was["facing"] = facing
	var input: ActorInput = p.get("input")
	for b: String in input.pressed:
		if not DOING.has(b):
			out[b] = 1.0
	var f := p as ForgePlayer
	if f == null:
		return out
	if f.sprint_on() and f.hspeed() > 3.0:
		out["sprint"] = real
	if f.swim.active:
		out["swim"] = real
		if f.swim.under and _was.get("under") != true:
			out["dive"] = 1.0
	_was["under"] = f.swim.under
	if f.climb.on:
		out["climb"] = real
	if f.aiming:
		out["aim"] = real
	var kicked := f.kicks > int(_was.get("kicks", 0))
	_was["kicks"] = f.kicks
	if kicked:
		out["wall_kick"] = 1.0
	for s: Array in [["slide", f.sliding], ["mantle", f.mantling], ["hurdle", f.hurdling], ["roll", f.rolling], ["reflex", f.reflex_on], ["zipline", f.zip.on != null], ["hook", f.grapple.holds], ["takedown", f._grip > 0.0], ["carry", f.carry.rag != null]]:
		if s[1] == true and _was.get(s[0]) != true:
			out[s[0]] = 1.0
		_was[s[0]] = s[1]
	return out


func _is(when: String) -> bool:
	if when.begins_with("flag:"):
		return Story.get_flag(when.substr(5)) == true
	var p := player as ForgePlayer
	if p == null:
		return false
	var w := p.weapons
	var focus: Node = p.focus if is_instance_valid(p.focus) else null          # taken or used up since they last looked
	match when:
		"hurt":
			return p.hp < p.max_hp * 0.35
		"empty":
			return not w.is_melee() and int(w.wr().get("mag", 0)) > 0 and w.mag("r") == 0 and w.reserve_for("r") > 0 and not w.reloading()
		"dry":
			return not w.is_melee() and int(w.wr().get("mag", 0)) > 0 and w.mag("r") == 0 and w.reserve_for("r") == 0
		"ladder":
			return _near_ladder(p)
		"zipline":
			return focus is Zipline and (focus as Zipline).runs()
		"hook":
			return focus is GrapplePoint
		"noticed":                       # somebody has begun to, in a level for sneaking
			return p.level.stealth.on and p.level.stealth.watch.any(func(x: Dictionary) -> bool: return float(x.amount) > 0.15)
		"behind":
			return focus is Enemy
		"body":
			return focus is Stealth.Body
		"cold":
			return p.survival.stage("warmth") < 0
		"hot":
			return p.survival.stage("warmth") > 0
		"hungry":
			return p.survival.stage("food") > 0
		"thirsty":
			return p.survival.stage("water") > 0
		"alarm":
			return p.level.stealth.alarm
		"water":
			return p.swim.active
		"under_water":
			return p.swim.under
		"hunted":
			return get_tree().get_nodes_in_group("enemy").any(func(e: Enemy) -> bool: return e.state == "chase" and e.target == p)
		"companion":
			return Party.current != null and not Party.current.members.is_empty()
		"lost":
			return Wayfinder.current != null and Wayfinder.current.lost()
		"companion_down":
			return Party.current != null and Party.current.members.any(func(c: Companion) -> bool: return c.dead and c.global_position.distance_to(p.global_position) < 14.0)
	return false


static func _near_ladder(p: ForgePlayer) -> bool:
	for l in p.level.ladders if p.level else []:
		var at := l.local(p.global_position)
		if Vector2(at.x, at.z).length() < 4.0 and at.y > -0.5 and at.y < 1.5:
			return true
	return false
