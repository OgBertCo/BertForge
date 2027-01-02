extends RefCounted
## Paints what flies as MagicaVoxel files, front towards +z: the Exoframe and its arms, the machines that guard a wreck, and
## what drifts about one. gen_assets.gd calls this. 0.05 m voxels, except where it says so.

const SHELL := "#e6e2d6"
const STRIPE := "#e0532a"
const ARM := "#f0b02e"
const DARK := "#2b2e37"
const STEEL := "#8b92a0"
const GLOW := "#5fe6ff"


static func save_all(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var made := {"exoframe": exoframe(), "exoframe_glass": exoframe_glass(), "exoframe_cage": exoframe_cage(), "exoframe_upper": upper(), "exoframe_fore": fore(), "exoframe_palm": palm(), "exoframe_finger": finger(),
		"drone": drone(), "hull_gun": hull_gun(), "hull_gun_mount": hull_gun_mount(), "mine": mine(), "power_cell": power_cell(), "cell_socket": cell_socket(), "space_crate": space_crate(), "hull_plate": hull_plate(),
		"engine_grille": engine_grille(), "hack_panel": hack_panel(), "rocket_rack": rocket_rack(), "charge_cell": charge_cell(), "med_box": med_box(), "field_emitter": field_emitter(), "burner_jet": burner_jet(),
		"cutter": cutter(), "warden": warden(), "warden_plate": warden_plate(), "keeper": keeper(), "keeper_plate": keeper_plate(), "drone_rack": drone_rack(), "airlock": airlock()}
	for n: String in made:
		(made[n] as VoxWriter).save("%s/%s.vox" % [dir, n])


const CX := 30.0                       # the middle of the frame

static func _in_egg(x: int, y: int, z: int, c: Vector3, r: Vector3) -> float:
	return Vector3((x + 0.5 - c.x) / r.x, (y + 0.5 - c.y) / r.y, (z + 0.5 - c.z) / r.z).length()


## Where the glass is: an egg of its own, in the front of the other.
const EYE := Vector3(30.0, 30.0, 43.0)
const EYE_R := Vector3(15.5, 17.0, 20.0)

static func _is_glass(x: int, y: int, z: int) -> bool:
	var d := _in_egg(x, y, z, EYE, EYE_R)
	return d <= 1.0 and d > 0.925 and z > 33 and y + (z - 34) * 0.10 > 20.0


static func exoframe() -> VoxWriter:
	var w := VoxWriter.new(60, 54, 76)
	var shell := w.col(SHELL, 0, 0.42, 0.1)
	var seam := w.shade(shell, 0.62)
	var low := w.shade(shell, 0.80)
	var stripe := w.col(STRIPE, 0, 0.4)
	var dark := w.col(DARK, 0, 0.6, 0.3)
	var steel := w.col(STEEL, 0, 0.32, 0.85)
	var pale := w.col("#b9c0cc", 0, 0.28, 0.9)
	var arm := w.col(ARM, 0, 0.45)
	var glow := w.col("#38bfe0", 0.9, 0.3)
	var hot := w.col("#a8f2ff", 1.1, 0.3)
	var screen := w.col("#48ffc8", 1.3, 0.3)
	var amber := w.col("#ffb13c", 1.4, 0.3)
	var lamp := w.col("#fff4cc", 2.2, 0.3)
	var hide := w.col("#59402f", 0, 0.8)
	var red := w.col("#ff3b30", 1.1, 0.35)
	# the pod itself, an egg with a flat belly
	for z in 76:
		for y in 54:
			for x in 60:
				var d := _in_egg(x, y, z, Vector3(CX, 25.0, 36.0), Vector3(19.5, 19.0, 29.0))
				if d <= 1.0 and y > 7:
					w.put(x, y, z, low if y < 15 else shell)
	# the seams between its plates, and one stripe round it
	for z in 76:
		for y in 54:
			for x in 60:
				if w.at(x, y, z) == 0:
					continue
				if z == 20 or z == 33 or y == 15 and z < 40:
					w.paint(x, y, z, seam)
				if z >= 22 and z <= 25:
					w.paint(x, y, z, stripe)
	# room for the pilot, all that's in front of it open
	for z in range(22, 76):
		for y in range(11, 54):
			for x in range(10, 50):
				if _in_egg(x, y, z, EYE, EYE_R - Vector3(1.3, 1.3, 1.3)) <= 1.0 or (z > 33 and y + (z - 34) * 0.10 > 20.0):
					w.erase(x, y, z)
	w.erase_box(18, 12, 26, 41, 30, 50)
	_frame_of_glass(w, dark, false)
	# what they sit on, and in front of
	w.box(20, 11, 26, 39, 12, 46, dark)
	w.rbox(21, 12, 29, 38, 15, 42, hide)
	w.rbox(21, 14, 25, 38, 36, 28, hide)
	w.rbox(25, 36, 25, 34, 41, 28, hide)
	w.box(18, 12, 51, 41, 17, 56, dark)
	w.box(20, 17, 52, 39, 18, 55, dark)
	w.box(21, 18, 52, 27, 18, 54, screen)
	w.box(32, 18, 52, 38, 18, 54, amber)
	for x: int in [18, 40]:                              # a stick for each arm
		w.box(x, 13, 44, x + 1, 19, 45, steel)
		w.box(x, 20, 44, x + 1, 22, 45, red)
	# engines: one each side at the back, with a ring and a nozzle
	for s: int in [-1, 1]:
		var ex := CX + s * 17.5
		w.cyl_z(ex, 27.0, 8.2, 8, 28, dark)
		w.cyl_z(ex, 27.0, 9.0, 12, 24, shell)
		w.cyl_z(ex, 27.0, 9.2, 17, 19, stripe)
		w.cyl_z(ex, 27.0, 7.0, 28, 31, steel)
		w.cyl_z(ex, 27.0, 5.0, 31, 32, dark)
		w.cyl_z(ex, 27.0, 7.2, 3, 8, steel)
		w.cyl_z(ex, 27.0, 5.6, 3, 7, 0)
		w.cyl_z(ex, 27.0, 5.6, 6, 7, glow)
		w.cyl_z(ex, 27.0, 2.6, 5, 7, hot)
		# a small one that turns it: up, down
		w.box(int(ex) - 2, 35, 13, int(ex) + 1, 37, 16, steel)
		w.box(int(ex) - 1, 37, 14, int(ex), 37, 15, glow)
		w.box(int(ex) - 2, 16, 13, int(ex) + 1, 18, 16, steel)
		w.box(int(ex) - 1, 16, 14, int(ex), 16, 15, glow)
	# and the big one in the middle
	w.cyl_z(CX, 22.0, 8.0, 4, 12, dark)
	w.cyl_z(CX, 22.0, 8.6, 1, 5, steel)
	w.cyl_z(CX, 22.0, 6.8, 0, 4, 0)
	w.cyl_z(CX, 22.0, 6.8, 3, 4, glow)
	w.cyl_z(CX, 22.0, 3.4, 2, 4, hot)
	# a rack of rockets on each shoulder
	for s: int in [0, 1]:
		var x0 := 4 if s == 0 else 46
		w.box(12 if s == 0 else 42, 38, 20, 17 if s == 0 else 47, 40, 30, dark)
		w.box(6 if s == 0 else 48, 32, 14, 11 if s == 0 else 53, 37, 30, dark)
		w.rbox(x0, 37, 16, x0 + 9, 46, 42, shell)
		w.box(x0, 41, 17, x0 + 9, 42, 41, stripe)
		w.box(x0 + 1, 38, 42, x0 + 8, 45, 43, dark)
		for a: int in [2, 6]:
			for b: int in [39, 43]:
				w.box(x0 + a, b, 42, x0 + a + 1, b + 1, 44, red)
	# the twin laser under its chin
	for s: int in [-1, 1]:
		var gx := CX + s * 10.0
		w.cyl_z(gx, 8.5, 3.6, 26, 44, dark)
		w.cyl_z(gx, 8.5, 2.0, 44, 66, pale)
		w.cyl_z(gx, 8.5, 2.8, 52, 54, dark)
		w.cyl_z(gx, 8.5, 2.9, 63, 67, dark)
		w.cyl_z(gx, 8.5, 1.3, 66, 67, glow)
	# a lamp, and the joints the arms hang from
	w.rbox(26, 9, 62, 33, 15, 65, dark)
	w.box(27, 10, 65, 32, 14, 66, lamp)
	for s: int in [-1, 1]:
		w.cyl_x(20.0, 38.0, 6.4, 8 if s < 0 else 48, 11 if s < 0 else 51, dark)
		w.cyl_x(20.0, 38.0, 4.4, 5 if s < 0 else 51, 8 if s < 0 else 54, arm)
	# what it stands on
	for x: int in [19, 38]:
		w.box(x, 2, 24, x + 2, 9, 27, steel)
		w.box(x, 2, 44, x + 2, 9, 47, steel)
		w.rbox(x - 1, 0, 16, x + 3, 2, 56, dark)
	# a fin with a light on it
	w.box(29, 34, 10, 30, 50, 20, shell)
	w.box(29, 50, 10, 30, 50, 13, red)
	return w


## What holds the glass: a hoop behind it, and in front of that (`ahead`, a model of its own, which the pilot doesn't see from
## inside) a sill and two ribs that leave the middle free.
static func _frame_of_glass(w: VoxWriter, dark: int, ahead: bool) -> void:
	for z in range(30, 66):
		for y in range(17, 50):
			for x in range(12, 48):
				var d := _in_egg(x, y, z, EYE, EYE_R + Vector3(0.6, 0.6, 0.6))
				if d > 1.0 or d < 0.90:
					continue
				var sill := 20.0 - (z - 34) * 0.10
				if z >= 31 and z <= 34 and y > 18:
					if not ahead:
						w.put(x, y, z, dark)
				elif ahead and z > 33 and y + 0.5 > sill - 2.0 and y + 0.5 <= sill + 1.0:
					w.put(x, y, z, dark)
				elif ahead and z > 33 and y > sill and (absf(x + 0.5 - CX) > 9.0 and absf(x + 0.5 - CX) < 10.9) and d < 0.99:
					w.put(x, y, z, dark)


static func exoframe_cage() -> VoxWriter:
	var w := VoxWriter.new(60, 54, 76)
	_frame_of_glass(w, w.col(DARK, 0, 0.6, 0.3), true)
	return w


static func exoframe_glass() -> VoxWriter:
	var w := VoxWriter.new(60, 54, 76)
	var g := w.col("#9fe4ff", 0, 0.08, 0.0)
	for z in 76:
		for y in 54:
			for x in 60:
				if _is_glass(x, y, z):
					w.put(x, y, z, g)
	return w


## The arms lie along +z, from the joint they hang by: the upper arm first.
static func upper() -> VoxWriter:
	var w := VoxWriter.new(12, 12, 24)
	var arm := w.col(ARM, 0, 0.45)
	var deep := w.shade(arm, 0.7)
	var dark := w.col(DARK, 0, 0.6, 0.3)
	var steel := w.col(STEEL, 0, 0.32, 0.85)
	w.ellipsoid(Vector3(6, 6, 4), Vector3(5, 5, 4), dark)
	w.rbox(2, 2, 6, 9, 9, 20, arm)
	w.box(2, 5, 7, 9, 6, 19, deep)
	w.cyl_z(6.0, 1.5, 1.5, 3, 21, steel)
	w.cyl_z(6.0, 10.5, 1.5, 3, 21, steel)
	w.box(4, 9, 9, 7, 10, 17, dark)
	return w


static func fore() -> VoxWriter:
	var w := VoxWriter.new(16, 16, 26)
	var arm := w.col(ARM, 0, 0.45)
	var deep := w.shade(arm, 0.7)
	var shell := w.col(SHELL, 0, 0.42, 0.1)
	var stripe := w.col(STRIPE, 0, 0.4)
	var dark := w.col(DARK, 0, 0.6, 0.3)
	var steel := w.col(STEEL, 0, 0.32, 0.85)
	w.ellipsoid(Vector3(8, 8, 3.5), Vector3(5, 5, 3.5), dark)
	w.rbox(3, 3, 5, 12, 12, 21, arm)
	w.box(3, 7, 6, 12, 8, 20, deep)
	w.rbox(1, 11, 3, 14, 14, 20, shell)                  # a shield along its back
	w.box(2, 14, 9, 13, 14, 12, stripe)
	w.cyl_z(8.0, 8.0, 5.0, 21, 23, dark)
	w.cyl_z(8.0, 8.0, 3.5, 23, 25, steel)
	w.box(5, 2, 8, 10, 2, 16, steel)
	return w


static func palm() -> VoxWriter:
	var w := VoxWriter.new(14, 14, 7)
	var arm := w.col(ARM, 0, 0.45)
	var dark := w.col(DARK, 0, 0.6, 0.3)
	var steel := w.col(STEEL, 0, 0.32, 0.85)
	var glow := w.col(GLOW, 1.6, 0.3)
	w.cyl_z(7.0, 7.0, 4.0, 0, 2, steel)
	w.cyl_z(7.0, 7.0, 6.4, 2, 5, arm)
	w.cyl_z(7.0, 7.0, 5.0, 5, 6, dark)
	w.cyl_z(7.0, 7.0, 1.8, 6, 6, glow)
	return w


## One finger, hooked inwards (-y), from its knuckle on.
static func finger() -> VoxWriter:
	var w := VoxWriter.new(4, 9, 13)
	var arm := w.col(ARM, 0, 0.45)
	var dark := w.col(DARK, 0, 0.6, 0.3)
	var pale := w.col("#c4cad4", 0, 0.28, 0.9)
	w.box(0, 5, 0, 3, 8, 2, dark)
	w.box(0, 5, 2, 3, 8, 7, arm)
	w.box(0, 4, 7, 3, 7, 9, arm)
	w.box(0, 2, 9, 3, 6, 11, pale)
	w.box(0, 0, 10, 3, 3, 12, pale)
	w.box(1, 0, 12, 2, 1, 12, pale)
	w.erase_box(0, 0, 0, 3, 1, 9)
	return w


# ------------------------------------------------------------------ what guards the wreck

## A ball with one red eye, a ring of thrusters and a gun under each side.
static func drone() -> VoxWriter:
	var w := VoxWriter.new(40, 26, 32)
	var shell := w.col("#5b6472", 0, 0.5, 0.45)
	var pale := w.col("#98a1b0", 0, 0.4, 0.55)
	var dark := w.col("#1f2128", 0, 0.6, 0.3)
	var red := w.col("#ff2d22", 2.6, 0.3)
	var rim := w.col("#ff8a5c", 1.4, 0.3)
	var glow := w.col("#ffa63a", 2.0, 0.3)
	var steel := w.col(STEEL, 0, 0.32, 0.85)
	var c := Vector3(20, 13, 15)
	w.ellipsoid(c, Vector3(9.5, 9.0, 10.0), shell)
	for z in 32:
		for y in 26:
			for x in 40:
				if w.at(x, y, z) != 0 and (y == 13 or x == 20 or x == 19 and z < 15):
					w.paint(x, y, z, dark)
				if w.at(x, y, z) != 0 and y > 17:
					w.paint(x, y, z, pale)
	w.cyl_z(20.0, 13.5, 6.0, 22, 25, dark)
	w.cyl_z(20.0, 13.5, 4.2, 24, 26, red)
	w.cyl_z(20.0, 13.5, 1.6, 26, 26, rim)
	for s: int in [-1, 1]:                                # wings, guns, engines
		var x := 20 + s * 13
		w.box(mini(20 + s * 8, x), 12, 11, maxi(20 + s * 8, x), 14, 18, dark)
		w.rbox(x - 3, 8, 6, x + 2, 18, 20, shell)
		w.box(x - 3, 14, 7, x + 2, 15, 19, pale)
		w.cyl_z(x, 9.0, 1.6, 20, 29, steel)
		w.cyl_z(x, 9.0, 1.0, 29, 30, rim)
		w.cyl_z(x, 13.0, 2.6, 2, 6, dark)
		w.cyl_z(x, 13.0, 1.8, 2, 3, glow)
	w.box(19, 21, 12, 20, 25, 14, dark)
	w.box(19, 25, 12, 20, 25, 13, red)
	return w


## What a gun on a hull turns on.
static func hull_gun_mount() -> VoxWriter:
	var w := VoxWriter.new(40, 14, 40)
	var shell := w.col("#6b7380", 0, 0.55, 0.4)
	var dark := w.col("#23252d", 0, 0.6, 0.3)
	var warn := w.col("#d9a420", 0, 0.5)
	w.cyl_y(20.0, 20.0, 19.0, 0, 4, dark)
	for z in 40:
		for x in 40:
			var r := Vector2(x + 0.5 - 20.0, z + 0.5 - 20.0)
			if r.length() > 16.5 and r.length() <= 19.0 and int((r.angle() + PI) / TAU * 20.0) % 2 == 0:
				w.paint(x, 4, z, warn)
	w.cyl_y(20.0, 20.0, 15.0, 5, 9, shell)
	w.cyl_y(20.0, 20.0, 11.0, 10, 13, dark)
	return w


## And the gun: two barrels, with an eye between them. It nods round the middle of its back half.
static func hull_gun() -> VoxWriter:
	var w := VoxWriter.new(36, 22, 62)
	var shell := w.col("#7c8594", 0, 0.5, 0.45)
	var deep := w.shade(shell, 0.68)
	var dark := w.col("#23252d", 0, 0.6, 0.3)
	var steel := w.col(STEEL, 0, 0.32, 0.85)
	var red := w.col("#ff2d22", 2.4, 0.3)
	var hot := w.col("#ffb070", 0.8, 0.4)
	w.rbox(8, 2, 2, 27, 19, 30, shell)
	w.box(8, 9, 4, 27, 10, 28, deep)
	w.rbox(12, 17, 6, 23, 21, 22, deep)
	w.box(15, 11, 30, 20, 16, 32, dark)
	w.box(16, 12, 32, 19, 15, 32, red)
	for s: int in [0, 1]:
		var x := 5.0 if s == 0 else 31.0
		w.rbox(0 if s == 0 else 26, 3, 8, 9 if s == 0 else 35, 15, 28, deep)
		w.cyl_z(x, 9.0, 3.2, 28, 40, dark)
		w.cyl_z(x, 9.0, 2.0, 40, 58, steel)
		w.cyl_z(x, 9.0, 2.9, 56, 61, dark)
		w.cyl_z(x, 9.0, 1.2, 60, 61, hot)
	return w


## It waits, and blinks.
static func mine() -> VoxWriter:
	var w := VoxWriter.new(30, 30, 30)
	var shell := w.col("#3a3f4a", 0, 0.5, 0.5)
	var steel := w.col(STEEL, 0, 0.32, 0.85)
	var warn := w.col("#d9a420", 0, 0.5)
	var red := w.col("#ff2d22", 3.0, 0.3)
	var c := Vector3(15, 15, 15)
	w.ellipsoid(c, Vector3(9, 9, 9), shell)
	for z in 30:
		for y in 30:
			for x in 30:
				if w.at(x, y, z) != 0 and absi(y - 15) < 2 and (x + z) % 6 < 3:
					w.paint(x, y, z, warn)
	for d: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3(1, 1, 1).normalized(), Vector3(-1, 1, 1).normalized(), Vector3(1, 1, -1).normalized(), Vector3(-1, 1, -1).normalized(),
			Vector3(1, -1, 1).normalized(), Vector3(-1, -1, 1).normalized(), Vector3(1, -1, -1).normalized(), Vector3(-1, -1, -1).normalized()]:
		for i in range(8, 15):
			var p := c + d * i
			var k := red if i > 12 else steel
			for o: Vector3i in [Vector3i.ZERO, Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)]:
				w.put(int(p.x) + o.x - 1, int(p.y) + o.y - 1, int(p.z) + o.z - 1, k)
	return w


## It was made to take hulls apart: a flat body, two engines, and a saw between two prongs.
static func cutter() -> VoxWriter:
	var w := VoxWriter.new(34, 20, 42)
	var shell := w.col("#c98a24", 0, 0.5, 0.3)
	var deep := w.shade(shell, 0.66)
	var dark := w.col("#1f2128", 0, 0.6, 0.3)
	var steel := w.col(STEEL, 0, 0.3, 0.9)
	var edge := w.col("#e8ecf2", 0, 0.2, 0.95)
	var red := w.col("#ff2d22", 2.6, 0.3)
	var glow := w.col("#ffa63a", 2.0, 0.3)
	w.ellipsoid(Vector3(17, 10, 14), Vector3(9.0, 6.5, 12.0), shell)
	for z in 42:
		for y in 20:
			for x in 34:
				if w.at(x, y, z) != 0 and (y == 9 or y == 10):
					w.paint(x, y, z, dark)
				elif w.at(x, y, z) != 0 and (x + z) % 9 < 3 and y > 12:
					w.paint(x, y, z, dark)
	w.box(14, 11, 22, 19, 14, 26, dark)
	w.box(15, 12, 26, 18, 13, 26, red)
	for s: int in [0, 1]:
		var x := 7 if s == 0 else 26
		w.rbox(x - 3, 6, 2, x + 3, 13, 15, deep)
		w.cyl_z(x + 0.5, 10.0, 2.6, 0, 2, dark)
		w.cyl_z(x + 0.5, 10.0, 1.8, 0, 0, glow)
		var px := 10 if s == 0 else 23
		w.box(px - 1, 8, 18, px + 1, 11, 36, steel)
	for x in range(6, 28):                                     # the blade, and its teeth
		for z in range(20, 42):
			var d := Vector2(x + 0.5 - 17.0, z + 0.5 - 31.0)
			var r := d.length()
			if r < 8.6 or r < 10.4 and int((d.angle() + PI) / TAU * 28.0) % 2 == 0:
				w.put(x, 9, z, edge if r > 7.2 else steel)
	w.cyl_y(17.0, 31.0, 2.4, 7, 12, dark)
	return w


## Slow, and it carries rockets. Most of its front is a plate (warden_plate), and behind that it's soft.
static func warden() -> VoxWriter:
	var w := VoxWriter.new(52, 40, 46)
	var shell := w.col("#4a5668", 0, 0.5, 0.4)
	var pale := w.col("#8b97aa", 0, 0.42, 0.5)
	var dark := w.col("#1c1e25", 0, 0.6, 0.3)
	var warn := w.col("#d9a420", 0, 0.5)
	var red := w.col("#ff2d22", 2.8, 0.3)
	var hot := w.col("#ff8a3a", 1.8, 0.3)
	var glow := w.col("#7fc8ff", 2.0, 0.3)
	var steel := w.col(STEEL, 0, 0.32, 0.85)
	w.rbox(14, 8, 8, 37, 31, 34, shell)
	w.rbox(17, 31, 11, 34, 35, 28, pale)
	w.box(14, 18, 8, 37, 20, 34, dark)
	w.rbox(18, 12, 34, 33, 27, 37, dark)                       # what the plate is there for
	w.cyl_z(26.0, 19.5, 5.4, 37, 39, hot)
	w.cyl_z(26.0, 19.5, 2.4, 39, 40, red)
	w.cyl_z(26.0, 19.5, 7.2, 36, 37, steel)
	for s: int in [0, 1]:                                      # a pod of rockets on either side
		var x0 := 1 if s == 0 else 40
		w.rbox(x0, 10, 12, x0 + 10, 29, 38, shell)
		w.box(x0, 24, 12, x0 + 10, 25, 38, warn)
		for i in 4:
			var cx := x0 + 3.0 + (i % 2) * 5.0
			var cy := 14.0 + (i / 2) * 6.0
			w.cyl_z(cx, cy, 2.1, 36, 38, dark)
			w.cyl_z(cx, cy, 1.4, 36, 37, red)
		w.box(11 if s == 0 else 38, 17, 16, 13 if s == 0 else 40, 21, 26, dark)
	for q: Array in [[20, 12], [31, 12], [20, 26], [31, 26]]:
		w.cyl_z(q[0] + 0.5, q[1] + 0.5, 3.6, 2, 8, dark)
		w.cyl_z(q[0] + 0.5, q[1] + 0.5, 2.6, 2, 3, glow)
	w.box(25, 35, 18, 26, 39, 20, steel)
	w.box(25, 39, 18, 26, 39, 20, red)
	return w


static func warden_plate() -> VoxWriter:
	var w := VoxWriter.new(40, 34, 10)
	var shell := w.col("#77859a", 0, 0.45, 0.6)
	var deep := w.shade(shell, 0.62)
	var warn := w.col("#d9a420", 0, 0.5)
	var dark := w.col("#1c1e25", 0, 0.6, 0.3)
	var steel := w.col(STEEL, 0, 0.32, 0.85)
	for x in 40:
		for y in 34:
			var cut := absi(x * 2 - 39) / 2 + absi(y * 2 - 33) / 2
			if cut > 30:
				continue
			var bulge := int(4.0 - pow((x - 19.5) / 20.0, 2.0) * 3.0 - pow((y - 16.5) / 17.0, 2.0) * 2.0)
			for z in range(bulge, bulge + 4):
				w.put(x, y, z + 1, shell if z > bulge else dark)
			if x == 19 or x == 20 or y == 16 or y == 17:
				w.paint(x, y, bulge + 4, deep)
			if cut > 27 and (x + y) % 6 < 3:
				w.paint(x, y, bulge + 4, warn)
	for q: Array in [[9, 8], [29, 8], [9, 24], [29, 24]]:
		w.box(q[0], q[1], 4, q[0] + 1, q[1] + 1, 8, steel)
	return w


## The Custodian: it looked after her for eleven years, and it still does. What covers it are four of keeper_plate().
static func keeper() -> VoxWriter:
	var w := VoxWriter.new(64, 64, 64)
	var shell := w.col("#3c4250", 0, 0.55, 0.45)
	var pale := w.col("#747e90", 0, 0.42, 0.55)
	var dark := w.col("#16181e", 0, 0.6, 0.3)
	var warn := w.col("#d9a420", 0, 0.5)
	var hot := w.col("#ff7a2a", 2.2, 0.3)
	var white := w.col("#ffe2b0", 3.0, 0.3)
	var red := w.col("#ff2d22", 2.8, 0.3)
	var steel := w.col(STEEL, 0, 0.32, 0.85)
	var c := Vector3(32, 32, 32)
	w.ellipsoid(c, Vector3(17, 17, 17), hot)                   # the core, between the ribs that hold it
	w.ellipsoid(c, Vector3(14, 14, 14), white)
	for z in 64:
		for y in 64:
			for x in 64:
				var p := Vector3(x + 0.5, y + 0.5, z + 0.5) - c
				var r := p.length()
				if r > 20.5 or r < 16.5:
					continue
				var a := atan2(p.y, p.x)
				var rib := absf(fposmod(a / (TAU / 8.0) + 0.5, 1.0) - 0.5) * r * 0.78
				if rib < 2.2 or absf(p.z) < 2.5 or p.z > 13.0 or p.z < -12.0:
					w.put(x, y, z, pale if r > 19.4 and rib < 1.0 else shell)
	# the ring round it, with what its plates hang on
	for z in range(28, 36):
		for y in 64:
			for x in 64:
				var r := Vector2(x + 0.5 - 32.0, y + 0.5 - 32.0).length()
				if r > 20.0 and r < 24.5:
					w.put(x, y, z, warn if r > 23.4 and (x + y) % 8 < 4 else dark)
	for k: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		for i in range(23, 29):
			var at := Vector2i(32, 32) + k * i
			w.box(at.x - 3, at.y - 3, 29, at.x + 2, at.y + 2, 34, steel)
	# its eye, and the cutter under it
	w.cyl_z(32.0, 32.0, 11.5, 46, 53, dark)
	w.cyl_z(32.0, 32.0, 9.0, 52, 55, steel)
	w.cyl_z(32.0, 32.0, 6.6, 54, 57, red)
	w.cyl_z(32.0, 32.0, 2.4, 57, 58, white)
	for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		for i in range(0, 14):
			var at := Vector2(32, 32) + k * (9.0 + i * 0.1)
			w.box(int(at.x) - 1, int(at.y) - 1, 48 + i, int(at.x) + 1, int(at.y) + 1, 48 + i, steel)
	# and the engine that keeps it where it is
	w.cyl_z(32.0, 32.0, 12.0, 6, 14, dark)
	w.cyl_z(32.0, 32.0, 9.0, 4, 7, steel)
	w.cyl_z(32.0, 32.0, 7.0, 4, 5, hot)
	return w


## One of the four. It's curved round whatever it covers; its back is towards -z.
static func keeper_plate() -> VoxWriter:
	var w := VoxWriter.new(46, 54, 18)
	var shell := w.col("#8a93a4", 0, 0.45, 0.6)
	var deep := w.shade(shell, 0.62)
	var dark := w.col("#1c1e25", 0, 0.6, 0.3)
	var warn := w.col("#d9a420", 0, 0.5)
	var steel := w.col(STEEL, 0, 0.32, 0.85)
	for x in 46:
		for y in 54:
			var u := (x + 0.5 - 23.0) / 23.0
			var v := (y + 0.5 - 27.0) / 27.0
			if absf(u) + absf(v) > 1.55:
				continue
			var z := 11.0 - u * u * 9.0 - v * v * 2.5
			for k in range(int(z), int(z) + 5):
				w.put(x, y, k, shell if k > int(z) + 1 else dark)
			if x % 15 == 7 or y % 18 == 9:
				w.paint(x, y, int(z) + 4, deep)
			if absf(u) + absf(v) > 1.42 and (x + y) % 8 < 4:
				w.paint(x, y, int(z) + 4, warn)
	w.rbox(18, 22, 0, 27, 31, 12, steel)
	return w


## Where drones hang until somebody sends them: a frame on the wall, its front is +z.
static func drone_rack() -> VoxWriter:
	var w := VoxWriter.new(44, 36, 22)
	var shell := w.col("#4f5866", 0, 0.55, 0.4)
	var dark := w.col("#1b1d24", 0, 0.6, 0.3)
	var warn := w.col("#d9a420", 0, 0.5)
	var steel := w.col(STEEL, 0, 0.32, 0.85)
	var amber := w.col("#ffb13c", 1.6, 0.3)
	w.rbox(0, 0, 0, 43, 35, 4, shell)
	w.box(4, 4, 4, 39, 31, 5, dark)
	for x: int in [0, 40]:
		w.box(x, 0, 4, x + 3, 35, 9, warn)
		w.box(x, 15, 9, x + 3, 19, 20, steel)
	for s: int in [4, 33]:
		w.box(s, 16, 15, s + 6, 18, 18, steel)
	w.box(18, 32, 4, 25, 34, 6, amber)
	return w


## The door to where people lived, a ring to dock on round it. Its front is +z.
static func airlock() -> VoxWriter:
	var w := VoxWriter.new(64, 64, 16)
	var shell := w.col("#d8d4c8", 0, 0.5, 0.2)
	var deep := w.shade(shell, 0.66)
	var dark := w.col("#1b1d24", 0, 0.6, 0.3)
	var red := w.col("#94392c", 0, 0.5)
	var steel := w.col(STEEL, 0, 0.32, 0.85)
	var green := w.col("#7dff8a", 2.0, 0.3)
	for x in 64:
		for y in 64:
			var p := Vector2(x + 0.5 - 32.0, y + 0.5 - 32.0)
			var r := p.length()
			if r < 31.5 and r > 23.0:
				var high := 12 if r < 29.0 and r > 25.0 else 7
				for z in high:
					w.put(x, y, z, shell if z > high - 3 else dark)
				if int((p.angle() + PI) / TAU * 24.0) % 2 == 0:
					w.paint(x, y, high - 1, red)
			elif r <= 23.0:
				for z in range(0, 4):
					w.put(x, y, z, deep if absi(x - 32) < 1 or r > 21.5 else shell)
	for i in 8:
		var d := Vector2.from_angle(TAU * i / 8.0 + PI / 8.0) * 27.0
		w.box(int(32 + d.x) - 2, int(32 + d.y) - 2, 11, int(32 + d.x) + 1, int(32 + d.y) + 1, 15, steel)
	w.box(26, 14, 3, 37, 20, 6, dark)
	w.box(28, 16, 6, 35, 18, 6, green)
	w.box(22, 34, 3, 29, 46, 4, dark)                          # two panes of thick glass
	w.box(34, 34, 3, 41, 46, 4, dark)
	return w


# ------------------------------------------------------------------ what drifts about, and what it's good for

## As big as a fridge, and glows: nobody misses it. It fits into cell_socket().
static func power_cell() -> VoxWriter:
	var w := VoxWriter.new(20, 20, 34)
	var dark := w.col(DARK, 0, 0.6, 0.3)
	var steel := w.col(STEEL, 0, 0.32, 0.85)
	var warn := w.col("#f0b02e", 0, 0.5)
	var glow := w.col("#7dff6a", 2.4, 0.3)
	var deep := w.col("#2bb64a", 1.2, 0.3)
	w.cyl_z(10.0, 10.0, 7.0, 4, 29, glow)
	for z in range(6, 29, 4):
		w.cyl_z(10.0, 10.0, 7.2, z, z, deep)
	w.cyl_z(10.0, 10.0, 9.5, 0, 5, dark)
	w.cyl_z(10.0, 10.0, 9.5, 28, 33, dark)
	w.cyl_z(10.0, 10.0, 9.7, 2, 3, warn)
	w.cyl_z(10.0, 10.0, 9.7, 30, 31, warn)
	for q: Array in [[0, 9], [18, 9], [9, 0], [9, 18]]:
		w.box(q[0], q[1], 4, q[0] + 1, q[1] + 1, 29, steel)
	return w


static func cell_socket() -> VoxWriter:
	var w := VoxWriter.new(34, 34, 16)
	var shell := w.col("#6b7380", 0, 0.55, 0.4)
	var dark := w.col("#1b1d24", 0, 0.6, 0.3)
	var warn := w.col("#d9a420", 0, 0.5)
	var steel := w.col(STEEL, 0, 0.32, 0.85)
	w.rbox(0, 0, 0, 33, 33, 9, shell)
	for x in 34:
		for y in 34:
			if (x < 4 or x > 29 or y < 4 or y > 29) and (x + y) % 8 < 4:
				w.paint(x, y, 9, warn)
	w.cyl_z(17.0, 17.0, 13.0, 9, 13, steel)
	w.cyl_z(17.0, 17.0, 10.6, 2, 13, 0)
	w.cyl_z(17.0, 17.0, 10.6, 1, 2, dark)
	for q: Array in [[16, 2], [16, 30], [2, 16], [30, 16]]:
		w.box(q[0], q[1], 9, q[0] + 1, q[1] + 1, 15, steel)
	return w


## To haul, to throw, and to hide behind.
static func space_crate() -> VoxWriter:
	var w := VoxWriter.new(36, 36, 36)
	var shell := w.col("#3f6a8a", 0, 0.6, 0.2)
	var deep := w.shade(shell, 0.7)
	var edge := w.col("#c9ccd2", 0, 0.45, 0.5)
	var dark := w.col(DARK, 0, 0.6, 0.3)
	w.rbox(1, 1, 1, 34, 34, 34, shell)
	for i in 36:
		for a: int in [0, 1, 2, 33, 34, 35]:
			for b: int in [0, 1, 2, 33, 34, 35]:
				w.put(i, a, b, edge)
				w.put(a, i, b, edge)
				w.put(a, b, i, edge)
	for i in range(6, 30, 6):
		w.paint_box(1, i, 3, 34, i + 1, 34, deep)
		w.paint_box(3, i, 1, 32, i + 1, 34, deep)
	w.box(12, 12, 34, 23, 23, 35, dark)
	w.box(14, 14, 35, 21, 21, 35, w.col("#f0b02e", 0, 0.5))
	return w


## A piece of somebody's hull, torn off.
static func hull_plate() -> VoxWriter:
	var w := VoxWriter.new(50, 40, 7)
	var shell := w.col("#7a6a58", 0, 0.7, 0.3)
	var deep := w.shade(shell, 0.65)
	var burnt := w.col("#211d1c", 0, 0.9)
	var steel := w.col(STEEL, 0, 0.4, 0.8)
	for x in 50:
		for y in 40:
			var e := mini(mini(x, 49 - x), mini(y, 39 - y))
			var bite := 2.0 + VoxWriter.hash3(x / 4, y / 4, 3) * 7.0
			if e < bite:
				continue
			for z in range(2, 5):
				w.put(x, y, z, burnt if e < bite + 1.5 else (deep if x % 12 == 0 or y % 13 == 0 else shell))
			if x % 12 == 6 and e > bite + 2.0:
				w.put(x, y, 1, steel)
				w.put(x, y, 0, steel)
	return w


## Bars across a dead engine.
static func engine_grille() -> VoxWriter:
	var w := VoxWriter.new(64, 64, 6)
	var steel := w.col("#7f8794", 0, 0.45, 0.7)
	var dark := w.col("#2a2c34", 0, 0.7, 0.3)
	var rust := w.col("#8a4a2a", 0, 0.9)
	for x in 64:
		for y in 64:
			var r := Vector2(x + 0.5 - 32.0, y + 0.5 - 32.0).length()
			if r > 32.0:
				continue
			var on := r > 29.0 or x % 10 < 3 and r < 31.0 or y % 20 < 3 and r < 31.0
			if on:
				var c := rust if VoxWriter.hash3(x / 3, y / 3, 1) > 0.72 else (dark if r > 29.0 else steel)
				for z in range(1, 5):
					w.put(x, y, z, c)
	return w


## One of the jets that stand round the throat of an engine: fuel comes in through its foot (-y), fire goes out along +z.
static func burner_jet() -> VoxWriter:
	var w := VoxWriter.new(20, 30, 34)
	var steel := w.col("#9a948c", 0, 0.38, 0.75)
	var pale := w.col("#c9a98a", 0, 0.35, 0.8)
	var burnt := w.col("#4a3a34", 0, 0.8, 0.2)
	var dark := w.col(DARK, 0, 0.6, 0.3)
	var warn := w.col("#d9a420", 0, 0.5)
	var red := w.col("#b03a24", 0, 0.5)
	# its bell, hollow, and blue and brown from the heat towards the rim
	for z in range(14, 34):
		var r := 3.6 + (z - 14) * 0.27
		w.cyl_z(10.0, 20.0, r, z, z, burnt if z > 30 else (pale if z > 25 else steel))
		if z > 17:
			w.cyl_z(10.0, 20.0, r - 1.5, z, z, 0)
	w.cyl_z(10.0, 20.0, 2.0, 14, 18, dark)
	for z: int in [20, 24]:
		for x in 20:
			for y in 30:
				var d := Vector2(x + 0.5 - 10.0, y + 0.5 - 20.0).length()
				var r := 3.6 + (z - 14) * 0.27
				if d <= r + 0.9 and d > r - 0.6:
					w.put(x, y, z, dark)
	# the pump behind it, and two pipes down to the wall
	w.cyl_z(10.0, 20.0, 5.6, 4, 13, dark)
	w.cyl_z(10.0, 20.0, 5.8, 7, 9, warn)
	w.cyl_z(10.0, 20.0, 3.6, 1, 4, steel)
	w.box(5, 3, 5, 14, 15, 12, dark)
	for x: int in [3, 15]:
		w.box(x, 2, 7, x + 1, 19, 8, red)
		w.box(x, 2, 15, x + 1, 17, 16, steel)
	w.rbox(0, 0, 0, 19, 3, 20, dark)
	return w


## What a claw holds on to while it gets a door open.
static func hack_panel() -> VoxWriter:
	var w := VoxWriter.new(26, 30, 9)
	var shell := w.col("#6b7380", 0, 0.55, 0.4)
	var dark := w.col("#1b1d24", 0, 0.5)
	var warn := w.col("#d9a420", 0, 0.5)
	var lit := w.col("#62e6ff", 1.8, 0.3)
	var key := w.col("#c9ccd2", 0, 0.5)
	w.rbox(0, 0, 0, 25, 29, 5, shell)
	w.box(3, 12, 5, 22, 26, 6, dark)
	for y in range(14, 25, 3):
		w.box(5, y, 6, 5 + 6 + int(VoxWriter.hash3(y, 1, 2) * 9.0), y, 6, lit)
	for x in range(4, 21, 5):
		for y: int in [3, 7]:
			w.box(x, y, 5, x + 2, y + 1, 6, key)
	w.box(0, 28, 5, 25, 29, 5, warn)
	return w


static func rocket_rack() -> VoxWriter:
	var w := VoxWriter.new(22, 16, 30)
	var shell := w.col("#4f5a3c", 0, 0.7)
	var pale := w.col("#d8d4c8", 0, 0.5)
	var red := w.col("#ff3b30", 1.4, 0.35)
	var dark := w.col(DARK, 0, 0.6, 0.3)
	w.rbox(0, 0, 3, 21, 4, 26, shell)
	w.box(0, 4, 6, 21, 12, 8, shell)
	w.box(0, 4, 20, 21, 12, 22, shell)
	for x: int in [5, 11, 17]:
		w.cyl_z(x, 8.0, 2.4, 2, 22, pale)
		w.cyl_z(x, 8.0, 2.4, 22, 25, red)
		w.cyl_z(x, 8.0, 1.2, 25, 28, red)
		w.cyl_z(x, 8.0, 1.6, 0, 2, dark)
	return w


## Holds a screen up across a hangar: a foot, three ribs, and what shines between them. Its front is +z.
static func field_emitter() -> VoxWriter:
	var w := VoxWriter.new(30, 30, 24)
	var dark := w.col(DARK, 0, 0.6, 0.3)
	var steel := w.col(STEEL, 0, 0.32, 0.85)
	var hot := w.col("#ff6a2e", 2.6, 0.3)
	var warn := w.col("#d9a420", 0, 0.5)
	w.rbox(2, 2, 0, 28, 28, 5, dark)
	for i in range(2, 28):
		if i % 6 < 3:
			w.paint_box(i, 2, 4, i + 1, 4, 5, warn)
			w.paint_box(i, 26, 4, i + 1, 28, 5, warn)
	w.ellipsoid(Vector3(15, 15, 12), Vector3(6.5, 6.5, 9.0), hot)
	for a in 4:
		var d := Vector2.from_angle(TAU * a / 4.0 + PI * 0.25)
		for z in range(5, 22):
			var r := 10.5 - maxf(z - 12.0, 0.0) * 0.55
			var x := roundi(15.0 + d.x * r)
			var y := roundi(15.0 + d.y * r)
			w.box(x - 1, y - 1, z, x + 2, y + 2, z + 1, steel)
	return w


static func med_box() -> VoxWriter:
	var w := VoxWriter.new(18, 18, 18)
	var white := w.col("#f0ece2", 0, 0.6)
	var edge := w.col(STEEL, 0, 0.4, 0.6)
	var red := w.col("#d8342c", 0.5, 0.5)
	w.rbox(1, 1, 1, 17, 17, 17, white)
	for a: int in [1, 16]:
		for b: int in [1, 16]:
			for i in range(1, 17):
				w.put(i, a, b, edge)
				w.put(a, i, b, edge)
				w.put(a, b, i, edge)
	for q: Array in [[7, 4, 11, 14], [4, 7, 14, 11]]:                # a cross on every side
		w.paint_box(q[0], q[1], 0, q[2], q[3], 18, red)
		w.paint_box(q[0], 0, q[1], q[2], 18, q[3], red)
		w.paint_box(0, q[0], q[1], 18, q[2], q[3], red)
	return w


static func charge_cell() -> VoxWriter:
	var w := VoxWriter.new(16, 24, 16)
	var dark := w.col(DARK, 0, 0.6, 0.3)
	var glow := w.col(GLOW, 2.2, 0.3)
	var steel := w.col(STEEL, 0, 0.32, 0.85)
	w.cyl_y(8.0, 8.0, 5.0, 3, 20, glow)
	w.cyl_y(8.0, 8.0, 7.0, 0, 3, dark)
	w.cyl_y(8.0, 8.0, 7.0, 20, 23, dark)
	for q: Array in [[1, 7], [13, 7], [7, 1], [7, 13]]:
		w.box(q[0], 3, q[1], q[0] + 1, 20, q[1] + 1, steel)
	return w
