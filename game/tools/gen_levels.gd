extends Node
## Builds the sample levels (range, calibration, breach, holdout, arena_foundry, hub, refinery, americano, night_freight, waterworks, high_rise, switchyard, cableway, after_hours, arena_twin_yards, graveyard_shift, whiteout, arena_harrow_vale, arena_larkmoor, arena_tarrow_reach, arena_halcyon_ridge) through the
## LevelData API, so the grids are always rectangular and the sidecars always valid. Run:
##   godot --headless --path . res://game/tools/gen_levels.tscn            (--only=arena_halcyon_ridge: just that battle royale)
## They're ordinary level files afterwards: open and edit them in the level editor.

const DIR := "res://game/levels"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var big := {"arena_harrow_vale": _harrow_vale, "arena_larkmoor": _larkmoor, "arena_tarrow_reach": _tarrow_reach, "arena_halcyon_ridge": _halcyon_ridge}
	if Game.args.has("only"):
		(big[Game.args.only] as Callable).call().save("%s/%s.txt" % [DIR, Game.args.only])
		print("level written")
		get_tree().quit()
		return
	_range().save(DIR + "/range.txt")
	_calibration().save(DIR + "/calibration.txt")
	_breach().save(DIR + "/breach.txt")
	_holdout().save(DIR + "/holdout.txt")
	_arena().save(DIR + "/arena_foundry.txt")
	_hub().save(DIR + "/hub.txt")
	_refinery().save(DIR + "/refinery.txt")
	_americano().save(DIR + "/americano.txt")
	_freight().save(DIR + "/night_freight.txt")
	_waterworks().save(DIR + "/waterworks.txt")
	_high_rise().save(DIR + "/high_rise.txt")
	_switchyard().save(DIR + "/switchyard.txt")
	_cableway().save(DIR + "/cableway.txt")
	_after_hours().save(DIR + "/after_hours.txt")
	_twin_yards().save(DIR + "/arena_twin_yards.txt")
	_graveyard_shift().save(DIR + "/graveyard_shift.txt")
	_no_vacancy().save(DIR + "/no_vacancy.txt")
	_whiteout().save(DIR + "/whiteout.txt")
	for id: String in big:
		(big[id] as Callable).call().save("%s/%s.txt" % [DIR, id])
	print("levels written")
	get_tree().quit()


# ------------------------------------------------------------------ helpers

static func fill(d: LevelData, x0: int, y0: int, x1: int, y1: int, f: int, c: String) -> void:
	for y in range(mini(y0, y1), maxi(y0, y1) + 1):
		for x in range(mini(x0, x1), maxi(x0, x1) + 1):
			d.set_ch(x, y, f, c)


static func walls(d: LevelData, x0: int, y0: int, x1: int, y1: int, f: int) -> void:
	for x in range(x0, x1 + 1):
		d.set_ch(x, y0, f, "#")
		d.set_ch(x, y1, f, "#")
	for y in range(y0, y1 + 1):
		d.set_ch(x0, y, f, "#")
		d.set_ch(x1, y, f, "#")


static func room(d: LevelData, x0: int, y0: int, x1: int, y1: int, f: int, inside := ".") -> void:
	walls(d, x0, y0, x1, y1, f)
	fill(d, x0 + 1, y0 + 1, x1 - 1, y1 - 1, f, inside)


static func put(d: LevelData, x: int, y: int, f: int, c: String, opts := {}, rot := 0) -> void:
	d.set_ch(x, y, f, c)
	if not opts.is_empty():
		d.set_opts(x, y, f, opts)
	if rot != 0:
		d.set_rot(x, y, f, rot)


## A ramp up toward +x at (x, y) on storey f: two ">" cells, the holes above, the landing beyond.
static func ramp_x(d: LevelData, x: int, y: int, f: int, landing := ",") -> void:
	d.set_ch(x, y, f, ">")
	d.set_ch(x + 1, y, f, ">")
	d.set_ch(x, y, f + 1, "_")
	d.set_ch(x + 1, y, f + 1, "_")
	if LevelData.is_void(d.ch(x + 2, y, f + 1)):
		d.set_ch(x + 2, y, f + 1, landing)


static func prop(d: LevelData, id: String, x: float, z: float, yaw := 0.0, y := 0.0) -> void:
	if not d.meta.has("props"):
		d.meta["props"] = []
	d.meta.props.append({"prop": id, "pos": [x, y, z], "yaw": yaw})


## A cutscene mark: somewhere an actor stands, or with a fov, a camera. yaw and pitch in degrees.
static func mark(d: LevelData, what: String, x: float, y: float, z: float, yaw := 0.0, pitch := 0.0, fov := 0.0) -> void:
	if not d.meta.has("marks"):
		d.meta["marks"] = []
	var m := {"name": what, "kind": "camera" if fov > 0.0 else "actor", "pos": [x, y, z], "yaw": yaw}
	if fov > 0.0:
		m["pitch"] = pitch
		m["fov"] = fov
	d.meta.marks.append(m)


static func at(x: int, y: int) -> Array:
	return [(x + 0.5) * 3.0, (y + 0.5) * 3.0]


# ------------------------------------------------------------------ firing range

static func _range() -> LevelData:
	var d := LevelData.blank(28, 20, 2)
	d.meta = {"name": "Firing Range", "id": "range", "mode": "mission", "themes": ["facility", "facility"],
		"pickup_respawn": 4.0, "reward": 0, "fail_on_death": false, "sequential": false, "guide": false,
		"objectives": [{"type": "event", "event": "never", "text": "Free practice  ({key:pause} to leave)"}],
		"radio": [{"on": "start", "lines": [["Control", "Range is hot. Racks on the left, dummies on the right, parkour lane out back."],
			["Control", "Try a slide-jump off the ramp, then kick between the shaft walls and mantle onto the roof."]]}]}
	# armoury on the left, the range to the right (open sky)
	room(d, 0, 0, 10, 12, 0)
	fill(d, 11, 1, 26, 11, 0, ",")
	put(d, 2, 2, 0, "S", {}, 1)
	var guns := ["7", "M", "G", "Q", "Y", "A", "C", "F", "U", "8", "9", "I"]
	for i in guns.size():
		put(d, 2 + (i % 4) * 2, 4 + (i / 4) * 2, 0, guns[i])
	put(d, 2, 10, 0, "a")
	put(d, 3, 10, 0, "s")
	put(d, 4, 10, 0, "*")
	put(d, 5, 10, 0, "c")
	put(d, 6, 10, 0, "h")
	put(d, 7, 10, 0, "+")
	put(d, 5, 6, 0, "l")
	put(d, 10, 6, 0, "D")
	for i in 5:
		put(d, 14 + i * 2, 3, 0, "T", {}, 2)
		put(d, 16 + i * 2, 8, 0, "T", {}, 2)
	put(d, 24, 6, 0, "x")
	put(d, 22, 5, 0, "x")
	put(d, 13, 6, 0, "=", {}, 1)
	# parkour yard behind: low walls, a ramp to a roof, a wall-kick shaft
	fill(d, 1, 13, 26, 18, 0, ",")
	put(d, 4, 12, 0, "D")
	put(d, 3, 15, 0, "=")
	put(d, 6, 15, 0, "=")
	put(d, 9, 15, 0, "=")
	ramp_x(d, 12, 16, 0)
	fill(d, 14, 15, 17, 17, 0, "#")                    # a solid block with a rooftop on storey 1
	fill(d, 14, 15, 17, 17, 1, ",")
	d.set_ch(14, 16, 1, ",")
	put(d, 18, 16, 0, "|", {}, 0)                      # the easy way up
	d.set_ch(18, 16, 1, "_")
	put(d, 20, 13, 0, "#")                             # the kick shaft: two wall columns 1 cell apart
	put(d, 20, 14, 0, "#")
	put(d, 20, 15, 0, "#")
	put(d, 22, 13, 0, "#")
	put(d, 22, 14, 0, "#")
	put(d, 22, 15, 0, "#")
	fill(d, 22, 13, 22, 15, 1, ",")                    # roof on one column, for the mantle
	put(d, 24, 17, 0, "J")
	return d


# ------------------------------------------------------------------ calibration (short extermination)

static func _calibration() -> LevelData:
	var d := LevelData.blank(26, 16, 1)
	d.meta = {"name": "Calibration Run", "id": "calibration", "mode": "mission", "themes": ["facility"],
		"reward": 400, "runner": "nova", "response_eta": 0, "auto_lights": true,
		"objectives": [
			{"type": "exterminate", "id": "clear", "text": "Put down the uncalibrated units"},
			{"type": "reach", "id": "exit", "text": "Take the lift out", "stage": 1},
		],
		"radio": [
			{"on": "start", "lines": [["Control", "East wing, operator. Three rooms, a handful of units off their leash."], ["Control", "Shots will wake the next room over, not the whole wing. Use that."]]},
			{"on": "enemies_left:2", "lines": [["Control", "Two left. Don't get sloppy."]]},
			{"on": "objective:clear", "lines": [["Control", "Wing's quiet. Lift's at the far end."]]},
			{"on": "trigger:window", "lines": [["Control", "Glass breaks. So do they."]]},
		],
		# the first five minutes of somebody who has never played one of these (docs/ENGINE.md §13.7)
		"hints": [
			{"on": "start", "text": "{key:move} to walk, and look around", "do": ["move", "look"], "late": 4.0},
			{"on": "start", "text": "{key:interact} opens doors", "do": "interact", "late": 3.0},
			{"on": "trigger:wing", "text": "{key:fire} shoots, {key:aim} takes aim", "do": "fire"},
			{"on": "trigger:wing", "text": "{key:crouch} behind a low wall keeps your head down", "do": "crouch", "late": 6.0, "time": 8.0},
			{"on": "trigger:yard", "text": "Hold {key:sprint} to run. {key:crouch} while you're running slides", "do": "slide"},
			{"on": "trigger:window", "text": "Jump at something chest-high to climb over it", "time": 6.0},
		]}
	walls(d, 0, 0, 25, 15, 0)
	# start room / corridor / two rooms / exit
	room(d, 0, 0, 6, 6, 0)
	put(d, 2, 3, 0, "S", {}, 1)
	put(d, 3, 1, 0, "h")
	put(d, 6, 3, 0, "D")
	room(d, 6, 0, 15, 6, 0)
	put(d, 6, 3, 0, "D")
	put(d, 11, 3, 0, "e", {"tag": "wing"})
	put(d, 7, 3, 0, ";", {"trigger": "wing"})
	put(d, 13, 5, 0, "e")
	put(d, 9, 2, 0, "b", {}, 2)
	put(d, 12, 4, 0, "=", {}, 0)
	put(d, 15, 3, 0, "D")
	put(d, 10, 6, 0, "(")
	put(d, 10, 7, 0, ";", {"trigger": "window"})
	room(d, 15, 0, 25, 8, 0)
	put(d, 15, 3, 0, "D")
	put(d, 20, 2, 0, "g")
	put(d, 22, 5, 0, "e")
	put(d, 18, 6, 0, "x")
	put(d, 23, 2, 0, "s")
	put(d, 20, 8, 0, "D")
	fill(d, 1, 7, 14, 14, 0, ",")                       # open yard with a marksman
	walls(d, 0, 6, 15, 15, 0)
	put(d, 10, 6, 0, "(")
	put(d, 4, 6, 0, "D")
	put(d, 8, 10, 0, "m")
	put(d, 5, 12, 0, "=")
	put(d, 11, 12, 0, "=")
	put(d, 3, 9, 0, "M")
	put(d, 4, 7, 0, ";", {"trigger": "yard"})
	put(d, 14, 12, 0, ";", {"trigger": "yard"})
	room(d, 15, 8, 25, 15, 0)
	put(d, 20, 8, 0, "D")
	put(d, 15, 12, 0, "D")
	put(d, 19, 11, 0, "u")
	put(d, 23, 13, 0, "X")
	put(d, 17, 13, 0, "h")
	return d


# ------------------------------------------------------------------ containment breach (every objective type)

static func _breach() -> LevelData:
	var d := LevelData.blank(36, 26, 2)
	d.meta = {"name": "Containment Breach", "id": "breach", "music": "list:tension", "combat_music": "list:combat", "mode": "mission", "themes": ["facility", "warehouse"],
		"reward": 1200, "response_eta": 0, "auto_lights": true, "sequential": false,
		"objectives": [
			{"type": "unlock", "id": "red", "color": "red", "text": "Find the red keycard and open Containment", "stage": 0},
			{"type": "exterminate", "id": "lobby", "tag": "lobby", "text": "Clear the lobby (optional)", "stage": 0, "optional": true},
			{"type": "event", "id": "brief", "event": "npc_freed", "text": "Find the trapped researchers", "stage": 1, "optional": true},
			{"type": "destroy", "id": "relay", "tag": "relay", "text": "Destroy the rogue relay", "stage": 1},
			{"type": "defend", "id": "upload", "time": 40.0, "tag": "override", "text": "Upload the override and defend the terminal",
				"stage": 2, "waves": ["upload_a", "upload_b"], "wave_every": 13.0, "max_waves": 3},
			{"type": "boss", "id": "warden", "tag": "warden", "text": "Defeat the Warden", "stage": 3},
			{"type": "escort", "id": "evac", "text": "Escort the researchers to the evac lift", "stage": 4, "watch": true},
		],
		"waves": {
			"upload_a": {"count": 4, "kinds": ["trooper", "gunner", "skitter"], "interval": 0.7},
			"upload_b": {"count": 5, "kinds": ["skitter", "gunner", "trooper", "brute"], "interval": 0.6},
			"warden": {"count": 1, "kinds": ["warden"], "tag": "warden", "at": "P", "interval": 0.1},
		},
		"radio": [
			{"on": "start", "lines": [["Control", "Sector C, operator. Containment's sealed and the red keycard is somewhere in the lobby offices."], ["Director Hale", "Researchers are trapped inside. Bring them home."]]},
			{"on": "objective:red", "lines": [["Control", "Containment's open. The relay down the east corridor is what turned the grid."]]},
			{"on": "objective:relay", "lines": [["Control", "Relay's scrap. Override terminal is in the server hall: upload it and hold."], ["Control", "Stay close to it, the upload pauses when you wander off."]]},
			{"on": "hack_start", "lines": [["Control", "Upload running. Here they come."]]},
			{"on": "objective:upload", "cutscene": "warden_online", "wave": "warden"},
			{"on": "objective:warden", "lines": [["Control", "Clear. Free the researchers and get them to the evac lift."]]},
			{"on": "trigger:catwalk", "lines": [["Control", "Good sightlines up there. Watch the glass."]]},
		]}
	# --- lobby (start), offices with the red keycard
	room(d, 0, 0, 12, 10, 0)
	put(d, 2, 5, 0, "S", {}, 1)
	put(d, 4, 2, 0, "e", {"tag": "lobby"})
	put(d, 8, 7, 0, "e", {"tag": "lobby"})
	put(d, 6, 4, 0, "d", {}, 2)
	put(d, 7, 4, 0, "d", {}, 2)
	put(d, 3, 8, 0, "h")
	put(d, 10, 2, 0, "M")
	room(d, 0, 10, 8, 18, 0)                             # offices
	put(d, 4, 10, 0, "D")
	put(d, 2, 15, 0, "!")
	put(d, 6, 13, 0, "g", {"tag": "lobby"})
	put(d, 2, 12, 0, "d", {}, 2)
	put(d, 6, 16, 0, "r", {}, 2)
	put(d, 5, 14, 0, "a")
	put(d, 8, 14, 0, "(")
	# --- containment (behind the red door): researchers, then the east corridor to the relay
	put(d, 12, 5, 0, "1")
	room(d, 12, 0, 22, 10, 0)
	put(d, 12, 5, 0, "1")
	put(d, 15, 3, 0, "H", {"npc": "scientist", "dialogue": "breach_researcher", "name": "Dr. Imani"})
	put(d, 17, 3, 0, "H", {"npc": "scientist", "name": "Dr. Petrov"})
	put(d, 19, 7, 0, "q", {}, 2)
	put(d, 20, 7, 0, "q", {}, 2)
	put(d, 15, 8, 0, "h")
	put(d, 22, 5, 0, "D")
	room(d, 22, 0, 35, 10, 0)                            # east corridor + relay room
	put(d, 22, 5, 0, "D")
	put(d, 26, 5, 0, "e")
	put(d, 29, 3, 0, "k")
	put(d, 30, 7, 0, "k")
	put(d, 32, 5, 0, "K", {"tag": "relay", "hp": 350})
	put(d, 25, 2, 0, "x")
	put(d, 33, 8, 0, "G")
	put(d, 28, 10, 0, "D")
	# --- server hall (south): the override terminal, wave spawns, a catwalk on storey 1
	room(d, 12, 10, 35, 25, 0, ",")
	put(d, 28, 10, 0, "D")
	put(d, 16, 10, 0, "D")
	fill(d, 13, 11, 34, 24, 0, ",")
	put(d, 23, 17, 0, "%", {"tag": "override"}, 2)
	put(d, 21, 15, 0, "=")
	put(d, 25, 19, 0, "=", {}, 1)
	put(d, 19, 20, 0, "=")
	for c: Vector2i in [Vector2i(14, 12), Vector2i(33, 12), Vector2i(14, 23), Vector2i(33, 23)]:
		put(d, c.x, c.y, 0, "W")
	put(d, 30, 15, 0, "q", {}, 2)
	put(d, 30, 16, 0, "q", {}, 2)
	put(d, 16, 21, 0, "q", {}, 2)
	put(d, 28, 22, 0, "c")
	put(d, 17, 14, 0, "*")
	put(d, 31, 21, 0, "U")
	put(d, 26, 13, 0, "h")
	# catwalk ramp up to storey 1 along the west wall of the hall
	ramp_x(d, 13, 24, 0, ".")
	fill(d, 15, 22, 20, 24, 1, ".")
	put(d, 17, 23, 1, "P")
	put(d, 19, 23, 1, ";", {"trigger": "catwalk"})
	put(d, 16, 22, 1, "+")
	fill(d, 15, 21, 20, 21, 1, "[")
	# --- evac lift (west of the hall)
	room(d, 8, 18, 12, 25, 0)
	put(d, 12, 21, 0, "D")
	put(d, 10, 23, 0, "X")
	put(d, 4, 18, 0, "#")
	return d


# ------------------------------------------------------------------ holdout (survival)

static func _holdout() -> LevelData:
	var d := LevelData.blank(24, 24, 1)
	d.meta = {"name": "Hold the Line", "id": "holdout", "music": "list:tension", "combat_music": "list:combat", "mode": "mission", "themes": ["outdoor"],
		"reward": 800, "pickup_respawn": 15.0, "sequential": false,
		"objectives": [
			{"type": "hold", "id": "zone", "zone": "uplink", "time": 45.0, "text": "Hold the uplink zone",
				"waves": ["a", "b", "c"], "wave_every": 11.0},
			{"type": "survive", "id": "survive", "time": 60.0, "text": "Survive until extraction", "optional": true},
		],
		"waves": {"a": {"count": 4, "kinds": ["trooper", "skitter"]}, "b": {"count": 5, "kinds": ["gunner", "skitter", "trooper"]},
			"c": {"count": 3, "kinds": ["brute", "mortar", "marksman"]}},
		"radio": [{"on": "start", "lines": [["Control", "Uplink's in the middle. Stand in the ring and keep them out of it."]]},
			{"on": "objective:zone", "lines": [["Control", "Uplink secured. Nice work."]]}]}
	fill(d, 1, 1, 22, 22, 0, ",")
	put(d, 11, 11, 0, "Z", {"zone": "uplink", "w": 3, "d": 3})
	put(d, 11, 9, 0, "S", {}, 2)
	for c: Vector2i in [Vector2i(2, 2), Vector2i(21, 2), Vector2i(2, 21), Vector2i(21, 21), Vector2i(11, 1), Vector2i(11, 22)]:
		put(d, c.x, c.y, 0, "W")
	for c: Vector2i in [Vector2i(8, 8), Vector2i(14, 8), Vector2i(8, 14), Vector2i(14, 14)]:
		put(d, c.x, c.y, 0, "=")
	for c: Vector2i in [Vector2i(5, 11), Vector2i(17, 11), Vector2i(11, 5), Vector2i(11, 17)]:
		put(d, c.x, c.y, 0, "#")
	put(d, 6, 6, 0, "h")
	put(d, 16, 16, 0, "h")
	put(d, 16, 6, 0, "a")
	put(d, 6, 16, 0, "s")
	put(d, 4, 18, 0, "F")
	put(d, 18, 4, 0, "Q")
	put(d, 9, 11, 0, "x")
	put(d, 13, 12, 0, "x")
	prop(d, "rock", 20.0, 40.0, 210.0)
	prop(d, "rock", 50.0, 18.0, 280.0)
	prop(d, "tree", 12.0, 12.0, 180.0)
	prop(d, "tree", 60.0, 60.0, 180.0)
	prop(d, "barrier", 30.0, 45.0, 270.0)
	return d


# ------------------------------------------------------------------ arena (multiplayer / bots)

static func _arena() -> LevelData:
	var d := LevelData.blank(26, 26, 2)
	d.meta = {"name": "Foundry", "id": "arena_foundry", "mode": "arena", "themes": ["arena", "arena"],
		"modes": ["ffa", "tdm", "duel"], "max_players": 8, "pickup_respawn": 12.0, "drop_weapons": true,
		"reflex": false, "no_fall_damage": true, "roof_default": false}
	fill(d, 1, 1, 24, 24, 0, ",")
	# central platform on storey 1 with four ramps
	fill(d, 10, 10, 15, 15, 0, "#")
	fill(d, 10, 10, 15, 15, 1, ",")
	ramp_x(d, 6, 12, 0)
	d.set_ch(8, 12, 1, ",")
	d.set_ch(9, 12, 1, ",")
	for x in [8, 9]:
		d.set_ch(x, 12, 0, "#")
	# mirrored ramp on the other side (toward -x)
	d.set_ch(18, 13, 0, "<")
	d.set_ch(19, 13, 0, "<")
	d.set_ch(18, 13, 1, "_")
	d.set_ch(19, 13, 1, "_")
	d.set_ch(16, 13, 1, ",")
	d.set_ch(17, 13, 1, ",")
	d.set_ch(16, 13, 0, "#")
	d.set_ch(17, 13, 0, "#")
	put(d, 12, 12, 1, "U", {"respawn": 25.0})
	put(d, 13, 13, 1, "+", {"amount": 50, "respawn": 25.0})
	# cover and pillars
	for c: Vector2i in [Vector2i(5, 5), Vector2i(20, 5), Vector2i(5, 20), Vector2i(20, 20)]:
		fill(d, c.x, c.y, c.x + 1, c.y + 1, 0, "#")
	for c: Vector2i in [Vector2i(12, 4), Vector2i(12, 21), Vector2i(4, 8), Vector2i(21, 17)]:
		put(d, c.x, c.y, 0, "=", {}, 0)
	for c: Vector2i in [Vector2i(4, 12), Vector2i(21, 12)]:
		put(d, c.x, c.y, 0, "=", {}, 1)
	# spawns: FFA everywhere, teams at opposite ends
	for c: Vector2i in [Vector2i(2, 2), Vector2i(23, 2), Vector2i(2, 23), Vector2i(23, 23), Vector2i(12, 2), Vector2i(12, 23), Vector2i(2, 12), Vector2i(23, 12)]:
		put(d, c.x, c.y, 0, "S")
	for c: Vector2i in [Vector2i(3, 3), Vector2i(3, 9), Vector2i(3, 16), Vector2i(3, 22)]:
		put(d, c.x, c.y, 0, "R", {}, 1)
	for c: Vector2i in [Vector2i(22, 3), Vector2i(22, 9), Vector2i(22, 16), Vector2i(22, 22)]:
		put(d, c.x, c.y, 0, "B", {}, 3)
	# pickups
	put(d, 7, 7, 0, "G")
	put(d, 18, 18, 0, "G")
	put(d, 18, 7, 0, "A")
	put(d, 7, 18, 0, "Q")
	put(d, 12, 7, 0, "M")
	put(d, 13, 18, 0, "C")
	put(d, 2, 7, 0, "h")
	put(d, 23, 18, 0, "h")
	put(d, 7, 2, 0, "a")
	put(d, 18, 23, 0, "s")
	put(d, 23, 7, 0, "c")
	put(d, 2, 18, 0, "*")
	put(d, 9, 20, 0, "J")
	put(d, 16, 5, 0, "J")
	return d


# ------------------------------------------------------------------ hub (life sim)

static func _hub() -> LevelData:
	var d := LevelData.blank(24, 20, 1)
	d.meta = {"name": "Residential Atrium", "id": "hub", "mode": "hub", "music": "list:chill", "themes": ["atrium"], "auto_lights": true, "camera": "tp",
		# it rains now and then, for a while: slow to come, slow to go, and still at it when you come back from a job
		"weather": {"cycle": ["clear", "overcast", "drizzle", "rain"], "hold": 200, "shift": 40, "shared": true}}
	room(d, 0, 0, 23, 19, 0)
	fill(d, 6, 5, 17, 14, 0, ",")                        # an open-air garden in the middle
	put(d, 11, 9, 0, "S")
	# quarters (bed, fridge, couch, save) top-left
	room(d, 0, 0, 7, 5, 0)
	put(d, 4, 5, 0, "D")
	put(d, 2, 2, 0, "n", {}, 0)
	put(d, 6, 1, 0, "f", {}, 2)
	put(d, 5, 3, 0, "p", {}, 3)
	put(d, 1, 4, 0, "?", {"prompt": "Save game", "action": "save", "spot": "save"})
	put(d, 3, 4, 0, "?", {"prompt": "Training plan", "action": "upgrades", "spot": "training"})
	prop(d, "training_dummy", 10.5, 14.2)
	# commissary top-right: Bram behind the counter, vending machine
	room(d, 16, 0, 23, 5, 0)
	put(d, 19, 5, 0, "D")
	put(d, 19, 2, 0, "N", {"npc": "bram"}, 2)
	prop(d, "counter", 58.5, 10.0, 180.0)                # in front of Bram, serving side south
	put(d, 22, 4, 0, "v", {}, 3)    # rot 3 = faces west, into the room
	# clinic bottom-left: Dr. Osei
	room(d, 0, 14, 7, 19, 0)
	put(d, 4, 14, 0, "D")
	put(d, 2, 17, 0, "N", {"npc": "osei"})
	put(d, 5, 17, 0, "n", {}, 2)
	# office bottom-right: Director Hale and the job board
	room(d, 16, 14, 23, 19, 0)
	put(d, 19, 14, 0, "D")
	put(d, 20, 17, 0, "N", {"npc": "director"})              # facing the door
	put(d, 18, 17, 0, "d", {}, 2)
	put(d, 15, 9, 0, "j", {}, 1)
	# Tink wanders the garden
	put(d, 8, 11, 0, "N", {"npc": "tink"})
	# Mox and Ida between jobs: they come along if you ask (docs/ENGINE.md §7.11)
	put(d, 9, 6, 0, "N", {"npc": "mox"}, 2)
	put(d, 16, 11, 0, "N", {"npc": "ida"}, 3)
	put(d, 7, 6, 0, "o", {}, 2)
	put(d, 16, 6, 0, "o", {}, 2)
	put(d, 7, 13, 0, "o", {}, 2)
	put(d, 16, 13, 0, "o", {}, 2)
	prop(d, "tree", 22.0, 38.0, 180.0)
	prop(d, "light_post", 25.0, 20.0, 180.0)
	prop(d, "light_post", 47.0, 40.0, 180.0)
	prop(d, "neon_sign", 60.5, 15.6, 180.0, 3.0)
	prop(d, "planter", 30.0, 38.0, 180.0)
	# the opening cutscene (game/defs/cutscenes.gd "welcome")
	mark(d, "arrive", 34.5, 0.0, 43.0)
	mark(d, "meet", 34.5, 0.0, 31.0)
	mark(d, "tink_waits", 40.5, 0.0, 24.0, 180.0)
	mark(d, "cam_atrium", 23.5, 5.4, 42.0, 317.0, -15.0, 52.0)
	mark(d, "cam_atrium_low", 27.0, 2.5, 39.5, 316.0, -4.0, 46.0)
	mark(d, "cam_office", 58.5, 1.9, 33.0, 180.0, -3.0, 44.0)
	return d


# ------------------------------------------------------------------ refinery (hazards, elevator, music)

static func hz(d: LevelData, x: int, y: int, f: int, kind: String, rot := 0) -> void:
	put(d, x, y, f, Hazards.CHAR, {"hazard": kind}, rot)


static func _refinery() -> LevelData:
	var d := LevelData.blank(26, 20, 2)
	d.meta = {"name": "Refinery", "id": "refinery", "mode": "mission", "themes": ["warehouse", "facility"],
		"reward": 900, "sequential": false, "music": "list:tension", "combat_music": "list:combat",
		"music_zones": [{"rect": [1, 12, 10, 19], "storey": 1, "track": "list:calm"}],
		"objectives": [
			{"type": "exterminate", "id": "clear", "text": "Clear the refinery floor"},
			{"type": "reach", "id": "exit", "text": "Take the elevator up to the control room exit", "stage": 1},
		],
		"radio": [
			{"on": "start", "lines": [["Control", "Refinery floor. Oil on the ground, gas in the pipes, power in the boxes."],
				["Control", "Shoot the oil when they're standing in it. Shoot the pipes when they're bunched up."]]},
			{"on": "trigger:corridor", "lines": [["Control", "Service corridor is trapped. Watch for the red tripwires."]]},
			{"on": "objective:clear", "lines": [["Control", "Floor's clear. Elevator's at the end of the corridor."]]},
		]}
	# start room
	room(d, 0, 0, 8, 9, 0)
	put(d, 3, 4, 0, "S", {}, 1)
	put(d, 2, 2, 0, "h")
	put(d, 5, 7, 0, "s")
	put(d, 8, 5, 0, "D")
	put(d, 4, 9, 0, "D")
	put(d, 6, 2, 0, "l")
	# tank farm (open sky): oil, barrels, pipes, crates, a shock box by the puddles
	room(d, 8, 0, 25, 12, 0, ",")
	put(d, 8, 5, 0, "D")
	for c: Vector2i in [Vector2i(12, 3), Vector2i(13, 3), Vector2i(17, 6), Vector2i(18, 6), Vector2i(18, 7), Vector2i(21, 9)]:
		hz(d, c.x, c.y, 0, "oil")
	for c: Vector2i in [Vector2i(14, 2), Vector2i(19, 5), Vector2i(22, 9)]:
		put(d, c.x, c.y, 0, "x")
	hz(d, 15, 9, 0, "gas_pipe")
	hz(d, 23, 3, 0, "gas_pipe")
	hz(d, 10, 10, 0, "steam_valve")
	hz(d, 16, 6, 0, "shock_box")
	for c: Vector2i in [Vector2i(11, 7), Vector2i(12, 7), Vector2i(20, 2), Vector2i(20, 3), Vector2i(23, 10)]:
		put(d, c.x, c.y, 0, "b")
	put(d, 14, 6, 0, "=", {}, 1)
	put(d, 20, 8, 0, "=")
	put(d, 12, 4, 0, "e")
	put(d, 18, 5, 0, "g")
	put(d, 17, 7, 0, "e")
	put(d, 22, 4, 0, "e")
	put(d, 21, 10, 0, "u")
	put(d, 24, 1, 0, "m")
	put(d, 11, 1, 0, "F")
	put(d, 24, 11, 0, "a")
	put(d, 16, 12, 0, "D")
	# service corridor (roofed): spikes, caltrops, tripwires, the elevator at the far end
	room(d, 0, 12, 25, 19, 0)
	put(d, 4, 12, 0, "D")
	put(d, 16, 12, 0, "D")
	walls(d, 0, 9, 8, 12, 0)
	fill(d, 1, 10, 7, 11, 0, ".")
	put(d, 4, 9, 0, "D")
	put(d, 4, 12, 0, "D")
	put(d, 4, 11, 0, ";", {"trigger": "corridor"})
	hz(d, 7, 15, 0, "spike_trap")
	hz(d, 9, 16, 0, "caltrops")
	hz(d, 12, 15, 0, "tripwire", 1)
	hz(d, 14, 17, 0, "spike_trap")
	hz(d, 18, 15, 0, "tripwire", 1)
	hz(d, 20, 16, 0, "caltrops")
	put(d, 11, 17, 0, "k")
	put(d, 19, 14, 0, "k")
	put(d, 22, 17, 0, "e")
	for x in [6, 13, 20]:
		put(d, x, 13, 0, "l", {"beat": true, "color": "#ffae3d"})
	put(d, 23, 14, 0, "h")
	# elevator shaft up to the control room
	put(d, 24, 16, 0, "E")
	put(d, 24, 16, 1, "E")
	# control room on storey 1, over the east end of the corridor
	room(d, 15, 12, 25, 19, 1)
	put(d, 24, 16, 1, "E")
	put(d, 18, 15, 1, "X")
	put(d, 21, 13, 1, "m")
	put(d, 20, 17, 1, "+")
	for x in [17, 22]:
		put(d, x, 14, 1, "l", {"beat": true, "color": "#3de0ff"})
	d.meta.music_zones = [{"rect": [15, 12, 25, 19], "storey": 1, "track": "list:calm"}]
	prop(d, "pipes", 30.0, 33.5, 180.0, 3.0)
	prop(d, "forklift", 64.0, 18.0, 270.0)
	prop(d, "crate_stack", 47.0, 26.0, 180.0)
	return d


# ------------------------------------------------------------------ the americano (Chibi no Americano)

## A roadside diner at sunset in the drawn look, with the repo crew on their way in. Outdoors runs on
## to the horizon ("ground") and nobody walks off the edge of it ("fence").
static func _americano() -> LevelData:
	var d := LevelData.blank(32, 22, 1)
	d.meta = {"name": "The Americano", "id": "americano", "mode": "mission", "themes": ["roadside"], "look": "americano",
		"runner": "mox", "reward": 700, "response_eta": 0, "sequential": false, "ground": true, "fence": true,
		"music": "list:diner", "combat_music": "list:combat",
		"objectives": [
			{"type": "exterminate", "id": "lot", "tag": "crew", "text": "Clear the repo crew off the lot"},
			{"type": "exterminate", "id": "second", "tag": "second", "count": 6, "text": "Hold the diner", "stage": 1},
			{"type": "boss", "id": "bruiser", "tag": "bruiser", "count": 1, "text": "Show the big one out", "stage": 2},
			{"type": "event", "id": "coffee", "event": "americano_done", "text": "Finish your coffee", "stage": 3, "at": [12, 6, 0]},
		],
		"waves": {
			"second": {"count": 6, "kinds": ["repo_man", "repo_shot", "repo_man"], "tag": "second", "interval": 1.4},
			"bruiser": {"count": 1, "kinds": ["bruiser"], "tag": "bruiser", "at": "P", "interval": 0.1},
			"helpers": {"count": 3, "kinds": ["repo_man"], "tag": "helpers", "interval": 1.0},
		},
		"radio": [
			{"on": "start", "delay": 1.0, "lines": [["Dot", "Four of them, by the cars. There's a scattergun in the back room, behind the flour."]]},
			{"on": "objective:lot", "wave": "second", "lines": [["Rooster", "More headlights! Coming up the road, both ways!"]]},
			{"on": "objective:second", "cutscene": "bruiser_arrives", "wave": "bruiser"},
			{"on": "objective:bruiser", "cutscene": "americano_end", "event": "americano_done", "delay": 0.5},
		]}
	fill(d, 0, 0, 31, 21, 0, ",")
	# the diner: one long room, windows on the lot, a storeroom at the end
	room(d, 10, 4, 20, 9, 0)
	room(d, 20, 4, 24, 9, 0)
	put(d, 15, 9, 0, "D")
	put(d, 20, 6, 0, "D")
	put(d, 22, 4, 0, "D")
	for x in [11, 12, 13, 17, 18, 19]:
		put(d, x, 9, 0, "[")
	put(d, 10, 6, 0, "[")
	put(d, 10, 7, 0, "[")
	put(d, 14, 7, 0, "S", {}, 2)
	put(d, 15, 5, 0, "N", {"npc": "dot"}, 2)
	put(d, 12, 6, 0, "N", {"npc": "rooster"}, 1)
	put(d, 23, 8, 0, "G")
	put(d, 21, 8, 0, "s")
	put(d, 23, 5, 0, "h")
	put(d, 21, 5, 0, "a")
	put(d, 23, 6, 0, "b", {}, 2)
	put(d, 22, 7, 0, "l")
	for i in 6:
		prop(d, "diner_counter", 37.5 + i * 3.0, 18.4, 180.0)
	for i in 8:
		prop(d, "diner_stool", 37.8 + i * 1.9, 19.5, 180.0)
	for x: float in [36.0, 40.6, 53.0, 57.4]:
		prop(d, "diner_table", x, 25.4, 180.0)
		prop(d, "diner_booth", x - 1.12, 25.4, -90.0)
		prop(d, "diner_booth", x + 1.12, 25.4, 90.0)
	for x: float in [39.0, 45.0, 51.0]:
		prop(d, "pendant_lamp", x, 18.8)
	for x: float in [38.3, 55.2]:
		prop(d, "pendant_lamp", x, 24.8)
	for x: float in [37.0, 46.5, 56.0]:                 # the room's own light, soft and wide
		d.meta.props.append({"light": [1.0, 0.86, 0.68], "pos": [x, 3.3, 21.5], "energy": 2.0, "range": 14.0})
	prop(d, "menu_board", 46.5, 15.06, 180.0, 2.05)
	prop(d, "coffee_urn", 37.6, 18.3, 180.0, 1.065)
	prop(d, "coffee_urn", 38.4, 18.3, 180.0, 1.065)
	prop(d, "pie_case", 49.6, 18.3, 180.0, 1.065)
	prop(d, "pie_case", 50.2, 18.4, 180.0, 1.065)
	prop(d, "jukebox", 59.3, 22.6, 90.0)
	# the front
	prop(d, "diner_sign", 46.5, 29.6, 180.0, 4.5)
	for x: float in [34.5, 37.5, 40.5, 52.5, 55.5, 58.5]:
		prop(d, "diner_awning", x, 30.0, 180.0, 3.75)
	prop(d, "parking_lot", 46.5, 36.5, 180.0, 0.02)
	prop(d, "mint_sedan", 36.2, 35.2, 170.0)
	prop(d, "repo_car", 55.0, 39.2, 62.0)
	prop(d, "repo_car", 41.0, 42.0, -72.0)
	prop(d, "repo_car", 66.0, 44.5, 20.0)
	for z: float in [35.0, 38.6]:
		prop(d, "gas_pump", 73.0, z, 90.0)
	prop(d, "road_sign", 80.0, 46.0, 200.0)
	put(d, 12, 13, 0, "=")
	put(d, 19, 13, 0, "=")
	put(d, 23, 12, 0, "=", {}, 1)
	put(d, 8, 12, 0, "=", {}, 1)
	put(d, 16, 14, 0, "4", {"tag": "crew"})
	put(d, 13, 15, 0, "4", {"tag": "crew"})
	put(d, 20, 14, 0, "4", {"tag": "crew"})
	put(d, 18, 15, 0, "5", {"tag": "crew"})
	for c: Vector2i in [Vector2i(3, 17), Vector2i(28, 17), Vector2i(27, 9), Vector2i(4, 8)]:
		put(d, c.x, c.y, 0, "W")
	put(d, 15, 17, 0, "P")
	put(d, 25, 13, 0, "h")
	put(d, 7, 10, 0, "a")
	# the road, and everything along it
	for i in 9:
		prop(d, "road", -72.0 + i * 30.0, 55.5, 180.0, 0.02)
	for i in 8:
		prop(d, "telephone_pole", -40.0 + i * 26.0, 61.5, 180.0)
	for i in 7:
		prop(d, "ranch_fence", 3.0 + i * 3.05, 47.0, 180.0)
	for p: Array in [[8.0, 30.0], [16.0, 15.0], [84.0, 24.0], [90.0, 52.0], [6.0, 62.0], [70.0, 9.0], [-14.0, 44.0], [104.0, 34.0], [30.0, 70.0]]:
		prop(d, "cactus", p[0], p[1], p[0] * 7.0)
	for p: Array in [[14.0, 24.0], [22.0, 9.0], [79.0, 15.0], [88.0, 39.0], [20.0, 63.5], [60.0, 64.0], [28.5, 21.0], [82.0, 30.0], [48.0, 7.0], [11.0, 41.0], [68.0, 60.5], [-8.0, 26.0], [102.0, 62.0]]:
		prop(d, "sagebrush", p[0], p[1], p[1] * 11.0)
	for p: Array in [[18.0, 33.0], [86.0, 12.0], [9.0, 12.0], [92.0, 60.0], [61.0, 8.0]]:
		prop(d, "red_rock", p[0], p[1], p[1] * 9.0)
	for p: Array in [[-70.0, -110.0, 15.0], [30.0, -170.0, -10.0], [150.0, -120.0, 30.0], [240.0, 20.0, 80.0], [-170.0, 60.0, 100.0], [120.0, 230.0, 12.0], [-60.0, 210.0, -20.0]]:
		prop(d, "mesa", p[0], p[1], p[2], -1.0)
	# marks for the scenes (game/defs/cutscenes.gd)
	mark(d, "at_counter", 45.4, 0.0, 20.6)
	mark(d, "dot_counter", 45.4, 0.0, 17.2, 180.0)
	mark(d, "rooster_booth", 50.2, 0.0, 21.4, 180.0)
	mark(d, "rooster_window", 50.2, 0.0, 25.6, 180.0)
	mark(d, "cam_rooster", 46.9, 1.5, 26.6, 319.0, -2.0, 46.0)
	mark(d, "crew_lead", 47.0, 0.0, 38.0)
	mark(d, "crew_left", 44.6, 0.0, 40.0, -12.0)
	mark(d, "crew_right", 49.6, 0.0, 40.4, 14.0)
	mark(d, "big_far", 46.5, 0.0, 52.0)
	mark(d, "big_near", 46.5, 0.0, 41.0)
	mark(d, "cam_road", 74.0, 2.0, 62.0, 40.0, 1.5, 40.0)
	mark(d, "cam_road_in", 66.0, 2.6, 52.0, 42.0, 2.0, 40.0)
	mark(d, "cam_lot", 44.4, 0.9, 32.6, 204.0, 4.0, 42.0)
	mark(d, "cam_big", 49.4, 0.8, 34.6, 170.0, 6.0, 34.0)
	mark(d, "cam_sunset", 40.0, 1.5, 47.0, 340.0, 7.0, 46.0)
	mark(d, "cam_sunset_up", 40.0, 9.0, 56.0, 342.0, -4.0, 46.0)
	return d


# ------------------------------------------------------------------ night freight (the long one)

## A long mission to copy from: nine areas, each with one idea of its own, in an order that goes up and
## down. Quiet yard, busy hall, a card with an ambush on it, a fight behind locked doors, a floor to take
## apart at your own pace, oil and barrels to play with, long lanes with a marksman at the end, a stand at
## a terminal, a boss under the open sky, a short walk out. It loops, so you hardly ever walk back. Its numbers: level_report.tscn -- --level=night_freight
static func _freight() -> LevelData:
	var d := LevelData.blank(64, 44, 2)
	fill(d, 0, 0, 63, 43, 0, "#")
	d.meta = {"name": "Night Freight", "id": "night_freight", "mode": "mission", "themes": ["warehouse", "facility"],
		"reward": 2500, "auto_lights": true, "auto_light_step": 5, "sequential": false, "music": "list:calm", "combat_music": "list:combat",
		"env": {"sky_top": "#070b18", "sky_horizon": "#24304e", "ground": "#0c0e14", "ambient": "#7c8cb8", "ambient_energy": 0.78, "sun": "#a8c0ff", "sun_energy": 0.5,
			"sun_angle": [-42, 60], "fog": "#1a2238", "fog_density": 0.004},
		"areas": [
			{"id": "yard", "name": "The Yard", "rect": [1, 1, 20, 14], "storey": -1},
			{"id": "hall", "name": "Loading Hall", "rect": [22, 1, 42, 14], "storey": -1},
			{"id": "cold", "name": "Cold Store", "rect": [22, 16, 42, 28], "storey": 0, "seal": true, "wave": "cold"},
			{"id": "power", "name": "Power House", "rect": [1, 16, 20, 30], "storey": 0},
			{"id": "shops", "name": "Workshops", "rect": [1, 32, 20, 42], "storey": 0},
			{"id": "sorting", "name": "Sorting Floor", "rect": [22, 30, 42, 42], "storey": 0},
			{"id": "offices", "name": "Upstairs", "rect": [1, 15, 43, 42], "storey": 1},
			{"id": "sidings", "name": "The Sidings", "rect": [45, 20, 62, 42], "storey": -1, "seal": true, "wave": "sidings"},
			{"id": "platform", "name": "Platform Two", "rect": [45, 1, 62, 18], "storey": -1},
		],
		"music_zones": [{"rect": [22, 16, 42, 28], "storey": 0, "track": "list:tension"}, {"rect": [45, 20, 62, 42], "storey": -1, "track": "list:tension"}],
		"objectives": [
			{"type": "unlock", "id": "cold", "color": "red", "text": "Get into the Cold Store", "stage": 0},
			{"type": "collect", "id": "tapes", "item": "tape", "count": 3, "text": "Find the dispatcher's tapes", "stage": 0, "optional": true},
			{"type": "destroy", "id": "gens", "tag": "gen", "text": "Shut down the generators", "stage": 1},
			{"type": "unlock", "id": "stairs", "color": "blue", "text": "Find a way up to the offices", "stage": 2},
			{"type": "hack", "id": "manifest", "tag": "manifest", "time": 40.0, "text": "Pull the shipping manifest", "stage": 3,
				"wave_on_start": "upload_a", "waves": ["upload_b", "upload_a"], "wave_every": 14.0, "max_waves": 2},
			{"type": "boss", "id": "warden", "tag": "warden", "text": "Get past the Warden", "stage": 4},
			{"type": "reach", "id": "out", "text": "Catch the freight on Platform Two", "stage": 5},
		],
		"waves": {
			"card": {"count": 4, "kinds": ["trooper", "gunner"], "interval": 1.0},
			"lanes": {"count": 5, "kinds": ["trooper", "skitter", "gunner"], "interval": 1.0},
			"cold": {"count": 4, "kinds": ["skitter", "trooper"], "interval": 1.2},
			"upload_a": {"count": 3, "kinds": ["trooper", "gunner"], "interval": 0.8},
			"upload_b": {"count": 4, "kinds": ["skitter", "gunner", "trooper", "brute"], "interval": 0.8},
			"sidings": {"count": 4, "kinds": ["gunner", "trooper"], "interval": 2.5},
		},
		"radio": [
			{"on": "start", "lines": [["Control", "The depot went quiet at midnight. Freight's still moving through it, so somebody's running the place."],
				["Control", "In by the yard, out by the train. Everything between is yours."]]},
			{"on": "area:hall", "lines": [["Control", "Loading hall. The Cold Store's on a red lock: the foreman keeps the card upstairs."]]},
			{"on": "trigger:red_card", "wave": "card", "lines": [["Control", "That's the card, and that's the alarm. Company below."]]},
			{"on": "area:cold", "lines": [["Control", "The doors just shut behind you. Keep moving, you'll freeze or worse."]]},
			{"on": "cleared:cold", "lines": [["Control", "Locks are off. West door, Power House."]]},
			{"on": "stage:1", "lines": [["Control", "Three generators run the upstairs shutters. Any order you like."]]},
			{"on": "objective:gens", "lines": [["Control", "Lights out. The stairs are round the back: south through the workshops, then the sorting floor."]]},
			{"on": "area:shops", "lines": [["Control", "They've spilled oil all over that floor. It burns."]]},
			{"on": "area:sorting", "lines": [["Control", "Long lanes, and someone with a scope at the end of them. The blue card's in the far corner."]]},
			{"on": "trigger:blue_card", "wave": "lanes", "lines": [["Control", "They heard that. The stairs are back across the floor, north side."]]},
			{"on": "area:offices", "lines": [["Control", "Desks, glass and long corridors. The records terminal is in the server room at the back."]]},
			{"on": "hack_start", "lines": [["Control", "Copying. Stay by it, and mind both doors."]]},
			{"on": "objective:manifest", "lines": [["Control", "Got it. That unlocked the bridge to the sidings."]]},
			{"on": "area:sidings", "lines": [["Control", "Something big is parked between those wagons."]]},
			{"on": "objective:warden", "lines": [["Control", "It's down. Your train's on Platform Two, go north."]]},
		]}
	# --- the yard: open sky, containers to work round, a quiet start
	fill(d, 1, 1, 20, 14, 0, ",")
	for c: Array in [[6, 3, 8, 4], [6, 10, 8, 11], [12, 1, 13, 4], [12, 8, 14, 9], [17, 4, 18, 6]]:
		fill(d, c[0], c[1], c[2], c[3], 0, "#")
	fill(d, 5, 1, 5, 9, 0, "#")                          # nobody sees you until you come round this
	put(d, 2, 4, 0, "S", {}, 2)
	put(d, 3, 10, 0, "M")
	put(d, 2, 2, 0, "b")
	put(d, 7, 12, 0, "L", {"item": "tape"})
	for e: Array in [[10, 6, "e", 3], [10, 12, "e", 0], [15, 3, "g", 2], [16, 11, "e", 3], [19, 8, "g", 3]]:
		put(d, e[0], e[1], 0, e[2], {}, e[3])
	for b: Vector2i in [Vector2i(9, 3), Vector2i(11, 9), Vector2i(15, 12), Vector2i(17, 13)]:
		put(d, b.x, b.y, 0, "b")
	put(d, 11, 6, 0, "x")
	put(d, 16, 8, 0, "=", {}, 1)
	put(d, 7, 7, 0, "=", {}, 1)
	put(d, 15, 6, 0, "a")
	put(d, 19, 13, 0, "h")
	prop(d, "forklift", 28.0, 24.0, 40.0)
	prop(d, "light_post", 13.5, 8.0)
	prop(d, "light_post", 48.0, 22.0)
	prop(d, "cone", 58.0, 20.0)
	prop(d, "cone", 59.5, 24.5)
	put(d, 21, 7, 0, "D")
	# --- the loading hall: rows of racks, sight lines down the aisles; the foreman's office above
	fill(d, 22, 1, 42, 14, 0, ".")
	for x in [26, 30, 34]:
		for y in [3, 4, 5, 9, 10, 11]:
			put(d, x, y, 0, "0" if y != 4 else "b")
	for e: Array in [[24, 3, "e", 2], [28, 7, "g", 3], [32, 4, "e", 2], [36, 7, "u", 3], [40, 4, "e", 3], [32, 12, "g", 0], [40, 10, "m", 3]]:
		put(d, e[0], e[1], 0, e[2], {}, e[3])
	put(d, 23, 13, 0, "h")
	put(d, 28, 2, 0, "s")
	put(d, 42, 1, 0, "G")
	put(d, 28, 13, 0, "x")
	put(d, 23, 1, 0, "W")
	put(d, 41, 7, 0, "W")
	put(d, 24, 10, 0, "W")
	ramp_x(d, 36, 13, 0, ".")
	room(d, 35, 8, 43, 14, 1)
	d.set_ch(36, 13, 1, "_")
	d.set_ch(37, 13, 1, "_")
	put(d, 41, 10, 1, "!")
	put(d, 41, 11, 1, ";", {"trigger": "red_card", "w": 3, "d": 3, "checkpoint": true})
	put(d, 38, 10, 1, "g", {}, 2)
	put(d, 40, 12, 1, "+")
	put(d, 37, 9, 1, "d", {}, 2)
	put(d, 39, 9, 1, "r", {}, 2)
	put(d, 32, 15, 0, "1")
	# --- the cold store: pillars, steam, and the doors lock behind you
	fill(d, 22, 16, 42, 28, 0, ".")
	for c: Vector2i in [Vector2i(26, 19), Vector2i(26, 25), Vector2i(32, 22), Vector2i(38, 19), Vector2i(38, 25)]:
		fill(d, c.x, c.y, c.x + 1, c.y, 0, "#")
	for c: Vector2i in [Vector2i(29, 20), Vector2i(35, 24), Vector2i(29, 25), Vector2i(36, 20)]:
		put(d, c.x, c.y, 0, "=", {}, (c.x + c.y) % 2)
	for e: Array in [[24, 22, "e", 1], [30, 26, "k", 0], [35, 26, "k", 0], [40, 22, "g", 3], [33, 24, "u", 0]]:
		put(d, e[0], e[1], 0, e[2], {}, e[3])
	for c: Vector2i in [Vector2i(23, 17), Vector2i(41, 17), Vector2i(23, 27), Vector2i(41, 27)]:
		put(d, c.x, c.y, 0, "W")
	hz(d, 42, 20, 0, "steam_valve", 3)
	hz(d, 30, 28, 0, "steam_valve", 0)
	put(d, 24, 28, 0, "h")
	put(d, 40, 28, 0, "+")
	put(d, 33, 28, 0, "Q")
	put(d, 35, 18, 0, "f", {}, 2)
	put(d, 29, 17, 0, "f", {}, 2)
	put(d, 21, 22, 0, "D")
	# --- the power house: three bays, a generator in each, in any order you like
	fill(d, 1, 16, 20, 30, 0, ".")
	fill(d, 11, 16, 11, 19, 0, "#")
	fill(d, 1, 23, 7, 23, 0, "#")
	fill(d, 11, 25, 11, 30, 0, "#")
	put(d, 15, 17, 0, "K", {"tag": "gen", "hp": 260})
	put(d, 4, 18, 0, "K", {"tag": "gen", "hp": 260})
	put(d, 4, 27, 0, "K", {"tag": "gen", "hp": 260})
	put(d, 2, 29, 0, "s")
	for e: Array in [[18, 19, "e", 2], [13, 21, "g", 1], [7, 17, "e", 1], [3, 21, "u", 1], [9, 21, "t", 1], [8, 26, "k", 1], [7, 29, "e", 0]]:
		put(d, e[0], e[1], 0, e[2], {}, e[3])
	hz(d, 20, 18, 0, "shock_box", 3)
	hz(d, 9, 16, 0, "gas_pipe", 2)
	hz(d, 1, 25, 0, "gas_pipe", 1)
	put(d, 7, 20, 0, "x")
	put(d, 17, 21, 0, "=", {}, 1)
	put(d, 6, 25, 0, "=")
	put(d, 19, 16, 0, "*")
	put(d, 1, 16, 0, "h")
	put(d, 9, 30, 0, "a")
	put(d, 10, 28, 0, "F")
	put(d, 5, 31, 0, "D")
	room(d, 14, 24, 21, 31, 0)                           # the stairs, reached from the sorting floor
	put(d, 21, 30, 0, "2")
	put(d, 18, 26, 0, "h")
	put(d, 19, 25, 0, "+")
	ramp_x(d, 17, 29, 0, ".")
	# --- the workshops: oil, barrels and pipes, and people standing in the wrong places
	fill(d, 1, 32, 20, 42, 0, ".")
	fill(d, 9, 32, 9, 35, 0, "#")
	fill(d, 9, 39, 9, 42, 0, "#")
	for c: Vector2i in [Vector2i(5, 37), Vector2i(6, 37), Vector2i(6, 38), Vector2i(13, 36), Vector2i(14, 36), Vector2i(14, 37), Vector2i(17, 40)]:
		hz(d, c.x, c.y, 0, "oil")
	for c: Vector2i in [Vector2i(7, 39), Vector2i(13, 34), Vector2i(18, 41)]:
		put(d, c.x, c.y, 0, "x")
	hz(d, 12, 42, 0, "gas_pipe", 0)
	hz(d, 20, 34, 0, "shock_box", 3)
	for c: Vector2i in [Vector2i(3, 36), Vector2i(11, 38), Vector2i(12, 38), Vector2i(16, 34)]:
		put(d, c.x, c.y, 0, "b")
	for e: Array in [[4, 39, "e", 0], [7, 37, "e", 0], [12, 36, "g", 3], [15, 37, "e", 3], [16, 41, "k", 3], [19, 38, "u", 3]]:
		put(d, e[0], e[1], 0, e[2], {}, e[3])
	put(d, 1, 42, 0, "C")
	put(d, 2, 33, 0, "h")
	put(d, 18, 33, 0, "c")
	put(d, 11, 33, 0, "a")
	prop(d, "forklift", 34.0, 123.0, 110.0)
	put(d, 21, 37, 0, "D")
	# --- the sorting floor: three long lanes, a marksman at the end, the card in the far corner
	fill(d, 22, 30, 42, 42, 0, ".")
	for y in [33, 37]:
		for x0 in [25, 32, 38]:
			fill(d, x0, y, x0 + 3, y, 0, "0")
	fill(d, 25, 40, 27, 40, 0, "=")
	fill(d, 33, 40, 35, 40, 0, "=")
	fill(d, 30, 31, 31, 31, 0, "=")
	for e: Array in [[27, 38, "e", 3], [33, 38, "g", 3], [41, 35, "m", 3], [36, 35, "e", 3], [30, 41, "k", 3], [41, 41, "e", 3], [28, 35, "t", 3]]:
		put(d, e[0], e[1], 0, e[2], {}, e[3])
	hz(d, 30, 39, 0, "tripwire", 1)
	hz(d, 36, 38, 0, "caltrops")
	put(d, 38, 42, 0, "@")
	put(d, 38, 41, 0, ";", {"trigger": "blue_card", "w": 3, "d": 3, "checkpoint": true})
	put(d, 42, 42, 0, "h")
	put(d, 42, 30, 0, "Y")
	put(d, 41, 30, 0, "a")
	put(d, 23, 42, 0, "+")
	for c: Vector2i in [Vector2i(24, 31), Vector2i(40, 31), Vector2i(24, 35)]:
		put(d, c.x, c.y, 0, "W")
	# --- upstairs: a landing, meeting rooms, open-plan desks, the server room at the back
	room(d, 14, 24, 21, 31, 1)
	d.set_ch(17, 29, 1, "_")
	d.set_ch(18, 29, 1, "_")
	put(d, 16, 26, 1, "o")
	room(d, 21, 23, 36, 33, 1)
	room(d, 21, 33, 36, 42, 1)
	room(d, 21, 15, 36, 23, 1)
	put(d, 21, 27, 1, "D")
	put(d, 28, 23, 1, "D")
	put(d, 26, 33, 1, "D")
	put(d, 33, 33, 1, "D")
	for c: Vector2i in [Vector2i(24, 25), Vector2i(27, 25), Vector2i(30, 25), Vector2i(24, 29), Vector2i(27, 29), Vector2i(30, 29), Vector2i(33, 27)]:
		put(d, c.x, c.y, 1, "d", {}, 2)
	put(d, 35, 31, 1, "v", {}, 3)
	for e: Array in [[26, 27, "e", 3], [31, 27, "g", 3], [34, 25, "e", 3], [34, 30, "m", 3], [23, 31, "k", 0]]:
		put(d, e[0], e[1], 1, e[2], {}, e[3])
	for e: Array in [[25, 18, "e", 2], [32, 19, "g", 2]]:  # the meeting rooms: a detour with a reason
		put(d, e[0], e[1], 1, e[2], {}, e[3])
	fill(d, 29, 16, 29, 20, 1, "#")
	put(d, 33, 17, 1, "L", {"item": "tape"})
	put(d, 23, 17, 1, "A")
	put(d, 24, 21, 1, "z")
	put(d, 32, 21, 1, "z")
	put(d, 35, 21, 1, "c")
	put(d, 28, 37, 1, "%", {"tag": "manifest", "unlocks": "gold"}, 2)
	for c: Vector2i in [Vector2i(24, 36), Vector2i(24, 37), Vector2i(24, 39), Vector2i(32, 36), Vector2i(32, 38), Vector2i(32, 39)]:
		put(d, c.x, c.y, 1, "q", {}, 1)
	put(d, 26, 39, 1, "=")
	put(d, 30, 35, 1, "=")
	put(d, 22, 41, 1, "h")
	put(d, 35, 41, 1, "+")
	put(d, 29, 41, 1, "a")
	put(d, 30, 40, 1, "u", {}, 0)
	put(d, 25, 41, 1, "e", {}, 0)
	put(d, 23, 25, 1, "W")
	put(d, 35, 26, 1, "W")
	put(d, 22, 35, 1, "W")
	for y in [37, 40]:
		put(d, 21, y, 1, "[")
	# --- the bridge, once the terminal has opened it
	put(d, 36, 38, 1, "3")
	fill(d, 37, 37, 43, 39, 1, ",")
	put(d, 40, 37, 1, "=", {}, 0)
	put(d, 41, 39, 1, "s")
	put(d, 42, 37, 1, "h")
	fill(d, 44, 34, 44, 42, 1, "#")
	put(d, 44, 38, 1, "D")
	# --- the sidings: down from the gallery into rows of wagons, and the Warden between them
	fill(d, 45, 20, 62, 42, 0, ",")
	fill(d, 45, 35, 48, 41, 1, ".")
	put(d, 50, 40, 0, "<")
	put(d, 49, 40, 0, "<")
	d.set_ch(49, 40, 1, "_")
	d.set_ch(50, 40, 1, "_")
	put(d, 46, 36, 1, "U")
	put(d, 45, 41, 1, "+")
	for c: Array in [[50, 23, 51, 28], [50, 32, 51, 37], [56, 21, 57, 25], [56, 30, 57, 36], [61, 26, 61, 32]]:
		fill(d, c[0], c[1], c[2], c[3], 0, "#")
	put(d, 54, 29, 0, "w", {"tag": "warden"}, 1)
	for e: Array in [[48, 25, "e", 2], [60, 38, "g", 3], [59, 24, "e", 3], [54, 38, "e", 3]]:
		put(d, e[0], e[1], 0, e[2], {}, e[3])
	for c: Vector2i in [Vector2i(46, 21), Vector2i(61, 21), Vector2i(61, 41)]:
		put(d, c.x, c.y, 0, "W")
	for h: Vector2i in [Vector2i(47, 30), Vector2i(60, 34), Vector2i(54, 22)]:
		put(d, h.x, h.y, 0, "h")
	put(d, 54, 34, 0, "=")
	put(d, 47, 27, 0, "=", {}, 1)
	put(d, 59, 28, 0, "=", {}, 1)
	put(d, 58, 41, 0, "*")
	put(d, 47, 22, 0, "a")
	put(d, 53, 41, 0, "x")
	put(d, 59, 21, 0, "x")
	put(d, 62, 36, 0, "L", {"item": "tape"})
	prop(d, "light_post", 144.0, 90.0)
	prop(d, "light_post", 175.0, 112.0)
	put(d, 53, 19, 0, "D")
	# --- platform two: a last handful, and the train
	fill(d, 45, 1, 62, 18, 0, ",")
	fill(d, 45, 1, 62, 3, 0, "#")
	fill(d, 45, 7, 49, 8, 0, "#")
	fill(d, 57, 10, 58, 14, 0, "#")
	for e: Array in [[48, 12, "e", 2], [53, 9, "g", 2], [60, 12, "e", 3], [55, 6, "k", 2]]:
		put(d, e[0], e[1], 0, e[2], {}, e[3])
	put(d, 51, 14, 0, "=")
	put(d, 55, 13, 0, "b")
	put(d, 54, 13, 0, "b")
	put(d, 46, 17, 0, "h")
	put(d, 60, 5, 0, "X")
	prop(d, "light_post", 160.0, 40.0)
	prop(d, "light_post", 178.0, 14.0)
	return d


# ------------------------------------------------------------------ the waterworks (water, ladders, a companion, a boss with phases)

## The pump station under the facility: a basin to wade and swim, a ladder up to the filter gallery, a flooded
## culvert under a door nobody can open, the pump keeper in his hall, and the outfall behind it.
static func _waterworks() -> LevelData:
	var d := LevelData.blank(46, 32, 2)
	fill(d, 0, 0, 45, 31, 0, "#")
	d.meta = {"name": "Waterworks", "id": "waterworks", "mode": "mission", "themes": ["waterworks"],
		"reward": 1100, "auto_lights": true, "auto_light_step": 5, "sequential": false, "music": "list:calm", "combat_music": "list:combat",
		"companions": [["mox", "ida"]],                   # whoever of them isn't the one being played
		"areas": [
			{"id": "intake", "name": "Intake", "rect": [1, 1, 9, 8], "storey": 0},
			{"id": "basin", "name": "Settling Basin", "rect": [11, 1, 28, 15], "storey": 0},
			{"id": "gallery", "name": "Filter Gallery", "rect": [11, 16, 28, 24], "storey": 1},
			{"id": "hall", "name": "Pump Hall", "rect": [31, 14, 44, 30], "storey": 1, "seal": true},
			{"id": "outfall", "name": "The Outfall", "rect": [31, 1, 44, 12], "storey": -1},
		],
		"music_zones": [{"rect": [31, 14, 44, 30], "storey": 1, "track": "list:tension"}],
		"objectives": [
			{"type": "destroy", "id": "pumps", "tag": "pump", "text": "Shut down the two feed pumps", "stage": 0},
			{"type": "event", "id": "way", "event": "trigger", "match": {"id": "hall"}, "text": "Find a way into the pump hall", "stage": 1},
			{"type": "boss", "id": "keeper", "tag": "keeper", "text": "Stop the Pumpkeeper", "stage": 2},
			{"type": "reach", "id": "out", "text": "Leave by the outfall", "stage": 3},
		],
		"waves": {
			"wet": {"count": 3, "kinds": ["skitter", "gunner"], "interval": 1.0},
			"filters": {"count": 3, "kinds": ["trooper", "gunner"], "interval": 1.2},
		},
		"hints": [
			{"on": "area:basin", "text": "The light water you can wade, the dark water you swim. {key:jump} takes you up, {key:crouch} down", "do": "swim", "late": 2.0, "time": 12.0},
			{"on": "objective:pumps", "text": "Look down and swim under the wall. Mind your breath", "do": "trigger:hall", "late": 14.0, "time": 12.0},
		],
		"radio": [
			{"on": "start", "lines": [["Control", "The pump station's taking on water, and something down there likes it that way."],
				["Control", "Two pumps feed it: one out in the basin, one up in the filter gallery. Break them both."]]},
			{"on": "area:basin", "lines": [["Control", "Most of the security units can't swim. I'd remember that if I were you."]]},
			{"on": "area:gallery", "wave": "filters", "lines": [["Control", "Gallery. The pump's at the far end, and they've noticed."]]},
			{"on": "objective:pumps", "wave": "wet", "lines": [["Control", "Both down. The pump hall's door is welded shut, but the old culvert runs right under it."],
				["Control", "It's the flooded shaft at the east end of the gallery. Take a breath first."]]},
			{"on": "trigger:hall", "lines": [["Control", "That's the keeper. It was a maintenance unit once."]]},
			{"on": "phase:pumpkeeper:2", "lines": [["Control", "It's calling for help. Keep moving!"]]},
			{"on": "objective:keeper", "lines": [["Control", "Water's going down. Out through the north door, and down the ladder."]]},
		]}
	# --- the intake: a tunnel with a stream along it
	fill(d, 1, 2, 9, 7, 0, ".")
	for x in range(1, 11):
		put(d, x, 6, 0, "'", {"flow": 1.6}, 1)
	put(d, 2, 3, 0, "S", {}, 1)
	put(d, 4, 2, 0, "s")
	put(d, 7, 4, 0, "b")
	put(d, 8, 7, 0, "e", {}, 0)
	put(d, 10, 4, 0, "D")
	# --- the settling basin: open sky, shallows round a deep middle with the first pump on an island
	fill(d, 11, 1, 28, 14, 0, ",")
	fill(d, 14, 3, 25, 12, 0, "'")
	for x in [16, 21]:                                   # under the outlets
		for y in [1, 2]:
			put(d, x, y, 0, "'", {"flow": 1.2}, 2)
	fill(d, 17, 5, 23, 10, 0, "/")
	fill(d, 19, 7, 21, 8, 0, ",")
	for x in range(11, 14):
		put(d, x, 6, 0, "'", {"flow": 1.6}, 1)
	put(d, 20, 7, 0, "K", {"tag": "pump", "hp": 240})
	put(d, 21, 8, 0, "e", {}, 3)
	for e: Array in [[13, 2, "g", 2], [26, 3, "e", 3], [27, 8, "m", 3], [23, 13, "e", 0], [15, 13, "k", 0]]:
		put(d, e[0], e[1], 0, e[2], {}, e[3])
	put(d, 12, 10, 0, "=", {}, 1)
	put(d, 26, 6, 0, "=", {}, 1)
	put(d, 13, 14, 0, "b")
	put(d, 27, 1, 0, "h")
	put(d, 11, 1, 0, "a")
	put(d, 28, 14, 0, "x")
	put(d, 11, 13, 0, "Q")
	put(d, 21, 14, 0, "|")                               # up the south wall to the gallery
	d.set_ch(21, 14, 1, "_")
	# --- the filter gallery, over the south wall: beds of filter water, the second pump at the west end
	room(d, 10, 15, 29, 25, 1)
	for x in range(12, 28):
		d.set_ch(x, 15, 1, "=" if x != 21 else ".")
	for x0 in [14, 20]:
		fill(d, x0, 19, x0 + 3, 22, 1, "'")
	put(d, 12, 20, 1, "K", {"tag": "pump", "hp": 240})
	for e: Array in [[16, 17, "e", 1], [18, 23, "g", 0], [13, 23, "e", 0]]:
		put(d, e[0], e[1], 1, e[2], {}, e[3])
	put(d, 19, 17, 1, "=", {}, 1)
	put(d, 24, 17, 1, "=", {}, 1)
	put(d, 11, 24, 1, "h")
	put(d, 11, 16, 1, "G")
	put(d, 28, 16, 1, "s")
	put(d, 24, 24, 1, "+")
	put(d, 26, 24, 1, "a")
	put(d, 12, 24, 1, "W")
	put(d, 24, 23, 1, "W")
	# the culvert: down one shaft, along under the wall, up the other
	fill(d, 27, 20, 28, 22, 1, "/")
	fill(d, 27, 20, 33, 22, 0, "/")
	for x in range(29, 32):
		put(d, x, 20, 0, "#")
		put(d, x, 22, 0, "#")
	# --- the pump hall: drains across the floor, and the keeper
	room(d, 30, 13, 45, 31, 1)
	fill(d, 32, 20, 33, 22, 1, "/")
	fill(d, 36, 15, 37, 29, 1, "'")
	fill(d, 38, 21, 43, 22, 1, "'")
	put(d, 34, 21, 1, ";", {"trigger": "hall", "w": 3, "d": 5, "checkpoint": true})
	put(d, 41, 25, 1, "]", {"tag": "keeper"}, 3)
	for c: Vector2i in [Vector2i(35, 17), Vector2i(35, 26), Vector2i(40, 18), Vector2i(40, 28)]:
		put(d, c.x, c.y, 1, "#")
	put(d, 39, 24, 1, "=")
	put(d, 42, 19, 1, "=")
	put(d, 31, 14, 1, "h")
	put(d, 44, 30, 1, "h")
	put(d, 31, 30, 1, "a")
	put(d, 44, 14, 1, "+")
	put(d, 31, 28, 1, "Y")
	put(d, 44, 16, 1, "W")
	put(d, 44, 28, 1, "W")
	put(d, 32, 29, 1, "W")
	put(d, 38, 13, 1, "D")
	# --- the outfall: a balcony, a ladder down, a race of water, daylight
	fill(d, 31, 1, 44, 9, 0, ",")
	fill(d, 31, 10, 44, 12, 1, ",")
	put(d, 36, 10, 1, "=")
	put(d, 40, 10, 1, "=")
	put(d, 43, 9, 0, "|")
	d.set_ch(43, 9, 1, "_")
	for x in range(31, 45):
		for y in [4, 5]:
			put(d, x, y, 0, "/", {"flow": 1.8}, 3)
	for x in [38, 39]:                                   # a sluice you can walk over
		for y in [4, 5]:
			put(d, x, y, 0, "'", {"flow": 1.8}, 3)
	for e: Array in [[33, 2, "e", 2], [42, 2, "g", 2]]:
		put(d, e[0], e[1], 0, e[2], {}, e[3])
	put(d, 36, 7, 0, "b")
	put(d, 35, 7, 0, "b")
	put(d, 32, 8, 0, "h")
	put(d, 32, 1, 0, "X")
	prop(d, "pipes", 84.0, 42.4, 180.0, 5.0)
	prop(d, "outlet", 64.5, 3.4, 180.0, 1.6)
	prop(d, "outlet", 49.5, 3.4, 180.0, 1.6)
	prop(d, "outlet", 134.6, 15.0, 90.0, 1.6)
	return d


# ------------------------------------------------------------------ high rise (elevators: basements, a locked floor, people who ride along)

## A tower over four storeys with a passenger elevator to all of them and a goods lift for the lower three. The
## way goes down, up and out again, and whoever is on the other side uses the elevators too ("ai_elevators").
static func _high_rise() -> LevelData:
	var d := LevelData.blank(24, 24, 4)
	d.meta = {"name": "High Rise", "id": "high_rise", "mode": "mission", "themes": ["warehouse", "atrium", "facility", "atrium"],
		"basements": 1, "storey_names": ["Boiler room", "Lobby", "Offices", "Director's floor"], "ai_elevators": true,
		"ground": "warehouse", "fence": true, "reward": 1300, "auto_lights": true, "auto_light_step": 5, "sequential": false,
		"music": "list:calm", "combat_music": "list:combat", "companions": [["mox", "ida"]],
		"env": {"sky_top": "#0a1024", "sky_horizon": "#33406a", "ground": "#0c0e14", "ambient": "#8c98bc", "ambient_energy": 0.75, "sun": "#a8c0ff", "sun_energy": 0.45, "sun_angle": [-40, 30], "fog": "#1a2238", "fog_density": 0.004},
		"objectives": [
			{"type": "event", "id": "down", "event": "elevator", "match": {"storey": "B1"}, "text": "Take an elevator down to the boiler room", "stage": 0},
			{"type": "unlock", "id": "red", "color": "red", "text": "Find the red card, and use it in the elevator", "stage": 1},
			{"type": "hack", "id": "books", "tag": "books", "time": 35.0, "text": "Copy the books on the director's floor", "stage": 2,
				"wave_on_start": "guards", "waves": ["guards"], "wave_every": 18.0, "max_waves": 1},
			{"type": "escort", "id": "out", "text": "Bring the bookkeeper down to the street", "stage": 3, "watch": true},
		],
		"waves": {
			"guards": {"count": 3, "kinds": ["trooper", "gunner"], "interval": 0.8},
			"lobby": {"count": 3, "kinds": ["trooper", "skitter"], "interval": 0.6},
		},
		"hints": [
			{"on": "start", "text": "{key:interact} calls an elevator. Inside, {key:interact} again picks the floor", "do": "event:elevator", "late": 12.0, "time": 12.0},
		],
		"radio": [
			{"on": "start", "lines": [["Control", "Four floors, and somebody on the top one keeps two sets of books. The elevator won't go there without a card."],
				["Control", "The caretaker has one. Start in the basement."]]},
			{"on": "objective:down", "lines": [["Control", "Boiler room. The caretaker's store is on the north side."]]},
			{"on": "objective:red", "lines": [["Control", "That's the top floor open. Whoever's with you: get in with them, it'll wait."]]},
			{"on": "hack_start", "lines": [["Control", "They've seen it. Watch the elevator doors, they'll come up the same way you did."]]},
			{"on": "objective:books", "wave": "lobby", "lines": [["Control", "Got them. Wendell keeps them, and Wendell's still up there. Take the elevator down together."]]},
		]}
	# --- B1: the boiler room, the caretaker's store with the card, the goods lift
	fill(d, 0, 0, 23, 23, 0, "#")
	fill(d, 5, 9, 18, 15, 0, ".")
	fill(d, 3, 3, 9, 7, 0, ".")
	fill(d, 14, 4, 20, 7, 0, ".")
	put(d, 7, 8, 0, "D")
	put(d, 16, 8, 0, "D")
	put(d, 4, 4, 0, "!")
	for e: Array in [[7, 13, "k", 1], [16, 12, "e", 3], [14, 14, "k", 3], [7, 5, "e", 2], [18, 5, "g", 3]]:
		put(d, e[0], e[1], 0, e[2], {}, e[3])
	hz(d, 9, 12, 0, "steam_valve")
	hz(d, 13, 12, 0, "steam_valve")
	put(d, 6, 15, 0, "0")
	put(d, 17, 15, 0, "b")
	put(d, 17, 14, 0, "x")
	put(d, 9, 14, 0, "=")
	put(d, 13, 10, 0, "=", {}, 1)
	put(d, 3, 7, 0, "r", {}, 1)
	put(d, 9, 3, 0, "h")
	put(d, 15, 7, 0, "a")
	put(d, 5, 9, 0, "s")
	prop(d, "pipes", 24.0, 45.6, 180.0, 1.6)
	prop(d, "pipes", 45.0, 45.6, 180.0, 1.6)
	# --- 1: the street, the lobby, a back office with the goods lift
	room(d, 0, 0, 23, 18, 1)
	fill(d, 0, 19, 23, 23, 1, ",")
	put(d, 11, 18, 1, "D")
	put(d, 12, 18, 1, "D")
	for x: int in [3, 4, 5, 6, 17, 18, 19, 20]:
		put(d, x, 18, 1, "(")
	put(d, 11, 22, 1, "S")
	put(d, 17, 22, 1, "X")
	put(d, 7, 14, 1, "y", {}, 2)
	put(d, 8, 14, 1, "y", {}, 2)
	put(d, 2, 15, 1, "p", {}, 1)
	put(d, 21, 15, 1, "p", {}, 3)
	put(d, 2, 17, 1, "o")
	put(d, 21, 17, 1, "o")
	put(d, 9, 9, 1, "o")
	put(d, 14, 9, 1, "o")
	put(d, 21, 8, 1, "v", {}, 3)
	for x in range(1, 23):
		d.set_ch(x, 6, 1, "#")
	put(d, 5, 6, 1, "D")
	put(d, 17, 6, 1, "D")
	put(d, 7, 12, 1, "e", {}, 2)
	put(d, 16, 12, 1, "g", {}, 2)
	put(d, 9, 3, 1, "e", {}, 2)
	put(d, 3, 2, 1, "d", {}, 2)
	put(d, 7, 2, 1, "d", {}, 2)
	put(d, 12, 1, 1, "r", {}, 2)
	put(d, 13, 1, 1, "r", {}, 2)
	put(d, 2, 5, 1, "h")
	put(d, 15, 2, 1, "a")
	put(d, 3, 9, 1, "W")
	put(d, 20, 10, 1, "W")
	put(d, 18, 2, 1, "W")
	# --- 2: offices, all glass and half walls
	room(d, 0, 0, 23, 18, 2)
	for x: int in [3, 4, 5, 8, 9, 14, 15, 18, 19, 20]:
		put(d, x, 18, 2, "(")
		put(d, x, 0, 2, "{")
	for x: int in [4, 8, 15, 19]:
		for y: int in [12, 15]:
			put(d, x, y, 2, "d", {}, 0)
			put(d, x + 1, y, 2, "=", {}, 1)
	for y in range(1, 6):
		d.set_ch(8, y, 2, "[" if y != 3 else "D")
	fill(d, 1, 6, 8, 6, 2, "#")
	put(d, 4, 3, 2, "z")
	put(d, 2, 2, 2, "Q")
	put(d, 6, 5, 2, "+")
	put(d, 12, 2, 2, "q", {}, 2)
	put(d, 13, 2, 2, "q", {}, 2)
	put(d, 16, 2, 2, "q", {}, 2)
	put(d, 18, 8, 2, "h")
	put(d, 3, 9, 2, "a")
	put(d, 21, 16, 2, "o")
	put(d, 2, 16, 2, "o")
	for e: Array in [[6, 13, "e", 1], [17, 13, "g", 3], [14, 5, "e", 2], [4, 5, "g", 1], [11, 16, "e", 0]]:
		put(d, e[0], e[1], 2, e[2], {}, e[3])
	# --- 3: the director's floor, on a red lock
	room(d, 0, 0, 23, 18, 3)
	for x in range(1, 23):
		d.set_ch(x, 6, 3, "#")
	put(d, 4, 6, 3, "D")
	put(d, 18, 6, 3, "D")
	for x: int in [3, 4, 5, 6, 10, 11, 12, 13, 17, 18, 19, 20]:
		put(d, x, 18, 3, "(")
		put(d, x, 0, 3, "(")
	put(d, 11, 2, 3, "%", {"tag": "books"}, 2)
	put(d, 8, 2, 3, "d", {}, 2)
	put(d, 14, 2, 3, "d", {}, 2)
	put(d, 3, 2, 3, "H", {"npc": "scientist", "name": "Wendell"}, 2)
	put(d, 20, 3, 3, "u", {}, 3)
	put(d, 8, 4, 3, "=")
	put(d, 14, 4, 3, "=")
	put(d, 6, 12, 3, "e", {}, 1)
	put(d, 16, 12, 3, "g", {}, 3)
	put(d, 11, 15, 3, "p", {}, 0)
	put(d, 5, 16, 3, "o")
	put(d, 18, 16, 3, "o")
	put(d, 8, 12, 3, "=", {}, 1)
	put(d, 14, 12, 3, "=", {}, 1)
	put(d, 2, 9, 3, "h")
	put(d, 21, 9, 3, "a")
	put(d, 21, 5, 3, "+")
	# --- the shafts, with walls of their own
	for f in 4:
		for c: Vector2i in [Vector2i(10, 7), Vector2i(11, 7), Vector2i(12, 7), Vector2i(10, 8), Vector2i(12, 8)]:
			d.set_ch(c.x, c.y, f, "#")
		put(d, 11, 8, f, "E", {"lock": "red"} if f == 3 else {})
	for f in 3:
		put(d, 21, 5, f, "E", {"doors": "w"})
		for c: Vector2i in [Vector2i(21, 4), Vector2i(22, 4), Vector2i(22, 5)]:
			d.set_ch(c.x, c.y, f, "#")
	return d


# ------------------------------------------------------------------ switchyard (levers, gates, platforms, pits)

## The old lift works, whose floors are long gone. A lever and a gate to begin with, a pit with things to jump on, a
## gate that shuts again behind spikes that keep time, a chasm with a bridge you have to shoot for (or planks that
## won't hold), a platform up, and the main breaker, which gives the elevator and the way out their power back.
static func _switchyard() -> LevelData:
	var d := LevelData.blank(54, 30, 2)
	fill(d, 0, 0, 53, 29, 0, "#")
	d.meta = {"name": "Switchyard", "id": "switchyard", "mode": "mission", "themes": ["foundry"],
		"reward": 1000, "auto_lights": true, "auto_light_step": 5, "sequential": false, "music": "list:calm", "combat_music": "list:combat",
		"areas": [
			{"id": "gatehouse", "name": "Gatehouse", "rect": [1, 8, 8, 14], "storey": 0},
			{"id": "drop", "name": "The First Drop", "rect": [10, 6, 24, 16], "storey": 0},
			{"id": "press", "name": "Press Hall", "rect": [26, 8, 36, 14], "storey": 0},
			{"id": "chasm", "name": "The Chasm", "rect": [38, 1, 52, 23], "storey": 0},
			{"id": "gallery", "name": "Control Gallery", "rect": [39, 1, 52, 6], "storey": 1},
			{"id": "out", "name": "Loading Bay", "rect": [28, 24, 40, 28], "storey": 0, "wire": "bay"},
		],
		"clocks": {"press_a": [1.0, 1.4], "press_b": [1.0, 1.4, 1.2]},
		"objectives": [
			{"type": "switch", "id": "breaker", "wire": "main", "text": "Throw the main breaker", "stage": 0},
			{"type": "reach", "id": "out", "text": "Leave through the loading bay", "stage": 1},
			{"type": "collect", "id": "plans", "item": "plans", "text": "Find the old plans", "optional": true, "stage": 0},
		],
		"waves": {"bay": {"count": 4, "kinds": ["trooper", "skitter", "gunner"], "interval": 0.8}},
		"hints": [
			{"on": "start", "text": "{key:interact} throws a lever. The gate it works wears the same sign", "do": "switch:gate", "late": 6.0, "time": 12.0},
			{"on": "area:drop", "text": "{key:jump} across. You catch an edge by yourself; if you miss it, you start again from where you last stood", "late": 1.0, "time": 10.0},
			{"on": "area:press", "text": "The button opens the gate for a few seconds only", "do": "switch:run", "late": 8.0, "time": 10.0},
			{"on": "area:chasm", "text": "Shoot the target in the middle and the bridge comes for you. It doesn't wait long, and the planks don't hold anybody", "do": "switch:bridge", "late": 8.0, "time": 12.0},
		],
		"radio": [
			{"on": "start", "lines": [["Control", "The old lift works. No power, and hardly any floor left either."],
				["Control", "The main breaker is up in the control gallery, at the far end. Mind the drop."]]},
			{"on": "switch:gate", "lines": [["Control", "See? Some of it still works."]]},
			{"on": "area:chasm", "lines": [["Control", "There's a bridge, and it's on their side. Of course it is. That target out there used to call it."]]},
			{"on": "objective:breaker", "wave": "bay", "lines": [["Control", "And there was light. The elevator behind you is running again."],
				["Control", "It wakes the guards up as well. Down, and south to the loading bay."]]},
		]}
	# --- the gatehouse: a lever and what it does
	fill(d, 1, 8, 8, 14, 0, ".")
	put(d, 2, 11, 0, "S", {}, 1)
	put(d, 9, 11, 0, "D", {"door": "gate", "on": "gate"})
	put(d, 8, 9, 0, ")", {"switch": "lever", "wire": "gate"}, 3)
	put(d, 4, 8, 0, "s")
	put(d, 2, 14, 0, "b")
	put(d, 3, 14, 0, "b")
	put(d, 6, 14, 0, "r")
	put(d, 7, 14, 0, "a")
	# --- the first drop: steps, a platform to and fro, and three that come and go for the curious
	fill(d, 10, 6, 24, 16, 0, ".")
	fill(d, 13, 6, 21, 16, 0, "`")
	put(d, 14, 11, 0, "\"", {"platform": "still"})
	put(d, 16, 11, 0, "\"", {"platform": "still", "height": 0.9})
	put(d, 18, 11, 0, "\"", {"platform": "moving", "stops": [[3, 0]], "speed": 2.4, "wait": 1.2})
	for i in 3:
		put(d, 14 + i * 2, 7 if i != 1 else 8, 0, "\"", {"platform": "blinking", "time": 2.6, "gone": 1.4, "delay": 1.3 * i})
	fill(d, 20, 6, 21, 7, 0, ".")
	put(d, 21, 6, 0, "L", {"item": "plans"})
	put(d, 20, 6, 0, "+")
	put(d, 11, 15, 0, "h")
	put(d, 23, 8, 0, "e", {}, 3)
	put(d, 23, 14, 0, "g", {}, 3)
	put(d, 22, 12, 0, "=", {}, 1)
	put(d, 24, 16, 0, "a")
	put(d, 25, 11, 0, "D")
	# --- the press hall: a button, two rows of spikes that take turns, a gate that doesn't wait
	fill(d, 26, 8, 36, 14, 0, ".")
	put(d, 26, 9, 0, ")", {"switch": "button", "wire": "run", "time": 9.0}, 1)
	for y in range(8, 15):
		put(d, 29, y, 0, Hazards.CHAR, {"hazard": "spike_trap", "on": "press_a"})
		put(d, 32, y, 0, Hazards.CHAR, {"hazard": "spike_trap", "on": "press_b"})
	put(d, 34, 9, 0, "k", {}, 3)
	put(d, 35, 13, 0, "e", {}, 3)
	put(d, 36, 8, 0, "h")
	put(d, 37, 11, 0, "D", {"door": "gate", "on": "run"})
	# --- the chasm: the bridge answers to a target out in the middle, and a row of planks to nobody
	fill(d, 38, 1, 52, 23, 0, ".")
	fill(d, 41, 1, 49, 23, 0, "`")
	put(d, 38, 9, 0, ")", {"switch": "button", "wire": "run", "time": 9.0}, 1)      # so nobody's shut in on this side
	put(d, 45, 8, 0, ")", {"switch": "target", "wire": "bridge", "time": 11.0}, 3)      # it comes, and goes home with you when the target swings back
	put(d, 49, 12, 0, "\"", {"platform": "moving", "stops": [[-8, 0]], "travel": "switch", "on": "bridge", "speed": 3.8, "wait": 0.4})
	for x in range(41, 50):
		if x == 45:
			put(d, x, 19, 0, "h")
		else:
			put(d, x, 19, 0, "\"", {"platform": "crumbling", "time": 0.7, "back": 4.0})
	put(d, 50, 11, 0, "=", {}, 1)
	put(d, 50, 14, 0, "=", {}, 1)
	for e: Array in [[51, 10, "m", 3], [51, 15, "e", 3], [51, 20, "g", 3]]:
		put(d, e[0], e[1], 0, e[2], {}, e[3])
	put(d, 52, 22, 0, "a")
	put(d, 52, 17, 0, "+")
	put(d, 38, 22, 0, "s")
	put(d, 39, 15, 0, "=", {}, 1)
	put(d, 51, 3, 0, "\"", {"platform": "moving", "stops": [[0, 0, 4.5]], "travel": "step", "speed": 2.4})
	# --- the control gallery, over the chasm: a plate, a gate, platforms going round in the dark, the breaker
	room(d, 38, 0, 53, 7, 1)
	put(d, 51, 3, 1, "_")
	fill(d, 48, 1, 48, 6, 1, "#")
	put(d, 48, 3, 1, "D", {"door": "gate", "on": "plate"})
	put(d, 50, 5, 1, ")", {"switch": "plate", "wire": "plate", "time": 5.0})
	put(d, 47, 5, 1, ")", {"switch": "button", "wire": "plate", "time": 5.0}, 3)
	put(d, 52, 6, 1, "h")
	fill(d, 43, 1, 46, 6, 1, "_")
	for i in 2:
		put(d, 43 + i * 3, 2 + i * 3, 1, "\"", {"platform": "moving", "travel": "round", "speed": 2.4, "wait": 0.8,
			"stops": [[3, 0], [3, 3], [0, 3]] if i == 0 else [[-3, 0], [-3, -3], [0, -3]]})
	put(d, 41, 2, 1, "u", {}, 1)
	put(d, 42, 5, 1, "e", {}, 1)
	put(d, 39, 3, 1, ")", {"switch": "lever", "wire": "main", "once": true}, 1)
	put(d, 39, 1, 1, "q", {}, 2)
	put(d, 40, 1, 1, "q", {}, 2)
	put(d, 42, 1, 1, "a")
	for f in 2:
		put(d, 39, 6, f, "E", {"doors": "e" if f == 1 else "s", "on": "main"})
	# --- the loading bay: the gate below, the guards, the way out
	put(d, 39, 24, 0, "D", {"door": "gate", "on": "main"})
	fill(d, 28, 25, 40, 28, 0, ".")
	put(d, 39, 25, 0, ".")
	for c: Array in [[36, 25, "0"], [36, 26, "b"], [33, 28, "0"], [32, 28, "b"], [31, 25, "x"], [40, 28, "h"], [28, 28, "s"]]:
		put(d, c[0], c[1], 0, c[2])
	put(d, 30, 27, 0, "W")
	put(d, 34, 26, 0, "W")
	put(d, 38, 20, 0, "W")
	put(d, 38, 13, 0, "a")
	put(d, 28, 26, 0, "X", {"on": "bay"})
	return d


static func hook(d: LevelData, kind: String, x: float, y: float, z: float, more := {}) -> void:
	if not d.meta.has("props"):
		d.meta["props"] = []
	d.meta.props.append(({"grapple": kind, "pos": [x, y, z]} as Dictionary).merged(more))


## An old cable station over a gorge: ziplines, ledges to be pulled up to, a gap to swing over, and the long way down.
static func _cableway() -> LevelData:
	var d := LevelData.blank(60, 30, 3)
	for f in 3:
		room(d, 0, 0, 59, 29, f, "`" if f == 0 else "~")
	d.meta = {"name": "Cableway", "id": "cableway", "mode": "mission", "themes": ["outdoor", "outdoor", "foundry"],
		"reward": 900, "auto_lights": true, "auto_light_step": 4, "music": "list:calm", "combat_music": "list:combat",
		"pit": {"deep": "#a9c3d6", "glow": 1.0},      # mist at the bottom of the gorge
		"areas": [
			{"id": "station", "name": "Upper Station", "rect": [1, 7, 12, 15], "storey": 2},
			{"id": "pylon", "name": "The Pylon", "rect": [25, 7, 34, 15], "storey": 0},
			{"id": "bank", "name": "Far Bank", "rect": [44, 8, 54, 26], "storey": 0},
			{"id": "winch", "name": "Winch House", "rect": [55, 8, 58, 26], "storey": 2},
			{"id": "valley", "name": "Valley Station", "rect": [1, 20, 14, 28], "storey": 0},
		],
		"objectives": [
			{"type": "switch", "id": "winch", "wire": "winch", "text": "Get the winch running", "stage": 0},
			{"type": "reach", "id": "out", "text": "Ride down to the valley station and leave", "stage": 1},
			{"type": "collect", "id": "survey", "item": "survey", "text": "Find the old survey", "optional": true, "stage": 0},
		],
		"waves": {"valley": {"count": 4, "kinds": ["trooper", "skitter", "trooper", "gunner"], "interval": 0.5}},
		"hints": [
			{"on": "start", "text": "{key:interact} takes hold of the cable. {key:jump} leaps off it, {key:crouch} lets go", "do": "zipline", "late": 5.0, "time": 14.0},
			{"on": "area:pylon", "text": "Look at the ring over the ledge and press {key:interact}: your hook takes you up", "do": "hook", "late": 7.0, "time": 14.0},
			{"on": "switch:arm", "text": "The arm is out. Hook on to it over the gap with {key:interact}, and let go on the far side with {key:jump}", "do": "objective:winch", "late": 1.0, "time": 12.0},
		],
		"radio": [
			{"on": "start", "lines": [["Control", "The cableway. Nobody has ridden it in thirty years, and somebody wants it running by tonight."],
				["Control", "The winch house is on the other side. There was a bridge."]]},
			{"on": "area:pylon", "lines": [["Control", "Somebody got there first. Mind the edge. Or help them mind it."]]},
			{"on": "switch:arm", "lines": [["Control", "That's the crane arm. It won't lift anything any more, but it'll hold you."]]},
			{"on": "objective:winch", "wave": "valley", "lines": [["Control", "Listen to that. It's running!"],
				["Control", "The long cable goes all the way down to the valley. So did they, just now. Feet first, then."]]},
		]}
	# --- the upper station, on top of the west cliff
	for f in 2:
		fill(d, 1, 7, 12, 15, f, "#")
	fill(d, 9, 7, 12, 15, 2, ",")
	room(d, 0, 6, 8, 16, 2)
	put(d, 8, 11, 2, "D")
	put(d, 2, 11, 2, "S", {}, 1)
	for c: Array in [[1, 7, "r"], [2, 7, "r"], [1, 15, "d"], [4, 7, "v"], [6, 15, "a"], [7, 7, "h"], [9, 7, "b"], [9, 8, "b"], [10, 15, "0"]]:
		put(d, c[0], c[1], 2, c[2], {}, 2 if c[1] == 15 else 0)
	put(d, 12, 11, 2, "\\", {"to": [15, 0, -9.0]})
	# --- the pylon: an island in the gorge, and a block on it that only a hook gets you up
	fill(d, 26, 7, 34, 15, 0, ",")
	fill(d, 29, 7, 32, 8, 0, "#")
	fill(d, 29, 7, 32, 8, 1, ",")
	put(d, 31, 7, 1, ")", {"switch": "lever", "wire": "arm", "once": true}, 2)
	put(d, 29, 7, 1, "h")
	hook(d, "pull", 92.0, 6.3, 27.7)
	for e: Array in [[31, 13, "e", 3], [33, 10, "g", 3]]:
		put(d, e[0], e[1], 0, e[2], {}, e[3])
	put(d, 29, 13, 0, "=", {}, 1)
	put(d, 31, 10, 0, "b")
	put(d, 26, 15, 0, "a")
	put(d, 34, 15, 0, "s")
	# the survey, on a rock of its own; a second hook brings you back
	fill(d, 38, 3, 39, 4, 0, ",")
	put(d, 39, 3, 0, "L", {"item": "survey"})
	put(d, 38, 3, 0, "+")
	hook(d, "pull", 113.3, 2.2, 13.5)
	hook(d, "pull", 102.7, 2.2, 22.5)
	# --- the gap where the bridge was: what's left of it hangs above
	hook(d, "swing", 118.5, 7.6, 34.5, {"on": "arm"})
	# --- the far bank, two ledges and the winch house on top of the east cliff
	fill(d, 44, 8, 54, 26, 0, ",")
	fill(d, 52, 9, 54, 14, 0, "#")
	fill(d, 52, 9, 54, 14, 1, ",")
	for f in 2:
		fill(d, 55, 8, 58, 26, f, "#")
	fill(d, 55, 8, 58, 26, 2, ",")
	fill(d, 37, 11, 54, 11, 2, ",")
	put(d, 37, 11, 2, "+")
	hook(d, "pull", 155.3, 6.4, 37.5)
	hook(d, "pull", 164.3, 10.9, 40.5)
	for e: Array in [[49, 13, "e", 3], [50, 19, "g", 3], [47, 23, "k", 3]]:
		put(d, e[0], e[1], 0, e[2], {}, e[3])
	put(d, 47, 12, 0, "=", {}, 1)
	put(d, 48, 18, 0, "0")
	put(d, 45, 25, 0, "a")
	put(d, 54, 26, 0, "h")
	put(d, 53, 9, 1, "e", {}, 2)
	room(d, 55, 15, 59, 21, 2)
	put(d, 57, 15, 2, "D")
	put(d, 57, 21, 2, "D")
	put(d, 58, 18, 2, ")", {"switch": "lever", "wire": "winch", "once": true}, 3)
	put(d, 57, 19, 2, "e")
	put(d, 57, 13, 2, "k", {}, 3)
	put(d, 56, 16, 2, "q")
	put(d, 56, 20, 2, "q", {}, 2)
	put(d, 57, 24, 2, "h")
	put(d, 58, 9, 2, "s")
	put(d, 55, 23, 2, "\\", {"to": [-43, 1, -9.0], "on": "winch", "speed": 15})
	# --- the valley station, where the long cable ends
	fill(d, 1, 20, 14, 28, 0, ",")
	fill(d, 1, 21, 5, 27, 0, ".")
	put(d, 2, 24, 0, "X", {"on": "winch"})
	for c: Array in [[1, 21, "r"], [1, 22, "r"], [5, 27, "b"], [8, 21, "0"], [13, 28, "a"], [1, 27, "h"]]:
		put(d, c[0], c[1], 0, c[2])
	for c: Array in [[8, 24], [6, 22], [10, 26]]:
		put(d, c[0], c[1], 0, "W")
	return d


# ------------------------------------------------------------------ after hours

## A camera or an alarm on the wall beside (x, z), in metres.
static func watch(d: LevelData, row: Dictionary, x: float, y: float, z: float, yaw := 0.0) -> void:
	if not d.meta.has("props"):
		d.meta["props"] = []
	d.meta.props.append(WatchCamera.put(d, row, Vector3(x, y, z), yaw))


## Sneaking (§7.13): an office at night, two floors of it. Dark rooms, lamps to shoot out, guards on their rounds, cameras
## with a switch in the guard room, three alarms, and a cable from the terrace to the car.
static func _after_hours() -> LevelData:
	var d := LevelData.blank(38, 29, 2, "~")
	room(d, 0, 0, 37, 28, 0, ",")
	room(d, 0, 0, 37, 28, 1, "~")
	d.meta = {"name": "After Hours", "id": "after_hours", "mode": "mission", "themes": ["facility", "atrium"], "stealth": true,
		"reward": 1000, "music": "list:tension", "combat_music": "list:combat",
		"env": {"sky_top": "#070b18", "sky_horizon": "#1c2740", "ground": "#0c0f16", "ambient": "#6478a8", "ambient_energy": 0.52,
			"sun": "#9db4e8", "sun_energy": 0.07, "sun_angle": [-48, 140], "fog": "#0d1424", "fog_density": 0.004},
		"areas": [
			{"id": "yard", "name": "The Yard", "rect": [1, 21, 36, 27], "storey": 0},
			{"id": "offices", "name": "Offices", "rect": [9, 6, 31, 19], "storey": 0},
			{"id": "records", "name": "Records", "rect": [9, 6, 31, 19], "storey": 1},
			{"id": "car_park", "name": "Car Park", "rect": [33, 1, 36, 20], "storey": 0},
		],
		"objectives": [
			{"type": "collect", "id": "ledger", "item": "ledger", "text": "Take the ledger from the records vault", "stage": 0},
			{"type": "reach", "id": "out", "text": "Get to the car", "stage": 1},
			{"type": "unseen", "id": "ghost", "text": "Nobody sees you", "optional": true},
			{"type": "collect", "id": "tape", "item": "tape", "text": "Find the tape in the server room", "optional": true, "stage": 0},
		],
		"waves": {"night_shift": {"count": 3, "kinds": ["trooper", "gunner", "trooper"], "interval": 0.8}},
		"hints": [
			{"on": "start", "text": "{key:crouch} creeps: nobody hears you, and they take longer to see you. The eye below shows how well lit you are", "do": "crouch", "late": 2.0, "time": 14.0},
			{"on": "area:yard", "text": "{key:throw} throws a pebble. They go to see what it was", "do": "throw", "late": 22.0, "time": 10.0},
		],
		"radio": [
			{"on": "start", "lines": [["Control", "The auditors come on Monday, and the ledger will be gone by then. So it goes tonight, with you."],
				["Control", "There are ten of them in there and one of you. I'd rather they never knew."]]},
			{"on": "area:offices", "lines": [["Control", "You're in. The cameras run from the guard room, down the hall on the right. There's a lever."]]},
			{"on": "switch:cams_off", "lines": [["Control", "Every screen just went dark. Somebody will blame the wiring."]]},
			{"on": "area:records", "lines": [["Control", "The vault is at the end. The director keeps the card in the corner office, and keeps the office dark."]]},
			{"on": "alarm", "wave": "night_shift", "lines": [["Control", "That's the alarm. The night shift is on its way. Get out of sight, or get to the panel."]]},
			{"on": "quiet", "once": false, "lines": [["Control", "They've switched it off. They won't have forgotten."]]},
			{"on": "objective:ledger", "lines": [["Control", "That's it. There's a cable from the terrace down to the car park. Mind the last step."]]},
		]}
	# --- the building: two floors, 24 cells by 16
	for f in 2:
		room(d, 8, 5, 32, 20, f)
	fill(d, 9, 12, 31, 12, 0, ".")
	# ground floor: walls between the rooms, north and south of the hall
	for f in 2:
		fill(d, 9, 11, 31, 11, f, "#")
		fill(d, 9, 13, 31, 13, f, "#")
	for x: int in [15, 24]:
		fill(d, x, 6, x, 10, 0, "#")
	for x: int in [16, 24]:
		fill(d, x, 14, x, 19, 0, "#")
	# lobby (south-west), in the light
	put(d, 12, 20, 0, "D")
	put(d, 12, 13, 0, ".")
	put(d, 13, 13, 0, ".")
	put(d, 12, 16, 0, "l", {"energy": 3.0})
	for c: Array in [[10, 20], [14, 20]]:
		put(d, c[0], c[1], 0, "(")
	for c: Array in [[10, 14, "y", 2], [11, 14, "y", 2], [15, 14, "o", 0], [9, 19, "o", 0], [15, 17, "p", 3], [15, 18, "p", 3], [9, 16, "v", 1]]:
		put(d, c[0], c[1], 0, c[2], {}, c[3])
	watch(d, {"camera": "sweep", "on": "!cams_off", "sweep": 38.0, "range": 14.0}, 34.0, 3.3, 42.4)
	watch(d, {"alarm": "panel"}, 27.4, 1.4, 56.0)
	put(d, 13, 15, 0, "e", {"still": true}, 2)
	# store (north-west), the quiet way in
	put(d, 8, 8, 0, "D")
	put(d, 12, 11, 0, "D")
	for c: Array in [[9, 6, "r"], [10, 6, "r"], [14, 6, "b"], [14, 7, "b"], [14, 9, "0"], [9, 10, "b"], [11, 8, "0"], [11, 6, "a"], [10, 10, "h"]]:
		put(d, c[0], c[1], 0, c[2])
	# server room (north)
	put(d, 19, 11, 0, "D")
	for y: int in [7, 9]:
		for x: int in [17, 18, 20, 21, 22]:
			put(d, x, y, 0, "q")
	put(d, 23, 6, 0, "L", {"item": "tape"})
	put(d, 19, 8, 0, "l", {"color": "#5aa8ff", "energy": 1.6, "range": 8.0})
	put(d, 16, 8, 0, "g", {"stops": [[7, 0], [7, 2], [0, 2], [0, -2], [7, -2]], "travel": "back", "wait": 2.5}, 1)
	# offices (south), dark but for one lamp somebody forgot
	put(d, 20, 13, 0, "D")
	for c: Array in [[18, 15], [18, 18], [21, 15], [21, 18]]:
		put(d, c[0], c[1], 0, "d")
	put(d, 22, 17, 0, "l", {"energy": 1.8, "range": 8.0})
	for c: Array in [[18, 20], [21, 20]]:
		put(d, c[0], c[1], 0, "(")
	put(d, 17, 14, 0, "o")
	put(d, 23, 14, 0, "s")
	put(d, 17, 16, 0, "e", {"stops": [[3, 0], [6, 0], [6, 3], [2, 3]], "wait": 2.0}, 1)
	# the guard room (south-east): the switch for the cameras
	put(d, 28, 13, 0, "D")
	put(d, 28, 16, 0, "l")
	put(d, 31, 17, 0, ")", {"switch": "lever", "wire": "cams_off", "once": true, "prompt": "Cut the cameras"}, 3)
	put(d, 26, 19, 0, "e", {"still": true}, 2)
	for c: Array in [[25, 14, "r"], [26, 14, "r"], [25, 17, "p"], [30, 19, "v"], [31, 14, "7"], [30, 15, "d"]]:
		put(d, c[0], c[1], 0, c[2], {}, 2 if c[2] == "v" else 0)
	watch(d, {"alarm": "panel"}, 94.0, 1.4, 42.4)
	# the hall, a lamp at either end and a guard who walks it
	put(d, 14, 12, 0, "l", {"energy": 1.9, "range": 8.0})
	put(d, 26, 12, 0, "l", {"energy": 1.9, "range": 8.0})
	watch(d, {"camera": "sweep", "on": "!cams_off", "sweep": 0.0, "tilt": 16.0, "range": 13.0}, 94.6, 3.3, 37.5)
	put(d, 10, 12, 0, "e", {"stops": [[14, 0]], "wait": 3.0}, 1)
	# the stairs (north-east)
	put(d, 26, 11, 0, ".")
	ramp_x(d, 27, 7, 0, ".")
	put(d, 25, 6, 0, "0")
	put(d, 25, 10, 0, "o")
	# --- upstairs: the hall, records (north), the vault, the corner office and the terrace
	fill(d, 9, 12, 31, 12, 1, ".")
	put(d, 30, 11, 1, ".")
	fill(d, 24, 6, 24, 10, 1, "#")
	put(d, 30, 9, 1, "l", {"energy": 1.6, "range": 8.0})
	put(d, 14, 11, 1, "D")
	put(d, 22, 11, 1, "D")
	for y: int in [7, 9]:
		for x: int in [11, 12, 13, 15, 16, 17, 19, 20, 21]:
			put(d, x, y, 1, "r")
	put(d, 18, 8, 1, "l", {"energy": 1.7, "range": 9.0})
	put(d, 10, 8, 1, "e", {"stops": [[13, 0], [13, 2], [0, 2]], "travel": "round", "wait": 1.5}, 1)
	put(d, 9, 6, 1, "h")
	put(d, 23, 6, 1, "a")
	put(d, 18, 12, 1, "l", {"energy": 1.7, "range": 8.0})
	put(d, 24, 12, 1, "g", {"stops": [[-14, 0]], "wait": 3.5}, 3)
	watch(d, {"alarm": "panel"}, 61.0, 5.9, 38.6)
	for x: int in [15, 24]:
		fill(d, x, 14, x, 19, 1, "#")
	# the vault
	put(d, 12, 13, 1, "1")
	put(d, 11, 18, 1, "L", {"item": "ledger"})
	put(d, 12, 16, 1, "l", {"energy": 1.4, "range": 7.0, "color": "#ffd9a0"})
	for c: Array in [[9, 14, "r"], [9, 15, "r"], [14, 14, "r"], [14, 15, "r"], [9, 19, "0"], [14, 19, "0"], [13, 18, "q"]]:
		put(d, c[0], c[1], 1, c[2])
	watch(d, {"camera": "still", "on": "!cams_off", "range": 11.0, "tilt": 34.0}, 43.0, 7.8, 57.0)
	# the corner office
	put(d, 19, 13, 1, "D")
	put(d, 21, 18, 1, "!")
	put(d, 20, 17, 1, "d", {}, 0)
	put(d, 17, 19, 1, "p", {}, 2)
	put(d, 23, 14, 1, "o")
	put(d, 16, 14, 1, "f")
	put(d, 18, 20, 1, "(")
	put(d, 21, 20, 1, "(")
	put(d, 22, 16, 1, "g", {"still": true}, 2)
	# the terrace, open to the sky
	fill(d, 25, 14, 31, 19, 1, ",")
	put(d, 27, 13, 1, "D")
	fill(d, 25, 20, 32, 20, 1, "=")
	fill(d, 32, 14, 32, 19, 1, "=")
	fill(d, 32, 15, 32, 17, 1, ",")            # where the cable goes out
	for c: Array in [[25, 14, "o"], [31, 14, "o"], [25, 19, "o"], [28, 19, "p"]]:
		put(d, c[0], c[1], 1, c[2], {}, 2 if c[2] == "p" else 0)
	put(d, 32, 16, 1, "\\", {"to": [3, -8, -4.5], "height": 3.4})
	# --- the yard round it
	put(d, 2, 26, 0, "S", {}, 0)
	for c: Array in [[5, 24, "0"], [5, 25, "b"], [9, 23, "0"], [16, 24, "0"], [17, 24, "b"], [22, 22, "0"], [25, 25, "0"], [29, 23, "b"], [30, 23, "0"],
			[3, 18, "0"], [3, 13, "b"], [6, 10, "0"], [4, 6, "0"], [12, 2, "0"], [20, 3, "b"], [28, 2, "0"]]:
		put(d, c[0], c[1], 0, c[2])
	for c: Array in [[6, 27, "o"], [14, 27, "o"], [20, 27, "o"], [35, 27, "o"]]:
		put(d, c[0], c[1], 0, c[2])
	prop(d, "light_post", 46.0, 65.0)
	prop(d, "light_post", 84.0, 72.0)
	prop(d, "light_post", 106.0, 20.0)
	put(d, 7, 22, 0, "e", {"stops": [[14, 0], [14, 4], [0, 4]], "travel": "round", "wait": 2.0, "pace": 0.35}, 1)
	put(d, 34, 23, 0, "e", {"stops": [[0, -14], [-6, -14]], "wait": 3.0}, 0)
	watch(d, {"camera": "sweep", "on": "!cams_off", "sweep": 45.0, "period": 11.0, "range": 15.0}, 50.0, 3.6, 63.4)
	# --- the car park, where the cable ends
	put(d, 35, 3, 0, "X")
	prop(d, "forklift", 103.0, 34.0, 90.0)
	for c: Array in [[34, 11], [33, 15]]:
		put(d, c[0], c[1], 0, "b")
	for c: Array in [[34, 25], [3, 3], [24, 2]]:
		put(d, c[0], c[1], 0, "W")
	return d


# ------------------------------------------------------------------ Capture the Flag

## Two yards with a flag in each (§16.3). Only the red half is built by hand: the blue one is the same, turned round, so
## neither side has it easier.
static func _twin_yards() -> LevelData:
	const W := 42
	const T := 23
	var d := LevelData.blank(W, T, 2)
	d.meta = {"name": "Twin Yards", "id": "arena_twin_yards", "mode": "arena", "themes": ["arena", "arena"], "modes": ["ctf", "tdm", "ffa"],
		"max_players": 10, "pickup_respawn": 14.0, "drop_weapons": true, "reflex": false, "no_fall_damage": true, "roof_default": false, "props": []}
	fill(d, 1, 1, W - 2, T - 2, 0, ",")
	# the base: a hall with two gates to the middle and one to each lane
	room(d, 0, 5, 9, 17, 0, ".")
	for c: Vector2i in [Vector2i(9, 8), Vector2i(9, 14), Vector2i(4, 5), Vector2i(4, 17)]:
		d.set_ch(c.x, c.y, 0, ".")
	put(d, 5, 11, 0, "l", {"color": "#ff8a70", "energy": 2.4, "range": 12.0})
	for c: Vector2i in [Vector2i(6, 9), Vector2i(6, 13)]:
		d.set_ch(c.x, c.y, 0, "#")
	d.set_ch(6, 11, 0, "=")
	for c: Vector2i in [Vector2i(1, 7), Vector2i(1, 9), Vector2i(1, 13), Vector2i(1, 15), Vector2i(3, 7)]:
		put(d, c.x, c.y, 0, "R", {}, 1)
	put(d, 3, 15, 0, "S", {}, 1)
	put(d, 8, 6, 0, "h")
	put(d, 8, 16, 0, "a")
	# walls between the lanes and the middle, with gaps to cut across
	for y: int in [5, 17]:
		fill(d, 10, y, 20, y, 0, "#")
		for x: int in [13, 14, 18]:
			d.set_ch(x, y, 0, ",")
	# the lanes: cover to run along
	for c: Vector2i in [Vector2i(8, 2), Vector2i(12, 3), Vector2i(17, 2), Vector2i(9, 20), Vector2i(14, 19), Vector2i(18, 20)]:
		d.set_ch(c.x, c.y, 0, "=")
	put(d, 15, 1, 0, "S")
	put(d, 11, 21, 0, "S")
	put(d, 16, 3, 0, "M")
	put(d, 16, 20, 0, "Q")
	# the middle: a block to climb, crates to hide behind
	fill(d, 18, 10, 20, 12, 0, "#")
	fill(d, 18, 10, 20, 12, 1, ",")
	ramp_x(d, 14, 11, 0)
	fill(d, 16, 11, 17, 11, 0, "#")
	fill(d, 16, 11, 17, 11, 1, ",")
	put(d, 20, 11, 1, "+", {"amount": 50, "respawn": 25.0})
	for c: Vector2i in [Vector2i(12, 8), Vector2i(12, 14), Vector2i(16, 8), Vector2i(16, 14)]:
		d.set_ch(c.x, c.y, 0, "=")
	put(d, 19, 7, 0, "G")
	put(d, 19, 15, 0, "h")
	put(d, 11, 11, 0, "a")
	put(d, 18, 6, 0, "#")
	# and the same again from the other side
	var turned := {">": "<", "<": ">", "R": "B"}
	for f in 2:
		for y in T:
			for x in W / 2:
				var c := d.ch(x, y, f)
				var to := Vector2i(W - 1 - x, T - 1 - y)
				d.set_ch(to.x, to.y, f, turned.get(c, c))
				if not d.opts(x, y, f).is_empty():
					d.set_opts(to.x, to.y, f, d.opts(x, y, f).duplicate())
				if c in "RS" and d.rot(x, y, f) != 0:
					d.set_rot(to.x, to.y, f, (d.rot(x, y, f) + 2) % 4)
	d.set_opts(W - 6, 11, 0, {"color": "#7aa8ff", "energy": 2.4, "range": 12.0})
	var spot := LevelData.cell_center(3, 11, 0)
	d.meta.props.append({"flag": "red", "pos": [spot.x, spot.y, spot.z]})
	spot = LevelData.cell_center(W - 4, 11, 0)
	d.meta.props.append({"flag": "blue", "pos": [spot.x, spot.y, spot.z]})
	return d


# ------------------------------------------------------------------ waves

## Something to buy, against the wall on that side of the cell: "n", "e", "s" or "w".
static func sells(d: LevelData, row: Dictionary, x: int, y: int, wall: String, f := 0) -> void:
	var spot := LevelData.cell_center(x, y, f)
	var out: Vector3 = {"n": Vector3(0, 0, -1), "e": Vector3(1, 0, 0), "s": Vector3(0, 0, 1), "w": Vector3(-1, 0, 0)}[wall]
	spot += out * (LevelData.CELL * 0.5 - (0.12 if row.sell == "weapon" else 0.42))
	d.meta.props.append(row.merged({"pos": [snappedf(spot.x, 0.01), spot.y, snappedf(spot.z, 0.01)], "yaw": {"n": 180.0, "e": 90.0, "s": 0.0, "w": -90.0}[wall]}))


## An opening in a wall with planks across: a window only they come in by, or a doorway anybody uses.
static func boards(d: LevelData, x: int, y: int, f := 0, window := true, n := 6, floor_ := ".") -> void:
	put(d, x, y, f, floor_)
	var along := LevelData.is_solid(d.ch(x - 1, y, f)) and LevelData.is_solid(d.ch(x + 1, y, f))
	var spot := LevelData.cell_center(x, y, f)
	var row := {"boards": n, "pos": [spot.x, spot.y, spot.z], "yaw": 0 if along else 90}
	if window:
		row["window"] = true
	d.meta.props.append(row)


## Two posts with lightning between them across this cell, for a trap somebody buys.
static func arc(d: LevelData, wire: String, x: int, y: int, yaw: int, f := 0, width := 2.6) -> void:
	var spot := LevelData.cell_center(x, y, f)
	d.meta.props.append({"arc": true, "on": wire, "pos": [spot.x, spot.y, spot.z], "yaw": yaw, "width": width})


## The same level with this many cells of open ground round it: somewhere to come from.
static func ringed(d: LevelData, n: int, c := ",") -> LevelData:
	var out := LevelData.blank(d.width + n * 2, d.height + n * 2, d.floors())
	out.meta = d.meta
	fill(out, 1, 1, out.width - 2, out.height - 2, 0, c)
	for f in d.floors():
		for y in d.height:
			for x in d.width:
				out.set_ch(x + n, y + n, f, d.ch(x, y, f))
				if not d.opts(x, y, f).is_empty():
					out.set_opts(x + n, y + n, f, d.opts(x, y, f))
				if d.rot(x, y, f) != 0:
					out.set_rot(x + n, y + n, f, d.rot(x, y, f))
	for p: Dictionary in out.meta.props:
		p.pos[0] = snappedf(float(p.pos[0]) + n * LevelData.CELL, 0.01)
		p.pos[2] = snappedf(float(p.pos[2]) + n * LevelData.CELL, 0.01)
	return out


## Wave after wave (§7.14): a depot at night. It starts in one hall; points open the doors to the others, until there's a way
## all round.
static func _graveyard_shift() -> LevelData:
	var d := LevelData.blank(36, 28)
	d.meta = {"name": "Graveyard Shift", "id": "graveyard_shift", "mode": "mission", "themes": ["warehouse"], "checkpoints": false,
		"music": "list:eerie", "combat_music": "list:combat", "pickup_respawn": 45.0, "props": [],
		"env": {"sky_top": "#080a16", "sky_horizon": "#2a2440", "ground": "#0c0d14", "ambient": "#a8acd0", "ambient_energy": 1.0,
			"sun": "#a9b4e8", "sun_energy": 0.4, "sun_angle": [-42, 150], "fog": "#1a1830", "fog_density": 0.004},
		"objectives": [{"type": "waves", "id": "waves", "text": "Hold out", "bosses": ["warden", "foreman", "pumpkeeper"],
			"kinds": [{"kind": "skitter", "share": 3}, {"kind": "trooper", "from": 2, "share": 1.5}, {"kind": "gunner", "from": 4, "share": 1.5},
				{"kind": "marksman", "from": 6, "share": 0.5}, {"kind": "brute", "from": 7, "share": 0.5}, {"kind": "mortar", "from": 10, "share": 0.25}]},
			{"type": "switch", "id": "power", "wire": "power", "text": "Restore the power, in the pump room", "wave": 2, "pay": 500, "boon": "full"},
			{"type": "hold", "id": "stock", "zone": "stock", "time": 20.0, "text": "Hold the cold store", "wave": 5, "within": 2, "again": 5, "pay": 750, "boon": "double"},
			{"type": "hack", "id": "call", "tag": "call", "time": 25.0, "text": "Radio for a ride, in the workshop", "wave": 6, "after": "power", "pay": 750, "boon": "mend"},
			{"type": "hold", "id": "pad", "zone": "pad", "time": 40.0, "text": "Keep the yard clear for the helicopter", "wave": 8, "after": "call", "pay": 1000, "boon": "clear"},
			{"type": "reach", "id": "out", "text": "Everybody to the helicopter", "after": "pad", "ends": true},
		],
		"radio": [
			{"on": "start", "lines": [["Control", "Everybody else has gone home. You have the depot, a sidearm, and whatever the walls are selling."],
				["Control", "Every hit pays. Spend it on a gun, or on a door: one room is a bad place to run in circles."]]},
			{"on": "goal:power", "lines": [["Control", "Half your lights are on a circuit somebody tripped. The lever's in the pump room."]]},
			{"on": "objective:power", "lines": [["Control", "Lights. That also wakes up the workbench, and a few things on the walls I'd rather you didn't lean on."]]},
			{"on": "goal:call", "lines": [["Control", "There's a radio in the workshop. Use it, and I can send you something with rotors."]]},
			{"on": "objective:call", "lines": [["Control", "It's on its way. It won't land in the middle of that, though. Clear the yard first."]]},
			{"on": "objective:pad", "lines": [["Control", "It's down. Leave whenever you like. Or don't: I've got money on wave twenty."]]},
			{"on": "wave:5", "lines": [["Control", "Something big just walked past the gatehouse."]]},
			{"on": "cleared_wave:5", "lines": [["Control", "Five waves. They're sending more. I'd be flattered."]]},
			{"on": "wave:10", "lines": [["Control", "Ten. I've stopped telling people what you're doing out there. Nobody believes me."]]},
			{"on": "switch:yard", "lines": [["Control", "The yard's open. Mind the sky, it's cold."]]},
		]}
	fill(d, 1, 1, 34, 26, 0, ".")
	# four rooms and a yard, round in a ring
	fill(d, 14, 1, 14, 26, 0, "#")
	fill(d, 1, 9, 13, 9, 0, "#")
	fill(d, 1, 19, 13, 19, 0, "#")
	fill(d, 15, 15, 34, 15, 0, "#")
	fill(d, 15, 1, 34, 14, 0, ",")
	for c: Array in [[7, 9, "workshop"], [14, 4, "yard"], [14, 13, "yard"], [7, 19, "pumps"], [14, 23, "store"], [25, 15, "store"]]:
		put(d, c[0], c[1], 0, "D", {"on": c[2]})
	# the hall where it starts
	put(d, 6, 14, 0, "S", {}, 1)
	put(d, 6, 15, 0, "S", {}, 1)
	put(d, 7, 14, 0, "S", {}, 1)
	put(d, 7, 15, 0, "S", {}, 1)
	for c: Array in [[4, 12, "0"], [9, 12, "b"], [10, 12, "b"], [4, 16, "b"], [10, 16, "0"]]:
		put(d, c[0], c[1], 0, c[2])
	for c: Array in [[3, 13], [7, 12], [11, 13], [3, 16], [7, 17], [11, 16]]:
		put(d, c[0], c[1], 0, "l", {"color": "#ffe2b8", "energy": 3.4, "range": 12.0})
	sells(d, {"sell": "weapon", "id": "smg", "price": 900}, 4, 10, "n")
	sells(d, {"sell": "weapon", "id": "pistol", "price": 300}, 1, 14, "w")
	sells(d, {"sell": "ammo"}, 10, 10, "n")
	sells(d, {"sell": "health"}, 4, 18, "s")
	sells(d, {"sell": "wire", "wire": "workshop", "price": 750, "name": "Open the workshop"}, 8, 10, "n")
	sells(d, {"sell": "wire", "wire": "pumps", "price": 750, "name": "Open the pump room"}, 8, 18, "s")
	sells(d, {"sell": "wire", "wire": "yard", "price": 1250, "name": "Open the yard"}, 13, 14, "e")
	# the workshop
	for c: Array in [[4, 4, "d"], [5, 4, "d"], [9, 5, "z"], [9, 3, "b"], [3, 7, "r"], [2, 4, "0"]]:
		put(d, c[0], c[1], 0, c[2])
	for c: Array in [[3, 3], [10, 3], [3, 6], [10, 6]]:
		put(d, c[0], c[1], 0, "l", {"color": "#ffd8a0", "energy": 3.4, "range": 12.0})
	sells(d, {"sell": "weapon", "id": "shotgun", "price": 1200}, 5, 1, "n")
	sells(d, {"sell": "perk", "id": "fast_hands", "needs": "power"}, 9, 1, "n")
	sells(d, {"sell": "wire", "wire": "yard", "price": 1250, "name": "Open the yard"}, 13, 6, "e")
	# the pump room
	for c: Array in [[4, 22, "x"], [9, 24, "x"], [5, 25, "b"], [10, 21, "0"]]:
		put(d, c[0], c[1], 0, c[2])
	for c: Array in [[3, 21], [9, 22], [3, 24], [10, 25]]:
		put(d, c[0], c[1], 0, "l", {"color": "#9adcff", "energy": 3.2, "range": 12.0})
	sells(d, {"sell": "perk", "id": "long_stride"}, 4, 26, "s")
	sells(d, {"sell": "armor"}, 8, 26, "s")
	sells(d, {"sell": "wire", "wire": "store", "price": 1500, "name": "Open the cold store"}, 13, 21, "e")
	# the yard, under the sky
	fill(d, 22, 6, 27, 8, 0, "#")
	fill(d, 23, 7, 26, 7, 0, ".")
	for c: Array in [[24, 6], [25, 8]]:
		boards(d, c[0], c[1], 0, false, 2)
	for c: Array in [[18, 4, "="], [18, 10, "="], [30, 4, "="], [30, 11, "="], [21, 11, "x"], [29, 8, "x"], [20, 2, "b"], [32, 9, "0"]]:
		put(d, c[0], c[1], 0, c[2])
	put(d, 24, 7, 0, "l", {"energy": 2.4, "range": 10.0})
	for c: Array in [[17, 7], [31, 6], [25, 12], [25, 3], [18, 12], [32, 12], [18, 2], [32, 2]]:
		d.meta.props.append({"light": [1.0, 0.82, 0.6], "energy": 3.6, "range": 15.0, "pos": [c[0] * 3.0 + 1.5, 3.6, c[1] * 3.0 + 1.5], "on": "power"} if c[0] in [31, 25, 18] else {"light": [1.0, 0.82, 0.6], "energy": 3.6, "range": 15.0, "pos": [c[0] * 3.0 + 1.5, 3.6, c[1] * 3.0 + 1.5]})
	sells(d, {"sell": "random"}, 26, 7, "e")
	sells(d, {"sell": "weapon", "id": "rifle", "price": 1600}, 28, 1, "n")
	sells(d, {"sell": "perk", "id": "thick_skin", "needs": "power"}, 34, 4, "e")
	sells(d, {"sell": "ammo"}, 20, 14, "s")
	sells(d, {"sell": "wire", "wire": "store", "price": 1500, "name": "Open the cold store"}, 26, 14, "s")
	# the cold store
	for y: int in [18, 21, 24]:
		for x: int in [18, 19, 22, 23, 28, 29, 32]:
			put(d, x, y, 0, "0" if (x + y) % 3 != 0 else "b")
	for c: Array in [[20, 19], [30, 19], [20, 23], [30, 23], [25, 21]]:
		put(d, c[0], c[1], 0, "l", {"color": "#bfe6ff", "energy": 3.4, "range": 13.0})
	sells(d, {"sell": "perk", "id": "hot_loads", "needs": "power"}, 34, 21, "e")
	sells(d, {"sell": "perk", "id": "second_wind", "needs": "power"}, 20, 16, "n")
	sells(d, {"sell": "weapon", "id": "grenade_launcher", "price": 2400}, 29, 16, "n")
	sells(d, {"sell": "health"}, 28, 26, "s")
	# what the points and the power are for, besides guns and doors
	sells(d, {"sell": "upgrade", "needs": "power"}, 1, 5, "w")
	sells(d, {"sell": "trap", "wire": "zap_shop", "needs": "power"}, 6, 10, "n")
	arc(d, "zap_shop", 7, 10, 0)
	sells(d, {"sell": "trap", "wire": "zap_yard", "needs": "power"}, 15, 12, "w")
	arc(d, "zap_yard", 15, 13, 90)
	put(d, 12, 22, 0, ")", {"switch": "lever", "wire": "power"}, 3)
	put(d, 11, 2, 0, "%", {"tag": "call"}, 2)
	put(d, 25, 11, 0, "Z", {"zone": "pad", "w": 5, "d": 4})
	put(d, 25, 10, 0, "X", {"w": 3, "d": 3})
	put(d, 25, 20, 0, "Z", {"zone": "stock", "w": 5, "d": 4})
	# open ground all round, and windows to it: that's how they come in
	d = ringed(d, 4)
	for c: Array in [[0, 11], [0, 17], [0, 3], [3, 0], [10, 0], [0, 22], [6, 27], [11, 27], [18, 0], [24, 0], [32, 0], [35, 8], [35, 18], [35, 24], [32, 27], [24, 27], [17, 27]]:
		boards(d, c[0] + 4, c[1] + 4)
	for c: Array in [[1, 13], [1, 20], [1, 6], [6, 1], [14, 1], [1, 27], [10, 34], [16, 34], [23, 1], [30, 1], [38, 1], [42, 11], [42, 21], [42, 29], [36, 34], [28, 34], [21, 34]]:
		put(d, c[0], c[1], 0, "W")
	for c: Array in [[2, 9], [2, 24], [14, 2], [32, 2], [41, 16], [41, 31], [24, 33], [8, 33]]:
		d.meta.props.append({"light": [0.62, 0.72, 1.0], "energy": 2.2, "range": 14.0, "pos": [c[0] * 3.0 + 1.5, 4.0, c[1] * 3.0 + 1.5]})
	return d


## Wave after wave, the drawn one: a roadside motel at night, over three storeys. Two stairs up to the gallery, two down to the
## cellar, and every wing is another way round. Nobody comes out of thin air: they climb in at the windows, unless those
## are boarded up. There's a generator to start, a van to get going, and that's the way out.
static func _no_vacancy() -> LevelData:
	const C := 0                                       # the cellar, the ground floor and the gallery
	const G := 1
	const U := 2
	var d := LevelData.blank(44, 34, 3)
	d.meta = {"name": "No Vacancy", "id": "no_vacancy", "mode": "mission", "themes": ["motel_cellar", "motel", "motel"], "look": "americano",
		"basements": 1, "storey_names": ["Cellar", "Ground floor", "Gallery"], "ground": "motel", "fence": true, "runner": "bert", "checkpoints": false,
		"music": "list:eerie", "combat_music": "list:combat", "pickup_respawn": 45.0, "props": [],
		"objectives": [
			{"type": "waves", "id": "waves", "text": "Hold out", "bosses": ["head_cook", "landlord"],
				"kinds": [{"kind": "guest", "share": 3}, {"kind": "bellhop", "from": 2, "share": 1.2}, {"kind": "night_clerk", "from": 4, "share": 1.0},
					{"kind": "housekeeper", "from": 6, "share": 0.5}, {"kind": "cook", "from": 8, "share": 0.35}]},
			{"type": "switch", "id": "power", "wire": "power", "text": "Get the generator in the cellar going", "wave": 2, "pay": 500, "boon": "full"},
			{"type": "hold", "id": "pool", "zone": "pool", "time": 20.0, "text": "Hold the pool", "wave": 4, "within": 2, "again": 4, "pay": 750, "boon": "double"},
			{"type": "collect", "id": "parts", "item": "van_part", "text": "Find what's missing from the van", "wave": 5, "after": "power", "pay": 750, "boon": "mend"},
			{"type": "hold", "id": "van", "zone": "van", "time": 45.0, "text": "Keep them off the van while it warms up", "wave": 7, "after": "parts", "pay": 1000, "boon": "clear"},
			{"type": "reach", "id": "out", "text": "Everybody into the van", "after": "van", "ends": true},
		],
		"radio": [
			{"on": "start", "lines": [["Rooster", "That sign's been saying NO VACANCY for thirty years, and nobody's ever seen a car leave."],
				["Rooster", "They come in at the windows. Hold {key:interact} at one to board it up again, that slows them down."]]},
			{"on": "goal:power", "lines": [["Rooster", "The lights on half that place run off a generator in the cellar. Laundry room, down the stairs."]]},
			{"on": "objective:power", "lines": [["Rooster", "There she goes. The workbench in the garage will be awake now, and the traps."]]},
			{"on": "goal:parts", "lines": [["Rooster", "There's a van in the garage. I know that van. Somebody took the battery, the belt and the keys out of it."]]},
			{"on": "objective:parts", "lines": [["Rooster", "That's all of it. She'll need a minute to warm up, and she's loud."]]},
			{"on": "objective:van", "lines": [["Rooster", "Hear that? You can go whenever you like now. Or stay, if you've grown fond of the pool."]]},
			{"on": "wave:5", "lines": [["Rooster", "Somebody in the kitchen heard you."]]},
			{"on": "wave:10", "lines": [["Rooster", "That's the man who owns the place. Don't sign anything."]]},
		]}
	fill(d, 0, 0, 43, 33, C, "#")
	fill(d, 0, 0, 43, 33, G, ",")
	# ---- the ground floor: laundry, lobby and diner along the road, rooms to the west, the garage to the east, a pool between
	room(d, 5, 5, 38, 28, G, ",")
	for r: Array in [[5, 5, 14, 11], [14, 5, 25, 11], [25, 5, 38, 11], [5, 11, 12, 19], [5, 19, 12, 28], [31, 11, 38, 28]]:
		room(d, r[0], r[1], r[2], r[3], G)
	for c: Array in [[14, 8, "laundry"], [25, 8, "diner"], [19, 11, "yard"], [20, 11, "yard"], [28, 11, "diner"], [8, 11, "rooms"], [12, 15, "rooms"], [12, 24, "rooms"], [35, 11, "garage"], [31, 20, "garage"]]:
		put(d, c[0], c[1], G, "D", {"on": c[2]}, 1 if c[0] in [14, 25, 12, 31] else 0)
	boards(d, 8, 19, G, false, 3)
	for c: Array in [[17, 5], [22, 5], [10, 5], [5, 8], [29, 5], [34, 5], [38, 8], [5, 15], [5, 23], [8, 28], [38, 16], [38, 24], [34, 28], [17, 28], [26, 28]]:
		boards(d, c[0], c[1], G)
	for c: Array in [[17, 1], [23, 1], [10, 1], [30, 1], [36, 1], [1, 8], [1, 16], [1, 24], [8, 32], [17, 32], [27, 32], [35, 32], [42, 9], [42, 17], [42, 25]]:
		put(d, c[0], c[1], G, "W")
	# the lobby
	for x: int in [18, 19, 20, 21]:
		put(d, x, 9, G, "S")
	prop(d, "front_desk", 58.5, 21.4, 180.0, 4.5)
	prop(d, "key_rack", 58.5, 18.2, 180.0, 5.75)
	prop(d, "luggage", 71.4, 28.6, -30.0, 4.5)
	prop(d, "luggage", 46.8, 19.2, 40.0, 4.5)
	put(d, 16, 7, G, "p", {}, 1)
	put(d, 16, 10, G, "o")
	put(d, 22, 10, G, "o")
	put(d, 23, 7, G, "p", {}, 3)
	for x: float in [51.0, 58.5, 66.0]:
		prop(d, "pendant_lamp", x, 24.5, 0.0, 4.5)
	for x: float in [50.0, 67.0]:
		d.meta.props.append({"light": [1.0, 0.86, 0.68], "pos": [x, 7.3, 24.5], "energy": 3.6, "range": 19.0})
	sells(d, {"sell": "weapon", "id": "pistol", "price": 300}, 15, 10, "s", G)
	sells(d, {"sell": "weapon", "id": "smg", "price": 900}, 24, 10, "s", G)
	sells(d, {"sell": "ammo"}, 24, 6, "n", G)
	sells(d, {"sell": "health"}, 15, 6, "n", G)
	sells(d, {"sell": "wire", "wire": "laundry", "price": 750, "name": "Open the laundry"}, 15, 7, "w", G)
	sells(d, {"sell": "wire", "wire": "diner", "price": 750, "name": "Open the diner"}, 24, 7, "e", G)
	sells(d, {"sell": "wire", "wire": "yard", "price": 1000, "name": "Open the courtyard"}, 18, 10, "s", G)
	# the laundry, with the stairs down
	for x: float in [19.4, 20.4, 21.4, 24.6, 25.6, 26.6, 34.0, 35.0]:
		prop(d, "washer", x, 18.7, 180.0, 4.5)
	prop(d, "luggage", 20.0, 31.0, 80.0, 4.5)
	for x: float in [21.0, 36.0]:
		d.meta.props.append({"light": [0.85, 0.95, 1.0], "pos": [x, 7.3, 24.0], "energy": 3.6, "range": 19.0})
	sells(d, {"sell": "weapon", "id": "shotgun", "price": 1200}, 12, 6, "n", G)
	sells(d, {"sell": "perk", "id": "fast_hands", "needs": "power"}, 12, 10, "s", G)
	sells(d, {"sell": "wire", "wire": "rooms", "price": 1000, "name": "Open the rooms"}, 9, 10, "s", G)
	sells(d, {"sell": "trap", "wire": "zap_laundry", "needs": "power"}, 13, 7, "e", G)
	arc(d, "zap_laundry", 13, 8, 90, G)
	# the diner
	for i in 5:
		prop(d, "diner_counter", 87.0 + i * 3.0, 21.0, 180.0, 4.5)
	for i in 7:
		prop(d, "diner_stool", 87.0 + i * 1.9, 22.3, 180.0, 4.5)
	for x: float in [89.0, 95.0, 111.0]:
		prop(d, "diner_table", x, 30.6, 180.0, 4.5)
		prop(d, "diner_booth", x - 1.12, 30.6, -90.0, 4.5)
		prop(d, "diner_booth", x + 1.12, 30.6, 90.0, 4.5)
	prop(d, "jukebox", 112.2, 28.0, 270.0, 4.5)
	prop(d, "coffee_urn", 88.0, 20.9, 180.0, 5.565)
	prop(d, "pie_case", 92.4, 20.9, 180.0, 5.565)
	for x: float in [84.0, 93.0, 102.0, 110.0]:
		prop(d, "pendant_lamp", x, 25.5, 0.0, 4.5)
	for x: float in [84.0, 97.0, 109.0]:
		d.meta.props.append({"light": [1.0, 0.86, 0.68], "pos": [x, 7.3, 25.0], "energy": 3.6, "range": 19.0})
	put(d, 27, 6, G, "L", {"item": "van_part"})
	sells(d, {"sell": "weapon", "id": "rifle", "price": 1600}, 31, 6, "n", G)
	sells(d, {"sell": "armor"}, 26, 10, "s", G)
	sells(d, {"sell": "perk", "id": "long_stride", "needs": "power"}, 26, 6, "w", G)
	sells(d, {"sell": "wire", "wire": "garage", "price": 1250, "name": "Open the garage"}, 34, 10, "s", G)
	# the rooms at the back
	for c: Array in [[24.0, 42.0, 180.0], [30.4, 42.0, 180.0], [24.0, 79.5, 0.0], [30.6, 65.0, 180.0]]:
		prop(d, "motel_bed", c[0], c[1], c[2], 4.5)
	for c: Array in [[20.0, 50.0], [32.5, 78.0]]:
		prop(d, "luggage", c[0], c[1], c[0] * 9.0, 4.5)
	for c: Array in [[27.4, 56.5, 0.0, 4.5], [33.6, 60.6, 180.0, 4.5], [30.0, 83.5, 0.0, 4.5], [21.0, 56.5, 0.0, 9.0], [27.6, 83.5, 0.0, 9.0], [56.0, 18.6, 180.0, 9.0]]:
		prop(d, "dresser", c[0], c[1], c[2], c[3])
	for c: Array in [[6, 13, G], [10, 17, G], [6, 25, G], [6, 13, U], [10, 26, U], [6, 23, U], [15, 9, U], [24, 9, U]]:
		put(d, c[0], c[1], c[2], "o")
	for c: Array in [[16, 9, U, 1], [23, 7, U, 3]]:
		put(d, c[0], c[1], c[2], "p", {}, c[3])
	for z: float in [46.0, 70.0]:
		d.meta.props.append({"light": [1.0, 0.72, 0.6], "pos": [26.0, 7.3, z], "energy": 3.6, "range": 19.0})
	sells(d, {"sell": "weapon", "id": "crossbow", "price": 1500}, 6, 18, "s", G)
	sells(d, {"sell": "perk", "id": "thick_skin", "needs": "power"}, 6, 27, "s", G)
	sells(d, {"sell": "ammo"}, 11, 21, "e", G)
	sells(d, {"sell": "wire", "wire": "rooms", "price": 1000, "name": "Open the rooms"}, 13, 16, "w", G)
	# the courtyard and its pool
	fill(d, 18, 17, 24, 22, G, "'")
	prop(d, "pool_deck", 64.5, 60.0, 0.0, 4.5)
	put(d, 21, 24, G, "Z", {"zone": "pool", "w": 5, "d": 3})
	# posts and railings: what makes a ledge a gallery
	for i in 5:
		for x: float in [42.2, 89.8]:
			prop(d, "gallery_post", x, 39.6 + i * 10.5, 0.0, 4.5)
	for i in 4:
		prop(d, "gallery_post", 50.4 + i * 10.0, 38.8, 0.0, 4.5)
	for i in 15:
		if i not in [8, 9, 10]:
			prop(d, "gallery_rail", 41.9, 40.5 + i * 3.0, 90.0, 9.0)
		if i not in [5, 6, 7]:
			prop(d, "gallery_rail", 90.1, 40.5 + i * 3.0, 90.0, 9.0)
	for i in 16:
		prop(d, "gallery_rail", 43.5 + i * 3.0, 38.9, 0.0, 9.0)
	for c: Array in [[41.0, 82.4, 180.0], [91.4, 82.4, 180.0]]:
		prop(d, "gallery_rail", c[0], c[1], c[2], 9.0)
	prop(d, "ice_machine", 50.0, 36.6, 180.0, 9.0)
	prop(d, "ice_machine", 72.0, 83.4, 0.0, 4.5)
	put(d, 26, 12, G, "v", {}, 2)
	for c: Array in [[16, 13], [27, 13], [16, 26], [27, 26], [16, 19], [27, 18]]:
		put(d, c[0], c[1], G, "o")
	for c: Array in [[51.0, 51.0, 170.0], [55.0, 48.4, 100.0], [77.5, 55.0, 250.0], [77.0, 64.0, 280.0], [58.0, 72.4, 10.0], [66.0, 72.4, -14.0]]:
		prop(d, "lounger", c[0], c[1], c[2], 4.5)
	for c: Array in [[52.6, 48.6], [78.4, 59.6], [62.0, 73.4]]:
		prop(d, "parasol", c[0], c[1], 0.0, 4.5)
	for c: Array in [[48.0, 79.0], [84.6, 79.6]]:
		prop(d, "cactus", c[0], c[1], c[0], 4.5)
	for c: Array in [[53.0, 45.0], [74.0, 45.0], [48.0, 66.0], [83.0, 66.0], [63.0, 80.0]]:
		d.meta.props.append({"light": [1.0, 0.72, 0.86] if c[0] > 60.0 else [0.7, 0.9, 1.0], "energy": 3.4, "range": 16.0, "pos": [c[0], 8.4, c[1]], "on": "power"})
	sells(d, {"sell": "random"}, 22, 27, "s", G)
	sells(d, {"sell": "wire", "wire": "garage", "price": 1250, "name": "Open the garage"}, 30, 21, "e", G)
	sells(d, {"sell": "ammo"}, 24, 12, "n", G)
	# the garage: the van in the middle of the zone to hold, and the way out at the driver's door
	prop(d, "getaway_van", 106.5, 61.5, 180.0, 4.5)
	put(d, 35, 20, G, "Z", {"zone": "van", "w": 4, "d": 4})
	put(d, 36, 20, G, "X", {"dx": -0.2, "dz": 1.2})
	prop(d, "gas_pump", 98.0, 82.0, 0.0, 4.5)
	for c: Array in [[37, 27, "0"], [32, 12, "b"], [37, 15, "r"], [37, 18, "r"], [33, 27, "b"], [32, 24, "0"], [36, 12, "r"], [32, 26, "x"]]:
		put(d, c[0], c[1], G, c[2], {}, 3 if c[2] == "r" and c[1] != 12 else 0)
	for z: float in [40.0, 56.0, 74.0]:
		d.meta.props.append({"light": [1.0, 0.9, 0.7], "pos": [104.0, 7.3, z], "energy": 3.6, "range": 19.0})
	sells(d, {"sell": "upgrade", "needs": "power"}, 37, 22, "e", G)
	sells(d, {"sell": "weapon", "id": "grenade_launcher", "price": 2400}, 37, 13, "e", G)
	sells(d, {"sell": "trap", "wire": "zap_garage", "needs": "power"}, 32, 19, "w", G)
	arc(d, "zap_garage", 32, 20, 90, G)
	sells(d, {"sell": "health"}, 36, 27, "s", G)
	# ---- the cellar: boilers, the generator, and a tunnel under the pool to the garage
	fill(d, 10, 7, 20, 16, C, ".")
	fill(d, 21, 13, 32, 15, C, ".")
	ramp(d, 10, 8, C, "<")
	ramp(d, 33, 14, C, ">")
	prop(d, "generator", 57.0, 28.0, 180.0)
	put(d, 17, 10, C, ")", {"switch": "lever", "wire": "power"}, 2)
	for c: Array in [[14, 14, "x"], [12, 16, "0"], [19, 7, "0"], [18, 7, "b"], [24, 15, "b"], [30, 13, "0"]]:
		put(d, c[0], c[1], C, c[2])
	prop(d, "pipes", 45.0, 49.8, 180.0, 1.8)
	prop(d, "pipes", 78.0, 46.8, 180.0, 1.8)
	for c: Array in [[13, 9], [17, 13], [24, 14], [30, 14], [29, 19]]:
		put(d, c[0], c[1], C, "l", {"color": "#ffc890", "energy": 3.0, "range": 12.0})
	# where the pipes come in from outside, they do too
	fill(d, 26, 18, 32, 20, C, ".")
	boards(d, 28, 17, C)
	put(d, 28, 16, C, ".")
	put(d, 27, 19, C, "W")
	put(d, 31, 19, C, "W")
	fill(d, 10, 19, 16, 21, C, ".")
	boards(d, 13, 18, C)
	put(d, 13, 17, C, ".")
	put(d, 11, 20, C, "W")
	put(d, 15, 20, C, "W")
	sells(d, {"sell": "weapon", "id": "plasma", "price": 2600}, 20, 10, "e", C)
	sells(d, {"sell": "ammo"}, 10, 12, "w", C)
	# ---- the gallery: rooms to the west, the landlord's flat over the lobby, and a terrace on the garage
	fill(d, 0, 0, 43, 33, U, "~")
	room(d, 5, 11, 12, 19, U)
	room(d, 5, 19, 12, 28, U)
	room(d, 14, 5, 25, 11, U)
	fill(d, 5, 5, 13, 10, U, ",")
	fill(d, 26, 5, 38, 10, U, ",")
	fill(d, 31, 12, 38, 28, U, ",")
	fill(d, 26, 11, 38, 11, U, "#")
	fill(d, 13, 12, 30, 12, U, ",")
	for c: Array in [[33, 15], [36, 18], [34, 22], [36, 26]]:
		put(d, c[0], c[1], U, "=", {}, c[1] % 2)
	for c: Array in [[100.0, 62.0, 200.0], [104.0, 63.0, 170.0], [102.0, 77.0, 30.0]]:
		prop(d, "lounger", c[0], c[1], c[2], 9.0)
	prop(d, "parasol", 102.0, 60.6, 0.0, 9.0)
	fill(d, 13, 12, 13, 27, U, ",")
	fill(d, 30, 12, 30, 27, U, ",")
	put(d, 13, 11, U, "#")
	for x in range(32, 38):
		put(d, x, 28, U, "=")
	for y in range(13, 28):
		put(d, 38, y, U, "=", {}, 1)
	ramp(d, 14, 25, G, "^")
	put(d, 14, 23, U, ",")
	ramp(d, 29, 22, G, "^")
	put(d, 29, 20, U, ",")
	for c: Array in [[12, 15, "suite"], [12, 24, "suite"], [19, 11, "flat"]]:
		put(d, c[0], c[1], U, "D", {"on": c[2]}, 1 if c[0] == 12 else 0)
	boards(d, 8, 19, U, false, 3)
	for c: Array in [[8, 11], [14, 8], [25, 8], [35, 11]]:
		boards(d, c[0], c[1], U)
	for c: Array in [[7, 7], [11, 6], [28, 7], [33, 6], [37, 8]]:
		put(d, c[0], c[1], U, "W")
	for c: Array in [[24.0, 42.0], [24.0, 65.0], [30.4, 65.0]]:
		prop(d, "motel_bed", c[0], c[1], 180.0, 9.0)
	prop(d, "front_desk", 53.4, 29.4, 0.0, 9.0)
	prop(d, "motel_bed", 72.0, 19.6, 180.0, 9.0)
	prop(d, "luggage", 48.4, 31.0, 30.0, 9.0)
	put(d, 7, 21, U, "L", {"item": "van_part"})
	put(d, 23, 9, U, "L", {"item": "van_part"})
	for z: float in [46.0, 70.0]:
		d.meta.props.append({"light": [1.0, 0.72, 0.6], "pos": [26.0, 11.8, z], "energy": 3.6, "range": 19.0})
	for x: float in [51.0, 67.0]:
		d.meta.props.append({"light": [1.0, 0.8, 0.6], "pos": [x, 11.8, 24.5], "energy": 3.6, "range": 19.0})
	for c: Array in [[41.0, 38.0], [64.0, 37.5], [91.0, 38.0], [41.0, 74.0], [104.0, 50.0], [104.0, 74.0]]:
		d.meta.props.append({"light": [1.0, 0.8, 0.62], "energy": 3.6, "range": 19.0, "pos": [c[0], 11.8, c[1]], "on": "power"})
	sells(d, {"sell": "wire", "wire": "suite", "price": 1000, "name": "Open the upstairs rooms"}, 13, 17, "w", U)
	sells(d, {"sell": "wire", "wire": "flat", "price": 1500, "name": "Open the landlord's flat"}, 17, 12, "n", U)
	sells(d, {"sell": "perk", "id": "second_wind", "needs": "power"}, 6, 27, "s", U)
	sells(d, {"sell": "weapon", "id": "rail", "price": 2800}, 11, 21, "e", U)
	sells(d, {"sell": "ammo"}, 11, 13, "e", U)
	sells(d, {"sell": "perk", "id": "hot_loads", "needs": "power"}, 21, 6, "n", U)
	sells(d, {"sell": "weapon", "id": "arc_staff", "price": 3000}, 17, 6, "n", U)
	sells(d, {"sell": "trap", "wire": "zap_gallery", "needs": "power"}, 23, 12, "n", U)
	arc(d, "zap_gallery", 24, 12, 90, U)
	# ---- the road, and what's along it
	prop(d, "motel_sign", 58.5, 16.2, 180.0, 13.6)
	d.meta.props[-1]["on"] = "power"
	prop(d, "mint_sedan", 40.0, 8.0, 12.0, 4.5)
	prop(d, "repo_car", 80.0, 7.4, -20.0, 4.5)
	prop(d, "road_sign", 100.0, 4.0, 180.0, 4.5)
	for i in 9:
		prop(d, "road", -56.0 + i * 30.0, -9.0, 180.0, 4.52)
	for i in 8:
		prop(d, "telephone_pole", -40.0 + i * 28.0, -17.0, 180.0, 4.5)
	for p: Array in [[-10.0, 30.0], [-16.0, 74.0], [144.0, 20.0], [150.0, 66.0], [30.0, 116.0], [96.0, 118.0]]:
		prop(d, "cactus", p[0], p[1], p[0] * 7.0, 4.5)
	for p: Array in [[-8.0, 52.0], [-20.0, 10.0], [140.0, 44.0], [146.0, 90.0], [60.0, 112.0], [120.0, 110.0], [6.0, 108.0]]:
		prop(d, "sagebrush", p[0], p[1], p[1] * 11.0, 4.5)
	for p: Array in [[-90.0, -120.0, 15.0], [50.0, -180.0, -10.0], [190.0, -110.0, 30.0], [260.0, 60.0, 80.0], [-170.0, 80.0, 100.0], [90.0, 260.0, 12.0]]:
		prop(d, "mesa", p[0], p[1], p[2], 3.5)
	return d


## A weather station in the snow: from fire to fire on the way there, and back through the blizzard it brings on.
static func _whiteout() -> LevelData:
	var d := LevelData.blank(50, 38, 2, "~")
	room(d, 0, 0, 49, 37, 0, ",")
	d.meta = {"name": "Whiteout", "id": "whiteout", "mode": "mission", "themes": ["snowfield", "snowfield"], "reward": 1100,
		"auto_lights": true, "auto_light_step": 3, "music": "list:cold", "combat_music": "list:combat",
		"weather": {"kind": "snow", "degrees": -5, "inside": 3, "wind_from": 300, "shift": 22, "when": {"beacon": "blizzard"}},
		"survival": {"start": {"food": 50, "water": 42}},
		"areas": [
			{"id": "cabin", "name": "Trailhead Cabin", "rect": [1, 28, 9, 35], "storey": 0},
			{"id": "slope", "name": "The Slope", "rect": [10, 17, 28, 36], "storey": 0},
			{"id": "pass", "name": "The Pass", "rect": [23, 9, 29, 17], "storey": 0},
			{"id": "station", "name": "Weather Station", "rect": [30, 2, 46, 13], "storey": 0},
			{"id": "gallery", "name": "Observation Deck", "rect": [30, 2, 46, 13], "storey": 1},
			{"id": "flats", "name": "The Flats", "rect": [30, 16, 48, 27], "storey": 0},
			{"id": "pad", "name": "Landing Pad", "rect": [38, 29, 48, 36], "storey": 0},
		],
		"objectives": [
			{"type": "switch", "id": "beacon", "wire": "beacon", "text": "Get the station's beacon going", "stage": 0},
			{"type": "reach", "id": "out", "text": "Follow the lamps to the landing pad", "stage": 1},
			{"type": "collect", "id": "log", "item": "log", "text": "Find the observer's log", "optional": true, "stage": 0},
		],
		"waves": {"in_the_white": {"count": 5, "kinds": ["trooper", "skitter", "gunner", "trooper", "skitter"], "interval": 2.0}},
		"hints": [
			{"on": "start", "text": "It's far below zero out there. The dial over your health says how cold it is where you stand, and its ring how cold you are", "late": 3.0, "time": 11.0},
			{"on": "switch:beacon", "text": "You won't see far in this. Go from lamp to lamp, and warm up at the hut on the way", "late": 9.0, "time": 10.0},
		],
		"radio": [
			{"on": "start", "lines": [["Control", "The station up there stopped talking two days ago. Somebody's sitting on it, and they've let the beacon go out."],
				["Control", "Eat something, drink something, and don't stand about in the open. The cold is worse than they are."]]},
			{"on": "area:slope", "lines": [["Control", "See the smoke? They have a fire going, halfway up. I'd want one too."]]},
			{"on": "area:station", "lines": [["Control", "That's the station. The beacon is worked from the deck upstairs."]]},
			{"on": "switch:beacon", "wave": "in_the_white", "lines": [["Control", "I can see you from here! So can the weather, by the look of it. That front is coming in fast."],
				["Control", "I can't land up there in that. Come down to the pad, past the hut. Follow the lamps."]]},
			{"on": "area:pad", "lines": [["Control", "There you are. Get in, there's tea."]]},
		]}
	# --- rock at the edges, so it isn't a box
	for c: Array in [[1, 1, 21, 6], [1, 7, 14, 11], [1, 12, 6, 17], [22, 1, 29, 3], [47, 1, 48, 14], [1, 18, 3, 24], [15, 7, 18, 9], [30, 28, 36, 36], [27, 33, 29, 36],
			[23, 18, 28, 19], [37, 28, 41, 29], [46, 28, 48, 28], [21, 7, 22, 16], [47, 21, 48, 23]]:
		fill(d, c[0], c[1], c[2], c[3], 0, "#")
	# --- the cabin
	room(d, 2, 28, 9, 34, 0)
	put(d, 9, 31, 0, "D", {}, 1)
	put(d, 6, 28, 0, "[")
	put(d, 5, 34, 0, "[")
	put(d, 4, 31, 0, "S", {}, 1)
	put(d, 3, 33, 0, "n")
	put(d, 8, 33, 0, "0")
	put(d, 7, 29, 0, "a")
	put(d, 8, 29, 0, "h")
	put(d, 5, 33, 0, "L", {"give": "ration"})
	put(d, 6, 33, 0, "L", {"give": "bottle"})
	prop(d, "heater", 10.0, 88.2, 180.0)
	prop(d, "table", 17.5, 97.6)
	# --- the slope: rocks and pines, and their camp half way up, with the only fire
	for c: Array in [[13, 27, 14, 28], [18, 31, 19, 32], [12, 21, 12, 22], [25, 27, 26, 27], [16, 24, 16, 25], [23, 23, 23, 24]]:
		fill(d, c[0], c[1], c[2], c[3], 0, "#")
	fill(d, 18, 20, 21, 22, 0, ".")
	put(d, 18, 20, 0, "#")
	put(d, 21, 20, 0, "#")
	put(d, 19, 20, 0, "#")
	put(d, 20, 20, 0, "#")
	put(d, 18, 22, 0, "#")
	prop(d, "campfire", 60.0, 64.8)
	put(d, 21, 21, 0, "b")
	for e: Array in [[19, 21, "e", 1], [20, 23, "g", 0], [15, 29, "k", 3], [22, 28, "e", 3], [13, 18, "k", 1]]:
		put(d, e[0], e[1], 0, e[2], {}, e[3])
	for c: Array in [[17, 27, 0], [21, 30, 1], [11, 25, 0], [20, 25, 0], [24, 21, 1]]:
		put(d, c[0], c[1], 0, "=", {}, c[2])
	for e: Array in [[26, 21, "e", 2], [24, 26, "k", 1], [28, 24, "g", 2]]:     # the last of them before the pass
		put(d, e[0], e[1], 0, e[2], {}, e[3])
	put(d, 27, 20, 0, "0")
	put(d, 25, 20, 0, "=")
	put(d, 19, 22, 0, "L", {"give": "thermos"})
	put(d, 27, 28, 0, "+")
	put(d, 13, 23, 0, "a")
	for t: Array in [[34.0, 80.0], [41.0, 100.0], [52.0, 90.5], [69.0, 101.0], [78.0, 92.0], [36.5, 57.5], [47.0, 58.0], [70.0, 71.0], [80.0, 66.0], [14.0, 78.0], [24.0, 74.0], [61.0, 80.0]]:
		prop(d, "pine", t[0], t[1], fmod(float(t[0]) * 37.0, 360.0))
	# a shed of the observer's, off the way
	room(d, 4, 18, 9, 23, 0)
	put(d, 9, 21, 0, "D", {}, 1)
	put(d, 5, 19, 0, "L", {"item": "log"})
	put(d, 5, 22, 0, "s")
	put(d, 8, 19, 0, "b")
	prop(d, "burn_barrel", 25.4, 67.4)
	d.meta.props[-1]["lit"] = false
	# --- the pass, up to the station's door
	fill(d, 23, 10, 29, 17, 0, ",")
	put(d, 24, 17, 0, ",")
	fill(d, 24, 18, 26, 19, 0, ",")
	fill(d, 23, 4, 29, 9, 0, ",")
	for e: Array in [[26, 12, "g", 0], [24, 6, "k", 0], [27, 9, "e", 0]]:
		put(d, e[0], e[1], 0, e[2], {}, e[3])
	put(d, 25, 14, 0, "=")
	put(d, 28, 11, 0, "=")
	put(d, 24, 9, 0, "b")
	prop(d, "light_post", 88.0, 24.0)
	prop(d, "light_post", 71.5, 52.0)
	prop(d, "pine", 72.0, 15.0, 40.0)
	prop(d, "pine", 85.0, 44.0, 90.0)
	# --- the station: hall, workshop and mess below, the deck above
	room(d, 30, 2, 46, 13, 0)
	room(d, 30, 2, 46, 13, 1)
	put(d, 30, 8, 0, "D", {}, 1)
	fill(d, 37, 3, 37, 8, 0, "#")
	put(d, 37, 6, 0, "D", {}, 1)
	fill(d, 38, 8, 45, 8, 0, "#")
	put(d, 42, 8, 0, "D")
	put(d, 40, 13, 0, "D")
	put(d, 34, 13, 0, "[")
	put(d, 44, 13, 0, "[")
	ramp_x(d, 32, 3, 0, ".")
	prop(d, "heater", 103.0, 37.2)
	for p: Array in [[39, 3, "q"], [40, 3, "q"], [44, 3, "0"], [45, 7, "r"], [31, 12, "d"], [45, 12, "f"], [43, 10, "z"], [38, 11, "p"]]:
		put(d, p[0], p[1], 0, p[2])
	prop(d, "water_tap", 126.0, 37.2)
	for e: Array in [[35, 10, "e", 3], [41, 5, "g", 1], [44, 6, "e", 1], [39, 9, "k", 1]]:
		put(d, e[0], e[1], 0, e[2], {}, e[3])
	put(d, 38, 7, 0, "h")
	put(d, 43, 3, 0, "a")
	put(d, 44, 12, 0, "L", {"give": "ration"})
	put(d, 41, 12, 0, "L", {"give": "thermos"})
	for x: int in [34, 37, 40, 43]:
		put(d, x, 13, 1, "[")
	for y: int in [5, 9]:
		put(d, 30, y, 1, "[", {}, 1)
		put(d, 46, y, 1, "[", {}, 1)
	fill(d, 39, 5, 39, 9, 1, "#")
	put(d, 39, 7, 1, "D", {}, 1)
	put(d, 45, 7, 1, ")", {"switch": "lever", "wire": "beacon", "once": true}, 3)
	for p: Array in [[41, 3, "q"], [42, 3, "q"], [43, 3, "q"], [36, 11, "d"], [33, 11, "0"], [44, 11, "h"], [41, 11, "+"], [32, 8, "a"]]:
		put(d, p[0], p[1], 1, p[2])
	for e: Array in [[36, 8, "g", 3], [42, 9, "u", 3], [35, 5, "e", 3]]:
		put(d, e[0], e[1], 1, e[2], {}, e[3])
	prop(d, "monitor_bank", 132.0, 37.0, 0.0, 4.5)
	# --- the flats: nothing to hold on to but lamps, and a hut in the middle
	for c: Array in [[33, 18, 34, 19], [47, 17, 48, 18], [35, 24, 35, 25], [32, 22, 32, 22]]:
		fill(d, c[0], c[1], c[2], c[3], 0, "#")
	room(d, 38, 18, 43, 23, 0)
	put(d, 40, 18, 0, "D")
	put(d, 42, 23, 0, "D")
	put(d, 38, 21, 0, "[", {}, 1)
	prop(d, "campfire", 118.6, 63.4)
	d.meta.props[-1]["lit"] = false
	put(d, 42, 19, 0, "h")
	put(d, 42, 21, 0, "a")
	put(d, 39, 22, 0, "0")
	put(d, 42, 22, 0, ".")
	put(d, 41, 19, 0, "L", {"give": "bottle"})
	for p: Array in [[121.0, 45.5], [119.0, 52.2], [129.5, 72.5], [133.0, 80.5], [128.4, 91.5]]:
		prop(d, "light_post", p[0], p[1])
	for t: Array in [[108.0, 50.0], [104.5, 74.0], [139.0, 62.0], [112.0, 78.5], [141.0, 77.0], [98.0, 59.5]]:
		prop(d, "pine", t[0], t[1], fmod(float(t[0]) * 53.0, 360.0))
	for w: Vector2i in [Vector2i(34, 16), Vector2i(45, 16), Vector2i(36, 22), Vector2i(46, 25), Vector2i(33, 26)]:
		put(d, w.x, w.y, 0, "W")
	put(d, 37, 16, 0, "=")
	put(d, 45, 20, 0, "=", {}, 1)
	put(d, 40, 26, 0, "=")
	# --- the landing pad
	fill(d, 37, 30, 37, 36, 0, "#")
	put(d, 44, 34, 0, "X", {"on": "beacon"})
	put(d, 40, 32, 0, "0")
	put(d, 47, 31, 0, "b")
	put(d, 39, 35, 0, "+")
	for p: Array in [[121.5, 107.0], [144.0, 107.0], [121.5, 94.5]]:
		prop(d, "light_post", p[0], p[1])
	return d


# ------------------------------------------------------------------ battle royale

## A place for loot (docs/ENGINE.md §16.5). kind: "" anything, rich, guns, supplies.
static func loot(d: LevelData, x: int, y: int, f := 0, kind := "") -> void:
	put(d, x, y, f, "O", {} if kind == "" else {"loot": kind})


## A ramp in any of the four directions, from (x, y) up to the storey above; the landing is two cells on.
static func ramp(d: LevelData, x: int, y: int, f: int, c: String) -> void:
	var way: Vector2i = LevelData.RAMP_DIR[c]
	for i in 2:
		d.set_ch(x + way.x * i, y + way.y * i, f, c)
		d.set_ch(x + way.x * i, y + way.y * i, f + 1, "_")


## A house with a window in every other cell of its walls. `doors`: [side, cells from the corner]; `things` and `up` (what's
## upstairs, with stairs along the north wall; it takes eight cells across): [x, y, character], from the corner.
static func house(d: LevelData, x0: int, y0: int, x1: int, y1: int, doors: Array, things: Array, up: Array = []) -> void:
	for f in (1 if up.is_empty() else 2):
		room(d, x0, y0, x1, y1, f)
		for x in range(x0 + 2, x1 - 1, 2):
			d.set_ch(x, y0, f, "[")
			d.set_ch(x, y1, f, "[")
		for y in range(y0 + 2, y1 - 1, 2):
			d.set_ch(x0, y, f, "[")
			d.set_ch(x1, y, f, "[")
	for r: Array in doors:
		var c := Vector2i(x0 + int(r[1]), y0 if r[0] == "n" else y1) if r[0] in ["n", "s"] else Vector2i(x0 if r[0] == "w" else x1, y0 + int(r[1]))
		put(d, c.x, c.y, 0, "D", {}, 0 if r[0] in ["n", "s"] else 1)
	if not up.is_empty():
		ramp(d, x0 + 2, y0 + 1, 0, ">")
	for f in (1 if up.is_empty() else 2):
		for r: Array in (things if f == 0 else up):
			if r[2] == "O":
				loot(d, x0 + int(r[0]), y0 + int(r[1]), f, str(r[3]) if r.size() > 3 else "")
			else:
				d.set_ch(x0 + int(r[0]), y0 + int(r[1]), f, r[2])


static func _harrow_vale() -> LevelData:
	const N := 110
	var d := LevelData.blank(N, N, 3, "~")
	fill(d, 0, 0, N - 1, N - 1, 0, ",")
	walls(d, 0, 0, N - 1, N - 1, 0)
	for i in N:                        # a stone wall round it all; nobody gets over (fence)
		for c: Vector2i in [Vector2i(i, 0), Vector2i(i, N - 1), Vector2i(0, i), Vector2i(N - 1, i)]:
			d.set_ch(c.x, c.y, 0, "=")
	d.meta = {"name": "Harrow Vale", "id": "arena_harrow_vale", "mode": "arena", "modes": ["royale", "royale_pairs"], "themes": ["countryside", "countryside", "countryside"],
		"ground": true, "fence": true, "roof_default": false, "no_fall_damage": true, "reflex": false, "auto_lights": false, "max_players": 16, "props": [],
		"areas": []}
	for a: Array in [["market", "Market Cross", 45, 45, 66, 66], ["depot", "The Depot", 78, 9, 105, 31], ["pit", "The Clay Pit", 86, 44, 104, 64], ["mere", "The Mere", 9, 67, 39, 95],
			["farm", "Hill Farm", 8, 8, 35, 31], ["station", "Old Station", 43, 5, 69, 18], ["works", "Brickworks", 44, 82, 67, 101], ["row", "Mill Row", 77, 77, 104, 97],
			["fort", "The Old Fort", 6, 43, 27, 61], ["chapel", "The Chapel", 33, 33, 43, 43]]:
		d.meta.areas.append({"id": a[0], "name": a[1], "rect": [a[2], a[3], a[4], a[5]], "storey": -1, "sleep": false, "checkpoint": false})
	# --- the market: four houses round a square with a pool in it
	house(d, 46, 46, 52, 52, [["s", 3], ["e", 3]], [[1, 1, "O"], [5, 5, "O"], [1, 5, "y"], [5, 1, "r"]])
	house(d, 58, 46, 64, 52, [["s", 3], ["w", 3]], [[5, 1, "O"], [1, 5, "O"], [5, 5, "z"], [1, 1, "f"]])
	house(d, 46, 58, 52, 64, [["n", 3], ["e", 3]], [[1, 1, "O"], [5, 4, "O"], [1, 5, "n"]])
	house(d, 58, 58, 66, 65, [["n", 6], ["w", 4]], [[7, 6, "O"], [1, 6, "O"], [4, 5, "z"]], [[7, 1, "O"], [2, 6, "O", "rich"], [6, 5, "n"]])
	fill(d, 54, 54, 56, 56, 0, "'")
	for c: Vector2i in [Vector2i(50, 54), Vector2i(60, 56), Vector2i(54, 50), Vector2i(56, 60)]:
		d.set_ch(c.x, c.y, 0, "=")
	for c: Vector2i in [Vector2i(51, 55), Vector2i(59, 55), Vector2i(55, 49)]:
		loot(d, c.x, c.y)
	# --- the depot: two halls, an office, crates between them
	house(d, 80, 10, 93, 18, [["s", 3], ["s", 10], ["e", 4], ["w", 4]], [[2, 2, "O"], [11, 2, "O", "guns"], [6, 6, "O"], [12, 7, "O"], [4, 3, "0"], [4, 4, "0"], [8, 3, "0"], [8, 5, "0"], [10, 5, "b"]])
	house(d, 80, 23, 93, 30, [["n", 5], ["n", 11], ["w", 3]], [[2, 5, "O"], [7, 2, "O"], [12, 5, "O", "guns"], [5, 4, "0"], [9, 4, "0"], [9, 5, "0"], [3, 2, "b"]])
	house(d, 97, 14, 105, 21, [["w", 4], ["s", 5]], [[7, 6, "O"], [1, 6, "O"], [5, 4, "d"]], [[7, 1, "O", "rich"], [2, 5, "O"], [6, 5, "r"]])
	for c: Vector2i in [Vector2i(84, 20), Vector2i(88, 21), Vector2i(91, 20), Vector2i(96, 25), Vector2i(99, 26), Vector2i(77, 19)]:
		d.set_ch(c.x, c.y, 0, "0")
	loot(d, 86, 21)
	loot(d, 98, 28)
	# --- the clay pit: walled in with brick, a way in from the west and ramps up to its rim
	fill(d, 88, 46, 103, 62, 0, "#")
	fill(d, 88, 46, 103, 62, 1, ",")
	fill(d, 91, 49, 100, 59, 0, ",")
	fill(d, 91, 49, 100, 59, 1, "~")
	fill(d, 88, 53, 90, 55, 0, ",")
	fill(d, 88, 53, 90, 55, 1, "~")
	ramp(d, 99, 51, 0, ">")
	ramp(d, 86, 48, 0, ">")
	ramp(d, 95, 58, 0, "V")
	d.set_ch(95, 60, 0, "#")
	for c: Vector2i in [Vector2i(94, 53), Vector2i(97, 56), Vector2i(93, 57)]:
		d.set_ch(c.x, c.y, 0, "=")
	for c: Array in [[95, 54, 0, "rich"], [92, 50, 0, ""], [98, 57, 0, ""], [102, 47, 1, ""], [90, 61, 1, "guns"], [102, 60, 1, ""]]:
		loot(d, c[0], c[1], c[2], c[3])
	for c: Vector2i in [Vector2i(89, 50), Vector2i(101, 55), Vector2i(94, 47), Vector2i(98, 61)]:
		d.set_ch(c.x, c.y, 1, "=")
	# --- the mere: shallow at the edge, deep further in, a hut on its island and a ford from the east
	for y in range(66, 97):
		for x in range(9, 40):
			var k := Vector2((x - 24.0) / 14.0, (y - 81.0) / 13.0).length()
			var i := Vector2(x - 24.0, y - 81.0).length()
			if k <= 1.0 and i > 4.6:
				d.set_ch(x, y, 0, "/" if k < 0.82 and i > 6.0 and not (y in [80, 81, 82] and x > 24) else "'")
	house(d, 22, 79, 26, 83, [["e", 2], ["w", 2]], [[1, 1, "O", "rich"], [3, 3, "O"]])
	loot(d, 24, 77)
	loot(d, 40, 84)
	loot(d, 12, 69)
	# --- the farm: a barn, the house, two fields behind walls
	house(d, 10, 9, 20, 17, [["s", 5], ["e", 4], ["w", 5]], [[1, 1, "O"], [9, 1, "O", "guns"], [5, 3, "0"], [9, 7, "O"], [3, 5, "b"], [7, 5, "0"]])
	house(d, 25, 9, 33, 16, [["s", 5], ["w", 4]], [[7, 6, "O"], [1, 6, "O"], [6, 3, "z"], [5, 1, "f"]], [[7, 1, "O"], [1, 6, "O"], [6, 6, "n"], [4, 4, "n"]])
	for r: Array in [[9, 21, 20, 30], [23, 21, 34, 30]]:
		walls(d, r[0], r[1], r[2], r[3], 0)
		for y in range(int(r[1]), int(r[3]) + 1):
			for x in range(int(r[0]), int(r[2]) + 1):
				if d.ch(x, y, 0) == "#":
					d.set_ch(x, y, 0, "=" if (x + y) % 9 > 1 else ",")
		loot(d, int(r[0]) + 6, int(r[1]) + 5)
	# --- the station: a long hall, and goods wagons that nobody has moved for years
	house(d, 46, 6, 63, 12, [["s", 3], ["s", 14], ["w", 3], ["e", 3], ["n", 9]], [[2, 1, "O"], [8, 5, "O", "guns"], [15, 1, "O"], [6, 3, "p"], [11, 3, "p"], [16, 5, "v"], [1, 5, "O"]])
	for x: int in [44, 53, 62]:
		fill(d, x, 15, x + 5, 16, 0, "#")
	ramp(d, 51, 16, 0, ">")
	fill(d, 53, 15, 58, 16, 1, ",")
	loot(d, 57, 15, 1, "rich")
	loot(d, 60, 16)
	loot(d, 48, 18)
	# --- the brickworks: one great hall, two floors of it
	house(d, 46, 84, 64, 97, [["n", 13], ["e", 6], ["w", 9], ["s", 5], ["s", 13]],
		[[2, 5, "O"], [9, 2, "O"], [16, 11, "O", "guns"], [7, 10, "O"], [6, 5, "#"], [6, 6, "#"], [12, 5, "#"], [12, 6, "#"], [3, 9, "0"], [10, 8, "0"], [15, 4, "b"], [14, 9, "0"]],
		[[16, 2, "O"], [2, 11, "O", "rich"], [9, 6, "O"], [16, 11, "O"], [6, 9, "="], [12, 4, "="], [12, 9, "0"], [5, 5, "b"]])
	ramp(d, 60, 96, 0, "<")
	loot(d, 55, 100)
	loot(d, 67, 90)
	# --- mill row: six houses either side of a lane
	for i in 3:
		var x := 78 + i * 9
		var up := [[6, 1, "O"], [1, 5, "O", "rich" if i == 1 else ""], [5, 4, "n"]]
		house(d, x, 78, x + 7, 84, [["s", 3], ["n", 5]], [[6, 5, "O"], [1, 5, "O"], [5, 3, "z"]], up if i != 1 else [])
		house(d, x, 90, x + 7, 96, [["n", 6], ["s", 3]], [[6, 4, "O"], [1, 5, "O"], [4, 5, "p"]], up if i == 1 else [])
	for c: Vector2i in [Vector2i(83, 87), Vector2i(91, 88), Vector2i(99, 86)]:
		d.set_ch(c.x, c.y, 0, "=")
	loot(d, 87, 87)
	loot(d, 104, 87)
	# --- the old fort: two steps of brick, grown over
	fill(d, 8, 44, 24, 58, 0, "#")
	fill(d, 8, 44, 24, 58, 1, ",")
	fill(d, 13, 47, 20, 54, 1, "#")
	fill(d, 13, 47, 20, 54, 2, ",")
	ramp(d, 26, 51, 0, "<")
	ramp(d, 14, 60, 0, "^")
	ramp(d, 11, 50, 1, ">")
	ramp(d, 18, 56, 1, "^")
	for c: Array in [[14, 48, 2, "rich"], [19, 53, 2, "guns"], [9, 45, 1, ""], [23, 57, 1, ""], [22, 45, 1, ""], [9, 57, 1, ""]]:
		loot(d, c[0], c[1], c[2], c[3])
	for c: Array in [[16, 47, 2], [20, 50, 2], [16, 54, 2], [22, 49, 1], [10, 47, 1], [12, 56, 1]]:
		d.set_ch(c[0], c[1], c[2], "=")
	# --- the chapel: walls without a roof, and not all of the walls
	walls(d, 34, 35, 42, 41, 0)
	for c: Vector2i in [Vector2i(38, 41), Vector2i(34, 37), Vector2i(42, 39), Vector2i(36, 35), Vector2i(41, 35)]:
		d.set_ch(c.x, c.y, 0, ",")
	for c: Vector2i in [Vector2i(40, 41), Vector2i(34, 39), Vector2i(39, 35)]:
		d.set_ch(c.x, c.y, 0, "&")
	for c: Vector2i in [Vector2i(36, 37), Vector2i(36, 39), Vector2i(40, 37), Vector2i(40, 39)]:
		d.set_ch(c.x, c.y, 0, "=")
	loot(d, 38, 37, 0, "rich")
	loot(d, 35, 40)
	# --- huts here and there, so that no way is without anything
	for h: Array in [[70, 34, "s"], [72, 69, "n"], [28, 37, "e"], [37, 22, "s"], [68, 22, "w"], [71, 102, "n"], [32, 101, "e"], [104, 36, "w"], [5, 34, "e"], [103, 70, "w"], [38, 58, "s"], [72, 58, "n"], [8, 99, "e"]]:
		var x := mini(int(h[0]), N - 7)
		var y := mini(int(h[1]), N - 7)
		house(d, x, y, x + 4, y + 4, [[h[2], 2]], [[1, 1, "O"], [3, 3, "O"]])
	for c: Vector2i in [Vector2i(74, 45), Vector2i(57, 73), Vector2i(48, 27), Vector2i(30, 52), Vector2i(79, 60), Vector2i(62, 36), Vector2i(43, 74), Vector2i(92, 38), Vector2i(22, 36), Vector2i(94, 103)]:
		loot(d, c.x, c.y)
		d.set_ch(c.x + 1, c.y, 0, "0")
	# --- the roads, from the market to every side
	for x: float in [15.0, 90.0, 118.0, 216.0, 243.0]:
		prop(d, "road", x, 166.5, 0.0, 0.02)
	for z: float in [72.0, 102.0, 120.0, 216.0, 231.0]:
		prop(d, "road", 166.5, z, 90.0, 0.02)
	# --- where they start without an airship: all round it
	for i in 16:
		var spot := Vector2(55, 55) + Vector2.from_angle(i * TAU / 16.0) * 47.0
		for tries in 30:
			var c := Vector2i(spot)
			if d.ch(c.x, c.y, 0) == ",":
				put(d, c.x, c.y, 0, "S", {}, int(round(fposmod(i / 4.0 - 1.0, 4.0))) % 4)
				break
			spot = spot.move_toward(Vector2(55, 55), 1.0)
	# --- trees and boulders, at the corners of cells, where nobody has to walk
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var woods := [[74, 40, 9], [30, 60, 8], [66, 72, 9], [40, 30, 8], [72, 26, 7], [18, 38, 7], [36, 98, 9], [74, 98, 8], [100, 74, 7], [96, 40, 7], [55, 34, 9], [55, 74, 8], [30, 45, 7]]
	var had := {}
	for i in 330:
		var spot: Vector2i
		if i % 5 < 4:
			var w: Array = woods[rng.randi() % woods.size()]
			var o := Vector2.from_angle(rng.randf() * TAU) * float(w[2]) * sqrt(rng.randf())
			spot = Vector2i(int(w[0] + o.x), int(w[1] + o.y))
		else:
			spot = Vector2i(rng.randi_range(3, N - 3), rng.randi_range(3, N - 3))
		var free := spot.x > 2 and spot.y > 2 and spot.x < N - 2 and spot.y < N - 2 and not (spot.y > 53 and spot.y < 58) and not (spot.x > 53 and spot.x < 58)
		for y in range(spot.y - 1, spot.y + 1):
			for x in range(spot.x - 1, spot.x + 1):
				free = free and d.ch(x, y, 0) == ","
		for by: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			free = free and not had.has(spot + by)
		if free and not had.has(spot):
			had[spot] = true
			prop(d, "tree" if rng.randf() < 0.8 else "rock", spot.x * 3.0, spot.y * 3.0, float(rng.randi_range(0, 359)))
	Wilds.park(d, 16)
	return d


# ------------------------------------------------------------------ the bigger battle royales (gen_places.gd)

## 660 metres a side, for thirty.
static func _larkmoor() -> LevelData:
	return load("res://game/tools/gen_places.gd").vale({"n": 220, "name": "Larkmoor", "id": "arena_larkmoor", "theme": "moorland", "fighters": 30, "seed": 21,
		"lakes": [[52, 160, 38, 30], [168, 74, 15, 11]],
		"places": [["town", "town", "Larkmoor", 112, 108, 0], ["airfield", "airfield", "Windle Airfield", 160, 26, 0], ["castle", "castle", "Garrow Keep", 40, 40, 1],
			["harbour", "harbour", "Heron Quay", 57, 141, 0], ["manor", "manor", "Ashby Hall", 182, 122, 1], ["scrapyard", "scrap", "The Breakers", 184, 186, 0],
			["village", "upper", "Upper Sallow", 98, 38, 0], ["village", "nether", "Nether Sallow", 118, 194, 0], ["orchard", "orchard", "The Orchard", 146, 158, 2],
			["camp", "camp", "Tinker's Camp", 66, 82, 0], ["pit", "pit", "Slate Pit", 24, 92, 0], ["lookout", "lookout", "Beacon Hill", 90, 172, 1]],
		"knolls": 9, "huts": 34, "crates": 44, "hedges": 70, "woods": 34, "trees": 1150, "green": ["fir", "fir", "fir", "tree", "rock"],
		"royale": {"flight": 38.0, "height": 120.0, "spare": 0.3, "stages": [{"wait": 105, "close": 60, "size": 0.58, "hurt": 2}, {"wait": 50, "close": 45, "size": 0.34, "hurt": 3},
			{"wait": 35, "close": 35, "size": 0.18, "hurt": 5}, {"wait": 25, "close": 30, "size": 0.08, "hurt": 8}, {"wait": 18, "close": 30, "size": 0.0, "hurt": 12}]}})


## A square kilometre in ink and flat colour, for fifty: the country of the other three round one lake, a forest, and a base up
## on the mountain. Wilds makes the land (docs/ENGINE.md §10.17); what is where is said here.
static func _halcyon_ridge() -> LevelData:
	var P: GDScript = load("res://game/tools/gen_places.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 51
	var places := []
	for r: Array in [
			# what, its name, the middle of it, quarter turns, whose walls, what's underfoot, level ground in one piece
			["compound", "Summit Base", 204, 92, 0, "bunker", "gravel", true], ["lookout", "Eagle Point", 262, 52, 0, "bunker", "", true], ["camp", "Climbers' Camp", 292, 104, 1, "timber", "", false],
			["town", "Halcyon", 214, 176, 0, "countryside", "gravel", true], ["harbour", "Mirror Quay", 118, 142, 0, "countryside", "", true], ["chapel", "The Hermitage", 132, 182, 0, "moorland", "", true],
			["farm", "Barley Farm", 176, 228, 2, "countryside", "", false], ["orchard", "The Orchard", 262, 166, 2, "countryside", "", false], ["depot", "Freight Yard", 300, 160, 1, "bunker", "gravel", true],
			["row", "Mill Row", 170, 140, 1, "countryside", "", true],
			["castle", "Garron Hold", 46, 48, 1, "moorland", "gravel", true], ["village", "Upper Moss", 104, 38, 0, "moorland", "", false], ["pit", "Slate Quarry", 34, 104, 0, "moorland", "gravel", true],
			["scrapyard", "The Breakers", 82, 88, 0, "bunker", "dirt", true], ["station", "Moor Halt", 152, 64, 1, "moorland", "gravel", true],
			["village", "Fernley", 78, 246, 1, "timber", "", false], ["works", "The Sawmill", 38, 206, 1, "timber", "dirt", true], ["manor", "Larch Hall", 40, 292, 1, "timber", "", true], ["camp", "Woodcutters' Camp", 112, 288, 0, "timber", "", false],
			["town", "Redwater", 258, 236, 2, "adobe", "sand", true], ["airfield", "Longstrip", 198, 300, 0, "bunker", "sand", true], ["fort", "Fort Cinder", 302, 206, 0, "drylands", "", true], ["power", "Sunfield Power", 292, 296, 0, "drylands", "gravel", true],
			["village", "Millet", 150, 266, 0, "adobe", "", false]]:
		places.append({"piece": Wilds.blueprint("compound", rng) if r[0] == "compound" else P.pieces(r[0], rng), "name": r[1], "at": [r[2], r[3]], "turn": r[4], "walls": r[5], "yard": r[6], "flat": r[7]})
	var d := Wilds.make({"players": 50, "n": 330, "name": "Halcyon Ridge", "id": "arena_halcyon_ridge", "style": "americano", "theme": "countryside", "seed": 51,
		"rough": [3.0, 28.0], "tops": 48.0,
		"shapes": [
			{"kind": "ridge", "line": [[176, 34], [232, 58], [300, 52]], "r": 62, "up": 40, "crags": 0.35},          # the range, with its two peaks
			{"kind": "mountain", "at": [244, 66], "r": 58, "up": 34}, {"kind": "mountain", "at": [292, 44], "r": 34, "up": 18},
			{"kind": "level", "at": [204, 92], "r": [27, 22], "rim": 13, "to": 30}, {"kind": "level", "at": [262, 52], "r": 11, "rim": 8, "to": 55}, {"kind": "level", "at": [292, 104], "r": 15, "rim": 12, "to": 11},
			{"kind": "plateau", "at": [48, 50], "r": 26, "up": 9, "rim": 12}, {"kind": "hill", "at": [96, 66], "r": 24, "up": 8}, {"kind": "hill", "at": [60, 124], "r": 22, "up": 10},
			{"kind": "hill", "at": [30, 250], "r": 24, "up": 12}, {"kind": "hill", "at": [96, 218], "r": 20, "up": 9}, {"kind": "ridge", "line": [[60, 316], [110, 312], [140, 296]], "r": 15, "up": 11},
			{"kind": "ridge", "line": [[226, 270], [262, 276], [306, 262]], "r": 15, "up": 13}, {"kind": "hill", "at": [312, 236], "r": 18, "up": 10}, {"kind": "hill", "at": [166, 200], "r": 14, "up": 6}],
		"lakes": [[126, 176, 44, 34, 1.5], [92, 270, 13, 10, 3.0], [226, 210, 14, 9, 2.5], [306, 128, 10, 8, 4.0]],
		"looks": ["grass", {"look": "heath", "at": [74, 74], "r": [92, 74]}, {"look": "forest", "at": [66, 252], "r": [84, 74]}, {"look": "dry", "at": [252, 262], "r": [92, 66]},
			{"look": "forest", "at": [246, 128], "r": [34, 16]}, {"look": "sand", "shore": 2.5}, {"look": "rock", "above": 22}, {"look": "snow", "above": 33}, {"look": "rock", "steep": 1.5}],
		"places": places, "huts": 58, "crates": 74, "fences": 110,
		"royale": {"flight": 54.0, "height": 170.0, "spare": 0.25}})
	return d


## A square kilometre, for fifty.
static func _tarrow_reach() -> LevelData:
	return load("res://game/tools/gen_places.gd").vale({"n": 330, "name": "Tarrow Reach", "id": "arena_tarrow_reach", "theme": "drylands", "fighters": 50, "seed": 34,
		"river": 0.4, "lakes": [[262, 226, 44, 32], [48, 92, 20, 15]],
		"places": [["town", "town", "Tarrow", 176, 168, 0], ["town", "eastgate", "Eastgate", 286, 116, 2], ["airfield", "airfield", "Longstrip", 226, 34, 0], ["castle", "castle", "The Citadel", 46, 42, 0],
			["harbour", "harbour", "Reedwater", 258, 203, 0], ["power", "power", "Tarrow Power", 70, 222, 0], ["manor", "manor", "Summerfield", 190, 284, 2], ["scrapyard", "scrap", "The Boneyard", 292, 292, 1],
			["village", "millet", "Millet", 94, 116, 1], ["village", "copper", "Copperhill", 232, 128, 0], ["village", "south", "Southwell", 92, 298, 0], ["orchard", "orchard", "The Olive Rows", 184, 92, 0],
			["camp", "camp", "Drover's Camp", 102, 52, 0], ["camp", "wells", "The Wells", 236, 268, 1], ["pit", "pit", "Red Pit", 24, 164, 1], ["works", "works", "The Kilns", 34, 280, 1],
			["depot", "depot", "Freight Yard", 300, 34, 2], ["station", "station", "Halfway Halt", 176, 34, 1], ["fort", "fort", "Fort Amber", 304, 172, 0], ["farm", "farm", "Barley Farm", 74, 172, 2],
			["row", "row", "Weaver's Row", 214, 222, 1], ["lookout", "lookout", "Signal Hill", 148, 226, 0], ["chapel", "chapel", "The Shrine", 172, 126, 0]],
		"knolls": 20, "huts": 62, "crates": 70, "hedges": 150, "woods": 56, "trees": 1700, "green": ["tree", "tree", "rock", "rock"],
		"royale": {"flight": 54.0, "height": 160.0, "spare": 0.25, "stages": [{"wait": 130, "close": 80, "size": 0.56, "hurt": 2}, {"wait": 70, "close": 60, "size": 0.33, "hurt": 3},
			{"wait": 45, "close": 45, "size": 0.17, "hurt": 5}, {"wait": 30, "close": 35, "size": 0.07, "hurt": 8}, {"wait": 20, "close": 30, "size": 0.0, "hurt": 12}]}})
