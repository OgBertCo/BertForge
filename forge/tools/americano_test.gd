extends Node3D
## Scripted checks for Chibi no Americano (BERT-FORGE §9.7): every body and sculpt in the game builds
## and holds together, faces, feet, hair and ragdolls behave, first-person arms exist, and the drawn
## level look switches on and off without touching levels that don't ask for it.
##   godot --path . res://forge/tools/americano_test.tscn
## Prints PASS / FAIL per check and exits 1 if any failed.

const MAX_TRIANGLES := 40000

var results := []


func _ready() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.5, 6)
	add_child(cam)
	cam.current = true
	_recipes()
	_kit()
	if Registry.bodies.is_empty():
		print("SKIP  drawn people: this game has no bodies in game/defs/bodies.gd")
	else:
		_guns()
		await _bodies()
		_hands()
		_springs()
		await _ragdoll()
	_still()
	await _look()
	await _start_camera()
	for r in results:
		print(("PASS  " if r[1] else "FAIL  ") + str(r[0]))
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("americano test: %d checks, %d failed" % [results.size(), fails])
	if not Game.args.has("autoshot"):
		get_tree().quit(1 if fails > 0 else 0)


func check(what: String, ok: bool) -> void:
	results.append([what, ok])


## A check that needs a picture or a window. CI has neither (--headless), so there it's left out.
func seen(what: String, ok: bool) -> void:
	if Game.no_screen:
		print("SKIP  ", what.get_slice(" (", 0))
	else:
		check(what, ok)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func names(bad: Array) -> String:
	return "" if bad.is_empty() else ": " + ", ".join(PackedStringArray(bad.map(func(b: Variant) -> String: return str(b))))


# ================================================================== recipes

func _recipes() -> void:
	var bad := []
	for id: String in Registry.bodies:
		for p in AmericanoBody.problems(Registry.body(id)):
			bad.append("%s: %s" % [id, p])
	check("every body recipe is sound" + names(bad), bad.is_empty())
	bad = []
	for id: String in Registry.sculpts:
		for p in AmericanoProp.problems(Registry.sculpt(id)):
			bad.append("%s: %s" % [id, p])
	check("every sculpt recipe is sound" + names(bad), bad.is_empty())
	bad = []
	for id: String in Registry.sculpts:
		if id.begins_with("gun_") and not (Registry.weapons.values() + Registry.enemy_weapons.values() + Registry.abilities.values()).any(func(w: Dictionary) -> bool: return id in ["gun_" + str(w.get("model", "")), "gun_" + str(w.get("lips", ""))]) \
				and not Belt.every_aid().keys().any(func(i: String) -> bool: return "gun_" + str(Belt.aid(i).get("model", i)) == id):
			bad.append(id)
	check("every drawn gun belongs to a weapon, or to something carried like one" + names(bad), bad.is_empty())
	var odd := [0.0, 0.3, 0.5, 0.6, 0.69, 0.9].filter(func(x: float) -> bool:
		var l := AmericanoBody.sleeve_length(x)
		return l > 0.40 and l < 0.72)
	check("no sleeve ends on the elbow", odd.is_empty())


func _guns() -> void:
	var bad := []
	for id: String in Registry.weapons:
		var w := Registry.weapon(id)
		var g := BodyUtil.weapon_model(w, 0.012, true)
		if str(w.get("model", "")) != "" and not g.has_meta("recipe"):
			bad.append(id)
		g.free()
	check("every weapon has a drawn version" + names(bad), bad.is_empty())
	check("a misspelt garment is reported", not AmericanoBody.problems({"wear": [["trowsers", {}]]}).is_empty())
	check("a missing colour is reported", not AmericanoProp.problems({"colors": {}, "parts": [["box", "red", [0, 0, 0], [1, 1, 1]]]}).is_empty())
	bad = []
	for id: String in Registry.cutscenes:
		for s: Array in Registry.cutscene(id).get("steps", []):
			if s[0] == "mood" and not AmericanoCharacter.MOODS.has(s[2]):
				bad.append("%s: %s" % [id, s[2]])
	check("scenes only use moods that exist" + names(bad), bad.is_empty())


## Shapes are closed and face outward: the volume the triangles enclose is positive and about right.
func _kit() -> void:
	var s := AmericanoSculpt.new()
	s.box(Vector3(1, 2, 3), Vector3(0.5, 0.25, 0.75), 0.01)
	var box := _volume(s.mesh(false))
	s = AmericanoSculpt.new()
	s.blob(Vector3.ZERO, Vector3.ONE * 0.5, {"sides": 32, "rows": 20})
	var ball := _volume(s.mesh(false))
	check("a box is solid, right side out (%.3f)" % box, absf(box - 0.75) < 0.02)
	check("a blob is solid, right side out (%.3f)" % ball, absf(ball - 0.5236) < 0.03)


static func _volume(m: ArrayMesh) -> float:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var out := 0.0
	for t in range(0, ix.size(), 3):
		out -= v[ix[t]].dot(v[ix[t + 1]].cross(v[ix[t + 2]])) / 6.0      # clockwise faces: minus
	return out


# ================================================================== bodies

func _bodies() -> void:
	var tall := []
	var floating := []
	var heavy := []
	var armless := []
	var unheld := []
	for id: String in Registry.bodies:
		var c := AmericanoCharacter.create(id)
		add_child(c)
		await get_tree().process_frame
		var box := (c.info.mesh as ArrayMesh).get_aabb()
		if box.size.y < 1.4 or box.size.y > 2.4:
			tall.append("%s %.2f m" % [id, box.size.y])
		if absf(box.position.y) > 0.02:
			floating.append("%s %.3f m" % [id, box.position.y])
		if int(c.info.tris) > MAX_TRIANGLES:
			heavy.append("%s %d" % [id, c.info.tris])
		var arms := BodyUtil.arm_parts(id)
		if arms.is_empty() or (arms.r as Mesh).get_surface_count() == 0 or (arms.l as Mesh).get_surface_count() == 0 or (arms.ink_r as Mesh).get_surface_count() == 0 or (arms.ink_l as Mesh).get_surface_count() == 0:
			armless.append(id)
		var gun := Node3D.new()
		c.attach("hand_r", gun)
		if not gun.is_inside_tree() or gun.global_position.distance_to(c.socket_position("hand_r")) > 0.05 or gun.global_position.x > -0.1:
			unheld.append(id)
		c.queue_free()
	check("bodies stand 1.4 to 2.4 m tall" + names(tall), tall.is_empty())
	check("soles are on the floor" + names(floating), floating.is_empty())
	check("no body is over %d triangles" % MAX_TRIANGLES + names(heavy), heavy.is_empty())
	check("every body has first-person arms, ink and all" + names(armless), armless.is_empty())
	check("every body can hold something in its right hand" + names(unheld), unheld.is_empty())

	var first: String = Registry.bodies.keys()[0]
	var a := AmericanoCharacter.create(first)
	add_child(a)
	a.set_mood("laugh")
	for i in 40:
		a._process(0.02)
	var arc: float = a._face_now.arc
	a.set_mood("no such mood")
	for i in 60:
		a._process(0.02)
	check("moods come and go, and unknown ones are ignored", arc == 1.0 and a._face_now.arc == 0.0 and a.mood == "")
	a.combat = true
	for i in 40:
		a._process(0.02)
	check("a fighter looks determined", float(a._face_now.tilt) > 0.15)
	a.tipsy = 1.0
	for i in 60:
		a._process(0.02)
	check("a drunk one looks it, even in a fight", float(a._face_now.tilt) < -0.1 and float(a._face_now.blush) > 0.5)
	a.tipsy = 0.0
	a.combat = false
	a.talking = true
	var widest := 0.0
	for i in 60:
		a._process(0.02)
		widest = maxf(widest, a._face_now.mouth)
	check("talking moves the mouth", widest > 0.3)
	a.talking = false
	# planted feet: the front sole stays level through a walk
	a.move_speed = 2.2
	var worst := 0.0
	for i in 120:
		a._process(1.0 / 60.0)
		for sd in ["r", "l"]:
			var foot: Node3D = a.parts["foot_" + sd]
			if (a.parts["leg_" + sd] as Node3D).rotation.x < -0.12:
				worst = maxf(worst, absf(foot.global_basis.y.angle_to(Vector3.UP)))
	check("the leading foot lands flat (off by %.0f deg)" % rad_to_deg(worst), worst < deg_to_rad(24))
	# arms swing against the legs
	var against := 0
	var with := 0
	for i in 120:
		a._process(1.0 / 60.0)
		var leg: float = (a.parts.leg_r as Node3D).rotation.x
		var arm: float = (a.parts.arm_r as Node3D).rotation.x
		if absf(leg) > 0.15:
			if signf(leg) != signf(arm):
				against += 1
			else:
				with += 1
	check("arms swing opposite the legs (%d against, %d with)" % [against, with], against > with * 3)
	a.show_body(false)
	check("hiding the body hides its ink", not a.meshes[1].visible)
	a.show_body(true)
	a.set_fade(0.5)
	a.set_tint(Color.RED)
	a.flash()
	check("the body comes back with its ink", a.meshes[1].visible)
	a.queue_free()


## First-person hands are sculpted round whatever they hold: they reach it, close on it, and leave the
## sights alone.
func _hands() -> void:
	var off := []
	var open := []
	for id: String in Registry.sculpts:
		if not id.begins_with("gun_"):
			continue
		var r: Dictionary = Registry.sculpt(id)
		for side in ["r", "l"]:
			if side == "l" and not r.has("support"):
				continue
			var hold: Dictionary = r.get("grip", AmericanoHands.GRIP) if side == "r" else r.support
			var a := AmericanoHands.arm(str(Registry.bodies.keys()[0]), side, hold, Transform3D(), Vector3(0.1 if side == "r" else -0.1, -0.3, 0.4), 1.0)
			var box := (a.mesh as ArrayMesh).get_aabb()
			var at: Array = hold.get("at", [0, 0, 0])
			if (a.ink as Mesh).get_surface_count() == 0 or (a.fore as Mesh).get_surface_count() == 0:
				open.append("%s %s" % [id, side])
			# a hand is about 9 cm across: the middle of what it holds is well inside it
			if not box.grow(-0.012).has_point(Vector3(at[0], at[1], at[2])) or box.get_longest_axis_size() > 0.24:
				off.append("%s %s %s" % [id, side, box])
	check("hands close round every gun's grip and fore-end" + names(off), off.is_empty())
	check("and come with an outline and a sleeve" + names(open), open.is_empty())
	var bad := AmericanoProp.problems({"parts": [["box", "", [0, 0, 0], [1, 1, 1]]], "support": {"kind": "wrongly"}})
	check("a hold that can't be made is reported", bad.any(func(p: String) -> bool: return p.begins_with("support")))


## Hair and cloth end up in the same place whatever the frame rate.
func _springs() -> void:
	var ends := []
	var peaks := []
	for fps in [60, 144, 240]:
		var c := AmericanoCharacter.create(Registry.bodies.keys()[0])
		add_child(c)
		var peak := 0.0
		for i in fps:                        # a second of running, then a third of a second stopped
			c.position.z += 6.0 / fps
			c._trail(1.0 / fps)
			peak = maxf(peak, c._hair.length())
		for i in fps / 3:
			c._trail(1.0 / fps)
		ends.append(c._hair)
		peaks.append(peak)
		c.queue_free()
	var spread := maxf((ends[0] as Vector3).distance_to(ends[1]), (ends[0] as Vector3).distance_to(ends[2]))
	check("hair trails the same at 60, 144 and 240 fps (within %.0f mm)" % (spread * 1000.0), spread < 0.02 and absf(peaks[0] - peaks[2]) < 0.03)
	check("hair trails at all (%.0f mm)" % (float(peaks[0]) * 1000.0), float(peaks[0]) > 0.05)


func _ragdoll() -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	add_child(body)
	var holder := Node3D.new()
	add_child(holder)
	var c := AmericanoCharacter.create(Registry.bodies.keys()[0])
	holder.add_child(c)
	await frames(3)
	var root := c.make_ragdoll(Vector3(2, 2, 0))
	await frames(75)
	var corpse := root.find_children("*", "AmericanoCorpse", true, false) if root else []
	var ok := corpse.size() == 1
	var apart := 0.0
	var low := 9.0
	if ok:
		var bodies: Dictionary = (corpse[0] as AmericanoCorpse).bodies
		for n: String in bodies:
			var p: Vector3 = (bodies[n] as Node3D).global_position
			apart = maxf(apart, p.distance_to((bodies.torso as Node3D).global_position))
			low = minf(low, p.y)
	check("a ragdoll keeps its skin on", ok)
	check("a ragdoll stays in one piece on the floor (%.1f m, %.1f m)" % [apart, low], ok and apart < 1.6 and low > -0.3)
	if root:
		root.queue_free()
	holder.queue_free()
	body.queue_free()


# ================================================================== the drawn level look

static func _small(look := "") -> LevelData:
	var d := LevelData.blank(8, 8)
	d.set_ch(3, 3, 0, "S")
	d.set_ch(5, 7, 0, "[")
	if look != "":
		d.meta["look"] = look
		d.meta["fence"] = true
		d.meta["ground"] = true
	return d


func _look() -> void:
	var plain_shader := VoxLoader.VOXEL_SHADER
	var g := GridLevel.create(_small("americano"))
	add_child(g)
	await frames(2)
	var geo := g.geometry.find_children("Geo_*", "MeshInstance3D", true, false)
	var drawn := geo.all(func(m: MeshInstance3D) -> bool: return (m.mesh.surface_get_material(0) as ShaderMaterial).shader == AmericanoLook.surface_shader())
	check("a level can ask to be drawn", AmericanoLook.active and drawn and VoxLoader.material().shader != plain_shader)
	check("a drawn level gets the ink pass", g.get_node_or_null("InkPass") != null or RenderingServer.get_current_rendering_method() != "forward_plus")
	check("ground and fence are built", g.geometry.get_node_or_null("Ground") != null and g.geometry.get_node_or_null("Fence") != null)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(12, 1, 12), Vector3(12, 1, -40), Layers.SNAG)
	check("the fence stops people but not bullets", not space.intersect_ray(q).is_empty() and Layers.SHOT_MASK & Layers.SNAG == 0)
	# decals have to show on drawn walls and floors, in the light as well as in shadow
	var was: bool = Game.settings.get("blood", true)
	Blood.set_on(true)
	var spot := LevelData.cell_center(2, 2, 0)
	var cam := get_viewport().get_camera_3d()
	var cam_was := cam.global_transform
	cam.global_position = spot + Vector3(0, 3.0, 0.4)
	cam.look_at(spot)
	await _drawn()
	var before := _pixel(cam, spot)
	check("blood in a drawn level is drawn", Blood.style() == "drawn")
	var pool := Blood.pool(g, spot + Vector3.UP * 0.3, 2.0)
	if pool:
		(pool.texture_albedo as ImageTexture).get_size()
		await get_tree().create_timer(1.6).timeout
	var after := _pixel(cam, spot)
	seen("and shows on a drawn floor (%s, then %s)" % [before.to_html(false), after.to_html(false)], after.r > after.g * 2.2 and after.r > after.b * 2.0 and after.r > 0.3)
	Blood.set_on(false)
	await _drawn()
	var gone := _pixel(cam, spot)
	seen("switched off, it's gone from the floor", absf(gone.r - before.r) + absf(gone.g - before.g) + absf(gone.b - before.b) < 0.06)
	Blood.set_on(was)
	cam.global_transform = cam_was
	g.queue_free()
	await frames(2)
	g = GridLevel.create(_small())
	add_child(g)
	await frames(2)
	geo = g.geometry.find_children("Geo_*", "MeshInstance3D", true, false)
	var plain := geo.all(func(m: MeshInstance3D) -> bool: return (m.mesh.surface_get_material(0) as ShaderMaterial).shader == LevelMesher.SURFACE_SHADER)
	check("the next level goes back to plain", not AmericanoLook.active and plain and VoxLoader.material().shader == plain_shader and g.get_node_or_null("InkPass") == null)
	check("plain levels get no ground or fence", g.geometry.get_node_or_null("Ground") == null and g.geometry.get_node_or_null("Fence") == null)
	# the alcove in front of a window has a ceiling
	q = PhysicsRayQueryParameters3D.create(Vector3(16.5, 3.6, 21.4), Vector3(16.5, 12.0, 21.4), Layers.WORLD)
	check("no sky shows above a window", not space.intersect_ray(q).is_empty())
	g.queue_free()
	await frames(2)


## Scenery takes no place in the buffer of values each thing drawn may have for itself.
func _still() -> void:
	var made := 0
	for path: String in ["res://forge/shaders/voxel.gdshader", "res://forge/shaders/americano.gdshader", "res://forge/shaders/americano_ink.gdshader", "res://forge/shaders/americano_voxel.gdshader"]:
		var t := Still.twin(load(path))
		var has := t.get_shader_uniform_list().map(func(u: Dictionary) -> String: return str(u.name))
		made += int(not t.code.contains("instance uniform") and t.code.contains("const float fade = 0.0;") and has.size() == (load(path) as Shader).get_shader_uniform_list().size())
	check("what only stands there has shaders without values of its own", made == 4)
	var s := Shader.new()
	s.code = "shader_type spatial;\ninstance uniform vec4 a : source_color = vec4(1.0);\n\tinstance uniform highp float b;\nuniform float c = 2.0;\nvoid fragment() { ALBEDO = a.rgb * b * c; }\n"
	check("a game's own shader gets one too", Still.twin(s).code == "shader_type spatial;\nconst vec4 a = vec4(1.0);\nconst float b = float(0.0);\nuniform float c = 2.0;\nvoid fragment() { ALBEDO = a.rgb * b * c; }\n")
	s = LevelMesher.SURFACE_SHADER
	check("one that has nothing like that stays as it is", Still.twin(s) == s and Still.twin(AmericanoLook.surface_shader()) == AmericanoLook.surface_shader())
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://forge/shaders/americano_ink.gdshader")
	m.set_shader_parameter("width", 0.02)
	mi.material_override = m
	var had := Still.has_place(mi)
	Still.make(mi)
	var fixed := mi.material_override as ShaderMaterial
	check("a thing can be made still, with what its material was set to", had and not Still.has_place(mi) and fixed != m and is_equal_approx(float(fixed.get_shader_parameter("width")), 0.02))
	Still.wake(mi)
	check("and woken again", mi.material_override == m and Still.has_place(mi))
	mi.free()


func _drawn() -> void:
	if Game.no_screen:
		return
	for i in 4:
		await RenderingServer.frame_post_draw


func _pixel(cam: Camera3D, at: Vector3) -> Color:
	if Game.no_screen:
		return Color.BLACK
	var img := get_viewport().get_texture().get_image()
	var p := cam.unproject_position(at) * Vector2(img.get_size()) / get_viewport().get_visible_rect().size
	return img.get_pixel(clampi(int(p.x), 0, img.get_width() - 1), clampi(int(p.y), 0, img.get_height() - 1))


## Third person opens looking the way the start faces, whichever way that is.
func _start_camera() -> void:
	var bad := []
	for r in 4:
		var p := Node3D.new()
		p.set_script(preload("res://forge/tools/americano_test_target.gd"))
		p.rotation.y = -r * PI / 2.0
		p.set("yaw", p.rotation.y)
		add_child(p)
		var tp := TPCamera.new()
		tp.target = p
		p.add_child(tp)
		tp.set_active(true)
		await frames(2)
		if (-tp.camera.global_basis.z).dot(-p.global_basis.z) < 0.99:
			bad.append("rotation %d" % r)
		p.queue_free()
	check("the third-person camera starts behind the player" + names(bad), bad.is_empty())
