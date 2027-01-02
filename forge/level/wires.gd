class_name Wires
extends Node
## What switches work (BERT-FORGE §10.11). A wire is a name that's on or off, nothing more. Whatever has the cell option
## "wire": "gate" turns it: a lever, button, plate or target (Switch), and, once, a trigger, a terminal, a target that's
## blown up, a pickup that's taken, somebody who dies. Whatever has "on": "gate" is worked by it: doors, platforms, lights,
## traps, jump pads, terminals, elevator stops. Anything with a method set_power(on: bool) can be.
##
##   "on": "gate"            while it's on                "on": "!gate"             while it's off
##   "on": ["a", "b"]        when both are               ... "any": true            when one of them is
##
## Sidecar "clocks": {"steam": [2.0, 1.5]} is a wire that turns itself: 2 s on, 1.5 s off (a third number: a head start).

signal changed(wire: String, on: bool)

const COLORS := ["#4fd0ff", "#ffb03a", "#c78bff", "#7dff8a", "#ff7a9c", "#ffe45c", "#5fffd8", "#ff8a4f"]

var level: GridLevel
var _on := {}                   # wire -> true
var _held := {}                 # wire -> {who's standing on a plate: true}
var _passing := {}              # wire -> true: on for a while only, so no checkpoint keeps it
var paid_by := {}               # wire -> the player who has paid for it to be on (BuySpot "trap")
var _links: Array = []          # [what it works (a node or a Callable), option "on", any, what it was last told]
var _clocks := {}
var _t := 0.0


func setup(lv: GridLevel) -> void:
	level = lv
	name = "Wires"
	for w: String in lv.data.meta.get("clocks", {}):
		_clocks[w] = clock_of(lv.data, w)


## The wires of the level that's being played, null if there's none.
static func here(tree: SceneTree) -> Wires:
	for lv: GridLevel in tree.get_nodes_in_group("level"):
		return lv.wires
	return null


# ------------------------------------------------------------------ turning them

func is_on(wire: String) -> bool:
	return _on.has(wire)


## Turns a wire on or off. `passing`: it will go back by itself, so a checkpoint takes it for off. Online the host decides.
func turn(wire: String, on: bool, passing := false) -> void:
	if wire == "":
		return
	if PlayScene.guest():
		PlayScene.here.ask_wire(wire, on)
		return
	if on and passing:
		_passing[wire] = true
	else:
		_passing.erase(wire)
	if on == is_on(wire):
		return
	if PlayScene.hosting():
		PlayScene.here.send_wire(wire, on)
	else:
		set_state(wire, on)


func toggle(wire: String) -> void:
	turn(wire, not is_on(wire))


## Keeps a wire on for as long as anybody holds it: two plates on one wire.
func hold(wire: String, who: Object, yes: bool) -> void:
	var by: Dictionary = _held.get(wire, {})
	if yes:
		by[who.get_instance_id()] = true
	else:
		by.erase(who.get_instance_id())
	_held[wire] = by
	turn(wire, not by.is_empty(), true)


## Those that are on, but for the ones with a clock.
func all_on() -> Array:
	return _on.keys().filter(func(w: String) -> bool: return not _clocks.has(w))


## The clocks' time, the same on every machine of an online match.
func time() -> float:
	return _t


func set_time(t: float) -> void:
	if absf(t - _t) > 0.1:
		_t = t


## What the host says goes; nobody is asked.
func set_state(wire: String, on: bool) -> void:
	if on == is_on(wire):
		return
	if on:
		_on[wire] = true
	else:
		_on.erase(wire)
	_tell()
	changed.emit(wire, on)
	if not _clocks.has(wire):
		Story.emit_event("switch", {"id": wire, "on": on})


## Something happened to `n` that turns on the wire in its cell's options: it fired, was taken, died.
static func fire(n: Node, wire := "") -> void:
	var w := wire if wire != "" else str(n.get_meta("wire", ""))
	if w != "" and n.is_inside_tree():
		var all := here(n.get_tree())
		if all:
			all.turn(w, true)


# ------------------------------------------------------------------ what they work

## Links something to the option "on" of its cell: a node with set_power(on), one with lamps in it, or a Callable. It's told at
## once how things stand, and again whenever that changes.
func link(what: Variant, on: Variant, any := false) -> void:
	var l := [what, on, any, null]
	_links.append(l)
	_tell_one(l)


func _tell() -> void:
	_links = _links.filter(func(l: Array) -> bool: return l[0] is Callable and (l[0] as Callable).is_valid() or not l[0] is Callable and is_instance_valid(l[0]))
	for l: Array in _links:
		_tell_one(l)


func _tell_one(l: Array) -> void:
	var yes := test(l[1], l[2])
	if l[3] == yes:
		return
	l[3] = yes
	if l[0] is Callable:
		(l[0] as Callable).call(yes)
	elif (l[0] as Node).has_method("set_power"):
		l[0].set_power(yes)
	else:
		light_up(l[0], yes)


## Is the option "on" fulfilled as things stand?
func test(on: Variant, any := false) -> bool:
	var all: Array = on if on is Array else [on]
	var n := all.filter(func(w: Variant) -> bool: return is_on(str(w).trim_prefix("!")) != str(w).begins_with("!")).size()
	return n > 0 if any else n == all.size()


## Who has paid for what's making `n` go, null if nobody has.
func payer(n: Node) -> ForgePlayer:
	for l: Array in _links:
		if is_same(l[0], n):
			for w: String in heard({"on": l[1]}):
				var p: Variant = paid_by.get(w)
				if is_on(w) and is_instance_valid(p):
					return p
	return null


## A lamp, or a prop with lamps in it, has no set_power() of its own: its lights go out and its glass turns dark.
static func light_up(n: Node, yes: bool) -> void:
	for x: Node in ([n] as Array[Node]) + n.find_children("*", "", true, false):
		if x is Light3D:
			(x as Light3D).visible = yes
		elif x is MeshInstance3D and (x as MeshInstance3D).material_override is StandardMaterial3D:
			var m: StandardMaterial3D = x.material_override
			if m.emission_enabled or x.has_meta("lamp"):
				x.set_meta("lamp", true)
				m.emission_enabled = yes


# ------------------------------------------------------------------ clocks

## [seconds on, seconds off, head start] of a clock in the sidecar.
static func clock_of(d: LevelData, w: String) -> Array:
	var c: Variant = d.meta.get("clocks", {}).get(w)
	var a: Array = c if c is Array else []
	return [maxf(float(a[0]), 0.1) if a.size() > 0 else 2.0, maxf(float(a[1]), 0.1) if a.size() > 1 else 2.0, float(a[2]) if a.size() > 2 else 0.0]


func _physics_process(delta: float) -> void:
	_t += delta                                # an old engine goes by it too (EngineCough)
	for w: String in _clocks:
		var c: Array = _clocks[w]
		var yes := fposmod(_t + float(c[2]), float(c[0]) + float(c[1])) < float(c[0])
		if yes != is_on(w):
			set_state(w, yes)


# ------------------------------------------------------------------ in a level

## The wires a cell listens to, without the "!".
static func heard(o: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var on: Variant = o.get("on", "")
	for w: Variant in (on if on is Array else [on]):
		if str(w).trim_prefix("!") != "":
			out.append(str(w).trim_prefix("!"))
	return out


## Every wire of a level and the cells at either end: {name: {"from": [cells that turn it], "to": [cells it works]}}.
static func of(d: LevelData) -> Dictionary:
	var out := {}
	var at := func(w: String) -> Dictionary:
		if not out.has(w):
			out[w] = {"from": [], "to": []}
		return out[w]
	for w: String in d.meta.get("clocks", {}):
		at.call(w)
	var cells: Array = (d.meta.get("opts", {}) as Dictionary).keys()
	cells.sort()
	for k: String in cells:
		var o: Dictionary = d.meta.opts[k]
		var c := LevelData.parse_key(k)
		if str(o.get("wire", "")) != "":
			at.call(str(o.wire)).from.append(c)
		for w in heard(o):
			at.call(w).to.append(c)
	for p: Dictionary in d.meta.get("props", []):
		if str(p.get("wire", "")) != "":                  # a camera, an alarm
			at.call(str(p.wire)).from.append(LevelPiece.cell_of(d, p))
		for w in heard(p):
			at.call(w).to.append(LevelPiece.cell_of(d, p))
		if str(p.get("needs", "")) != "":                 # a buying point that waits for power
			at.call(str(p.needs)).to.append(LevelPiece.cell_of(d, p))
	for f: Dictionary in (d.meta.get("space", {}) as Dictionary).get("foes", []):     # out in space: what one of them turns on when it dies, and what wakes it
		if str(f.get("wire", "")) != "":
			at.call(str(f.wire)).from.append(LevelData.world_to_cell(Space.vec(f.get("at", [0, 0, 0]))))
		for w in heard(f):
			at.call(w).to.append(LevelData.world_to_cell(Space.vec(f.get("at", [0, 0, 0]))))
	for w: String in _spoken_of(d):
		at.call(w)
	return out


## Wires that something other than a cell turns on: a clock, a radio row, an area once it's cleared, an objective that's
## done, a cutscene, a dialogue of the game.
static func turned_elsewhere(d: LevelData, w: String) -> bool:
	return (d.meta.get("clocks", {}) as Dictionary).has(w) or _spoken_of(d).has(w)


static func _spoken_of(d: LevelData) -> Dictionary:
	var out := {}
	for t: String in ["radio", "areas", "objectives"]:
		for r: Dictionary in d.meta.get(t, []):
			if r.has("wire") and str(r.get("type", "")) != "switch":
				out[str(r.wire).trim_prefix("!")] = true
	for o: Dictionary in (d.meta.get("opts", {}) as Dictionary).values():
		if str(o.get("action", "")).begins_with("wire:"):
			out[str(o.action).substr(5).trim_prefix("!")] = true
	_told(d.meta.get("cutscenes", {}), out)
	for id: String in Registry.cutscenes:
		if d.path != "" and Registry.cutscenes[id].get("level", "") == d.path:
			_told(Registry.cutscenes[id], out)
	return out


## ["wire", "gate"] anywhere in the steps of a scene.
static func _told(v: Variant, out: Dictionary) -> void:
	if v is Array and v.size() == 2 and str(v[0]) == "wire":
		out[str(v[1]).trim_prefix("!")] = true
	elif v is Array or v is Dictionary:
		for x: Variant in (v if v is Array else (v as Dictionary).values()):
			_told(x, out)


## The colour a wire is known by in a level: its switch and what it works wear the same one.
static func color_of(d: LevelData, w: String) -> Color:
	var said: Variant = (d.meta.get("wires", {}) as Dictionary).get(w)
	if said is String and Color.html_is_valid(said):
		return Color(said)
	return Color(COLORS[maxi(of(d).keys().find(w), 0) % COLORS.size()])


## The sign that goes with it (Emblem), for whoever can't go by the colour.
static func emblem_of(d: LevelData, w: String) -> String:
	return Emblem.WIRES[maxi(of(d).keys().find(w), 0) % Emblem.WIRES.size()] if w != "" else ""


## A name nobody has yet: gate, gate_2 ...
static func free_name(d: LevelData, stem := "wire") -> String:
	var used := of(d)
	var i := 1
	while used.has("%s_%d" % [stem, i]):
		i += 1
	return "%s_%d" % [stem, i]


## Can this kind of cell turn a wire (its option "wire")?
static func can_turn(c: String) -> bool:
	return c in [Switch.CHAR, "%", "K", ";", "?", "&"] or _is_pickup(c) or Registry.level_char(c).get("kind", "") == "enemy"


## And can it be worked by one ("on")?
static func can_be_worked(c: String) -> bool:
	return c in ["D", "1", "2", "3", MovingPlatform.CHAR, Zipline.CHAR, Hazards.CHAR, "J", "%", "E", "?", ";", "X", "&", "l"] or _is_pickup(c) \
		or Registry.level_char(c).get("kind", "") == "prop" and Registry.prop(str(Registry.level_char(c).get("id", ""))).has("light")


static func _is_pickup(c: String) -> bool:
	return c in ["h", "+", "a", "s", "*", "c", "!", "@", "$", "L"] or Registry.level_char(c).get("kind", "") == "pickup"


## Gives a wire another name wherever the level speaks of it: cells, props, clocks, areas, objectives, radio rows, prompts,
## cutscenes.
static func rename(d: LevelData, from: String, to: String) -> void:
	for o: Dictionary in (d.meta.get("opts", {}) as Dictionary).values() + d.meta.get("props", []):
		if o.has("on"):
			o["on"] = _called(o.on, from, to)
		if o.has("wire"):
			o["wire"] = _called(o.wire, from, to)
	for t: String in ["clocks", "wires"]:
		var all: Dictionary = d.meta.get(t, {})
		if all.has(from):
			all[to] = all[from]
			all.erase(from)
	if d.meta.get("weather") is Dictionary and (d.meta.weather.get("when", {}) as Dictionary).has(from):
		d.meta.weather.when[to] = d.meta.weather.when[from]
		d.meta.weather.when.erase(from)
	for t: String in ["opts", "areas", "objectives", "radio", "hints", "cutscenes"]:
		if d.meta.has(t):
			d.meta[t] = _renamed(d.meta[t], from, to)


static func _called(v: Variant, from: String, to: String) -> Variant:
	if v is Array:
		return (v as Array).map(func(x: Variant) -> Variant: return _called(x, from, to))
	return to if str(v) == from else ("!" + to if str(v) == "!" + from else v)


## The other ways to speak of one: "wire" and "wires" in a row, "switch:gate", "wire:gate", ["wire", "gate"].
static func _renamed(v: Variant, from: String, to: String) -> Variant:
	if v is Dictionary:
		for k: Variant in v:
			v[k] = _called(v[k], from, to) if str(k) in ["wire", "wires"] else _renamed(v[k], from, to)
	elif v is Array:
		if v.size() == 2 and str(v[0]) == "wire":
			return ["wire", _called(v[1], from, to)]
		for i in v.size():
			v[i] = _renamed(v[i], from, to)
	elif v is String:
		for how: String in ["switch:", "wire:", "wire:!"]:
			if v == how + from:
				return how + to
	return v


# ------------------------------------------------------------------ checkpoints (§7.8)

func save_state() -> Dictionary:
	var out := {}
	for w: String in _on:
		if not _passing.has(w) and not _clocks.has(w):
			out[w] = true
	return out


func load_state(d: Dictionary) -> void:
	for w: String in d:
		_on[w] = true
	_tell()
