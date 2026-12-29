class_name FarPlay
extends RefCounted
## Bots nobody can see, played by numbers (BERT-FORGE §16.5). They stay who they are, with their health, guns and ammunition,
## but the body is switched off: a few times a second they get on along their path, pick up what lies there, and shoot at each
## other by the chance of a hit. Whoever comes near anybody's eyes is real again, right where they are, long before they
## could be made out. RoyaleBots decides what they're after, as it does for the real ones.

const TURN := 0.25                 # seconds from one turn of theirs to the next
const LOOK := 0.1                  # seconds between two looks at who is near
const NEAR := 110.0                # metres round every player in which everybody is real
const AHEAD := 240.0               # and where they look
const KEEP := 1.15                 # who is real stays it this much further out: nobody flickers at the edge
const MIX := 45.0                  # whoever is this close to a real one is real as well: no fight is half and half
const HALF := 0.45                 # metres: how much of somebody there is to hit, from the middle out
const LUCK := 0.5                  # what's left of the chance once they duck and dodge
const CLOSE := 45.0                # metres: whoever is real but further off than this from everybody's eyes is played a little simpler (ForgePlayer.light)
const FULL := 3                    # and of those who are closer, so many have a turn at every step...
const HALVES := 10                 # ...the next up to here at every other one, and whoever comes after that at every fifth

var game: RoyaleGame
var minds := {}                    # id -> {t, path, i, goal_t, foe, seen, shots}
var real_ones := 0                 # bots with a body, at the last look
var blind := false                 # for tests: nobody looks, so all of them go by numbers
var _look_t := 0.0


func _init(g: RoyaleGame) -> void:
	game = g


func tick(real: float) -> void:
	_look_t -= real
	if _look_t <= 0.0:
		_look_t = LOOK
		_look()
	for id: int in minds:
		var p := game.scene.body_of(id)
		if p == null or not p.away:
			continue
		var m: Dictionary = minds[id]
		m.t += real
		if m.t >= TURN:
			var dt: float = m.t
			m.t = 0.0
			_turn(id, p, m, dt)


# ------------------------------------------------------------------ who is near

## Everybody who looks at this game: from where, which way, how much they have in the picture, and how far that matters.
func eyes() -> Array:
	var out := []
	for p in (game.scene.people() if not blind else []):
		var at: ForgePlayer = game.scene.body_of(int(game.scene.looks_at.get(PlayScene.id_of(p), PlayScene.id_of(p))))
		if at == null:
			at = p
		if game.watch and at != p and p.is_local:                  # over their shoulder, and they can look anywhere from there
			out.append({"at": game.watch.cam.global_position, "way": -game.watch.cam.global_basis.z, "cos": 0.3, "far": AHEAD})
			continue
		if at != p:                                                # somebody at another machine does that: we don't know which way they look
			out.append({"at": at.global_position, "way": Vector3.FORWARD, "cos": -1.0, "far": AHEAD * 0.8})
			continue
		var fov: float = at.cam.fov if at.cam and at.is_local else 75.0
		if at.aiming and not at.is_local:
			fov = minf(fov, at.weapons.ads_fov())
		# half of the picture's width, and some more for who is about to turn; a scope brings them closer
		var half := minf(atan(tan(deg_to_rad(fov) * 0.5) * 1.9) + 0.3, PI * 0.5)
		out.append({"at": at.head.global_position, "way": -at.head.global_basis.z, "cos": cos(half), "far": AHEAD * clampf(75.0 / maxf(fov, 8.0), 1.0, 1.8)})
	return out


static func seen_from(all: Array, pos: Vector3, more := 1.0) -> bool:
	for e: Dictionary in all:
		var to: Vector3 = pos - (e.at as Vector3)
		var d := to.length()
		if d < NEAR * more or d < float(e.far) * more and to.dot(e.way) > float(e.cos) * d:
			return true
	return false


func _look() -> void:
	var all := eyes()
	var bodies := {}
	var near := []
	for id: int in game.scene.entries:
		if not game.scene.entries[id].bot:
			continue
		var p := game.scene.body_of(id)
		if p == null or p.puppet or p.dead and not p.down:
			continue
		bodies[id] = p
		if p.dive.how != SkyDive.NONE or seen_from(all, p.global_position, 1.0 if p.away else KEEP):
			near.append(p)
	var real := []
	for id: int in bodies:
		var p: ForgePlayer = bodies[id]
		var is_near := near.has(p)
		if not is_near:
			var reach := MIX if p.away else MIX * KEEP
			for n: ForgePlayer in near:
				if n.dive.how == SkyDive.NONE and n.global_position.distance_squared_to(p.global_position) < reach * reach:
					is_near = true
					break
		if is_near:
			var d := INF
			for e: Dictionary in all:
				d = minf(d, p.global_position.distance_squared_to(e.at))
			real.append([d, p])
		if is_near == p.away:
			_switch(id, p, not is_near)
	real_ones = real.size()
	# however many come together, what they cost stays within bounds: the closest get the most
	real.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in real.size():
		(real[i][1] as ForgePlayer).light = 4 if i >= HALVES else 1 if i >= FULL or float(real[i][0]) > CLOSE * CLOSE else 0
	for v in game.scene.level.vehicles:
		if is_instance_valid(v) and (v.away or v.driver()):
			var them := v.aboard()
			v.set_away(not them.is_empty() and them.all(func(p: ForgePlayer) -> bool: return p.away))


func _switch(id: int, p: ForgePlayer, off: bool) -> void:
	p.set_away(off)
	if off:
		minds[id] = {"t": randf() * TURN, "path": PackedVector3Array(), "i": 0, "goal_t": 0.0, "foe": null, "seen": 0.0, "shots": 0.0}
	else:
		minds.erase(id)
		(p.brain as BotBrain).start_over()


# ------------------------------------------------------------------ their turn

func _turn(id: int, p: ForgePlayer, m: Dictionary, dt: float) -> void:
	if p.down:
		p.down_t -= dt
		if p.down_t <= 0.0:
			p.die(p.last_foe())
		return
	if p.dead or not (p.brain as BotBrain).enabled:
		return
	var foe := _foe(p)
	m.seen = float(m.seen) + dt if foe != null and foe == m.foe else 0.0
	m.foe = foe
	(p.brain as BotBrain).target = foe
	var dist := 0.0
	if foe:
		var to := foe.global_position - p.global_position
		dist = to.length()
		p.set_facing(atan2(-to.x, -to.z))
		if float(m.seen) > float((p.brain as BotBrain).skill().reaction) and not p.ride.drives():
			_shoot(p, foe, dist, m, dt)
	var wheels := (p.brain as BotBrain).driver
	if p.ride.on:
		if p.ride.on.away:                                # else somebody real sits in it, and it goes by itself
			wheels.far(p, dt)
		return
	var busy := game.bots.tend(p, foe != null)
	if p.weapons.belt:
		p.weapons.belt.tick(dt)
	if busy:
		return
	m.goal_t -= dt
	var level := game.scene.level
	if level.on_roof(p.global_position):                 # over the edge first, not down through the house
		if m.get("off", Vector3.INF) == Vector3.INF:
			m.off = level.open_near(p.global_position)
			if m.off == Vector3.INF:
				m.off = level.nearest_floor(p.global_position)
			m.path = PackedVector3Array([Vector3(m.off.x, p.global_position.y, m.off.z), m.off])
			m.i = 0
		m.goal_t = 0.0
	elif m.goal_t <= 0.0 or int(m.i) >= (m.path as PackedVector3Array).size():
		m.off = Vector3.INF
		m.goal_t = randf_range(1.0, 1.6)
		var goal := game.bots.goal_for(p, p.brain as BotBrain, foe != null)
		if goal != Vector3.INF and foe == null:
			goal = wheels.toward(p, goal)
		m.path = game.scene.level.find_path(p.global_position, game.scene.level.leg(p.global_position, goal), BotBrain.WAYS) if goal != Vector3.INF else PackedVector3Array()
		m.i = 0
	_walk(p, m, RoyaleBots.PACE * dt * (0.35 if foe and dist < 25.0 and not game.bots.late(p) else 1.0), foe == null)
	for k in game.scene.level.pickups.near(p.global_position, 1.7):
		k._on_body(p)
	if wheels.want and foe == null:
		wheels.board(p)


func _walk(p: ForgePlayer, m: Dictionary, metres: float, turn: bool) -> void:
	var path: PackedVector3Array = m.path
	var at := p.global_position
	while metres > 0.0 and int(m.i) < path.size():
		var to := path[int(m.i)] - at
		var d := to.length()
		if turn and Vector2(to.x, to.z).length() > 0.1:
			p.set_facing(atan2(-to.x, -to.z))
		if d > metres:
			at += to / d * metres
			break
		at = path[int(m.i)]
		metres -= d
		m.i = int(m.i) + 1
	p.global_position = at


## The one they'd turn to, if they can see them.
func _foe(p: ForgePlayer) -> ForgePlayer:
	var best: ForgePlayer = null
	var bd := INF
	for id: int in game.scene.entries:
		var n := game.scene.body_of(id)
		if n == null or n == p or n.dead or n.dive.how != SkyDive.NONE or n.team == p.team:
			continue
		var want := game.bots.wants(p, n, n.global_position.distance_to(p.global_position))
		if want < bd:
			bd = want
			best = n
	if best and Combat.line_clear(p.get_world_3d().direct_space_state, p.global_position + Vector3.UP * 1.5, best.global_position + Vector3.UP * 1.2, [p, best]):
		return best
	return null


## So many shots in this time, each with its chance. Without a gun it's fists, close up.
func _shoot(p: ForgePlayer, foe: ForgePlayer, dist: float, m: Dictionary, dt: float) -> void:
	var sk := (p.brain as BotBrain).skill()
	var gun := best_gun(p, dist)
	var w := p.weapons.def_of(gun)
	var chance := 0.75
	var hurt := 16.0
	var pace := 1.6
	if gun == "":
		if dist > 2.8:
			return
	else:
		chance = hit_chance(w, sk, dist)
		hurt = hurts(w)
		pace = shots_a_second(w, sk)
	m.shots = float(m.shots) + pace * dt
	var n := int(m.shots)
	m.shots = float(m.shots) - n
	if gun != "":
		n = _spend(p, gun, w, n)
	var hits := 0
	for i in n:
		hits += int(randf() < chance)
	if hits > 0:
		var r := foe.take_damage({"amount": hurt * hits * p.damage_scale * p.bot_scale, "source": p, "kind": "bullet" if gun != "" else "melee",
			"point": foe.global_position + Vector3.UP, "dir": (foe.global_position - p.global_position).normalized()})
		p.report_hit(foe, r)


## The gun that does most at this distance, of those with something in them. "": none.
static func best_gun(p: ForgePlayer, dist: float) -> String:
	var best := ""
	var most := 0.0
	var sk := (p.brain as BotBrain).skill()
	for k: String in p.weapons.owned:
		if p.weapons.is_melee_key(k) or not (p.brain as BotBrain).suits(p, k, dist):
			continue
		var w := p.weapons.def_of(k)
		var worth := hurts(w) * shots_a_second(w, sk) * hit_chance(w, sk, dist)
		if worth > most:
			most = worth
			best = k
	return best


## What one shot does if it hits; of a blast, what somebody gets who doesn't stand right in it.
static func hurts(w: Dictionary) -> float:
	return float(w.get("damage", 10.0)) * int(w.get("pellets", 1)) + float((w.get("projectile", {}) as Dictionary).get("blast", 0.0)) * 0.55


static func shots_a_second(w: Dictionary, sk: Dictionary) -> float:
	var gap := maxf(float(w.get("rate", 0.2)), 0.02)
	var pace := (1.0 / gap) * 0.45 * float(sk.burst) if w.get("auto", false) == true else minf(1.0 / gap, float(sk.taps))
	var mag := float(w.get("mag", 10))
	return mag / (mag / pace + float(w.get("reload", 1.5)))


static func hit_chance(w: Dictionary, sk: Dictionary, dist: float) -> float:
	if dist > float(w.get("range", 100.0)):
		return 0.0
	var off := float(sk.aim_error) * 0.6 + deg_to_rad(float(w.get("spread", 2.0))) * 0.5        # how far a shot goes astray, in radians
	return clampf(HALF / maxf(dist * off, 0.01), 0.0, 1.0) * LUCK


## Takes the shots out of the gun, and what goes back in out of the pocket. How many there were.
func _spend(p: ForgePlayer, gun: String, w: Dictionary, n: int) -> int:
	var ammo := str(w.get("ammo", ""))
	if ammo == "":
		return n
	var mag := int(p.weapons.mags.get(gun + "|r", 0))
	var left := int(p.weapons.reserve.get(ammo, 0))
	n = mini(n, mag + left)
	mag -= n
	if mag <= 0:
		var more := mini(int(w.get("mag", 10)), left + mini(mag, 0))
		left += mini(mag, 0) - more
		mag = more
	p.weapons.mags[gun + "|r"] = maxi(mag, 0)
	p.weapons.reserve[ammo] = maxi(left, 0)
	return n
