class_name AmericanoBody
extends RefCounted
## Turns a character recipe into a Chibi no Americano model (BERT-FORGE §9.7): the proportions, the
## hands, and a wardrobe of clothes and hair that a recipe picks from. One recipe is a dictionary in
## the game's `bodies` table:
##   build   how it's proportioned: height, head, jaw, shoulders, girth, legs, hands, feet (all 1.0)
##   colors  name -> "#lit" or ["#lit", "#shade"]; pick shades by hand for anything big
##   face    see FACE below
##   hair    {color, edge [[degrees, height]...], volume, top, locks [...], lines}; with "from", a ring round a bald crown
##   ears    {kind "pointed", length, lift, back, inner} instead of ordinary ones, or {kind "rabbit", length, width, lean, turn, inner}
##   wear    [[piece, {options}], ...] from the inside out; pieces are the wear_ functions below
##   ink, sway, arm_out, moods   optional
## Angles go round the body in degrees: 0 = front, 90 = its own left, 180 = back. Heights on the head
## are metres from its middle; heights on the body are metres from the floor on a 1.0 build.

const BONES: Array[String] = ["torso", "head", "arm_r", "arm_l", "forearm_r", "forearm_l", "leg_r", "leg_l", "shin_r", "shin_l", "foot_r", "foot_l"]
const PARENT := {"head": "torso", "arm_r": "torso", "arm_l": "torso", "forearm_r": "arm_r", "forearm_l": "arm_l",
	"shin_r": "leg_r", "shin_l": "leg_l", "foot_r": "shin_r", "foot_l": "shin_l"}

## Face options -> what they set in the shader. Sizes in metres on a 1.0 head.
const FACE := {
	"eye_x": 0.084, "eye_y": -0.026, "eye_w": 0.0172, "eye_h": 0.043,
	"brow_len": 0.068, "brow_thick": 0.0125, "brow_gap": 0.026, "brow_tilt": 0.05,
	"mouth_x": -0.004, "mouth_y": -0.108, "mouth_w": 0.021, "mouth_thick": 0.0054,
	"lash": 0.0, "blush": 0.0, "stubble": 0.0, "freckles": 0.0,
	"iris": "", "lid": 0.0, "brow_color": "",          # coloured eyes, heavy lids (0 to 0.8), bushy brows
	"pupil": 1.0, "lid_tilt": 0.0,                     # of coloured eyes: how big the pupil is (0 none), how much lower the lid hangs by the nose
	"nose": 0.0, "nose_y": -0.080,                     # a small stroke for a nose: half its width, and where
}

## The head's outline from chin to crown: [height, half width, half depth, 0, forward, squareness].
const HEAD := [[-0.232, 0.080, 0.090, 0, 0.022, 2.2], [-0.205, 0.140, 0.146, 0, 0.018, 2.3], [-0.150, 0.192, 0.190, 0, 0.010, 2.4],
	[-0.070, 0.220, 0.214, 0, 0.004, 2.4], [0.020, 0.224, 0.220, 0, 0, 2.3], [0.110, 0.204, 0.206, 0, -0.002, 2.2], [0.165, 0.167, 0.170, 0, -0.004, 2.1],
	[0.205, 0.115, 0.118, 0, -0.004, 2.0], [0.226, 0.066, 0.068, 0, -0.004, 2.0]]

## Skins that wrap the trunk: what belts, straps and badges can lie on.
const TRUNK := ["body", "shirt", "hips", "skirt", "jacket", "belt"]

## How far down the hair each row of its sheet sits, 0 the crown and 1 the edge: closest where it rolls in.
const HAIR_ROWS: Array[float] = [0.0, 0.12, 0.24, 0.36, 0.47, 0.57, 0.66, 0.74, 0.81, 0.87, 0.92, 0.96, 1.0]
const RIM_DEG := 0.0039            # metres round the head per degree

static var _cache := {}

var recipe := {}
var s := AmericanoSculpt.new()
var pivots := {}                   # part -> where it turns, in body space
var sockets := {}                  # "hand_r" -> {part, pos}
var skins := {}                    # name -> filled rings, for anything that lies on a surface
var face := {}
var hands_apart := false            # hands on bones of their own, for cutting arms out

# proportions, worked out from "build"
var hgt := 1.0
var sh := 1.0
var gi := 1.0
var hs := 1.0                      # head
var hands := 1.0
var crotch := 0.70
var knee := 0.40
var ankle := 0.105
var waist := 0.79
var shoulder := 1.155
var neck := 1.255
var head_c := Vector3(0, 1.50, 0.004)
var arm_x := 0.205
var elbow := 0.905
var wrist := 0.700
var leg_x := 0.088
var arm_w := 1.0                   # how thick the upper arm is, and the forearm
var fore_w := 1.0


## The finished model for a recipe, built once: {mesh, ink, pivots, sockets, boxes, face, ink_color}.
static func model(id: String, r: Dictionary) -> Dictionary:
	if id != "" and _cache.has(id):
		return _cache[id]
	var b := AmericanoBody.new()
	var out := b.sculpt(r)
	if id != "":
		_cache[id] = out
	return out


static func clear_cache() -> void:
	_cache.clear()


func sculpt(r: Dictionary) -> Dictionary:
	recipe = r
	_measure()
	if r.has("ink"):
		s.ink_color = Color(r.ink)
	_head()
	for w: Array in r.get("wear", []):
		var o: Dictionary = w[1] if w.size() > 1 else {}
		if has_method("wear_" + str(w[0])):
			call("wear_" + str(w[0]), o)
		else:
			push_warning("Chibi no Americano: there's nothing to wear called '%s'" % w[0])
	_hands()
	var hair: Dictionary = r.get("hair", {})
	if hair.has("from"):
		_mane(hair)
	elif not hair.is_empty():
		_hair(hair)
	var boxes := {}
	var raw := s.bone_boxes()
	for i in BONES.size():
		if raw.has(i):
			boxes[BONES[i]] = raw[i]
	face = FACE.duplicate()
	face.merge(r.get("face", {}), true)
	var lips: Vector3 = on("head", 0.0, head_c.y + float(face.mouth_y) * hs * hgt).p
	return {"mesh": s.mesh(), "mouth": lips, "ink": s.ink_mesh(), "pivots": pivots, "sockets": sockets, "boxes": boxes, "face": face,
		"head_scale": hs * hgt, "ink_color": s.ink_color, "head_center": head_c, "sculpt": s if r.get("keep", false) else null, "tris": s.triangle_count()}


## Problems in a recipe, as sentences (for the data checks).
static func problems(r: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var b := AmericanoBody.new()
	var cols: Dictionary = r.get("colors", {})
	for k in cols:
		for c in (cols[k] if cols[k] is Array else [cols[k]]):
			if not Color.html_is_valid(str(c)):
				out.append("colour '%s' isn't a hex colour: %s" % [k, c])
	for w in r.get("wear", []):
		if not w is Array or (w as Array).is_empty() or not b.has_method("wear_" + str(w[0])):
			out.append("nothing to wear called '%s'" % str(w[0] if w is Array and not (w as Array).is_empty() else w))
			continue
		var o: Dictionary = w[1] if w.size() > 1 else {}
		for k: String in o:
			if (k == "color" or k.ends_with("_color")) and o[k] is String and not cols.has(o[k]) and not Color.html_is_valid(o[k]):
				out.append("'%s' uses a colour that isn't in the recipe: %s" % [w[0], o[k]])
	var hc: Variant = (r.get("hair", {}) as Dictionary).get("color", "hair")
	if not (r.get("hair", {}) as Dictionary).is_empty() and hc is String and not cols.has(hc) and not Color.html_is_valid(hc):
		out.append("hair uses a colour that isn't in the recipe: %s" % hc)
	if not cols.has("skin"):
		out.append("no 'skin' colour")
	for k in r.get("face", {}):
		if not FACE.has(k):
			out.append("no face option '%s'" % k)
	return out


# ================================================================== proportions

func _measure() -> void:
	var b: Dictionary = recipe.get("build", {})
	hgt = float(b.get("height", 1.0))
	sh = float(b.get("shoulders", 1.0)) * hgt * 0.95
	gi = float(b.get("girth", 1.0)) * hgt
	hs = float(b.get("head", 1.0)) * 1.06
	hands = float(b.get("hands", 1.0)) * hgt * 1.26
	var legs := float(b.get("legs", 1.0)) * hgt
	crotch = 0.70 * legs
	knee = 0.40 * legs
	ankle = 0.105 * hgt
	waist = crotch + 0.09 * hgt
	shoulder = waist + 0.365 * hgt * float(b.get("torso", 1.0))
	neck = shoulder + 0.085 * hgt
	head_c = Vector3(0, neck + 0.266 * hs * hgt, 0.006)
	arm_w = float(b.get("arm_width", 1.0))
	fore_w = float(b.get("fore_width", arm_w))
	arm_x = 0.158 * sh + 0.045 * gi + 0.030 * (maxf(arm_w, fore_w) - 1.0) * hgt
	var arm := 0.455 * hgt * float(b.get("arms", 1.0))
	elbow = shoulder - arm * 0.53
	wrist = shoulder - arm
	leg_x = (0.076 * hgt + 0.022 * gi) * float(b.get("stance", 1.0))
	pivots = {"torso": Vector3(0, waist, 0), "head": Vector3(0, neck, 0)}
	for sd in [["r", -1.0], ["l", 1.0]]:
		var k: String = sd[0]
		var x: float = sd[1]
		pivots["arm_" + k] = Vector3(arm_x * x, shoulder - 0.045 * hgt, 0)
		pivots["forearm_" + k] = Vector3(arm_x * x, elbow, 0)
		pivots["leg_" + k] = Vector3(leg_x * x, crotch, 0)
		pivots["shin_" + k] = Vector3(leg_x * x, knee, 0)
		pivots["foot_" + k] = Vector3(leg_x * x, ankle, 0)
		sockets["hand_" + k] = {"part": "forearm_" + k, "pos": Vector3(arm_x * x - x * 0.012 * hands, wrist - 0.095 * hands, 0.004)}
	# the body under the clothes, which everything else is cut to fit
	skins["body"] = AmericanoSculpt.fill_rings([
		[crotch - 0.03 * hgt, 0.130 * gi, 0.108 * gi, 0, 0, 2.3], [crotch + 0.03 * hgt, leg_x + 0.074 * gi, 0.124 * gi, 0, 0, 2.4],
		[waist, 0.150 * gi, 0.114 * gi, 0, 0, 2.3], [lerpf(waist, shoulder, 0.55), 0.146 * sh * 0.5 + 0.156 * gi * 0.5, 0.118 * gi, 0, 0.004, 2.3],
		[shoulder - 0.075 * hgt, 0.164 * sh, 0.114 * gi, 0, 0, 2.3], [shoulder - 0.015 * hgt, 0.158 * sh, 0.100 * gi, 0, -0.002, 2.2],
		[shoulder + 0.030 * hgt, 0.118 * sh, 0.084 * gi, 0, -0.002, 2.1], [shoulder + 0.058 * hgt, 0.076 * sh, 0.070 * gi, 0, -0.002, 2.0], [neck + 0.03 * hgt, 0.056 * hgt, 0.056 * hgt, 0, 0, 2.0]], 6)


## Height given for a 1.0 body -> height on this one (the same place on the legs or the trunk).
func up(y: float) -> float:
	if y <= 0.70:
		return y / 0.70 * crotch
	if y <= 1.155:
		return remap(y, 0.70, 1.155, crotch, shoulder)
	return shoulder + (y - 1.155) * hgt


func pair(c: Variant) -> Array:
	if c is String and (recipe.get("colors", {}) as Dictionary).has(c):
		c = recipe.colors[c]
	if c is Array:
		return [Color(c[0]), Color(c[1])]
	var l := Color(str(c)) if Color.html_is_valid(str(c)) else Color.MAGENTA
	return [l, AmericanoSculpt.auto_shade(l)]


## lies: for things that rest on a surface, how far (on a 1.0 build) their ink comes forward so the
## surface can't swallow it. Keep it under the thickness of the thing itself.
func pen(c: Variant, ink := 1.0, glow := 0.0, lies := 0.0) -> void:
	var p := pair(c)
	s.paint(p[0], p[1], glow)
	s.ink = ink
	s.lies = lies * hgt


# ================================================================== binding

static func bone(n: String) -> int:
	return BONES.find(n)


func bind(n: String) -> void:
	var i := bone(n)
	s.weigh = func(_p: Vector3) -> Array: return [i, 1.0]
	s.swing = Callable()


## Upper bone above `y`, lower bone below, mixed over `blend` metres so the joint bends like cloth.
func bind_joint(upper: String, lower: String, y: float, blend: float) -> void:
	var a := bone(upper)
	var b := bone(lower)
	s.weigh = func(p: Vector3) -> Array:
		var t := smoothstep(y + blend, y - blend, p.y)
		return [a, 1.0 - t, b, t]
	s.swing = Callable()


## Skirts and coat tails: the trunk at the top, more and more of the nearer leg further down.
func bind_skirt(top: float, bottom: float, legs := 0.5, sway := 0.6) -> void:
	var lr := bone("leg_r")
	var ll := bone("leg_l")
	s.weigh = func(p: Vector3) -> Array:
		var t := smoothstep(top, bottom, p.y) * legs
		var side := smoothstep(-0.10, 0.10, p.x)
		return [0, 1.0 - t, lr, t * (1.0 - side), ll, t * side]
	s.swing = func(p: Vector3) -> Vector2: return Vector2(0, pow(clampf(inverse_lerp(top, bottom, p.y), 0.0, 1.0), 1.5) * sway)


# ================================================================== surfaces

## The point on a skin at an angle and height, and which way it faces. skin "" = whichever is
## outermost there, so belts and straps sit on top of whatever is worn.
func on(skin: String, deg: float, y: float, out := 0.0) -> Dictionary:
	if skin == "":
		var best := {}
		var far := -1.0
		for k: String in skins:
			if not TRUNK.has(k):
				continue
			var sk: Array = skins[k]
			if y < float(sk[0][0]) - 0.001 or y > float(sk[-1][0]) + 0.001:
				continue
			var q := on(k, deg, y, out)
			var d := Vector2(q.p.x, q.p.z).length()
			if d > far:
				far = d
				best = q
		return best if not best.is_empty() else on("body", deg, y, out)
	var a := PI / 2.0 - deg_to_rad(deg)
	var p := AmericanoSculpt.ring_point(_ring(skin, y), a)
	var da := AmericanoSculpt.ring_point(_ring(skin, y), a + 0.03) - AmericanoSculpt.ring_point(_ring(skin, y), a - 0.03)
	var dy := AmericanoSculpt.ring_point(_ring(skin, y + 0.004), a) - AmericanoSculpt.ring_point(_ring(skin, y - 0.004), a)
	var n := da.cross(dy)
	var r := _ring(skin, y)
	var flat := Vector3(p.x - r[3], 0, p.z - r[4])
	n = n.normalized() if n.length_squared() > 1e-14 else flat.normalized()
	if n.dot(flat) < 0.0:
		n = -n
	return {"p": p + n * out, "n": n}


func _ring(skin: String, y: float) -> Array:
	var sk: Array = skins[skin]
	if y <= float(sk[0][0]):
		var r: Array = (sk[0] as Array).duplicate()
		r[0] = y
		return r
	for i in sk.size() - 1:
		if y <= float(sk[i + 1][0]):
			var t := inverse_lerp(float(sk[i][0]), float(sk[i + 1][0]), y)
			var r := []
			for j in 6:
				r.append(lerpf(sk[i][j], sk[i + 1][j], t))
			return r
	var e: Array = (sk[-1] as Array).duplicate()
	e[0] = y
	return e


## A piece of a skin made bigger: rings from y0 to y1, `out` metres further out (a number, or a
## Callable from 0..1 up the piece).
func _cut(skin: String, y0: float, y1: float, out: Variant, rows := 8) -> Array:
	var rings := []
	for i in rows + 1:
		var t := float(i) / rows
		var r := _ring(skin, lerpf(y0, y1, t)).duplicate()
		var o: float = out.call(t) if out is Callable else float(out)
		r[1] += o
		r[2] += o
		rings.append(r)
	return rings


func _loft_skin(name: String, rings: Array, opts := {}) -> void:
	var sub := int(opts.get("sub", 2))
	skins[name] = AmericanoSculpt.fill_rings(rings, sub)
	s.loft(rings, opts.merged({"sub": sub}))


## Ink along points given as [degrees, height] on a skin.
func line(skin: String, pts: Array, width := 0.008, col := Color(0, 0, 0, 0), taper := true, out := 0.0) -> void:
	var p := []
	var n := []
	for i in pts.size() - 1:
		var steps := 5
		for k in steps:
			var t := float(k) / steps
			var a: Array = pts[i]
			var b: Array = pts[i + 1]
			var q := on(skin, lerpf(a[0], b[0], t), lerpf(a[1], b[1], t), out)
			p.append(q.p)
			n.append(q.n)
	var e := on(skin, pts[-1][0], pts[-1][1], out)
	p.append(e.p)
	n.append(e.n)
	s.stroke(p, n, width * hgt, col, taper)


# ================================================================== head

func head_rings(grow := 0.0) -> Array:
	var jaw := float((recipe.get("build", {}) as Dictionary).get("jaw", 1.0))
	return HEAD.map(func(r: Array) -> Array:
		var k := hs * hgt
		return [head_c.y + float(r[0]) * k, float(r[1]) * k * lerpf(1.0, jaw, smoothstep(0.02, -0.13, float(r[0]))) + grow, float(r[2]) * k + grow, 0.0, head_c.z + float(r[4]) * k, float(r[5])])


func _head() -> void:
	var k := hs * hgt
	bind("head")
	pen("skin")
	skins["head"] = AmericanoSculpt.fill_rings(head_rings(), 5)
	s.face_at = head_c
	s.loft(head_rings(), {"sides": 52, "sub": 4, "dome": 0.15})
	s.face_at = Vector3.INF
	var ears: Dictionary = recipe.get("ears", {})
	if str(ears.get("kind", "")) == "rabbit":
		_rabbit_ears(ears, k)
	for x: float in [-1.0, 1.0]:
		if str(ears.get("kind", "")) == "rabbit":
			break
		var at := head_c + Vector3(x * 0.226, -0.045, -0.012) * k
		pen("skin")
		if str(ears.get("kind", "")) == "pointed":
			_pointed_ear(x, ears, k)
			continue
		s.blob(at, Vector3(0.030, 0.052, 0.040) * k, {"turn": Basis(Vector3.UP, x * -0.35)})
		s.paint(s.shade, s.shade)
		s.ink = 0.0
		s.blob(at + Vector3(x * 0.012, 0.002, 0.018) * k, Vector3(0.018, 0.030, 0.024) * k)
	# the neck turns with the head but sinks into the collar
	pen("skin")
	bind_joint("head", "torso", neck, 0.02)
	s.loft([[shoulder + 0.02 * hgt, 0.062 * hgt, 0.060 * hgt], [neck + 0.03 * hgt, 0.050 * hgt, 0.050 * hgt]], {"sides": 16})


## A long ear that ends in a point: a flat leaf standing out from the head, with a darker one lying in it.
func _pointed_ear(x: float, o: Dictionary, k: float) -> void:
	var l := float(o.get("length", 0.24))
	var lift := float(o.get("lift", 0.09))
	var back := float(o.get("back", 0.07))
	var root := head_c + Vector3(x * 0.190, -0.020, -0.012) * k
	var at := func(t: float, down := 0.0, front := 0.0) -> Vector3:
		return root + Vector3(x * l * 1.12 * t, lift * t * t + down, -back * t + front) * k
	s.tube([at.call(0.0, -0.006), at.call(0.34, -0.012), at.call(0.68, -0.002), at.call(1.0, 0.018)], [[0.066 * k, 0.034 * k], [0.082 * k, 0.027 * k], [0.050 * k, 0.018 * k], [0.007 * k, 0.006 * k]],
		{"sides": 22, "sub": 6, "up": Vector3(0, 0, 1), "dome": 0.4})
	if o.has("inner"):
		pen(o.inner, 0.0)
	else:
		s.paint(s.shade, s.shade)
		s.ink = 0.0
	s.tube([at.call(0.20, -0.020, 0.018), at.call(0.42, -0.018, 0.016), at.call(0.70, -0.004, 0.011), at.call(0.90, 0.008, 0.007)], [[0.030 * k, 0.012 * k], [0.054 * k, 0.014 * k], [0.032 * k, 0.010 * k], [0.005 * k, 0.004 * k]],
		{"sides": 18, "sub": 5, "up": Vector3(0, 0, 1), "dome": 0.4})
	if (recipe.get("hair", {}) as Dictionary).has("from"):        # where it comes out of the hair: ink, or there would be no line there
		var ring := []
		var n := []
		var t := (0.224 + float(recipe.hair.get("volume", 0.034)) + 0.006 - 0.190) / (l * 1.12)
		for i in 24:
			var a := TAU * i / 24.0
			ring.append(at.call(t, -0.011 + sin(a) * 0.082, cos(a) * 0.031))
			n.append(Vector3(x, 0, 0))
		s.cord(ring, n, 0.0072 * k, true)


## Two long ears standing on the head: leaves with a hollow in front and another colour deep in it. length, width (half), lean (how
## far out the tips go), back, apart, turn ([right, left] degrees round themselves, so that one of them listens elsewhere), inner, sway.
func _rabbit_ears(o: Dictionary, k: float) -> void:
	var l := float(o.get("length", 0.46)) * k
	var w := float(o.get("width", 0.100)) * k
	var lean := float(o.get("lean", 0.30))
	var back := float(o.get("back", 0.10))
	var turns: Array = o.get("turn", [0.0, 0.0])
	var sway := float(o.get("sway", 0.9))
	for x: float in [-1.0, 1.0]:
		var root := head_c + Vector3(x * float(o.get("apart", 0.104)), 0.130, -0.030) * k
		var dir := Vector3(x * lean, 1.0, -back).normalized()
		var fwd := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(x * float(turns[0 if x < 0.0 else 1])))
		fwd = (fwd - dir * fwd.dot(dir)).normalized()
		var out := dir.cross(fwd) * -x
		var at := func(t: float, front := 0.0, aside := 0.0) -> Vector3:       # they stand up first and lean over later
			return root + dir * l * t - out * 0.16 * l * t * (1.0 - t) + fwd * front * k + out * aside * k
		s.swing = func(p: Vector3) -> Vector2: return Vector2(pow(clampf((p - root).dot(dir) / l, 0.0, 1.0), 1.6) * sway, 0)
		# each leaf: [how far up, half its width, half its depth, to the front, aside], drawn as one smooth curve
		var leaf := func(rows: Array, sides: int) -> void:
			var path := []
			var fat := []
			for i in rows.size() - 1:
				for j in 2 + (1 if i == rows.size() - 2 else 0):
					var q := []
					for c in 5:
						q.append(cubic_interpolate(rows[i][c], rows[i + 1][c], rows[maxi(i - 1, 0)][c], rows[mini(i + 2, rows.size() - 1)][c], j / 2.0))
					path.append(at.call(q[0], q[3], q[4]))
					fat.append([maxf(q[1], 0.04) * w, maxf(q[2], 0.004) * k])
			s.tube(path, fat, {"sides": sides, "sub": 3 if sides > 20 else 2, "up": fwd, "dome": 0.5})
		pen("skin")
		leaf.call([[-0.02, 0.52, 0.040, 0, 0], [0.20, 0.82, 0.035, 0, 0], [0.46, 1.0, 0.029, 0, 0], [0.72, 0.80, 0.022, 0, 0], [0.91, 0.38, 0.014, 0, 0], [1.0, 0.06, 0.006, 0, 0]], 24)
		s.paint(s.shade, s.shade)
		s.ink = 0.0
		leaf.call([[0.08, 0.14, 0.010, 0.018, 0.004], [0.26, 0.50, 0.021, 0.018, 0.008], [0.50, 0.66, 0.020, 0.013, 0.008], [0.74, 0.42, 0.015, 0.009, 0.006], [0.90, 0.05, 0.005, 0.006, 0.002]], 14)
		pen(o.get("inner", "skin"), 0.45)
		leaf.call([[0.12, 0.10, 0.009, 0.025, -0.002], [0.30, 0.34, 0.018, 0.026, -0.004], [0.50, 0.42, 0.018, 0.021, -0.003], [0.68, 0.26, 0.013, 0.017, 0.0], [0.82, 0.04, 0.004, 0.012, 0.001]], 14)
	bind("head")


# ================================================================== arms and hands

func _arm_rings(top: float, bottom: float, r_out: float, end := 1.0, puff := 0.0) -> Array:
	var rings := []
	for i in 9:
		var t := i / 8.0
		var y := lerpf(top, bottom, t)
		var u := clampf(inverse_lerp(shoulder, wrist, y), 0.0, 1.0)
		var r := lerpf(0.060 * arm_w, 0.043 * fore_w, smoothstep(0.0, 1.0, u)) * (gi * 0.6 + hgt * 0.4) + r_out
		if fore_w > arm_w:                     # a forearm like a club: thickest below the elbow, and in again at the wrist
			r += 0.016 * (fore_w - arm_w) * sin(PI * clampf((u - 0.35) / 0.75, 0.0, 1.0)) * hgt
		r *= lerpf(1.0, end, smoothstep(0.35, 1.0, t))
		r += puff * sin(PI * clampf(t * 1.15, 0.0, 1.0)) * hgt
		rings.push_front([y, r, r * 1.02, 0.0, 0.0, 2.1])
	return rings


func _each_arm(f: Callable) -> void:
	for sd in [["r", -1.0], ["l", 1.0]]:
		bind_joint("arm_" + sd[0], "forearm_" + sd[0], elbow, 0.045 * hgt)
		f.call(sd[0], float(sd[1]))


static func _shift(rings: Array, x: float) -> Array:
	return rings.map(func(r: Array) -> Array:
		var q := r.duplicate()
		while q.size() < 5:
			q.append(0.0)
		q[3] = float(q[3]) + x
		return q)


## Hands are always built: a palm, four fingers curled round whatever they might hold, and a thumb.
func _hands() -> void:
	var o: Dictionary = {}
	for w: Array in recipe.get("wear", []):
		if str(w[0]) == "gloves":
			o = w[1] if w.size() > 1 else {}
	var c: Variant = o.get("color", "skin")
	var k := hands * float(o.get("size", 1.0))
	for sd in [["r", -1.0], ["l", 1.0]]:
		var x: float = sd[1]
		bind("forearm_" + sd[0])
		if hands_apart:
			var own := BONES.size() + (0 if sd[0] == "r" else 1)
			s.weigh = func(_p: Vector3) -> Array: return [own, 1.0]
		var at := Vector3(arm_x * x, wrist, 0)
		var pt := func(ix: float, y: float, z: float) -> Vector3: return at + Vector3(-x * ix, y, z) * k     # ix > 0 = towards the body
		pen(c)
		s.loft(_shift([[wrist - 0.02 * k, 0.034 * k, 0.038 * k], [wrist + 0.05 * hgt, 0.040 * hgt * fore_w, 0.041 * hgt * fore_w]], arm_x * x), {"sides": 14})
		s.blob(pt.call(-0.002, -0.050, 0.0), Vector3(0.034, 0.056, 0.050) * k, {"sq": 2.5, "sides": 16})
		pen(o.get("tips_color", c), 0.55)
		for i in 4:
			var z := 0.036 - i * 0.024
			var l := [0.94, 1.04, 1.0, 0.86][i] as float
			s.tube([pt.call(-0.006, -0.082, z), pt.call(-0.006, -0.112 * l, z * 1.02), pt.call(0.014, -0.134 * l, z), pt.call(0.036, -0.120 * l, z * 0.96)],
				[0.0165 * k, 0.0165 * k, 0.0155 * k, 0.0135 * k], {"sides": 9, "sub": 3})
		s.tube([pt.call(0.008, -0.022, 0.034), pt.call(0.022, -0.058, 0.054), pt.call(0.034, -0.094, 0.046)], [0.020 * k, 0.0185 * k, 0.0145 * k], {"sides": 10, "sub": 4})
		if o.has("tips_color"):
			pen(c, 0.55)
			s.tube([pt.call(0.008, -0.022, 0.034), pt.call(0.018, -0.048, 0.050), pt.call(0.0225, -0.060, 0.0540)], [0.0215 * k, 0.0205 * k, 0.0200 * k], {"sides": 10, "sub": 4, "cap1": "flat"})


## gloves: color, size, cuff (flare, 0 = none), cuff_color, cuff_len, tips_color (bare fingers, in gloves without any), hem_color (their edges, in first person)
func wear_gloves(o: Dictionary) -> void:
	var flare := float(o.get("cuff", 0.0))
	if flare <= 0.0:
		return
	var l := float(o.get("cuff_len", 0.11)) * hgt
	var k := hands * float(o.get("size", 1.0))
	for sd in [["r", -1.0], ["l", 1.0]]:
		bind("forearm_" + sd[0])
		var x := arm_x * float(sd[1])
		pen(o.get("cuff_color", o.get("color", "skin")))
		s.loft(_shift([[wrist - 0.010 * k, 0.040 * k, 0.044 * k], [wrist + l * 0.4, 0.050 * k, 0.052 * k], [wrist + l, (0.052 + 0.026 * flare) * k, (0.054 + 0.026 * flare) * k]], x),
			{"cap0": "round", "cap1": "flat", "hem": 0.03, "sides": 18})
		skins["cuff_" + sd[0]] = AmericanoSculpt.fill_rings(_shift([[wrist, 0.044 * k, 0.047 * k], [wrist + l, (0.052 + 0.026 * flare) * k, (0.054 + 0.026 * flare) * k]], x), 4)


# ================================================================== the wardrobe

## Short sleeves stop above the elbow and long ones well below it: a hem on the joint itself would
## fold over the bare arm when the elbow bends.
static func sleeve_length(sl: float) -> float:
	return sl if sl <= 0.40 or sl >= 0.72 else (0.40 if sl < 0.65 else 0.72)


## shirt: color, hem (height), out, flare, sleeve (0 none .. 1 wrist), sleeve_width, sleeve_end (1 =
## straight, above flares, below tucks in), sleeve_color, puff, cuff_color, cuff (width), folds
func wear_shirt(o: Dictionary) -> void:
	var c: Variant = o.get("color", "shirt")
	var hem := up(float(o.get("hem", 0.74)))
	var out := float(o.get("out", 0.010)) * hgt
	var flare := float(o.get("flare", 0.012)) * hgt
	bind("torso")
	pen(c)
	_loft_skin("shirt", _cut("body", hem, neck - 0.012 * hgt, func(t: float) -> float: return out * (1.0 - smoothstep(0.75, 1.0, t)) + flare * pow(1.0 - t, 3.0), 10), {"cap0": "flat", "cap1": "round", "dome": 0.2, "sides": 28})
	var sl := sleeve_length(float(o.get("sleeve", 1.0)))
	if sl > 0.0:
		var end := lerpf(shoulder - 0.05 * hgt, wrist + 0.012 * hgt, sl)
		_sleeves("sleeve", o.get("sleeve_color", c), end, float(o.get("sleeve_width", 0.012)) * hgt, float(o.get("sleeve_end", 1.0)), float(o.get("puff", 0.0)))
		if o.has("cuff_color"):
			var cw := float(o.get("cuff", 0.035)) * hgt
			for sd in ["r", "l"]:
				bind(("forearm_" if sl > 0.62 else "arm_") + sd)
				pen(o.cuff_color, 1.0, 0.0, 0.006)
				s.loft(_cut("sleeve_" + sd, end - 0.006 * hgt, end + cw, 0.007 * hgt, 2), {"cap0": "flat", "cap1": "flat", "hem": 0.01, "sides": 20})
	if sl < 0.98:
		var top := lerpf(shoulder, wrist, sl) + 0.022 * hgt if sl > 0.0 else shoulder + 0.0
		_each_arm(func(sd: String, x: float) -> void:
			pen("skin")
			var r := _shift(_arm_rings(minf(top, shoulder - 0.050 * hgt), wrist, 0.0), arm_x * x)
			skins["arm_" + sd] = AmericanoSculpt.fill_rings(r, 2)
			s.loft(r, {"sub": 2, "sides": 18}))
	if o.get("folds", true) != false:
		bind("torso")
		line("shirt", [[62, waist + 0.05 * hgt], [44, waist + 0.085 * hgt], [30, waist + 0.10 * hgt]], 0.008)
		line("shirt", [[-58, waist + 0.09 * hgt], [-40, waist + 0.11 * hgt]], 0.007)
		line("shirt", [[140, waist + 0.06 * hgt], [160, waist + 0.10 * hgt]], 0.008)


func _sleeves(skin: String, c: Variant, end: float, out: float, tail: float, puff := 0.0, folds := true) -> void:
	_each_arm(func(sd: String, x: float) -> void:
		pen(c)
		var name := "%s_%s" % [skin, sd]
		_loft_skin(name, _shift(_arm_rings(shoulder - 0.050 * hgt, end, out, tail, puff), arm_x * x), {"cap0": "flat", "cap1": "round", "dome": 0.55, "hem": 0.02, "sides": 20})
		if folds and end < elbow - 0.03 * hgt:
			# creases in the crook of the elbow and outside the shoulder
			line(name, [[-x * 20 + 0, elbow + 0.030 * hgt], [x * 25, elbow + 0.012 * hgt], [x * 60, elbow + 0.018 * hgt]], 0.0075)
			line(name, [[x * 150, elbow - 0.02 * hgt], [x * 115, elbow - 0.034 * hgt]], 0.007)
		if folds:
			line(name, [[x * 40, shoulder - 0.085 * hgt], [x * 62, shoulder - 0.045 * hgt]], 0.0065))


## trousers: color, hem (height), width, end (1 = straight, above flares), balloon (blousing over the
## boot), cuff_color, folds
func wear_trousers(o: Dictionary) -> void:
	var c: Variant = o.get("color", "trousers")
	var hem := up(float(o.get("hem", 0.24)))
	var wide := float(o.get("width", 0.012)) * hgt
	var end := float(o.get("end", 1.0))
	var ball := float(o.get("balloon", 0.0)) * hgt
	bind("torso")
	pen(c)
	_loft_skin("hips", _cut("body", crotch - 0.022 * hgt, waist + 0.02 * hgt, 0.008 * hgt, 6), {"sides": 26, "dome": 0.35, "cap1": "flat"})
	for sd in [["r", -1.0], ["l", 1.0]]:
		var x: float = sd[1]
		bind_joint("leg_" + sd[0], "shin_" + sd[0], knee, 0.06 * hgt)
		var rings := []
		for i in 11:
			var t := i / 10.0
			var y := lerpf(hem, crotch + 0.035 * hgt, t)
			var r := lerpf(0.060, 0.080, smoothstep(0.0, 1.0, inverse_lerp(ankle, crotch, y))) * (gi * 0.55 + hgt * 0.45) + (wide + 0.012 * hgt) * (1.0 - 0.7 * smoothstep(0.72, 1.0, t))
			r *= lerpf(end, 1.0, smoothstep(0.0, 0.55, t))
			r += ball * (exp(-pow((t - 0.16) / 0.13, 2.0)) - 0.55 * exp(-pow(t / 0.06, 2.0)))
			rings.append([y, r, r * 1.04, leg_x * x, 0.0, 2.2])
		pen(c)
		_loft_skin("leg_" + sd[0], rings, {"cap0": "flat", "cap1": "round", "hem": 0.015, "sides": 22})
		if o.has("cuff_color"):
			bind("shin_" + sd[0])
			pen(o.cuff_color)
			s.loft(_cut("leg_" + sd[0], hem - 0.006 * hgt, hem + 0.05 * hgt, 0.009 * hgt, 2), {"cap0": "flat", "cap1": "flat", "hem": 0.01})
		if o.get("folds", true) != false:
			bind_joint("leg_" + sd[0], "shin_" + sd[0], knee, 0.06 * hgt)
			var n: String = "leg_" + sd[0]
			line(n, [[x * -12, knee + 0.022 * hgt], [x * 18, knee + 0.004 * hgt], [x * 52, knee + 0.014 * hgt]], 0.0085)
			line(n, [[x * 24, hem + 0.045 * hgt], [x * -4, hem + 0.062 * hgt], [x * -30, hem + 0.052 * hgt]], 0.0085)
			line(n, [[x * 150, knee + 0.01 * hgt], [x * 190, knee - 0.008 * hgt]], 0.008)
			line(n, [[x * 34, crotch - 0.03 * hgt], [x * 22, crotch - 0.085 * hgt]], 0.007)


## boots: color, top (height of the shaft), cuff_color, sole_color, toe_color, size, laces
func wear_boots(o: Dictionary) -> void:
	var c: Variant = o.get("color", "boots")
	var top := up(float(o.get("top", 0.27)))
	var k := float((recipe.get("build", {}) as Dictionary).get("feet", 1.0)) * float(o.get("size", 1.0)) * hgt * 1.22
	for sd in [["r", -1.0], ["l", 1.0]]:
		var x := leg_x * float(sd[1])
		var turn := 0.10 * float(sd[1])
		bind_joint("shin_" + sd[0], "foot_" + sd[0], ankle + 0.02 * hgt, 0.035 * hgt)
		s.xform = Transform3D(Basis(Vector3.UP, turn), Vector3(x, 0, 0) - Basis(Vector3.UP, turn) * Vector3.ZERO)
		pen(o.get("sole_color", "sole"))
		s.loft([[0.0, 0.068 * k, 0.132 * k, 0, 0.038 * k, 2.6], [0.014 * k, 0.074 * k, 0.139 * k, 0, 0.039 * k, 2.6], [0.030 * k, 0.074 * k, 0.139 * k, 0, 0.039 * k, 2.6]],
			{"cap0": "flat", "cap1": "flat", "sides": 26, "sub": 2})
		pen(c)
		var upper := [[0.024 * k, 0.069 * k, 0.133 * k, 0, 0.038 * k, 2.5], [0.055 * k, 0.073 * k, 0.133 * k, 0, 0.038 * k, 2.4], [0.090 * k, 0.069 * k, 0.112 * k, 0, 0.022 * k, 2.3],
			[0.128 * k, 0.062 * k, 0.078 * k, 0, 0.0, 2.1]]
		if top > 0.17 * k:
			upper.append([0.17 * k, 0.059 * k, 0.065 * k, 0, -0.006 * k, 2.0])
			upper.append([top, 0.066 * k, 0.068 * k, 0, -0.004 * k, 2.0])
		else:
			upper.append([maxf(top, 0.14 * k), 0.060 * k, 0.068 * k, 0, -0.004 * k, 2.0])
		skins["boot"] = AmericanoSculpt.fill_rings(upper, 5)
		s.loft(upper, {"cap0": "flat", "cap1": "flat", "hem": 0.012, "sides": 26, "sub": 5})
		if o.has("toe_color"):
			pen(o.toe_color, 0.7)
			s.blob(Vector3(0, 0.050 * k, 0.106 * k), Vector3(0.070, 0.050, 0.074) * k, {"sq": 2.5, "sides": 20, "rows": 10})
		# the crease across the instep, and laces up the front
		line("boot", [[-34, 0.100 * k], [0, 0.086 * k], [34, 0.100 * k]], 0.007)
		if o.get("laces", false) == true:
			for i in 3:
				var y := (0.118 + i * 0.030) * k
				line("boot", [[-20, y], [0, y + 0.004], [20, y + 0.012]], 0.0075)
				line("boot", [[20, y], [0, y + 0.004], [-20, y + 0.012]], 0.0075)
		if o.has("cuff_color"):
			bind("shin_" + sd[0])
			pen(o.cuff_color)
			s.loft([[top - 0.060 * k, 0.074 * k, 0.076 * k, 0, -0.004 * k], [top - 0.030 * k, 0.081 * k, 0.083 * k, 0, -0.004 * k], [top + 0.006 * k, 0.078 * k, 0.080 * k, 0, -0.004 * k]],
				{"cap0": "flat", "cap1": "round", "dome": 0.15, "hem": 0.01})
		s.xform = Transform3D.IDENTITY
	skins.erase("boot")


## sneakers: color (the front), heel_color, sole_color, sock_color, top (height of the sock), patch_color (a round one outside), size
func wear_sneakers(o: Dictionary) -> void:
	var c: Variant = o.get("color", "shoe")
	var top := up(float(o.get("top", 0.24)))
	var k := float((recipe.get("build", {}) as Dictionary).get("feet", 1.0)) * float(o.get("size", 1.0)) * hgt * 1.22
	var low := 0.80                                          # flatter than the outline of a boot
	for sd in [["r", -1.0], ["l", 1.0]]:
		var x := float(sd[1])
		var turn := 0.10 * x
		bind_joint("shin_" + sd[0], "foot_" + sd[0], ankle + 0.03 * hgt, 0.035 * hgt)
		s.xform = Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(1, low, 1)), Vector3(leg_x * x, 0, 0))
		pen(o.get("sole_color", "sole"))
		s.loft([[0.0, 0.074 * k, 0.140 * k, 0, 0.038 * k, 2.7], [0.016 * k, 0.082 * k, 0.149 * k, 0, 0.039 * k, 2.7], [0.042 * k, 0.081 * k, 0.147 * k, 0, 0.039 * k, 2.6]], {"cap0": "flat", "cap1": "flat", "sides": 28, "sub": 2, "hem": 0.01})
		pen(o.get("sock_color", "sock"))
		s.loft([[0.080 * k, 0.050 * k, 0.054 * k, 0, -0.006 * k], [0.130 * k, 0.055 * k, 0.058 * k, 0, -0.004 * k], [top / low, 0.062 * k, 0.064 * k, 0, -0.002 * k]], {"cap0": "flat", "cap1": "flat", "sides": 20})
		pen(c)
		var upper := [[0.036 * k, 0.071 * k, 0.133 * k, 0, 0.038 * k, 2.5], [0.062 * k, 0.074 * k, 0.133 * k, 0, 0.038 * k, 2.4], [0.092 * k, 0.069 * k, 0.110 * k, 0, 0.021 * k, 2.3],
			[0.122 * k, 0.063 * k, 0.080 * k, 0, 0.002 * k, 2.1], [0.142 * k, 0.062 * k, 0.070 * k, 0, -0.006 * k, 2.0]]
		skins["boot"] = AmericanoSculpt.fill_rings(upper, 5)
		s.loft(upper, {"cap0": "flat", "cap1": "flat", "hem": 0.012, "sides": 26, "sub": 3})
		# what holds the heel, wrapped round from behind
		pen(o.get("heel_color", c))
		var outer := []
		var inner := []
		for i in 7:
			var a := PackedVector3Array()
			var b := PackedVector3Array()
			for j in 21:
				var t := j / 20.0
				var q := on("boot", lerpf(84.0, 276.0, t), lerpf(0.040, lerpf(0.098, 0.166, smoothstep(0.0, 0.45, minf(t, 1.0 - t) * 1.6)), i / 6.0) * k, 0.008 * k)
				a.append(q.p)
				b.append((q.p as Vector3) - (q.n as Vector3) * 0.012 * k)
			outer.append(a)
			inner.append(b)
		s.sheet(outer, inner)
		if o.has("patch_color"):
			pen(o.patch_color, 0.6)
			_patch("boot", x * 112.0, 0.098 * k, 0.062 * k, 0.052 * k, true, 0.013 * k)
		# the tongue over the instep, and the seam under it
		pen(c, 0.8)
		var roll := []
		for i in 7:
			var q := on("boot", lerpf(-64.0, 64.0, i / 6.0), (0.128 + 0.010 * sin(PI * i / 6.0)) * k, 0.004 * k)
			roll.append(q.p)
		s.tube(roll, 0.0165 * k, {"sides": 10, "sub": 3})
		line("boot", [[-46, 0.098 * k], [0, 0.090 * k], [46, 0.098 * k]], 0.0085)
		s.xform = Transform3D.IDENTITY
	skins.erase("boot")


## A flat piece sewn on a skin, w by h metres, square or round.
func _patch(skin: String, deg: float, y: float, w: float, h: float, oval := false, out := 0.007) -> void:
	var r := _ring(skin, y)
	var mid: Vector3 = on(skin, deg, y).p
	var per := rad_to_deg(1.0 / maxf(Vector2(mid.x - r[3], mid.z - r[4]).length(), 0.01))
	var outer := []
	var inner := []
	for i in 9:
		var v := lerpf(-1.0, 1.0, i / 8.0)
		var half := sqrt(maxf(1.0 - v * v, 0.02)) if oval else 1.0
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		for j in 9:
			var q := on(skin, deg + lerpf(-1.0, 1.0, j / 8.0) * half * w * 0.5 * per, y + v * h * 0.5, out)
			a.append(q.p)
			b.append((q.p as Vector3) - (q.n as Vector3) * (out + 0.004))
		outer.append(a)
		inner.append(b)
	s.sheet(outer, inner)


## patch: a flat piece sewn on. on (what: "jacket", "jsleeve_l", "sleeve_r", "leg_l", "cuff_l"), at [degrees, height], size [w, h], color, round
func wear_patch(o: Dictionary) -> void:
	var skin := str(o.get("on", "jacket"))
	if not skins.has(skin):
		return
	var sd := skin.right(1)
	if skin.begins_with("cuff"):
		bind("forearm_" + sd)
	elif skin.contains("sleeve"):
		bind_joint("arm_" + sd, "forearm_" + sd, elbow, 0.045 * hgt)
	elif skin.begins_with("leg"):
		bind_joint("leg_" + sd, "shin_" + sd, knee, 0.06 * hgt)
	else:
		bind("head" if skin == "head" else "torso")
	var at: Array = o.get("at", [0, 1.0])
	var sz: Array = o.get("size", [0.05, 0.03])
	pen(o.get("color", "patch"), 0.7, 0.0, 0.004)
	_patch(skin, float(at[0]), up(float(at[1])), float(sz[0]) * hgt, float(sz[1]) * hgt, o.get("round", false) == true, 0.007 * hgt)


## tufts: fur that sticks out of the head. locks, as those of hair: {from [degrees, height], to [x, y, z], size, bend, widths, tip}
func wear_tufts(o: Dictionary) -> void:
	for l: Dictionary in o.get("locks", []):
		_lock(l, o.get("color", "skin"))


## tail: a round tuft of fur. at (height), size
func wear_tail(o: Dictionary) -> void:
	var y := up(float(o.get("at", 0.76)))
	var r := float(o.get("size", 0.062)) * hgt
	var c: Vector3 = on("", 180, y).p + Vector3(0, 0, -r * 0.62)
	bind("torso")
	s.swing = func(p: Vector3) -> Vector2: return Vector2(0, clampf((c.z + r - p.z) / (r * 2.0), 0.0, 1.0) * 0.35)
	pen(o.get("color", "skin"))
	s.blob(c, Vector3(r, r * 0.96, r * 0.92), {"sides": 16, "rows": 9})
	for q: Array in [[-0.55, 0.60, 0.48], [0.62, 0.42, 0.44], [0.10, -0.72, 0.46]]:
		s.blob(c + Vector3(q[0], q[1], -0.10) * r, Vector3.ONE * r * float(q[2]), {"sides": 11, "rows": 6})
	var arc := func(p: Array) -> void:
		var pts := []
		var n := []
		for v: Vector2 in p:
			var d := Vector3(v.x, v.y, -sqrt(maxf(1.0 - v.length_squared(), 0.0))).normalized()
			pts.append(c + d * r * 0.985)
			n.append(d)
		s.stroke(pts, n, 0.008 * hgt)
	arc.call([Vector2(-0.30, 0.20), Vector2(-0.12, 0.02), Vector2(0.10, 0.08)])
	arc.call([Vector2(0.10, -0.24), Vector2(0.26, -0.36), Vector2(0.44, -0.26)])


## legs: bare legs, or stockings (color, top, bottom)
func wear_legs(o: Dictionary) -> void:
	for sd in [["r", -1.0], ["l", 1.0]]:
		bind_joint("leg_" + sd[0], "shin_" + sd[0], knee, 0.05 * hgt)
		pen(o.get("color", "skin"))
		var y0 := up(float(o.get("bottom", 0.10)))
		var y1 := up(float(o.get("top", 0.72)))
		var rings := []
		for i in 8:
			var y := lerpf(y0, y1, i / 7.0)
			var r := lerpf(0.043, 0.072, smoothstep(0.0, 1.0, inverse_lerp(ankle, crotch, y))) * (gi * 0.5 + hgt * 0.5) + float(o.get("out", 0.0))
			rings.append([y, r, r, leg_x * float(sd[1]), 0.0, 2.0])
		_loft_skin("leg_" + sd[0], rings, {"sides": 18})
	bind("torso")
	pen(o.get("color", "skin"))
	s.loft(_cut("body", crotch - 0.02 * hgt, waist, 0.0, 4), {"sub": 2, "dome": 0.3})


## skirt: color, top, hem (heights), flare, pleats, depth, legs (how much it follows them), sway,
## trim_color
func wear_skirt(o: Dictionary) -> void:
	var y1 := up(float(o.get("top", 0.82)))
	var y0 := up(float(o.get("hem", 0.46)))
	var fl := float(o.get("flare", 0.10)) * hgt
	bind_skirt(y1, y0, float(o.get("legs", 0.55)), float(o.get("sway", 0.6)))
	pen(o.get("color", "skirt"))
	var rings := []
	for i in 9:
		var t := i / 8.0                                            # 0 at the hem
		var y := lerpf(y0, y1, t)
		var r: Array = _ring("body", maxf(y, crotch + 0.03 * hgt)).duplicate()
		r[0] = y
		var o2 := 0.016 * hgt + fl * pow(1.0 - t, 0.85)
		r[1] += o2
		r[2] += o2 * 1.05
		rings.append(r)
	var pl := {"n": int(o.get("pleats", 9)), "depth": float(o.get("depth", 0.010)) * hgt, "from": 0.15}
	_loft_skin("skirt", rings, {"cap0": "flat", "cap1": "flat", "hem": 0.05, "sides": 54, "pleats": pl})
	if o.has("trim_color"):
		pen(o.trim_color)
		s.loft(_cut("skirt", y0 - 0.004 * hgt, y0 + 0.03 * hgt, 0.007 * hgt, 2), {"cap0": "flat", "cap1": "flat", "hem": 0.02, "sides": 54, "pleats": {"n": pl.n, "depth": pl.depth, "from": -1.0}})
	if o.get("folds", true) != false:
		for a: float in [-68.0, -26.0, 30.0, 74.0, 130.0, 180.0, 228.0]:
			line("skirt", [[a, y0 + 0.02 * hgt], [a * 0.985, lerpf(y0, y1, 0.42)]], 0.0085, Color(0, 0, 0, 0), true, pl.depth * 0.7)


## jacket: color, hem, out, flare, open ([[height, degrees from the middle]...]), sleeve,
## sleeve_width, sleeve_end, puff, collar ("fold", "stand", "fur", ""), collar_color, trim_color
## (edges and hem), lining_color, legs, sway
func wear_jacket(o: Dictionary) -> void:
	var c: Variant = o.get("color", "jacket")
	var hem := up(float(o.get("hem", 0.68)))
	var top := neck - 0.02 * hgt
	var out := float(o.get("out", 0.024)) * hgt
	var flare := float(o.get("flare", 0.02)) * hgt
	var open: Array = o.get("open", [[0.6, 26.0], [1.0, 15.0], [1.2, 24.0]])
	var fit := {}
	for k: String in ["shirt", "hips", "skirt"]:
		if skins.has(k):
			fit[k] = true
	var long := hem < crotch
	if long:
		bind_skirt(waist, hem, float(o.get("legs", 0.45)), float(o.get("sway", 0.7)))
	else:
		bind("torso")
	var th := 0.013 * hgt
	var rows := 14
	var cols := 38
	var outer := []
	var inner := []
	var rings := []
	for i in rows + 1:
		var t := float(i) / rows
		var y := lerpf(hem, top, t)
		var r := _ring("body", maxf(y, crotch + 0.02 * hgt)).duplicate()
		r[0] = y
		var o2 := out * (1.0 - 0.35 * smoothstep(0.8, 1.0, t)) + flare * pow(1.0 - t, 2.0)
		r[1] += o2
		r[2] += o2
		rings.append(r)
	skins["jacket"] = AmericanoSculpt.fill_rings(rings, 2)
	for i in rows + 1:
		var y := lerpf(hem, top, float(i) / rows)
		var gap := _curve(open, y)
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		for k in cols + 1:
			var deg := lerpf(gap, 360.0 - gap, float(k) / cols)
			var q := on("jacket", deg, y)
			a.append(q.p)
			b.append((q.p as Vector3) - (q.n as Vector3) * th)
		outer.append(a)
		inner.append(b)
	pen(c)
	s.sheet(outer, inner)
	if o.has("rib_color"):
		var rw := float(o.get("rib", 0.05)) * hgt
		var ro := []
		var ri := []
		for i in 5:
			var y := lerpf(hem - 0.012 * hgt, hem + rw, i / 4.0)
			var gap := _curve(open, y)
			var a := PackedVector3Array()
			var b := PackedVector3Array()
			for k in cols + 1:
				var q := on("jacket", lerpf(gap, 360.0 - gap, float(k) / cols), maxf(y, hem), (0.004 + 0.007 * sin(PI * i / 4.0)) * hgt)
				var p: Vector3 = q.p
				p.y = y
				a.append(p)
				b.append(p - (q.n as Vector3) * th * 1.6)
			ro.append(a)
			ri.append(b)
		pen(o.rib_color)
		s.sheet(ro, ri)
	if o.has("trim_color"):
		pen(o.trim_color, 0.8)
		for e in [0, cols]:
			var p := []
			var n := []
			for i in rows + 1:
				p.append((outer[i] as PackedVector3Array)[e])
				n.append(on("jacket", _curve(open, lerpf(hem, top, float(i) / rows)) * (1.0 if e == 0 else -1.0), lerpf(hem, top, float(i) / rows)).n)
			s.ribbon(p, n, 0.013 * hgt, 0.009 * hgt)
		var hp := []
		var hn := []
		for k in cols + 1:
			hp.append((outer[0] as PackedVector3Array)[k] + Vector3.UP * 0.012 * hgt)
			hn.append(on("jacket", lerpf(_curve(open, hem), 360.0 - _curve(open, hem), float(k) / cols), hem + 0.01).n)
		s.ribbon(hp, hn, 0.015 * hgt, 0.009 * hgt)
	var sl := sleeve_length(float(o.get("sleeve", 1.0)))
	if sl > 0.0:
		var end := lerpf(shoulder - 0.05 * hgt, wrist + 0.012 * hgt, sl)
		_sleeves("jsleeve", c, end, float(o.get("sleeve_width", 0.024)) * hgt, float(o.get("sleeve_end", 1.05)), float(o.get("puff", 0.0)))
		if o.has("cuff_color"):
			for sd in ["r", "l"]:
				bind(("forearm_" if sl > 0.62 else "arm_") + sd)
				pen(o.cuff_color, 1.0, 0.0, 0.006)
				s.loft(_cut("jsleeve_" + sd, end - 0.006 * hgt, end + float(o.get("cuff", 0.04)) * hgt, float(o.get("cuff_out", 0.008)) * hgt, 2), {"cap0": "flat", "cap1": "flat", "hem": 0.012, "sides": 22})
	bind("torso")
	wear_collar({"kind": o.get("collar", "fold"), "color": o.get("collar_color", c), "open": o.get("collar_open", _curve(open, top)), "size": o.get("collar_size", 1.0), "strings_color": o.get("strings_color", "")})
	if o.get("folds", true) != false:
		if long:
			bind_skirt(waist, hem, float(o.get("legs", 0.45)), float(o.get("sway", 0.7)))
		line("jacket", [[78, waist + 0.02 * hgt], [58, waist + 0.055 * hgt], [46, waist + 0.06 * hgt]], 0.0085)
		line("jacket", [[-74, waist + 0.05 * hgt], [-54, waist + 0.08 * hgt]], 0.0075)
		line("jacket", [[180, hem + 0.01 * hgt], [180, waist - 0.01 * hgt]], 0.007)


static func _curve(pts: Array, y: float) -> float:
	if y <= float(pts[0][0]):
		return pts[0][1]
	for i in pts.size() - 1:
		if y <= float(pts[i + 1][0]):
			return lerpf(pts[i][1], pts[i + 1][1], smoothstep(float(pts[i][0]), float(pts[i + 1][0]), y))
	return pts[-1][1]


## A hood that isn't up: a thick roll round the neck that meets in front, and what's left of it hanging behind.
func _hood(o: Dictionary, gap: float, k: float, base: float) -> void:
	var p := []
	var r := []
	for i in 19:
		var t := i / 18.0
		var a := deg_to_rad(lerpf(gap, 360.0 - gap, t))
		var front := maxf(cos(a), 0.0)
		p.append(Vector3(sin(a) * (0.134 - 0.016 * front) * k, base + (0.016 - 0.058 * front * front) * k, (cos(a) * (0.122 + 0.006 * front) - 0.012) * k))
		r.append([(0.054 - 0.012 * front) * k, (0.044 - 0.010 * front) * k])
	# what hangs down the back first, so the roll lies on it
	var low := base - 0.062 * k
	s.swing = func(q: Vector3) -> Vector2: return Vector2(0, clampf((base - q.y) / (0.16 * k), 0.0, 1.0) * 0.30)
	s.loft([[low - 0.120 * k, 0.034 * k, 0.026 * k, 0, -0.160 * k, 2.2], [low - 0.076 * k, 0.098 * k, 0.050 * k, 0, -0.166 * k, 2.3], [low - 0.016 * k, 0.138 * k, 0.066 * k, 0, -0.154 * k, 2.4], [low + 0.056 * k, 0.142 * k, 0.062 * k, 0, -0.126 * k, 2.3]], {"sides": 28, "sub": 5, "dome": 0.5})
	bind("torso")
	s.tube(p, r, {"sides": 16, "sub": 4, "up": Vector3.UP, "dome": 0.7})
	var strings: Variant = o.get("strings_color", "")
	if str(strings) != "":
		pen(strings, 0.8, 0.0, 0.004)
		for x: float in [-1.0, 1.0]:
			var a: Dictionary = on("", x * 20.0, base - 0.040 * k, 0.012 * k)
			var b: Dictionary = on("", x * 19.0, base - 0.100 * k, 0.012 * k)
			var c: Dictionary = on("", x * 19.0, base - (0.172 if x > 0.0 else 0.146) * k, 0.012 * k)
			s.tube([a.p, b.p, c.p], [0.0100 * k, 0.0105 * k, 0.0120 * k], {"sides": 9, "sub": 4, "dome": 0.5})


## collar: kind ("fold", "stand", "fur", "hood": down, round the neck), color, open (degrees), size, strings_color (a hood's)
func wear_collar(o: Dictionary) -> void:
	var kind := str(o.get("kind", "fold"))
	if kind == "":
		return
	var gap := float(o.get("open", 12.0))
	var k := float(o.get("size", 1.0)) * hgt
	bind("torso")
	pen(o.get("color", "shirt"))
	var base := neck - 0.028 * hgt
	if kind == "hood":
		_hood(o, gap, k, base)
		return
	if kind == "fur":
		var p := []
		var r := []
		for i in 13:
			var a := deg_to_rad(lerpf(gap, 360.0 - gap, i / 12.0))
			p.append(Vector3(sin(a) * 0.115 * sh, base - 0.012 * k - 0.055 * k * maxf(cos(a), 0.0), cos(a) * 0.100 * gi))
			r.append((0.040 + 0.007 * (i % 2)) * k)
		s.tube(p, r, {"sides": 12, "sub": 3})
		return
	var outer := []
	var inner := []
	# from the inside of the neck, up over the fold, and down onto the shoulders
	var prof: Array = [[0.074, 0.0], [0.080, 0.044], [0.088, 0.058], [0.108, 0.040], [0.142, -0.010]] if kind == "fold" else [[0.092, -0.024], [0.098, 0.010], [0.104, 0.044], [0.106, 0.058]]
	for i in prof.size():
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		for q in 27:
			var deg := lerpf(gap, 360.0 - gap, q / 26.0)
			var rad := deg_to_rad(deg)
			var front := maxf(cos(rad), 0.0)
			var point := exp(-pow((minf(deg, 360.0 - deg) - gap) / 16.0, 2.0)) if kind == "fold" and i == prof.size() - 1 else 0.0
			var r := float(prof[i][0]) * k + point * 0.018 * k
			var y := base + float(prof[i][1]) * k - front * 0.016 * k - point * 0.040 * k
			var p := Vector3(sin(rad) * r, y, cos(rad) * r * 0.94)
			a.append(p)
			b.append(p - Vector3(sin(rad), 0.5 if kind == "fold" and i > 1 else 0.0, cos(rad)) * 0.010 * k)
		outer.append(a)
		inner.append(b)
	s.sheet(outer, inner)


## belt: color, at (height), width, buckle_color ("" = none), out
func wear_belt(o: Dictionary) -> void:
	var y := up(float(o.get("at", 0.80)))
	var w := float(o.get("width", 0.05)) * hgt * 0.5
	var out := float(o.get("out", 0.009)) * hgt
	bind("torso")
	pen(o.get("color", "belt"), 1.0, 0.0, 0.006)
	var rings := []
	for q in [-w, w]:
		var side: Dictionary = on("", 90, y + q, out)
		var front: Dictionary = on("", 0, y + q, out)
		var back: Dictionary = on("", 180, y + q, out)
		rings.append([y + q, absf(side.p.x), (front.p.z - back.p.z) * 0.5, 0.0, (front.p.z + back.p.z) * 0.5, 2.4])
	_loft_skin("belt", rings, {"cap0": "flat", "cap1": "flat", "sides": 28})
	if str(o.get("buckle_color", "")) != "":
		var f := on("belt", 0, y, 0.004)
		pen(o.buckle_color, 0.8)
		s.block(f.p, Vector3(w * 1.35, w * 1.12, 0.010 * hgt))
		pen(o.get("color", "belt"), 0.0)
		s.block((f.p as Vector3) + Vector3(0, 0, 0.006 * hgt), Vector3(w * 0.80, w * 0.62, 0.008 * hgt))
		pen(o.buckle_color, 0.4)
		s.block((f.p as Vector3) + Vector3(w * 0.3, 0, 0.012 * hgt), Vector3(w * 0.62, w * 0.16, 0.006 * hgt))


## panel: a flat piece lying on the clothes (aprons, bibs, plates, patches). color, shape ([[height,
## half width in degrees]...] from the bottom up), turn (degrees round the body), out, thick,
## trim_color, sway
func wear_panel(o: Dictionary) -> void:
	var shape: Array = (o.get("shape", [[0.55, 40], [0.80, 45], [1.05, 26]]) as Array).map(func(q: Array) -> Array: return [up(float(q[0])), float(q[1])])
	var y0: float = shape[0][0]
	var y1: float = shape[-1][0]
	var turn := float(o.get("turn", 0.0))
	var th := float(o.get("thick", 0.010)) * hgt
	if y0 < crotch:
		bind_skirt(waist, y0, float(o.get("legs", 0.5)), float(o.get("sway", 0.6)))
	else:
		bind("torso")
	var outer := []
	var inner := []
	var rows := 14
	var edge := [[], []]
	for i in rows + 1:
		var y := lerpf(y0, y1, float(i) / rows)
		var hw := _curve_lin(shape, y)
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		for k in 15:
			var q := on("", turn + lerpf(hw, -hw, k / 14.0), y, float(o.get("out", 0.012)) * hgt)
			a.append(q.p)
			b.append((q.p as Vector3) - (q.n as Vector3) * th)
			if k == 0 or k == 14:
				edge[0 if k == 0 else 1].append([q.p, q.n])
		outer.append(a)
		inner.append(b)
	pen(o.get("color", "apron"), 1.0, 0.0, minf(0.008, float(o.get("thick", 0.010)) * 0.8))
	s.sheet(outer, inner)
	if o.has("trim_color"):
		pen(o.trim_color, 0.6)
		for e: Array in edge:
			s.ribbon(e.map(func(q: Array) -> Vector3: return q[0]), e.map(func(q: Array) -> Vector3: return q[1]), 0.010 * hgt, 0.007 * hgt)


static func _curve_lin(pts: Array, y: float) -> float:
	if y <= float(pts[0][0]):
		return pts[0][1]
	for i in pts.size() - 1:
		if y <= float(pts[i + 1][0]):
			return lerpf(pts[i][1], pts[i + 1][1], inverse_lerp(float(pts[i][0]), float(pts[i + 1][0]), y))
	return pts[-1][1]


## strap: color, path ([[degrees, height]...] over whatever is worn), width, closed
func wear_strap(o: Dictionary) -> void:
	var path: Array = o.get("path", [[-140, 1.150], [-90, 1.200], [-42, 1.140], [10, 0.99], [56, 0.84], [90, 0.79], [140, 0.85], [185, 1.02]])
	var closed: bool = o.get("closed", true) == true
	bind("torso")
	pen(o.get("color", "strap"), 1.0, 0.0, 0.008)
	var p := []
	var n := []
	var segs := path.size() if closed else path.size() - 1
	for i in segs:
		var a: Array = path[i]
		var b: Array = path[(i + 1) % path.size()]
		var bd := float(b[0])
		if closed and i == segs - 1:
			bd = float(b[0]) + 360.0 if float(a[0]) > float(b[0]) else float(b[0])
		for k in 7:
			var t := k / 7.0
			var q := on("", lerpf(a[0], bd, t), up(lerpf(a[1], b[1], t)), 0.004 * hgt)
			p.append(q.p)
			n.append(q.n)
	if not closed:
		var q := on("", path[-1][0], up(path[-1][1]), 0.004 * hgt)
		p.append(q.p)
		n.append(q.n)
	s.ribbon(p, n, float(o.get("width", 0.040)) * hgt * 0.5, 0.010 * hgt, closed)


## bag: color, flap_color, at [degrees, height], size [w, h, d], buckle_color
func wear_bag(o: Dictionary) -> void:
	var at: Array = o.get("at", [100, 0.74])
	var sz: Array = o.get("size", [0.20, 0.17, 0.085])
	bind("torso")
	s.swing = func(_p: Vector3) -> Vector2: return Vector2(0, 0.12)
	var q := on("", at[0], up(at[1]), float(sz[2]) * 0.45 * hgt)
	var turn := Basis(Vector3.UP, deg_to_rad(float(at[0])))
	var half := Vector3(sz[0], sz[1], sz[2]) * 0.5 * hgt
	pen(o.get("color", "bag"))
	s.block(q.p, half, turn, 5.0)
	pen(o.get("flap_color", o.get("color", "bag")))
	s.block((q.p as Vector3) + turn * Vector3(0, half.y * 0.42, half.z * 0.30), Vector3(half.x * 1.05, half.y * 0.66, half.z * 0.86), turn, 5.0)
	if str(o.get("buckle_color", "")) != "":
		pen(o.buckle_color, 0.6)
		s.block((q.p as Vector3) + turn * Vector3(0, -half.y * 0.18, half.z * 1.18), Vector3(half.x * 0.20, half.y * 0.17, 0.010 * hgt), turn)


## scarf: color, tail (length, 0 = none), size
func wear_scarf(o: Dictionary) -> void:
	var k := float(o.get("size", 1.0)) * hgt
	bind("torso")
	pen(o.get("color", "scarf"))
	var y := neck - 0.012 * hgt
	s.loft([[y - 0.045 * k, 0.108 * k, 0.100 * k, 0, 0.004], [y - 0.010 * k, 0.122 * k, 0.114 * k, 0, 0.006], [y + 0.032 * k, 0.090 * k, 0.086 * k, 0, 0.004]], {"sides": 24, "dome": 0.3})
	skins["scarf"] = AmericanoSculpt.fill_rings([[y - 0.045 * k, 0.108 * k, 0.100 * k, 0, 0.004], [y - 0.010 * k, 0.122 * k, 0.114 * k, 0, 0.006], [y + 0.032 * k, 0.090 * k, 0.086 * k, 0, 0.004]], 4)
	line("scarf", [[-70, y + 0.010 * k], [-20, y - 0.014 * k], [30, y - 0.004 * k]], 0.008)
	line("scarf", [[80, y - 0.018 * k], [40, y - 0.030 * k]], 0.007)
	skins.erase("scarf")
	var l := float(o.get("tail", 0.0)) * hgt
	if l > 0.0:
		var side := float(o.get("side", 1.0))
		var from := Vector3(0.050 * side * k, y - 0.020 * k, (0.100 if o.get("back", false) != true else -0.105) * k)
		var z := signf(from.z)
		s.swing = func(p: Vector3) -> Vector2: return Vector2(0, clampf((from.y - p.y) / maxf(l, 0.01), 0.0, 1.0) * 1.3)
		for t in 2:
			var dx := (0.012 + t * 0.040) * side * k
			var ll := l * (1.0 - t * 0.22)
			s.tube([from, from + Vector3(dx * 0.6, -ll * 0.35, z * 0.024 * k), from + Vector3(dx, -ll * 0.8, z * 0.020 * k), from + Vector3(dx * 1.1, -ll, z * 0.016 * k)],
				[[0.026 * k, 0.016 * k], [0.034 * k, 0.010 * k], [0.036 * k, 0.010 * k], [0.016 * k, 0.007 * k]], {"up": Vector3(0, 0, 1), "sides": 12})


## buttons: color, count, from, to (heights), turn (degrees), size
func wear_buttons(o: Dictionary) -> void:
	bind("torso")
	pen(o.get("color", "button"), 0.55, 0.0, 0.004)
	var n := int(o.get("count", 3))
	for i in n:
		var q := on("", float(o.get("turn", 0.0)), up(lerpf(float(o.get("from", 0.86)), float(o.get("to", 1.06)), float(i) / maxi(n - 1, 1))), 0.004 * hgt)
		var b := Basis.looking_at(-(q.n as Vector3), Vector3.UP)
		var r := float(o.get("size", 0.013)) * hgt
		s.blob(q.p, Vector3(r, r, r * 0.55), {"sides": 10, "rows": 6, "turn": b})


## badge: a small plate on the chest. color, at [degrees, height], size [w, h], line (ink writing),
## star (points, instead of a plate)
func wear_badge(o: Dictionary) -> void:
	var at: Array = o.get("at", [32, 1.05])
	var sz: Array = o.get("size", [0.055, 0.026])
	bind("torso")
	pen(o.get("color", "badge"), 0.6, 0.0, 0.005)
	var q := on("", at[0], up(at[1]), 0.004 * hgt)
	var b := Basis.looking_at(-(q.n as Vector3), Vector3.UP)
	if int(o.get("star", 0)) > 0:
		var n := int(o.star) * 2
		var mid := PackedVector3Array()
		var rim := PackedVector3Array()
		var mid2 := PackedVector3Array()
		var rim2 := PackedVector3Array()
		for i in n:
			var r := float(sz[0]) * hgt * (0.5 if i % 2 == 0 else 0.23)
			var a := TAU * i / n
			var p: Vector3 = (q.p as Vector3) + b * Vector3(sin(a) * r, cos(a) * r, 0)
			mid.append((q.p as Vector3) + (q.n as Vector3) * 0.014 * hgt)
			rim.append(p + (q.n as Vector3) * 0.007 * hgt)
			mid2.append((q.p as Vector3) - (q.n as Vector3) * 0.004)
			rim2.append(p - (q.n as Vector3) * 0.004)
		s.sheet([mid, rim], [mid2, rim2], true, {"pole": true})
		return
	s.block(q.p, Vector3(sz[0], sz[1], 0.014) * 0.5 * hgt, b, 5.0)
	if o.get("line", true) == true:
		var c: Vector3 = (q.p as Vector3) + (q.n as Vector3) * 0.007 * hgt
		s.stroke([c - b.x * float(sz[0]) * 0.28 * hgt, c, c + b.x * float(sz[0]) * 0.28 * hgt], [q.n, q.n, q.n], 0.006 * hgt)


## bow: color, at [degrees, height], size
func wear_bow(o: Dictionary) -> void:
	var at: Array = o.get("at", [180, 0.84])
	var k := float(o.get("size", 1.0)) * hgt
	bind("torso")
	pen(o.get("color", "bow"))
	var q := on("", at[0], up(at[1]), 0.012 * hgt)
	var t := Basis.looking_at(-(q.n as Vector3), Vector3.UP)
	s.swing = func(p: Vector3) -> Vector2: return Vector2(0, clampf(p.distance_to(q.p) * 3.0, 0.0, 0.8))
	for x: float in [-1.0, 1.0]:
		s.tube([q.p, (q.p as Vector3) + t * (Vector3(x * 0.060, 0.026, -0.012) * k), (q.p as Vector3) + t * (Vector3(x * 0.095, 0.004, -0.010) * k)],
			[[0.014 * k, 0.010 * k], [0.034 * k, 0.014 * k], [0.020 * k, 0.010 * k]], {"up": q.n})
		s.tube([q.p, (q.p as Vector3) + t * (Vector3(x * 0.024, -0.065, -0.010) * k), (q.p as Vector3) + t * (Vector3(x * 0.044, -0.135, -0.004) * k)],
			[[0.010 * k, 0.007 * k], [0.018 * k, 0.007 * k], [0.022 * k, 0.006 * k]], {"up": q.n})
	s.blob(q.p, Vector3(0.018, 0.018, 0.016) * k)


## tie: color, length (to this height), width
func wear_tie(o: Dictionary) -> void:
	bind("torso")
	pen(o.get("color", "tie"), 1.0, 0.0, 0.006)
	var y0 := up(float(o.get("to", 0.88)))
	var w := float(o.get("width", 0.030)) * hgt
	var p := []
	var r := []
	for i in 6:
		var t := i / 5.0
		p.append(on("", 0, lerpf(neck - 0.045 * hgt, y0, t), 0.008 * hgt).p)
		r.append([w * [0.55, 0.60, 0.80, 1.0, 1.12, 0.30][i], 0.007 * hgt])
	s.tube(p, r, {"up": Vector3(0, 0, 1), "sides": 12, "sub": 3})
	s.blob(on("", 0, neck - 0.040 * hgt, 0.008 * hgt).p, Vector3(0.021, 0.019, 0.015) * hgt)


## hat: kind ("cap", "brim", "paper", "beanie", "helmet"), color, band_color, brim_color, size, tilt
func wear_hat(o: Dictionary) -> void:
	var k := hs * hgt * float(o.get("size", 1.0))
	var c: Variant = o.get("color", "hat")
	bind("head")
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(float(o.get("tilt", -6.0)))) * Basis(Vector3.BACK, deg_to_rad(float(o.get("lean", 0.0))))
	s.xform = Transform3D(tilt, head_c)
	pen(c)
	match str(o.get("kind", "cap")):
		"cap", "beanie", "helmet":
			var kind := str(o.kind)
			var y := {"cap": 0.075, "beanie": 0.070, "helmet": 0.030}[kind] as float
			var rows := [[y, 0.245, 0.246, 0, -0.006, 2.2], [y + 0.07, 0.243, 0.244, 0, -0.008, 2.2], [y + 0.14, 0.198, 0.200, 0, -0.010, 2.1], [y + 0.185, 0.120, 0.122, 0, -0.012, 2.0], [y + 0.200, 0.05, 0.05, 0, -0.012, 2.0]]
			if kind == "helmet":
				rows = [[y, 0.258, 0.262, 0, -0.012, 2.2], [y + 0.09, 0.264, 0.268, 0, -0.012, 2.2], [y + 0.18, 0.215, 0.220, 0, -0.012, 2.1], [y + 0.235, 0.120, 0.125, 0, -0.012, 2.0], [y + 0.250, 0.05, 0.05, 0, -0.012, 2.0]]
			var sc := rows.map(func(r: Array) -> Array: return [r[0] * k, r[1] * k, r[2] * k, 0.0, r[4] * k, r[5]])
			s.loft(sc, {"cap0": "flat", "sides": 32, "dome": 0.3})
			skins["_hat"] = AmericanoSculpt.fill_rings(sc, 4)
			if kind == "cap":
				# the peak: a curved tongue out of the front
				pen(o.get("brim_color", c))
				var out := []
				var inn := []
				for i in 6:
					var t := i / 5.0
					var a := PackedVector3Array()
					var b := PackedVector3Array()
					for q in 13:
						var u := q / 12.0 * 2.0 - 1.0
						var ang := u * 1.05
						var reach := lerpf(0.232, 0.232 + 0.150 * sqrt(maxf(1.0 - u * u * 0.92, 0.0)), t)
						var p := Vector3(sin(ang) * lerpf(0.236, 0.200 + 0.02 * absf(u), t), y - 0.002 - 0.030 * u * u - 0.026 * t, 0.0)
						p.z = cos(ang) * reach
						a.append(p * k)
						b.append((p - Vector3(0, 0.014, 0)) * k)
					out.append(a)
					inn.append(b)
				s.sheet(out, inn)
				pen(o.get("band_color", c), 0.5)
				s.blob(Vector3(0, y + 0.200, -0.012) * k, Vector3(0.018, 0.012, 0.018) * k)
				for a: float in [35.0, 145.0, 215.0, 325.0]:
					line("_hat", [[a, y * k + 0.01], [a, (y + 0.13) * k], [a, (y + 0.18) * k]], 0.006)
			elif kind == "beanie":
				pen(o.get("band_color", c))
				s.loft([[(y - 0.012) * k, 0.252 * k, 0.253 * k, 0, -0.006 * k], [(y + 0.025) * k, 0.262 * k, 0.263 * k, 0, -0.006 * k], [(y + 0.060) * k, 0.254 * k, 0.255 * k, 0, -0.006 * k]], {"cap0": "flat", "cap1": "flat", "sides": 32})
			else:
				line("_hat", [[0, (y + 0.02) * k], [0, (y + 0.17) * k], [0, (y + 0.23) * k]], 0.010, pair(o.get("band_color", "#ffffff"))[0], false)
			skins.erase("_hat")
		"brim":
			var y := 0.095
			s.loft([[y * k, 0.232 * k, 0.236 * k, 0, 0, 2.2], [(y + 0.09) * k, 0.216 * k, 0.222 * k, 0, 0, 2.2], [(y + 0.165) * k, 0.186 * k, 0.196 * k, 0, 0, 2.3], [(y + 0.195) * k, 0.110 * k, 0.140 * k, 0, 0, 2.2]], {"cap0": "flat", "sides": 32, "dome": 0.12})
			var out := []
			var inn := []
			for i in 6:
				var t := i / 5.0
				var a := PackedVector3Array()
				var b := PackedVector3Array()
				for q in 40:
					var ang := TAU * q / 40.0
					var r := lerpf(0.222, float(o.get("brim", 0.365)), t)
					var p := Vector3(cos(ang) * r, y + 0.002 + t * t * (0.050 * pow(absf(cos(ang)), 1.5) * float(o.get("curl", 1.0)) - 0.020), sin(ang) * r * 1.04)
					a.append(p * k)
					b.append((p - Vector3(0, 0.014, 0)) * k)
				out.append(a)
				inn.append(b)
			pen(o.get("brim_color", c))
			s.sheet(out, inn, true)
			pen(o.get("band_color", "#2b2326"), 0.6)
			s.loft([[(y + 0.006) * k, 0.240 * k, 0.244 * k, 0, 0, 2.2], [(y + 0.046) * k, 0.234 * k, 0.239 * k, 0, 0, 2.2]], {"cap0": "flat", "cap1": "flat", "sides": 32})
		"pillbox":
			# a little drum of a hat with a braid round it, and a strap under the chin
			var y := float(o.get("at", 0.185))
			s.loft([[y * k, 0.150 * k, 0.150 * k, 0, 0, 2.0], [(y + 0.105) * k, 0.146 * k, 0.146 * k, 0, 0, 2.0]], {"cap0": "flat", "cap1": "round", "dome": 0.10, "sides": 28})
			pen(o.get("band_color", c), 0.6)
			for at: float in [0.0, 0.082]:
				s.loft([[(y + at) * k, 0.156 * k, 0.156 * k, 0, 0, 2.0], [(y + at + 0.024) * k, 0.155 * k, 0.155 * k, 0, 0, 2.0]], {"cap0": "flat", "cap1": "flat", "sides": 28})
			s.blob(Vector3(0, y + 0.122, 0) * k, Vector3(0.020, 0.013, 0.020) * k)
		"toque":
			# a cook's hat: a tall band, and all that air above it
			var y := float(o.get("at", 0.130))
			s.loft([[(y + 0.075) * k, 0.215 * k, 0.215 * k, 0, 0, 2.0], [(y + 0.135) * k, 0.268 * k, 0.262 * k, 0, 0, 2.0], [(y + 0.205) * k, 0.262 * k, 0.256 * k, 0.01 * k, 0, 2.0], [(y + 0.255) * k, 0.175 * k, 0.170 * k, 0.015 * k, 0, 2.0]],
				{"cap0": "flat", "cap1": "round", "dome": 0.25, "sides": 32})
			pen(o.get("band_color", c), 0.8)
			s.loft([[y * k, 0.226 * k, 0.232 * k, 0, 0, 2.1], [(y + 0.095) * k, 0.222 * k, 0.228 * k, 0, 0, 2.1]], {"cap0": "flat", "cap1": "flat", "sides": 32})
		"paper":
			# a soda jerk's folded paper hat, sat on top of the hair
			var y := float(o.get("at", 0.215))
			s.loft([[y * k, 0.088 * k, 0.168 * k, 0, 0, 2.6], [(y + 0.055) * k, 0.080 * k, 0.176 * k, 0, 0, 2.6], [(y + 0.105) * k, 0.020 * k, 0.172 * k, 0, 0, 2.4]], {"cap0": "flat", "cap1": "round", "dome": 0.1, "sides": 28})
			pen(o.get("band_color", c), 0.6)
			s.loft([[(y - 0.004) * k, 0.095 * k, 0.176 * k, 0, 0, 2.6], [(y + 0.040) * k, 0.093 * k, 0.183 * k, 0, 0, 2.6]], {"cap0": "flat", "cap1": "flat", "sides": 28})
	s.xform = Transform3D.IDENTITY


## horns: color, at [degrees, height on the head], length, width, out (how far they lean apart), front (forwards), curve (inwards at the tip)
func wear_horns(o: Dictionary) -> void:
	var k := hs * hgt
	bind("head")
	var at: Array = o.get("at", [38, 0.140])
	var l := float(o.get("length", 0.24))
	var w := float(o.get("width", 0.050))
	for x: float in [-1.0, 1.0]:
		var q := on("head", x * float(at[0]), head_c.y + float(at[1]) * k)
		var root: Vector3 = q.p
		var dir := Vector3(x * float(o.get("out", 0.22)), 1.0, float(o.get("front", 0.0))).normalized()
		var bend := Vector3(-x * float(o.get("curve", 0.03)), 0, 0) * k
		var side := dir.cross(q.n).normalized()
		# the seam where it stands on the skull, in ink: its outline would drown there
		var seam := []
		var seam_n := []
		for i in 24:
			var a := TAU * i / 24.0
			var p := root + (side * cos(a) + dir * sin(a) * 0.9) * w * 1.04 * k
			p = head_c + (p - head_c).normalized() * (root - head_c).length()
			var on_it := on("head", rad_to_deg(atan2(p.x, p.z - head_c.z)), p.y)
			seam.append((on_it.p as Vector3) if p.y < head_c.y + 0.19 * k else p)
			seam_n.append(on_it.n)
		s.cord(seam, seam_n, 0.0068 * k, true)
		pen(o.get("color", "horn"))
		s.tube([root - (q.n as Vector3) * 0.055 * k, root + dir * l * 0.18 * k, root + dir * l * 0.58 * k + bend * 0.2, root + dir * l * k + bend],
			[w * k, w * 0.96 * k, w * 0.55 * k, w * 0.09 * k], {"sides": 24, "sub": 6, "dome": 0.6})


## tusks: two teeth that stand up from the lower lip. color, apart (from the middle), size, y (above the mouth)
func wear_tusks(o: Dictionary) -> void:
	var k := hs * hgt
	var f: Dictionary = recipe.get("face", {})
	var size := float(o.get("size", 1.0))
	bind("head")
	for x: float in [-1.0, 1.0]:
		var y := float(f.get("mouth_y", FACE.mouth_y)) + float(o.get("y", 0.0))
		var deg := x * rad_to_deg(asin(clampf(float(o.get("apart", 0.060)) / 0.215, -1.0, 1.0)))
		pen(o.get("color", "#f7f1e6"), 1.0, 0.0, 0.006)
		var a := on("head", deg, head_c.y + (y - 0.004) * k, 0.002 * k)
		var b := on("head", deg, head_c.y + (y + 0.034 * size) * k, 0.010 * k)
		s.tube([a.p, (a.p as Vector3).lerp(b.p, 0.5) + (a.n as Vector3) * 0.004 * k, b.p], [[0.0165 * size * k, 0.012 * k], [0.0130 * size * k, 0.010 * k], [0.0035 * k, 0.0035 * k]], {"sides": 14, "sub": 4, "up": a.n, "dome": 0.5})


## strays: a few last hairs, one stroke of ink each. hairs [[degrees, height on the head, length, lean], ...], width
func wear_strays(o: Dictionary) -> void:
	var k := hs * hgt
	bind("head")
	for h: Array in o.get("hairs", []):
		var y := head_c.y + float(h[1]) * k
		var a: Vector3 = on("head", float(h[0]), y).p
		var out := (a - head_c).normalized()
		var side := Vector3(float(h[3]), 0, 0)
		s.paint(s.ink_color, s.ink_color)
		s.ink = 0.0
		var l := float(h[2]) * k
		s.tube([a - out * 0.01 * k, a + out * l * 0.55 + side * l * 0.15, a + out * l * 0.9 + side * l], [0.0058 * k, 0.0052 * k, 0.0030 * k], {"sides": 7, "sub": 5})


## glasses: kind ("round", "square", "goggles", "shades"), color, lens_color, up (metres above the eyes), out, size [half width, half height] of square ones
func wear_glasses(o: Dictionary) -> void:
	var k := hs * hgt
	var f: Dictionary = recipe.get("face", {})
	var kind := str(o.get("kind", "round"))
	bind("head")
	var y := head_c.y + (float(f.get("eye_y", FACE.eye_y)) + float(o.get("up", 0.0))) * k
	var ex := float(f.get("eye_x", FACE.eye_x))
	var r := {"round": 0.056, "goggles": 0.070, "shades": 0.060, "square": 0.060}[kind] as float
	var skin := "hair" if skins.has("hair") and float(o.get("up", 0.0)) > 0.10 else "head"
	for x: float in [-1.0, 1.0]:
		var q := on(skin, x * rad_to_deg(asin(clampf(ex / 0.215, -1.0, 1.0))), y, ((0.012 if kind != "goggles" else 0.030) + float(o.get("out", 0.0))) * k)
		var b := Basis.looking_at(-((q.n as Vector3) * 0.7 + Vector3(0, 0, 0.3)), Vector3.UP)
		if kind == "shades":
			pen(o.get("lens_color", "#2a2630"), 0.7)
			s.block(q.p, Vector3(0.062, 0.040, 0.012) * k, b, 3.6)
			pen("#8a8698", 0.0)
			s.block((q.p as Vector3) + b * (Vector3(-0.020, 0.014, 0.0) * k) + (q.n as Vector3) * 0.010 * k, Vector3(0.022, 0.006, 0.005) * k, b * Basis(Vector3.BACK, 0.35), 3.0)
			continue
		if kind == "goggles":
			pen(o.get("color", "frame"))
			s.xform = Transform3D(b * Basis(Vector3.RIGHT, PI / 2.0), q.p)
			s.loft([[-0.030 * k, r * 1.04 * k, r * 0.94 * k], [0.022 * k, r * 1.0 * k, r * 0.90 * k]], {"cap0": "flat", "cap1": "flat", "sides": 22})
			pen(o.get("lens_color", "#8fd0d8"), 0.4)
			s.loft([[0.014 * k, r * 0.76 * k, r * 0.68 * k], [0.027 * k, r * 0.72 * k, r * 0.64 * k]], {"cap0": "flat", "cap1": "round", "dome": 0.12, "sides": 22})
			s.xform = Transform3D.IDENTITY
			continue
		if kind == "square":                   # a heavy bar along the top, a thin wire round the rest
			var sz: Array = o.get("size", [0.066, 0.052])
			var place := func(u: float, v: float) -> Vector3: return (q.p as Vector3) + b * (Vector3(u * float(sz[0]), v * float(sz[1]), 0) * k)
			pen(o.get("color", "frame"), 0.6)
			s.tube([place.call(-1.0, 0.98), place.call(-1.04, 0.2), place.call(-0.94, -0.74), place.call(-0.62, -1.0), place.call(0.62, -1.0), place.call(0.94, -0.74), place.call(1.04, 0.2), place.call(1.0, 0.98)],
				0.0052 * k, {"sides": 8, "sub": 4})
			s.tube([place.call(-1.10, 0.92), place.call(-0.6, 1.0), place.call(0.6, 1.0), place.call(1.10, 0.92)], [[0.0150 * k, 0.0100 * k], [0.0165 * k, 0.0110 * k], [0.0165 * k, 0.0110 * k], [0.0150 * k, 0.0100 * k]],
				{"sides": 14, "sub": 4, "up": q.n, "dome": 0.3})
			continue
		pen(o.get("color", "frame"), 0.35)
		var ring := []
		for i in 21:
			var a := TAU * i / 20.0
			ring.append((q.p as Vector3) + b * (Vector3(cos(a) * r, sin(a) * r, 0) * k))
		s.tube(ring, 0.0065 * k, {"sides": 7, "sub": 1, "cap0": "none", "cap1": "none"})
	pen(o.get("color", "frame"), 0.35)
	var l: Vector3 = on(skin, -12, y, 0.018 * k).p
	var m: Vector3 = on(skin, 12, y, 0.018 * k).p
	if kind == "square":
		var sz: Array = o.get("size", [0.066, 0.052])
		var high := y + float(sz[1]) * 0.78 * k
		var to_nose := rad_to_deg(asin(clampf((ex - float(sz[0]) * 0.92) / 0.215, -1.0, 1.0)))
		pen(o.get("color", "frame"), 0.6)
		var far := (0.016 + float(o.get("out", 0.0))) * k
		s.tube([on(skin, -to_nose - 3.0, high, far).p, (on(skin, 0, high, far).p as Vector3) + Vector3(0, 0.010 * k, 0), on(skin, to_nose + 3.0, high, far).p], [[0.0130 * k, 0.0090 * k], [0.0095 * k, 0.0080 * k], [0.0130 * k, 0.0090 * k]],
			{"sides": 10, "up": Vector3(0, 0, 1)})
		for x: float in [-1.0, 1.0]:
			var from := rad_to_deg(asin(clampf((ex + float(sz[0]) * 0.92) / 0.222, -1.0, 1.0)))
			var p := []
			for i in 5:
				p.append(on("head", x * lerpf(from, 96.0, i / 4.0), lerpf(high, y + 0.006 * k, i / 4.0), lerpf(far, 0.012 * k, i / 4.0)).p)
			s.tube(p, [[0.0125 * k, 0.0070 * k], [0.0100 * k, 0.0060 * k], [0.0085 * k, 0.0060 * k], [0.0080 * k, 0.0060 * k], [0.0080 * k, 0.0060 * k]], {"sides": 9, "up": Vector3.RIGHT})
	elif kind != "goggles":
		s.tube([l, (l + m) * 0.5 + Vector3(0, 0.006, 0.004) * k, m], 0.0065 * k, {"sides": 7})
		for x: float in [-1.0, 1.0]:
			var p := []
			for a: float in [46.0, 62.0, 78.0, 92.0]:
				p.append(on("head", x * a, y, 0.014 * k).p)
			s.tube(p, 0.0065 * k, {"sides": 7})
	else:
		var p := []
		var n := []
		for i in 30:
			var q := on(skin, i * 12.0, y, (0.004 + float(o.get("out", 0.0)) * 0.6) * k)
			p.append(q.p)
			n.append(q.n)
		pen(o.get("strap_color", o.get("color", "frame")))
		s.ribbon(p, n, 0.018 * k, 0.010 * k, true)


## moustache: color, size
func wear_moustache(o: Dictionary) -> void:
	var k := hs * hgt * float(o.get("size", 1.0))
	bind("head")
	pen(o.get("color", "hair"), 0.8, 0.0, 0.007 * hs * float(o.get("size", 1.0)))
	var my := head_c.y + (FACE.mouth_y + 0.026) * hs * hgt
	var wide := float(o.get("size", 1.0)) / 1.25
	var p := []
	var r := []
	for q: Array in [[-20.5, -0.025, 0.006, 0.003, 0.004], [-13.0, -0.002, 0.013, 0.016, 0.014], [-6.0, 0.007, 0.013, 0.019, 0.017], [0.0, 0.002, 0.010, 0.0135, 0.014],
			[6.0, 0.007, 0.013, 0.019, 0.017], [13.0, -0.002, 0.013, 0.016, 0.014], [20.5, -0.025, 0.006, 0.003, 0.004]]:
		p.append(on("head", float(q[0]) * wide, my + float(q[1]) * k, float(q[2]) * k).p)
		r.append([float(q[3]) * k, float(q[4]) * k])
	s.tube(p, r, {"sides": 18, "sub": 6, "up": Vector3(0, 0, 1)})


## beard: color, length
func wear_beard(o: Dictionary) -> void:
	var k := hs * hgt
	bind("head")
	pen(o.get("color", "hair"), 1.0, 0.0, 0.010 * hs)
	var outer := []
	var inner := []
	var l := float(o.get("length", 0.05))
	for i in 7:
		var t := i / 6.0
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		for q in 21:
			var deg := lerpf(-86.0, 86.0, q / 20.0)
			var u := absf(deg) / 86.0
			var y := head_c.y + lerpf(lerpf(-0.150, -0.030, smoothstep(0.25, 1.0, u)), -0.215 - l * (1.0 - u * u), t) * k
			var p := on("head", deg, maxf(y, head_c.y - 0.190 * k), lerpf(0.004, 0.026, t) * k)
			var v: Vector3 = p.p
			v.y = y
			a.append(v)
			b.append(v - (p.n as Vector3) * 0.022 * k)
		outer.append(a)
		inner.append(b)
	s.sheet(outer, inner)


## raw: anything else, straight from the kit. bone, color, loft / tube / blob with body-space numbers
func wear_raw(o: Dictionary) -> void:
	bind(str(o.get("bone", "torso")))
	pen(o.get("color", "skin"), float(o.get("ink", 1.0)), float(o.get("glow", 0.0)))
	if o.has("loft"):
		s.loft(o.loft, o.get("opts", {}))
	if o.has("tube"):
		s.tube((o.tube as Array).map(func(p: Array) -> Vector3: return Vector3(p[0], p[1], p[2])), o.get("radius", 0.02), o.get("opts", {}))
	if o.has("blob"):
		var a: Array = o.blob
		s.blob(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), o.get("opts", {}))


## line: ink drawn on whatever is worn. path [[degrees, height]...], width, color
func wear_line(o: Dictionary) -> void:
	bind("torso")
	line(str(o.get("on", "")), (o.path as Array).map(func(p: Array) -> Array: return [float(p[0]), up(float(p[1]))]), float(o.get("width", 0.008)),
		pair(o.color)[0] if o.has("color") else Color(0, 0, 0, 0), o.get("taper", true) == true, 0.002)


# ================================================================== hair

## One volume with a hand-drawn lower edge. "edge" goes round the head as [degrees, height] and
## alternates points and notches: that zigzag IS the haircut. "locks" are loose chunks: {from
## [degrees, height], to [x, y, z] (metres from the root), size [width, thickness], bend [x, y, z],
## color, sway}.
## Hair is one thick sheet with an uneven edge. Where it lies on the skull it rolls down to the skin,
## so there's no step to look under from any side, and a cord of ink is laid along the whole edge: the
## outline of the sheet itself would sink into the head there and come out in pieces.
func _hair(h: Dictionary) -> void:
	var k := hs * hgt
	var c: Variant = h.get("color", "hair")
	bind("head")
	var vol := float(h.get("volume", 0.030)) * k
	var top := float(h.get("top", 0.030)) * k
	var rings := []
	for r: Array in head_rings():
		var rel: float = (r[0] - head_c.y) / k
		var q := r.duplicate()
		q[0] = r[0] + (top * smoothstep(-0.05, 0.2, rel))
		q[1] = r[1] + vol * (0.75 + 0.35 * smoothstep(0.0, 0.18, rel))
		q[2] = r[2] + vol * (0.85 + 0.35 * smoothstep(0.0, 0.18, rel))
		q[4] = r[4] - 0.010 * k
		rings.append(q)
	# below the jaw the hair hangs straight on
	var low: Array = rings[2].duplicate()
	low[0] = head_c.y - 0.62 * k
	low[1] *= float(h.get("hang", 0.92))
	low[2] *= float(h.get("hang", 0.92))
	rings[0] = low
	rings.remove_at(1)
	skins["hair"] = AmericanoSculpt.fill_rings(rings, 5)
	var crown: float = rings[-1][0] + 0.020 * k
	var edge: Array = h.get("edge", [[0, 0.06], [30, 0.10], [60, 0.0], [90, 0.02], [180, -0.17], [270, 0.02], [300, 0.0], [330, 0.10]])
	edge = edge.duplicate()
	edge.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var rim := _rim(edge)
	var angles: Array = rim.map(func(e: Array) -> float: return e[0])
	var long_from := float(h.get("sway_from", -0.02))
	var sway := float(h.get("sway", 0.8))
	s.swing = func(p: Vector3) -> Vector2: return Vector2(pow(clampf((long_from - (p.y - head_c.y) / k) / 0.45, 0.0, 1.0), 1.4) * sway, 0)
	var outer := []
	var inner := []
	var inks := []
	var cord := []
	var cord_n := []
	for i in HAIR_ROWS.size():
		var t: float = HAIR_ROWS[i]
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		var ink := PackedFloat32Array()
		for j in rim.size():
			var deg: float = rim[j][0]
			var y1 := head_c.y + float(rim[j][1]) * k
			var y := crown - (crown - y1) * (1.0 - cos(t * PI / 2.0) * (1.0 - t * 0.35)) if t < 1.0 else y1
			if i == 0:
				var pole := Vector3(0, crown, head_c.z - 0.010 * k)
				a.append(pole)
				b.append(pole - Vector3(0, 0.05 * k, 0))
				ink.append(1.0)
				continue
			var rel := (y - head_c.y) / k
			var q := on("hair", deg, y)
			# the dome closes over the top ring
			var over: float = clampf((y - float(rings[-1][0])) / maxf(crown - float(rings[-1][0]), 0.001), 0.0, 1.0)
			var ctr := Vector3(0, y, head_c.z - 0.010 * k)
			var p := ctr + ((q.p as Vector3) - ctr) * sqrt(maxf(1.0 - over * over, 0.0))
			p += (q.n as Vector3) * (float(rim[j][2]) * k * pow(t, 4.0))
			# rolling down to the skin over the last few centimetres, wherever there's skin to reach
			var near := _rim_distance(rim, j, rel) if t < 1.0 else 0.0
			var u := clampf(near / 0.042, 0.0, 1.0)
			var lift := sqrt(1.0 - (1.0 - u) * (1.0 - u))
			var hug := smoothstep(-0.19, -0.09, rel) * (1.0 - smoothstep(0.17, 0.24, rel))
			p = p.lerp(on("head", deg, y, 0.007 * k).p, hug * (1.0 - lift))
			a.append(p)
			# the inside: under the skin while there's skull behind it, further down a thin sheet
			var deep: Vector3 = on("head", deg, minf(y, head_c.y + 0.20 * k), -0.030 * k).p
			b.append((p - (q.n as Vector3) * lerpf(0.012, 0.024, u) * k).lerp(Vector3(deep.x, y, deep.z), smoothstep(0.55, 1.0, hug)))
			ink.append(smoothstep(0.0, 0.016, near))
			if t == 1.0:
				cord.append(p - (q.n as Vector3) * lerpf(0.006, 0.004, hug) * k)
				cord_n.append(q.n)
		outer.append(a)
		inner.append(b)
		inks.append(ink)
	pen(c)
	s.sheet(outer, inner, true, {"pole": true, "ink": inks})
	s.cord(cord, cord_n, 0.0074 * k, true)
	# ink running up from the deep notches, the way a brush would split the locks
	if h.get("lines", true) != false:
		for i in edge.size():
			var e: Array = edge[i]
			var a: Array = edge[(i - 1 + edge.size()) % edge.size()]
			var b: Array = edge[(i + 1) % edge.size()]
			var deep := minf(float(e[1]) - float(a[1]), float(e[1]) - float(b[1]))
			if deep < 0.034 or deep < maxf(float(e[1]) - float(a[1]), float(e[1]) - float(b[1])) * 0.3:
				continue               # a ripple in the edge, or the fringe stepping down to the sides
			var lean := 7.0 if i % 2 == 0 else -6.0
			var up_to := 1.0 - clampf(0.24 + deep * 1.6, 0.24, 0.52)
			var p := []
			var n := []
			for q in 13:
				var u := q / 12.0
				var at := _on_sheet(outer, angles, float(e[0]) + lean * u * u, lerpf(1.0, up_to, u))
				p.append((at.p as Vector3) + (at.n as Vector3) * 0.002 * k)
				n.append(at.n)
			s.stroke(p, n, 0.0140 * k, Color(0, 0, 0, 0), true, true)
	if h.has("streak_color"):
		var st: Array = h.get("streak", [-38, 0.02, 0.17])
		line("hair", [[st[0], head_c.y + float(st[1]) * k], [float(st[0]) * 0.75, head_c.y + (float(st[1]) + float(st[2])) * 0.5 * k], [float(st[0]) * 0.4, head_c.y + float(st[2]) * k]],
			float(h.get("streak_width", 0.045)), pair(h.streak_color)[0], true, 0.002)
	# rounded tufts, for curls and clouds of hair: [degrees, height, radius, how far out], or an egg
	# placed by hand: {at [x, y, z] from the middle of the head, size [x, y, z], turn [degrees], lines}: ink combed
	# across the front of it, each line a list of [x, y] from -1 to 1
	pen(c)
	s.swing = Callable()
	for p: Variant in h.get("puffs", []):
		if p is Dictionary:
			var at: Array = p.at
			var sz: Array = p.size
			var degrees: Array = p.get("turn", [0, 0, 0])
			var turn := Basis.from_euler(Vector3(degrees[0], degrees[1], degrees[2]) * (PI / 180.0))
			var mid := head_c + Vector3(at[0], at[1], at[2]) * k
			var half := Vector3(sz[0], sz[1], sz[2]) * k
			s.blob(mid, half, {"sides": 30, "rows": 14, "turn": turn})
			for l: Array in p.get("lines", []):
				var lp := []
				var ln := []
				for q in 13:
					var f := q / 12.0 * (l.size() - 1)
					var i := mini(int(f), l.size() - 2)
					var g := func(m: int) -> Vector2: return Vector2(l[clampi(m, 0, l.size() - 1)][0], l[clampi(m, 0, l.size() - 1)][1])
					var u: Vector2 = (g.call(i) as Vector2).cubic_interpolate(g.call(i + 1), g.call(i - 1), g.call(i + 2), f - i)
					var d := Vector3(u.x, u.y, sqrt(maxf(1.0 - u.length_squared(), 0.0)))
					lp.append(mid + turn * (d * half * 1.004))
					ln.append((turn * (d / half)).normalized())
				s.stroke(lp, ln, 0.0125 * k, Color(0, 0, 0, 0), true, true)
			continue
		var q := on("hair", p[0], head_c.y + float(p[1]) * k, float(p[3] if p.size() > 3 else 0.0) * k)
		var r := float(p[2]) * k
		s.blob(q.p, Vector3(r, r * 0.92, r), {"sides": 24, "rows": 10})
	for b: Dictionary in h.get("braids", []):
		_braid(b, c)
	for l: Dictionary in h.get("locks", []):
		_lock(l, c)


## Hair round a bald crown, and the beard it runs into: one ring from "from" (its upper edge, [[degrees, height]...] like "edge")
## down to "edge". Below the jaw it hangs free: "bulge" is how far the beard stands out, "taper" how much it closes in towards the tip.
## "locks" and "puffs" work as in any hair.
func _mane(h: Dictionary) -> void:
	var k := hs * hgt
	var c: Variant = h.get("color", "hair")
	bind("head")
	var vol := float(h.get("volume", 0.034)) * k
	var by := func(a: Array, b: Array) -> bool: return a[0] < b[0]
	var from: Array = (h.from as Array).duplicate()
	var edge: Array = (h.edge as Array).duplicate()
	from.sort_custom(by)
	edge.sort_custom(by)
	var angles: Array = range(0, 360, 5).map(func(d: int) -> float: return float(d))
	for e: Array in from + edge:
		angles = angles.filter(func(a: float) -> bool: return absf(a - float(e[0])) > 1.2)
		angles.append(float(e[0]))
	angles.sort()
	var bulge := float(h.get("bulge", 0.03)) * k
	var taper := float(h.get("taper", 0.25))
	var jaw := head_c.y - 0.140 * k
	var sway := float(h.get("sway", 0.6))
	s.swing = func(p: Vector3) -> Vector2: return Vector2(pow(clampf((jaw - p.y) / (0.45 * k), 0.0, 1.0), 1.3) * sway, 0)
	# where it lies for locks: the head with this much hair on it, hanging straight down from the jaw
	var rings := []
	for r: Array in head_rings(vol).filter(func(q: Array) -> bool: return float(q[0]) > jaw):
		rings.append(r)
	var low: Array = rings[0].duplicate()
	low[0] = head_c.y - 0.62 * k
	rings.push_front(low)
	skins["hair"] = AmericanoSculpt.fill_rings(rings, 4)
	const ROWS: Array[float] = [0.0, 0.03, 0.07, 0.12, 0.18, 0.26, 0.36, 0.48, 0.60, 0.71, 0.81, 0.89, 0.95, 1.0]
	var outer := []
	var inner := []
	var inks := []
	var cord := []
	var cord_n := []
	for i in ROWS.size():
		var t: float = ROWS[i]
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		var ink := PackedFloat32Array()
		for deg: float in angles:
			var y0 := head_c.y + float(_edge(from, deg)[0]) * k
			var e1 := _edge(edge, deg)
			var y := lerpf(y0, head_c.y + float(e1[0]) * k, t)
			var q := on("head", deg, maxf(y, jaw))
			var down := maxf(jaw - y, 0.0)
			var u := clampf((y0 - y) / (0.050 * k), 0.0, 1.0)
			var lift := sqrt(1.0 - (1.0 - u) * (1.0 - u))
			var flat := Vector3(q.n.x, 0, q.n.z).normalized()
			var p: Vector3 = (q.p as Vector3) + (q.n as Vector3).lerp(flat, clampf(down / (0.05 * k), 0.0, 1.0)) * vol * lift - (q.n as Vector3) * 0.004 * k * (1.0 - lift)
			p.y = y
			# below the jaw: out over the chest, then in towards the tip
			var far := clampf(down / (0.42 * k), 0.0, 1.0)
			p += flat * (bulge * sin(PI * minf(far * 1.15, 1.0)) + float(e1[1]) * k * pow(t, 4.0))
			p.x *= 1.0 - taper * far * far
			p.z -= taper * far * far * 0.18 * k * maxf(flat.z, 0.0)
			a.append(p)
			b.append(p - flat * lerpf(0.016, 0.040, lift) * k)
			ink.append(smoothstep(0.0, 0.020 * k, y0 - y))
			if i == 0:
				cord.append(p + (q.n as Vector3) * 0.004 * k)
				cord_n.append(q.n)
		outer.append(a)
		inner.append(b)
		inks.append(ink)
	pen(c)
	s.sheet(outer, inner, true, {"ink": inks})
	s.cord(cord, cord_n, 0.0072 * k, true)
	# ink running up from the notches, as in any other hair
	if h.get("lines", true) != false:
		for i in edge.size():
			var e: Array = edge[i]
			var deep := minf(float(e[1]) - float(edge[(i - 1 + edge.size()) % edge.size()][1]), float(e[1]) - float(edge[(i + 1) % edge.size()][1]))
			if deep < 0.030:
				continue
			var p := []
			var n := []
			for q in 13:
				var u := q / 12.0
				var at := _on_sheet(outer, angles, float(e[0]) + (6.0 if i % 2 == 0 else -5.0) * u * u, lerpf(1.0, 1.0 - clampf(0.20 + deep * 1.8, 0.2, 0.5), u), ROWS)
				p.append((at.p as Vector3) + (at.n as Vector3) * 0.002 * k)
				n.append(at.n)
			s.stroke(p, n, 0.0140 * k, Color(0, 0, 0, 0), true, true)
	for st: Dictionary in h.get("strokes", []):       # and wherever the recipe wants some: {path [[degrees, 0 (upper edge) to 1 (lower)]...], width}
		var p := []
		var n := []
		var path: Array = st.path
		for q in 13:
			var f := q / 12.0 * (path.size() - 1)
			var j := mini(int(f), path.size() - 2)
			var at := _on_sheet(outer, angles, lerpf(path[j][0], path[j + 1][0], f - j), lerpf(path[j][1], path[j + 1][1], f - j), ROWS)
			p.append((at.p as Vector3) + (at.n as Vector3) * 0.002 * k)
			n.append(at.n)
		s.stroke(p, n, float(st.get("width", 0.012)) * k)
	for l: Dictionary in h.get("locks", []):
		_lock(l, c)


## The edge of the hair as [degrees, height, flare] all the way round: every 5 degrees, closer
## together where it runs steeply down the side of the face.
static func _rim(edge: Array) -> Array:
	var angles: Array = range(0, 360, 5).map(func(d: int) -> float: return float(d))
	for e: Array in edge:
		angles = angles.filter(func(a: float) -> bool: return absf(a - float(e[0])) > 1.6)
		angles.append(float(e[0]))
	angles.sort()
	var out := []
	for i in angles.size():
		var a: float = angles[i]
		var b: float = angles[i + 1] if i + 1 < angles.size() else float(angles[0]) + 360.0
		var steps := clampi(ceili(Vector2((b - a) * RIM_DEG, float(_edge(edge, b)[0]) - float(_edge(edge, a)[0])).length() / 0.021), 1, 8)
		for q in steps:
			var d := lerpf(a, b, float(q) / steps)
			var e := _edge(edge, d)
			out.append([d, e[0], e[1]])
	return out


## How far a point in column `j`, `rel` above the middle of the head, is from the edge, over the skin.
static func _rim_distance(rim: Array, j: int, rel: float) -> float:
	var n := rim.size()
	var best := absf(rel - float(rim[j][1]))
	var at := Vector2(0, rel)
	for way: int in [-1, 1]:
		var from := Vector2(0, rim[j][1])
		for q in range(1, n / 2):
			var e: Array = rim[posmod(j + way * q, n)]
			var to := Vector2(wrapf(float(e[0]) - float(rim[j][0]), -180.0, 180.0) * RIM_DEG, e[1])
			best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, from, to)))
			if absf(to.x) > 0.045:
				break
			from = to
	return best


## A point on the hair as it was built, and which way it faces: an angle, and 0 (crown) to 1 (edge).
static func _on_sheet(rows: Array, angles: Array, deg: float, t: float, steps: Array = HAIR_ROWS) -> Dictionary:
	var n := angles.size()
	deg = fposmod(deg, 360.0)
	var j := n - 1
	for i in n:
		if float(angles[i]) > deg:
			j = i - 1
			break
	j = posmod(j, n)
	var j2 := (j + 1) % n
	var wide := fposmod(float(angles[j2]) - float(angles[j]), 360.0)
	var fx := clampf(fposmod(deg - float(angles[j]), 360.0) / maxf(wide, 0.001), 0.0, 1.0)
	var i0 := 1
	while i0 < rows.size() - 2 and float(steps[i0 + 1]) <= t:
		i0 += 1
	var fy := clampf(inverse_lerp(float(steps[i0]), float(steps[i0 + 1]), t), 0.0, 1.0)
	var a: Vector3 = rows[i0][j]
	var b: Vector3 = rows[i0][j2]
	var c: Vector3 = rows[i0 + 1][j]
	var d: Vector3 = rows[i0 + 1][j2]
	var p := a.lerp(b, fx).lerp(c.lerp(d, fx), fy)
	var nn := (b - a + d - c).cross(a - c + b - d).normalized()
	if nn.dot(Vector3(p.x, 0, p.z)) < 0.0:
		nn = -nn
	return {"p": p, "n": nn}


## Height and flare of the hair's edge at an angle: points stay fat, notches are cut sharp.
static func _edge(edge: Array, deg: float) -> Array:
	var n := edge.size()
	for i in n:
		var a: Array = edge[i]
		var b: Array = edge[(i + 1) % n]
		var d0 := float(a[0])
		var d1 := float(b[0]) + (360.0 if i == n - 1 else 0.0)
		var d := deg + (360.0 if deg < d0 and i == n - 1 else 0.0)
		if d >= d0 and d <= d1:
			var t := inverse_lerp(d0, d1, d) if d1 > d0 else 0.0
			var f := lerpf(float(a[2]) if a.size() > 2 else 0.012, float(b[2]) if b.size() > 2 else 0.012, t)
			# measured from the lower end, so the curve bulges out of the point
			if float(a[1]) <= float(b[1]):
				return [lerpf(a[1], b[1], pow(t, 1.5)), f]
			return [lerpf(b[1], a[1], pow(1.0 - t, 1.5)), f]
	return [float(edge[0][1]), 0.012]


func _lock(l: Dictionary, c: Variant) -> void:
	var k := hs * hgt
	var from: Array = l.get("from", [180, 0.0])
	var to: Array = l.get("to", [0, -0.2, -0.05])
	var sz: Array = l.get("size", [0.06, 0.035])
	var bend: Array = l.get("bend", [0, 0, 0])
	var lies := skins.has("hair")
	var q := on("hair" if lies else "head", from[0], head_c.y + float(from[1]) * k, -0.034 * k if lies else -0.012 * k)
	var a: Vector3 = q.p
	var b := a + Vector3(to[0], to[1], to[2]) * k
	var mid := (a + b) * 0.5 + Vector3(bend[0], bend[1], bend[2]) * k
	var reach := a.distance_to(b)
	var sway := float(l.get("sway", 1.0))
	bind("head")
	s.swing = func(p: Vector3) -> Vector2: return Vector2(pow(clampf(p.distance_to(a) / maxf(reach, 0.01), 0.0, 1.0), 1.5) * sway * clampf(reach / 0.25, 0.15, 1.6), 0)
	pen(l.get("color", c), 1.0, 0.0, float(sz[1]) * 0.35)
	var w := float(sz[0]) * k
	var t := float(sz[1]) * k
	var tip := float(l.get("tip", 0.12))
	var wide: Array = l.get("widths", [0.72, 1.0, 0.86])          # at the root, a third and two thirds of the way
	s.tube([a, a.lerp(mid, 0.6), mid.lerp(b, 0.35), b], [[w * float(wide[0]), t * 0.9], [w * float(wide[1]), t], [w * float(wide[2]), t * 0.9], [w * tip, t * tip]], {"up": (Vector3(l.up[0], l.up[1], l.up[2]) if l.up is Array else l.up) if l.has("up") else q.n, "sides": 24 if w > 0.045 else 16, "sub": 5 if w > 0.045 else 4, "dome": 0.5})


## How big the hands of a body in the table are, beside those of somebody ordinary (1).
static func hand_of(id: String) -> float:
	var b: Dictionary = Registry.body(id).get("build", {})
	return float(b.get("hands", 1.0)) * float(b.get("height", 1.0))


## The two forearms as plain meshes turning at the elbow, for the first-person view: fore_ is the arm
## without its hand, down to wrist_; hand_color and hand_size are for sculpting a new one.
static func arm_parts(id: String) -> Dictionary:
	var key := id + ":arms"
	if not _cache.has(key):
		var b := AmericanoBody.new()
		b.hands_apart = true
		b.sculpt(Registry.body(id))
		var glove: Dictionary = {}
		for w: Array in b.recipe.get("wear", []):
			if str(w[0]) == "gloves" and w.size() > 1:
				glove = w[1]
		var out := {"half_gloves": glove.has("tips_color"), "hem_color": b.pair(glove.get("hem_color", glove.get("color", "skin"))), "hand_color": b.pair(glove.get("color", "skin")), "tip_color": b.pair(glove.get("tips_color", glove.get("color", "skin"))), "hand_size": b.hands / 1.26 * float(glove.get("size", 1.0)), "ink_color": b.s.ink_color}
		for i in 2:
			var side: String = ["r", "l"][i]
			var piv: Vector3 = b.pivots["forearm_" + side]
			var fore := bone("forearm_" + side)
			out[side] = b.s.bone_mesh([fore, BONES.size() + i], piv)
			out["ink_" + side] = b.s.bone_mesh([fore, BONES.size() + i], piv, true)
			out["fore_" + side] = b.s.bone_mesh([fore], piv)
			out["fore_ink_" + side] = b.s.bone_mesh([fore], piv, true)
			out["wrist_" + side] = Vector3(0, b.wrist - b.elbow, 0)
			out["hand_" + side] = (b.sockets["hand_" + side].pos as Vector3) - piv
		_cache[key] = out
	return _cache[key]


## braid: {from [degrees, height], path [[x, y, z]...] from the root, size, beads, tie_color}. Fat
## beads leaning left and right in turn, so the ink between them draws the plait.
func _braid(b: Dictionary, c: Variant) -> void:
	var k := hs * hgt
	var q := on("hair", float(b.from[0]), head_c.y + float(b.from[1]) * k, -0.010 * k)
	var pts: Array[Vector3] = [q.p]
	var length := 0.0
	for p: Array in b.path:
		pts.append((q.p as Vector3) + Vector3(p[0], p[1], p[2]) * k)
		length += pts[-1].distance_to(pts[-2])
	var n := int(b.get("beads", 7))
	var size := float(b.get("size", 0.048)) * k
	var a: Vector3 = q.p
	bind("head")
	s.swing = func(p: Vector3) -> Vector2: return Vector2(pow(clampf(p.distance_to(a) / length, 0.0, 1.0), 1.5) * 1.2, 0)
	for i in n:
		var t := (i + 0.3) / n * (pts.size() - 1)
		var j := mini(int(t), pts.size() - 2)
		var at := pts[j].lerp(pts[j + 1], t - j)
		var r := size * lerpf(1.0, 0.68, float(i) / n)
		var lean := 0.55 if i % 2 == 0 else -0.55
		pen(c)
		s.blob(at + Vector3(signf(lean) * r * 0.20, 0, 0), Vector3(r, r * 0.86, r * 0.86), {"turn": Basis(Vector3.BACK, lean), "sides": 14})
	pen(b.get("tie_color", c))
	s.blob(pts[-1], Vector3(size * 0.50, size * 0.34, size * 0.50))
	pen(c)
	s.tube([pts[-1], pts[-1] + Vector3(0.006, -0.040, -0.008) * k, pts[-1] + Vector3(0.0, -0.095, 0.0) * k], [size * 0.42, size * 0.62, size * 0.10], {"sides": 12})
