class_name SpaceCutter
extends SpaceFoe
## A drone that was made to take hulls apart (BERT-FORGE §10.19): it has no gun. It comes close, stops for a moment with its saw
## running up, and then it's there; if it hits, it holds on and saws until it's hit itself. Something for an arm: one punch, or
## catch it on its way.
## Its "space" in the row: speed, dash (m/s), starts (m from which it goes for somebody), aims (s of warning), bite (damage
## each time), bites (how many before it lets go), rest (s).

const TICK := 0.2

var _dash := 0.0
var _tired := 0.0
var _on: Node3D                    # what it's sawing at
var _hold := Vector3.ZERO          # where on it
var _bites := 0
var _tick := 0.0



func _ready() -> void:
	super()
	_tired = randf_range(0.0, 0.8)


func _fly_about(delta: float) -> void:
	_tired = maxf(_tired - delta, 0.0)
	if state != "chase" or not is_instance_valid(target):
		_dash = 0.0
		_on = null
		_windup = 0.0
		super(delta)
		return
	_calm_down(delta)
	_laser.visible = false
	var at := FrameArm.middle(target)
	var far := at.distance_to(global_position)
	if is_instance_valid(_on):
		_saw(delta)
		return
	if _dash > 0.0:
		_dash -= delta
		velocity = aim * float(how.get("dash", 40.0))
		move_and_slide()
		if far < _reach():
			_hold_on()
		elif _dash <= 0.0 or get_slide_collision_count() > 0:
			_dash = 0.0
			_tired = float(how.get("rest", 1.3))
			velocity *= 0.3
		return
	if _windup > 0.0:
		_windup -= delta
		velocity *= exp(-3.5 * delta)
		_turn_to(_lead_by(at, float(how.get("dash", 40.0))), 5.0, delta)
		move_and_slide()
		if _windup <= 0.0:
			_dash = (float(how.get("starts", 17.0)) * 1.5) / float(how.get("dash", 40.0))
			_sound("frame_punch*1.6", 0.0)
		return
	var seen := _seen_t < 0.5
	_at_t -= delta
	if seen and (_at_t <= 0.0 or global_position.distance_to(_at) < 2.5):          # round them, not straight at them
		_at_t = randf_range(0.5, 1.1)
		_at = at + ((global_position - at).normalized() + Vector3(randf_range(-1, 1), randf_range(-0.8, 0.8), randf_range(-1, 1)) * 0.9).normalized() * float(how.get("starts", 17.0)) * 0.72
	_fly_to(_at if seen else _toward(last_seen, delta), float(how.get("speed", 20.0)), delta)
	_turn_to((at - global_position).normalized() if seen else (last_seen - global_position).normalized(), 4.0, delta)
	move_and_slide()
	if seen and _tired <= 0.0 and far < float(how.get("starts", 17.0)) and _my_turn():
		_windup = float(how.get("aims", 0.55)) * Difficulty.of("foe_react")
		_sound("saw", 2.0)


func _reach() -> float:
	return float(def.get("radius", 0.8)) + (2.0 if body_of(target) is Exoframe else 1.0)


func _hold_on() -> void:
	_on = target
	_hold = (body_of(_on).global_basis.inverse() * (global_position - FrameArm.middle(_on))).limit_length(_reach())
	_bites = int(how.get("bites", 5))
	_tick = 0.0
	_dash = 0.0


func _saw(delta: float) -> void:
	var b := body_of(_on)
	var at := FrameArm.middle(_on)
	global_position = at + b.global_basis.orthonormalized() * _hold
	velocity = (b.get("velocity") as Vector3) if b.get("velocity") is Vector3 else Vector3.ZERO
	_turn_to((at - global_position).normalized(), 12.0, delta)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	_bites -= 1
	_sound("saw_bite", 2.0)
	Combat.apply(b, {"amount": float(how.get("bite", 7.0)), "point": global_position + aim, "dir": aim, "source": self, "kind": "energy", "headshot_ok": false})
	Fx.sparks(self, global_position + aim * 1.2, -aim)
	if _bites <= 0 or not is_instance_valid(_on) or not _on.is_alive():
		_let_go()


func _let_go() -> void:
	_on = null
	_tired = float(how.get("rest", 1.3))
	velocity -= aim * 16.0


## Whatever hits it shakes it off.
func take_damage(info: Dictionary) -> Dictionary:
	if is_instance_valid(_on) and not puppet:
		_let_go()
	if _windup > 0.0 and info.get("kind", "") in ["frame", "thrown", "blast"]:
		_windup = 0.0
		_tired = 1.0
	return super(info)


func gripped(arm: FrameArm) -> void:
	_on = null
	_dash = 0.0
	_windup = 0.0
	super(arm)


## Heard on every machine.
func _sound(what: String, loudness: float) -> void:
	Sfx.play_at(what, global_position, loudness, 70.0)
	if PlayScene.hosting():
		PlayScene.here.show_all("noise", [what, global_position, loudness, 70.0])
