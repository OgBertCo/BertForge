class_name Blood
extends RefCounted
## Blood that stays (BERT-FORGE §6.9): splats on the walls and floor round whoever got hit, drops
## where the spray lands, and a pool that spreads under the body. The player can switch it off
## (Game.settings.blood) and a game can leave it out altogether (BLOOD = false in the manifest).
##
##   hit(victim, info, amount, heavy, color)   everything one hit does: call it from take_damage()
##   fallen(ragdoll, color)                    a body that has just dropped: it bleeds out, and
##                                             bleeds a few more times if somebody hits it again
##   corpse_hit(collider, point, dir, style)   that hit. True if the collider was a body
##   splatter / spray / pool                   the parts, for scripted scenes
##
## It is drawn in the level's own style: square pixels in voxel levels, ink and flat colour in Chibi no
## Americano ones. The splats are grey sheets (forge/tools/gen_blood.gd) tinted with whatever colour
## the victim bleeds. Decals need the Forward+ or Mobile renderer.

const KINDS := ["spray", "wall", "arc", "pellet", "drop", "pool"]
const VARIANTS := 4
const RED := Color(0.50, 0.02, 0.045)
const DRAWN_RED := Color(0.66, 0.05, 0.085)     # flat colour has no shine to lift it, so it starts brighter
const COOLANT := Color(0.05, 0.42, 0.40)

const MAX := 2400                    # splats in a level; past that the oldest small ones go
const CELL := 0.5
const CELL_MAX := 5                  # in one spot of CELL metres: any more wouldn't show
const CORPSE_BLEEDS := 3

static var _tex := {}                # "drawn" / "pixel" -> {kind: [Texture2D]}
static var _orm: Texture2D
static var _live: Array = []         # Decals, some possibly freed with an old level
static var _grid := {}               # Vector3i -> how many are there
static var _world_id := 0


static func on() -> bool:
	return Registry.blood and Game.settings.get("blood", true) == true


## The game's setting changed: with it off, what is there goes too.
static func set_on(yes: bool) -> void:
	Game.settings["blood"] = yes
	if not yes:
		clear()


static func clear() -> void:
	for d: Variant in _live:
		if is_instance_valid(d):
			(d as Node).queue_free()
	_live.clear()
	_grid.clear()


static func style() -> String:
	return "drawn" if AmericanoLook.active else "pixel"


# ------------------------------------------------------------------ hits

## What did it decides how it looks. "" = nothing flies (burning, gas, falling).
static func style_of(info: Dictionary) -> String:
	if info.has("blood"):
		return str(info.blood)
	match str(info.get("kind", "bullet")):
		"pellet":
			return "shotgun"
		"blast", "heavy":
			return "blast" if info.kind == "blast" else "swing"
		"kick":
			return "fists"
		"melee":
			var w: Dictionary = Registry.weapon(str(info.get("weapon", "")))
			return "fists" if w.is_empty() or str(w.get("model", "")) == "" else "swing"
		"fire", "gas", "fall", "electric", "bleed":
			return ""
	return "bullet"


static func hit(victim: Node3D, info: Dictionary, amount: float, heavy := false, color := RED) -> void:
	if victim == null or not victim.is_inside_tree():
		return
	var how := style_of(info)
	if how == "":
		return
	var point: Vector3 = info.get("point", victim.global_position + Vector3.UP)
	var dir: Vector3 = info.get("dir", Vector3.FORWARD)
	if not on():
		# still say that it landed
		Fx.burst(victim, point, -dir + Vector3.UP * 0.3, Color(0.92, 0.90, 0.86), 7 if heavy else 4, 3.0, 0.04, 0.0, 9.0, 0.35)
		return
	spray(victim, point, -dir + Vector3.UP * 0.3, heavy, color)
	if info.get("light") == true and randf() > 0.15:      # one of ten a second
		return
	# a blast of pellets is one wound, not eight
	var frame := Engine.get_physics_frames()
	if how == "shotgun" and int(victim.get_meta("bled_frame", -1)) == frame:
		return
	victim.set_meta("bled_frame", frame)
	var strength := clampf(amount / 45.0, 0.12, 1.0) + (0.25 if heavy else 0.0)
	splatter(victim, point, dir, strength, how, color, info.get("swing", Vector3.ZERO))


## The flying part, and a drop wherever a bit of it comes down.
static func spray(world: Node3D, pos: Vector3, dir: Vector3, heavy := false, color := RED) -> void:
	if not on():
		return
	var speed := 5.0 if heavy else 3.2
	if style() == "drawn":
		Fx.droplets(world, pos, dir, _paint(color) * 1.25, 14 if heavy else 7, speed, 0.085)
	else:
		Fx.burst(world, pos, dir, color, 18 if heavy else 8, speed, 0.06, 0.0, 14.0, 0.8)
	_land_drops(world, pos, dir, 7 if heavy else 3, speed, color)


## Splats round a wound at `point`, from a blow travelling along `dir`:
##   "fists"    a few drops round their feet
##   "bullet"   a spray along the shot, onto the wall behind and the floor
##   "shotgun"  a heavy splat inside a cloud of drops on the wall behind
##   "swing"    a blade, a bar, a hammer: curved swipes flung along `swing`
##   "blast"    splashes all round and pools on the floor
static func splatter(world: Node3D, point: Vector3, dir: Vector3, strength := 1.0, how := "bullet", color := RED, swing := Vector3.ZERO) -> void:
	if not on() or world == null or not world.is_inside_tree():
		return
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	strength = clampf(strength, 0.0, 1.5)
	match how:
		"fists":
			_feet(world, point, d, 1 + int(strength > 0.6), 0.12, 0.28, color)
		"shotgun":
			var h := _cast(world, point, point + d * 7.0)
			if not h.is_empty():
				_stick(world, h, _landing(h.normal), randf_range(0.9, 1.2), d, color)
				_stick(world, h, "pellet", randf_range(1.7, 2.2), d, color)
				for k in 10:
					var r := (d + Vector3(randf_range(-0.22, 0.22), randf_range(-0.22, 0.22), randf_range(-0.22, 0.22))).normalized()
					_stick(world, _cast(world, point, point + r * 7.5), "drop", randf_range(0.12, 0.28), r, color)
			_feet(world, point, d, 3, 0.25, 0.5, color)
			_cone(world, point, d, 1.0, 4.5, 6, color)
		"swing":
			var sw := swing.normalized() if swing.length() > 0.01 else d.cross(Vector3.UP).normalized() * (1.0 if randf() < 0.5 else -1.0)
			_feet(world, point, d, 4, 0.3, 0.6, color)
			_cone(world, point, d, 1.1, 5.0, 6, color)
			for i in 6:
				var r := (sw * 0.85 + d * 0.45 + Vector3(randf_range(-0.35, 0.35), randf_range(-0.5, 0.2), randf_range(-0.35, 0.35))).normalized()
				_stick(world, _cast(world, point, point + r * 5.0), "arc", randf_range(0.8, 1.5), sw, color)
			for i in 2:
				var off := sw * randf_range(0.4, 1.6) + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))
				_stick(world, _cast(world, point + off, point + off + Vector3.DOWN * 3.0), "arc", randf_range(0.9, 1.5), sw, color)
		"blast":
			for i in 16:
				var r := (Vector3(randf_range(-1, 1), randf_range(-1.0, 0.4), randf_range(-1, 1)) + d * 0.5).normalized()
				var h := _cast(world, point, point + r * 6.0)
				if not h.is_empty():
					_stick(world, h, _landing(h.normal), randf_range(1.2, 2.4), r, color)
			for i in 2:
				var off := Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2)) + Vector3(d.x, 0, d.z) * randf_range(0.5, 1.6)
				pool(world, point + off, randf_range(1.8, 2.8), color)
		_:
			var s := minf(strength, 1.0)
			_feet(world, point, d, int(round(lerpf(1.0, 3.0, s))), lerpf(0.18, 0.32, s), lerpf(0.40, 0.70, s), color)
			_cone(world, point, d, strength, lerpf(2.5, 6.0, s), int(round(lerpf(2.0, 9.0, s))), color)
			_stick(world, _cast(world, point, point + Vector3.DOWN * 3.0), "spray", lerpf(0.35, 0.8, s), d, color)


## Drops round their feet, thrown a little the way the hit went.
static func _feet(world: Node3D, point: Vector3, d: Vector3, how_many: int, lo: float, hi: float, color: Color) -> void:
	for k in how_many:
		var off := Vector3(randf_range(-0.9, 0.9), 0, randf_range(-0.9, 0.9)) + Vector3(d.x, 0, d.z) * randf_range(0.2, 1.2)
		_stick(world, _cast(world, point + off, point + off + Vector3.DOWN * 3.0), "spray" if randf() < 0.6 else "drop", randf_range(lo, hi), d, color)


## Splats in a cone round the blow, tipped down a little, out to `reach`.
static func _cone(world: Node3D, point: Vector3, d: Vector3, strength: float, reach: float, rays: int, color: Color) -> void:
	for i in rays:
		var r := (d + Vector3(randf_range(-0.6, 0.6), randf_range(-0.7, 0.25), randf_range(-0.6, 0.6))).normalized()
		var h := _cast(world, point, point + r * reach)
		if not h.is_empty():
			var size := lerpf(0.35, 0.9, minf(strength, 1.2)) * lerpf(1.0, 1.5, point.distance_to(h.position) / reach) * randf_range(0.7, 1.2)
			_stick(world, h, _landing(h.normal), size, r, color)


## On walls, half of it runs.
static func _landing(n: Vector3) -> String:
	return "wall" if absf(n.y) < 0.5 and randf() < 0.55 else "spray"


## The spray is only particles: this follows a few of them through the same arc, and leaves a drop
## where one meets a floor or a wall, when it gets there.
static func _land_drops(world: Node3D, pos: Vector3, dir: Vector3, how_many: int, speed: float, color: Color) -> void:
	if world == null or not world.is_inside_tree():
		return
	var axis := dir.normalized() if dir.length() > 0.01 else Vector3.UP
	var world_ref: WeakRef = weakref(world.get_tree().current_scene)
	for k in how_many:
		var out := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
		var v := (axis + out * tan(deg_to_rad(55.0)) * sqrt(randf())).normalized() * speed * randf_range(0.4, 1.0)
		var p := pos
		var t := 0.0
		while t < 1.1:
			var nv := v + Vector3.DOWN * 14.0 * 0.06
			var np := p + (v + nv) * 0.5 * 0.06
			var h := _cast(world, p, np)
			if not h.is_empty():
				var at: Vector3 = h.position
				var n: Vector3 = h.normal
				var on_ref: WeakRef = weakref(h.collider)       # held weakly: props break, bodies go
				var flew := v
				world.get_tree().create_timer(maxf(t, 0.02), false).timeout.connect(func() -> void:
					var w: Node3D = world_ref.get_ref() as Node3D
					var o: Object = on_ref.get_ref()
					if w and o and on():
						_stick(w, {"position": at, "normal": n, "collider": o}, "drop" if randf() < 0.7 else "spray", randf_range(0.1, 0.24), flew, color))
				break
			p = np
			v = nv
			t += 0.06


# ------------------------------------------------------------------ bodies

## A body that has just dropped (what VoxelCharacter.make_ragdoll gave you). `size` 0 = no pool.
static func fallen(rag: Node3D, color := RED, size := 0.0, bleeds := CORPSE_BLEEDS) -> void:
	if rag == null:
		return
	rag.set_meta("blood_left", bleeds)
	rag.set_meta("blood_color", color)
	for b in rag.get_children():
		if b is RigidBody3D:
			b.set_meta("corpse", rag)
	if size <= 0.0 or not on():
		return
	# once it has come to rest, under the middle of it. Weak refs: the level may be gone by then
	var rag_ref: WeakRef = weakref(rag)
	rag.get_tree().create_timer(1.4, false).timeout.connect(func() -> void:
		var r: Node3D = rag_ref.get_ref() as Node3D
		if r == null or not r.is_inside_tree():
			return
		var sum := Vector3.ZERO
		var n := 0
		for b in r.get_children():
			if b is RigidBody3D and b.has_meta("corpse"):
				sum += (b as RigidBody3D).global_position
				n += 1
		if n > 0:
			pool(r, sum / n, size, color))


## A shot or a blow to a body on the floor: it gets a shove, and bleeds while it has some left.
## True when `col` was part of a body, so the caller doesn't strike sparks off it.
static func corpse_hit(col: Object, point: Vector3, dir: Vector3, how := "bullet", push := 2.0) -> bool:
	if col == null or not is_instance_valid(col) or not col.has_meta("corpse"):
		return false
	var rag: Node3D = col.get_meta("corpse") as Node3D
	if rag == null or not is_instance_valid(rag):
		return true
	var hit_part := col as RigidBody3D
	var d := (dir.normalized() + Vector3.UP * 0.35).normalized()
	for c in rag.get_children():
		var b := c as RigidBody3D
		if b and b != hit_part and b.has_meta("corpse") and b.global_position.distance_to(hit_part.global_position) < 0.7:
			b.apply_central_impulse(d * push * b.mass * 0.35)
	hit_part.apply_impulse(d * push * hit_part.mass * 1.1, point - hit_part.global_position)
	var left := int(rag.get_meta("blood_left", 0))
	var frame := Engine.get_physics_frames()
	if left <= 0 or int(rag.get_meta("bled_frame", -1)) == frame or not on():
		return true
	rag.set_meta("bled_frame", frame)
	rag.set_meta("blood_left", left - 1)
	var color: Color = rag.get_meta("blood_color", RED)
	spray(rag, point, (-dir.normalized() + Vector3.UP * 0.9).normalized(), true, color)
	splatter(rag, point, dir, 0.8, how, color, dir)
	Sfx.play_at("hit_flesh", point, -6.0, 25.0)
	return true


## A pool on the floor under `at` that spreads to `size` metres over a few seconds.
static func pool(world: Node3D, at: Vector3, size := 1.4, color := RED) -> Decal:
	if not on() or world == null or not world.is_inside_tree():
		return null
	var dec := _stick(world, _cast(world, at + Vector3.UP * 0.5, at + Vector3.DOWN * 3.0), "pool", size, Vector3.ZERO, color)
	if dec == null:
		return null
	var deep := dec.size.y
	dec.size = Vector3(size * 0.25, deep, size * 0.25)
	var tw := dec.create_tween()
	tw.tween_property(dec, "size", Vector3(size, deep, size * randf_range(0.8, 1.1)), 4.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	return dec


# ------------------------------------------------------------------ one splat

static func _cast(world: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	return Combat.ray(world.get_world_3d().direct_space_state, from, to, [], Layers.WORLD)


## One decal where a ray landed. On walls it is turned so the drips run down; on floors it lies along
## the way the blood flew.
static func _stick(world: Node3D, h: Dictionary, kind: String, size: float, flew: Vector3, color: Color) -> Decal:
	if h.is_empty():
		return null
	var root := world.get_tree().current_scene
	if root == null:
		return null
	if root.get_instance_id() != _world_id:            # a new level: forget the last one's
		_world_id = root.get_instance_id()
		_grid.clear()
		_live.clear()
	var at: Vector3 = h.position
	var cell := Vector3i((at / CELL).floor())
	if kind != "pool" and int(_grid.get(cell, 0)) >= CELL_MAX:
		return null
	_grid[cell] = int(_grid.get(cell, 0)) + 1
	var y: Vector3 = (h.normal as Vector3).normalized()
	var z := Vector3.DOWN if kind == "wall" else flew
	z = z.slide(y)
	if z.length() < 0.05:
		z = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).slide(y)
	z = z.normalized()
	var dec := Decal.new()
	var list: Array = _textures(style())[kind]
	dec.texture_albedo = list[randi() % list.size()]
	dec.modulate = _tint(color)
	if style() == "pixel":
		dec.texture_orm = _wet()
	dec.cull_mask = Layers.R_WORLD                      # not the people walking through it
	dec.normal_fade = 0.35
	dec.upper_fade = 0.05
	dec.lower_fade = 0.05
	match kind:
		"wall":
			dec.size = Vector3(size, 0.3, size * 1.4)
		"arc":
			dec.size = Vector3(size * 0.55, 0.3, size * 1.5)
		"spray":
			dec.size = Vector3(size, 0.3, size * randf_range(1.0, 1.6))
		_:
			dec.size = Vector3(size, 0.3, size)
	dec.set_meta("cell", cell)
	root.add_child(dec)
	dec.global_transform = Transform3D(Basis(y.cross(z).normalized(), y, z), at + y * 0.02)
	if kind == "wall":
		dec.global_position += z * size * 0.35            # the drips hang below the hit
	# on something that moves or breaks: it goes along with it
	var under := h.get("collider") as Node
	if under and (under is RigidBody3D or under is AnimatableBody3D or under.has_method("take_damage")):
		dec.reparent(under, true)
	_live.append(dec)
	if _live.size() > MAX:
		_make_room()
	return dec


## Over the limit: old little drops go before any splat or pool.
static func _make_room() -> void:
	_live = _live.filter(func(d: Variant) -> bool: return is_instance_valid(d))
	var over := _live.size() - int(MAX * 0.95)
	for pass_i in 2:
		var i := 0
		while over > 0 and i < _live.size():
			var d: Decal = _live[i]
			if pass_i == 1 or d.size.x < 0.45:
				var cell: Vector3i = d.get_meta("cell", Vector3i.ZERO)
				_grid[cell] = maxi(int(_grid.get(cell, 0)) - 1, 0)
				_live.remove_at(i)
				d.queue_free()
				over -= 1
			else:
				i += 1


static func count() -> int:
	return _live.filter(func(d: Variant) -> bool: return is_instance_valid(d) and not (d as Node).is_queued_for_deletion()).size()


# ------------------------------------------------------------------ colour and textures

## The colour on screen: drawn levels want a cleaner, brighter one than lit voxels do.
static func _paint(color: Color) -> Color:
	if style() != "drawn":
		return color
	if color.is_equal_approx(RED):
		return DRAWN_RED
	return Color.from_hsv(color.h, minf(color.s, 0.88), minf(color.v * 1.6, 0.85))


## The sheets' middle grey should come out as the colour asked for.
static func _tint(color: Color) -> Color:
	var want := _paint(color).srgb_to_linear()
	var mid := pow((0.78 + 0.055) / 1.055, 2.4)
	return Color(want.r / mid, want.g / mid, want.b / mid).linear_to_srgb()


static func _wet() -> Texture2D:
	if _orm == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
		img.fill(Color(1.0, 0.42, 0.0))                    # no shadow, wet but not a mirror, not metal
		_orm = ImageTexture.create_from_image(img)
	return _orm


static func _textures(which: String) -> Dictionary:
	if _tex.has(which):
		return _tex[which]
	var sheet: Image = (load("res://forge/fx/blood_%s.png" % which) as Texture2D).get_image()
	if sheet.is_compressed():
		sheet.decompress()
	sheet.clear_mipmaps()
	var cell := sheet.get_width() / VARIANTS
	var out := {}
	for row in KINDS.size():
		var list: Array[Texture2D] = []
		for v in VARIANTS:
			var img := sheet.get_region(Rect2i(v * cell, row * cell, cell, cell))
			img.convert(Image.FORMAT_RGBA8)
			if which == "pixel":
				img.resize(cell * 4, cell * 4, Image.INTERPOLATE_NEAREST)     # stays square if decals are filtered
			img.generate_mipmaps()
			list.append(ImageTexture.create_from_image(img))
		out[KINDS[row]] = list
	_tex[which] = out
	return out


## Loads the splats before the first shot is fired, so that one doesn't stutter.
static func warm(level: Node3D) -> void:
	if not on():
		return
	var shelf := Node3D.new()
	shelf.name = "BloodShelf"
	level.add_child(shelf)
	for list: Array in _textures(style()).values():
		for t: Texture2D in list:
			var d := Decal.new()
			d.texture_albedo = t
			d.visible = false
			shelf.add_child(d)
