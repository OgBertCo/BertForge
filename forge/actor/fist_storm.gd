class_name FistStorm
extends Node3D
## A hail of fists (BERT-FORGE §8.4): they come from somebody's shoulders, fly out over a cone in front of them and are gone, dozens every
## second. Only to look at and to hear; what it does to anybody is the ability's business. The fists are the character's own if they're
## drawn, with a bit of sleeve, and blocks in their colour if they're made of voxels.

const WAY := 0.17              # seconds one is under way
const EACH := 72.0             # a second
const BEAT := 0.1              # seconds from one whoosh to the next

var who: ForgePlayer
var reach := 3.4
var wide := 0.42               # how far they spread for every metre they go
var left := 5.0                # seconds to go
var big := 1.9
var _out := []                 # what's under way: {node, from, to, t, sec, big}
var _idle := {"r": [], "l": []}
var _due := 0.0
var _beat := 0.0
var _left_hand := false


static func start(by: ForgePlayer, reach_: float, sec: float) -> FistStorm:
	var s := FistStorm.new()
	s.who = by
	s.reach = reach_
	s.left = sec
	by.head.add_child(s)
	return s


## One last fist, as big as a door.
static func finish(by: ForgePlayer, reach_: float) -> void:
	var s := start(by, reach_, 0.0)
	s._throw(Vector3(0.10, -0.55, -0.60), Vector3(-0.05, -0.12, -reach_), 0.38, 8.5)


func _process(delta: float) -> void:
	if not is_instance_valid(who) or who.dead or who.away:
		left = 0.0
	left -= delta
	if left > 0.0:
		_due += delta * EACH
		while _due >= 1.0:
			_due -= 1.0
			_one()
		_beat -= delta
		if _beat <= 0.0:
			_beat += BEAT
			Sfx.play_at("flurry", global_position, -4.0)
	if who and is_instance_valid(who) and who.body_model:
		who.body_model.punches = left > 0.0
	for f: Dictionary in _out.duplicate():
		f.t += delta / float(f.sec)
		var n: Node3D = f.node
		if f.t >= 1.0:
			n.visible = false
			(_idle[f.side] as Array).append(n)
			_out.erase(f)
			continue
		var u: float = 1.0 - pow(1.0 - float(f.t), 2.2)
		n.position = (f.from as Vector3).lerp(f.to, u)
		n.scale = Vector3.ONE * float(f.big) * maxf(smoothstep(-0.25, 0.35, f.t) * (1.0 - smoothstep(0.72, 1.0, f.t)), 0.01)
	if left <= 0.0 and _out.is_empty():
		queue_free()


func _exit_tree() -> void:
	if is_instance_valid(who) and who.body_model:
		who.body_model.punches = false


func _one() -> void:
	_left_hand = not _left_hand
	var x := -1.0 if _left_hand else 1.0
	var a := randf() * TAU
	var r := sqrt(randf())
	var far := reach * randf_range(0.62, 1.0)
	_throw(Vector3(x * randf_range(0.20, 0.38), randf_range(-0.66, -0.40), -0.34), Vector3(cos(a) * r * wide * far, sin(a) * r * wide * far * 0.62 - 0.24, -far), WAY * randf_range(0.85, 1.15), big * randf_range(0.8, 1.2))


func _throw(from: Vector3, to: Vector3, sec: float, size: float) -> void:
	var side := "l" if from.x < 0.0 else "r"
	var spare: Array = _idle[side]
	var n: Node3D = spare.pop_back() if not spare.is_empty() else _make(side)
	n.visible = true
	n.position = from
	n.basis = Basis.looking_at(to - from, Vector3.UP.rotated(Vector3.BACK, randf_range(-0.7, 0.7)))
	n.scale = Vector3.ONE * 0.01
	(n.get_child(-1) as Node3D).visible = size < 4.0          # the streak of air would be a plank beside the big one
	_out.append({"node": n, "from": from, "to": to, "t": 0.0, "sec": sec, "big": size, "side": side})


func _make(side: String) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var body := who.body_model
	if body is AmericanoCharacter and not (body as AmericanoCharacter).info.is_empty():
		var c := body as AmericanoCharacter
		var a := AmericanoHands.arm(c.body_id, side, AmericanoHands.FIST, Transform3D(), Vector3.BACK)
		for k: String in ["mesh", "ink"]:           # without the arm: from behind there'd be nothing else to see
			_part(n, a[k], AmericanoCharacter.ink_material(0.55) if k == "ink" else AmericanoCharacter.material(c.info))
	else:
		var b := BoxMesh.new()
		b.size = Vector3(0.11, 0.10, 0.13)
		_part(n, b, Fx.plain(Color(str(who.profile.get("color", "#ffffff")))))
	# what it leaves behind it: a streak in their colour, and a thinner one of air
	_streak(n, Color(str(who.profile.get("color", "#ffffff"))), 0.024, 0.30, Vector3(0.0, 0.0, 0.225))
	_streak(n, Color(1.0, 0.97, 0.90), 0.009, 0.46, Vector3(-0.034, 0.030, 0.26))
	return n


func _streak(n: Node3D, c: Color, thick: float, long: float, at: Vector3) -> void:
	var tail := CylinderMesh.new()
	tail.top_radius = 0.0
	tail.bottom_radius = thick
	tail.height = long
	tail.radial_segments = 8
	tail.rings = 0
	var t := _part(n, tail, Fx.plain(c))
	t.position = at
	t.rotation.x = PI / 2.0


func _part(n: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	return mi
