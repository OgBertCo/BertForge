class_name Decoy
extends CharacterBody3D
## Somebody who looks exactly like somebody else (BERT-FORGE §8.4), and hops round in a circle. Whoever is after the real one takes them
## for a target too. The first hit and one goes up in a puff of smoke, which bowls over whoever is close by; left alone they're gone after
## a while. Online each machine has its own, and whoever sees one hit tells the others.

const GRAVITY := 20.0
const ROUND := 3.0             # metres from the middle of the circle
const BLAST := 2.8             # how far the puff reaches

var owner_actor: ForgePlayer
var team := Combat.TEAM_PLAYER
var life := 7.0
var damage := 20.0
var key := ""                  # the same on every machine, with a number of their own at the end
var body_model: VoxelCharacter
var middle := Vector3.ZERO
var _angle := 0.0
var _way := 1.0                # round which way
var _rest := 0.0
var _gone := false
var _turned := 0.0


## `count` of them round where somebody is standing. Without a name they're new, and everybody hears about them.
static func put(by: ForgePlayer, count: int, sec: float, hurts: float, at := Vector3.INF, yaw := 0.0, named := "") -> Array[Decoy]:
	var out: Array[Decoy] = []
	if by == null or not by.is_inside_tree():
		return out
	var fresh := named == ""
	if fresh:
		at = by.global_position
		yaw = by.rotation.y
		named = PlayScene.here.new_key() if PlayScene.here else "~"
	for i in count:
		var d := Decoy.new()
		d.owner_actor = by
		d.team = by.team
		d.life = sec
		d.damage = hurts
		d.key = "%s/%d" % [named, i]
		d.middle = at
		d._angle = yaw + PI * 0.5 + TAU * (i + 0.5) / count
		by.get_parent().add_child(d)
		d.global_position = at + Vector3.UP * 0.05
		d.add_collision_exception_with(by)            # they start out inside each other
		by.add_collision_exception_with(d)
		out.append(d)
	if fresh and PlayScene.here:
		PlayScene.here.send_built("decoys", [PlayScene.id_of(by), count, sec, hurts, at, yaw, named])
	return out


## Another machine has seen one hit.
static func gone(tree: SceneTree, named: String) -> void:
	for d: Decoy in tree.get_nodes_in_group("decoy"):
		if d.key == named:
			d._puff()


func _ready() -> void:
	add_to_group("combatant")
	add_to_group("decoy")
	collision_layer = Layers.ACTOR
	collision_mask = Layers.WORLD | Layers.SNAG | Layers.BARRIER | Layers.VEHICLE | Layers.BOARDS
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.7
	cs.shape = cap
	cs.position.y = 0.85
	add_child(cs)
	body_model = BodyUtil.make_body("characters", str(owner_actor.profile.get("body", owner_actor.char_id)), str(owner_actor.profile.get("rig", "")))
	if body_model:
		add_child(body_model)
		body_model.combat = true


func is_alive() -> bool:
	return not _gone


func is_combatant() -> bool:
	return true


func aim_point() -> Vector3:
	return global_position + Vector3.UP * 1.1


func hspeed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func _physics_process(delta: float) -> void:
	if _gone:
		return
	life -= delta
	if life <= 0.0 or not is_instance_valid(owner_actor):
		_puff()
		return
	_angle += delta * 1.25 * _way
	_turned -= delta
	if is_on_floor():
		_rest -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		if _rest <= 0.0:
			var to := middle + Vector3(cos(_angle), 0.0, sin(_angle)) * ROUND - global_position
			to.y = 0.0
			velocity = to.limit_length(1.0) * clampf(to.length() * 1.7, 1.5, 6.0) + Vector3.UP * 4.6
			_rest = randf_range(0.04, 0.16)
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	if is_on_wall() and _turned <= 0.0:       # there's a wall in the circle: round the other way
		_turned = 0.8
		_way = -_way
	if body_model:
		body_model.move_speed = hspeed()
		body_model.airborne = not is_on_floor()
		if hspeed() > 0.5:
			body_model.rotation.y = lerp_angle(body_model.rotation.y, atan2(velocity.x, velocity.z), minf(delta * 14.0, 1.0))


func take_damage(info: Dictionary) -> Dictionary:
	if _gone or float(info.get("amount", 0.0)) <= 0.0:
		return {}
	_puff()
	var by: Node = owner_actor if is_instance_valid(owner_actor) else null
	for e in get_tree().get_nodes_in_group("combatant"):
		if e == by or not (e is CharacterBody3D) or not e.has_method("take_damage") or not e.is_alive() or not Combat.hostile(self, e):
			continue
		var to: Vector3 = (e as Node3D).global_position - global_position
		if to.length() > BLAST:
			continue
		to.y = 0.0
		var out := to.normalized() if to.length() > 0.05 else Vector3.BACK
		var r := Combat.apply(e, {"amount": damage, "point": (e as Node3D).global_position + Vector3.UP, "dir": out, "source": by, "kind": "heavy",
			"launch": out * 7.0 + Vector3.UP * 4.5, "stun": 1.1})
		if by:
			(by as ForgePlayer).report_hit(e, r)
	if PlayScene.here:
		PlayScene.here.send_built("decoy_gone", [key])
	return {"dealt": float(info.amount), "killed": true, "headshot": false}


## Nobody there. It stays in the tree for a moment, for whoever was just aiming at it.
func _puff() -> void:
	if _gone:
		return
	_gone = true
	Fx.smoke(self, global_position + Vector3.UP * 0.8, Vector3.UP, 16, 0.62, 2.6)
	Sfx.play_at("poof", global_position + Vector3.UP, 0.0)
	remove_from_group("combatant")
	collision_layer = 0
	visible = false
	set_physics_process(false)
	get_tree().create_timer(1.0, false).timeout.connect(queue_free)
