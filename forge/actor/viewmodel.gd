class_name Viewmodel
extends Node3D
## First-person arms and guns (BERT-FORGE §6.5, §6.6, §12.4). Drawn by a second camera into a
## transparent SubViewport layered over the world, so the guns never clip into walls. The arms are
## the character's own forearm meshes cut from their body model by the rig, so every character
## gets matching first-person arms for free. All motion is procedural: hip / ADS, sway, bob,
## recoil, reload dips and mag drops, weapon raise, sprint cant, punch and slash combos.

const VM_SHADER := preload("res://forge/shaders/voxel_viewmodel.gdshader")
const DRAWN_SHADER := preload("res://forge/shaders/americano_viewmodel.gdshader")
const VM_FOV := 68.0
const ARM_SCALE := 0.8
const ARM_THICK := 0.18          # forearm depth (m) the first-person arms are normalised to
## Which way a drawn arm leaves the hand: down, back and out to its own side.
const ELBOW := {"r": Vector3(0.34, -0.55, 0.76), "l": Vector3(-0.40, -0.60, 0.69)}
## And where the elbow of one that hits is, seen from the eyes (a left one's x is the other way round): at rest, for a
## hook, for an uppercut.
const SWING_FROM := {"": Vector3(0.36, -0.60, 0.04), "hook": Vector3(0.62, -0.30, -0.14), "uppercut": Vector3(0.30, -0.80, -0.22)}

var handler: WeaponHandler
var player: ForgePlayer
var visible_fp := true

var _svp: SubViewport
var _vcam: Camera3D
var _rect: TextureRect
var _layer: CanvasLayer
var _mat: ShaderMaterial
var _drawn_mat: ShaderMaterial
var anchors := {}               # "r" / "l" -> Node3D (the grip point)
var muzzles := {}
var guns := {}
var aim_at := {}                # "r" / "l" -> where the grip goes to put the sights on the crosshair
var _arms := {}                 # {"r": Mesh, "l": Mesh, "hand_r": Vector3, "hand_l": Vector3}
var _lips: Node3D                  # what's between their lips (WeaponHandler.take)
var _hold_l := Vector3.INF        # where on the gun a drawn left hand has hold, INF = it goes its own way
var _sleeves := {}                # "r" / "l" -> {node, wrist, down, scale} of a drawn arm that hits: its sleeve follows the elbow
var _arm_scale := Vector3.ONE * ARM_SCALE
var _kick := {"r": 0.0, "l": 0.0}
var _sway := Vector2.ZERO
var _anim := {"name": "", "t": 1.0, "len": 0.3, "step": 0}
var _charge := 0.0
var _env: Environment


func _ready() -> void:
	top_level = true
	_mat = ShaderMaterial.new()
	_mat.shader = VM_SHADER
	_drawn_mat = ShaderMaterial.new()
	_drawn_mat.shader = DRAWN_SHADER
	_layer = CanvasLayer.new()
	_layer.layer = 1
	add_child(_layer)
	_svp = SubViewport.new()
	_svp.transparent_bg = true
	_svp.msaa_3d = Viewport.MSAA_2X
	_svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_svp.size = get_viewport().get_visible_rect().size
	_layer.add_child(_svp)
	_vcam = Camera3D.new()
	_vcam.cull_mask = Layers.R_VIEWMODEL
	_vcam.fov = VM_FOV
	_vcam.near = 0.01
	_vcam.far = 10.0
	_svp.add_child(_vcam)
	_vcam.current = true
	_rect = TextureRect.new()
	_rect.texture = _svp.get_texture()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_layer.add_child(_rect)
	get_viewport().size_changed.connect(_on_resize)
	_load_arms()
	for h in ["r", "l"]:
		var a := Node3D.new()
		a.name = "Anchor_" + h
		add_child(a)
		anchors[h] = a
	rebuild()


func _on_resize() -> void:
	if _svp:
		_svp.size = get_viewport().get_visible_rect().size


func _load_arms() -> void:
	_arms = BodyUtil.arm_parts(player.profile.get("body", player.char_id), player.profile.get("rig", ""))
	# Chunky forearms (big chibi gloves) would dwarf the guns: thin them toward ARM_THICK and
	# shorten them a little. A profile can scale the result further with "fp_arm_scale".
	var fa: Mesh = _arms.get("r")
	if fa:
		var a := fa.get_aabb()
		var k := clampf(ARM_THICK / maxf(maxf(a.size.x, a.size.z), 0.01), 0.45, 1.0)
		_arm_scale = Vector3(k, lerpf(1.0, k, 0.5), k) * ARM_SCALE * float(player.profile.get("fp_arm_scale", 1.0))


func _make_vm(mi: GeometryInstance3D, drawn := false) -> void:
	mi.layers = Layers.R_VIEWMODEL
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if mi is MeshInstance3D and mi.name != "Ink":
		mi.material_override = _drawn_mat if drawn else _mat


## Rebuilds arms and guns for the current loadout.
func rebuild() -> void:
	if anchors.is_empty():
		return
	for h in anchors:
		for c in (anchors[h] as Node3D).get_children():
			c.queue_free()
	guns.clear()
	aim_at.clear()
	muzzles.clear()
	_sleeves.clear()
	_hold_l = Vector3.INF
	if _lips:
		_lips.queue_free()
		_lips = null
	if handler.item.has("lips"):
		_lips = BodyUtil.weapon_model({"model": handler.item.lips}, 0.012, AmericanoLook.active or _arms.has("ink_r"))
		_lips.visible = false
		add_child(_lips)
		for g in [_lips] + _lips.find_children("*", "GeometryInstance3D", true, false):
			if g is GeometryInstance3D:
				_make_vm(g, _lips.has_meta("recipe"))
	var r_key := handler.right
	var l_key := handler.left
	var rd := handler.def_of(r_key) if handler.item.is_empty() else handler.item
	_build_hand("r", rd)
	if not handler.item.is_empty():
		_build_arm("l")
		return
	if l_key != "":
		_build_hand("l", handler.def_of(l_key))
	elif _arms.has("hand_color") and guns.has("r") and rd.get("type", "") != "melee" and rd.get("no_support", false) != true:
		var hold := _hold(rd, "support")
		_hold_l = AmericanoHands.place(hold, _hang(guns.r))
		_build_drawn_arm("l", hold, _hang(guns.r))
	else:
		_build_arm("l")


func _build_hand(h: String, d: Dictionary) -> void:
	var drawn := AmericanoLook.active or _arms.has("ink_r")          # a drawn character carries drawn guns
	var has_model: bool = d.get("model", "") != "" and (FileAccess.file_exists(Registry.vox("weapons", d.get("model", ""))) or drawn and AmericanoProp.has("gun_" + str(d.model)))
	if d.get("type", "") == "melee" and not has_model:
		_build_arm(h)
		return
	var gun := BodyUtil.weapon_model(d, 0.012, drawn)
	gun.rotation.y = PI
	if d.get("type", "") == "melee":
		gun.rotation = Vector3(-1.1, PI, 0.0)
	anchors[h].add_child(gun)
	for g in [gun] + gun.find_children("*", "GeometryInstance3D", true, false):
		if g is GeometryInstance3D:
			_make_vm(g, gun.has_meta("recipe"))
	guns[h] = gun
	if _arms.has("hand_color"):
		_build_drawn_arm(h, _hold(d, "grip"), _hang(gun))
	else:
		_build_arm(h)
	var mz := Node3D.new()
	mz.name = "Muzzle"
	var pts := BodyUtil.gun_points(gun, d)
	mz.position = pts.muzzle
	# aimed: whatever the row says, the sight line goes through the crosshair and nothing above it is
	# left standing in the way (the gun is turned round to face away, so its x is our -x)
	var at: Vector3 = d.get("ads_r", Vector3(0.0, -0.15, -0.34))
	if at.x == 0.0:
		at.x = pts.sight.x
	at.y = -float(pts.sight.y) if pts.exact else minf(at.y, -float(pts.sight.y))
	aim_at[h] = at
	gun.add_child(mz)
	muzzles[h] = mz


## How a gun hangs from the hand, without its scale.
static func _hang(gun: Node3D) -> Transform3D:
	return Transform3D(Basis.from_euler(gun.rotation), gun.position)


## How a drawn hand takes a weapon: what its drawn recipe says, else where the usual gun has its grip
## and fore-end. A row's "support" is the same point for both kinds of character.
func _hold(d: Dictionary, which: String) -> Dictionary:
	var r: Dictionary = Registry.sculpt("gun_" + str(d.get("model", "")))
	if r.has(which):
		return r[which]
	if which == "grip":
		return {"kind": "bar", "half": [0.0165, 0.05, 0.0165]} if d.get("type", "") == "melee" else AmericanoHands.GRIP
	var hold := AmericanoHands.UNDER.duplicate()
	if d.has("support"):
		var at: Vector3 = d.support
		hold["at"] = [-at.x, at.y, -at.z]
	return hold


func _build_drawn_arm(h: String, hold: Dictionary, gun: Transform3D) -> void:
	var a := AmericanoHands.arm(str(player.profile.get("body", player.char_id)), h, hold, gun, ELBOW[h], float(player.profile.get("fp_arm_scale", 1.0)))
	var arm := MeshInstance3D.new()
	arm.name = "Arm"
	arm.mesh = a.mesh
	var fore := MeshInstance3D.new()
	fore.name = "Sleeve"
	fore.mesh = a.fore
	fore.transform = a.fore_at
	arm.add_child(fore)
	var parts := [[arm, a.ink], [fore, a.fore_ink]]
	if a.has("upper"):
		var upper := MeshInstance3D.new()
		upper.name = "Upper"
		upper.mesh = a.upper
		fore.add_child(upper)
		parts.append([upper, a.upper_ink])
		_sleeves[h] = {"node": fore, "wrist": a.wrist, "down": a.down, "scale": a.scale}
	for p: Array in parts:
		_make_vm(p[0], true)
		var ink := MeshInstance3D.new()
		ink.name = "Ink"
		ink.mesh = p[1]
		ink.material_override = AmericanoCharacter.ink_material(0.35)
		(p[0] as Node3D).add_child(ink)
		_make_vm(ink, true)
	anchors[h].add_child(arm)


func _build_arm(h: String) -> void:
	if _arms.has("hand_color"):
		_build_drawn_arm(h, AmericanoHands.FIST, Transform3D())
		return
	var mesh: Mesh = _arms.get(h)
	var arm: MeshInstance3D = MeshInstance3D.new()
	if mesh:
		arm.mesh = mesh
	else:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 0.32, 0.08)
		arm.mesh = bm
	# the forearm rises from an elbow below and outside the hand, so it frames the gun instead
	# of covering it: map the rig's elbow->hand vector onto that diagonal
	var hand: Vector3 = _arms.get("hand_" + h, Vector3(0, -0.3, 0))
	var side := 1.0 if h == "r" else -1.0
	var want := Vector3(-0.28 * side, 0.62, -0.72).normalized()
	var rot := Basis(Quaternion(hand.normalized(), want)) * Basis.from_scale(_arm_scale)
	arm.transform = Transform3D(rot, -(rot * hand))
	arm.name = "Arm"
	_make_vm(arm)
	anchors[h].add_child(arm)


# ------------------------------------------------------------------ events

func on_shot(h: String, kick: float) -> void:
	_kick[h] = minf(_kick[h] + kick * 1.4, 0.35)
	if muzzles.has(h):
		var col := Color(handler.def_of(handler.right if h == "r" else handler.left).get("flash", "#ffc060"))
		Fx.muzzle_flash(muzzles[h], col, 0.22, true, Layers.R_VIEWMODEL)


func melee_anim(move: String, step: int, length: float) -> void:
	_anim = {"name": move, "t": 0.0, "len": maxf(length, 0.05), "step": step}
	_charge = 0.0


func charge_pose(k: float) -> void:
	_charge = k


## The support hand pulls the magazine and it falls into the world as a physics object (§6.6).
func drop_mag(h: String) -> void:
	if not guns.has(h) or player.get_tree() == null:
		return
	var d := handler.def_of(handler.right if h == "r" else handler.left)
	if d.get("reload_style", "mag") != "mag":
		return
	var rb := RigidBody3D.new()
	rb.collision_layer = Layers.CORPSE
	rb.collision_mask = Layers.WORLD
	rb.mass = 0.3
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.04, 0.12, 0.06)
	cs.shape = bs
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = bs.size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.15, 0.15, 0.17)
	m.metallic = 0.6
	mi.material_override = Fx.keep(m)
	rb.add_child(mi)
	player.get_tree().current_scene.add_child(rb)
	rb.global_position = (guns[h] as Node3D).global_position + Vector3.DOWN * 0.1
	rb.linear_velocity = player.velocity + Vector3(0, -1.5, 0)
	rb.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	player.get_tree().create_timer(5.0, false).timeout.connect(rb.queue_free)


## Tints the whole first-person layer (cloak shimmer, damage flashes).
func modulate_overlay(c: Color) -> void:
	if _rect:
		_rect.modulate = c


func muzzle_pos(h: String) -> Vector3:
	if muzzles.has(h) and is_instance_valid(muzzles[h]):
		return (muzzles[h] as Node3D).global_position
	var t := player.aim_transform()
	return t.origin + t.basis * Vector3(0.2 if h == "r" else -0.2, -0.2, -0.6)

## What covers the crosshair while aiming: "" for a clear view, else the name of the arm or gun part
## in the way. Looks straight ahead and a third of a degree to the sides and up; a front sight may
## come right up to the point from below. For tests and forge/tools/gun_sheet.tscn.
func blocks_aim() -> String:
	var was := handler.ads_t
	var stood := {}
	for h: String in anchors:
		stood[h] = (anchors[h] as Node3D).transform
	handler.ads_t = 1.0
	_process(1.0)                  # long enough for the hands to get all the way there
	handler.ads_t = was
	var out := ""
	var rays: Array[Vector3] = []
	for a: Vector2 in [Vector2.ZERO, Vector2(0.006, 0), Vector2(-0.006, 0), Vector2(0, 0.006)]:
		rays.append(Vector3(a.x, a.y, -1.0))
	for h: String in anchors:
		for top: Node in (anchors[h] as Node3D).get_children():
			if top.is_queued_for_deletion():
				continue
			for n: Node in [top] + top.find_children("*", "MeshInstance3D", true, false):
				var mi := n as MeshInstance3D
				if mi == null or mi.mesh == null or mi.name == "Ink":
					continue
				var v := (_vcam.global_transform.affine_inverse() * mi.global_transform) * mi.mesh.get_faces()
				for i in range(0, v.size(), 3):
					if minf(v[i].x, minf(v[i + 1].x, v[i + 2].x)) > 0.03 or maxf(v[i].x, maxf(v[i + 1].x, v[i + 2].x)) < -0.03 or maxf(v[i].y, maxf(v[i + 1].y, v[i + 2].y)) < -0.001:
						continue
					for r in rays:
						if Geometry3D.ray_intersects_triangle(Vector3.ZERO, r, v[i], v[i + 1], v[i + 2]) != null:
							out = "the %s (%s hand)" % ["gun" if top == guns.get(h) else "arm", "right" if h == "r" else "left"]
	for h: String in anchors:
		(anchors[h] as Node3D).transform = stood[h]
	return out


# ------------------------------------------------------------------ per frame

func update(real: float) -> void:
	if anchors.is_empty():
		return
	for h in _kick:
		_kick[h] = lerpf(_kick[h], 0.0, minf(real * 14.0, 1.0))
	_sway = _sway.lerp(Vector2(clampf(player.input.look.x * 6.0, -0.06, 0.06), clampf(player.input.look.y * 6.0, -0.06, 0.06)), minf(real * 8.0, 1.0))
	if _anim.t < 1.0:
		_anim.t = minf(float(_anim.t) + real / float(_anim.len), 1.0)


func _process(delta: float) -> void:
	var cam := player.cam
	var shown := visible_fp and cam != null and not player.dead and player.camera_mode == "fp"
	_rect.visible = shown
	for h in anchors:
		(anchors[h] as Node3D).visible = shown
	if _lips:
		_lips.visible = shown
	if cam == null:
		return
	global_transform = cam.global_transform
	_vcam.global_transform = cam.global_transform
	_vcam.fov = lerpf(VM_FOV, 56.0, handler.ads_t)
	_sync_env()
	if not shown:
		return
	var d := handler.wr()
	var ads := handler.ads_t
	var melee: bool = d.get("type", "") == "melee" or handler._quick or handler.holding > 0.0
	var bob_k := clampf(player.hspeed() / 8.0, 0.0, 1.0) * (0.25 if player.aiming else 1.0) * (0.0 if not player.is_on_floor() or player.sliding else 1.0)
	var bob := Vector3(cos(player.bob_t) * 0.012, absf(sin(player.bob_t)) * 0.014, 0) * bob_k * float(Game.settings.bob)
	var sprint_k := 1.0 if player.sprint_on() and player.hspeed() > 6.0 and not player.aiming and not handler.recently_fired() and not melee else 0.0
	var raise := handler._switch_t / WeaponHandler.SWITCH_TIME if handler._switch_t > 0.0 else 0.0
	var gun_pos := Vector3.ZERO
	var gun_rot := Vector3.ZERO
	for h in ["r", "l"]:
		var a: Node3D = anchors[h]
		var key := handler.right if h == "r" else handler.left
		var hd := handler.def_of(key) if key != "" else {}
		var pos: Vector3
		var rot := Vector3.ZERO
		var side := 1.0 if h == "r" else -1.0
		if handler.at_mouth():                          # up to the mouth, head back, and down again
			var u := 1.0 - handler.holding / maxf(handler.item_len, 0.05)
			var up := smoothstep(0.0, 0.30, u) * (1.0 - smoothstep(0.82, 1.0, u))
			var tip := smoothstep(0.22, 0.48, u) * (1.0 - smoothstep(0.74, 0.92, u))
			var bends := tip * float(handler.item.get("tip", 1.0))
			if _lips:                                   # a light for what's between their lips, and the hand is gone again
				var lit := smoothstep(0.05, 0.20, u) * (1.0 - smoothstep(0.42, 0.58, u))
				pos = Vector3(0.26, -0.52, -0.40).lerp(Vector3(0.055, -0.185, -0.355), lit) if h == "r" else Vector3(-0.32, -0.60, -0.36)
				rot = Vector3(0.20, 0.35, 0.45) * lit if h == "r" else Vector3.ZERO
				if h == "r":
					_smokes(u)
				a.position = a.position.lerp(pos, minf(delta * 18.0, 1.0))
				a.rotation = a.rotation.lerp(rot, minf(delta * 18.0, 1.0))
				continue
			pos = Vector3(0.24, -0.42, -0.44).lerp(Vector3(0.10, -0.17, -0.36), up).lerp(Vector3(0.02, -0.125 + sin(u * 38.0) * 0.003, -0.31), tip) if h == "r" else Vector3(-0.32, -0.46, -0.36)
			rot = Vector3(0.10 + 1.75 * bends, 0.0, 0.12 * up * (1.0 - tip)) if h == "r" else Vector3.ZERO
		elif melee:
			pos = Vector3(0.17 * side, -0.2, -0.36)
			rot = Vector3(0.35, 0.15 * side, 0.0)
			if _sleeves.has(h) and not guns.has(h):            # a drawn fist, far enough off to see that it's one
				pos = Vector3(0.185 * side, -0.185, -0.45)
				rot = Vector3(0.38, 0.12 * side, 0.0)
			if h == "r" and guns.has("r") and not handler._quick and handler.holding <= 0.0:
				pos = Vector3(0.24, -0.36, -0.5)              # a held blade / hammer sits lower and further out
				rot = Vector3(0.15, 0.1, -0.1)
			if handler.blocking:
				pos = Vector3(0.1 * side, -0.1, -0.3)
				rot = Vector3(0.9, 0.5 * side, 0.4 * side)
			_melee_offsets(h, pos, rot)
			pos = _mpos
			rot = _mrot
		elif key == "" and h == "l" and _hold_l != Vector3.INF:
			# a drawn hand has hold of the gun itself and goes wherever it goes
			pos = gun_pos
			rot = gun_rot
			if handler.hands.r.reloading:
				var f := handler.reload_frac("r")
				pos += Vector3(-0.03, -0.20 * sin(f * PI), 0.10 * sin(f * PI))
		elif key == "" and h == "l":
			# support hand on a two-handed gun
			var rg: Dictionary = handler.wr()
			var hip: Vector3 = rg.get("hip_r", Vector3(0.19, -0.22, -0.42))
			var adsp: Vector3 = aim_at.get("r", Vector3(0.0, -0.15, -0.34))
			var base := hip.lerp(adsp, ads)
			var sup: Vector3 = rg.get("support", Vector3(-0.05, -0.03, -0.2))
			pos = base + sup
			rot = Vector3(0.15, -0.35, 0.25)
			if handler.hands.r.reloading:
				var f := handler.reload_frac("r")
				pos += Vector3(-0.02, -0.18 * sin(f * PI), 0.08 * sin(f * PI))
			if bool(rg.get("no_support", false)) or rg.is_empty() or handler.right == "":
				pos = Vector3(-0.3, -0.45, -0.3)
		else:
			var hip: Vector3 = hd.get("hip_r", Vector3(0.19, -0.22, -0.42))
			var adsp: Vector3 = aim_at.get(h, Vector3(0.0, -0.15, -0.34))
			if handler.left != "":
				hip = Vector3(absf(hip.x) * side, hip.y, hip.z)
				adsp = Vector3(0.11 * side, adsp.y - 0.02, adsp.z - 0.04)
			pos = hip.lerp(adsp, ads)
			var k: float = _kick[h]
			pos.z += k * 0.5
			rot.x += k * 2.2
			if handler.hands[h].reloading:
				var f := handler.reload_frac(h)
				var s := sin(f * PI)
				if hd.get("reload_style", "mag") == "shells":
					s = 0.4 + absf(sin(Time.get_ticks_msec() * 0.012)) * 0.2
				pos.y -= 0.1 * s
				rot += Vector3(-0.3 * s, 0.0, 0.55 * s * side)
			if handler.hands[h].pump > 0.0:
				pos.z += 0.05
			if h == "r" and handler.belt and handler.belt.what != "":       # what they're using comes up in front of them
				var u := handler.belt.done()
				var up := smoothstep(0.0, 0.08, u)
				pos += Vector3(-0.13, 0.05 + sin(Time.get_ticks_msec() * 0.009) * 0.012, 0.03) * up
				rot += Vector3(0.25, 0.5, sin(Time.get_ticks_msec() * 0.006) * 0.08) * up
		var together: bool = h == "r" or key == "" and _hold_l != Vector3.INF and not melee
		if h == "l" and melee and _hold_l != Vector3.INF and handler.item.is_empty():
			pos -= Basis.from_euler(rot) * _hold_l          # it's a hand on its own for the moment
		if h == "r":
			gun_pos = pos
			gun_rot = rot
		pos += bob * (1.0 if together else -1.0) + Vector3(-_sway.x, _sway.y, 0) * (1.0 - ads * 0.7)
		pos.y -= raise * 0.35
		if player.hands_busy():
			pos.y -= 0.5
		rot.x -= raise * 0.6
		if sprint_k > 0.0 and (key != "" or together):
			var lean := side if key != "" else 1.0
			pos += Vector3(-0.04 * lean, -0.06, 0.04)
			rot += Vector3(-0.35, 0.55 * lean, 0.15 * lean)
		a.position = a.position.lerp(pos, minf(delta * (24.0 if a.position.y > -0.45 or not player.hands_busy() else 10.0), 1.0))
		a.rotation = a.rotation.lerp(rot, minf(delta * 20.0, 1.0))
		if _sleeves.has(h):
			_follow_elbow(a, _sleeves[h], side)


## What's between their lips sticks out below the middle of the picture, dips while they draw on it, and is gone with the hand's last move.
func _smokes(u: float) -> void:
	var there := smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.90, 1.0, u))
	_lips.position = Vector3(0.012, lerpf(-0.24, -0.128, there) + sin(u * 17.0) * 0.004, -0.235)
	_lips.rotation = Vector3(0.10 + sin(u * 17.0) * 0.05, PI + 0.10, 0.0)


## The sleeve of an arm that hits runs from the wrist to where the elbow is, however the hand is turned.
func _follow_elbow(a: Node3D, s: Dictionary, side: float) -> void:
	if not is_instance_valid(s.node):
		return
	var from: Vector3 = SWING_FROM[""]
	if _anim.t < 1.0:
		var what := "hook" if str(_anim.name).begins_with("hook") else str(_anim.name)
		if SWING_FROM.has(what) and (side > 0.0) == (_anim.name != "hook_l"):
			from = from.lerp(SWING_FROM[what], sin(float(_anim.t) * PI))
	from.x *= side
	var wrist := a.transform * (s.wrist as Vector3)
	var way := (from - wrist).normalized()
	var turn := a.basis.orthonormalized().inverse() * Basis(Quaternion(Vector3.DOWN, -way)) * Basis.from_scale(s.scale)
	(s.node as Node3D).transform = Transform3D(turn, (s.wrist as Vector3) - turn * (s.down as Vector3))


## How far the head goes down with a blow, in radians.
func nod() -> float:
	if _anim.t >= 1.0 or _anim.name != "headbutt":
		return 0.0
	var u: float = _anim.t
	return (-0.10 * sin(minf(u / 0.3, 1.0) * PI * 0.5) if u < 0.3 else lerpf(-0.10, 0.24, smoothstep(0.3, 0.45, u)) * (1.0 - smoothstep(0.55, 1.0, u))) * float(Game.settings.shake)


var _mpos := Vector3.ZERO
var _mrot := Vector3.ZERO


## Punch and swing offsets for one hand from the current melee animation.
func _melee_offsets(h: String, pos: Vector3, rot: Vector3) -> void:
	_mpos = pos
	_mrot = rot
	if _anim.t >= 1.0 and _charge <= 0.0:
		return
	var u: float = _anim.t
	var k := sin(u * PI)
	var move: String = _anim.name
	var side := 1.0 if h == "r" else -1.0
	var lead := "l" if move in ["jab", "hook_l", "backhand"] else "r"
	if _charge > 0.0 and h == "r":
		_mpos += Vector3(0.05, 0.05, 0.18) * _charge
		_mrot += Vector3(-0.4, 0.3, 0.0) * _charge
		return
	match move:
		"jab", "cross":
			if h == lead:
				_mpos += Vector3(-0.1 * side, 0.06, -0.32) * k
				_mrot += Vector3(-0.2, 0.0, 0.25 * side) * k          # the thumb turns in on the way
		"hook", "hook_l":
			if h == lead:
				_mpos += Vector3(-0.22 * side, 0.08, -0.22) * k
				# a drawn fist stays upright, or its knuckles turn away from what they hit
				_mrot += (Vector3(0.0, 0.75 * side, 0.12 * side) if _sleeves.has(h) else Vector3(0.0, 1.0 * side, -0.6 * side)) * k
		"flail", "flail_l":                 # a wide one from nowhere, which goes on well past the mark and takes the shoulder along
			if (h == "r") == (move == "flail"):
				var a := smoothstep(0.0, 1.0, u)
				_mpos += Vector3(lerpf(0.26, -0.40, a) * side, 0.10 * k, -0.24 * k) * minf(k * 1.6, 1.0)
				_mrot += Vector3(0.0, lerpf(-0.5, 1.1, a) * side, (0.35 if _sleeves.has(h) else -0.6) * side) * minf(k * 1.6, 1.0)
			else:
				_mpos += Vector3(0.10 * side, -0.05, 0.10) * k
		"palms":                            # both at once, from the hip
			_mpos += Vector3(-0.085 * side, 0.05 * k - 0.10 * (1.0 - u) * k, -0.34 * k)
			_mrot += Vector3(-0.35, 0.10 * side, 0.30 * side) * k
		"headbutt":                         # arms wide, forehead first (nod)
			_mpos += Vector3(0.12 * side, -0.10, 0.10) * k
			_mrot += Vector3(0.2, -0.3 * side, 0.0) * k
		"grab":                             # an arm round the neck, the other comes down on it
			k = sin(minf(u * 1.5, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.75, 1.0, u))
			_mpos += (Vector3(-0.1, 0.12 - 0.16 * smoothstep(0.35, 0.6, u), -0.2) if h == "r" else Vector3(0.12, 0.09, -0.24)) * k
			_mrot += (Vector3(-0.3, 0.7, 0.2) if h == "r" else Vector3(0.1, -1.0, 0.4)) * k
		"uppercut":
			if h == "r":
				_mpos += Vector3(-0.08, 0.2, -0.22) * k
				_mrot += Vector3(-0.9, 0.0, 0.0) * k
		"slash_r", "slash":
			if h == "r":
				var a := lerpf(0.9, -1.1, u)
				_mpos = Vector3(0.15 + a * 0.12, -0.15 + k * 0.08, -0.4)
				_mrot = Vector3(0.2, 0.0, a * 0.8)
		"backhand", "slash_l":
			if h == "r":
				var a := lerpf(-1.0, 0.9, u)
				_mpos = Vector3(0.1 + a * 0.12, -0.12, -0.42)
				_mrot = Vector3(0.1, 0.0, a * 0.8 + PI * 0.15)
		"thrust", "stab":
			if h == "r":
				_mpos += Vector3(-0.08, 0.05, -0.38) * k
				_mrot += Vector3(-0.6, 0.0, 0.0) * k
		"overhead", "slam":
			if h == "r":
				_mpos += Vector3(-0.05, 0.25 - u * 0.5, -0.2)
				_mrot += Vector3(lerpf(-1.2, 0.8, u), 0.0, 0.0)


func _sync_env() -> void:
	if player.level == null or player.level.env == null:
		return
	var src := player.level.env.environment
	if _env != null:
		_env.ambient_light_color = src.ambient_light_color                # which changes from one room to the next aboard a ship (Space)
		_env.ambient_light_energy = src.ambient_light_energy * 1.2
		return
	_env = Environment.new()
	_env.background_mode = Environment.BG_CLEAR_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = src.ambient_light_color
	_env.ambient_light_energy = src.ambient_light_energy * 1.2
	_env.tonemap_mode = src.tonemap_mode
	_env.tonemap_exposure = src.tonemap_exposure
	_vcam.environment = _env
