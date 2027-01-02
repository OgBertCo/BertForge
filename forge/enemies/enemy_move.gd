class_name EnemyMove
extends RefCounted
## A special move of an enemy (BERT-FORGE §7.12): something bigger than its gun that you can see coming.
## Rows sit in "moves" of an enemy's row or of a boss's phase:
##   {"move": "slam" | "charge" | "leap" | "barrage" | "volley" | "summon" | "beam" | "pulse" | "seekers", ...numbers, see NUMBERS}
##   every     seconds before it does this again          first     seconds into the fight before the first
##   range     [nearest, furthest] target for it          windup    the warning, in seconds
## A move of your own: a script that extends this, named by "script", with wind_up(), act() and strike().
## Being stunned while winding up cancels a move ("steady": true: it doesn't).

const NUMBERS := {
	"slam": {"every": 7.0, "range": [0.0, 5.0], "windup": 0.8, "recover": 0.6, "damage": 28.0, "radius": 5.0},
	"charge": {"every": 9.0, "range": [5.0, 20.0], "windup": 0.8, "recover": 0.5, "damage": 30.0, "length": 16.0, "speed": 17.0, "width": 2.2, "stun": 1.8},
	"leap": {"every": 9.0, "range": [6.0, 22.0], "windup": 0.5, "recover": 0.6, "damage": 26.0, "radius": 4.0, "air": 0.9},
	"barrage": {"every": 10.0, "range": [4.0, 40.0], "windup": 0.6, "recover": 0.4, "damage": 24.0, "radius": 2.4, "count": 6, "gap": 0.25, "fuse": 1.0, "spread": 4.0},
	"volley": {"every": 8.0, "range": [0.0, 30.0], "windup": 0.6, "recover": 0.4, "damage": 10.0, "count": 18, "arc": 360.0, "times": 2, "gap": 0.5},
	"summon": {"every": 25.0, "range": [0.0, 60.0], "windup": 1.0, "recover": 0.4, "count": 3},
	# the three a big one lives on, out in space (SpaceKeeper) and on its feet: something to hide from, something to get away from, something to shoot down
	"beam": {"every": 12.0, "range": [4.0, 60.0], "windup": 1.4, "recover": 0.7, "damage": 55.0, "lasts": 2.6, "turn": 0.45, "wide": 0.32},          # damage a second; turn in rad/s
	"pulse": {"every": 9.0, "range": [0.0, 7.0], "windup": 1.1, "recover": 0.5, "damage": 22.0, "radius": 8.0, "throws": 17.0},
	"seekers": {"every": 8.0, "range": [6.0, 60.0], "windup": 0.5, "recover": 0.4, "damage": 8.0, "count": 6, "gap": 0.17},
}

var enemy: Enemy
var row := {}
var cool := 0.0
var stage := ""                 # "" | windup | act | recover
var t := 0.0
var _n := 0
var _gap := 0.0
var _dir := Vector3.FORWARD
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _hit := []
var _mark: GroundMark

## What a seeker is like; a row's "projectile" changes it.
const SEEKER := {"speed": 13.0, "size": 0.15, "long": 0.8, "color": "#ff7a3a", "life": 6.0, "homing": 2.3, "radius": 2.6, "blast": 16.0, "shootable": true, "kind": "blast"}


static func create(e: Enemy, r: Dictionary) -> EnemyMove:
	var m: EnemyMove = (load(str(r.script)) as GDScript).new() if r.has("script") else EnemyMove.new()
	m.enemy = e
	m.row = (NUMBERS.get(str(r.get("move", "")), {}) as Dictionary).merged(r, true)
	m.cool = float(r.get("first", float(m.row.get("every", 8.0)) * 0.5))
	return m


func num(k: String, or_else := 0.0) -> float:
	return float(row.get(k, or_else))


func fits(distance: float) -> bool:
	var r: Array = row.get("range", [0.0, 99.0])
	return cool <= 0.0 and distance >= float(r[0]) and distance <= float(r[1])


func start() -> void:
	stage = "windup"
	t = num("windup", 0.6)
	_n = 0
	_hit = []
	Sfx.play_at("charge", enemy.eye(), 0.0)
	if enemy.body_model:
		enemy.body_model.stance = "raise"
	wind_up()


## True while the move lasts.
func tick(delta: float) -> bool:
	t -= delta
	match stage:
		"windup":
			enemy._stand(delta)
			if row.get("move", "") == "beam":
				if is_instance_valid(enemy.target) and enemy._facing_target() < 0.94:
					enemy._face(enemy.target.global_position, delta, 5.0)
				_follow(delta, 1.7 if t > 0.45 else 0.0)                 # it has made up its mind where: a little behind you
			elif row.get("move", "") != "charge" and is_instance_valid(enemy.target):
				enemy._face(enemy.target.global_position, delta, 5.0)
			if t <= 0.0:
				stage = "act"
				t = 0.0
				if enemy.body_model:
					enemy.body_model.stance = ""
				strike()
		"act":
			if not act(delta):
				stage = "recover"
				t = num("recover", 0.4)
		"recover":
			enemy._stand(delta)
			if t <= 0.0:
				finish()
				return false
	return stage != ""


func finish() -> void:
	stage = ""
	cool = num("every", 8.0) * randf_range(0.85, 1.15)
	if enemy.body_model:
		enemy.body_model.stance = ""


func cancel() -> void:
	if is_instance_valid(_mark):
		_mark.queue_free()
	if row.get("move", "") == "beam" and stage in ["windup", "act"]:
		enemy._tell_beam(0.0, 0.0)
	finish()


# ------------------------------------------------------------------ the moves

## The warning begins.
func wind_up() -> void:
	var here := enemy.global_position
	_to = enemy.target.global_position if is_instance_valid(enemy.target) else here - enemy.global_basis.z * 6.0
	match str(row.get("move", "")):
		"slam":
			_mark = _warn(here, num("radius"), t)
		"charge":
			_dir = _to - here
			_dir.y = 0.0
			_dir = _dir.normalized() if _dir.length() > 0.1 else -enemy.global_basis.z
			enemy.set_facing(atan2(-_dir.x, -_dir.z))
			_mark = GroundMark.lane(enemy, here, _dir, num("length"), num("width"), t)
			_show("lane", [here, _dir, num("length"), num("width"), t])
		"beam":
			_say("beam_wind", 4.0)
			enemy.beam_pitch = _pitch_to()
			enemy._tell_beam(t, 0.0)
		"pulse":
			var a := [here + Vector3.UP * float(enemy.def.get("height", 1.8)) * 0.5, num("radius"), t, num("throws"), PlayScene.id_of(enemy)]
			SpaceKeeper.pulse_here(enemy.get_tree().current_scene, a, enemy)
			_show("pulse", a)


## The moment it goes off.
func strike() -> void:
	match str(row.get("move", "")):
		"slam":
			_quake(enemy.global_position, num("radius"))
		"charge":
			_from = enemy.global_position
			t = num("length") / num("speed", 17.0)
			Sfx.play_at("dash", enemy.global_position, 2.0)
		"leap":
			if is_instance_valid(enemy.target):
				_to = _floor_at(enemy.target.global_position)
			var air := num("air", 0.9)
			var v := (_to - enemy.global_position) / air
			v.y += 0.5 * Enemy.GRAVITY * air
			enemy.velocity = v
			t = air
			_mark = _warn(_to, num("radius"), air)
			Sfx.play_at("jump", enemy.global_position, 2.0)
		"summon":
			_summon()
		"beam":
			t = num("lasts")
			_say("beam", 5.0)
			enemy._tell_beam(0.0, t)
		"pulse":
			for b: Node3D in _near(enemy.global_position, num("radius")):
				Combat.apply(b, {"amount": num("damage"), "point": b.global_position + Vector3.UP, "dir": enemy.global_position.direction_to(b.global_position), "source": enemy, "kind": "energy", "headshot_ok": false})


## Every frame until it returns false.
func act(delta: float) -> bool:
	match str(row.get("move", "")):
		"charge":
			enemy.velocity.x = _dir.x * num("speed", 17.0)
			enemy.velocity.z = _dir.z * num("speed", 17.0)
			for b: Node3D in _near(enemy.global_position, num("width") * 0.5 + 0.5):
				_strike_one(b, _dir * 13.0 + Vector3.UP * 5.0)
				return false
			if enemy.is_on_wall() and enemy.get_wall_normal().dot(-_dir) > 0.6:
				enemy._stun = maxf(enemy._stun, num("stun", 1.5))      # your turn
				Game.shake(0.4, enemy.global_position)
				Sfx.play_at("explosion", enemy.global_position, -8.0)
				Fx.dust(enemy, enemy.global_position + Vector3.UP + _dir * 0.6, -_dir)
				return false
			return t > 0.0
		"leap":
			if t <= 0.0 and enemy.is_on_floor() or t < -1.5:
				_quake(enemy.global_position, num("radius"))
				return false
			return true
		"barrage":
			enemy._stand(delta)
			if t <= 0.0:
				t = num("gap", 0.25)
				_n += 1
				_drop_shell()
			return _n < int(row.count)
		"volley":
			enemy._stand(delta)
			if t <= 0.0:
				t = num("gap", 0.5)
				_n += 1
				_fan()
			return _n < int(row.times)
		"beam":
			enemy._stand(delta)
			_follow(delta, 1.0)
			_gap -= delta
			if _gap <= 0.0:
				_gap = 0.1
				_sear()
			return t > 0.0
		"seekers":
			enemy._stand(delta)
			if t <= 0.0:
				t = num("gap", 0.17)
				_n += 1
				_let_go()
			return _n < int(row.count)
	return false


# ------------------------------------------------------------------ what they're made of

## A ring on the floor, for everybody playing.
func _warn(at: Vector3, radius: float, sec: float) -> GroundMark:
	_show("mark", [at, radius, sec])
	return GroundMark.circle(enemy, at, radius, sec)


static func _show(what: String, args: Array) -> void:
	if PlayScene.hosting():
		PlayScene.here.show_all(what, args)


static func show_quake(world: Node3D, at: Vector3, radius: float) -> void:
	Fx.ring(world, at, radius, Color(1.0, 0.75, 0.4), 0.3)
	Fx.dust(world, at + Vector3.UP * 0.2, Vector3.UP)
	Sfx.play_at("slam", at, 2.0)
	Game.shake(0.45, at, 35.0)


## Everybody on the ground around it is hurt and thrown. A jump at the right moment clears it.
func _quake(at: Vector3, radius: float) -> void:
	show_quake(enemy, at, radius)
	_show("quake", [at, radius])
	for b: Node3D in _near(at, radius):
		if b.has_method("is_on_floor") and not b.is_on_floor() and b.global_position.y - at.y > 0.45:
			continue
		var away := b.global_position - at
		away.y = 0.0
		_strike_one(b, away.normalized() * 9.0 + Vector3.UP * 6.0)


func _strike_one(b: Node3D, launch: Vector3) -> void:
	if _hit.has(b):
		return
	_hit.append(b)
	Combat.apply(b, {"amount": num("damage", 20.0), "point": b.global_position + Vector3.UP, "dir": launch.normalized(), "source": enemy,
		"kind": "melee", "launch": launch, "headshot_ok": false})


## Who could be hurt within `radius`, on this storey.
func _near(at: Vector3, radius: float) -> Array:
	return enemy._targets().filter(func(p: Node3D) -> bool:
		return absf(p.global_position.y - at.y) < 2.2 and Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() <= radius)


func _floor_at(p: Vector3) -> Vector3:
	var hit := Combat.ray(enemy.get_world_3d().direct_space_state, p + Vector3.UP * 0.5, p + Vector3.DOWN * 12.0, [enemy, enemy.target], Layers.WORLD)
	return hit.position if not hit.is_empty() else p


## Something comes down where the target is, or will be: a mark on the floor first.
func _drop_shell() -> void:
	if not is_instance_valid(enemy.target):
		return
	var r := num("spread", 4.0)
	var lead: Vector3 = enemy.target.velocity * 0.5 if enemy.target is CharacterBody3D else Vector3.ZERO
	lead.y = 0.0
	var at := enemy.target.global_position + lead + (Vector3(randf_range(-r, r), 0, randf_range(-r, r)) if _n > 1 else Vector3.ZERO)
	at = _floor_at(at)
	var fuse := num("fuse", 1.0)
	_warn(at, num("radius"), fuse)
	var id := enemy.get_instance_id()      # it may be gone by then
	var radius := num("radius")
	var damage := num("damage")
	enemy.get_tree().create_timer(fuse, false, true).timeout.connect(func() -> void:
		var e := instance_from_id(id) as Enemy
		if e and e.is_inside_tree() and e.is_alive():
			Fx.explosion(e, at + Vector3.UP * 0.2, radius)
			Sfx.play_at("explosion", at, -2.0)
			_show("boom", [at + Vector3.UP * 0.2, radius])
			Combat.blast(e, at + Vector3.UP * 0.3, radius, damage, e))


## Shots in a fan, or all round: gaps to stand in, moved over by half a gap the next time.
func _fan() -> void:
	var n := maxi(int(row.count), 1)
	var arc := deg_to_rad(num("arc", 360.0))
	var pr: Dictionary = {"speed": 14.0, "size": 0.18, "life": 5.0, "color": "#ff7a5a", "kind": "energy"}.merged(enemy.weapon.get("projectile", {}), true).merged(row.get("projectile", {}), true)
	var from := enemy.global_position + Vector3.UP * minf(1.1, float(enemy.def.get("height", 1.8)) * 0.6)
	var off := float(enemy.def.get("radius", 0.4)) + 0.4
	var dirs := PackedVector3Array()
	for i in n:
		var a := arc * ((i + 0.5 * (_n % 2)) / n - 0.5)
		dirs.append((-enemy.global_basis.z).rotated(Vector3.UP, a))
	for dir in dirs:
		Projectile.spawn(enemy, from + dir * off, dir, pr, enemy, num("damage", 10.0))
	_show("flies", [from, dirs, pr, off])
	Sfx.play_at("plasma", from, 0.0, Sfx.EARSHOT)


func _say(what: String, loudness: float) -> void:
	Sfx.play_at(what, enemy.global_position, loudness, 90.0)
	_show("noise", [what, enemy.global_position, loudness, 90.0])


func _pitch_to() -> float:
	if not is_instance_valid(enemy.target):
		return 0.0
	var to := enemy.target.global_position + Vector3.UP * 0.9 - (enemy.global_position + Vector3.UP * float(enemy.def.get("height", 1.8)) * 0.62)
	return clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.7, 0.7)


## Turns after them no faster than "turn" says: go round it quicker than that, or behind something.
func _follow(delta: float, k: float) -> void:
	if not is_instance_valid(enemy.target) or k <= 0.0:
		return
	var to := enemy.target.global_position - enemy.global_position
	enemy.set_facing(Enemy.move_toward_angle(enemy.facing(), atan2(-to.x, -to.z), num("turn") * k * delta))
	enemy.beam_pitch = move_toward(enemy.beam_pitch, _pitch_to(), num("turn") * k * delta)


func _sear() -> void:
	var a := enemy.beam_from()
	var b := enemy.beam_end()
	for p: Node3D in enemy._targets():
		var at: Vector3 = p.global_position + Vector3.UP * 0.9
		var on := Geometry3D.get_closest_point_to_segment(at, a, b)
		if Vector2(on.x - at.x, on.z - at.z).length() < num("wide") + 0.4 and absf(on.y - at.y) < num("wide") + 0.95:
			Combat.apply(p, {"amount": num("damage") * 0.1, "point": on, "dir": enemy.beam_dir(), "source": enemy, "kind": "energy", "headshot_ok": false})


## A rocket that comes after them. Not very fast, and it can be shot down.
func _let_go() -> void:
	if not is_instance_valid(enemy.target):
		return
	var shot: Dictionary = SEEKER.merged(row.get("projectile", {}), true)
	var side := 1.0 if _n % 2 else -1.0
	var b := enemy.global_basis
	var from := enemy.global_position + Vector3.UP * float(enemy.def.get("height", 1.8)) * 0.92 + b.x * side * (float(enemy.def.get("radius", 0.4)) + 0.15)
	var roof := Combat.ray(enemy.get_world_3d().direct_space_state, from, from + Vector3.UP * 7.0, [enemy], Layers.WORLD)
	var up := clampf(((roof.position as Vector3).y - from.y - 0.6) / 5.0, 0.0, 0.65) if not roof.is_empty() else 0.65          # not into the ceiling
	var dir := (Vector3.UP * up * randf_range(0.6, 1.0) - b.z * 0.8 + b.x * side * randf_range(0.3, 0.7)).normalized()
	var pr := Projectile.spawn(enemy, from, dir, shot, enemy, num("damage"))
	pr.homing_target = enemy.target
	_say("frame_rocket", -2.0)
	_show("flies", [from, PackedVector3Array([dir]), shot, 0.0, PlayScene.id_of(enemy.target)])


func _summon() -> void:
	enemy.call_wave(row.get("wave", {"count": int(row.count), "kinds": row.get("kinds", [enemy.kind])}))
