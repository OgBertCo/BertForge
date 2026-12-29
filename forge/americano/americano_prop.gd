class_name AmericanoProp
extends RefCounted
## Props in the Chibi no Americano style, from recipes in the game's `sculpts` table (BERT-FORGE §9.7).
## A recipe is colours plus a list of parts, in metres, standing on y = 0 and facing +z:
##   {"colors": {"red": ["#d8413c", "#8f2738"], "lamp": ["#ffe9b0", "#e0b060", 1.0]}, "parts": [...]}
## A colour is a lit tone, a shade tone (left out: worked out) and how much it glows.
## Parts, the second item always being the colour:
##   ["box", c, [x, y, z], [half x, half y, half z], {yaw, pitch, roll, bevel}]
##   ["pillow", c, at, half, {yaw, pitch, roll, sq, sides, rows}]     a box gone soft; sq 2 = an egg. Fewer sides and rows for what there's a lot of
##   ["loft", c, [[y, rx, rz, cx, cz, squareness], ...], {at, yaw, pitch, roll, cap0, cap1, sides, ink}]
##   ["tube", c, [[x, y, z], ...], radius or [radius, ...], {cap0, cap1, ink}]
##   ["line", c, [[x, y, z], ...], [normal], width]           a drawn line; c "" = ink
##   ["text", c, "WORDS", [x, y, z], height, {yaw, pitch, outline}]
##   ["row", count, [step x, y, z], [part, part, ...]]        the same parts, several times over
## Any options dictionary can hold "ink": how thick that part's outline is (1 = normal, 0 = none).
## A gun is a sculpt called "gun_" + the weapon's model name, barrel towards +z with the grip at the
## origin; it adds "muzzle": [x, y, z] and "sight": the height the eye looks along when aiming.
## "support" says how the left hand takes hold of it, and "grip" the right one if it isn't a pistol grip:
##   {"kind": "under", "at": [x, y, z], "half": [half x, half y, half z]}    a fore-end, from below
##   "post" and "grip" an upright handle, "cup" round the other hand, "bar" a round handle (AmericanoHands)

const KINDS := ["box", "pillow", "loft", "tube", "line", "text", "row"]

static var _cache := {}


static func has(id: String) -> bool:
	return Registry.sculpts.has(id)


static func clear_cache() -> void:
	_cache.clear()


static func make(id: String, recipe := {}) -> MeshInstance3D:
	var r: Dictionary = recipe if not recipe.is_empty() else Registry.sculpt(id)
	var built: Dictionary = _cache.get(id, {}) if recipe.is_empty() else {}
	if built.is_empty():
		var s := AmericanoSculpt.new()
		var words := []
		_parts(s, r, r.get("parts", []), Vector3.ZERO, words)
		built = {"mesh": s.mesh(false), "ink": s.ink_mesh(false), "words": words, "triangles": s.triangle_count()}
		if recipe.is_empty():
			_cache[id] = built
	var mi := MeshInstance3D.new()
	mi.mesh = built.mesh
	mi.set_meta("recipe", r)
	mi.material_override = _material()
	var ink := MeshInstance3D.new()
	ink.name = "Ink"
	ink.mesh = built.ink
	ink.material_override = AmericanoCharacter.ink_material(float(r.get("ink_width", 1.0)))
	ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(ink)
	for w: Dictionary in built.words:
		var l := Label3D.new()
		l.text = w.text
		l.font_size = 96
		l.pixel_size = float(w.size) / 96.0
		l.outline_size = int(float(w.outline) * 96.0)
		l.modulate = w.color
		l.outline_modulate = AmericanoSculpt.new().ink_color
		l.position = w.at
		l.rotation_degrees = Vector3(w.pitch, w.yaw, 0)
		l.double_sided = false
		mi.add_child(l)
	return mi


static func _material() -> ShaderMaterial:
	if not _cache.has("*"):
		var m := ShaderMaterial.new()
		m.shader = preload("res://forge/shaders/americano.gdshader")
		_cache["*"] = m
	return _cache["*"]


static func _tones(r: Dictionary, c: String) -> Array:
	var v: Variant = r.get("colors", {}).get(c, c if c.begins_with("#") else "#ff00ff")
	if v is Array:
		var lit := Color(v[0])
		return [lit, Color(v[1]) if v.size() > 1 else AmericanoSculpt.auto_shade(lit), float(v[2]) if v.size() > 2 else 0.0]
	return [Color(v), AmericanoSculpt.auto_shade(Color(v)), 0.0]


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func _turn(o: Dictionary) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(float(o.get("pitch", 0.0))), deg_to_rad(float(o.get("yaw", 0.0))), deg_to_rad(float(o.get("roll", 0.0)))))


static func _parts(s: AmericanoSculpt, r: Dictionary, parts: Array, off: Vector3, words: Array) -> void:
	for p: Array in parts:
		if p[0] == "row":
			for i in int(p[1]):
				_parts(s, r, p[3], off + _v(p[2]) * i, words)
			continue
		var o: Dictionary = p[-1] if p[-1] is Dictionary else {}
		var c: String = p[1]
		var tones := _tones(r, c) if c != "" else [s.ink_color, s.ink_color, 0.0]
		s.paint(tones[0], tones[1], tones[2])
		s.ink = float(o.get("ink", 1.0))
		s.xform = Transform3D(Basis(), off)
		match p[0]:
			"box":
				s.box(_v(p[2]), _v(p[3]), float(o.get("bevel", 0.02)), _turn(o))
			"pillow":
				s.blob(_v(p[2]), _v(p[3]), {"sq": float(o.get("sq", 4.0)), "sides": int(o.get("sides", 18)), "rows": int(o.get("rows", 10)), "turn": _turn(o)})
			"loft":
				s.xform = Transform3D(_turn(o), off + _v(o.get("at", [0, 0, 0])))
				s.loft(p[2], o)
			"tube":
				var path := []
				for q: Array in p[2]:
					path.append(_v(q))
				s.tube(path, p[3], o)
			"line":
				var pts := []
				var nn := []
				for q: Array in p[2]:
					pts.append(_v(q))
					nn.append(_v(p[3]).normalized())
				s.stroke(pts, nn, float(p[4]), Color(0, 0, 0, 0) if c == "" else tones[0], c == "")
			"text":
				words.append({"text": p[2], "at": off + _v(p[3]), "size": float(p[4]), "color": tones[0],
					"yaw": float(o.get("yaw", 0.0)), "pitch": float(o.get("pitch", 0.0)), "outline": float(o.get("outline", 0.16))})


## What's wrong with a recipe, for the test suite: [] when it's fine.
static func problems(r: Dictionary) -> Array:
	var out := []
	if not r.get("parts", null) is Array or r.parts.is_empty():
		return ["no parts"]
	_check(r, r.parts, out)
	for k: String in ["grip", "support"]:
		if r.has(k):
			var wrong := AmericanoHands.problem(r[k])
			if wrong != "":
				out.append("%s: %s" % [k, wrong])
	return out


static func _check(r: Dictionary, parts: Array, out: Array) -> void:
	for p: Variant in parts:
		if not p is Array or p.size() < 4 or not KINDS.has(p[0]):
			out.append("not a part: %s" % str(p).left(60))
		elif p[0] == "row":
			_check(r, p[3], out)
		elif p[1] != "" and not r.get("colors", {}).has(p[1]) and not Color.html_is_valid(p[1]):
			out.append("%s: no colour called '%s'" % [p[0], p[1]])
