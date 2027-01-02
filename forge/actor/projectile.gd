class_name Projectile
extends Node3D
## A travelling shot: rockets, grenades, plasma bolts, crossbow bolts, thrown knives, enemy fire.
## Moves with a per-frame ray from the previous position to the next (no tunnelling), so it lives
## in world time and slows down in Reflex Time like everything else.
## Def keys (weapon "projectile" row): speed, gravity, radius (blast), blast (damage), bounces,
## fuse, homing (turn rate rad/s), drag, color, size, life, pierce, stun, slow, sound_hit, shootable, pull (metres: where it
## lands it drags everybody that near to it for a moment, and bursts then), long (metres, how long it looks), light (false: none).

signal exploded(pos: Vector3)

const DRAG_TIME := 1.1

var source: Node
var team := Combat.TEAM_NEUTRAL
var weapon := ""
var velocity := Vector3.ZERO
var gravity := 0.0
var damage := 10.0
var kind := "energy"
var radius := 0.0
var blast_damage := 0.0
var bounces := 0
var fuse := 0.0
var life := 6.0
var drag := 0.0
var homing := 0.0
var homing_target: Node3D
var pierce := 0
var pull := 0.0
var _drags := 0.0                # seconds it still does, once it has landed
var color := Color(1, 0.8, 0.4)
var size := 0.1
var status := {}
var shootable := false
var harmless := false            # network visual copy: never deals damage
var theirs := false              # a copy of an enemy's: shooting it down is told to the host
var on_shot: Callable            # optional: func(pos: Vector3) when shot in the air (needs shootable)
var _hitbox: StaticBody3D
var _spent := false              # exploded or shot: never detonates twice (its own blast reaches its hitbox)
var on_impact: Callable          # optional: func(pos: Vector3, normal: Vector3, target: Node) -> bool (true = handled)
var _hit_set := {}
var _mesh: MeshInstance3D
var _light: OmniLight3D
var _armed := 0.0
var _row := {}
var _shown := false              # the other machines know of it


## Launch direction for a shot of `speed` under `g` gravity to land on `to`: the low arc, or the
## high lob (mortars). Out of reach, a 45-degree throw (as far as it can go).
static func ballistic_dir(from: Vector3, to: Vector3, speed: float, g: float, high := false) -> Vector3:
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	var x := flat.length()
	if x < 0.01 or g <= 0.0:
		return (to - from).normalized()
	var y := to.y - from.y
	var v2 := speed * speed
	var disc := v2 * v2 - g * (g * x * x + 2.0 * y * v2)
	var ang := PI / 4.0
	if disc >= 0.0:
		ang = atan((v2 + sqrt(disc)) / (g * x)) if high else atan((v2 - sqrt(disc)) / (g * x))
	return (flat / x * cos(ang) + Vector3.UP * sin(ang)).normalized()


static func spawn(world: Node, from: Vector3, dir: Vector3, def: Dictionary, src: Node, base_damage := 10.0) -> Projectile:
	var p := Projectile.new()
	p.source = src
	p._row = def
	p.team = Combat.team_of(src)
	p.damage = base_damage
	p.velocity = dir.normalized() * float(def.get("speed", 40.0))
	p.gravity = float(def.get("gravity", 0.0))
	p.radius = float(def.get("radius", 0.0))
	p.blast_damage = float(def.get("blast", 0.0))
	p.bounces = int(def.get("bounces", 0))
	p.fuse = float(def.get("fuse", 0.0))
	p.life = float(def.get("life", 6.0))
	p.drag = float(def.get("drag", 0.0))
	p.homing = float(def.get("homing", 0.0))
	p.pierce = int(def.get("pierce", 0))
	p.pull = float(def.get("pull", 0.0))
	p.color = Color(def.get("color", "#ffcc66"))
	p.size = float(def.get("size", 0.1))
	p.kind = def.get("kind", "energy")
	p.shootable = bool(def.get("shootable", false))
	for k in ["stun", "slow", "bleed", "shock"]:
		if def.has(k):
			p.status[k] = def[k]
	var root := world.get_tree().current_scene if world.is_inside_tree() else world
	root.add_child(p)
	p.global_position = from
	if p.velocity.length() > 0.01:
		p.look_at(from + p.velocity, Vector3.UP if absf(dir.normalized().y) < 0.99 else Vector3.RIGHT)
	return p


func _ready() -> void:
	add_to_group("projectile")
	_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size, size, float(_row.get("long", size * (3.0 if velocity.length() > 25.0 else 1.4))))
	_mesh.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 3.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mesh.material_override = Fx.keep(m)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	if _row.get("light", true) == true:
		_light = OmniLight3D.new()
		_light.light_color = color
		_light.light_energy = 1.2
		_light.omni_range = 3.0 + size * 10.0
		add_child(_light)
	if shootable:
		_hitbox = StaticBody3D.new()
		_hitbox.collision_layer = Layers.BARRIER
		_hitbox.collision_mask = 0
		var hs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = maxf(size * 2.0, 0.25)
		hs.shape = sp
		_hitbox.add_child(hs)
		add_child(_hitbox)


func _physics_process(delta: float) -> void:
	if _spent:
		return
	if not _shown:
		_shown = true
		_show_others()
	if _drags > 0.0:
		_drags -= delta
		_drag_in(delta)
		if _drags <= 0.0:
			_explode(global_position, Vector3.UP)
		return
	life -= delta
	_armed += delta
	if fuse > 0.0:
		fuse -= delta
		if fuse <= 0.0:
			_explode(global_position, Vector3.UP)
			return
	if life <= 0.0:
		if radius > 0.0:
			_explode(global_position, Vector3.UP)
		else:
			queue_free()
		return
	if homing > 0.0 and is_instance_valid(homing_target):
		var want := ((FrameArm.middle(homing_target) if homing_target.has_method("aim_point") or homing_target.has_method("grip_middle") else homing_target.global_position + Vector3.UP) - global_position).normalized()
		var spd := velocity.length()
		velocity = velocity.normalized().slerp(want, minf(homing * delta, 1.0)) * spd
	velocity.y -= gravity * Space.pull(global_position) * delta
	if drag > 0.0:
		velocity *= maxf(1.0 - drag * delta, 0.0)
	var from := global_position
	var to := from + velocity * delta
	if not is_instance_valid(source):       # (a freed object == null, so test validity, not null)
		source = null                     # the shooter died or left while this was in flight
	var excl: Array = [source] if _armed < 0.15 and source is CollisionObject3D else []
	excl.append_array(Combat.friends(source))
	if source is Enemy and _armed < 1.0:
		excl.append_array((source as Enemy).plates)
	if source is ForgePlayer and _armed < 1.0:
		excl.append_array((source as ForgePlayer).ride.skip())
	if _hitbox:
		excl.append(_hitbox)
	for h in _hit_set:
		if is_instance_valid(h) and h is CollisionObject3D:
			excl.append(h)
	var hit := Combat.ray(get_world_3d().direct_space_state, from, to, excl)
	if hit.is_empty():
		global_position = to
		if velocity.length() > 0.5:
			look_at(to + velocity, Vector3.UP if absf(velocity.normalized().y) < 0.99 else Vector3.RIGHT)
		return
	_impact(hit)


## What a player throws by hand, an ability's, has to be seen on the other machines too. (The shots of a weapon are:
## WeaponHandler tells them.) Now and not in spawn(), where whoever throws it hasn't said yet how fast it goes.
func _show_others() -> void:
	if weapon == "" and is_instance_valid(source) and source is ForgePlayer and PlayScene.here and PlayScene.mine(source):
		PlayScene.here.send_thrown(self, _row)


func _impact(hit: Dictionary) -> void:
	var pos: Vector3 = hit.position
	var n: Vector3 = hit.normal
	var target := Combat.damageable_of(hit.collider)
	if on_impact.is_valid() and on_impact.call(pos, n, target):
		queue_free()
		return
	if target == source and _armed < 0.3:
		global_position = pos + velocity.normalized() * 0.05
		return
	if pull > 0.0:
		global_position = pos + n * 0.4
		velocity = Vector3.ZERO
		_drags = DRAG_TIME
		Sfx.play_at("charge", pos, 2.0, 45.0)
		return
	if radius > 0.0 and (bounces <= 0 or target != null):
		_explode(pos + n * 0.1, n, target)
		return
	if target != null and harmless:
		queue_free()
		return
	if target != null:
		var info := {"amount": damage, "point": pos, "dir": velocity.normalized(), "source": source,
			"kind": kind, "weapon": weapon, "headshot_ok": kind != "blast", "launch": velocity.normalized() * 2.0}
		info.merge(status)
		var r := Combat.apply(target, info)
		if source and is_instance_valid(source) and source.has_method("report_hit"):
			source.report_hit(target, r)
		if pierce > 0:
			pierce -= 1
			_hit_set[hit.collider] = true
			return
		queue_free()
		return
	if bounces <= 0 and Blood.corpse_hit(hit.collider, pos, velocity.normalized(), "bullet", 3.0):
		queue_free()
		return
	if bounces > 0:
		bounces -= 1
		velocity = velocity.bounce(n) * 0.55
		global_position = pos + n * 0.05
		Sfx.play_at("impact", pos, -6.0)
		return
	Fx.burst(self, pos, n, color, 8, 3.0, 0.05, 2.0, 10.0, 0.35)
	Sfx.play_at("impact", pos, -4.0)
	if not harmless:
		FireSystem.on_impact(self, pos, kind, source)
	queue_free()


## Everybody near slides towards it. Every machine does that with those who play on it, so it's the same online.
func _drag_in(delta: float) -> void:
	var k := 1.0 + 2.2 * (1.0 - _drags / DRAG_TIME) + sin(_drags * 40.0) * 0.15
	_mesh.scale = Vector3.ONE * k
	_mesh.rotation += Vector3(3.0, 5.0, 2.0) * delta
	_light.omni_range = pull
	if randf() < delta * 30.0:
		var from := global_position + Vector3(randf_range(-1, 1), randf_range(0, 0.6), randf_range(-1, 1)).normalized() * pull * 0.7
		Fx.tracer(self, from, from.lerp(global_position, 0.5), color)
	for n: Node in get_tree().get_nodes_in_group("combatant"):
		var body := n as CharacterBody3D
		if body == null or not PlayScene.mine(body) or body is ForgePlayer and (body as ForgePlayer).away or not body.has_method("is_alive") or not body.is_alive():
			continue
		var to := global_position - body.global_position
		if to.length() < pull and to.length() > 0.7:
			to.y = clampf(to.y, -0.5, 0.5)
			body.move_and_collide(to.normalized() * lerpf(11.0, 5.0, to.length() / pull) * delta)


func _explode(pos: Vector3, n: Vector3, direct: Node = null) -> void:
	if _spent:
		return
	_spent = true
	if _hitbox:                      # keep this blast's query from finding the rocket's own hitbox
		_hitbox.collision_layer = 0
	if direct != null and damage > 0.0 and not harmless:
		var r := Combat.apply(direct, {"amount": damage, "point": pos, "dir": velocity.normalized(), "source": source, "kind": "blast"})
		if source and is_instance_valid(source) and source.has_method("report_hit"):
			source.report_hit(direct, r)
	Sfx.play_at("explosion", pos, 6.0)
	Fx.explosion(self, pos, radius)
	if not harmless:
		Combat.blast(self, pos, radius, blast_damage, source if is_instance_valid(source) else null)
	exploded.emit(pos)
	queue_free()


## Shooting a shootable projectile (rockets, flasks) detonates it in the air.
func take_damage(info: Dictionary) -> Dictionary:
	if _spent:
		return {}
	if theirs and PlayScene.guest() and PlayScene.counts(info.get("source")):
		PlayScene.here.send_shot_down(global_position)
	if on_shot.is_valid():
		_spent = true
		on_shot.call(global_position)
		queue_free()
		return {}
	if shootable and radius > 0.0:
		_explode(global_position, Vector3.UP)
	return {}
