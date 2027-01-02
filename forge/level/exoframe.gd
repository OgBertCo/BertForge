class_name Exoframe
extends Vehicle
## A pod for one that flies any way it likes (BERT-FORGE §4.16): a row of the game's `vehicles` table with "flies": true. It
## moves along and turns round all three of its axes, whatever is up or down, and stops by itself when it's left alone. Two arms
## hang from its sides (FrameArm), two guns under its chin and a rack of rockets on its back (FrameGuns); one key goes from the
## arms to the guns and back. Riding hands it what the pilot wants.
##
## Row keys, on top of those of Vehicle (metres, from the middle of the pod, the front towards +z):
##   base: how deep below its middle it stands      radius: how much room it needs all round
##   top, fast (m/s, and with its afterburner), eager (how soon it has that speed), turn (rad/s at most)
##   shield, and how much of it comes back in a second: mend      jets [[x, y, z, how wide], ...]
##   loud {idle, thrust, boost, cold}: how far off its engines give it away, 1 = as far as somebody can see
##   glass: the model of the canopy, something to look through      cage: the ribs that hold it, which whoever sits inside doesn't see
##   arms, laser, rockets: FrameArm, FrameGuns      lamp {at, color, energy, far, wide}: shines ahead while its engines run

signal switched(armed: bool)

const SPRING := 15.0               # how soon a turn that has been asked for is done
const ROLLS := 2.3                 # rad/s
const OWED := 0.85                 # radians at most that it still has to turn
const HARD := 18.0                 # m/s into something from which it hurts
const WORST := 90.0                # and the most one knock does
const BOUNCE := 0.35
const SETTLES := 2.2               # m/s: slower than that and left alone, it stops
const IDLE := 1.6                  # how soon one with nobody in it stops
const COLD := 3.4                  # m/s² with its engines off: a puff of gas
const COLD_TOP := 7.0              # m/s, and no faster than that by puffs alone
const LEVEL := 0.45                # rad/s back to level by itself
const LEVEL_FAST := 2.6            # and when it's asked to
const COVER := 0.72                # cosine: how far off to the side something it holds still stops a shot
const REST := 4.5                  # seconds without a hit until the shield comes back

# --- what the pilot wants (Riding)
var push := Vector3.ZERO           # right, up, back: -1..1 each
var look := Vector2.ZERO           # radians still to turn, to the right and up
var roll_in := 0.0                 # 1 over to the right
var boost := false
var soft := 0.0                    # seconds a knock does nothing: it has just had one, or something else has thrown it
var cold := false                  # engines off: it goes on the way it went, and hardly anybody notices
var levels := false                # upright again, as fast as it can

var armed := false                 # guns out, the arms folded away
var shield := 0.0
var loud := 0.0                    # how far it's noticed just now
var spin := Vector3.ZERO           # rad/s: nose up, to the left, over to the left
var arms: Array[FrameArm] = []
var guns: FrameGuns
var _rolls := 0.0
var _quiet := 0.0                  # seconds since the last hit
var _jets: Array[MeshInstance3D] = []
var _jet_light: OmniLight3D
var _lamp: SpotLight3D
var _bank := Vector2.ZERO
var _glow := 0.06
var _shell: Array[MeshInstance3D] = []       # what of it shines with its engines
var _glass: Node3D
var _cage: Node3D
var _noise := 0.0                  # what its guns add to that
var _spot := Vector3.ZERO           # what's under the crosshair, and the tick that was found out in
var _spot_at := -1


static func problems_of(vehicle_id: String, r: Dictionary) -> Array:
	var out := []
	if (r.get("seats", []) as Array).size() != 1:
		out.append("\"%s\" flies: it has one seat, the pilot's." % vehicle_id)
	if float(r.get("top", 0.0)) <= 0.0 or float(r.get("radius", 0.0)) <= 0.0:
		out.append("\"%s\" flies: it needs \"top\" and \"radius\"." % vehicle_id)
	return out


func _ready() -> void:
	position += basis.y * -float(row.get("base", 0.0)) if not has_meta("afloat") else Vector3.ZERO
	super()
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	floor_snap_length = 0.0
	wall_min_slide_angle = 0.0
	shield = max_shield()
	Still.wake(art)                            # its engines glow as hard as they work
	for m: MeshInstance3D in art.find_children("*", "MeshInstance3D", true, false):
		_shell.append(m)
	for i in 2:
		if row.has("arms"):
			var a := FrameArm.make(self, 1 - i * 2)
			art.add_child(a)
			arms.append(a)
	guns = FrameGuns.new()
	guns.frame = self
	add_child(guns)
	for j: Array in row.get("jets", []):
		_jets.append(_jet(j))
	_jet_light = OmniLight3D.new()
	_jet_light.light_color = Color(row.get("glow", "#5fe6ff"))
	_jet_light.omni_range = 7.0
	_jet_light.light_energy = 0.0
	_jet_light.position = Vector3(0, 0, size().z * 0.5 + 0.8)
	add_child(_jet_light)
	if row.has("lamp"):
		var l: Dictionary = row.lamp
		_lamp = SpotLight3D.new()
		_lamp.light_color = Color(l.get("color", "#fff2d6"))
		_lamp.spot_range = float(l.get("far", 90.0))
		_lamp.spot_angle = float(l.get("wide", 30.0))
		_lamp.spot_attenuation = 0.8
		_lamp.light_energy = 0.0
		_lamp.position = Space.vec(l.get("at", [0, 0, 1.4])) * Vector3(1, 1, -1)
		add_child(_lamp)
	if row.has("glass"):
		_glass = _canopy()
		art.add_child(_glass)
	if row.has("cage"):
		_cage = Prop.build_model({"model": str(row.cage), "size": row.get("size", 0.05)})
		_cage.name = "Cage"
		_cage.position.y = float(row.get("base", 0.0))
		art.add_child(_cage)
		Still.make(_cage)


func _shape() -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = float(row.get("radius", 1.4))
	cs.shape = s
	return cs


func max_shield() -> float:
	return float(row.get("shield", 0.0))


## What the pilot looks out of: seen through, and a little of the light on it.
func _canopy() -> Node3D:
	var m := Prop.build_model({"model": str(row.glass), "size": row.get("size", 0.05)})
	m.name = "Glass"
	m.position.y = float(row.get("base", 0.0))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://forge/shaders/canopy.gdshader")
	mat.set_shader_parameter("tint", Color(row.get("glass_color", "#9fe4ff")))
	for g: GeometryInstance3D in ([m] if m is GeometryInstance3D else []) + m.find_children("*", "GeometryInstance3D", true, false):
		g.material_override = mat
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func _jet(j: Array) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = float(j[3])
	c.height = 1.0
	c.radial_segments = 8
	c.rings = 1
	c.cap_bottom = false
	mi.mesh = c
	mi.material_override = _flame()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation.x = -PI * 0.5                # its point away from the nozzle
	mi.position = Vector3(float(j[0]), float(j[1]), float(j[2]))
	art.add_child(mi)
	return mi


static var _flames := {}

func _flame() -> StandardMaterial3D:
	var c := Color(row.get("glow", "#5fe6ff"))
	if not _flames.has(c):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(c, 0.3)
		_flames[c] = Fx.keep(m)
	return _flames[c]


# ------------------------------------------------------------------ getting in and out

func hand_at(who: Node3D) -> Vector3:
	var half := size() * 0.5
	return to_global(to_local(who.global_position + who.global_basis.y * 1.2).clamp(-half, half))


func interact_prompt(who: Node) -> String:
	var p := who as ForgePlayer
	if p == null or p.ride.on or velocity.length() > 12.0 or free_seat(p) < 0:
		return ""
	return Lang.t("Climb into the %s", [title()])


func put_in(i: int, p: ForgePlayer) -> void:
	if i >= riders.size() or rider(i) == p:
		return
	riders[i] = p
	armed = false
	cold = false
	look = Vector2.ZERO
	p.ride.take(self, i)
	_wake()
	Sfx.play_at("canopy", global_position, 0.0)
	Sfx.play_at("frame_start", global_position, 0.0, 40.0)


func let_out(p: ForgePlayer) -> void:
	for a in arms:
		a.drop()
	super(p)
	Sfx.play_at("canopy", global_position, -2.0)


## In front of the glass, or wherever there's room for somebody: above it, beside it, under it.
func beside(p: ForgePlayer, i: int) -> Vector3:
	if not Space.adrift(global_position):
		return super(p, i)
	var space := get_world_3d().direct_space_state
	var far := size() * 0.5 + Vector3.ONE * 0.95
	var mid := Vector3(0, 0.9, 0)                       # of somebody, from their feet
	for l: Vector3 in [Vector3(0, 0, -far.z), Vector3(0, far.y, 0), Vector3(-far.x, 0, 0), Vector3(far.x, 0, 0), Vector3(0, -far.y, 0), Vector3(0, 0, far.z)]:
		var at := global_transform * l
		var q := PhysicsShapeQueryParameters3D.new()
		var s := SphereShape3D.new()
		s.radius = 0.8
		q.shape = s
		q.transform = Transform3D(Basis.IDENTITY, at)
		q.collision_mask = Layers.WORLD | Layers.SNAG
		if space.intersect_shape(q, 1).is_empty() and Combat.line_clear(space, global_position, at, [p, hull]):
			return at - global_basis * mid
	return global_transform * Vector3(0, far.y, 0) - global_basis * mid


# ------------------------------------------------------------------ flying

## Turned by so much, by and by.
func steer(by: Vector2) -> void:
	look = (look + by).limit_length(OWED)
	if by != Vector2.ZERO:
		_wake()


func switch(guns_out: bool) -> void:
	if armed == guns_out:
		return
	armed = guns_out
	for a in arms:
		a.drop()
	guns.stop()
	Sfx.play_at("frame_switch", global_position, -2.0, 30.0)
	switched.emit(armed)


## How much harder what the arms have makes everything.
func load_() -> float:
	var out := 1.0
	for a in arms:
		out += a.heavy()
	return out


func _step(delta: float) -> void:
	if wrecked:
		_tumble(delta)
		return
	if driver() == null:
		push = Vector3.ZERO
		look = Vector2.ZERO
		roll_in = 0.0
		boost = false
		cold = false
		velocity *= exp(-IDLE * delta)            # parked: it holds itself where it is
		for a in arms:                            # nobody's at the sticks
			if a.state in [FrameArm.HAUL, FrameArm.HOLD]:
				a.drop()
			elif a.busy():
				a.tick(delta, false)
	_come_about(delta)
	var heavy := load_()
	if cold:
		var puff := basis * push.limit_length(1.0)
		if velocity.dot(puff) < COLD_TOP:          # to correct with, not to get anywhere
			velocity += puff * COLD * delta
	elif driver():
		_thrust(heavy, delta)
	for a in arms:
		a.pull(delta)
	if Space.here:
		velocity += Space.here.back_in(global_position) * delta
	if not _sane():
		return
	var before := velocity
	move_and_slide()
	if not _sane():
		return
	_knock(before)
	speed = velocity.dot(-basis.z)
	if velocity.length_squared() > RAM * RAM * 4.0:
		_ram()


## Nothing slows it down but its own jets. Each way it's pushed it has the speed for soon; ahead or astern with power on, it also
## stops slipping sideways, so that it goes where its nose points. What nobody asks for stays as it is: let go and it drifts on,
## whichever way it's turned, until the other way is pushed. Nearly standing still, it stops for good.
func _thrust(heavy: float, delta: float) -> void:
	var less := lerpf(1.0, heavy, 0.5)
	var top := (float(row.get("fast", 40.0)) if boost else float(row.get("top", 24.0))) / less
	var eager := float(row.get("eager", 1.7)) / heavy
	var k := 1.0 - exp(-eager * delta)
	if push == Vector3.ZERO and (Game.settings.get("flight_brake", false) == true or velocity.length() < SETTLES):
		velocity *= 1.0 - k
		return
	var v := basis.inverse() * velocity
	var want := push.limit_length(1.0) * top
	for i in 3:
		if push[i] != 0.0:
			var over := v[i] * push[i] > 0.0 and absf(v[i]) > absf(want[i])        # faster that way already: it keeps most of that for a while
			v[i] += (want[i] - v[i]) * (1.0 - exp(-0.4 * delta) if over else k)
		elif push.z != 0.0 and i != 2:
			v[i] *= 1.0 - k
	velocity = basis * v


func _come_about(delta: float) -> void:
	var most := float(row.get("turn", 3.2)) / lerpf(1.0, load_(), 0.35) * delta
	var part := (look * (1.0 - exp(-SPRING * delta))).limit_length(most)
	look -= part
	_rolls = lerpf(_rolls, -roll_in * ROLLS, 1.0 - exp(-7.0 * delta))
	var back := _rolls * delta
	if roll_in == 0.0:
		back += _level(delta)
	basis = (basis * Basis(Vector3.UP, -part.x) * Basis(Vector3.RIGHT, part.y) * Basis(Vector3.BACK, back)).orthonormalized()
	_tilt = basis
	spin = spin.lerp(Vector3(part.y, -part.x, back) / maxf(delta, 0.001), 1.0 - exp(-10.0 * delta))
	var f := -basis.z
	if absf(f.y) < 0.985:
		heading = atan2(-f.x, -f.z)


## Somebody who doesn't roll ends up the right way round by and by, unless they're on their head: that they've wanted.
func _level(delta: float) -> float:
	var f := -basis.z
	if driver() == null:
		levels = false
	if levels and absf(f.y) > 0.78:                            # straight up or down: the nose comes back to the horizon first
		basis = Space.to_horizon(basis, LEVEL_FAST * delta)
	if absf(f.y) > 0.86 or driver() == null:
		return 0.0
	var up := (Vector3.UP - f * f.y).normalized()
	var off := atan2(basis.x.dot(up), basis.y.dot(up))          # how far its right side is up
	if levels:
		if absf(off) < 0.02 and absf(f.y) < 0.8:
			levels = false
		return clampf(-off * 6.0, -LEVEL_FAST, LEVEL_FAST) * delta
	if Game.settings.get("frame_level", true) != true or cold or absf(off) > 1.25 or absf(off) < 0.01 or velocity.length() < 3.0:
		return 0.0
	return clampf(-off * 1.2, -LEVEL, LEVEL) * delta


## Burnt out, and nobody at the controls.
func _tumble(delta: float) -> void:
	basis = (basis * Basis(Vector3(0.5, 0.3, 0.8).normalized(), 0.35 * delta)).orthonormalized()
	velocity *= exp(-0.12 * delta)
	var before := velocity
	move_and_slide()
	if get_slide_collision_count() > 0:
		velocity = before.bounce(get_slide_collision(0).get_normal()) * 0.4


## Off whatever it runs into, a little. What drifts about gives way.
func _knock(before: Vector3) -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		var into := -before.dot(n)
		if c.get_collider() is Drifter:
			var d := c.get_collider() as Drifter
			d.shove(-n * maxf(into, 1.0) * weight() * 260.0, c.get_position())
			into *= 0.3
		if into < 2.0:
			continue
		velocity += n * into * BOUNCE
		if into > HARD and soft <= 0.0:
			soft = 0.5
			_suffer(minf((into - HARD) * 5.0, WORST), driver())
			Sfx.play_at("crash", c.get_position(), clampf((into - HARD) * 0.7 - 6.0, -6.0, 5.0), 60.0)
			Fx.sparks(self, c.get_position(), n)
			if _with_us():
				Game.shake(clampf(into * 0.03, 0.2, 0.8))
				Rumble.play(0.6, 0.7, 0.2)
		elif into > 5.0:
			Sfx.play_at("hit_metal", c.get_position(), -8.0)
		return


## Whoever is in front of it, any way up.
func _ram() -> void:
	var fast := velocity.length()
	var way := velocity / fast
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = float(row.get("radius", 1.4)) + 0.35
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, global_position + way * 0.5)
	q.collision_mask = Layers.PLAYER | Layers.ACTOR
	q.exclude = [hull.get_rid()]
	var now := Time.get_ticks_msec()
	for h in get_world_3d().direct_space_state.intersect_shape(q, 8):
		var who := Combat.damageable_of(h.collider) as Node3D
		if who == null or riders.has(who) or holds(who) or now - int(_hit.get(who.get_instance_id(), -9999)) < 700:
			continue
		if (who.global_position - global_position).dot(way) < -0.3:
			continue
		_hit[who.get_instance_id()] = now
		var d := driver()
		if d != null and not Combat.hostile(d, who):
			continue
		var r := Combat.apply(who, {"amount": (fast - RAM) * 5.0, "point": who.global_position + Vector3.UP * 0.8, "dir": way, "source": d, "kind": "ram", "launch": way * minf(fast * 0.9, 22.0)})
		if d and not r.is_empty():
			d.report_hit(who, r)
		Sfx.play_at("kick", who.global_position, 4.0)
		velocity *= 0.85


# ------------------------------------------------------------------ where it points

## What's under the pilot's crosshair, in the world. The camera hangs above and behind the pod, so everything it shoots, punches
## and throws goes from where that is to this.
func aim_spot() -> Vector3:
	if _spot_at == Engine.get_physics_frames():
		return _spot
	_spot_at = Engine.get_physics_frames()
	var p := driver()
	var from := Transform3D(basis, global_position)
	if p and p.is_local and not p.puppet and p.active_camera():
		from = p.active_camera().global_transform
	var dir := -from.basis.z
	var begins := maxf((global_position - from.origin).dot(dir), 0.0) + 2.5
	var without: Array = [self, hull, p]
	for a in arms:
		if is_instance_valid(a.thing):
			without.append(a.thing)
	var hit := Combat.ray(get_world_3d().direct_space_state, from.origin + dir * begins, from.origin + dir * 600.0, without)
	_spot = hit.position if not hit.is_empty() else from.origin + dir * 400.0
	if _spot.distance_to(global_position) < 5.0:
		_spot = global_position + dir * 5.0
	return _spot


## Which way something has to leave from here to get there.
func aim_from(from: Vector3) -> Vector3:
	var to := aim_spot() - from
	return to.normalized() if to.dot(-basis.z) > 0.0 else -basis.z


## One of its arms has done something everybody has to know about.
func arm_did(a: FrameArm, what: String, with: Node3D = null, v := Vector3.ZERO) -> void:
	if _with_us() and Hints.current:
		Hints.current.did("claw" if what == "grip" else "claw_" + what)
	if PlayScene.here and PlayScene.here.online:
		PlayScene.here.send_arm(self, arms.find(a), what, with if with else a.thing, v)


## Its shield is whole again, and some of its hull.
func patch_up(hull_hp: float) -> void:
	shield = max_shield()
	hp = minf(hp + hull_hp, max_hp())
	_wake()


func holds(n: Node) -> bool:
	for a in arms:
		if a.thing == n:
			return true
	return false


func place(at: Vector3, face: float) -> void:
	super(at, face)
	look = Vector2.ZERO
	spin = Vector3.ZERO
	_rolls = 0.0


func water() -> float:
	return 0.0


# ------------------------------------------------------------------ on another machine

func _follow(delta: float) -> void:
	super(delta)
	look = Vector2.ZERO
	speed = velocity.dot(-basis.z)


## What the others have to know besides where it is, twenty times a second.
func told() -> Array:
	return [armed, cold, boost, push.snapped(Vector3.ONE * 0.1), arms.map(func(a: FrameArm) -> Array: return a.told())]


func hear(what: Array) -> void:
	armed = what[0]
	cold = what[1]
	boost = what[2]
	push = what[3]
	for i in mini(arms.size(), (what[4] as Array).size()):
		arms[i].shown = {"s": what[4][i][0], "tip": what[4][i][1]}


func net_state() -> Dictionary:
	var d := super()
	d.erase("yaw")
	if d.has("at"):
		var q := basis.get_rotation_quaternion()
		d["way"] = [snappedf(q.x, 0.001), snappedf(q.y, 0.001), snappedf(q.z, 0.001), snappedf(q.w, 0.001)]
	if shield < max_shield():
		d["sh"] = ceili(shield / max_shield() * 20.0)
	return d


func net_load(d: Dictionary) -> void:
	var had := hp / max_hp() * 40.0 + shield / maxf(max_shield(), 1.0) * 20.0
	shield = max_shield() * float(d.get("sh", 20)) / 20.0
	super(d.merged({"yaw": heading}) if d.has("at") else d)
	if d.has("at") and driver() == null and not _net.is_empty():
		var w: Array = d.get("way", [0, 0, 0, 1])
		_net["t"] = Transform3D(Basis(Quaternion(float(w[0]), float(w[1]), float(w[2]), float(w[3])).normalized()), d.at)
	if had - (hp / max_hp() * 40.0 + shield / maxf(max_shield(), 1.0) * 20.0) > 1.0 and _with_us():
		_felt()


func save_state() -> Dictionary:
	var q := basis.get_rotation_quaternion()
	return super().merged({"way": [q.x, q.y, q.z, q.w], "rockets": guns.rockets, "shield": shield})


func load_state(d: Dictionary) -> void:
	super(d)
	if d.has("way"):
		basis = Basis(Quaternion(float(d.way[0]), float(d.way[1]), float(d.way[2]), float(d.way[3])).normalized())
		_tilt = basis
	shield = float(d.get("shield", max_shield()))
	guns.rockets = int(d.get("rockets", guns.rockets))


# ------------------------------------------------------------------ what it takes

func take_damage(info: Dictionary) -> Dictionary:
	if wrecked:
		return {}
	var src: Variant = info.get("source")
	if is_instance_valid(src) and (src == driver() or driver() and src is Node and not Combat.hostile(driver(), src)):
		return {}
	var amt := float(info.get("amount", 0.0))
	var at: Vector3 = info.get("point", global_position)
	var dir: Vector3 = info.get("dir", Vector3.ZERO)
	var cover := _covered(dir)
	if cover:                                     # what it holds out in front of itself takes it
		return Combat.apply(cover, info)
	if shield > 0.0:
		Fx.burst(self, at, -dir if dir != Vector3.ZERO else basis.y, Color(row.get("glow", "#5fe6ff")), 8, 4.0, 0.06, 3.0, 0.0, 0.35)
		Sfx.play_at("shield_hit", at, -4.0)
	else:
		Fx.sparks(self, at, -dir if dir != Vector3.ZERO else basis.y)
		Sfx.play_at("hit_metal", at, -4.0)
	_suffer(amt, src)
	return {"dealt": amt, "killed": false}


## Something that one of its arms holds up between it and where this comes from.
func _covered(dir: Vector3) -> Node3D:
	if dir.length_squared() < 0.1:
		return null
	for a in arms:
		if a.state == FrameArm.HOLD and is_instance_valid(a.thing) and a.thing.grip_size() > 0.45 and (FrameArm.middle(a.thing) - global_position).normalized().dot(-dir.normalized()) > COVER:
			return a.thing
	return null


func _suffer(amount: float, src: Variant) -> void:
	if amount <= 0.0 or wrecked:
		return
	if PlayScene.mine(self):
		_quiet = 0.0
		var off := minf(shield, amount)
		if off > 0.0 and off >= shield:
			Sfx.play_at("shield_gone", global_position, 2.0, 60.0)
		shield -= off
		amount -= off
		if _with_us():
			_felt()
	super(amount, src)


## The one inside notices.
func _felt() -> void:
	Game.shake(0.18 if shield > 0.0 else 0.3)
	Rumble.play(0.3, 0.5, 0.12)
	var p := driver()
	if p:
		p.hurt_flash = maxf(p.hurt_flash, 0.35 if shield > 0.0 else 0.8)


func _ail(delta: float) -> void:
	super(delta)
	_quiet += delta
	soft = maxf(soft - delta, 0.0)
	if PlayScene.mine(self) and _quiet > REST and shield < max_shield() and not wrecked:
		shield = minf(shield + float(row.get("mend", 25.0)) * delta, max_shield())
		_wake()


## Out of it alive, and there's no other.
func _burst() -> void:
	for a in arms:
		a.drop()
	super()
	velocity *= 0.5


# ------------------------------------------------------------------ what it looks and sounds like

## Somebody has shot with it: that's noticed from further off for a moment.
func heard(how_far: float) -> void:
	_noise = maxf(_noise, how_far)


func _dress(delta: float) -> void:
	for n: Node3D in [_glass, _cage]:         # the one inside looks past them
		if n:
			n.visible = not (_with_us() and driver().camera_mode == "fp")
	var l: Dictionary = row.get("loud", {})
	var now := 0.0
	if driver():
		now = float(l.get("cold", 0.12)) if cold else lerpf(float(l.get("idle", 0.35)), float(l.get("boost", 1.7)) if boost else float(l.get("thrust", 1.0)), clampf(push.length(), 0.0, 1.0))
	_noise = move_toward(_noise, 0.0, delta * 0.7)
	loud = lerpf(loud, maxf(now, _noise), 1.0 - exp(-5.0 * delta))
	# it lies into its turns, and dips the way it goes
	var lean := Vector2(clampf(spin.y * 0.15, -0.42, 0.42) - push.x * 0.10, clampf(-spin.x * 0.05, -0.12, 0.12) + push.y * 0.04)
	_bank = _bank.lerp(lean if not cold else Vector2.ZERO, 1.0 - exp(-6.0 * delta))
	art.rotation = Vector3(_bank.y, PI, -_bank.x)
	var ahead := clampf(-push.z, 0.0, 1.0) if driver() and not cold else 0.0
	for j in _jets:
		var long := (0.25 + ahead * (2.6 if boost else 1.3)) * randf_range(0.85, 1.15) if driver() and not cold else 0.0
		j.visible = long > 0.01 and not wrecked
		j.scale = Vector3(1, maxf(long, 0.01), 1)
		j.position.z = float((row.jets as Array)[_jets.find(j)][2]) - long * 0.5
	_glow = lerpf(_glow, 0.06 if driver() == null or cold or wrecked else minf(0.45 + clampf(push.length(), 0.0, 1.0) * 0.55 + (0.3 if boost else 0.0), 1.3), 1.0 - exp(-7.0 * delta))
	for m in _shell:
		m.set_instance_shader_parameter("glow", _glow)
	_jet_light.light_energy = (0.5 + ahead * (3.0 if boost else 1.6)) if driver() and not cold and not wrecked else 0.0
	if _lamp:                                 # goes out with its engines: nobody sees somebody who drifts in the dark
		_lamp.light_energy = move_toward(_lamp.light_energy, float((row.lamp as Dictionary).get("energy", 8.0)) if driver() and not cold and not wrecked else 0.0, delta * 40.0)
		_lamp.visible = _lamp.light_energy > 0.01
	_sound(delta)


func _sound(delta: float) -> void:
	if driver() == null or wrecked:
		if _engine and _engine.playing:
			_engine.volume_db -= 50.0 * delta
			if _engine.volume_db < -45.0:
				_engine.stop()
		return
	if _engine == null:
		_engine = AudioStreamPlayer3D.new()
		_engine.bus = "World"
		_engine.unit_size = 8.0
		_engine.max_distance = 90.0
		add_child(_engine)
	if _engine.stream == null:
		_engine.stream = Sfx.loop(str(row.get("sound", "engine_frame")))
		if _engine.stream == null:
			return
	if not _engine.playing:
		_engine.volume_db = -30.0
		_engine.play()
	var hard := clampf(push.length(), 0.0, 1.0) * (1.6 if boost else 1.0)
	_engine.pitch_scale = lerpf(_engine.pitch_scale, 0.55 if cold else 0.8 + hard * 0.4 + minf(velocity.length() * 0.004, 0.2), 1.0 - exp(-5.0 * delta))
	var inside := _with_us() and driver().camera_mode == "fp"            # sitting on top of it: a hum behind the seat
	_engine.volume_db = lerpf(_engine.volume_db, -48.0 if cold else -29.0 + hard * 4.0 if inside else -16.0 + hard * 6.0, 1.0 - exp(-6.0 * delta))


func sound_horn() -> void:
	pass
