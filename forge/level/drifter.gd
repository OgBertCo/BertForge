class_name Drifter
extends RigidBody3D
## Something loose in space (BERT-FORGE §10.19): a prop whose row has "drift". It floats on the way it was pushed until it hits
## something, an arm of an Exoframe can take it, hold it in front of itself and throw it, and whoever it hits feels it.
## In a place with weight it falls and lies there like anything else.
##
## Row key "drift": {mass (kg), hurts (how hard it hits, 1 = by its mass), spin (rad/s it turns by itself),
##   plug (the kind of socket it fits, CellSocket), boom {radius, damage} (it goes off when it's hit hard or shot),
##   give {rockets, charge, shield} (an Exoframe that takes hold of it has the use of it)}; "hp", "metal", "color" as in any prop.
## Online the host moves them; the others are told (net_state, PlayScene._send_drifters).

const KNOCK := 7.0                 # m/s from which it hurts
const ONCE := 500                  # ms until it can hurt the same one again

var prop_id := ""
var def := {}
var drift := {}
var hp := 0.0
var size_ := 1.0                   # half of it, across: how far it reaches from its middle
var held: FrameArm                 # the arm that has it
var thrown_by: Node
var used := false
var net_use := false
var _hit := {}
var _was := Vector3.ZERO
var _net := {}                     # where the host has it
var _last := Vector3.INF


static func make(id: String, opts := {}) -> Drifter:
	var row := Registry.prop(id).merged(opts, true)
	var d := Drifter.new()
	d.prop_id = id
	d.def = row
	d.drift = row.get("drift", {})
	d.hp = float(row.get("hp", 0.0))
	d.name = "Drifter_" + id
	return d


func _ready() -> void:
	add_to_group("drifter")
	add_to_group("grippable")
	add_to_group("damageable")
	if (drift.get("give", {}) as Dictionary).has("heal"):
		add_to_group("interactable")                      # by hand as well, out of a suit
	collision_layer = Layers.WORLD
	collision_mask = Layers.WORLD | Layers.ACTOR | Layers.PLAYER | Layers.BARRIER | Layers.VEHICLE
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	mass = float(drift.get("mass", 200.0))
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.06
	angular_damp = 0.10
	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 3
	body_entered.connect(_into)
	var mat := PhysicsMaterial.new()
	mat.bounce = 0.35
	mat.friction = 0.6
	physics_material_override = mat
	var model: Node3D
	var cs := CollisionShape3D.new()
	if prop_id == "space_rock":
		var s := snappedf(float(def.get("size", 1.6)), 0.4)
		model = SpaceRocks.instance(s, int(def.get("kind", 0)), false)
		var ball := SphereShape3D.new()
		ball.radius = s * 0.44
		cs.shape = ball
		size_ = s * 0.5
		mass = 90.0 * s * s
	else:
		model = Prop.build_model(def)
		Still.make(model)
		var box := _bounds(model)
		model.position -= box.get_center()
		var b := BoxShape3D.new()
		b.size = (box.size * 0.94).max(Vector3.ONE * 0.1)
		cs.shape = b
		if def.has("light"):
			var lt: Dictionary = def.light
			var l := OmniLight3D.new()
			l.light_color = Color(lt.get("color", "#ffffff"))
			l.light_energy = float(lt.get("energy", 1.0))
			l.omni_range = float(lt.get("range", 6.0))
			add_child(l)
		size_ = maxf(box.size.x, maxf(box.size.y, box.size.z)) * 0.5
	add_child(model)
	add_child(cs)
	if not PlayScene.guest():
		if Space.adrift(global_position):
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(name)
			angular_velocity = Space._dir(rng) * float(drift.get("spin", 0.25))
	else:
		freeze = true
	_gravity_here()


static func _bounds(n: Node3D) -> AABB:
	var out := AABB()
	for m: MeshInstance3D in ([n] if n is MeshInstance3D else []) + n.find_children("*", "MeshInstance3D", true, false):
		var t := m.transform
		var up := m.get_parent()
		while m != n and up != n and up is Node3D:
			t = (up as Node3D).transform * t
			up = up.get_parent()
		var b := (Transform3D.IDENTITY if m == n else t) * m.get_aabb()
		out = b if out.size == Vector3.ZERO else out.merge(b)
	return out


## The level's own weight is the physics engine's; a level without any Space has it everywhere.
func _gravity_here() -> void:
	gravity_scale = 1.0


func title() -> String:
	return Lang.t(str(def.get("name", prop_id)))


func _physics_process(delta: float) -> void:
	_was = linear_velocity
	if _net.is_empty():
		return
	if held == null and PlayScene.guest():
		var t: Transform3D = _net.t
		t.origin += (_net.v as Vector3) * minf((Time.get_ticks_msec() - int(_net.at)) * 0.001, 0.4)
		global_transform = global_transform.interpolate_with(t, minf(delta * 10.0, 1.0)).orthonormalized()


# ------------------------------------------------------------------ in a claw

func grip_kind() -> String:
	return "haul" if held == null and not used else ""


func grip_size() -> float:
	return size_


func gripped(arm: FrameArm) -> void:
	held = arm
	thrown_by = arm.frame.driver()
	freeze = true
	FrameArm.pass_by(self, arm.frame, true)
	var g: Dictionary = drift.get("give", {})
	if not g.is_empty() and arm.frame.runs_here():
		_give(arm, g)


## A rack of rockets, a cell for the laser: no need to carry them about. The pilot's machine knows what's missing.
func _give(arm: FrameArm, g: Dictionary) -> void:
	var f := arm.frame
	var took := false
	if g.has("rockets") and f.guns.give_rockets(int(g.rockets)):
		took = true
	if g.has("charge") and f.guns.charge < FrameGuns.FULL:
		f.guns.charge = FrameGuns.FULL
		f.guns.weary = false
		took = true
	if g.has("shield") and (f.shield < f.max_shield() or f.hp < f.max_hp()):
		f.patch_up(float(g.shield))
		took = true
	if g.has("heal") and f.driver() and f.driver().heal(float(g.heal)):
		took = true
	if not took:
		return
	Sfx.play_at("pickup", global_position, 0.0)
	Fx.ring(self, global_position, 1.6, Color("#7dffb0"))
	if f._with_us():
		HUD.toast(Lang.t("%s taken aboard", [title()]), UiKit.ACCENT)
	f.arm_did(arm, "give", self)
	used = true
	queue_free()


func hand_at(who: Node3D) -> Vector3:
	return global_position + global_position.direction_to(who.global_position) * minf(size_ * 0.8, 1.0)


func interact_prompt(who: Node) -> String:
	var p := who as ForgePlayer
	return Lang.t("Use the %s", [title()]) if p and not used and held == null and p.hp < p.max_hp else ""


## Out of a suit, by hand.
func interact(who: Node) -> void:
	var p := who as ForgePlayer
	if used or p == null or not p.heal(float((drift.give as Dictionary).heal)):
		return
	used = true
	Sfx.play_at("pickup", global_position, 0.0)
	Fx.ring(self, global_position, 1.6, Color("#7dffb0"))
	_tell_gone()
	queue_free()


func _tell_gone(boom := false) -> void:
	if PlayScene.here and PlayScene.here.online:
		PlayScene.here.tell_all(&"_drifter_gone", [str(get_meta("key", "")), boom])


func grip_to(at: Vector3, way: Basis, v: Vector3) -> void:
	var b := global_basis.orthonormalized()
	if def.get("faces", false) == true:                  # it's held the way it has to go in
		b = b.slerp(way * Basis(Vector3.UP, PI), 0.12)
	global_transform = Transform3D(b.orthonormalized(), at)
	_was = v


func freed(arm: FrameArm, v: Vector3, _thrown: bool) -> void:
	held = null
	thrown_by = arm.frame.driver()
	if arm.frame.is_inside_tree():
		get_tree().create_timer(0.5).timeout.connect(_past.bind(arm.frame))
	if PlayScene.guest():
		_net = {"t": global_transform, "v": v, "at": Time.get_ticks_msec()}
		return
	freeze = false
	sleeping = false
	linear_velocity = v
	angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 1.5
	_was = v
	var s := CellSocket.near(self)
	if s:
		s.take(self)


func _past(f: Exoframe) -> void:
	if held == null:
		FrameArm.pass_by(self, f, false)


# ------------------------------------------------------------------ against something

func shove(impulse: Vector3, at: Vector3) -> void:
	if PlayScene.guest():
		PlayScene.here.ask(&"_shoves", [str(get_meta("key", "")), impulse])
		return
	if freeze:
		return
	sleeping = false
	apply_impulse(impulse.limit_length(mass * 30.0), (at - global_position).limit_length(size_))


func _into(n: Node) -> void:
	if PlayScene.guest() or held != null:
		return
	var fast := _was.length()
	if fast > 4.0:
		Sfx.play_at("hit_metal" if def.get("metal", false) == true else "impact", global_position, clampf(fast * 0.6 - 10.0, -8.0, 4.0))
	if fast < KNOCK:
		return
	var who := Combat.damageable_of(n)
	var boom: Dictionary = drift.get("boom", {})
	if not boom.is_empty() and fast > 12.0:
		go_off()
		return
	if who == null or who == self or Time.get_ticks_msec() - int(_hit.get(who.get_instance_id(), -9999)) < ONCE:
		return
	if who is Vehicle and (who as Vehicle).driver() == thrown_by and thrown_by != null:
		return
	_hit[who.get_instance_id()] = Time.get_ticks_msec()
	var src: Node = thrown_by if is_instance_valid(thrown_by) else null
	var hard := (fast - KNOCK * 0.5) * clampf(sqrt(mass / 200.0), 0.5, 2.2) * 6.0 * float(drift.get("hurts", 1.0))
	var r := Combat.apply(who, {"amount": hard, "point": global_position, "dir": _was / fast, "source": src, "kind": "thrown", "launch": _was * 0.6, "headshot_ok": false})
	if src and src.has_method("report_hit") and not r.is_empty():
		src.report_hit(who, r)
	Fx.sparks(self, global_position, -_was / fast)


func take_damage(info: Dictionary) -> Dictionary:
	var at: Vector3 = info.get("point", global_position)
	var dir: Vector3 = info.get("dir", Vector3.ZERO)
	if def.get("metal", false) == true:
		Fx.sparks(self, at, -dir)
	else:
		Fx.dust(self, at, -dir, Color(def.get("color", "#8a7a6a")))
	if held == null and dir != Vector3.ZERO:
		shove(dir * float(info.get("amount", 10.0)) * 6.0, at)
	if hp <= 0.0:
		return {"dealt": 0.0}
	hp -= float(info.get("amount", 0.0))
	if hp > 0.0:
		return {"dealt": info.get("amount", 0.0)}
	if is_instance_valid(info.get("source")):
		thrown_by = info.source
	if not (drift.get("boom", {}) as Dictionary).is_empty():
		go_off.call_deferred()
	else:
		if not PlayScene.guest():
			_tell_gone()
		net_gone()
	return {"killed": true, "dealt": info.get("amount", 0.0)}


func go_off() -> void:
	if used:
		return
	used = true
	var b: Dictionary = drift.get("boom", {})
	var src: Node = thrown_by if is_instance_valid(thrown_by) else null
	Sfx.play_at("explosion", global_position, 5.0, 90.0)
	Fx.explosion(self, global_position, float(b.get("radius", 6.0)))
	collision_layer = 0
	Combat.blast(self, global_position, float(b.get("radius", 6.0)), float(b.get("damage", 120.0)), src)
	if not PlayScene.guest():
		_tell_gone(true)
	queue_free()


## It's gone on the host's machine.
func net_gone(boom := false) -> void:
	used = true
	if boom:
		var b: Dictionary = drift.get("boom", {})
		Sfx.play_at("explosion", global_position, 5.0, 90.0)
		Fx.explosion(self, global_position, float(b.get("radius", 6.0)))
	else:
		Sfx.play_at("hit_metal" if def.get("metal", false) == true else "impact", global_position, 3.0)
		Fx.burst(self, global_position, Vector3.UP, Color(def.get("color", "#8a7a6a")), 24, 5.0, 0.16, 0.0, 0.0, 1.2)
	queue_free()


# ------------------------------------------------------------------ online, and for a checkpoint

## Where it is goes to the others by another way (PlayScene._send_drifters).
func net_state() -> Dictionary:
	return {}


## Has it moved since it was last told?
func news() -> bool:
	if held != null or used:
		return false
	if _last == Vector3.INF or _last.distance_to(global_position) > 0.05:
		_last = global_position
		return true
	return false


func net_move(at: Vector3, q: Quaternion, v: Vector3) -> void:
	if held != null:
		return
	_net = {"t": Transform3D(Basis(q.normalized()), at), "v": v, "at": Time.get_ticks_msec()}


func save_state() -> Dictionary:
	var q := global_basis.get_rotation_quaternion()
	return {"at": [global_position.x, global_position.y, global_position.z], "way": [q.x, q.y, q.z, q.w]}


func load_state(d: Dictionary) -> void:
	if d.has("at"):
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		global_transform = Transform3D(Basis(Quaternion(float(d.way[0]), float(d.way[1]), float(d.way[2]), float(d.way[3])).normalized()), Space.vec(d.at))
