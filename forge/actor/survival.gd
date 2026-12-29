class_name Survival
extends RefCounted
## Warmth, food and water (BERT-FORGE §7.15): optional, a level asks for it with "survival": true in its sidecar, or a
## game has it everywhere ("everywhere": true in the manifest's SURVIVAL). Every player has one of these, `player.survival`.
##
## Cold and heat build up slowly out in the weather (§10.14) and go again by a fire, indoors, or with something hot inside.
## Food and water run down by themselves. Nothing happens at once: first they're slower and don't recover, and only at the
## very end does it cost health, never the last of it unless "least" is 0.
##   prop rows: "warm": {"range": 5, "degrees": 45}     items: effects {hunger, thirst, warmth}
##   character rows and upgrades: "cold", "heat", "appetite" (1 = like everybody, 0 = doesn't feel it)

signal changed(what: String, stage: int)          # warmth, food or water got better or worse

## Any number of these can be another in the manifest's SURVIVAL, or in a level's "survival": {...}.
const RULES := {
	"warmth": true, "food": true, "water": true,       # which of them there are
	"comfort": [5.0, 32.0],     # degrees between which nobody minds
	"chill": 110.0,             # seconds from comfortable to freezing, 20 degrees below that
	"thaw": 14.0,               # and back, by a fire
	"food_lasts": 1500.0,       # seconds from full to nothing
	"water_lasts": 1000.0,
	"start": {"food": 80.0, "water": 80.0},
	"low": 25.0,                # food and water under this are felt
	"hurts": 1.2,               # health a second at the very end of any of them
	"least": 15.0,              # and never below that much. 0: it kills
	"wet": 9.0,                 # how many degrees colder wet clothes are
}
const HOW := {"off": 0.0, "gentle": 0.6, "normal": 1.0, "hard": 1.5}
const DRY := 40.0               # seconds, faster by a fire
const COLD := -45.0             # warmth from which it's felt; -100 is freezing
const HOT := 45.0
const SAYS := {
	"warmth-1": "You're getting cold. Find a fire, or a roof", "warmth-2": "You're freezing",
	"warmth1": "You're getting too hot. Find some shade, and drink", "warmth2": "The heat is too much",
	"food1": "You're hungry", "food2": "You're starving",
	"water1": "You're thirsty", "water2": "You need water",
}

var p: ForgePlayer
var on := false
var rules := RULES
var warmth := 0.0               # -100 freezing .. 0 fine .. 100 overheating
var food := 100.0
var water := 100.0
var wet := 0.0                  # 1 = soaked to the skin
var feels := 18.0               # degrees, where they are now
var fire := 0.0                 # how much of that comes from a fire close by
var _stage := {"warmth": 0, "food": 0, "water": 0}
var _look := 0.0
var _hurt := 0.0


func _init(player: ForgePlayer) -> void:
	p = player


# ------------------------------------------------------------------ which rules

## Does a level have it?
static func wanted(d: LevelData) -> bool:
	var said: Variant = d.meta.get("survival", Registry.survival.get("everywhere", false) == true and d.mode() == "mission")
	return said is Dictionary or said == true


## Is there anything here for the setting to change? The game says it has it ("offer": true, or anything else it sets), or
## the level being played does.
static func offered() -> bool:
	if not Registry.survival.is_empty():
		return Registry.survival.get("offer", true) == true
	for lv: Node in (Engine.get_main_loop() as SceneTree).get_nodes_in_group("level"):
		if (lv as GridLevel).data and wanted((lv as GridLevel).data):
			return true
	return false


static func rules_of(d: LevelData) -> Dictionary:
	var out := RULES.merged(Registry.survival, true)
	if d.meta.get("survival") is Dictionary:
		out.merge(d.meta.survival, true)
	return out


## How hard the player wants it: 0 = not at all.
static func how() -> float:
	return float(HOW.get(str(Game.settings.get("survival", "normal")), 1.0))


func begin(d: LevelData) -> void:
	on = wanted(d) and not p.puppet and p.is_in_group("player")
	if not on:
		return
	rules = rules_of(d)
	reset()
	if Progress.in_story:                 # as they came
		food = float(Life.needs.get("hunger", food))
		water = float(Life.needs.get("thirst", water))


func reset() -> void:
	var s: Dictionary = rules.get("start", {})
	warmth = 0.0
	wet = 0.0
	food = float(s.get("food", 100.0))
	water = float(s.get("water", 100.0))
	for k: String in _stage:
		_stage[k] = 0


func has(what: String) -> bool:
	return on and how() > 0.0 and rules.get(what) == true


# ------------------------------------------------------------------ every frame

func tick(real: float) -> void:
	if not on or how() <= 0.0 or Cutscene.active():
		return
	_look -= real
	if _look <= 0.0:
		_look = 0.25
		_feel()
	var k := how()
	if has("warmth"):
		_warm(real, k)
	if has("food"):
		food = maxf(food - real * k * _own("appetite") * 100.0 / maxf(float(rules.food_lasts), 1.0), 0.0)
	if has("water"):
		water = maxf(water - real * k * _own("appetite") * (1.0 + clampf(warmth / 50.0, 0.0, 1.6)) * 100.0 / maxf(float(rules.water_lasts), 1.0), 0.0)
	_tell("warmth", signi(roundi(warmth)) * (2 if absf(warmth) >= 99.0 else (1 if absf(warmth) >= HOT else 0)), has("warmth"))
	_tell("food", 2 if food <= 0.0 else (1 if food < float(rules.low) else 0), has("food"))
	_tell("water", 2 if water <= 0.0 else (1 if water < float(rules.low) else 0), has("water"))
	_suffer(real, k)


func _own(what: String) -> float:
	return float(p.profile.get(what, 1.0))


## How warm it is here: the air, a fire, and wet clothes.
func _feel() -> void:
	var at := p.global_position
	var w := p.level.weather if p.level else null
	var air := w.degrees(at) if w and w.on else float(p.level.data.meta.get("inside", Weather.INSIDE) if p.level else Weather.INSIDE)
	fire = 0.0
	for n: Node in p.get_tree().get_nodes_in_group("warm"):
		var row: Dictionary = n.get_meta("warm", {})
		var far := float(row.get("range", 5.0))
		var d := (n as Node3D).global_position.distance_to(at)
		if d < far and n.get_meta("cold", false) != true:
			fire = maxf(fire, float(row.get("degrees", 45.0)) * (1.0 - pow(d / far, 2.0) * 0.6))
	for n: Node in p.get_tree().get_nodes_in_group("burning"):
		if n.get_parent() != p and (n as Node3D).global_position.distance_to(at) < 3.5:
			fire = maxf(fire, 30.0)
	if p.wading.depth > 0.4:
		wet = 1.0
	elif w and w.rains_on(at):
		wet = minf(wet + 0.25 * w.num("amount") / 5.0, 1.0)
	else:
		wet = maxf(wet - 0.25 / DRY * (6.0 if fire > 10.0 else 1.0), 0.0)
	feels = air + fire - wet * float(rules.wet)


func _warm(real: float, k: float) -> void:
	var c: Array = rules.comfort
	var off := minf(feels - float(c[0]), 0.0) * _own("cold") + maxf(feels - float(c[1]), 0.0) * _own("heat")
	if fire > 5.0 and off > 0.0:                      # nobody gets a heatstroke from a stove
		off = 0.0
	var rate := off / 20.0 * 100.0 / maxf(float(rules.chill), 1.0) * k
	if signf(off) != signf(warmth) and absf(warmth) > 0.01 or off == 0.0:      # back to normal, by a fire faster than just indoors
		warmth = move_toward(warmth, 0.0, real * 100.0 / maxf(float(rules.thaw), 0.5) * (1.0 if fire > 5.0 or warmth > 0.0 else 0.45))
	else:
		warmth = clampf(warmth + rate * real, -100.0, 100.0)


func _tell(what: String, how_bad: int, there: bool) -> void:
	if not there:
		how_bad = 0
	var was: int = _stage[what]
	if how_bad == was:
		return
	_stage[what] = how_bad
	changed.emit(what, how_bad)
	if p.is_local and absi(how_bad) > absi(was):
		HUD.toast(str(SAYS.get(what + str(how_bad), "")), UiKit.DANGER if absi(how_bad) > 1 else UiKit.WARN, 3.5)
	Story.emit_event("need", {"what": what, "stage": how_bad})


func stage(what: String) -> int:
	return int(_stage.get(what, 0)) if has(what) else 0


func _suffer(real: float, k: float) -> void:
	var worst := 0
	for what: String in _stage:
		worst += 1 if absi(stage(what)) >= 2 else 0
	if worst == 0 or k < 0.99:                          # "Gentle" slows you down and leaves it at that
		_hurt = 0.0
		return
	_hurt += real
	if _hurt < 1.0:
		return
	_hurt = 0.0
	var least := float(rules.least)
	if p.hp > least:
		p.need_hurt(minf(float(rules.hurts) * worst * k, p.hp - least))


## How fast they still go.
func pace() -> float:
	if not on:
		return 1.0
	var m := 1.0
	for what: String in _stage:
		m *= [1.0, 0.93, 0.82][mini(absi(stage(what)), 2)]
	return maxf(m, 0.7)


## Does health still come back by itself?
func recovers() -> bool:
	return not on or not _stage.keys().any(func(k: String) -> bool: return stage(k) != 0)


# ------------------------------------------------------------------ eating and drinking

## What an item does for them: hunger, thirst, warmth (the last one: how far back to comfortable).
func take(fx: Dictionary) -> void:
	food = clampf(food + float(fx.get("hunger", 0.0)), 0.0, 100.0)
	water = clampf(water + float(fx.get("thirst", 0.0)), 0.0, 100.0)
	if fx.has("warmth"):
		warmth = move_toward(warmth, 0.0, float(fx.warmth)) if warmth < 0.0 else warmth


## Would this do them good right now?
func wants(fx: Dictionary) -> bool:
	return has("food") and float(fx.get("hunger", 0.0)) > 0.0 and food < 60.0 or has("water") and float(fx.get("thirst", 0.0)) > 0.0 and water < 60.0 \
		or has("warmth") and float(fx.get("warmth", 0.0)) > 0.0 and warmth < COLD


# ------------------------------------------------------------------ remembered

func save_state() -> Dictionary:
	return {"warmth": warmth, "food": food, "water": water, "wet": wet} if on else {}


func load_state(d: Dictionary) -> void:
	if d.is_empty() or not on:
		return
	warmth = clampf(float(d.get("warmth", 0.0)), -70.0, 70.0)      # a checkpoint doesn't put anybody back on their last legs
	food = maxf(float(d.get("food", food)), 15.0)
	water = maxf(float(d.get("water", water)), 15.0)
	wet = float(d.get("wet", 0.0))


## Back in the hub with what the day has left them.
func hand_back() -> void:
	if on and Progress.in_story:
		if rules.get("food") == true:
			Life.needs["hunger"] = food
		if rules.get("water") == true and Life.needs.has("thirst"):
			Life.needs["thirst"] = water
