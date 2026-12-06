extends RefCounted
## Paints every humanoid as one MagicaVoxel file, in two house styles:
##   REALISTIC  36 x 66 x 20 voxels at 0.03 m: grown-up proportions, detailed faces (whites,
##              irises, lashes), layered clothing, neon trims.            -> realistic.rig.json
##   CHIBI      34 x 64 x 22 voxels at 0.031 m: a big head (about a third of the height), block
##              eyes with a glint, strong brows, chunky boots, woven cloth. -> chibi.rig.json
## Characters are spec dictionaries, so new ones are a few lines. Edit the .vox files in
## MagicaVoxel afterwards if you like, keeping body parts inside the rig regions.

# ------------------------------------------------------------------ specs

const REALISTIC := {
	"nova": {"skin": "#c98f6a", "eyes": "#4a2a18", "lips": "#9a5a4a", "hair": "#1a1418", "hair_hi": "#3de0ff",
		"hair_style": "undercut", "top": "jacket", "jacket": "#1c2030", "shirt": "#e6e8f0", "trim": "#3de0ff",
		"pants": "#2c3448", "pockets": true, "shoes": "#eceef2", "sole": "#3de0ff", "gloves": "#20232c", "fingerless": true,
		"lashes": true, "belt": "#3a3020"},
	"silas": {"skin": "#e8c4a8", "eyes": "#3a5a7a", "lips": "#a0706a", "hair": "#cfd4dc", "hair_hi": "#f4f6fa",
		"hair_style": "slick", "top": "coat", "jacket": "#15141c", "shirt": "#2a2430", "trim": "#ff4fa3",
		"collar": true, "pants": "#1a1a22", "shoes": "#0c0c10", "gloves": "#0e0e12", "visor": "#ff4fa3"},
	"director": {"skin": "#a46a48", "eyes": "#2a1a12", "lips": "#7a4a3a", "hair": "#8a8a90", "hair_hi": "#b0b0b8",
		"hair_style": "crop", "top": "suit", "jacket": "#1e2a44", "shirt": "#e8e8ea", "tie": "#d8a830",
		"pants": "#1e2a44", "shoes": "#1a120c", "specs": "#202020", "beard": "#8a8a90"},
	"osei": {"skin": "#5a3a28", "eyes": "#1a120c", "lips": "#6a3a30", "hair": "#141012", "hair_hi": "#2a2228",
		"hair_style": "bun", "top": "labcoat", "jacket": "#eef0f4", "shirt": "#3aa08a", "pants": "#3aa08a",
		"shoes": "#e0e0e0", "lashes": true},
	"trooper": {"robot": true, "armor": "#c8ccd4", "joint": "#2a2d34", "visor": "#ff3040", "accent": "#ff3040"},
	"brute": {"robot": true, "bulky": true, "armor": "#5a5e6a", "joint": "#1e2026", "visor": "#ffae3d", "accent": "#ffae3d"},
}

const CHIBI := {
	"pip": {"skin": "#f2c8a4", "brow": "#a04a10", "hair": "#ff8a2a", "hair_hi": "#ffc060", "hair_style": "spiky",
		"band": "#e03030", "top": "jumpsuit", "cloth": "#ff9a3d", "panel": "#5a5e68", "belt": "#ffc94a", "stripes": true,
		"pants": "#5a5e68", "boots": "#3a3a40", "cuff": "#ff9a3d", "gauntlets": "#4a4e58"},
	"juniper": {"skin": "#8a5a3c", "brow": "#1e3a20", "hair": "#3a9a4a", "hair_hi": "#6ad070", "hair_style": "braids",
		"goggles": "#d8a830", "lens": "#60e0ff", "top": "coverall", "cloth": "#d8b040", "panel": "#a88a30",
		"belt": "#6a4a2a", "pants": "#d8b040", "boots": "#4a3a2a", "cuff": "#6a4a2a", "gloves": "#3a3a42"},
	"bram": {"skin": "#e0b090", "brow": "#5a3a20", "hair": "#5a3a20", "hair_style": "bald", "beard": "#6a4428",
		"top": "apron", "cloth": "#e8e0d0", "panel": "#c04040", "apron": "#7a5a3a", "pants": "#3a3a48",
		"boots": "#2a2020", "cuff": "#3a3030"},
	"tink": {"skin": "#f0d0b8", "brow": "#2a3a7a", "hair": "#4a7ae0", "hair_hi": "#8ab0ff", "hair_style": "messy",
		"top": "hoodie", "cloth": "#8a5ad8", "panel": "#6a3ab0", "pants": "#2a2a38", "boots": "#e8e8ec",
		"cuff": "#b080ff", "headphones": "#20202a"},
	"skitter": {"robot": true, "armor": "#7a808c", "joint": "#22252c", "visor": "#ff3040"},
}

const R_W := 36
const R_H := 66
const R_D := 20
const R_VOX := 0.03
const C_W := 34
const C_H := 64
const C_D := 22
const C_VOX := 0.031


static func generate(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	_save_rig(dir + "/realistic.rig.json", _realistic_rig())
	_save_rig(dir + "/chibi.rig.json", _chibi_rig())
	for n in REALISTIC:
		var w := paint_realistic(REALISTIC[n])
		w.cleanup()
		w.save("%s/%s.vox" % [dir, n])
	for n in CHIBI:
		var w := paint_chibi(CHIBI[n])
		w.cleanup()
		w.save("%s/%s.vox" % [dir, n])


static func _save_rig(path: String, rig: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(rig, "\t"))
	f.close()
	print("  wrote ", path)


## First matching region wins, so forearms and shins come before upper arms and thighs.
static func _realistic_rig() -> Dictionary:
	return {"voxel_size": R_VOX, "root": [18, 0, 10],
		"parts": [
			{"name": "head", "min": [0, 48, 0], "max": [35, 65, 19], "pivot": [18, 48, 10], "parent": "torso"},
			{"name": "forearm_r", "min": [0, 16, 0], "max": [9, 35, 19], "pivot": [7.5, 36, 10], "parent": "arm_r"},
			{"name": "forearm_l", "min": [26, 16, 0], "max": [35, 35, 19], "pivot": [28.5, 36, 10], "parent": "arm_l"},
			{"name": "arm_r", "min": [0, 36, 0], "max": [9, 47, 19], "pivot": [7.5, 45.5, 10], "parent": "torso"},
			{"name": "arm_l", "min": [26, 36, 0], "max": [35, 47, 19], "pivot": [28.5, 45.5, 10], "parent": "torso"},
			{"name": "torso", "min": [10, 26, 0], "max": [25, 47, 19], "pivot": [18, 26, 10], "parent": ""},
			{"name": "shin_r", "min": [0, 0, 0], "max": [17, 12, 19], "pivot": [14, 13, 10], "parent": "leg_r"},
			{"name": "shin_l", "min": [18, 0, 0], "max": [35, 12, 19], "pivot": [22, 13, 10], "parent": "leg_l"},
			{"name": "leg_r", "min": [0, 13, 0], "max": [17, 25, 19], "pivot": [14, 25, 10], "parent": ""},
			{"name": "leg_l", "min": [18, 13, 0], "max": [35, 25, 19], "pivot": [22, 25, 10], "parent": ""},
		],
		"sockets": {"hand_r": {"part": "forearm_r", "pos": [7.5, 23.5, 11.0]}, "hand_l": {"part": "forearm_l", "pos": [28.5, 23.5, 11.0]}}}


static func _chibi_rig() -> Dictionary:
	return {"voxel_size": C_VOX, "root": [17, 0, 11],
		"parts": [
			{"name": "head", "min": [0, 35, 0], "max": [33, 63, 21], "pivot": [17, 35, 11], "parent": "torso"},
			{"name": "forearm_r", "min": [0, 12, 0], "max": [9, 24, 21], "pivot": [7.5, 25, 11], "parent": "arm_r"},
			{"name": "forearm_l", "min": [24, 12, 0], "max": [33, 24, 21], "pivot": [25.5, 25, 11], "parent": "arm_l"},
			{"name": "arm_r", "min": [0, 25, 0], "max": [9, 34, 21], "pivot": [7.5, 32.5, 11], "parent": "torso"},
			{"name": "arm_l", "min": [24, 25, 0], "max": [33, 34, 21], "pivot": [25.5, 32.5, 11], "parent": "torso"},
			{"name": "torso", "min": [10, 19, 0], "max": [23, 34, 21], "pivot": [17, 19, 11], "parent": ""},
			{"name": "shin_r", "min": [0, 0, 0], "max": [16, 9, 21], "pivot": [13.5, 10, 11], "parent": "leg_r"},
			{"name": "shin_l", "min": [17, 0, 0], "max": [33, 9, 21], "pivot": [19.5, 10, 11], "parent": "leg_l"},
			{"name": "leg_r", "min": [0, 10, 0], "max": [16, 18, 21], "pivot": [13.5, 18.5, 11], "parent": ""},
			{"name": "leg_l", "min": [17, 10, 0], "max": [33, 18, 21], "pivot": [19.5, 18.5, 11], "parent": ""},
		],
		"sockets": {"hand_r": {"part": "forearm_r", "pos": [7.5, 14.5, 12.0]}, "hand_l": {"part": "forearm_l", "pos": [25.5, 14.5, 12.0]}}}


# ------------------------------------------------------------------ helpers

static func _mx(w: VoxWriter, x: int) -> int:
	return w.size.x - 1 - x


static func sym(w: VoxWriter, x0: int, y0: int, z0: int, x1: int, y1: int, z1: int, c: int) -> void:
	w.box(x0, y0, z0, x1, y1, z1, c)
	w.box(_mx(w, x0), y0, z0, _mx(w, x1), y1, z1, c)


static func sym_put(w: VoxWriter, x: int, y: int, z: int, c: int) -> void:
	w.put(x, y, z, c)
	w.put(_mx(w, x), y, z, c)


static func sym_paint(w: VoxWriter, x: int, y: int, z: int, c: int) -> void:
	w.paint(x, y, z, c)
	w.paint(_mx(w, x), y, z, c)


## Frontmost voxel at (x, y), or -1.
static func front(w: VoxWriter, x: int, y: int) -> int:
	for z in range(w.size.z - 1, -1, -1):
		if w.at(x, y, z) != 0:
			return z
	return -1


static func face_paint(w: VoxWriter, x: int, y: int, c: int, proud := false) -> void:
	var z := front(w, x, y)
	if z < 0:
		return
	if proud and z + 1 < w.size.z:
		w.put(x, y, z + 1, c)
	else:
		w.put(x, y, z, c)


## Speckles darker / lighter shades over every voxel of colour c (woven, worn look).
static func weave(w: VoxWriter, c: int, dark: int, light: int, density := 0.16, seed := 0) -> void:
	for z in w.size.z:
		for y in w.size.y:
			for x in w.size.x:
				if w.at(x, y, z) != c:
					continue
				var h := VoxWriter.hash3(x + seed, y * 3 + seed, z * 7)
				if h < density * 0.5:
					w.put(x, y, z, dark)
				elif h > 1.0 - density * 0.5:
					w.put(x, y, z, light)


static func recolor(w: VoxWriter, from_c: int, to_c: int, x0: int, x1: int, y0: int, y1: int) -> void:
	for z in w.size.z:
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				if w.at(x, y, z) == from_c:
					w.put(x, y, z, to_c)


static func line(w: VoxWriter, a: Vector3, b: Vector3, c: int) -> void:
	var n := int(ceil(a.distance_to(b) * 2.0)) + 1
	for i in n + 1:
		var p := a.lerp(b, float(i) / float(n))
		w.put(int(round(p.x)), int(round(p.y)), int(round(p.z)), c)


# ================================================================== REALISTIC STYLE

static func paint_realistic(s: Dictionary) -> VoxWriter:
	var w := VoxWriter.new(R_W, R_H, R_D)
	if s.get("robot", false):
		_robot_realistic(w, s)
		return w
	_r_legs(w, s)
	_r_torso(w, s)
	_r_arms(w, s)
	_r_head(w, s)
	_r_hair(w, s)
	return w


static func _r_legs(w: VoxWriter, s: Dictionary) -> void:
	var p := w.col(s.pants, 0, 0.85)
	var pd := w.shade(p, 0.8)
	var pl := w.shade(p, 1.1)
	var shoe := w.col(s.shoes, 0, 0.35, 0.05)
	var shoe_d := w.shade(shoe, 0.75)
	var sole := w.col(s.get("sole", "#0a0a0c"), 0.9 if s.has("sole") else 0.0, 0.8)
	sym(w, 11, 3, 7, 16, 25, 12, p)
	w.box(17, 20, 7, 18, 25, 12, p)                       # crotch
	sym(w, 11, 3, 7, 11, 25, 12, pd)                      # outer side shade
	sym(w, 11, 3, 7, 16, 25, 7, pd)                       # back shade
	for y in range(4, 25):
		sym_put(w, 13, y, 12, pl)                         # front crease
	sym(w, 11, 13, 12, 16, 13, 12, pd)                    # knee fold
	if s.get("pockets", false):
		var pk := w.shade(p, 0.9)
		sym(w, 10, 14, 8, 10, 19, 11, pk)                 # cargo pockets on the thighs
		sym(w, 10, 19, 8, 10, 19, 11, pd)
	# shoes with a toe and a sole
	sym(w, 11, 0, 6, 16, 2, 13, shoe)
	sym(w, 12, 0, 14, 15, 1, 14, shoe)
	sym(w, 11, 0, 6, 16, 0, 14, sole)
	sym(w, 11, 2, 6, 16, 2, 6, shoe_d)
	sym_put(w, 13, 2, 13, w.shade(shoe, 1.2))
	if s.get("top", "") == "coat" or s.get("top", "") == "labcoat":
		var coat := w.col(s.jacket, 0, 0.8)
		var cd := w.shade(coat, 0.85)
		sym(w, 10, 11, 6, 17, 25, 6, cd)                  # coat tails down the back of the legs
		sym(w, 10, 11, 6, 10, 25, 13, cd)
		sym(w, 10, 11, 13, 13, 25, 13, coat)              # front panels, split in the middle
		if s.has("trim"):
			var tr := w.col(s.trim, 1.2, 0.4)
			sym(w, 13, 11, 13, 13, 25, 13, tr)            # neon lining at the split
			sym(w, 10, 11, 6, 17, 11, 13, tr)


static func _r_torso(w: VoxWriter, s: Dictionary) -> void:
	var top: String = s.get("top", "shirt")
	var base := w.col(s.get("jacket", s.get("shirt", "#888888")), 0, 0.75)
	var bd := w.shade(base, 0.82)
	var bl := w.shade(base, 1.1)
	var shirt := w.col(s.get("shirt", "#dddddd"), 0, 0.7)
	w.box(10, 26, 6, 25, 47, 13, base)
	# shoulders rounded, a waist
	w.erase_box(10, 47, 6, 10, 47, 13)
	w.erase_box(25, 47, 6, 25, 47, 13)
	for y in range(30, 36):
		w.erase(10, y, 6)
		w.erase(25, y, 6)
		w.erase(10, y, 13)
		w.erase(25, y, 13)
	w.paint_box(10, 26, 6, 10, 46, 13, bd)
	w.paint_box(25, 26, 6, 25, 46, 13, bd)
	w.paint_box(11, 26, 6, 24, 46, 6, bd)
	match top:
		"jacket":
			# open front: the shirt (a turtleneck) between the panels
			for y in range(27, 48):
				for x in range(15, 21):
					w.put(x, y, 13, shirt)
			w.box(14, 46, 7, 21, 49, 12, shirt)            # roll neck
			w.erase_box(15, 46, 8, 20, 49, 11)
			for y in range(28, 47):
				w.put(14, y, 14, bl)                      # lapel edges standing proud
				w.put(21, y, 14, bl)
			w.box(10, 26, 5, 25, 27, 14, bd)              # ribbed hem
			if s.has("trim"):
				var tr := w.col(s.trim, 1.3, 0.4)
				for y in range(26, 47):
					w.put(14, y, 14, tr)
					w.put(21, y, 14, tr)
				w.box(10, 27, 14, 13, 27, 14, tr)
				w.box(22, 27, 14, 25, 27, 14, tr)
				w.box(11, 44, 5, 24, 44, 5, tr)            # a stripe across the back
		"coat":
			w.box(10, 26, 5, 25, 47, 14, base)
			w.erase_box(16, 26, 14, 19, 47, 14)
			for y in range(26, 47):
				w.put(16, y, 13, shirt)
				w.put(19, y, 13, shirt)
				w.put(17, y, 13, shirt)
				w.put(18, y, 13, shirt)
			var tr := w.col(s.get("trim", "#ff4fa3"), 1.2, 0.4)
			for y in range(26, 47):
				w.put(15, y, 14, tr)
				w.put(20, y, 14, tr)
			w.box(10, 33, 5, 25, 33, 14, bd)              # belt line
			w.box(17, 33, 14, 18, 33, 14, w.col("#c0c4cc", 0.0, 0.3, 0.9))
			if s.get("collar", false):
				w.box(12, 46, 4, 23, 51, 6, base)          # the high collar standing up behind the head
				w.box(11, 46, 6, 12, 50, 12, base)
				w.box(23, 46, 6, 24, 50, 12, base)
				w.box(12, 51, 4, 23, 51, 6, tr)
		"suit":
			for y in range(37, 48):
				var hw := int((y - 36) * 0.45) + 1
				for x in range(18 - hw, 18 + hw):
					w.put(x, y, 13, shirt)
				for k in 2:
					w.put(18 - hw - 1 - k, y, 14, bl if k == 0 else base)
					w.put(18 + hw + k, y, 14, bl if k == 0 else base)
			if s.has("tie"):
				var tie := w.col(s.tie, 0.0, 0.4, 0.2)
				for y in range(36, 47):
					w.put(17, y, 14, tie)
					w.put(18, y, 14, tie)
				w.box(17, 45, 14, 18, 46, 15, tie)
			for y in [34, 30]:
				w.put(17, y, 14, w.col("#d8b040", 0, 0.3, 0.8))
			sym(w, 11, 30, 14, 14, 30, 14, bl)
		"labcoat":
			w.box(10, 26, 5, 25, 47, 14, base)
			for y in range(28, 48):
				var hw := 2 if y < 38 else int((y - 38) * 0.5) + 2
				for x in range(18 - hw, 18 + hw):
					w.put(x, y, 14, shirt)
			sym(w, 11, 30, 15, 13, 33, 15, bl)            # pockets
			w.box(20, 40, 15, 22, 41, 15, w.col("#3a7ae0", 0, 0.5))  # pens
			w.put(21, 40, 15, w.col("#e03030", 0, 0.5))
	if s.has("belt"):
		var belt := w.col(s.belt, 0, 0.5)
		w.box(10, 26, 6, 25, 26, 13, belt)
		w.box(17, 26, 14, 18, 26, 14, w.col("#c0c4cc", 0, 0.3, 0.9))
	weave(w, base, bd, bl, 0.1, 3)


static func _r_arms(w: VoxWriter, s: Dictionary) -> void:
	var sleeve := w.col(s.get("jacket", s.get("shirt", "#888888")), 0, 0.75)
	var sd := w.shade(sleeve, 0.82)
	var skin := w.col(s.skin, 0, 0.7)
	var hand := w.col(s.gloves, 0, 0.5) if s.has("gloves") else skin
	var hd := w.shade(hand, 0.85)
	sym(w, 5, 28, 7, 9, 46, 12, sleeve)
	sym(w, 5, 28, 7, 5, 46, 12, sd)
	sym(w, 5, 28, 7, 9, 46, 7, sd)
	sym(w, 5, 36, 12, 9, 36, 12, sd)                      # elbow crease
	sym(w, 5, 46, 7, 5, 46, 12, 0)
	sym(w, 5, 27, 7, 9, 27, 12, w.col(s.get("shirt", "#dddddd"), 0, 0.7) if s.get("top", "") in ["suit", "coat"] else sd)
	sym(w, 6, 22, 8, 9, 26, 11, hand)
	sym(w, 7, 22, 12, 9, 22, 12, hd)                      # curled fingers
	sym_put(w, 9, 25, 12, hand)                           # thumb
	sym(w, 6, 22, 8, 6, 26, 11, hd)
	if s.get("fingerless", false):
		sym(w, 6, 22, 8, 9, 23, 11, skin)
		sym(w, 7, 22, 12, 9, 22, 12, skin)
	if s.has("trim") and s.get("top", "") == "jacket":
		var tr := w.col(s.trim, 1.2, 0.4)
		sym(w, 5, 28, 12, 9, 28, 12, tr)                  # glowing cuffs
		sym(w, 5, 40, 7, 5, 44, 7, tr)
	if s.has("trim") and s.get("top", "") == "coat":
		var tr2 := w.col(s.trim, 1.2, 0.4)
		sym(w, 5, 27, 7, 9, 27, 12, tr2)


static func _r_head(w: VoxWriter, s: Dictionary) -> void:
	var skin := w.col(s.skin, 0, 0.7)
	var sd := w.shade(skin, 0.87)
	var sdd := w.shade(skin, 0.74)
	var sl := w.shade(skin, 1.06)
	w.box(15, 48, 7, 20, 49, 12, sd)                      # neck
	w.box(12, 50, 4, 23, 61, 15, skin)                    # skull
	for y in range(50, 62):
		w.erase(12, y, 4)
		w.erase(23, y, 4)
		w.erase(12, y, 15)
		w.erase(23, y, 15)
	for x in range(12, 24):
		w.erase(x, 61, 4)
		w.erase(x, 61, 15)
	for z in range(4, 16):
		w.erase(12, 61, z)
		w.erase(23, 61, z)
		w.erase(12, 50, z)
		w.erase(13, 50, z)
		w.erase(22, 50, z)
		w.erase(23, 50, z)
	w.paint_box(12, 50, 4, 23, 52, 15, sd)                # jaw shadow
	w.paint_box(14, 50, 15, 21, 51, 15, skin)
	sym_paint(w, 13, 53, 15, sd)                          # cheekbones
	sym(w, 11, 54, 9, 11, 56, 10, skin)                   # ears
	sym_put(w, 11, 55, 10, sdd)
	w.box(17, 54, 16, 18, 55, 16, skin)                   # nose
	w.put(17, 56, 16, sl)
	w.paint_box(17, 53, 15, 18, 53, 15, sdd)
	var lips := w.col(s.get("lips", "#9b5b52"), 0, 0.6)
	w.paint_box(16, 52, 15, 19, 52, 15, lips)
	sym_paint(w, 16, 52, 15, sdd)
	var white := w.col("#f2efe9", 0, 0.4)
	var iris := w.col(s.get("eyes", "#2a1a12"), 0.05, 0.2)
	var lash := w.col("#120c0a", 0, 0.6)
	sym_paint(w, 14, 56, 15, white)
	sym_paint(w, 15, 56, 15, iris)
	sym_paint(w, 14, 57, 15, lash)
	sym_paint(w, 15, 57, 15, lash)
	if s.get("lashes", false):
		sym_put(w, 13, 57, 15, lash)
	var brow := w.col(s.get("hair", "#202020"), 0, 0.7)
	sym_paint(w, 13, 58, 15, brow)
	sym_paint(w, 14, 58, 15, brow)
	sym_paint(w, 15, 59, 15, brow)
	if s.has("beard"):
		var bc := w.col(s.beard, 0, 0.9)
		w.box(15, 50, 15, 20, 51, 16, bc)
		w.box(16, 53, 16, 19, 53, 16, bc)
		sym(w, 13, 51, 14, 14, 53, 15, bc)
	if s.has("specs"):
		var fr := w.col(s.specs, 0, 0.35, 0.4)
		for sx in [13, 19]:
			w.box(sx, 55, 16, sx + 3, 55, 16, fr)
			w.box(sx, 58, 16, sx + 3, 58, 16, fr)
			w.box(sx, 55, 16, sx, 58, 16, fr)
			w.box(sx + 3, 55, 16, sx + 3, 58, 16, fr)
		w.box(17, 57, 16, 18, 57, 16, fr)
		sym(w, 11, 57, 10, 11, 57, 15, fr)
	if s.has("visor"):
		var vc := w.col(s.visor, 1.4, 0.1, 0.4)
		var vf := w.col("#101014", 0, 0.3, 0.6)
		w.box(12, 55, 16, 23, 57, 16, vc)                 # a wraparound glowing visor band
		w.box(11, 56, 10, 11, 57, 15, vf)
		w.box(24, 56, 10, 24, 57, 15, vf)
		w.box(12, 58, 16, 23, 58, 16, vf)


static func _r_hair(w: VoxWriter, s: Dictionary) -> void:
	var style: String = s.get("hair_style", "crop")
	if style == "bald":
		return
	var h := w.col(s.hair, 0, 0.85)
	var hd := w.shade(h, 0.8)
	var hi := w.col(s.get("hair_hi", s.hair), 0.6 if s.get("hair_hi", "") == "#3de0ff" else 0.0, 0.6)
	match style:
		"crop":
			w.box(12, 60, 4, 23, 62, 15, h)
			w.box(12, 55, 4, 12, 61, 13, h)
			w.box(23, 55, 4, 23, 61, 13, h)
			w.box(13, 52, 3, 22, 61, 3, h)
			w.box(13, 60, 16, 22, 60, 16, h)
			weave(w, h, hd, w.col(s.get("hair_hi", s.hair), 0, 0.7), 0.25, 5)
		"slick":
			# swept straight back, long at the nape, a shine down the middle
			w.box(12, 59, 3, 23, 63, 16, h)
			w.box(11, 54, 4, 12, 62, 12, h)
			w.box(23, 54, 4, 24, 62, 12, h)
			w.box(12, 50, 2, 23, 62, 3, h)
			w.box(13, 47, 2, 22, 50, 3, h)
			w.erase_box(13, 59, 16, 22, 59, 16)
			for z in range(3, 17):
				w.put(17, 63, z, hi)
				w.put(18, 63, z, hi)
			for z in range(4, 16):
				for x in [15, 20]:
					if VoxWriter.hash3(x, 63, z) < 0.5:
						w.put(x, 63, z, hd)
		"undercut":
			# shaved sides, a long top swept over to one side with a coloured streak
			var fade := w.shade(w.col(s.skin, 0, 0.7), 0.75)
			w.paint_box(12, 53, 4, 12, 59, 12, fade)
			w.paint_box(23, 53, 4, 23, 59, 12, fade)
			w.box(12, 60, 3, 23, 63, 16, h)
			w.box(9, 57, 6, 12, 63, 16, h)               # the sweep falling past the left temple
			w.box(9, 55, 12, 11, 58, 16, h)
			w.box(13, 61, 17, 21, 62, 17, h)              # fringe over the forehead
			w.box(13, 52, 3, 22, 60, 3, hd)
			for z in range(3, 17):
				w.put(10, 62, z, hi)
				w.put(11, 63, z, hi)
				w.put(12, 63, z, hi)
			w.put(9, 56, 15, hi)
			w.put(9, 57, 16, hi)
		"bun":
			w.box(12, 59, 4, 23, 62, 15, h)
			w.box(12, 53, 4, 12, 61, 12, h)
			w.box(23, 53, 4, 23, 61, 12, h)
			w.box(13, 50, 3, 22, 61, 3, h)
			w.ellipsoid(Vector3(18, 62, 4), Vector3(3.5, 3.5, 3.5), h)
			w.box(13, 60, 16, 22, 60, 16, h)
			weave(w, h, hd, hi, 0.2, 9)


## Security synthetics: plated limbs, dark joints, a helmet with a glowing visor.
static func _robot_realistic(w: VoxWriter, s: Dictionary) -> void:
	var a := w.col(s.armor, 0, 0.35, 0.5)
	var ad := w.shade(a, 0.8)
	var al := w.shade(a, 1.12)
	var j := w.col(s.joint, 0, 0.6, 0.3)
	var v := w.col(s.visor, 1.6, 0.2)
	var acc := w.col(s.accent, 1.2, 0.3)
	var bulky: bool = s.get("bulky", false)
	var tx0 := 9 if bulky else 10
	var tz0 := 5 if bulky else 6
	var tz1 := 14 if bulky else 13
	# legs: thigh plates, knee joints, shin guards, feet
	sym(w, 11, 2, 7, 16, 12, 12, a)
	sym(w, 12, 13, 8, 15, 14, 11, j)
	sym(w, 11, 15, 7, 16, 25, 12, a)
	sym(w, 11, 15, 7, 11, 25, 12, ad)
	sym(w, 11, 3, 13, 16, 10, 13, al)
	sym(w, 11, 0, 6, 16, 1, 14, j)
	w.box(17, 20, 7, 18, 25, 12, j)
	# torso: chest plate, abdomen joint, back pack
	w.box(tx0, 34, tz0, w.size.x - 1 - tx0, 47, tz1, a)
	w.box(12, 26, 7, 23, 33, 12, j)
	w.box(13, 28, 13, 22, 32, 13, ad)
	w.box(tx0, 34, tz1, w.size.x - 1 - tx0, 34, tz1, ad)
	w.box(14, 40, tz1 + 1, 21, 44, tz1 + 1, al)
	w.box(16, 41, tz1 + 2, 19, 42, tz1 + 2, acc)          # chest light
	w.box(13, 36, tz0 - 2, 22, 46, tz0 - 1, ad)           # backpack
	w.box(15, 38, tz0 - 3, 20, 44, tz0 - 3, acc)
	# arms: shoulder pads, joint elbows, plated forearms, hands
	sym(w, 4 if bulky else 5, 41, 6, 9, 47, 13, al)
	sym(w, 6, 36, 8, 9, 40, 11, j)
	sym(w, 5, 26, 7, 9, 35, 12, a)
	sym(w, 5, 26, 7, 5, 35, 12, ad)
	sym(w, 6, 21, 8, 9, 25, 11, j)
	sym(w, 5, 31, 12, 9, 31, 12, acc)
	# head: a rounded helmet with a visor slit
	w.box(15, 48, 7, 20, 49, 12, j)
	w.box(12, 50, 4, 23, 62, 15, a)
	w.rbox(12, 50, 4, 23, 62, 15, a)
	w.box(13, 55, 16, 22, 57, 16, v)
	w.box(12, 55, 15, 23, 57, 15, j)
	w.box(17, 58, 16, 18, 62, 16, ad)                     # helmet ridge
	w.box(17, 62, 5, 18, 63, 14, al)
	sym(w, 11, 53, 7, 11, 58, 11, ad)                     # ear modules
	sym_put(w, 11, 56, 9, acc)
	weave(w, a, ad, al, 0.06, 11)


# ================================================================== CHIBI STYLE

static func paint_chibi(s: Dictionary) -> VoxWriter:
	var w := VoxWriter.new(C_W, C_H, C_D)
	if s.get("robot", false):
		_robot_chibi(w, s)
		return w
	_c_boots(w, s)
	_c_body(w, s)
	_c_arms(w, s)
	_c_head(w, s)
	_c_hair(w, s)
	_c_extras(w, s)
	return w


static func _c_boots(w: VoxWriter, s: Dictionary) -> void:
	var b := w.col(s.boots, 0, 0.55)
	var bd := w.shade(b, 0.8)
	var bl := w.shade(b, 1.18)
	var cuff := w.col(s.get("cuff", s.boots), 0, 0.6)
	var sole := w.col("#1c1714", 0, 0.9)
	sym(w, 11, 1, 7, 16, 9, 14, b)
	sym(w, 11, 1, 15, 16, 4, 17, b)
	sym(w, 11, 0, 6, 16, 0, 17, sole)
	sym(w, 11, 1, 6, 16, 2, 6, bd)
	for y in range(3, 9):
		sym_put(w, 13, y, 14, bl)
	sym(w, 10, 7, 6, 17, 9, 15, cuff)
	weave(w, b, bd, bl, 0.12, 3)
	var p := w.col(s.pants, 0, 0.85)
	sym(w, 11, 10, 8, 16, 19, 14, p)
	w.box(16, 16, 8, 17, 19, 14, p)
	sym(w, 12, 11, 15, 15, 12, 15, p)                     # knees forward
	weave(w, p, w.shade(p, 0.88), w.shade(p, 1.08), 0.18, 1)


static func _c_body(w: VoxWriter, s: Dictionary) -> void:
	var cl := w.col(s.cloth, 0, 0.9)
	var cd := w.shade(cl, 0.82)
	var clt := w.shade(cl, 1.1)
	var panel := w.col(s.get("panel", s.cloth), 0, 0.85)
	w.box(10, 19, 7, 23, 34, 15, cl)
	w.box(11, 20, 16, 22, 31, 16, cl)                     # chest
	match s.get("top", ""):
		"jumpsuit":
			w.box(10, 26, 7, 23, 34, 8, panel)            # shoulder yoke, back
			w.box(11, 28, 16, 22, 31, 16, panel)          # chest panel
			w.box(16, 20, 16, 17, 31, 16, cd)             # zip
			if s.get("stripes", false):
				var y1 := w.col("#ffc94a", 0.2, 0.6)
				var k := w.col("#202024", 0, 0.6)
				for x in range(10, 24):
					w.put(x, 22, 16 if x > 10 and x < 23 else 15, y1 if (x / 2) % 2 == 0 else k)
		"coverall":
			w.box(12, 26, 16, 21, 31, 16, panel)          # bib
			sym(w, 12, 31, 16, 13, 34, 16, panel)         # straps
			w.box(14, 28, 17, 19, 30, 17, w.shade(panel, 0.85))  # bib pocket
			w.put(16, 30, 17, w.col("#e03030", 0, 0.5))
			w.put(17, 30, 17, w.col("#3a7ae0", 0, 0.5))
		"apron":
			for y in range(19, 32):
				for x in range(11, 23):
					w.put(x, y, 16, panel if (y % 3 == 0) else cl)   # striped shirt
			var ap := w.col(s.apron, 0, 0.9)
			w.box(11, 13, 17, 22, 30, 17, ap)
			sym(w, 12, 30, 16, 12, 34, 16, ap)
			w.box(14, 20, 18, 19, 23, 18, w.shade(ap, 0.85))
		"hoodie":
			w.box(12, 21, 17, 21, 25, 17, cd)             # kangaroo pocket
			w.box(12, 31, 3, 21, 35, 6, cd)               # hood bunched behind
			sym(w, 14, 26, 17, 14, 31, 17, w.col("#e8e8ec", 0, 0.6))  # drawstrings
	if s.has("belt"):
		var belt := w.col(s.belt, 0, 0.6)
		w.box(10, 20, 7, 23, 21, 16, belt)
		w.erase_box(11, 20, 8, 22, 21, 14)
		w.box(16, 20, 17, 17, 21, 17, w.col("#c8c8d0", 0, 0.3, 0.8))
		if s.get("top", "") == "coverall":
			sym(w, 10, 17, 14, 11, 21, 17, w.shade(belt, 0.8))   # tool pouches
			w.put(9, 21, 16, w.col("#a0a8b8", 0, 0.3, 0.9))      # a spanner sticking out
			w.put(9, 22, 16, w.col("#a0a8b8", 0, 0.3, 0.9))
	weave(w, cl, cd, clt, 0.14, 7)


static func _c_arms(w: VoxWriter, s: Dictionary) -> void:
	var cl := w.col(s.cloth, 0, 0.9)
	var cd := w.shade(cl, 0.82)
	var skin := w.col(s.skin, 0, 0.8)
	sym(w, 6, 25, 8, 9, 33, 14, cl)
	sym(w, 6, 18, 9, 9, 24, 14, cl)
	sym(w, 5, 17, 8, 9, 19, 15, cd)                       # cuffs
	if s.get("top", "") == "apron":
		sym(w, 6, 18, 9, 9, 26, 14, skin)                 # rolled-up sleeves
		sym(w, 6, 27, 8, 9, 27, 15, cd)
	if s.has("gauntlets"):
		var g := w.col(s.gauntlets, 0, 0.4, 0.6)
		var gl := w.shade(g, 1.2)
		sym(w, 4, 12, 7, 9, 20, 15, g)                    # oversized gauntlets
		sym(w, 4, 18, 15, 9, 18, 15, gl)
		sym(w, 5, 14, 16, 8, 16, 16, gl)                  # knuckle plates
		sym_put(w, 6, 19, 16, w.col("#ff9a3d", 1.0, 0.4))
		return
	var hand := w.col(s.gloves, 0, 0.7) if s.has("gloves") else skin
	sym(w, 6, 13, 9, 9, 17, 14, hand)
	sym(w, 7, 12, 10, 8, 12, 13, hand)
	sym(w, 9, 15, 13, 9, 16, 15, hand)                    # thumbs forward


static func _c_head(w: VoxWriter, s: Dictionary) -> void:
	var skin := w.col(s.skin, 0, 0.8)
	var sd := w.shade(skin, 0.86)
	var sdd := w.shade(skin, 0.74)
	w.box(9, 35, 5, 24, 53, 19, skin)
	for y in range(35, 54):
		for p: Vector2i in [Vector2i(9, 5), Vector2i(24, 5), Vector2i(9, 19), Vector2i(24, 19)]:
			w.erase(p.x, y, p.y)
	for x in range(9, 25):
		w.erase(x, 53, 5)
		w.erase(x, 53, 19)
	for z in range(5, 20):
		w.erase(9, 53, z)
		w.erase(24, 53, z)
	w.box(14, 32, 8, 19, 34, 14, sd)                      # neck
	sym(w, 8, 40, 10, 8, 44, 13, skin)                    # ears
	sym_put(w, 8, 42, 12, sdd)
	w.box(16, 40, 20, 17, 41, 20, skin)                   # button nose
	w.put(16, 40, 20, sd)
	w.put(17, 40, 20, sd)
	# block eyes with a glint, set wide
	var eye := w.col("#121016", 0, 0.3)
	var glint := w.col("#f4f4f8", 0.25, 0.3)
	for ex in [12, 20]:
		w.box(ex, 41, 19, ex + 1, 44, 19, eye)
		w.put(ex + 1, 44, 19, glint)
	var brow := w.col(s.get("brow", "#3a2a20"), 0, 0.9)
	for p: Vector2i in [Vector2i(11, 46), Vector2i(12, 46), Vector2i(13, 47), Vector2i(14, 47)]:
		sym_put(w, p.x, p.y, 19, brow)
		sym_put(w, p.x, p.y, 20, brow)
	var lip := w.col(Color(s.skin).darkened(0.35), 0, 0.8)
	w.box(16, 38, 19, 17, 38, 19, lip)
	var cheek := w.col(Color(s.skin).lerp(Color("#e08a7a"), 0.25), 0, 0.8)
	sym_put(w, 11, 39, 19, cheek)
	sym_put(w, 12, 39, 19, cheek)
	if s.has("beard"):
		var bc := w.col(s.beard, 0, 0.9)
		w.box(10, 34, 17, 23, 39, 20, bc)
		w.erase_box(15, 38, 20, 18, 39, 20)
		w.box(15, 38, 19, 18, 38, 19, lip)
		w.box(12, 33, 18, 21, 33, 20, bc)
		weave(w, bc, w.shade(bc, 0.8), w.shade(bc, 1.15), 0.3, 4)


static func _c_hair(w: VoxWriter, s: Dictionary) -> void:
	var style: String = s.get("hair_style", "messy")
	if style == "bald":
		var skin := w.col(s.skin, 0, 0.8)
		w.box(10, 53, 6, 23, 54, 18, skin)
		w.put(13, 54, 16, w.shade(skin, 1.15))            # a shine
		w.put(14, 54, 16, w.shade(skin, 1.15))
		# a horseshoe fringe round the back and sides, above the ears and nape
		var fh := w.col(s.hair, 0, 0.9)
		var fd := w.shade(fh, 0.8)
		var frng := RandomNumberGenerator.new()
		frng.seed = hash(s.hair + "fringe")
		for x in range(9, 25):
			# low in the middle of the back, rising toward the ears, with a ragged top edge
			var rise := absf(x - 16.5) / 8.0
			var top := 42 + int(rise * 3.0) + frng.randi_range(0, 1)
			for y in range(37, top + 1):
				w.put(x, y, 5, fh if frng.randf() < 0.7 else fd)
				if y < top - 1:
					w.put(x, y, 4, fh if frng.randf() < 0.6 else fd)
		for x: int in [9, 24]:                            # round the sides to just behind the ears
			for z in range(5, 10):
				for y in range(41, 46 + frng.randi_range(0, 1)):
					w.put(x, y, z, fh if frng.randf() < 0.7 else fd)
		return
	var h := w.col(s.hair, 0, 0.9)
	var hd := w.shade(h, 0.78)
	var hi := w.col(s.get("hair_hi", s.hair), 0, 0.8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(s.hair + style)
	var tones := [h, h, h, hd, hi]
	# a cap of hair over the skull that never covers the face (z >= 19 below y 49)
	w.blob(Vector3(17, 50, 12), Vector3(9.5, 6.5, 8.5), h)
	w.blob(Vector3(17, 46, 8), Vector3(9.0, 8.0, 5.0), hd)
	_c_back_hair(w, s, h, hd, hi, rng)
	match style:
		"spiky":
			for i in 14:
				var a := float(i) / 14.0 * TAU
				var base := Vector3(17 + cos(a) * 6.0, 54, 12 + sin(a) * 5.0)
				var tip := base + Vector3(cos(a) * 4.0, rng.randf_range(5.0, 8.0), sin(a) * 3.0)
				for k in 6:
					var p := base.lerp(tip, k / 5.0)
					var r := lerpf(2.2, 0.6, k / 5.0)
					w.blob(p, Vector3(r, r, r), tones[rng.randi() % tones.size()] as int)
			for x in range(10, 24, 2):
				w.blob(Vector3(x + 0.5, 51.5, 19.0), Vector3(1.6, 2.0, 1.4), hi if x % 4 == 0 else h)
		"braids":
			w.blob(Vector3(17, 55, 12), Vector3(8.0, 3.0, 7.0), h)
			for side: int in [-1, 1]:
				var x := 17 + side * 9
				for y in range(46, 26, -3):
					w.blob(Vector3(x + 0.5, y, 9.0), Vector3(1.8, 1.8, 1.8), h if (y / 3) % 2 == 0 else hd)
				w.box(x - 1, 26, 8, x + 1, 26, 10, w.col("#ffc94a", 0, 0.5))
			for x in range(10, 24, 3):
				w.blob(Vector3(x + 0.5, 51.0, 19.0), Vector3(1.8, 1.8, 1.2), hi)
		"messy":
			for i in 40:
				var a := rng.randf() * TAU
				var e := rng.randf_range(-0.3, 1.2)
				var p := Vector3(17 + cos(a) * 8.5 * cos(e * 0.6), 50.0 + sin(e) * 7.0, 12 + sin(a) * 7.5 * cos(e * 0.6))
				var r := rng.randf_range(1.8, 2.6)
				w.blob(p, Vector3(r, r, r), tones[rng.randi() % tones.size()] as int)
			for x in range(10, 24, 2):
				w.blob(Vector3(x + 0.5, 50.5 + rng.randf_range(-0.5, 0.8), 19.0), Vector3(1.7, 2.2, 1.3), tones[rng.randi() % tones.size()] as int)
	# keep the face clear: no hair in front of the eyes / brows
	for z in range(18, C_D):
		for y in range(35, 49):
			for x in range(10, 24):
				var v := w.at(x, y, z)
				if v == h or v == hd or v == hi:
					w.erase(x, y, z)
	for z in C_D:
		for y in range(0, 36):
			for x in C_W:
				var v := w.at(x, y, z)
				if (v == h or v == hd or v == hi) and not (style == "braids" and (x < 10 or x > 23)):
					w.erase(x, y, z)


## The back and sides of a chibi head: every skull voxel behind the ears and above the nape turns
## to hair, plus one voxel of volume outside the skull, shaded in vertical strands, ending in an
## uneven hem at the nape. Without it the cap's blobs leave skin showing at the back of the head.
static func _c_back_hair(w: VoxWriter, s: Dictionary, h: int, hd: int, hi: int, rng: RandomNumberGenerator) -> void:
	var skin := w.col(s.skin, 0, 0.8)
	var hem := {}                                         # x -> lowest hair row at the nape
	for x in range(8, 26):
		hem[x] = 37 + (rng.randi_range(0, 2) if s.get("hair_style", "") != "braids" else 0)
	var strand := func(x: int, y: int) -> int:      # vertical streaks: dark every third column,
		if x % 3 == 0:                                # a highlight streak up top every fifth
			return hd
		if x % 5 == 1 and y >= 47:
			return hi
		return h
	# flatten the cap's rear blob (it pokes out as a disc) so the shell below reads as one surface
	for y in range(30, 54):
		for z in range(0, 4):
			for x in range(6, 28):
				var v := w.at(x, y, z)
				if v == h or v == hd or v == hi:
					w.erase(x, y, z)
	# recolour the skull: the back half, and the sides above the ears
	for y in range(37, 56):
		for z in range(3, 20):
			for x in range(8, 26):
				var v := w.at(x, y, z)
				if v == 0 or y < int(hem[x]) or ((x == 8 or x == 25) and y < 46):   # ears stay skin
					continue
				var back := z <= 10
				var side := (x <= 10 or x >= 23) and z <= 15 and y >= 46
				if (back or side) and (v == skin or v == h or v == hd or v == hi):
					w.put(x, y, z, strand.call(x, y))
	# volume: a layer behind the skull and down the sides
	for y in range(38, 55):
		for x in range(9, 25):
			if y >= int(hem[x]):
				w.put(x, y, 4, strand.call(x, y))
		for x: int in [8, 25]:
			for z in range(4, 10 if y < 46 else 15):
				if y >= int(hem[x]) + 2 and w.at(x, y, z) == 0:
					w.put(x, y, z, strand.call(x, y))
	# a rounded top-back edge
	for x in range(10, 24):
		w.put(x, 54, 5, strand.call(x, 54))
		w.put(x, 55, 6, strand.call(x, 55))
	# messy hair: loose tufts over the back so it isn't a smooth helmet
	if s.get("hair_style", "") == "messy":
		for i in 14:
			var p := Vector3(rng.randf_range(10.0, 24.0), rng.randf_range(40.0, 54.0), 3.6)
			w.blob(p, Vector3(1.4, rng.randf_range(1.6, 2.6), 1.0), strand.call(int(p.x), int(p.y)))


static func _c_extras(w: VoxWriter, s: Dictionary) -> void:
	if s.has("band"):
		var b := w.col(s.band, 0, 0.7)
		for x in range(9, 25):
			face_paint(w, x, 49, b, true)
			face_paint(w, x, 50, b, true)
		w.box(23, 46, 3, 26, 50, 5, b)                    # the tails behind
	if s.has("goggles"):
		var fr := w.col(s.goggles, 0, 0.3, 0.8)
		var ln := w.col(s.lens, 1.0, 0.1, 0.2)
		var strap := w.col("#2a2a30", 0, 0.7)
		for x in range(8, 26):
			for z in range(4, 21):
				if w.at(x, 52, z) != 0 and (z <= 5 or z >= 18 or x <= 9 or x >= 24):
					w.put(x, 52, z, strap)
		for gx in [11, 19]:
			w.box(gx, 51, 20, gx + 4, 55, 21, fr)
			w.box(gx + 1, 52, 21, gx + 3, 54, 21, ln)
	if s.has("headphones"):
		var hp := w.col(s.headphones, 0, 0.4, 0.3)
		var gl := w.col("#b080ff", 1.0, 0.3)
		sym(w, 6, 40, 9, 8, 45, 14, hp)
		sym_put(w, 6, 42, 11, gl)
		for x in range(7, 27):
			w.put(x, 56, 11, hp)
			w.put(x, 56, 12, hp)


static func _robot_chibi(w: VoxWriter, s: Dictionary) -> void:
	var a := w.col(s.armor, 0, 0.35, 0.6)
	var ad := w.shade(a, 0.8)
	var j := w.col(s.joint, 0, 0.6, 0.3)
	var v := w.col(s.visor, 1.8, 0.2)
	sym(w, 11, 0, 7, 16, 9, 15, j)
	sym(w, 10, 4, 15, 17, 6, 17, a)                       # clawed feet
	sym(w, 11, 10, 8, 16, 18, 14, a)
	w.box(10, 19, 7, 23, 33, 15, a)
	w.box(12, 22, 16, 21, 30, 16, ad)
	sym(w, 6, 25, 8, 9, 33, 14, a)
	sym(w, 6, 14, 9, 9, 24, 14, j)
	sym(w, 5, 11, 9, 9, 13, 18, a)                        # blade claws
	sym(w, 6, 11, 16, 8, 12, 20, w.col("#e8eaf0", 0.2, 0.2, 0.9))
	w.ellipsoid(Vector3(17, 44, 12), Vector3(9.5, 8.5, 8.5), a)   # a dome head
	w.box(14, 41, 19, 19, 46, 21, j)
	w.box(15, 42, 21, 18, 45, 21, v)                      # one big eye
	w.box(16, 53, 11, 17, 58, 12, j)                      # antenna
	w.box(15, 58, 11, 18, 59, 12, v)
	weave(w, a, ad, w.shade(a, 1.15), 0.08, 13)
