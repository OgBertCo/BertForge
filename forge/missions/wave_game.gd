class_name WaveGame
extends ObjectiveBase
## Wave after wave, each worse than the last (BERT-FORGE §7.14): an objective like any other, {"type": "waves"}. Without
## "until" there's no end to it but everybody lying on the floor, and the wave they got to is the score.
##
## Any of RULES can be another in the objective's row, or for the whole game in RULES of the manifest's "waves" table.
## "kinds": who comes. An enemy's id, or {"kind": id, "from": the first wave they're in, "share": how many of them (1)}.
## "bosses": ids that take turns, one every "boss_every" waves.
##
## Killing pays points (each player's own, ForgePlayer.score) and buying points in the level take them (BuySpot): guns,
## ammunition, perks, or a wire that opens the way to the next part of the level. Nobody comes out of a place that can't be
## reached yet.
##
## Some waves are different (WaveRounds): a rush, the lights out, a few elites. Now and then somebody leaves a power-up
## (WaveBoons). Other objectives of the same stage are goals: things to do meanwhile, that pay (MissionDirector).

const RULES := {
	"first": 10.0,               # seconds before the first wave
	"break": 24.0,               # between one and the next: time to board up, buy and look round
	"count": 6, "grow": 1.7,     # how many in the first wave, and how many more in each one after
	"most": 60, "at_once": 14,   # in one wave, and on their feet at the same time
	"every": 1.3, "hurry": 0.06, # seconds between two of them, and how much shorter that gets each wave
	"health": 0.05,              # tougher by this share every wave
	"players": 0.55,             # a wave is bigger by this share for every other player
	"until": 0,                  # the last wave, 0: there is none
	"boss_every": 5,
	"recover": 9.0,              # health a second that comes back by itself...
	"recover_after": 5.0,        # ...to whoever hasn't been hurt for so many seconds. 0 health: it doesn't
	"start": 500,                # points everybody has to begin with
	"hit": 10, "kill": 50, "headshot": 30, "melee": 30, "help": 100, "cleared": 50,
	"trap": 25,                  # for each one that a trap you've paid for gets
	"plank": 10, "planks": 12,   # for a plank put back, and how many a wave that's paid for
	"boss_mends": true,          # after a boss's wave every window and doorway is boarded up again
	"round_from": 3, "round_every": 3,   # which waves are different (WaveRounds), 0: none. "rounds": which of them there are
	"drop": 0.025, "drops": 3,   # how likely somebody leaves a power-up, and how many a wave there may be
	"music": {},                 # {"rest", "wave", "boss"}: tracks of its own (MusicDirector). {}: the level's, as anywhere else
}
const TAG := "wave_game"
const LAST := 3                  # so few left: they're on the map
const NEAR := 9.0                # nobody steps out this close to a player
const LOST := 38.0               # further away than this for LOST_FOR seconds, one comes in again somewhere better
const LOST_FOR := 14.0
const WAYS := GridLevel.CLIMB | GridLevel.BREAK    # how they get to you

var rules := {}
var wave := 0
var coming: Array = []           # [{kind, hp}] still to come in this wave; "tag" for those somebody has called
var pause := 0.0                 # seconds until the next wave, 0: in the middle of one
var round_id := ""               # what's different about this one (WaveRounds), "": nothing
var boons: WaveBoons             # who hands out the power-ups, null: nobody
var _had: Array = []             # the different ones there have been
var _dropped := 0
var _dry := 0                    # killed since the last power-up: it gets likelier
var _t := 0.0
var _look := 0.0
var _far := {}                   # instance id -> seconds


func default_text() -> String:
	return Lang.later("Hold out")


static func rules_of(row: Dictionary) -> Dictionary:
	return RULES.merged(Registry.wave_rules, true).merged(row, true)


## Does a boss come in wave `n`?
static func has_boss(rules_: Dictionary, n: int) -> bool:
	return not (rules_.get("bosses", []) as Array).is_empty() and int(rules_.boss_every) > 0 and n % int(rules_.boss_every) == 0


## Who may come in wave `n`, as rows with "kind", "from" and "share".
static func kinds_at(rules_: Dictionary, n: int) -> Array:
	var out := []
	for k: Variant in rules_.get("kinds", []):
		var row: Dictionary = k if k is Dictionary else {"kind": k}
		if int(row.get("from", 1)) <= n and Registry.enemies.has(str(row.kind)):
			out.append(row)
	return out


## The row of a level that is played in waves, {} if it isn't.
static func row_in(d: LevelData) -> Dictionary:
	for r: Dictionary in d.meta.get("objectives", []):
		if r.get("type", "") == "waves":
			return r
	return {}


func num(k: String) -> float:
	return float(rules.get(k, 0.0))


func _start() -> void:
	rules = rules_of(def)
	if rules.get("kinds", []).is_empty():
		rules["kinds"] = Registry.enemies.keys().filter(func(k: String) -> bool:
			var e: Dictionary = Registry.enemies[k]
			return e.get("boss", false) != true and e.get("turret", false) != true and str(e.get("rank", "minion")) == "minion")
	if wave == 0:
		pause = maxf(num("first"), 0.1)


func save_state() -> Dictionary:
	return {"wave": wave if pause > 0.0 else wave - 1, "had": _had.duplicate()}


## A checkpoint goes back to the quiet before the wave they were in.
func load_state(d: Dictionary) -> void:
	wave = int(d.wave)
	_had = (d.get("had", []) as Array).duplicate()
	round_id = ""
	coming.clear()
	pause = maxf(num("break"), 0.1)


# ------------------------------------------------------------------ the waves

func tick(real: float) -> void:
	if pause > 0.0:
		pause -= real
		director.hud_timer(maxf(pause, 0.0))
		if pause <= 0.0:
			pause = 0.0
			begin(wave + 1)
		return
	_t -= real
	var up := alive()
	var r := WaveRounds.row(round_id)
	if _t <= 0.0 and not coming.is_empty() and up.size() < roundi(num("at_once") * float(r.get("at_once", 1.0))):
		_t = maxf(float(r.get("every", num("every"))) - num("hurry") * wave, 0.25)
		_send(coming.pop_front())
		up = alive()                   # a wave of one isn't over because nobody was there a moment ago
	_look -= real
	if _look <= 0.0:
		_look = 1.0
		_keep_after_them(up, 1.0)
	if coming.is_empty() and up.is_empty() and director.waves_pending() == 0:
		_over()


## Everybody of this wave who's on their feet, whoever sent for them.
func alive() -> Array:
	return tree().get_nodes_in_group("enemy").filter(func(e: Enemy) -> bool: return (e.wave or e.tag == TAG) and e.is_alive())


## Help for one of them: {"count", "kinds"}. They're next, and the wave isn't over before they've come and gone. Returns how many there are.
func call_in(help: Dictionary, tag := "") -> int:
	var kinds: Array = help.get("kinds", [])
	if kinds.is_empty() or pause > 0.0:
		return 0
	var many := director._how_many(int(help.get("count", 3)))
	for i in many:
		coming.push_front({"kind": str(kinds[i % kinds.size()]), "hp": 1.0, "tag": tag if tag != "" else TAG})
	_t = minf(_t, 0.2)
	return many


func left() -> int:
	return coming.size() + alive().size()


## `round_`: what's different about it; left alone it's whatever is due.
func begin(n: int, round_ := "due") -> void:
	wave = n
	pause = 0.0
	round_id = WaveRounds.pick(rules, n, _had) if round_ == "due" else round_
	_dropped = 0
	director.hud_timer(-1.0)
	coming = line_up(rules, n, director.crowd().size(), round_id)
	_t = 0.0
	var r := WaveRounds.row(round_id)
	if r.is_empty():
		director.banner(Lang.later("Wave %d", n), "", UiKit.WARN)
	else:
		director.banner(Lang.later("Wave %d: %s", [n, str(r.get("name", round_id))]), str(r.get("hint", "")), UiKit.WARN)
	director.sound("wave")
	director.wave_starts(n, round_id)
	director.radio_event("wave:%d" % n)
	if round_id != "":
		director.radio_event("round:" + round_id)


func _over() -> void:
	director.radio_event("cleared_wave:%d" % wave)
	round_id = ""
	director.wave_over(wave)
	if int(num("until")) > 0 and wave >= int(num("until")):
		complete()
		return
	pause = maxf(num("break"), 0.1)
	var mended: bool = has_boss(rules, wave) and rules.get("boss_mends", true) == true and _mend()
	director.banner(Lang.later("Wave %d is over", wave), Lang.later("Everything is boarded up again") if mended else "", UiKit.OK)
	director.sound("objective")


## Every plank back in its place. False if none was missing.
func _mend() -> bool:
	var any := false
	for b: Boards in tree().get_nodes_in_group("boards"):
		any = any or b.up < b.most
		b.mend_all()
	return any


## Who comes in wave `n`, in this order: [{kind, hp}], with "elite" and "quick" (how many times as fast) where that's so.
static func line_up(rules_: Dictionary, n: int, players := 1, round_ := "") -> Array:
	var r := rules_
	var special := WaveRounds.row(round_)
	var many := float(r.count) + float(r.grow) * (n - 1)
	many *= (1.0 + float(r.players) * maxi(players - 1, 0)) * Difficulty.of("wave_size") * float(special.get("count", 1.0))
	var bosses: Array = r.get("bosses", [])
	var every := int(r.boss_every)
	var boss := has_boss(r, n)
	if boss:
		many *= 0.5
	var health := (1.0 + float(r.health) * (n - 1)) * float(special.get("health", 1.0))
	var pool := kinds_at(r, n)
	if not special.is_empty():
		var fit := WaveRounds.suited(special, pool)
		pool = fit if not fit.is_empty() else pool
	var total := 0.0
	for row: Dictionary in pool:
		total += float(row.get("share", 1.0))
	var out := []
	if pool.is_empty():
		return out
	for i in clampi(roundi(many), 1, int(r.most)):
		var x := randf() * total
		var got: Dictionary = pool[0]
		for row: Dictionary in pool:
			x -= float(row.get("share", 1.0))
			if x <= 0.0:
				got = row
				break
		var c := {"kind": str(got.kind), "hp": health}
		if randf() < float(special.get("elite", 0.0)):
			c["elite"] = true
		if float(special.get("speed", 1.0)) != 1.0:
			c["quick"] = float(special.speed)
		out.append(c)
	if boss:
		var who := str(bosses[(n / every - 1) % bosses.size()])
		var again := (n / every - 1) / bosses.size()             # the second time round they've been practising
		out.insert(out.size() / 3, {"kind": who, "hp": (1.0 + 0.35 * again) * (1.0 + 0.4 * maxi(players - 1, 0))})
	return out


func _send(c: Dictionary) -> void:
	var at := spot()
	if at == Vector3.INF:
		return
	var o := {"tag": c.get("tag", TAG), "hp_mult": c.hp}
	for k: String in ["elite", "quick"]:
		if c.has(k):
			o[k] = c[k]
	var e := Enemy.create(c.kind, o)
	e.wave = true
	e.died.connect(_on_died)
	e.position = _room_at(at)
	level().entities.add_child(e)
	e.alert_to(_nearest(at))
	Fx.burst(e, e.global_position + Vector3.UP, Vector3.UP, Color(0.7, 0.4, 1.0), 14, 3.0, 0.06, 3.0, 0.0, 0.5)
	Sfx.play_at("spawn", e.global_position)


## Somebody has fallen: do they leave something? The last of a wave that's different always does, and so does a boss.
func _on_died(e: Enemy, killer: Node) -> void:
	if director.finished or not active:
		return
	if killer == null and is_instance_valid(e.by_trap) and MissionScene.current:
		MissionScene.current.pay(level().wires.payer(e.by_trap), int(num("trap")))
	if boons == null:
		return
	var last := round_id != "" and coming.is_empty() and alive().filter(func(o: Enemy) -> bool: return o != e).is_empty()
	_dry += 1
	if not last and not e.boss:
		if _dropped >= int(num("drops")) or randf() > num("drop") * (0.4 + _dry * 0.06) * (4.0 if e.elite else 1.0) or not killer is ForgePlayer:
			return
	var at := level().falls.spot(e)[0] as Vector3 if e._lost else e.global_position
	if not level().reachable(at, _nearest(at)):                       # out there, where only they can go
		return
	_dry = 0
	_dropped += 1
	boons.drop(at)


## Where the next one steps out: a "W" that can be reached from where somebody is standing, not too close and not too far,
## and round a corner if there is one.
func spot() -> Vector3:
	var crowd := director.crowd()
	var points := level().spawn_points("W")
	if crowd.is_empty() or points.is_empty():
		return points[0].pos if not points.is_empty() else Vector3.INF
	var after: ForgePlayer = crowd.pick_random()
	var at := after.global_position
	var space := level().get_world_3d().direct_space_state
	var best := Vector3.INF
	var score := INF
	points = points.duplicate()
	points.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return at.distance_squared_to(a.pos) < at.distance_squared_to(b.pos))
	for p: Dictionary in points:
		var to: Vector3 = p.pos
		if to.distance_to(at) > score:                                   # the rest are further still
			break
		var way := level().way_length(to, at, WAYS)                      # not as the crow flies: right overhead can be a long way round
		var s := (way if way != INF else 1000.0 + to.distance_to(at)) + randf() * 18.0
		if crowd.any(func(c: ForgePlayer) -> bool: return c.global_position.distance_to(to) < NEAR):
			s += 200.0
		elif Combat.line_clear(space, after.head.global_position, to + Vector3.UP * 1.4, [after]):
			s += 12.0
		if s < score:
			score = s
			best = to
	return best


## Where in that cell there's most room beside those who are standing there already.
func _room_at(at: Vector3) -> Vector3:
	var best := at
	var most := -1.0
	for i in 8:
		var to := at + Vector3(randf_range(-0.8, 0.8), 0.1, randf_range(-0.8, 0.8))
		var room := 9.0
		for e: Enemy in alive():
			room = minf(room, e.global_position.distance_to(to))
		if room > most:
			most = room
			best = to
	return best


func _nearest(to: Vector3) -> Vector3:
	var best := to
	var d := INF
	for p in director.crowd():
		if p.global_position.distance_to(to) < d:
			d = p.global_position.distance_to(to)
			best = p.global_position
	return best


## They always know roughly where to look, and whoever has got lost starts again closer by.
func _keep_after_them(up: Array, real: float) -> void:
	for e: Enemy in up:
		var goal := _nearest(e.global_position)
		if e.state != "chase":
			e.alert_to(goal)
		var key := e.get_instance_id()
		if e.global_position.distance_to(goal) < (LOST if not e.boss else LOST * 1.5) and level().way_length(e.global_position, goal, WAYS) < LOST * 2.0:
			_far.erase(key)
			continue
		_far[key] = float(_far.get(key, 0.0)) + real
		if _far[key] > LOST_FOR:
			_far.erase(key)
			var at := spot()
			if at != Vector3.INF:
				e.global_position = _room_at(at)
				e.velocity = Vector3.ZERO
				e.alert_to(goal)


# ------------------------------------------------------------------ saying so

func progress_text() -> String:
	if pause > 0.0:
		return Lang.later("%s: wave %d is coming", [text, wave + 1])
	var until := int(num("until"))
	if round_id != "" and until <= 0:
		return Lang.later("%s: wave %d (%s), %d left", [text, wave, str(WaveRounds.row(round_id).get("name", round_id)), left()])
	return Lang.later("%s: wave %d of %d, %d left", [text, wave, until, left()]) if until > 0 else Lang.later("%s: wave %d, %d left", [text, wave, left()])


## The last few of a wave are on the map, so nobody has to hunt for them.
func spots() -> Array:
	if pause > 0.0 or not coming.is_empty():
		return []
	var up := alive()
	if up.size() > LAST:
		return []
	return at_nodes(up).map(func(s: Dictionary) -> Dictionary: return s.merged({"exact": true}))


# ------------------------------------------------------------------ points

## What a hit of `p`'s was worth. Pellets of one shot count once.
static func pay_hit(rules_: Dictionary, headshot: bool, killed: bool, melee: bool) -> int:
	if killed:
		return int(rules_.kill) + (int(rules_.headshot) if headshot else 0) + (int(rules_.melee) if melee else 0)
	return int(rules_.hit)
