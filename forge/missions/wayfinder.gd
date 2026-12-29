class_name Wayfinder
extends Node
## Helps the player find their way without walking it for them (BERT-FORGE §13.8). It says what to do and
## roughly where, never how to get there: no trail, no arrow round the next corner. How much is the player's
## choice, the setting "guide":
##   "off"      only the words of the objective
##   "hints"    get your bearings (the key "bearings"): which way, which floor, about how far, and a wide ring on
##              the map for a while. Then it needs a rest. What they've laid eyes on is on the map for good
##   "markers"  the exact place, always
##
## An objective says where it is by itself (ObjectiveBase.spots). In the sidecar it can say otherwise:
##   "at": [x, y, storey]     here             "area": id    somewhere in this area
##   "guide": "exact"         they know the place already     "none"   they'll have to look for it
## A level with "guide": false gives no help at all, and "map" is "seen", "whole" or "off" for its map.

const SHOW := 6.0                  # seconds the bearings stay in view
const REST := 12.0                 # before they can be asked for again
const RING := 25.0                 # seconds the ring stays on the map
const RADIUS := 13.0               # metres: how vague a hint is
const MANY := 3                    # places shown for one objective at most
const LOOK_EVERY := 0.2
const LOST := 75.0                 # nothing new seen, done or fought for this long
const WINDS := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]

static var current: Wayfinder

var level: GridLevel
var player: ForgePlayer
var director: MissionDirector
var seen: SeenMap
var goals: Array = []              # {key, objective, pos, node, radius, exact, foe}, looked up a few times a second
var found := {}                    # keys of the places they've laid eyes on
var rings := {}                    # key -> {pos, radius, t}
var showing := 0.0                 # seconds the bearings are still in view
var rest := 0.0
var _t := 0.0
var _still := 0.0
var _was := ""


func _exit_tree() -> void:
	if current == self:
		current = null


func setup(d: MissionDirector, map: SeenMap) -> void:
	current = self
	director = d
	level = d.level
	player = d.player
	seen = map


## "off", "hints" or "markers".
func mode() -> String:
	return "off" if level.data.meta.get("guide", true) == false else str(Game.settings.get("guide", "hints"))


func save_state() -> Dictionary:
	return {"found": found.duplicate(), "seen": seen.save_state()}


func load_state(d: Dictionary) -> void:
	found = (d.get("found", {}) as Dictionary).duplicate()
	seen.load_state(d.get("seen", {}))


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or Cutscene.active():
		return
	var real := Game.real_delta(delta) * Game.speed
	seen.tick(player, real, _foes_near())
	showing = maxf(showing - real, 0.0)
	rest = maxf(rest - real, 0.0)
	for k: String in rings.keys():
		rings[k].t -= real
		if rings[k].t <= 0.0:
			rings.erase(k)
	_t -= real
	if _t <= 0.0:
		_t = LOOK_EVERY
		look()
		_feel_lost(LOOK_EVERY)


func _foes_near() -> Array:
	return get_tree().get_nodes_in_group("enemy").filter(func(e: Enemy) -> bool:
		return e.is_alive() and e.global_position.distance_to(player.global_position) < SeenMap.FAR)


# ------------------------------------------------------------------ where things are

func look() -> void:
	goals = []
	var m := mode()
	for o: ObjectiveBase in director.objectives:
		if not o.active or o.done:
			continue
		for s: Dictionary in _places(o):
			var g := {"key": _key(o, s), "objective": o, "pos": s.pos, "node": s.get("node"), "radius": float(s.get("radius", RADIUS)), "foe": s.get("node") is Enemy}
			var node: Node = g.node
			if m == "markers" or str(o.def.get("guide", "")) == "exact" or s.get("exact", false):
				g["exact"] = true
			elif g.foe:
				g["exact"] = seen.spotted.has(node.get_instance_id())
			else:
				if not found.has(g.key) and not s.get("vague", false) and (seen.seen(LevelData.world_to_cell(g.pos)) if s.get("on_map", false) else _lays_eyes_on(node, g.pos)):
					found[g.key] = true
				g["exact"] = found.has(g.key)
			goals.append(g)


func _places(o: ObjectiveBase) -> Array:
	if str(o.def.get("guide", "")) == "none":
		return []
	var d := level.data
	if o.def.has("at"):
		var c: Array = o.def.at
		return [{"pos": LevelData.cell_center(int(c[0]), int(c[1]), int(c[2]) if c.size() > 2 else 0)}]
	if o.def.has("area"):
		for a: Dictionary in d.meta.get("areas", []):
			if str(a.id) == str(o.def.area):
				var r := SeenMap.area_rect(a)
				var mid := Vector3(r.position.x + r.size.x * 0.5, 0, r.position.y + r.size.y * 0.5) * LevelData.CELL
				mid.y = maxi(int(a.get("storey", 0)), 0) * LevelData.STOREY + LevelData.rise(mid.x, mid.z)
				return [{"pos": mid, "radius": maxf(r.size.x, r.size.y) * 0.5 * LevelData.CELL, "vague": true}]
	var at := player.global_position
	var out := o.spots().filter(func(s: Dictionary) -> bool: return not s.has("node") or is_instance_valid(s.node))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return at.distance_to(a.pos) < at.distance_to(b.pos))
	return out.slice(0, MANY)


## The same after going back to a checkpoint, so not by the node itself.
static func _key(o: ObjectiveBase, s: Dictionary) -> String:
	var n: Variant = s.get("node")
	var c: Vector3i = n.get_meta("cell") if n is Node and (n as Node).has_meta("cell") else LevelData.world_to_cell(s.pos)
	return "%s@%s" % [o.id, LevelData.key(c.z, c.x, c.y)]


func _lays_eyes_on(node: Node, at: Vector3) -> bool:
	return player.global_position.distance_to(at) < 5.0 and absf(player.global_position.y - at.y) < 2.5 or SeenMap.sees(player, node, at + Vector3.UP)


# ------------------------------------------------------------------ bearings

## The player stops and thinks. False: too soon after the last time.
func ask() -> bool:
	if mode() == "off" or director.finished or not player.is_alive():
		return false
	if rest > 0.0:
		Sfx.play("ui_back", -8.0, 0.0)
		return false
	look()
	showing = SHOW
	rest = REST
	_still = 0.0
	for g: Dictionary in goals:
		if not g.exact:
			rings[g.key] = {"pos": _vague(g), "radius": g.radius, "t": RING}
	if Hints.current:
		Hints.current.did("bearings")
	var first := lead()
	Sfx.play("bearings", -4.0, 0.0)
	if not first.is_empty():         # and an echo from over there
		var to: Vector3 = _shown_at(first) - player.global_position
		get_tree().create_timer(0.35, false).timeout.connect(func() -> void: Sfx.play_at("bearings", player.global_position + Vector3.UP + to.limit_length(9.0), 2.0))
	return true


## Somewhere near it, always the same somewhere: asking twice doesn't give it away.
static func _vague(g: Dictionary) -> Vector3:
	var h := hash(g.key)
	var a := float(h % 628) * 0.01
	return (g.pos as Vector3) + Vector3(cos(a), 0, sin(a)) * float(g.radius) * (0.3 + 0.4 * float((h / 628) % 100) * 0.01)


func _shown_at(g: Dictionary) -> Vector3:
	return g.pos if g.exact else (rings[g.key].pos if rings.has(g.key) else _vague(g))


## What the player may know of right now: [{pos, exact, foe, radius, strength, optional}], for the map and the HUD.
func shown() -> Array:
	if mode() == "off":
		return []
	var out := []
	for g: Dictionary in goals:
		var opt: bool = (g.objective as ObjectiveBase).optional
		if g.exact:
			var n: Variant = g.node
			out.append({"pos": (n as Node3D).global_position if is_instance_valid(n) else g.pos, "exact": true, "foe": g.foe, "radius": 0.0, "strength": 1.0, "optional": opt})
		elif rings.has(g.key):
			var r: Dictionary = rings[g.key]
			out.append({"pos": r.pos, "exact": false, "foe": g.foe, "radius": r.radius, "strength": clampf(r.t / 3.0, 0.0, 1.0), "optional": opt})
	return out


## The one to talk about: the nearest that has to be done.
func lead() -> Dictionary:
	var at := player.global_position
	var best := {}
	var score := INF
	for g: Dictionary in goals:
		var s := at.distance_to(g.pos) + (100000.0 if (g.objective as ObjectiveBase).optional else 0.0)
		if s < score:
			score = s
			best = g
	return best


## The bearings in words: ["Get to the exit", "north-east, one floor up, not far"].
func words() -> Array:
	var g := lead()
	if g.is_empty():
		for o: ObjectiveBase in director.objectives:
			if o.active and not o.optional:
				return [o.text, Lang.t("nobody could tell you where. Look around") if o.def.get("guide", "") == "none" else ""]
		return ["", ""]
	var here := player.global_position
	var to: Vector3 = _shown_at(g) - here
	var parts := []
	var flat := Vector2(to.x, to.z).length()
	if flat > 4.0:
		parts.append(Lang.t(WINDS[posmod(roundi(atan2(to.x, -to.z) / (TAU / 8.0)), 8)]))
	var up := LevelData.world_to_cell(g.pos).z - LevelData.world_to_cell(here).z
	if up != 0:
		if absi(up) == 1:
			parts.append(Lang.t("one floor up") if up > 0 else Lang.t("one floor down"))
		else:
			parts.append(Lang.n("%d floor up", "%d floors up", up) if up > 0 else Lang.n("%d floor down", "%d floors down", -up))
	parts.append("%d m" % roundi(flat) if g.exact else Lang.t("very close") if flat < 15.0 else Lang.t("not far") if flat < 40.0 else Lang.t("some way off") if flat < 90.0 else Lang.t("a long way off"))
	return [(g.objective as ObjectiveBase).text, ", ".join(PackedStringArray(parts))]


# ------------------------------------------------------------------ getting nowhere

func _feel_lost(real: float) -> void:
	var now := "%d|" % seen.news
	for o: ObjectiveBase in director.objectives:
		now += "%s%s" % [o.done, o.progress_text() if o.active else ""]
	var busy := get_tree().get_nodes_in_group("enemy").any(func(e: Enemy) -> bool: return e.state == "chase")
	if now != _was or busy or goals.is_empty():
		_still = 0.0
	else:
		_still += real
	_was = now


## Wandering about without getting anywhere (a tutorial prompt can say what helps: "when": "lost").
func lost() -> bool:
	return _still > LOST and mode() != "off"
