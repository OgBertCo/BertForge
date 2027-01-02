extends RefCounted
## Paints the weapons (0.012 m voxels, barrel toward +z, grip at the row's model_origin) and the
## props (0.05 m voxels, standing on y = 0, front toward +z) as MagicaVoxel files.

# ================================================================== weapons

static func weapons(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for n in ["pistol", "smg", "shotgun", "rifle", "rail", "plasma", "crossbow", "grenade_launcher", "rocket", "blade", "hammer", "arc_staff",
			"bandage", "medkit", "shield_cell", "shield_pack"]:
		var w: VoxWriter = (load("res://game/tools/gen_items.gd") as GDScript).call("w_" + n)
		w.save("%s/%s.vox" % [dir, n])
	# one of a kind: the shape of another, in its own colours
	for r: Array in [["magpie", "smg", "#eef0f4", "#ff4fa3", "#1b1c22"], ["mule_kick", "shotgun", "#8a2f24", "#ffc94a", "#d9b25a"], ["undertow", "grenade_launcher", "#33265c", "#b88aff", "#d8d0f0"],
			["stormcaller", "arc_staff", "#23324a", "#ffe66a", "#d8dce8"], ["long_look", "rail", "#24443c", "#7dffb0", "#d8b25a"]]:
		_paint = {"body": r[2], "accent": r[3], "metal": r[4]}
		var w: VoxWriter = (load("res://game/tools/gen_items.gd") as GDScript).call("w_" + r[1])
		_paint = {}
		w.save("%s/%s.vox" % [dir, r[0]])


static var _paint := {}


static func _gun_colors(w: VoxWriter, body := "#2a2d34", accent := "#3de0ff") -> Dictionary:
	var b := w.col(_paint.get("body", body), 0, 0.35, 0.6)
	return {"b": b, "d": w.shade(b, 0.7), "l": w.shade(b, 1.35), "grip": w.col("#16171b", 0, 0.8),
		"metal": w.col(_paint.get("metal", "#9aa0aa"), 0, 0.25, 0.95), "acc": w.col(_paint.get("accent", accent), 1.4, 0.3), "dark": w.col("#0c0c0e", 0, 0.5)}


# what can be carried and used: in the hand it shows its back (low z) to whoever holds it

static func w_bandage() -> VoxWriter:
	var w := VoxWriter.new(9, 9, 9)
	var white := w.col("#f2ead8", 0, 0.95)
	var fold := w.col("#cfc4ac", 0, 0.95)
	var red := w.col("#d8303a", 0, 0.8)
	w.cyl_x(4.0, 4.0, 4.0, 0, 8, white)
	w.cyl_x(4.0, 4.0, 2.6, 0, 8, fold)
	w.cyl_x(4.0, 4.0, 1.4, 0, 8, 0)
	w.box(1, 0, 0, 7, 6, 0, white)                         # the loose end
	w.box(4, 1, 0, 4, 5, 0, red)
	w.box(2, 3, 0, 6, 3, 0, red)
	return w


static func w_medkit() -> VoxWriter:
	var w := VoxWriter.new(22, 18, 9)
	var red := w.col("#c8303a", 0, 0.55)
	var dark := w.shade(red, 0.62)
	var white := w.col("#f6f2ea", 0, 0.6)
	var metal := w.col("#b8bec8", 0, 0.3, 0.9)
	w.rbox(0, 0, 0, 21, 13, 8, red)
	w.box(0, 7, 0, 21, 7, 8, dark)                         # where it opens
	w.box(7, 14, 3, 7, 16, 5, dark)                        # handle
	w.box(14, 14, 3, 14, 16, 5, dark)
	w.box(7, 17, 3, 14, 17, 5, dark)
	for z: int in [0, 8]:
		w.paint_box(6, 1, z, 15, 12, z, white)
		w.paint_box(9, 2, z, 12, 11, z, red)
		w.paint_box(7, 5, z, 14, 8, z, red)
		w.paint_box(2, 6, z, 3, 8, z, metal)
		w.paint_box(18, 6, z, 19, 8, z, metal)
	return w


static func w_shield_cell() -> VoxWriter:
	var w := VoxWriter.new(8, 15, 8)
	var shell := w.col("#2c3a58", 0, 0.4, 0.5)
	var metal := w.col("#c0c8d4", 0, 0.25, 0.9)
	var glow := w.col("#58b8ff", 1.6, 0.3)
	w.cyl_y(3.5, 3.5, 3.6, 0, 1, metal)
	w.cyl_y(3.5, 3.5, 3.1, 2, 11, glow)
	w.cyl_y(3.5, 3.5, 3.6, 12, 13, metal)
	w.cyl_y(3.5, 3.5, 1.6, 14, 14, shell)
	for x: int in [0, 7]:
		w.box(x, 1, 3, x, 12, 4, shell)
	for z: int in [0, 7]:
		w.box(3, 1, z, 4, 12, z, shell)
	return w


static func w_shield_pack() -> VoxWriter:
	var w := VoxWriter.new(24, 24, 11)
	var shell := w.col("#2c3a58", 0, 0.4, 0.5)
	var edge := w.shade(shell, 1.5)
	var glow := w.col("#58b8ff", 1.8, 0.3)
	var metal := w.col("#c0c8d4", 0, 0.25, 0.9)
	w.rbox(0, 0, 1, 23, 20, 9, shell)
	w.box(0, 0, 1, 23, 1, 9, edge)
	w.box(0, 19, 1, 23, 20, 9, edge)
	w.box(8, 21, 4, 8, 22, 6, metal)
	w.box(15, 21, 4, 15, 22, 6, metal)
	w.box(8, 23, 4, 15, 23, 6, metal)
	for z: int in [0, 10]:                                 # a shield, lit, on both sides
		for y in range(3, 18):
			var half := 7 if y > 9 else maxi(y - 2, 0)
			w.box(12 - half, y, z, 11 + half, y, z, glow if half > 0 else 0)
		w.box(11, 6, z, 12, 15, z, metal)
	return w


## A square tube along the barrel, open down the middle and with its corners cut.
static func _frame(w: VoxWriter, x0: int, y0: int, x1: int, y1: int, z0: int, z1: int, c: int) -> void:
	w.box(x0 + 1, y0, z0, x1 - 1, y0, z1, c)
	w.box(x0 + 1, y1, z0, x1 - 1, y1, z1, c)
	w.box(x0, y0 + 1, z0, x0, y1 - 1, z1, c)
	w.box(x1, y0 + 1, z0, x1, y1 - 1, z1, c)


static func w_pistol() -> VoxWriter:
	var w := VoxWriter.new(7, 14, 22)
	var c := _gun_colors(w)
	w.box(2, 0, 3, 4, 7, 8, c.grip)                        # grip
	w.box(1, 7, 1, 5, 12, 21, c.b)                         # slide
	w.box(1, 12, 2, 5, 12, 20, c.l)
	w.box(2, 9, 21, 4, 11, 21, c.dark)                     # muzzle
	w.box(2, 5, 9, 4, 6, 12, c.d)                          # trigger guard
	w.box(3, 13, 3, 3, 13, 3, c.metal)                     # rear sight
	w.box(3, 13, 19, 3, 13, 19, c.acc)                     # glowing front sight
	w.box(1, 10, 14, 1, 10, 18, c.acc)                     # side light strip
	w.box(5, 10, 14, 5, 10, 18, c.acc)
	return w


static func w_smg() -> VoxWriter:
	var w := VoxWriter.new(7, 16, 34)
	var c := _gun_colors(w, "#30343c", "#ffae3d")
	w.box(2, 0, 6, 4, 7, 11, c.grip)
	w.box(1, 7, 2, 5, 13, 30, c.b)
	w.box(2, 0, 14, 4, 6, 18, c.d)                         # magazine
	w.box(2, 8, 30, 4, 11, 33, c.metal)                    # barrel
	w.box(2, 7, 0, 4, 11, 2, c.d)                          # stock stub
	w.box(3, 14, 4, 3, 14, 26, c.l)                        # top rail
	w.box(3, 14, 26, 3, 15, 26, c.acc)
	w.box(1, 9, 20, 1, 10, 27, c.acc)
	return w


static func w_shotgun() -> VoxWriter:
	var w := VoxWriter.new(7, 15, 48)
	var c := _gun_colors(w, "#3a2a20", "#ff6040")
	var wood := w.col("#7a4a2a", 0, 0.8)
	w.box(2, 0, 7, 4, 7, 12, c.grip)
	w.box(1, 2, 0, 5, 8, 7, wood)                          # stock
	w.box(1, 7, 4, 5, 12, 24, c.b)                         # receiver
	w.box(2, 9, 24, 4, 12, 47, c.metal)                    # barrel
	w.box(2, 6, 24, 4, 8, 44, c.d)                         # magazine tube
	w.box(1, 5, 28, 5, 8, 36, wood)                        # pump
	w.box(3, 13, 45, 3, 13, 45, c.acc)                     # bead
	return w


static func w_rifle() -> VoxWriter:
	var w := VoxWriter.new(7, 22, 56)
	var c := _gun_colors(w, "#3a4048", "#ffd060")
	w.box(2, 0, 9, 4, 7, 14, c.grip)
	w.box(1, 4, 0, 5, 11, 8, c.d)                          # stock
	w.box(1, 7, 6, 5, 14, 38, c.b)
	w.box(2, 0, 17, 4, 6, 22, c.d)                         # magazine (curved)
	w.box(2, 0, 22, 4, 2, 23, c.d)
	w.box(2, 9, 38, 4, 12, 55, c.metal)
	w.box(1, 8, 38, 5, 13, 46, c.b)                        # handguard
	w.box(2, 15, 13, 4, 15, 23, c.dark)                    # sight: a mount and an open frame to look through
	_frame(w, 0, 15, 6, 21, 18, 20, c.dark)
	w.box(3, 15, 17, 3, 15, 17, c.acc)
	return w


static func w_rail() -> VoxWriter:
	var w := VoxWriter.new(7, 22, 58)
	var c := _gun_colors(w, "#e0e4ea", "#3de0ff")
	w.box(2, 0, 9, 4, 7, 14, c.grip)
	w.box(1, 4, 0, 5, 12, 8, c.b)
	w.box(1, 7, 6, 5, 14, 30, c.b)
	w.box(2, 10, 30, 4, 12, 57, c.metal)
	for z in range(32, 56, 4):
		w.box(1, 9, z, 5, 13, z + 1, c.acc)                # glowing coils
	_frame(w, 0, 15, 6, 21, 12, 22, c.dark)                # scope: a hollow tube with a lit rim
	_frame(w, 0, 15, 6, 21, 23, 23, c.acc)
	return w


static func w_plasma() -> VoxWriter:
	var w := VoxWriter.new(7, 16, 36)
	var c := _gun_colors(w, "#2a2438", "#b080ff")
	w.box(2, 0, 6, 4, 7, 11, c.grip)
	w.box(1, 7, 2, 5, 13, 26, c.b)
	w.box(2, 8, 14, 4, 12, 22, c.acc)                      # the glowing chamber
	w.box(1, 8, 26, 5, 12, 35, c.d)
	w.box(2, 9, 35, 4, 11, 35, c.acc)
	w.box(3, 14, 4, 3, 14, 24, c.l)
	return w


static func w_crossbow() -> VoxWriter:
	var w := VoxWriter.new(17, 12, 40)
	var c := _gun_colors(w, "#4a3a2a", "#e8e0c8")
	var wood := w.col("#8a5a32", 0, 0.8)
	w.box(7, 0, 7, 9, 5, 12, c.grip)
	w.box(7, 3, 0, 9, 8, 38, wood)                         # stock and rail
	w.box(0, 6, 34, 16, 7, 36, c.metal)                    # limbs
	line_put(w, Vector3(0, 6, 34), Vector3(8, 7, 14), c.acc)   # string
	line_put(w, Vector3(16, 6, 34), Vector3(8, 7, 14), c.acc)
	w.box(8, 9, 14, 8, 9, 38, c.l)                         # bolt
	w.box(8, 10, 2, 8, 11, 6, c.metal)                     # sight
	return w


static func w_grenade_launcher() -> VoxWriter:
	var w := VoxWriter.new(9, 16, 36)
	var c := _gun_colors(w, "#2e3a2a", "#80ff60")
	w.box(3, 0, 6, 5, 7, 11, c.grip)
	w.box(2, 5, 0, 6, 10, 5, c.d)
	w.cyl_z(4.5, 9.5, 4.0, 12, 22, c.b)                    # the drum
	for z in [14, 18]:
		w.cyl_z(4.5, 9.5, 4.2, z, z, c.acc)
	w.cyl_z(4.5, 10.5, 2.2, 22, 35, c.metal)
	w.box(4, 15, 8, 4, 15, 12, c.l)
	return w


static func w_rocket() -> VoxWriter:
	var w := VoxWriter.new(11, 16, 60)
	var c := _gun_colors(w, "#4a4e3a", "#ffa040")
	w.box(4, 0, 12, 6, 6, 17, c.grip)
	w.cyl_z(5.5, 10.0, 4.5, 0, 59, c.b)
	w.cyl_z(5.5, 10.0, 3.0, 0, 59, 0)                      # hollow tube
	w.cyl_z(5.5, 10.0, 4.8, 0, 2, c.d)
	w.cyl_z(5.5, 10.0, 4.8, 56, 59, c.d)
	w.box(5, 14, 20, 5, 15, 30, c.acc)                     # sight
	w.box(4, 4, 24, 6, 6, 30, c.grip)                      # front grip
	return w


static func w_blade() -> VoxWriter:
	var w := VoxWriter.new(5, 8, 64)
	var c := _gun_colors(w, "#1a1a20", "#ff4fa3")
	var steel := w.col("#c8ccd8", 0, 0.15, 1.0)
	w.box(1, 2, 0, 3, 5, 10, c.grip)                       # handle
	for z in range(1, 10, 2):
		w.box(1, 2, z, 3, 5, z, w.col("#ff4fa3", 0.3, 0.6))  # wrap
	w.box(0, 1, 10, 4, 6, 11, c.metal)                     # guard
	w.box(2, 2, 12, 2, 6, 62, steel)                       # blade
	w.box(2, 6, 12, 2, 6, 60, c.acc)                       # glowing edge
	w.box(2, 3, 62, 2, 5, 63, steel)
	return w


static func w_hammer() -> VoxWriter:
	var w := VoxWriter.new(10, 10, 46)
	var c := _gun_colors(w, "#4a4e58", "#ff9a3d")
	w.box(3, 2, 0, 5, 4, 32, c.grip)                       # haft
	for z in range(4, 30, 6):
		w.box(3, 2, z, 5, 4, z + 1, c.metal)
	w.box(0, 0, 32, 9, 9, 44, c.b)                         # head
	w.box(0, 0, 32, 9, 0, 44, c.d)
	w.box(1, 1, 45, 8, 8, 45, c.metal)                     # striking face
	w.box(0, 3, 36, 9, 5, 40, c.acc)                       # pistons glow
	return w


static func w_arc_staff() -> VoxWriter:
	var w := VoxWriter.new(9, 9, 72)
	var c := _gun_colors(w, "#3a3a48", "#60e0ff")
	var brass := w.col("#c8a040", 0, 0.3, 0.9)
	w.box(3, 3, 0, 5, 5, 62, c.b)
	for z in range(12, 60, 10):
		w.box(2, 2, z, 6, 6, z + 1, brass)
	w.box(2, 2, 62, 6, 6, 63, brass)
	line_put(w, Vector3(1, 1, 63), Vector3(1, 1, 68), brass)
	line_put(w, Vector3(7, 7, 63), Vector3(7, 7, 68), brass)
	w.ellipsoid(Vector3(4.5, 4.5, 68), Vector3(3, 3, 3), c.acc)   # the arc orb
	return w


static func line_put(w: VoxWriter, a: Vector3, b: Vector3, c: int) -> void:
	var n := int(ceil(a.distance_to(b) * 2.0)) + 1
	for i in n + 1:
		var p := a.lerp(b, float(i) / float(n))
		w.put(int(round(p.x)), int(round(p.y)), int(round(p.z)), c)


# ================================================================== props

static func props(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for n in ["crate", "crate_stack", "explosive_barrel", "terminal", "reactor_core", "training_dummy",
			"desk", "chair", "couch", "table", "shelf", "locker", "server_rack", "monitor_bank",
			"specimen_tank", "berth", "pipes", "cone", "barrier", "forklift", "bed", "fridge", "vending_machine",
			"counter", "job_board", "save_terminal", "floor_lamp", "neon_sign", "light_post", "planter",
			"tree", "rock", "turret", "campfire", "burn_barrel", "heater", "pine", "fir", "water_tap", "thermos", "ration", "bottle", "bush", "cactus", "sagebrush", "red_rock"]:
		var w: VoxWriter = (load("res://game/tools/gen_items.gd") as GDScript).call("p_" + n)
		w.save("%s/%s.vox" % [dir, n])


static func _wood(w: VoxWriter, hex := "#a0804a") -> Dictionary:
	var a := w.col(hex, 0, 0.85)
	return {"a": a, "d": w.shade(a, 0.75), "l": w.shade(a, 1.15)}


static func p_crate() -> VoxWriter:
	var w := VoxWriter.new(20, 20, 20)
	var c := _wood(w)
	w.box(0, 0, 0, 19, 19, 19, c.a)
	for i in range(0, 20, 5):
		w.paint_box(0, i, 0, 19, i, 19, c.d)
	for e in [0, 19]:
		w.paint_box(e, 0, 0, e, 19, 0, c.d)
		w.paint_box(e, 0, 19, e, 19, 19, c.d)
	line_put(w, Vector3(1, 1, 19), Vector3(18, 18, 19), c.l)
	line_put(w, Vector3(1, 1, 0), Vector3(18, 18, 0), c.l)
	w.box(6, 12, 19, 13, 14, 19, w.col("#202020", 0, 0.8))   # stencil
	return w


static func p_crate_stack() -> VoxWriter:
	var w := VoxWriter.new(40, 40, 30)
	var a := p_crate()
	for o: Vector3i in [Vector3i(0, 0, 5), Vector3i(20, 0, 2), Vector3i(8, 20, 6)]:
		for z in 20:
			for y in 20:
				for x in 20:
					var v := a.at(x, y, z)
					if v != 0:
						w.put(x + o.x, y + o.y, z + o.z, w.col(a.palette[v - 1], 0, 0.85))
	return w


static func p_explosive_barrel() -> VoxWriter:
	var w := VoxWriter.new(16, 22, 16)
	var r := w.col("#c03020", 0, 0.5, 0.4)
	var y := w.col("#ffc94a", 0.2, 0.5)
	w.cyl_y(8, 8, 7.5, 0, 21, r)
	w.cyl_y(8, 8, 7.8, 3, 3, w.shade(r, 0.7))
	w.cyl_y(8, 8, 7.8, 18, 18, w.shade(r, 0.7))
	for yy in range(8, 14):
		for x in 16:
			for z in 16:
				if w.at(x, yy, z) != 0 and (x + yy) % 4 < 2 and (z == 15 or z == 0 or x == 0 or x == 15 or Vector2(x - 7.5, z - 7.5).length() > 6.8):
					w.put(x, yy, z, y)
	w.cyl_y(8, 8, 2, 21, 21, w.col("#202020", 0, 0.5))
	return w


static func p_terminal() -> VoxWriter:
	var w := VoxWriter.new(24, 28, 14)
	var b := w.col("#3a3f4c", 0, 0.4, 0.5)
	var d := w.shade(b, 0.7)
	var s := w.col("#20e0d0", 1.4, 0.2)
	w.box(2, 0, 2, 21, 16, 11, b)
	w.box(0, 16, 0, 23, 18, 13, d)                         # desk top
	w.box(3, 18, 2, 20, 27, 5, b)                          # screen housing
	w.box(4, 19, 6, 19, 26, 6, s)
	w.box(5, 17, 9, 18, 17, 12, w.col("#15171c", 0, 0.6))  # keyboard
	w.box(4, 4, 12, 7, 6, 12, w.col("#ff4a5a", 1.0, 0.4))
	return w


static func p_reactor_core() -> VoxWriter:
	var w := VoxWriter.new(32, 48, 32)
	var b := w.col("#5a5e6a", 0, 0.35, 0.7)
	var d := w.shade(b, 0.7)
	var g := w.col("#ff8a30", 1.6, 0.3)
	w.cyl_y(16, 16, 15, 0, 6, d)
	w.cyl_y(16, 16, 11, 7, 40, b)
	w.cyl_y(16, 16, 12, 7, 9, d)
	for yy in range(12, 38, 6):
		w.cyl_y(16, 16, 11.6, yy, yy + 1, g)
	w.cyl_y(16, 16, 14, 41, 44, d)
	w.cyl_y(16, 16, 5, 45, 47, b)
	return w


static func p_training_dummy() -> VoxWriter:
	var w := VoxWriter.new(16, 38, 10)
	var cl := w.col("#c0a070", 0, 0.9)
	var d := w.shade(cl, 0.8)
	var post := w.col("#5a4a3a", 0, 0.8)
	w.box(6, 0, 3, 9, 14, 6, post)
	w.box(2, 0, 1, 13, 1, 8, post)
	w.box(3, 14, 2, 12, 28, 7, cl)
	w.box(1, 24, 3, 14, 27, 6, cl)                         # arms out
	w.ellipsoid(Vector3(8, 32.5, 4.5), Vector3(3.5, 4, 3.5), cl)
	for yy in range(15, 28, 3):
		w.paint_box(3, yy, 2, 12, yy, 7, d)
	w.box(6, 20, 8, 9, 23, 8, w.col("#e03030", 0, 0.6))    # target
	w.box(7, 21, 9, 8, 22, 9, w.col("#f0f0f0", 0, 0.6))
	return w


static func p_desk() -> VoxWriter:
	var w := VoxWriter.new(36, 16, 20)
	var c := _wood(w, "#8a7a68")
	w.box(0, 14, 0, 35, 15, 19, c.l)
	w.box(1, 0, 1, 10, 13, 18, c.a)
	w.box(33, 0, 1, 34, 13, 18, c.d)
	w.box(2, 9, 19, 9, 10, 19, c.d)
	w.box(2, 4, 19, 9, 5, 19, c.d)
	return w


static func p_chair() -> VoxWriter:
	var w := VoxWriter.new(12, 22, 12)
	var b := w.col("#3a3f4c", 0, 0.7)
	var m := w.col("#9aa0aa", 0, 0.3, 0.9)
	w.box(5, 0, 5, 6, 8, 6, m)
	w.box(1, 0, 5, 10, 0, 6, m)
	w.box(5, 0, 1, 6, 0, 10, m)
	w.box(1, 8, 1, 10, 9, 10, b)
	w.box(1, 10, 1, 10, 21, 2, b)
	return w


static func p_couch() -> VoxWriter:
	var w := VoxWriter.new(40, 18, 18)
	var b := w.col("#5a6a9a", 0, 0.95)
	var d := w.shade(b, 0.8)
	w.box(0, 2, 0, 39, 8, 17, d)
	w.box(0, 8, 0, 39, 17, 5, b)
	w.box(0, 8, 0, 4, 12, 17, b)
	w.box(35, 8, 0, 39, 12, 17, b)
	for x in [5, 15, 25]:
		w.box(x, 8, 6, x + 9, 10, 17, b)
		w.paint_box(x, 10, 6, x, 10, 17, d)
	w.box(1, 0, 1, 2, 1, 2, w.col("#202020"))
	w.box(37, 0, 1, 38, 1, 2, w.col("#202020"))
	return w


static func p_table() -> VoxWriter:
	var w := VoxWriter.new(30, 16, 20)
	var c := _wood(w, "#a08060")
	w.box(0, 14, 0, 29, 15, 19, c.l)
	for p: Vector2i in [Vector2i(1, 1), Vector2i(27, 1), Vector2i(1, 17), Vector2i(27, 17)]:
		w.box(p.x, 0, p.y, p.x + 1, 13, p.y + 1, c.d)
	return w


static func p_shelf() -> VoxWriter:
	var w := VoxWriter.new(36, 40, 12)
	var m := w.col("#7a7e88", 0, 0.4, 0.7)
	for x in [0, 35]:
		w.box(x, 0, 0, x, 39, 11, m)
	for yy in [1, 13, 25, 37]:
		w.box(0, yy, 0, 35, yy + 1, 11, m)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for yy in [3, 15, 27]:
		var x := 2
		while x < 32:
			var bw := rng.randi_range(3, 7)
			var bh := rng.randi_range(4, 9)
			w.box(x, yy, 2, x + bw, yy + bh, 9, w.col(Color.from_hsv(rng.randf(), 0.4, 0.6), 0, 0.85))
			x += bw + 2
	return w


static func p_locker() -> VoxWriter:
	var w := VoxWriter.new(14, 40, 12)
	var m := w.col("#5a7a9a", 0, 0.35, 0.6)
	var d := w.shade(m, 0.7)
	w.box(0, 0, 0, 13, 39, 11, m)
	w.paint_box(6, 1, 11, 7, 38, 11, d)
	for yy in range(30, 36, 2):
		w.paint_box(2, yy, 11, 5, yy, 11, d)
		w.paint_box(8, yy, 11, 11, yy, 11, d)
	w.box(5, 20, 12, 5, 22, 12, w.col("#c0c4cc", 0, 0.3, 0.9))
	w.box(8, 20, 12, 8, 22, 12, w.col("#c0c4cc", 0, 0.3, 0.9))
	return w


static func p_server_rack() -> VoxWriter:
	var w := VoxWriter.new(14, 42, 16)
	var b := w.col("#2a2e38", 0, 0.4, 0.6)
	w.box(0, 0, 0, 13, 41, 15, b)
	for yy in range(3, 40, 3):
		w.box(1, yy, 15, 12, yy + 1, 15, w.shade(b, 1.3))
		for x in range(2, 11, 2):
			if VoxWriter.hash3(x, yy, 1) < 0.5:
				w.put(x, yy, 16 - 1, w.col(["#3de0ff", "#5af08a", "#ffae3d"][(x + yy) % 3], 1.5, 0.3))
	return w


static func p_monitor_bank() -> VoxWriter:
	var w := VoxWriter.new(40, 30, 14)
	var b := w.col("#22252a", 0, 0.5, 0.4)
	w.box(0, 0, 2, 39, 16, 11, b)
	for i in 3:
		var x := 1 + i * 13
		w.box(x, 17, 3, x + 11, 28, 5, b)
		w.box(x + 1, 18, 6, x + 10, 27, 6, w.col(["#60e0ff", "#5af08a", "#ff4fa3"][i], 1.2, 0.2))
	return w


static func p_specimen_tank() -> VoxWriter:
	var w := VoxWriter.new(20, 44, 20)
	var m := w.col("#5a5e6a", 0, 0.35, 0.7)
	var g := w.col("#60ffc0", 0.8, 0.1)
	w.cyl_y(10, 10, 9.5, 0, 5, m)
	w.cyl_y(10, 10, 8, 6, 37, g)
	w.cyl_y(10, 10, 9.5, 38, 43, m)
	w.ellipsoid(Vector3(10, 22, 10), Vector3(3, 6, 3), w.col("#2a5a4a", 0.2, 0.5))
	return w


## Four berths on top of each other, and somebody asleep in each.
static func p_officer_plate() -> VoxWriter:
	var w := VoxWriter.new(26, 28, 8)
	var navy := w.col("#2b3a63", 0, 0.45, 0.5)
	var brass := w.col("#e0b04a", 0.1, 0.35, 0.8)
	var steel := w.col("#9aa5b8", 0, 0.4, 0.7)
	var glow := w.col("#ff5a3a", 2.0, 0.3)
	for x in 26:                                   # bent round whoever wears it
		var back := int(absf(x - 12.5) * absf(x - 12.5) / 40.0)
		var cut := int(maxf(absf(x - 12.5) - 7.0, 0.0) * 0.9)
		w.box(x, cut, 3 - back + 1, x, 27 - cut / 2, 5 - back + 1, navy)
		w.box(x, cut, 5 - back + 1, x, cut + 1, 6 - back + 1, brass)
		w.box(x, 26 - cut / 2, 5 - back + 1, x, 27 - cut / 2, 6 - back + 1, brass)
	for x in [0, 25]:
		w.box(x, 9, 0, x, 23, 3, brass)
	w.box(11, 7, 6, 14, 20, 7, steel)
	w.box(12, 8, 7, 13, 19, 7, glow)
	for p: Vector2i in [Vector2i(5, 8), Vector2i(20, 8), Vector2i(5, 22), Vector2i(20, 22)]:
		w.box(p.x, p.y, 6, p.x + 1, p.y + 1, 6, steel)
	return w


static func p_berth() -> VoxWriter:
	var w := VoxWriter.new(44, 86, 28)
	var shell := w.col("#cfd3d6", 0, 0.5, 0.2)
	var dark := w.col("#232a36", 0, 0.7)
	var glow := w.col("#7fe6ff", 1.3, 0.3)
	var ok := w.col("#6dff8a", 1.6, 0.3)
	var pad := w.col("#e8ecef", 0.1, 0.9)
	w.box(0, 0, 0, 43, 85, 25, shell)
	w.box(0, 0, 26, 43, 1, 27, w.shade(shell, 0.6))
	var people := [["#c98f6a", "#2a1a12", "#3d6c8c"], ["#f0c8a8", "#a8542a", "#8c4a3d"], ["#6a452f", "#15110f", "#4b7350"], ["#e2b48c", "#cfcfd2", "#6a5a8c"]]
	for i in 4:
		var y := 3 + i * 21
		w.erase_box(3, y, 7, 40, y + 16, 27)
		w.box(3, y, 6, 40, y + 16, 6, dark)
		w.box(3, y + 16, 7, 40, y + 16, 8, glow)
		w.box(3, y, 7, 40, y + 1, 24, pad)
		w.box(5, y + 2, 10, 12, y + 4, 20, w.shade(pad, 0.9))
		var who: Array = people[i]
		var skin := w.col(who[0], 0.1, 0.8)
		w.ellipsoid(Vector3(10, y + 7, 15), Vector3(4, 4, 3.6), skin)
		w.ellipsoid(Vector3(7.4, y + 8, 15), Vector3(2.8, 4, 4.2), w.col(who[1], 0, 0.9))
		w.ellipsoid(Vector3(25, y + 4, 15), Vector3(13, 4.4, 6), w.col(who[2], 0.05, 0.95))
		w.box(15, y + 7, 11, 17, y + 7, 19, w.shade(pad, 1.05))
		w.box(0, y + 17, 26, 43, y + 19, 26, w.shade(shell, 0.85))
		w.box(36, y + 18, 27, 38, y + 18, 27, ok)
		w.box(4, y + 18, 27, 14, y + 18, 27, dark)
	return w


static func p_pipes() -> VoxWriter:
	var w := VoxWriter.new(60, 14, 10)
	var m := w.col("#7a8088", 0, 0.35, 0.8)
	var y := w.col("#ffc94a", 0.2, 0.5)
	w.cyl_x(4, 4, 3.5, 0, 59, m)
	w.cyl_x(10, 5, 2.5, 0, 59, w.shade(m, 0.8))
	for x in range(5, 60, 12):
		w.cyl_x(4, 4, 3.9, x, x + 1, y)
	return w


static func p_cone() -> VoxWriter:
	var w := VoxWriter.new(10, 14, 10)
	var o := w.col("#ff7a20", 0, 0.6)
	var wt := w.col("#f0f0f0", 0.2, 0.6)
	w.box(0, 0, 0, 9, 0, 9, w.col("#202020"))
	for yy in range(1, 14):
		var r := lerpf(4.5, 0.8, yy / 13.0)
		w.cyl_y(5, 5, r, yy, yy, wt if yy == 6 or yy == 7 else o)
	return w


static func p_barrier() -> VoxWriter:
	var w := VoxWriter.new(60, 20, 14)
	var c := w.col("#b0b0a8", 0, 0.9)
	for yy in 20:
		var hw := int(lerpf(6.5, 2.5, yy / 19.0))
		w.box(0, yy, 7 - hw, 59, yy, 6 + hw, c)
	for x in range(0, 60, 8):
		w.paint_box(x, 14, 0, x + 3, 16, 13, w.col("#ff4a3a", 0, 0.6))
	return w


static func p_forklift() -> VoxWriter:
	var w := VoxWriter.new(30, 44, 50)
	var y := w.col("#ffc030", 0, 0.5, 0.3)
	var d := w.col("#2a2a2a", 0, 0.6)
	w.box(2, 4, 8, 27, 18, 40, y)
	w.box(4, 18, 10, 25, 20, 30, d)
	for x in [2, 25]:
		w.box(x, 18, 10, x + 2, 42, 12, d)                 # cage
		w.box(x, 18, 28, x + 2, 42, 30, d)
	w.box(2, 42, 10, 27, 43, 30, d)
	for z in [10, 34]:
		w.cyl_x(5, z + 3, 4.5, 0, 4, d)
		w.cyl_x(5, z + 3, 4.5, 25, 29, d)
	w.box(6, 0, 41, 23, 40, 42, d)                         # mast
	w.box(6, 2, 43, 9, 3, 49, w.col("#8a8a8a", 0, 0.3, 0.9))
	w.box(20, 2, 43, 23, 3, 49, w.col("#8a8a8a", 0, 0.3, 0.9))
	return w


static func p_bed() -> VoxWriter:
	var w := VoxWriter.new(26, 14, 44)
	var fr := _wood(w, "#6a4a30")
	var sh := w.col("#e8ecf4", 0, 0.95)
	var bl := w.col("#7a8ac8", 0, 0.95)
	w.box(0, 0, 0, 25, 6, 43, fr.a)
	w.box(0, 0, 0, 25, 13, 2, fr.d)
	w.box(1, 7, 3, 24, 9, 42, sh)
	w.box(1, 9, 3, 24, 10, 8, sh)                          # pillow
	w.box(1, 8, 14, 24, 11, 42, bl)
	w.box(0, 7, 14, 0, 9, 42, bl)
	w.box(25, 7, 14, 25, 9, 42, bl)
	return w


static func p_fridge() -> VoxWriter:
	var w := VoxWriter.new(16, 38, 14)
	var m := w.col("#e0e4ea", 0, 0.3, 0.3)
	var d := w.shade(m, 0.8)
	w.box(0, 0, 0, 15, 37, 13, m)
	w.paint_box(0, 25, 13, 15, 25, 13, d)
	w.box(13, 27, 14, 13, 34, 14, w.col("#9aa0aa", 0, 0.3, 0.9))
	w.box(13, 12, 14, 13, 22, 14, w.col("#9aa0aa", 0, 0.3, 0.9))
	w.box(3, 30, 14, 5, 32, 14, w.col("#ff4fa3", 0, 0.6))  # magnets
	w.box(7, 29, 14, 8, 30, 14, w.col("#3de0ff", 0, 0.6))
	return w


static func p_vending_machine() -> VoxWriter:
	var w := VoxWriter.new(20, 40, 16)
	var r := w.col("#c03050", 0, 0.5, 0.3)
	w.box(0, 0, 0, 19, 39, 15, r)
	w.box(2, 14, 15, 13, 36, 15, w.col("#ffd0e0", 1.0, 0.2))  # lit window
	for yy in range(16, 35, 5):
		for x in range(3, 13, 3):
			w.put(x, yy, 16 - 1, w.col(Color.from_hsv(VoxWriter.hash3(x, yy, 0), 0.7, 0.9), 0.3, 0.6))
	w.box(15, 20, 15, 18, 30, 15, w.col("#202028", 0, 0.5))
	w.box(16, 26, 16 - 1, 17, 28, 15, w.col("#5af08a", 1.2, 0.3))
	w.box(2, 3, 15, 13, 8, 15, w.col("#101014", 0, 0.5))
	return w


static func p_counter() -> VoxWriter:
	var w := VoxWriter.new(60, 22, 16)
	var c := _wood(w, "#8a6a48")
	w.box(0, 0, 0, 59, 19, 15, c.a)
	w.box(0, 20, 0, 59, 21, 15, w.col("#d8d0c4", 0, 0.4))
	for x in range(0, 60, 10):
		w.paint_box(x, 0, 15, x, 19, 15, c.d)
	w.box(44, 22 - 1, 4, 52, 21, 10, w.col("#30343c", 0, 0.4, 0.5))
	return w


static func p_job_board() -> VoxWriter:
	var w := VoxWriter.new(30, 40, 6)
	var f := w.col("#3a4a6a", 0, 0.5, 0.4)
	w.box(13, 0, 2, 16, 18, 3, f)
	w.box(0, 18, 0, 29, 39, 4, f)
	w.box(2, 20, 5, 27, 37, 5, w.col("#14202e", 0.2, 0.4))
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in 5:
		var x := rng.randi_range(3, 21)
		var yy := rng.randi_range(21, 32)
		w.box(x, yy, 5, x + 5, yy + 4, 5, w.col(["#3de0ff", "#ffc94a", "#ff4fa3", "#5af08a"][i % 4], 0.9, 0.3))
	return w


static func p_save_terminal() -> VoxWriter:
	var w := VoxWriter.new(14, 30, 10)
	var b := w.col("#3a6a5a", 0, 0.4, 0.5)
	w.box(2, 0, 2, 11, 22, 8, b)
	w.box(1, 22, 1, 12, 29, 9, w.shade(b, 0.8))
	w.box(3, 23, 9, 10, 28, 9, w.col("#60ffa0", 1.3, 0.2))
	return w


static func p_floor_lamp() -> VoxWriter:
	var w := VoxWriter.new(10, 38, 10)
	var m := w.col("#3a3a40", 0, 0.4, 0.6)
	w.cyl_y(5, 5, 3.5, 0, 1, m)
	w.box(4, 2, 4, 5, 30, 5, m)
	w.cyl_y(5, 5, 4.5, 30, 36, w.col("#ffe0a0", 1.2, 0.6))
	return w


static func p_neon_sign() -> VoxWriter:
	var w := VoxWriter.new(30, 12, 3)
	var n := w.col("#ff4fa3", 2.0, 0.3)
	var b := w.col("#202028", 0, 0.5)
	w.box(0, 0, 0, 29, 11, 0, b)
	# a simple glowing chevron and bar
	line_put(w, Vector3(3, 2, 1), Vector3(8, 6, 1), n)
	line_put(w, Vector3(8, 6, 1), Vector3(3, 10, 1), n)
	w.box(11, 5, 1, 27, 7, 1, n)
	return w


static func p_light_post() -> VoxWriter:
	var w := VoxWriter.new(16, 76, 10)
	var m := w.col("#5a5e68", 0, 0.4, 0.7)
	w.box(6, 0, 3, 9, 72, 6, m)
	w.box(6, 70, 3, 15, 72, 6, m)
	w.box(11, 67, 3, 15, 69, 6, w.col("#fff0d0", 1.6, 0.3))
	return w


static func p_planter() -> VoxWriter:
	var w := VoxWriter.new(16, 24, 16)
	var pot := w.col("#7a6a5a", 0, 0.8)
	var leaf := w.col("#4a8a3a", 0, 0.9)
	var leaf2 := w.col("#6aaa4a", 0, 0.9)
	w.box(1, 0, 1, 14, 8, 14, pot)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 18:
		var p := Vector3(8 + rng.randf_range(-5, 5), 12 + rng.randf_range(-2, 9), 8 + rng.randf_range(-5, 5))
		w.blob(p, Vector3(2.5, 2.5, 2.5), leaf if i % 3 else leaf2)
	return w


static func p_tree() -> VoxWriter:
	var w := VoxWriter.new(50, 90, 50)
	var bark := w.col("#5a4028", 0, 0.9)
	var leaf := w.col("#3a7a30", 0, 0.9)
	var leaf2 := w.col("#5a9a40", 0, 0.9)
	w.cyl_y(25, 25, 3.5, 0, 50, bark)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 40:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0, 18)
		var p := Vector3(25 + cos(a) * r, rng.randf_range(45, 82), 25 + sin(a) * r)
		w.blob(p, Vector3(7, 6, 7), leaf if i % 3 else leaf2)
	return w


## Logs leaning together in a ring of stones.
static func p_campfire() -> VoxWriter:
	var w := VoxWriter.new(26, 14, 26)
	var stone := w.col("#85817c", 0, 0.95)
	var ash := w.col("#3a3634", 0, 1.0)
	var bark := w.col("#5c4230", 0, 0.9)
	var cut := w.col("#b08a5c", 0, 0.85)
	var ember := w.col("#ff6a20", 1.6, 0.9)
	w.cyl_y(13, 13, 9.0, 0, 0, ash)
	for i in 11:
		var a := TAU * i / 11.0
		w.ellipsoid(Vector3(12.5 + cos(a) * 10.0, 1.4, 12.5 + sin(a) * 10.0), Vector3(2.6, 2.3 + 0.7 * (i % 2), 2.6), stone if i % 3 else w.shade(stone, 0.85))
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		var foot := Vector3(12.5 + cos(a) * 7.0, 1.0, 12.5 + sin(a) * 7.0)
		var top := Vector3(12.5 - cos(a) * 1.5, 10.0, 12.5 - sin(a) * 1.5)
		for k in 14:
			var p := foot.lerp(top, k / 13.0)
			w.ellipsoid(p, Vector3(1.5, 1.5, 1.5), cut if k == 13 else (bark if k > 3 else ember if k == 2 else bark))
	return w


static func p_burn_barrel() -> VoxWriter:
	var w := VoxWriter.new(16, 20, 16)
	var r := w.col("#6a4c3c", 0, 0.8, 0.4)
	w.cyl_y(8, 8, 7.5, 0, 19, r)
	for y in 20:
		for x in 16:
			for z in 16:
				if w.at(x, y, z) != 0 and VoxWriter.hash3(x, y, z) < 0.2:
					w.put(x, y, z, w.shade(r, 0.75))
	w.cyl_y(8, 8, 7.8, 6, 6, w.shade(r, 0.65))
	w.cyl_y(8, 8, 7.8, 13, 13, w.shade(r, 0.65))
	for y in range(15, 20):
		for x in range(2, 14):
			for z in range(2, 14):
				if Vector2(x - 7.5, z - 7.5).length() < 5.8:
					w.erase(x, y, z)
	w.cyl_y(8, 8, 5.5, 14, 14, w.col("#ff6a20", 1.8, 0.9))
	for c: Vector3i in [Vector3i(4, 9, 15), Vector3i(8, 10, 15), Vector3i(11, 9, 15), Vector3i(8, 4, 15)]:      # holes to see the glow through
		w.box(c.x, c.y, 14, c.x + 1, c.y + 1, 15, w.col("#ff7a28", 1.6, 0.9))
	return w


## A round iron stove with a pipe going up.
static func p_heater() -> VoxWriter:
	var w := VoxWriter.new(20, 56, 20)
	var iron := w.col("#3c3e46", 0, 0.55, 0.6)
	var trim := w.shade(iron, 1.35)
	var glow := w.col("#ff8432", 2.2, 0.8)
	for p: Vector2i in [Vector2i(4, 4), Vector2i(14, 4), Vector2i(4, 14), Vector2i(14, 14)]:
		w.box(p.x, 0, p.y, p.x + 1, 3, p.y + 1, trim)
	w.cyl_y(10, 10, 8.0, 4, 23, iron)
	w.cyl_y(10, 10, 8.8, 4, 5, trim)
	w.cyl_y(10, 10, 8.8, 22, 23, trim)
	w.cyl_y(10, 10, 2.4, 24, 55, w.shade(iron, 1.15))
	w.cyl_y(10, 10, 3.0, 38, 39, trim)
	w.box(5, 9, 16, 14, 17, 18, trim)
	w.box(6, 10, 18, 13, 16, 18, glow)
	for x in range(7, 13, 2):
		w.box(x, 10, 18, x, 16, 19, iron)
	return w


static func p_pine() -> VoxWriter:
	return _conifer(true)


static func p_fir() -> VoxWriter:
	return _conifer(false)


static func _conifer(snowy: bool) -> VoxWriter:
	var w := VoxWriter.new(44, 100, 44)
	var bark := w.col("#4e3828", 0, 0.9)
	var leaf := w.col("#2e5a42" if snowy else "#3d6e40", 0, 0.95)
	var dark := w.shade(leaf, 0.8)
	var snow := w.col("#e8eef8", 0, 0.9)
	w.cyl_y(22, 22, 2.8, 0, 90, bark)
	for tier in 7:
		var y0 := 16 + tier * 11
		var r0 := 20.0 - tier * 2.5
		for k in 14:
			var r := r0 * (1.0 - k / 15.0)
			for z in 44:
				for x in 44:
					var d := Vector2(x - 21.5, z - 21.5)
					var edge := r * (0.82 + 0.18 * sin(d.angle() * 7.0 + tier * 1.7))
					if d.length() < edge and d.length() > edge - 3.5:
						w.put(x, y0 + k, z, dark if VoxWriter.hash3(x, y0 + k, z) < 0.35 else leaf)
		if not snowy:
			continue
		# what has settled on the branches
		for z in 44:
			for x in 44:
				for y in range(y0 + 13, y0 - 1, -1):
					if w.at(x, y, z) != 0:
						if VoxWriter.hash3(x / 2, tier, z / 2) < 0.55 and w.at(x, y, z) != bark:
							w.put(x, y, z, snow)
						break
	return w


static func p_water_tap() -> VoxWriter:
	var w := VoxWriter.new(18, 26, 18)
	var steel := w.col("#a8b4c0", 0, 0.35, 0.7)
	w.box(2, 0, 0, 15, 12, 9, w.col("#6f7a86", 0, 0.7))
	w.rbox(0, 12, 0, 17, 16, 15, steel)
	w.erase_box(2, 14, 4, 15, 16, 13)
	w.box(2, 13, 4, 15, 13, 13, w.col("#4fb4e0", 0.3, 0.1))
	w.box(8, 17, 1, 9, 24, 2, steel)
	w.box(8, 23, 1, 9, 24, 8, steel)
	w.box(8, 21, 8, 9, 23, 8, steel)
	w.box(5, 18, 1, 6, 19, 2, w.col("#e05048", 0, 0.5))
	w.box(11, 18, 1, 12, 19, 2, w.col("#4878d8", 0, 0.5))
	return w


static func p_thermos() -> VoxWriter:
	var w := VoxWriter.new(8, 17, 8)
	w.cyl_y(4, 4, 3.6, 0, 11, w.col("#c8463c", 0, 0.5))
	w.cyl_y(4, 4, 3.8, 1, 1, w.col("#d8dce4", 0, 0.3, 0.6))
	w.cyl_y(4, 4, 3.8, 10, 10, w.col("#d8dce4", 0, 0.3, 0.6))
	w.cyl_y(4, 4, 3.0, 12, 15, w.col("#d8dce4", 0, 0.3, 0.6))
	return w


static func p_ration() -> VoxWriter:
	var w := VoxWriter.new(14, 9, 10)
	var c := w.col("#a98b54", 0, 0.8)
	w.rbox(0, 0, 0, 13, 7, 9, c)
	w.paint_box(0, 3, 0, 13, 4, 9, w.col("#e8dcb8", 0, 0.8))
	w.box(5, 0, 0, 8, 7, 9, w.shade(c, 0.8))
	return w


static func p_bottle() -> VoxWriter:
	var w := VoxWriter.new(8, 17, 8)
	var blue := w.col("#6cc4ee", 0.25, 0.15)
	w.cyl_y(4, 4, 3.4, 0, 11, blue)
	w.cyl_y(4, 4, 3.6, 5, 8, w.col("#f0f4f8", 0, 0.7))
	w.cyl_y(4, 4, 2.0, 12, 13, blue)
	w.cyl_y(4, 4, 2.0, 14, 15, w.col("#3a78c8", 0, 0.5))
	return w


static func p_rock() -> VoxWriter:
	var w := VoxWriter.new(30, 22, 26)
	var r := w.col("#8a8680", 0, 0.95)
	w.ellipsoid(Vector3(15, 8, 13), Vector3(14, 11, 12), r)
	w.ellipsoid(Vector3(10, 14, 10), Vector3(7, 7, 7), w.shade(r, 1.08))
	for z in 26:
		for y in 22:
			for x in 30:
				if w.at(x, y, z) != 0 and VoxWriter.hash3(x, y, z) < 0.15:
					w.put(x, y, z, w.shade(r, 0.85))
	return w


static func p_bush() -> VoxWriter:
	return _shrub("#4f8a3c", 5, Vector3i(30, 20, 28), 14)


static func p_sagebrush() -> VoxWriter:
	return _shrub("#94a878", 8, Vector3i(28, 12, 24), 12)


static func _shrub(hex: String, seed_: int, size: Vector3i, n: int) -> VoxWriter:
	var w := VoxWriter.new(size.x, size.y, size.z)
	var leaf := w.col(hex, 0, 0.95)
	var light := w.shade(leaf, 1.22)
	var dark := w.shade(leaf, 0.8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for i in n:
		var a := i * TAU * 0.38
		var r := sqrt(float(i) / n) * (size.x * 0.5 - 5.0)
		w.blob(Vector3(size.x * 0.5 + cos(a) * r, (size.y - 6.0) * (1.0 - r / size.x) * rng.randf_range(0.4, 1.0), size.z * 0.5 + sin(a) * r * 0.85), Vector3(5, 4.5, 5), [leaf, light, dark][i % 3])
	return w


static func p_cactus() -> VoxWriter:
	var w := VoxWriter.new(30, 54, 12)
	var g := w.col("#4f8a4a", 0, 0.9)
	var d := w.shade(g, 0.78)
	var pink := w.col("#ff8aa0", 0, 0.8)
	w.cyl_y(15, 6, 4.4, 0, 47, g)
	w.ellipsoid(Vector3(14.5, 47, 5.5), Vector3(4.6, 4, 4.6), g)
	for a: Array in [[1, 24, 36], [-1, 28, 40]]:             # arms: out, and up
		var x := 15 + int(a[0]) * 10
		w.cyl_x(a[1], 6, 2.6, mini(15, x), maxi(15, x), g)
		w.cyl_y(x, 6, 2.6, a[1], a[2], g)
		w.ellipsoid(Vector3(x - 0.5, a[2], 5.5), Vector3(2.8, 2.6, 2.8), g)
	for y in 54:                                             # ribs
		for z in 12:
			for x in 30:
				if w.at(x, y, z) != 0 and (x + z) % 3 == 0:
					w.put(x, y, z, d)
	w.ellipsoid(Vector3(14.5, 51, 5.5), Vector3(2, 1.6, 2), pink)
	return w


static func p_red_rock() -> VoxWriter:
	var w := VoxWriter.new(36, 22, 28)
	var tones: Array[int] = []
	for hex: String in ["#a85c40", "#c47a50", "#b56848", "#d08e60"]:
		tones.append(w.col(hex, 0, 0.95))
	for e: Array in [[Vector3(15, 7, 14), Vector3(14.5, 11, 13)], [Vector3(28, 3, 18), Vector3(7, 7, 7)], [Vector3(11, 14, 12), Vector3(8, 6.5, 8)]]:
		w.ellipsoid(e[0], e[1], tones[0])
	for z in 28:                                             # in layers
		for y in 22:
			for x in 36:
				if w.at(x, y, z) != 0:
					w.put(x, y, z, tones[int((y + sin(x * 0.3) * 1.2 + VoxWriter.hash3(x, y, z) * 0.9) / 3.0) % 4])
	return w


static func p_turret() -> VoxWriter:
	var w := VoxWriter.new(20, 26, 30)
	var m := w.col("#5a5e68", 0, 0.35, 0.7)
	var d := w.shade(m, 0.7)
	var red := w.col("#ff3040", 1.6, 0.2)
	w.cyl_y(10, 15, 9, 0, 4, d)
	w.box(8, 5, 13, 11, 12, 16, m)
	w.box(3, 12, 8, 16, 22, 21, m)
	w.box(4, 15, 22, 15, 19, 22, red)
	w.box(6, 14, 22, 8, 16, 29, d)                         # twin barrels
	w.box(11, 14, 22, 13, 16, 29, d)
	return w
