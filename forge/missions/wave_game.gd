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

const RULES := {
	"first": 10.0,               # seconds before the first wave
	"break": 14.0,               # between one and the next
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
}
const TAG := "wave_game"
const LAST := 3                  # so few left: they're on the map
const NEAR := 9.0                # nobody steps out this close to a player
const LOST := 38.0               # further away than this for LOST_FOR seconds, one comes in again somewhere better
const LOST_FOR := 14.0

var rules := {}
var wave := 0
var coming: Array = []           # [{kind, hp}] still to come in this wave
var pause := 0.0                 # seconds until the next wave, 0: in the middle of one
var _t := 0.0
var _look := 0.0
var _far := {}                   # instance id -> seconds


func default_text() -> String:
	return Lang.later("Hold out")


static func rules_of(row: Dictionary) -> Dictionary:
	return RULES.merged(Registry.wave_rules, true).merged(row, true)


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
	return {"wave": wave if pause > 0.0 else wave - 1}


## A checkpoint goes back to the quiet before the wave they were in.
func load_state(d: Dictionary) -> void:
	wave = int(d.wave)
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
	if _t <= 0.0 and not coming.is_empty() and up.size() < int(num("at_once")):
		_t = maxf(num("every") - num("hurry") * wave, 0.25)
		_send(coming.pop_front())
	_look -= real
	if _look <= 0.0:
		_look = 1.0
		_keep_after_them(up, 1.0)
	if coming.is_empty() and up.is_empty():
		_over()


func alive() -> Array:
	return tree().get_nodes_in_group("enemy").filter(func(e: Enemy) -> bool: return e.tag == TAG and e.is_alive())


func left() -> int:
	return coming.size() + alive().size()


func begin(n: int) -> void:
	wave = n
	pause = 0.0
	director.hud_timer(-1.0)
	coming = line_up(rules, n, director.crowd().size())
	_t = 0.0
	director.banner(Lang.later("Wave %d", n), "", UiKit.WARN)
	director.sound("wave")
	director.radio_event("wave:%d" % n)


func _over() -> void:
	director.radio_event("cleared_wave:%d" % wave)
	director.wave_over(wave)
	if int(num("until")) > 0 and wave >= int(num("until")):
		complete()
		return
	pause = maxf(num("break"), 0.1)
	director.banner(Lang.later("Wave %d is over", wave), "", UiKit.OK)
	director.sound("objective")


## Who comes in wave `n`, in this order.
static func line_up(rules_: Dictionary, n: int, players := 1) -> Array:
	var r := rules_
	var many := float(r.count) + float(r.grow) * (n - 1)
	many *= (1.0 + float(r.players) * maxi(players - 1, 0)) * Difficulty.of("wave_size")
	var bosses: Array = r.get("bosses", [])
	var every := int(r.boss_every)
	var boss := not bosses.is_empty() and every > 0 and n % every == 0
	if boss:
		many *= 0.5
	var health := 1.0 + float(r.health) * (n - 1)
	var pool := []
	var total := 0.0
	for k: Variant in r.kinds:
		var row: Dictionary = k if k is Dictionary else {"kind": k}
		if int(row.get("from", 1)) <= n and Registry.enemies.has(str(row.kind)):
			pool.append(row)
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
		out.append({"kind": str(got.kind), "hp": health})
	if boss:
		var who := str(bosses[(n / every - 1) % bosses.size()])
		var again := (n / every - 1) / bosses.size()             # the second time round they've been practising
		out.insert(out.size() / 3, {"kind": who, "hp": (1.0 + 0.35 * again) * (1.0 + 0.4 * maxi(players - 1, 0))})
	return out


func _send(c: Dictionary) -> void:
	var at := spot()
	if at == Vector3.INF:
		return
	var e := Enemy.create(c.kind, {"tag": TAG, "hp_mult": c.hp})
	e.wave = true
	e.position = at + Vector3(randf_range(-0.6, 0.6), 0.1, randf_range(-0.6, 0.6))
	level().entities.add_child(e)
	e.alert_to(_nearest(at))
	Fx.burst(e, e.global_position + Vector3.UP, Vector3.UP, Color(0.7, 0.4, 1.0), 14, 3.0, 0.06, 3.0, 0.0, 0.5)
	Sfx.play_at("spawn", e.global_position)


## Where the next one steps out: a "W" that can be reached from where somebody is standing, not too close and not too far,
## and round a corner if there is one.
func spot() -> Vector3:
	var crowd := director.crowd()
	var points := level().spawn_points("W")
	if crowd.is_empty() or points.is_empty():
		return points[0].pos if not points.is_empty() else Vector3.INF
	var after: ForgePlayer = crowd.pick_random()
	var at := after.global_position
	var open := points.filter(func(p: Dictionary) -> bool: return level().reachable(p.pos, at))
	if open.is_empty():
		open = points
	var space := level().get_world_3d().direct_space_state
	var best := Vector3.INF
	var score := INF
	for p: Dictionary in open:
		var to: Vector3 = p.pos
		var s := to.distance_to(at) + absf(to.y - at.y) * 2.0 + randf() * 14.0
		if crowd.any(func(c: ForgePlayer) -> bool: return c.global_position.distance_to(to) < NEAR):
			s += 200.0
		elif Combat.line_clear(space, after.head.global_position, to + Vector3.UP * 1.4, [after]):
			s += 12.0
		if s < score:
			score = s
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
		if e.boss or e.global_position.distance_to(goal) < LOST and level().reachable(e.global_position, goal):
			_far.erase(key)
			continue
		_far[key] = float(_far.get(key, 0.0)) + real
		if _far[key] > LOST_FOR:
			_far.erase(key)
			var at := spot()
			if at != Vector3.INF:
				e.global_position = at + Vector3.UP * 0.1
				e.velocity = Vector3.ZERO
				e.alert_to(goal)


# ------------------------------------------------------------------ saying so

func progress_text() -> String:
	if pause > 0.0:
		return Lang.later("%s: wave %d is coming", [text, wave + 1])
	var until := int(num("until"))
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
