class_name FrameView
extends Control
## What somebody out in space wants to know (BERT-FORGE §13.14): who has noticed them and how loud they are; in an Exoframe also
## its shield, its charge and its rockets, what its arms could take, and whom its rockets have found. Whoever hunts them is marked
## round the crosshair, so that nobody is shot at from nowhere.

const RING := 196.0
const NEAR_A_SOCKET := 85.0        # metres: from there on it says where to find what fits
const LOOKS := 0.12                # seconds between two looks round

var hud: HUD
var _t := 0.0
var _offer: Node3D
var _plugs: Array[Node3D] = []       # what a socket nearby waits for, or the socket for what's in the hand
var _aware := 0.0                  # the nearest to finding them out, 0..1
var _after := 0                    # how many are after them
var _hunters: Array = []
var _shown := 0.0
var _loud := 0.0
var _hit_t := 0.0
var _was := 0.0                    # shield and hull, to see them go


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func frame() -> Exoframe:
	var p := hud.player
	return p.ride.on as Exoframe if is_instance_valid(p) and p.ride and is_instance_valid(p.ride.on) and p.ride.on is Exoframe else null


func _process(delta: float) -> void:
	var p := hud.player
	var f := frame()
	visible = is_instance_valid(p) and hud.watching == null and not Cutscene.active() and p.is_alive() and (f != null or p.afloat.on)
	if not visible:
		return
	var real := Game.real_delta(delta)
	_t -= real
	if _t <= 0.0:
		_t = LOOKS
		_look_round(f)
	var v := (f.velocity if f else p.velocity).length()
	_shown = lerpf(_shown, v, 1.0 - exp(-9.0 * real))
	_loud = lerpf(_loud, SpaceFoe.loud(p), 1.0 - exp(-8.0 * real))
	if f:
		var now := f.shield + f.hp
		if now < _was - 1.0:
			_hit_t = 0.5
		_was = now
	_hit_t = maxf(_hit_t - real, 0.0)
	queue_redraw()


func _look_round(f: Exoframe) -> void:
	_offer = null
	if f and not f.armed:
		for a in f.arms:
			if not a.busy():
				_offer = a.offer()
				break
	_look_for_plugs(f)
	_aware = 0.0
	_after = 0
	_hunters = []
	var me := hud.player.global_position
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		if not e.is_alive() or e.in_claw != null:
			continue
		var d := e.global_position.distance_to(me)
		if e.state == "chase" and d < 320.0:
			_hunters.append(e)                # the nearest ones are drawn, see below
			_after += 1
		elif e.state != "chase" and d < 260.0:
			_aware = maxf(_aware, e.aware)


func _look_for_plugs(f: Exoframe) -> void:
	_plugs = []
	var me := hud.player.global_position
	for s: CellSocket in get_tree().get_nodes_in_group("cell_socket"):
		if s.full or s.global_position.distance_to(me) > NEAR_A_SOCKET:
			continue
		var fits := get_tree().get_nodes_in_group("drifter").filter(func(d: Drifter) -> bool: return str(d.drift.get("plug", "")) == s.plug)
		if f and fits.any(func(d: Drifter) -> bool: return f.holds(d)):
			_plugs.append(s)
			continue
		fits.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(me) < b.global_position.distance_to(me))
		if not fits.is_empty():
			_plugs.append(fits[0])


func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_instance_valid(hud.player):
		return
	var f := frame()
	_hunted(cam)
	for n: Variant in _plugs:
		if is_instance_valid(n) and n != _offer:
			_point_at(cam, n, Palette.of("good"), _name_of(n) if n is Drifter else Lang.t("Socket"))
	_noticed()
	if f and f.armed:
		for n: Node3D in get_tree().get_nodes_in_group("lockable"):          # what's there to be shot, and isn't anybody
			var far := n.global_position.distance_to(f.global_position)
			if far < 170.0 and not cam.is_position_behind(n.global_position):
				_corners(cam.unproject_position(n.global_position) / hud.scale, clampf(700.0 / far, 8.0, 30.0), Color(Palette.of("warn"), 0.9), 1.8)
	_drifting(cam, f)
	if f:
		if f.cold:
			_middle(size.y * 0.2, Lang.t("ENGINES OFF"), 24, Palette.of("good"))
			_middle(size.y * 0.2 + 24.0, Keys.fill(Lang.t("You drift in silence. {key:frame_cold} starts them again")), 14, UiKit.TEXT)
		_reticle(f)
		_locks(cam, f)
		_arm_says(cam, f)
		_state(f)
	else:
		_own_frame(cam)
	if Space.here and Space.here.beyond(hud.player.global_position) > 0.0:
		_middle(size.y * 0.32, Lang.t("There's nothing out here. Turn back."), 22, Palette.of("warn"))


# ------------------------------------------------------------------ in the middle

## Which way they really go, where that isn't the way they look: a ring with three strokes ahead, one with a cross astern.
func _drifting(cam: Camera3D, f: Exoframe) -> void:
	var v := f.velocity if f else hud.player.velocity
	if v.length() < 3.0:
		return
	var way := v.normalized()
	var behind := (-cam.global_basis.z).dot(way) < 0.0
	var off := absf((-cam.global_basis.z).dot(way))
	if off > 0.9975 or off < 0.15:                                # straight ahead or straight back, or so far aside that it's nowhere on the screen
		return
	var at := cam.unproject_position(cam.global_position + way * (-100.0 if behind else 100.0)) / hud.scale
	if not Rect2(Vector2.ZERO, size).grow(-30.0).has_point(at):
		return
	var c := Color(UiKit.ACCENT, 0.8)
	for dark: bool in [true, false]:
		var col := Color(0, 0, 0, 0.5) if dark else c
		var wide := 4.0 if dark else 1.8
		draw_arc(at, 9.0, 0.0, TAU, 24, col, wide, true)
		if behind:
			for s: float in [-1.0, 1.0]:
				draw_line(at + Vector2(-6.0, -6.0 * s), at + Vector2(6.0, 6.0 * s), col, wide, true)
		else:
			for to: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
				draw_line(at + to * 9.0, at + to * 17.0, col, wide, true)


func _reticle(f: Exoframe) -> void:
	var c := size * 0.5
	var col := Color(Color(str(Game.settings.crosshair)), 0.9)
	var dark := Color(0, 0, 0, 0.55)
	if f.armed:
		for s: float in [-1.0, 1.0]:
			var pts := PackedVector2Array([c + Vector2(s * 20, -11), c + Vector2(s * 29, 0), c + Vector2(s * 20, 11)])
			draw_polyline(pts, dark, 5.0, true)
			draw_polyline(pts, col, 2.2, true)
		draw_circle(c, 2.6, dark)
		draw_circle(c, 1.7, col)
		# what's left of the charge, as an arc on the left; the rockets on the right
		_arc(c, 52.0, PI - 0.62, PI + 0.62, f.guns.charge / FrameGuns.FULL, Palette.of("warn") if f.guns.weary else UiKit.ACCENT)
		var many := maxi(f.guns.carried(), 1)
		_arc(c, 52.0, 0.62, -0.62, float(f.guns.rockets) / many, UiKit.GOLD)
	else:
		for i in 2:                                  # two hands, open or shut round something
			var s := -1.0 if i == 0 else 1.0
			var a: FrameArm = f.arms[i] if i < f.arms.size() else null
			var full := a != null and a.state in [FrameArm.HOLD, FrameArm.HAUL, FrameArm.BITE]
			var r := 24.0 if not full else 18.0
			var mid := PI if s < 0.0 else 0.0
			var k := UiKit.GOLD if full else col
			draw_arc(c, r, mid - 0.85, mid + 0.85, 14, dark, 5.5, true)
			draw_arc(c, r, mid - 0.85, mid + 0.85, 14, k, 2.4, true)
			if a != null and a.work > 0.0:
				_arc(c, 34.0, mid - 0.8, mid + 0.8, a.work, UiKit.GOLD)
		draw_circle(c, 2.4, dark)
		draw_circle(c, 1.5, col)


func _arc(c: Vector2, r: float, from: float, to: float, k: float, col: Color) -> void:
	draw_arc(c, r, from, to, 20, Color(0, 0, 0, 0.45), 6.0, true)
	if k > 0.01:
		draw_arc(c, r, from, lerpf(from, to, clampf(k, 0.0, 1.0)), 20, Color(col, 0.9), 3.4, true)


func _spot(cam: Camera3D, at: Vector3) -> Variant:
	if cam.is_position_behind(at):
		return null
	return cam.unproject_position(at) / hud.scale


func _locks(cam: Camera3D, f: Exoframe) -> void:
	var red := Palette.of("foe")
	var done := {}
	for n in f.guns.locks:
		if is_instance_valid(n):
			done[n] = int(done.get(n, 0)) + 1
	for n: Node3D in done:
		var p: Variant = _spot(cam, FrameArm.middle(n))
		if p != null:
			_corners(p, 19.0, red, 3.0)
			_text(p + Vector2(24, 5), "x%d" % done[n] if done[n] > 1 else "", 16, red)
	var next := f.guns.next_lock()
	if next:
		var p: Variant = _spot(cam, FrameArm.middle(next))
		if p != null:
			_corners(p, lerpf(54.0, 19.0, f.guns.locking()), Color(1, 1, 1, 0.9), 2.0)
	elif f.guns.aiming and f.guns.locks.is_empty():
		draw_arc(size * 0.5, 92.0, 0, TAU, 48, Color(1, 1, 1, 0.25), 1.5, true)


func _corners(p: Vector2, r: float, c: Color, w: float) -> void:
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var at := p + s * r
		var pts := PackedVector2Array([at - Vector2(s.x * r * 0.55, 0), at, at - Vector2(0, s.y * r * 0.55)])
		draw_polyline(pts, Color(0, 0, 0, c.a * 0.6), w + 2.5)
		draw_polyline(pts, c, w)


func _arm_says(cam: Camera3D, f: Exoframe) -> void:
	if f.armed or not is_instance_valid(_offer):
		return
	var kind: String = _offer.grip_kind()
	if kind == "":
		return
	var p: Variant = _spot(cam, FrameArm.middle(_offer))
	if p == null:
		return
	_corners(p, 22.0, Color(UiKit.GOLD, 0.85), 2.0)
	var what: String = Lang.t("hold: tear it off") if kind == "tear" else Lang.t("hold: work on it") if kind == "work" else Lang.t("hold: grab it")
	var t := "%s  %s" % [_name_of(_offer), Keys.fill("{key:fire} " + what)]
	_text_mid(Vector2(p) + Vector2(0, 46), t, 15, UiKit.TEXT)


static func _name_of(n: Node) -> String:
	if n.has_method("title"):
		return n.title()
	if n is Enemy:
		return Lang.t(str((n as Enemy).def.get("name", "")))
	return ""


# ------------------------------------------------------------------ who's out there

func _hunted(cam: Camera3D) -> void:
	var c := size * 0.5
	var red := Palette.of("foe")
	for e: Variant in _hunters:
		if not is_instance_valid(e):
			continue
		var at := FrameArm.middle(e)
		var p: Variant = _spot(cam, at)
		var far := at.distance_to(hud.player.global_position)
		if p != null and Rect2(Vector2.ZERO, size).grow(-30.0).has_point(p):
			if far > 22.0:
				_corners(p, clampf(900.0 / far, 7.0, 16.0), Color(red, 0.75), 1.6)
			continue
		var l := cam.global_basis.inverse() * (at - cam.global_position)
		var dir := Vector2(l.x, -l.y).normalized() if Vector2(l.x, l.y).length() > 0.01 else Vector2.DOWN
		var tip := c + dir * (RING + 14.0)
		var side := dir.orthogonal()
		var k := lerpf(1.0, 0.45, clampf(far / 200.0, 0.0, 1.0))
		var tri := PackedVector2Array([tip, tip - dir * 15.0 + side * 9.0, tip - dir * 15.0 - side * 9.0])
		draw_colored_polygon(tri, Color(red, 0.85 * k))
		tri.append(tri[0])
		draw_polyline(tri, Color(0, 0, 0, 0.6 * k), 1.5, true)


## An eye that fills, how loud they are, and the same in words.
func _noticed() -> void:
	var at := Vector2(size.x * 0.5, 76.0)
	var red := Palette.of("foe")
	var warn := Palette.of("warn")
	var k := 1.0 if _after > 0 else _aware
	var c := red if _after > 0 else warn if _aware > 0.05 else UiKit.DIM
	var lid := PackedVector2Array()
	for i in 17:
		var x := lerpf(-17.0, 17.0, i / 16.0)
		lid.append(at + Vector2(x, -9.0 * (1.0 - pow(x / 17.0, 2.0))))
	for i in range(16, -1, -1):
		var x := lerpf(-17.0, 17.0, i / 16.0)
		lid.append(at + Vector2(x, 9.0 * (1.0 - pow(x / 17.0, 2.0))))
	lid.append(lid[0])
	draw_polyline(lid, Color(0, 0, 0, 0.6), 4.5, true)
	draw_polyline(lid, c, 2.0, true)
	draw_circle(at, 1.5 + 4.5 * k, c)
	var t := Lang.t("They're after you") if _after > 0 else Lang.t("Something is looking your way") if _aware > 0.05 else Lang.t("Nobody has noticed you")
	_text_mid(at + Vector2(0, 28), t, 14, c)
	# the noise of the engines
	var box := Rect2(at.x - 60.0, at.y + 36.0, 120.0, 5.0)
	draw_rect(box.grow(1.5), Color(0, 0, 0, 0.55))
	var n := clampf(_loud / 1.7, 0.0, 1.0)
	draw_rect(Rect2(box.position, Vector2(box.size.x * n, box.size.y)), red if _loud > 1.2 else warn if _loud > 0.5 else Palette.of("good"))
	var f := frame()
	var says := Lang.t("drifting, engines cold") if f and f.cold else Lang.t("loud") if _loud > 1.2 else Lang.t("engines on") if _loud > 0.5 else Lang.t("quiet")
	_text_mid(at + Vector2(0, 56), says, 12, UiKit.DIM)


## Afloat: where their own pod is.
func _own_frame(cam: Camera3D) -> void:
	var best: Exoframe = null
	for v: Vehicle in hud.player.level.vehicles if is_instance_valid(hud.player.level) else []:
		var f := v as Exoframe
		if f and not f.wrecked and f.rider(0) == null and (best == null or f.global_position.distance_to(hud.player.global_position) < best.global_position.distance_to(hud.player.global_position)):
			best = f
	if best:
		_point_at(cam, best, UiKit.ACCENT, best.title())


## Where something is, and how far: at the edge of the picture if it isn't in it.
func _point_at(cam: Camera3D, n: Node3D, c: Color, what: String) -> void:
	var at := FrameArm.middle(n)
	if absf((at - cam.global_position).dot(cam.global_basis.z)) < 0.01:          # exactly beside the eye there's no place for it in the picture
		at -= cam.global_basis.z * 0.05
	var box := Rect2(Vector2(64, 54), size - Vector2(128, 210))          # clear of the bars below
	var p := cam.unproject_position(at) / hud.scale
	if cam.is_position_behind(at):
		p = size - p
		p.y = box.end.y
	p = p.clamp(box.position, box.end)
	_corners(p, 16.0, Color(c, 0.85), 2.0)
	_text_mid(p + Vector2(0, 34), "%s  %d m" % [what, roundi(at.distance_to(hud.player.global_position))], 14, UiKit.TEXT)


# ------------------------------------------------------------------ in the corner

func _state(f: Exoframe) -> void:
	var at := size - Vector2(20, 20)
	var w := 250.0
	var y := at.y - 118.0
	_right(Vector2(at.x, y), "%d m/s" % roundi(_shown), 34, UiKit.TEXT)
	_right(Vector2(at.x, y + 24), Lang.t("GUNS") if f.armed else Lang.t("ARMS"), 20, UiKit.GOLD)
	_right(Vector2(at.x - 74.0, y + 24), Keys.fill("{key:frame_switch}"), 14, UiKit.DIM)
	var flash := _hit_t > 0.0 and fmod(_hit_t, 0.16) > 0.08
	_bar(Rect2(at.x - w, y + 36, w, 8), f.shield / maxf(f.max_shield(), 1.0), Color.WHITE if flash else UiKit.ACCENT, Lang.t("Shield"))
	var hull := f.hp / f.max_hp()
	_bar(Rect2(at.x - w, y + 56, w, 8), hull, Color.WHITE if flash and f.shield <= 0.0 else Palette.of("danger") if hull < 0.3 else Palette.of("good"), Lang.t("Hull"))
	_bar(Rect2(at.x - w, y + 76, w, 8), f.guns.charge / FrameGuns.FULL, Palette.of("warn") if f.guns.weary else Color("#7df0ff"), Lang.t("Laser"))
	_right(Vector2(at.x, y + 108), Lang.t("Rockets  %d / %d", [f.guns.rockets, f.guns.carried()]), 18, UiKit.TEXT if f.guns.rockets > 0 else Palette.of("warn"))
	if hull < Vehicle.BURNS and fmod(Time.get_ticks_msec() * 0.001, 0.6) < 0.42:
		_right(Vector2(at.x, y - 36), Lang.t("ON FIRE, GET OUT"), 16, Palette.of("danger"))


func _bar(r: Rect2, k: float, c: Color, what: String) -> void:
	draw_rect(r.grow(2), Color(0, 0, 0, 0.65))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0.0, 1.0), r.size.y)), c)
	_right(Vector2(r.position.x - 8.0, r.end.y + 2.0), what, 13, UiKit.DIM)


# ------------------------------------------------------------------ words

func _text(at: Vector2, t: String, px: int, c: Color) -> void:
	if t == "":
		return
	var font := get_theme_default_font()
	draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0, 0, 0, 0.8 * c.a))
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)


func _wide(t: String, px: int) -> float:
	return get_theme_default_font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


func _text_mid(at: Vector2, t: String, px: int, c: Color) -> void:
	_text(at - Vector2(_wide(t, px) * 0.5, 0), t, px, c)


func _right(at: Vector2, t: String, px: int, c: Color) -> void:
	_text(at - Vector2(_wide(t, px), 0), t, px, c)


func _middle(y: float, t: String, px: int, c: Color) -> void:
	_text_mid(Vector2(size.x * 0.5, y), t, px, c)
