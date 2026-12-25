class_name AmericanoHands
extends RefCounted
## First-person hands for Chibi no Americano characters (BERT-FORGE §6.5, §9.7). A drawn hand closes
## round one particular thing, so it's sculpted for it: the fingers go round the pistol grip or the
## fore-end the gun's recipe describes, in the character's own skin or gloves, and their own sleeve
## runs from the wrist out of the picture.
##
## A hold is {kind, at [x, y, z], half [x, y, z], pitch}, in the gun's space (barrel +z, the pistol
## grip at the origin). Gun recipes set "grip" for the trigger hand and "support" for the other:
##   grip   round a pistol grip, one finger on the trigger          post   round a foregrip
##   under  a fore-end or a staff lying in the palm                 cup    round the other hand
##   bar    round a handle that runs along z (blades, hammers)      fist   round nothing

const GRIP := {"kind": "grip", "at": [0, -0.034, -0.016], "half": [0.0165, 0.046, 0.023], "pitch": 14}
const UNDER := {"kind": "under", "at": [0, 0.030, 0.190], "half": [0.022, 0.020, 0.080]}
const FIST := {"kind": "fist"}
const KINDS := ["grip", "post", "under", "cup", "bar", "fist"]

const FINGER := 0.0128             # how thick a finger is, to its middle
const REACH := 1.55                # sleeves are drawn out so the elbow is never in the picture
const SLIM := 0.62                 # and forearms slimmed, or they'd hide the gun

static var _cache := {}


## One arm: {mesh, ink} for the hand and {fore, fore_ink, fore_at} for the sleeve, in the space of the
## node the gun hangs from. `gun` is how the gun hangs there, `elbow` the way the arm leaves the hand.
static func arm(id: String, side: String, hold: Dictionary, gun: Transform3D, elbow: Vector3, size := 1.0) -> Dictionary:
	var key := "%s %s %s %s %s %.2f" % [id, side, hold, gun, elbow, size]
	if not _cache.has(key):
		_cache[key] = AmericanoHands.new()._build(id, side, hold, gun, elbow.normalized(), size)
	return _cache[key]


static func clear_cache() -> void:
	_cache.clear()


## Where a hold is, in the space the gun hangs in.
static func place(hold: Dictionary, gun: Transform3D) -> Vector3:
	var at: Array = hold.get("at", [0, 0, 0])
	return gun * Vector3(at[0], at[1], at[2])


## What's wrong with a hold, for the data checks: "" when it's fine.
static func problem(hold: Dictionary) -> String:
	if not KINDS.has(hold.get("kind", "")):
		return "there's no way to hold something called '%s'" % hold.get("kind", "")
	for k: String in ["at", "half"]:
		if hold.has(k) and (not hold[k] is Array or hold[k].size() != 3):
			return "'%s' needs three numbers" % k
	return ""


var _s := AmericanoSculpt.new()
var _k := 1.0                      # hand size
var _f := FINGER
var _hx := 0.0165                  # half the thing being held, across and front to back
var _hz := 0.023


func _build(id: String, side: String, hold: Dictionary, gun: Transform3D, elbow: Vector3, size: float) -> Dictionary:
	var parts := AmericanoBody.arm_parts(id)
	_k = clampf(float(parts.hand_size), 0.86, 1.2) * size
	_f = FINGER * _k
	_s.ink_color = parts.ink_color
	_s.paint(parts.hand_color[0], parts.hand_color[1])
	var half: Array = hold.get("half", [0.012, 0.04, 0.012])
	_hx = float(half[0])
	_hz = float(half[2])
	# hands are sculpted as right hands facing -z, then mirrored
	var kind := str(hold.kind)
	var turn := Basis.from_euler(Vector3(deg_to_rad(float(hold.get("pitch", 0.0))), 0, 0)) * Basis(Vector3.UP, PI)
	if kind == "bar":
		turn = Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP)
	var to := gun * Transform3D(turn, Vector3.ZERO)
	to.origin = place(hold, gun)
	if kind == "fist":
		to = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	if side == "l":
		to = Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO) * to if kind == "fist" else to * Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
	_s.xform = to
	var e := (to.basis.inverse() * elbow).normalized()
	var palm: Vector3
	match kind:
		"under":
			palm = _under()
		"cup":
			palm = _cup()
		_:
			palm = _round(kind == "grip")
			if kind == "fist":
				# nothing in it: the palm fills the hollow the fingers curl round
				_s.blob(Vector3(0, 0.001 * _k, 0), Vector3(_hx + _f * 1.5, 0.0515 * _k, _hz + _f * 1.5), {"sq": 2.6, "sides": 18, "rows": 10})
	# the wrist
	var wrist := palm + e * 0.066 * _k
	_s.tube([palm + e * 0.008 * _k, palm + e * 0.036 * _k, wrist + e * 0.02 * _k], [[0.031 * _k, 0.025 * _k], [0.0265 * _k, 0.0245 * _k], [0.0255 * _k, 0.025 * _k]], {"sides": 16, "sub": 4})
	# the sleeve hangs straight down on the body: elbow at the top, wrist at the bottom
	var down: Vector3 = parts["wrist_" + side]
	var fore := Basis(Quaternion(Vector3.DOWN, -elbow)) * Basis.from_scale(Vector3(SLIM * size, SLIM * REACH * size, SLIM * size))
	return {"mesh": _s.mesh(false), "ink": _s.ink_mesh(false), "fore": parts["fore_" + side], "fore_ink": parts["fore_ink_" + side],
		"fore_at": Transform3D(fore, to * wrist - fore * down)}


## A point on the thing being held, `out` metres off its surface: 0 degrees in front, 90 on the right.
func _on(deg: float, out: float, y: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(signf(sin(a)) * pow(absf(sin(a)), 0.62) * (_hx + out), y, -signf(cos(a)) * pow(absf(cos(a)), 0.62) * (_hz + out))


## A flat round slab of hand lying against the thing at an angle.
func _pad(deg: float, out: float, y: float, half: Vector3) -> Vector3:
	var p := _on(deg, out, y)
	_s.blob(p, half * _k, {"sq": 2.7, "sides": 18, "rows": 10, "turn": Basis(Vector3.UP, PI - deg_to_rad(deg))})
	return p


func _finger(pts: Array, thick := 1.0) -> void:
	_s.tube(pts, [_f * 1.08 * thick, _f * 1.10 * thick, _f * 1.0 * thick, _f * 0.96 * thick, _f * 0.80 * thick], {"sides": 11, "sub": 4, "dome": 0.8})


## Closed round something upright: palm behind it, knuckles on the outside, fingertips on the inside.
func _round(trigger: bool) -> Vector3:
	var o := _f * 0.90
	var rows := [0.013, -0.0115, -0.0355] if trigger else [0.034, 0.0100, -0.0140, -0.0370]
	for i in rows.size():
		var y: float = rows[i] * _k
		var tip := -58.0 + (8.0 if i == rows.size() - 1 else 0.0)
		_finger([_on(122, o * 1.15, y), _on(84, o * 1.2, y), _on(38, o, y - 0.001), _on(-12, o, y - 0.002), _on(tip, o * 0.9, y - 0.001)], 1.0 if i < rows.size() - 1 else 0.90)
	if trigger:
		# along the frame, the last joint bent on to the trigger
		var y := 0.0385 * _k
		_finger([_on(126, o * 1.2, y - 0.002), _on(88, o * 1.25, y + 0.001), Vector3(_hx + o * 1.05, y + 0.001, -_hz - 0.014), Vector3(_hx + o * 0.75, y - 0.001, -_hz - 0.026), Vector3(_hx * 0.45, y - 0.002, -_hz - 0.031)], 0.95)
	var palm := _pad(168, 0.013 * _k, 0.0, Vector3(0.030, 0.045, 0.020))
	_pad(122, 0.012 * _k, 0.0, Vector3(0.026, 0.044, 0.017))
	# the thumb comes over the top and lies along the inside, pointing where the hand points
	_s.tube([_on(188, 0.012 * _k, 0.022 * _k), _on(232, 0.013 * _k, 0.034 * _k), _on(272, 0.0135 * _k, 0.036 * _k), _on(302, 0.0125 * _k, 0.034 * _k)],
		[0.0195 * _k, 0.0175 * _k, 0.0150 * _k, 0.0118 * _k], {"sides": 13, "sub": 5, "dome": 0.85})
	return palm


## The left hand of a two-handed pistol grip: over the fingers already there.
func _cup() -> Vector3:
	_hx += _f * 1.75
	_hz += _f * 1.75
	var o := _f * 0.85
	for i in 4:
		var y: float = [0.004, -0.0200, -0.0440, -0.0660][i] * _k
		_finger([_on(104, o * 1.1, y), _on(72, o * 1.1, y), _on(34, o, y), _on(-14, o, y), _on(-52, o * 0.85, y)], 1.0 if i < 3 else 0.9)
	var palm := _pad(118, 0.010 * _k, -0.026 * _k, Vector3(0.029, 0.041, 0.018))
	_pad(92, 0.010 * _k, -0.026 * _k, Vector3(0.024, 0.041, 0.016))
	_s.tube([_on(122, 0.012 * _k, -0.006 * _k), _on(98, 0.014 * _k, 0.012 * _k), _on(70, 0.012 * _k, 0.021 * _k), _on(48, 0.010 * _k, 0.022 * _k)],
		[0.0185 * _k, 0.0170 * _k, 0.0145 * _k, 0.0115 * _k], {"sides": 13, "sub": 5, "dome": 0.85})
	return palm


## Palm up under something that runs front to back: fingers up the far side, thumb up the near one.
func _under() -> Vector3:
	var hy := _hx if _hz > 0.045 else _hz
	hy = minf(hy, 0.034)
	var at := func(deg: float, out: float, z: float) -> Vector3:
		var a := deg_to_rad(deg)
		return Vector3(signf(sin(a)) * pow(absf(sin(a)), 0.7) * (_hx + out), -signf(cos(a)) * pow(absf(cos(a)), 0.7) * (hy + out), z)
	var o := _f * 0.92
	for i in 4:
		var z: float = [-0.0375, -0.0130, 0.0115, 0.0350][i] * _k
		_finger([at.call(18, o * 1.2, z), at.call(-26, o * 1.15, z - 0.001), at.call(-62, o * 1.05, z - 0.002), at.call(-92, o, z - 0.003), at.call(-122, o * 0.8, z - 0.004)], 1.0 if i < 3 else 0.92)
	var palm: Vector3 = at.call(12, 0.015 * _k, 0.004 * _k)
	_s.blob(palm, Vector3(0.036, 0.0185, 0.045) * _k, {"sq": 2.7, "sides": 18, "rows": 10})
	_s.tube([at.call(48, 0.012 * _k, 0.030 * _k), at.call(82, 0.0125 * _k, 0.006 * _k), at.call(98, 0.0120 * _k, -0.022 * _k), at.call(104, 0.0105 * _k, -0.042 * _k)],
		[0.0195 * _k, 0.0170 * _k, 0.0145 * _k, 0.0115 * _k], {"sides": 13, "sub": 5, "dome": 0.85})
	return palm + Vector3(0.004, -0.002, 0.018) * _k
