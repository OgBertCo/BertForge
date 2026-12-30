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
const BROAD := 0.047               # and never broader than this (half, times the size of the hand), or they'd hide the hand
const WRIST := 0.031               # a bare arm runs into the wrist of the hand that's so wide
const FIST_ROLL := 0.30            # radians a fist at rest is turned, thumb up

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
var _glove: Array = [Color.WHITE, Color.GRAY]
var _tips: Array = [Color.WHITE, Color.GRAY]      # the fingers: the same, or bare in gloves without any
var _hem: Array = [Color.WHITE, Color.GRAY]       # what such a glove is edged with
var _half := false                                # is it one of those?


func _build(id: String, side: String, hold: Dictionary, gun: Transform3D, elbow: Vector3, size: float) -> Dictionary:
	var parts := AmericanoBody.arm_parts(id)
	_k = clampf(float(parts.hand_size), 0.86, 1.2) * size
	_f = FINGER * _k
	_s.ink_color = parts.ink_color
	_glove = parts.hand_color
	_tips = parts.tip_color
	_hem = parts.hem_color
	_half = parts.half_gloves
	_s.paint(_glove[0], _glove[1])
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
		to = Transform3D(Basis(Vector3.BACK, -FIST_ROLL), Vector3.ZERO)
	if side == "l":
		to = Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO) * to if kind == "fist" else to * Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
	_s.xform = to
	var e := (to.basis.inverse() * elbow).normalized()
	var palm: Vector3
	var wrist: Vector3
	match kind:
		"under":
			palm = _under()
		"cup":
			palm = _cup()
		"fist":
			wrist = _fist()
		_:
			palm = _round(kind == "grip")
	if kind != "fist":
		wrist = palm + e * 0.066 * _k
		_s.tube([palm + e * 0.008 * _k, palm + e * 0.036 * _k, wrist + e * 0.02 * _k], [[0.031 * _k, 0.025 * _k], [0.0265 * _k, 0.0245 * _k], [0.0255 * _k, 0.025 * _k]], {"sides": 16, "sub": 4})
	# the sleeve hangs straight down on the body: elbow at the top, wrist at the bottom
	var down: Vector3 = parts["wrist_" + side]
	var long := 1.12 if kind == "fist" else REACH
	var scale := Vector3(SLIM * size, SLIM * long * size, SLIM * size) * (Vector3(1.12, 1.0, 1.12) if kind == "fist" else Vector3.ONE)
	var sleeve: ArrayMesh = parts["fore_" + side]
	var sleeve_ink: ArrayMesh = parts["fore_ink_" + side]
	if kind != "fist" and kind != "bar":
		var end := _end(sleeve, down.y)
		var slim := minf(1.0, BROAD * _k / maxf(end[0] * scale.x, 0.001))
		scale *= Vector3(slim, 1.0, slim)
		if slim < 1.0 and (end[1] as Color).is_equal_approx(Color(parts.hand_color[0], (end[1] as Color).a)):
			sleeve = _tapered(sleeve, down.y, WRIST * _k / (end[0] * scale.x))
			sleeve_ink = _tapered(sleeve_ink, down.y, WRIST * _k / (end[0] * scale.x))
	var fore := Basis(Quaternion(Vector3.DOWN, -elbow)) * Basis.from_scale(scale)
	var out := {"mesh": _s.mesh(false), "ink": _s.ink_mesh(false), "fore": sleeve, "fore_ink": sleeve_ink,
		"fore_at": Transform3D(fore, to * wrist - fore * down), "wrist": to * wrist, "down": down, "scale": scale}
	if kind == "fist" or kind == "bar":        # these swing about: their sleeve goes on up the arm, and nobody sees where it's cut
		var more := _upper(parts["fore_" + side], down, parts.ink_color)
		out["upper"] = more.mesh(false)
		out["upper_ink"] = more.ink_mesh(false)
		out["fore"] = _below(parts["fore_" + side], down.y * 0.45)
		out["fore_ink"] = _below(parts["fore_ink_" + side], down.y * 0.45)
	return out


## How wide an arm is at the wrist (half of it), and its colour there.
static func _end(m: ArrayMesh, y: float) -> Array:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var lo := INF
	var hi := -INF
	var tone := Color.BLACK
	for i in v.size():
		if v[i].y < y * 0.8:
			lo = minf(lo, v[i].x)
			hi = maxf(hi, v[i].x)
			tone = c[i]
	return [maxf(hi - lo, 0.0) * 0.5, tone]


## The same arm, drawn in towards the wrist, to `to` of its width there.
static func _tapered(m: ArrayMesh, y: float, to: float) -> ArrayMesh:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var box := AABB(v[0], Vector3.ZERO)
	for p in v:
		box = box.expand(p)
	var mid := box.get_center()
	for i in v.size():
		var k := lerpf(1.0, to, smoothstep(0.35, 1.0, v[i].y / y))
		v[i] = Vector3(mid.x + (v[i].x - mid.x) * k, v[i].y, mid.z + (v[i].z - mid.z) * k)
	a[Mesh.ARRAY_VERTEX] = v
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if a[Mesh.ARRAY_CUSTOM0] != null else 0)
	return out


## What's below `y` of a mesh.
static func _below(m: ArrayMesh, y: float) -> ArrayMesh:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var all: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for t in range(0, all.size(), 3):
		if v[all[t]].y < y and v[all[t + 1]].y < y and v[all[t + 2]].y < y:
			kept.append_array(all.slice(t, t + 3))
	if kept.is_empty():
		return m
	a[Mesh.ARRAY_INDEX] = kept
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if a[Mesh.ARRAY_CUSTOM0] != null else 0)
	return out


## The rest of a sleeve, from the middle of the forearm on, in its own colours. In the space of the forearm.
static func _upper(fore: ArrayMesh, down: Vector3, ink: Color) -> AmericanoSculpt:
	var s := AmericanoSculpt.new()
	s.ink_color = ink
	var a := fore.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var sh: PackedByteArray = a[Mesh.ARRAY_CUSTOM0]
	var box := AABB(down * 0.5, Vector3.ZERO)
	var votes := {}
	for i in v.size():
		if v[i].y > down.y * 0.62 and v[i].y < down.y * 0.30:
			box = box.expand(v[i])
			var key := c[i].to_html(false)
			votes[key] = [int(votes.get(key, [0, 0])[0]) + 1, i]
	var best := 0
	var most := 0
	for key: String in votes:
		if int(votes[key][0]) > most:
			most = int(votes[key][0])
			best = int(votes[key][1])
	s.paint(Color(c[best], 1.0), Color8(sh[best * 4], sh[best * 4 + 1], sh[best * 4 + 2]))
	var mid := box.get_center()
	var rx := maxf(box.size.x * 0.5, 0.03)
	var rz := maxf(box.size.z * 0.5, 0.03)
	var from := down.y * 0.60
	s.loft([[from, rx * 0.90, rz * 0.90, mid.x, mid.z], [from * 0.72, rx * 1.05, rz * 1.05, mid.x, mid.z], [0.0, rx * 1.16, rz * 1.16, mid.x, mid.z], [0.5, rx * 1.35, rz * 1.35, mid.x, mid.z], [1.6, rx * 1.6, rz * 1.6, mid.x, mid.z]], {"sides": 20, "sub": 3, "cap0": "flat", "cap1": "flat"})
	return s


## A closed fist, knuckles forward (-z) and the back of the hand on top: a right one, with its thumb on the left. Returns
## where the wrist ends.
func _fist() -> Vector3:
	var k := _k * 1.06
	# the back of the hand, narrower towards the wrist
	_slab(k)
	# four fingers: over the knuckle, down the front and back in under the palm
	var x := [-0.0310, -0.0105, 0.0100, 0.0295]
	var up := [0.0185, 0.0220, 0.0195, 0.0130]
	var far := [-0.0370, -0.0410, -0.0380, -0.0320]
	var fat := [1.0, 1.04, 1.0, 0.88]
	for i in 4:
		var r: float = 0.0126 * k * fat[i]
		var at := Vector3(x[i], up[i], far[i])
		_digit([Vector3(at.x * 0.93, at.y - 0.001, at.z + 0.032) * k, at * k, Vector3(at.x * 1.01, -0.004, at.z - 0.0105) * k, Vector3(at.x, -0.0235, at.z - 0.0035) * k, Vector3(at.x * 0.98, -0.0270, at.z + 0.021) * k, Vector3(at.x * 0.96, -0.0180, at.z + 0.034) * k],
			[r * 0.70, r * 1.18, r * 1.04, r * 1.06, r * 0.98, r * 0.80], {"sides": 13, "sub": 5, "dome": 0.8}, 0.42)
	# the thumb: along the side, and its last joint across the first two fingers
	_digit([Vector3(-0.0220, -0.0080, 0.0420) * k, Vector3(-0.0420, -0.0120, 0.0140) * k, Vector3(-0.0500, -0.0180, -0.0180) * k, Vector3(-0.0370, -0.0250, -0.0540) * k, Vector3(-0.0100, -0.0290, -0.0620) * k],
		[0.0150 * k, 0.0185 * k, 0.0158 * k, 0.0145 * k, 0.0118 * k], {"sides": 14, "sub": 6, "dome": 0.85}, 1.60)
	# and what's between it and the first finger
	_s.ink = 0.0
	_s.blob(Vector3(-0.0330, -0.0060, 0.0040 if _half else -0.0120) * k, Vector3(0.0125, 0.0165, 0.0170 if _half else 0.0330) * k, {"sq": 2.2, "sides": 14, "rows": 9})
	_s.ink = 1.0
	# the wrist
	var wrist := Vector3(0, -0.002, 0.066) * k
	_s.tube([Vector3(0, 0, 0.020) * k, Vector3(0, -0.001, 0.046) * k, wrist, wrist + Vector3(0, 0, 0.024) * k], [[0.0300 * k, 0.0220 * k], [0.0242 * k, 0.0208 * k], [0.0236 * k, 0.0214 * k], [0.0200 * k, 0.0190 * k]], {"sides": 16, "sub": 4})
	return wrist


func _slab(k: float) -> void:
	_s.blob(Vector3(0.0, -0.001, -0.002) * k, Vector3(0.0415, 0.0235, 0.0390) * k, {"sq": 2.8, "sides": 22, "rows": 12})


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
	_digit(pts, [_f * 1.08 * thick, _f * 1.10 * thick, _f * 1.0 * thick, _f * 0.96 * thick, _f * 0.80 * thick], {"sides": 11, "sub": 4, "dome": 0.8}, 1.25)


## A finger or a thumb. In a glove without fingers it's bare, and a short sleeve of the glove goes along it as far as `cut` (in
## points of the path) and ends in an edge that stands off it.
func _digit(pts: Array, radii: Array, opts: Dictionary, cut: float) -> void:
	if not _half:
		_s.paint(_tips[0], _tips[1])
		_s.tube(pts, radii, opts)
		_s.paint(_glove[0], _glove[1])
		return
	_s.paint(_tips[0], _tips[1])
	_sheath(pts, radii, maxf(cut - 0.25, 0.0), pts.size() - 1.0, 0.93, opts, "round")       # it begins inside the glove
	_s.paint(_glove[0], _glove[1])
	_sheath(pts, radii, 0.0, cut, 1.10, opts)
	_s.paint(_hem[0], _hem[1])
	_sheath(pts, radii, cut - 0.10, cut + 0.12, 1.20, opts)
	_s.paint(_glove[0], _glove[1])


## Part of a finger's way, drawn `wide` times as thick as the finger is there.
func _sheath(pts: Array, radii: Array, from: float, to: float, wide: float, opts: Dictionary, end := "flat") -> void:
	var way := []
	var fat := []
	var steps := maxi(roundi((to - from) * 5.0), 2)
	for i in steps + 1:
		var t := clampf(lerpf(from, to, float(i) / steps), 0.0, pts.size() - 1.001)
		var j := int(t)
		var a: Vector3 = pts[j]
		way.append(a.cubic_interpolate(pts[j + 1], pts[maxi(j - 1, 0)], pts[mini(j + 2, pts.size() - 1)], t - j))
		fat.append(lerpf(radii[j], radii[j + 1], t - j) * wide)
	_s.tube(way, fat, {"sides": opts.sides, "sub": 1, "cap0": "flat", "cap1": end, "dome": opts.get("dome", 0.8)})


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
	_digit([_on(188, 0.012 * _k, 0.022 * _k), _on(232, 0.013 * _k, 0.034 * _k), _on(272, 0.0135 * _k, 0.036 * _k), _on(302, 0.0125 * _k, 0.034 * _k)],
		[0.0195 * _k, 0.0175 * _k, 0.0150 * _k, 0.0118 * _k], {"sides": 13, "sub": 5, "dome": 0.85}, 1.05)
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
	_digit([_on(122, 0.012 * _k, -0.006 * _k), _on(98, 0.014 * _k, 0.012 * _k), _on(70, 0.012 * _k, 0.021 * _k), _on(48, 0.010 * _k, 0.022 * _k)],
		[0.0185 * _k, 0.0170 * _k, 0.0145 * _k, 0.0115 * _k], {"sides": 13, "sub": 5, "dome": 0.85}, 1.05)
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
	_digit([at.call(48, 0.012 * _k, 0.030 * _k), at.call(82, 0.0125 * _k, 0.006 * _k), at.call(98, 0.0120 * _k, -0.022 * _k), at.call(104, 0.0105 * _k, -0.042 * _k)],
		[0.0195 * _k, 0.0170 * _k, 0.0145 * _k, 0.0115 * _k], {"sides": 13, "sub": 5, "dome": 0.85}, 1.10)
	return palm + Vector3(0.004, -0.002, 0.018) * _k
