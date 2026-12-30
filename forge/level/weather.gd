class_name Weather
extends Node3D
## Weather (BERT-FORGE §10.14): what falls from the sky, what the sky and the light look like meanwhile, wet and white
## ground, wind, thunder, and what all of it does to whoever is out in it. It only falls where a cell is open to the sky.
##
## Sidecar "weather" (or a theme's, for every level that has it):
##   "rain"                                             always that
##   {"cycle": ["clear", "drizzle", "rain"], "hold": 90, "shift": 20, "order": "back" | "round" | "any", "start": "drizzle"}
##                                                      one after the other, each for about `hold` seconds
##   {"kind": "snow", "degrees": -6, "inside": 18, "plays": false, "wind_from": 90, "shared": true, "when": {"machine": "storm"}}
## plays: false = only to look at. degrees: how warm it is out there without any weather. shared: the same sky as in every
## other level that says so, saved with the story. when: a wire (§10.11) that is on brings weather of its own.
## An area (§10.8) with "weather": "blizzard" brings that when the player walks in.
##
## A game's own kinds, or other numbers for these: WEATHER in the manifest, {id: row}.

signal turned(kind: String)            # it's on its way
signal struck(at: Vector3)

## name, glyph; falls: rain | snow | sand, and how much of it (amount 0..1, color); dim: how much of the sun it takes; grey:
## how much of the sky is cloud, tint: their colour; fog; wet: how wet the open ground gets, cover: how much of it lies under
## snow or sand; wind (m/s). What it does: sees, hears: how far everybody sees and hears out there (1 = as usual); grip: how
## well feet hold; pace: how fast they go; douse: how much faster fires go out; hurts: health a second; degrees: warmer or
## colder; thunder, strikes: seconds between them. say: what the player is told when it's coming.
const KINDS := {
	"clear": {"name": "Clear", "glyph": "sun"},
	"overcast": {"name": "Overcast", "glyph": "cloud", "dim": 0.35, "grey": 0.75, "wind": 1.0},
	"drizzle": {"name": "Drizzle", "glyph": "rain", "falls": "rain", "amount": 0.16, "dim": 0.3, "grey": 0.6, "wet": 0.45, "wind": 1.0, "hears": 0.9,
		"douse": 0.4, "degrees": -3.0},
	"rain": {"name": "Rain", "glyph": "rain", "falls": "rain", "amount": 0.5, "dim": 0.45, "grey": 0.8, "fog": 0.006, "wet": 1.0, "wind": 2.5,
		"sees": 0.85, "hears": 0.7, "douse": 1.0, "degrees": -6.0},
	"storm": {"name": "Thunderstorm", "glyph": "bolt", "falls": "rain", "amount": 1.0, "dim": 0.65, "grey": 0.95, "fog": 0.012, "wet": 1.0, "wind": 7.0,
		"sees": 0.7, "hears": 0.5, "douse": 2.0, "degrees": -9.0, "thunder": 13.0, "say": "A thunderstorm is coming"},
	"lightning": {"name": "Lightning storm", "glyph": "bolt", "falls": "rain", "amount": 0.7, "dim": 0.7, "grey": 1.0, "tint": "#6d6f94", "fog": 0.008, "wet": 1.0,
		"wind": 6.0, "sees": 0.8, "hears": 0.5, "douse": 1.5, "degrees": -8.0, "thunder": 16.0, "strikes": 7.0,
		"say": "Lightning is striking close by. Watch the ground, or get under a roof"},
	"snow": {"name": "Snow", "glyph": "snow", "falls": "snow", "amount": 0.4, "dim": 0.25, "grey": 0.75, "fog": 0.006, "cover": 0.7, "wind": 1.5,
		"sees": 0.85, "hears": 0.75, "grip": 0.6, "pace": 0.95, "douse": 0.4, "degrees": -16.0},
	"blizzard": {"name": "Blizzard", "glyph": "snow", "falls": "snow", "amount": 1.0, "dim": 0.45, "grey": 1.0, "fog": 0.05, "cover": 1.0, "wind": 11.0,
		"sees": 0.42, "hears": 0.45, "grip": 0.5, "pace": 0.85, "douse": 1.5, "degrees": -32.0, "say": "A blizzard is coming"},
	"fog": {"name": "Fog", "glyph": "cloud", "dim": 0.3, "grey": 0.9, "fog": 0.045, "wet": 0.2, "sees": 0.45, "degrees": -4.0},
	"sandstorm": {"name": "Sandstorm", "glyph": "wind", "falls": "sand", "amount": 1.0, "color": "#d8ab6c", "dim": 0.5, "grey": 1.0, "tint": "#c08f55", "fog": 0.05,
		"cover": 0.45, "cover_color": "#c9ae84", "wind": 12.0, "sees": 0.42, "hears": 0.5, "pace": 0.9, "degrees": 6.0, "say": "A sandstorm is coming"},
	"heat": {"name": "Heatwave", "glyph": "sun", "dim": -0.12, "grey": 0.2, "tint": "#ffe2a8", "fog": 0.002, "degrees": 24.0},
	"acid": {"name": "Acid rain", "glyph": "rain", "falls": "rain", "amount": 0.5, "color": "#c4ff6a", "dim": 0.45, "grey": 0.9, "tint": "#7f964e", "fog": 0.01,
		"wet": 1.0, "wind": 2.0, "sees": 0.85, "hears": 0.7, "douse": 0.5, "hurts": 4.0, "degrees": -3.0, "say": "Acid rain. Get under a roof"},
}
## What a number is where a row says nothing.
const PLAIN := {"amount": 0.0, "dim": 0.0, "grey": 0.0, "fog": 0.0, "wet": 0.0, "cover": 0.0, "wind": 0.0, "sees": 1.0, "hears": 1.0, "grip": 1.0,
	"pace": 1.0, "douse": 0.0, "hurts": 0.0, "degrees": 0.0}
const FALLS := {"rain": 2600, "snow": 3200, "sand": 3000}      # how many there are at the most
const OUTSIDE := 16.0            # degrees, where a level doesn't say
const INSIDE := 18.0
const WETS := 14.0               # seconds until the ground is as wet as it gets...
const DRIES := 50.0
const COVERS := 45.0             # ...or white
const MELTS := 30.0
const STRIKE_WARNS := 1.5
const STRIKE_RADIUS := 3.6
const STRIKE_DAMAGE := 55.0

var level: GridLevel
var on := false                  # does this level have any?
var plays := true                # and does it do anything?
var kind := "clear"
var next := ""                   # what's coming, "" = nothing yet
var wet := 0.0                   # the ground under the sky, now
var cover := 0.0
var wind := Vector3.ZERO         # m/s
var flash := 0.0                 # lightning, 0..1
var _own := {}                   # the sidecar's (or theme's) weather
var _mix := PLAIN.duplicate()    # the numbers right now, between one and the next
var _blend := 0.0
var _shift := 20.0
var _hold := 90.0
var _t := 0.0
var _dir := 1
var _from := ""                  # what a wire's weather goes back to
var _way := Vector3(1, 0, 0)
var _tops := PackedFloat32Array()
var _outside := 0.0              # the ground beyond the level's edge
var _tex: ImageTexture
var _mats: Array[ShaderMaterial] = []
var _drops := {}                 # rain | snow | sand -> MultiMeshInstance3D
var _splash: MultiMeshInstance3D
var _base := {}                  # the level's own light and sky
var _under_roof := 0.0           # 1 = the camera is
var _look_t := 0.0
var _clock := 0.0
var _thunder := 5.0
var _strike := 4.0
var _flash_t := -1.0
var _area := ""
var _hurt := 0.0


# ------------------------------------------------------------------ what a level says

static func rows() -> Dictionary:
	var out := KINDS.duplicate()
	for id: String in Registry.weather:
		out[id] = (out.get(id, {}) as Dictionary).merged(Registry.weather[id], true)
	return out


static func row(id: String) -> Dictionary:
	return (KINDS.get(id, {}) as Dictionary).merged(Registry.weather.get(id, {}), true)


## A level's weather as a table, {} if it has none.
static func of(d: LevelData) -> Dictionary:
	var w: Variant = d.meta.get("weather", Registry.theme(d.theme_for(d.street())).get("weather"))
	var out := {}
	if w is String and w != "":
		out = {"kind": w}
	elif w is Dictionary:
		out = (w as Dictionary).duplicate(true)
	if out.is_empty():
		for a: Dictionary in d.meta.get("areas", []):
			if a.has("weather"):
				return {"kind": "clear"}
	return out


## The kinds a level goes through, in order.
static func cycle_of(w: Dictionary) -> Array:
	var c: Variant = w.get("cycle", [])
	return (c as Array).filter(func(k: Variant) -> bool: return rows().has(str(k))) if c is Array else []


## Of the level that's being played, null if there is none (or it hasn't any).
static func here(tree: SceneTree) -> Weather:
	for lv: GridLevel in tree.get_nodes_in_group("level"):
		return lv.weather if lv.weather and lv.weather.on else null
	return null


func setup(lv: GridLevel) -> void:
	level = lv
	name = "Weather"
	_own = of(lv.data)
	if Game.params.get("weather") is String:              # asked for from outside, for a look
		_own = _own.merged({"kind": Game.params.weather, "cycle": []}, true)
	on = not _own.is_empty()
	if not on:
		return
	plays = _own.get("plays", true) == true
	_hold = maxf(float(_own.get("hold", 90.0)), 1.0)
	_shift = maxf(float(_own.get("shift", 20.0)), 0.1)
	var c := cycle_of(_own)
	kind = str(_own.get("kind", c[0] if not c.is_empty() else "clear"))
	if _own.has("start"):
		kind = str(_own.start)
	if not rows().has(kind):
		push_warning("Weather: no such kind as '%s'" % kind)
		kind = "clear"
	_way = Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(float(_own.get("wind_from", lv.data.to_text().hash() % 360)) + 180.0))
	_t = _hold * randf_range(0.2, 0.6)                    # it was like this before you came
	if _own.get("shared", false) == true and not Life.sky.is_empty():
		load_state(Life.sky)
	_remix()
	wet = float(_mix.wet)
	cover = float(_mix.cover)
	_measure()


func _ready() -> void:
	set_process(on)
	if not on:
		return
	_own_light()
	_dress()
	_show(true)
	level.wires.changed.connect(func(_w: String, _o: bool) -> void: _by_wire())


func _exit_tree() -> void:
	if not on:
		return
	remember()
	for m in _mats:                    # they're kept for the next level that looks like this one
		if m.get_shader_parameter("sky_top") != _tex:
			continue                   # which has them already
		m.set_shader_parameter("wet", 0.0)
		m.set_shader_parameter("cover", 0.0)
		m.set_shader_parameter("sky_size", Vector2.ZERO)
	for k: String in ["rain", "rain_roof", "wind"]:
		Sfx.bed(k, 0.0)


# ------------------------------------------------------------------ under the sky, or under a roof

## How high the highest thing over a cell is: the roof, a wall's top, or the ground if there's nothing but sky (a low wall
## only covers part of its cell, so it counts as ground).
static func top_of(d: LevelData, x: int, y: int, water: WaterMap = null) -> float:
	const H := LevelData.STOREY
	var up := LevelData.land.low(x, y) if LevelData.land else 0.0
	for f in range(d.floors() - 1, -1, -1):
		var c := d.ch(x, y, f)
		if LevelData.is_solid(c) or LevelData.is_window(c) or LevelData.is_door(c) or d.roofed(x, y, f):
			return (f + 1) * H + up
		if LevelData.is_water(c) and water and water.cells.has(Vector3i(x, y, f)):
			return float(water.cells[Vector3i(x, y, f)].surface)
		if LevelData.is_ramp(c) or not d.no_floor(x, y, f) and not d.is_pit(x, y, f) and not d.is_shaft_void(x, y, f):
			return f * H + up
	return -Falls.DEPTH


func _measure() -> void:
	var d := level.data
	_tops.resize(d.width * d.height)
	for y in d.height:
		for x in d.width:
			_tops[y * d.width + x] = top_of(d, x, y, level.water)
	_outside = d.street() * LevelData.STOREY


func top_at(p: Vector3) -> float:
	var x := floori(p.x / LevelData.CELL)
	var y := floori(p.z / LevelData.CELL)
	var d := level.data
	return _tops[y * d.width + x] if x >= 0 and y >= 0 and x < d.width and y < d.height else _outside


## Is there nothing but sky over somebody whose feet are here?
func open_at(p: Vector3) -> bool:
	return on and p.y + 0.7 >= top_at(p)


# ------------------------------------------------------------------ what it does (BERT-FORGE §10.14)

func num(what: String) -> float:
	return float(_mix.get(what, PLAIN.get(what, 0.0)))


## A number that counts at a place: only with the weather playing, and only out in it.
func _out(what: String, at: Vector3) -> float:
	return num(what) if on and plays and open_at(at) else float(PLAIN[what])


## How far somebody at `a` sees whoever is at `b`, as a share of what they'd see on a clear day.
func sees(a: Vector3, b: Vector3) -> float:
	return minf(_out("sees", a), _out("sees", b))


## How far a sound made at `at` carries.
func hears(at: Vector3) -> float:
	return _out("hears", at)


func douses(at: Vector3) -> float:
	return _out("douse", at)


## How well feet hold: less only once there's snow on the ground.
func grip(at: Vector3) -> float:
	return lerpf(1.0, _out("grip", at), clampf(cover * 2.0, 0.0, 1.0))


## What the ground is covered with, once there's enough of it: snow, or the sand of a storm.
func lies() -> String:
	return "sand" if row(kind).get("falls", "") == "sand" else "snow"


func pace(at: Vector3) -> float:
	return _out("pace", at)


## What the wind adds to where somebody is going.
func push(at: Vector3, in_the_air: bool) -> Vector3:
	return wind * (0.13 if in_the_air else 0.05) if on and plays and wind.length() > 4.0 and open_at(at) else Vector3.ZERO


## Is rain falling on this place?
func rains_on(at: Vector3) -> bool:
	return on and num("wet") > 0.3 and num("amount") > 0.1 and open_at(at)


## How warm it is at a place, in degrees, without what's burning there.
func degrees(at: Vector3) -> float:
	if not open_at(at):
		return float(_own.get("inside", level.data.meta.get("inside", INSIDE)))
	return float(_own.get("degrees", OUTSIDE)) + num("degrees")


func label() -> String:
	return Lang.t(str(row(next if next != "" and _blend > 0.5 else kind).get("name", "")))


func glyph() -> String:
	return str(row(next if next != "" and _blend > 0.5 else kind).get("glyph", ""))


# ------------------------------------------------------------------ one after the other

## Brings another kind, over so many seconds (-1: as long as this level's weather takes). Online the host decides.
func change(to: String, over := -1.0) -> void:
	if not on or PlayScene.guest() or not rows().has(to):
		return
	var sec := _shift if over < 0.0 else over
	if to == next or next == "" and to == kind:
		return
	_turn(to, sec)
	if PlayScene.hosting():
		PlayScene.here.send_weather(net_state())


func _turn(to: String, over: float) -> void:
	if next != "":                     # caught between two: it goes on from whichever it's more like
		if _blend > 0.5:
			kind = next
		next = ""
		_blend = 0.0
	if to == kind:
		_remix()
		return
	next = to
	_blend = 0.0
	_shift_now = maxf(over, 0.01)
	turned.emit(to)
	var says := str(row(to).get("say", ""))
	if says != "" and plays and not level.preview and _clock > 1.0 and not Cutscene.active():
		HUD.toast(says, UiKit.WARN, 4.0)
	Story.emit_event("weather", {"kind": to})


var _shift_now := 20.0


## What comes after this one in the level's list.
func _following() -> String:
	var c := cycle_of(_own)
	if c.size() < 2:
		return ""
	var i := c.find(kind)
	match str(_own.get("order", "back")):
		"any":
			c.erase(kind)
			return c[randi() % c.size()]
		"round":
			return c[(i + 1) % c.size()]
	if i < 0:
		return c[0]
	if i + _dir < 0 or i + _dir >= c.size():
		_dir = -_dir
	return c[i + _dir]


## A wire that is on brings its own weather, and when it's off again the old one comes back.
func _by_wire() -> void:
	if PlayScene.guest():
		return
	var said: Dictionary = _own.get("when", {})
	for w: String in said:
		if level.wires.is_on(w):
			if _from == "":
				_from = next if next != "" else kind
			change(str(said[w]))
			return
	if _from != "":
		change(_from)
		_from = ""


func _by_area() -> void:
	if level.areas == null or PlayScene.guest() or level.areas.current == _area:
		return
	_area = level.areas.current
	var says := str(level.areas.find(_area).get("weather", ""))
	if says != "" and _from == "":
		change(says)


func _remix() -> void:
	var a := row(kind)
	var b := row(next) if next != "" else a
	var k := smoothstep(0.0, 1.0, _blend) if next != "" else 0.0
	for w: String in PLAIN:
		_mix[w] = lerpf(float(a.get(w, PLAIN[w])), float(b.get(w, PLAIN[w])), k)


func _process(delta: float) -> void:
	_clock += delta
	if next != "":
		_blend += delta / _shift_now
		if _blend >= 1.0:
			kind = next
			next = ""
			_blend = 0.0
			_t = 0.0
		_remix()
	elif not PlayScene.guest() and not Cutscene.active() and _from == "" and str(level.areas.find(_area).get("weather", "") if level.areas else "") == "":
		_t += delta
		if _t >= _hold:
			_t = -_hold * randf_range(0.0, 0.2)
			var f := _following()
			if f != "":
				change(f)
	_by_area()
	wet = move_toward(wet, num("wet"), delta / (WETS if num("wet") > wet else DRIES))
	cover = move_toward(cover, num("cover"), delta / (COVERS if num("cover") > cover else MELTS))
	var gust := 0.75 + 0.25 * sin(_clock * 0.7) + 0.15 * sin(_clock * 1.9 + 1.0)
	wind = _way * num("wind") * gust
	_storm(delta)
	_bite(delta)
	_show(false)


# ------------------------------------------------------------------ thunder and lightning, and rain that hurts

func _storm(delta: float) -> void:
	if _flash_t >= 0.0:                # one flash, a dip and a weaker one: never more than that in a second
		_flash_t += delta
		flash = maxf(1.0 - _flash_t / 0.12, 0.0) if _flash_t < 0.14 else maxf(0.55 - (_flash_t - 0.14) / 0.6, 0.0)
		if _flash_t > 0.6:
			_flash_t = -1.0
			flash = 0.0
	if PlayScene.guest() or Cutscene.active():
		return
	var r := row(next if next != "" and _blend > 0.6 else kind)
	if float(r.get("thunder", 0.0)) > 0.0:
		_thunder -= delta
		if _thunder <= 0.0:
			_thunder = float(r.thunder) * randf_range(0.6, 1.4)
			var far := randf_range(0.3, 1.0)
			if PlayScene.hosting():
				PlayScene.here.send_thunder(far)
			thunder(far)
	if float(r.get("strikes", 0.0)) > 0.0 and plays and not level.preview:
		_strike -= delta
		if _strike <= 0.0:
			_strike = float(r.strikes) * randf_range(0.6, 1.4)
			var at := _where_to_strike()
			if at != Vector3.INF:
				if PlayScene.hosting():
					PlayScene.here.send_strike(at)
				strike(at)


## Far off: 0 = right overhead, 1 = you can count to four before you hear it.
func thunder(far := 0.6) -> void:
	if Game.settings.get("flashes", true) == true:
		_flash_t = 0.0
	if Game.no_screen:
		return
	get_tree().create_timer(far * 3.5, false).timeout.connect(func() -> void:
		Sfx.play("thunder" if far < 0.45 else "thunder_far", -4.0 - far * 8.0 - _under_roof * 5.0))


## Somewhere in the open near one of the players, never closer than a step gets them out of it.
func _where_to_strike() -> Vector3:
	var who := get_tree().get_nodes_in_group("player").filter(func(n: Node) -> bool: return n is ForgePlayer and n.is_alive() and open_at(n.global_position))
	if who.is_empty():
		return Vector3.INF
	var p: ForgePlayer = who[randi() % who.size()]
	for i in 8:
		var off := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * (randf_range(0.0, 2.0) if i == 0 and randf() < 0.45 else randf_range(4.0, 14.0))
		var at := p.global_position + off
		at.y = top_at(at)
		if absf(at.y - p.global_position.y) < LevelData.STOREY * 1.5 and at.y > -1.0:
			return at
	return Vector3.INF


## Marks the ground, and strikes it a moment later. Whoever is still there feels it, no matter whose side they're on.
func strike(at: Vector3) -> void:
	GroundMark.circle(self, at, STRIKE_RADIUS, STRIKE_WARNS, Color("#bfe0ff"))
	Sfx.play_at("charge", at, -4.0)
	await get_tree().create_timer(STRIKE_WARNS, false).timeout
	if not is_inside_tree():
		return
	if Game.settings.get("flashes", true) == true:
		_flash_t = 0.0
	var a := at + Vector3(randf_range(-6, 6), 46.0, randf_range(-6, 6))
	var was := a
	for i in range(1, 10):
		var b := a.lerp(at, i / 9.0) + (Vector3(randf_range(-1.3, 1.3), 0, randf_range(-1.3, 1.3)) if i < 9 else Vector3.ZERO)
		Fx.beam(self, was, b, Color(0.75, 0.88, 1.0), 0.16, 0.4)
		was = b
	Fx.sparks(self, at + Vector3.UP * 0.1, Vector3.UP)
	Fx.ring(self, at, STRIKE_RADIUS, Color(0.7, 0.85, 1.0))
	Sfx.play_at("thunder", at, 4.0, 200.0)
	Game.shake(0.35, at, 120.0)
	struck.emit(at)
	if not PlayScene.guest():
		Combat.blast(self, at + Vector3.UP * 0.4, STRIKE_RADIUS, STRIKE_DAMAGE, null, "energy")
		FireSystem.on_blast(self, at, STRIKE_RADIUS)


## Acid rain, and whatever else a game thinks of. Only people who play feel it: whoever lives here is used to it.
func _bite(delta: float) -> void:
	if not plays or num("hurts") <= 0.01 or level.preview:
		return
	_hurt += delta
	if _hurt < 0.5:
		return
	_hurt = 0.0
	for p: Node in get_tree().get_nodes_in_group("player"):
		if p is ForgePlayer and not p.puppet and p.is_alive() and open_at(p.global_position):
			p.take_damage({"amount": num("hurts") * 0.5, "kind": "acid", "point": p.global_position + Vector3.UP * 2.0, "dir": Vector3.DOWN, "source": null})


# ------------------------------------------------------------------ what it looks and sounds like

## The level's own light, to come back to.
func _own_light() -> void:
	var en := level.env.environment
	_base = {"ambient": en.ambient_light_color, "energy": en.ambient_light_energy, "sun": level.sun.light_energy,
		"fog_on": en.fog_enabled, "fog": en.fog_density if en.fog_enabled else 0.0, "fog_color": en.fog_light_color, "fog_sky": en.fog_sky_affect}
	var m := en.sky.sky_material if en.sky else null
	if m is ProceduralSkyMaterial:
		_base["top"] = (m as ProceduralSkyMaterial).sky_top_color
		_base["horizon"] = (m as ProceduralSkyMaterial).sky_horizon_color
	elif m is ShaderMaterial:
		_base["top"] = Color((m as ShaderMaterial).get_shader_parameter("top"))
		_base["horizon"] = Color((m as ShaderMaterial).get_shader_parameter("horizon"))
	else:
		_base["top"] = en.background_color
		_base["horizon"] = en.background_color


## The floors, walls and roofs that get wet, the drops, and where they stop.
func _dress() -> void:
	if Game.no_screen:
		return
	var d := level.data
	var img := Image.create_from_data(d.width, d.height, false, Image.FORMAT_RF, _tops.to_byte_array())
	_tex = ImageTexture.create_from_image(img)
	for mi: MeshInstance3D in level.geometry.find_children("*", "MeshInstance3D", true, false):
		var all: Array[Material] = [mi.material_override]
		if mi.mesh:
			for i in mi.mesh.get_surface_count():
				all.append(mi.get_active_material(i))
		for m: Material in all:
			if m is ShaderMaterial and not _mats.has(m) and (m as ShaderMaterial).shader in [LevelMesher.SURFACE_SHADER, AmericanoLook.surface_shader()]:
				_mats.append(m)
	for m in _mats:
		m.set_shader_parameter("sky_top", _tex)
		m.set_shader_parameter("sky_size", Vector2(d.width, d.height))
		m.set_shader_parameter("sky_ground", _outside)


func _falling(what: String) -> MultiMeshInstance3D:
	if _drops.has(what):
		return _drops[what]
	var mi := _swarm(FALLS[what])
	var m := ShaderMaterial.new()
	m.shader = preload("res://forge/shaders/precipitation.gdshader")
	m.set_shader_parameter("what", {"rain": 0, "snow": 1, "sand": 2}[what])
	m.set_shader_parameter("drawn", AmericanoLook.active)
	_where(m)
	mi.material_override = m
	mi.name = what.capitalize()
	_drops[what] = mi
	if what == "rain" and _splash == null:
		_splash = _swarm(700)
		var s := ShaderMaterial.new()
		s.shader = preload("res://forge/shaders/rain_splash.gdshader")
		s.set_shader_parameter("drawn", AmericanoLook.active)
		_where(s)
		_splash.material_override = s
		_splash.name = "Splashes"
	return mi


func _where(m: ShaderMaterial) -> void:
	m.set_shader_parameter("sky_top", _tex)
	m.set_shader_parameter("sky_size", Vector2(level.data.width, level.data.height))
	m.set_shader_parameter("sky_ground", _outside)


## So many flat squares. The shader puts each where it belongs, round the camera.
func _swarm(n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _amount(what: String) -> float:
	var a := row(kind)
	var out := float(a.get("amount", 0.0)) * (1.0 - _blend) if a.get("falls", "") == what else 0.0
	if next != "":
		var b := row(next)
		if b.get("falls", "") == what:
			out += float(b.get("amount", 0.0)) * _blend
	return out


func _tone(what: String, key: String, fallback: String) -> Color:
	for id: String in [next if _blend > 0.5 else kind, kind, next]:
		if id != "" and (row(id).get("falls", "") == what or what == "") and row(id).has(key):
			return Color(str(row(id)[key]))
	return Color(fallback)


func _cloud() -> Color:
	var a := Color(str(row(kind).get("tint", "#8e97a8")))
	return a.lerp(Color(str(row(next).get("tint", "#8e97a8"))), _blend) if next != "" else a


## Puts it all on screen. `at_once`: without waiting for the next time it's due.
func _show(at_once: bool) -> void:
	var cam := get_viewport().get_camera_3d()
	var roof := 0.0 if cam == null or open_at(cam.global_position - Vector3.UP * 0.4) else 1.0
	_under_roof = roof if at_once else move_toward(_under_roof, roof, get_process_delta_time() * 2.0)
	_look_t -= get_process_delta_time()
	if _look_t <= 0.0 or at_once or flash > 0.0 or _flash_t >= 0.0:
		_look_t = 0.1
		_light()
		_sound()
	if Game.no_screen:
		return
	var most := 0.5 if Game.settings.get("weather", "full") == "less" else 1.0
	var bright := clampf((float(_base.energy) * (_base.ambient as Color).get_luminance() + level.sun.light_energy * 0.45), 0.12, 1.0)
	for what: String in FALLS:
		var a := _amount(what)
		if a <= 0.002 and not _drops.has(what):
			continue
		var mi := _falling(what)
		mi.visible = a > 0.002
		var n := ceili(FALLS[what] * a * most)
		mi.multimesh.visible_instance_count = n
		if not mi.visible:
			continue
		var m := mi.material_override as ShaderMaterial
		m.set_shader_parameter("t", fmod(_clock, 900.0))
		m.set_shader_parameter("wind", Vector2(_way.x, _way.z) * num("wind"))
		var c := _tone(what, "color", {"rain": "#b9cbe0", "snow": "#eef4ff", "sand": "#d8ab6c"}[what])
		m.set_shader_parameter("color", Color(c * lerpf(bright, 1.0, 0.25 + flash * 0.75), 1.0))
	if _splash:
		var a := _amount("rain")
		_splash.visible = a > 0.02
		_splash.multimesh.visible_instance_count = ceili(700 * a * most)
		var s := _splash.material_override as ShaderMaterial
		s.set_shader_parameter("t", fmod(_clock, 900.0))
		s.set_shader_parameter("color", Color(_tone("rain", "color", "#cfdcec") * lerpf(bright, 1.0, 0.3), 1.0))
	for m in _mats:
		m.set_shader_parameter("wet", wet)
		m.set_shader_parameter("cover", cover)
		m.set_shader_parameter("patter", _amount("rain"))
		m.set_shader_parameter("cover_color", _tone("", "cover_color", "#bccadd"))


func _light() -> void:
	var en := level.env.environment
	var dim := num("dim")
	var grey := num("grey")
	var top: Color = _base.top
	var horizon: Color = _base.horizon
	# clouds as bright as the sky they cover: a night stays a night
	var lum := maxf((top.get_luminance() + horizon.get_luminance() * 2.0) / 3.0, 0.02)
	var tint := _cloud()
	var cloud := tint * (lum * (1.0 - maxf(dim, 0.0) * 0.45) / maxf(tint.get_luminance(), 0.05))
	cloud = Color(cloud, 1.0).clamp()
	var white := Color(0.8, 0.87, 1.0)
	var m := en.sky.sky_material if en.sky else null
	var a := top.lerp(cloud.darkened(0.12), grey).lerp(white, flash * 0.6)
	var b := horizon.lerp(cloud, grey).lerp(white, flash * 0.5)
	if m is ProceduralSkyMaterial:
		(m as ProceduralSkyMaterial).sky_top_color = a
		(m as ProceduralSkyMaterial).sky_horizon_color = b
		(m as ProceduralSkyMaterial).ground_horizon_color = b
	elif m is ShaderMaterial:
		(m as ShaderMaterial).set_shader_parameter("top", a)
		(m as ShaderMaterial).set_shader_parameter("horizon", b)
		(m as ShaderMaterial).set_shader_parameter("overcast", grey)
	level.sun.light_energy = float(_base.sun) * clampf(1.0 - dim, 0.0, 2.0) * level.shine + flash * 1.1
	en.ambient_light_energy = float(_base.energy) * (1.0 - dim * 0.3) * level.shine + flash * 0.5
	en.ambient_light_color = (_base.ambient as Color).lerp(Color(cloud.lerp(Color.WHITE, 0.3)), grey * 0.25)
	var thick := num("fog") * lerpf(1.0, 0.3, _under_roof)
	_put(en, "fog_enabled", _base.fog_on == true or thick > 0.0004)
	_put(en, "fog_density", float(_base.fog) + thick)
	_put(en, "fog_light_color", (_base.fog_color as Color).lerp(cloud.lightened(0.08), 1.0 if _base.fog_on != true else clampf(num("fog") * 60.0, 0.0, 1.0)))
	_put(en, "fog_sky_affect", clampf(maxf(float(_base.fog_sky) if _base.fog_on == true else 0.0, num("fog") * 22.0), 0.0, 1.0))
	var ink := level.find_child("InkPass", false, false) as MeshInstance3D
	if ink:
		(ink.material_override as ShaderMaterial).set_shader_parameter("fog", thick)
	level.stealth.measure()


## What's under water has a fog of its own: then ours waits for the camera to come up.
func _put(en: Environment, key: String, v: Variant) -> void:
	if level.under_water and level.under_water.under:
		level.under_water.keep(key, v)
	else:
		en.set(key, v)


func _sound() -> void:
	if Game.no_screen or level.preview:
		return
	var r := _amount("rain")
	Sfx.bed("rain", sqrt(r) * (1.0 - _under_roof * 0.85))
	Sfx.bed("rain_roof", sqrt(r) * _under_roof * 0.8)
	Sfx.bed("wind", clampf((num("wind") - 1.8) / 9.0, 0.0, 1.0) * lerpf(1.0, 0.45, _under_roof))


# ------------------------------------------------------------------ remembered

## A sky that levels share is kept with the story: whoever comes back finds it as it was.
func remember() -> void:
	if on and _own.get("shared", false) == true and not level.preview:
		Life.sky = save_state()


func save_state() -> Dictionary:
	return {"kind": kind, "next": next, "blend": _blend, "shift": _shift_now, "t": _t, "dir": _dir, "wet": wet, "cover": cover, "from": _from} if on else {}


func load_state(d: Dictionary) -> void:
	if not on or d.is_empty() or not rows().has(str(d.get("kind", ""))):
		return
	kind = str(d.kind)
	next = str(d.get("next", "")) if rows().has(str(d.get("next", ""))) else ""
	_blend = float(d.get("blend", 0.0)) if next != "" else 0.0
	_shift_now = float(d.get("shift", _shift))
	_t = float(d.get("t", 0.0))
	_dir = int(d.get("dir", 1))
	_from = str(d.get("from", ""))
	wet = float(d.get("wet", 0.0))
	cover = float(d.get("cover", 0.0))
	_remix()


## For the guests of an online game (§16.2): theirs goes on by itself from here.
func net_state() -> Dictionary:
	return save_state()


func net_load(d: Dictionary) -> void:
	if not on:
		return
	var to := str(d.get("next", ""))
	var now := str(d.get("kind", kind))
	if to != "" and next == "" and now == kind and float(d.get("blend", 0.0)) < 0.05:
		_turn(to, float(d.get("shift", _shift)))         # it's only just begun: seen coming, like at the host's
	else:
		load_state(d)
