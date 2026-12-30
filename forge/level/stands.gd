class_name Stands
extends RefCounted
## What a game mode has standing about in a level, for the editor and the validator: flags (FlagStand), buying points (BuySpot),
## boards across an opening (Boards), lightning gates (ArcGate). Each is a row in the sidecar's "props" that its own script knows
## all about; this only says which.

const KEYS := {"flag": "res://forge/level/flag_stand.gd", "sell": "res://forge/level/buy_spot.gd", "boards": "res://forge/level/boards.gd", "arc": "res://forge/level/arc_gate.gd"}


## "flag", "sell", "boards", "arc", or "" for anything else.
static func key(p: Dictionary) -> String:
	for k: String in KEYS:
		if p.has(k):
			return k
	return ""


static func is_one(p: Dictionary) -> bool:
	return key(p) != ""


static func palette() -> Array:
	return FlagStand.palette() + BuySpot.palette() + Boards.palette() + ArcGate.palette()


## The row for the sidecar when one is put at `at`.
static func put(d: LevelData, row: Dictionary, at: Vector3, yaw: float) -> Dictionary:
	match key(row):
		"flag":
			return FlagStand.put(row, at)
		"boards", "arc":
			return Boards.put(d, row, at, yaw)
	return BuySpot.put(d, row, at, yaw)


## What's wrong with this one, "" for nothing.
static func problem(d: LevelData, p: Dictionary) -> String:
	match key(p):
		"flag":
			return FlagStand.problem(d, p)
		"sell":
			return BuySpot.problem(d, p)
		"boards":
			return Boards.problem(d, p)
		"arc":
			return ArcGate.problem(d, p)
	return ""


static func title(p: Dictionary) -> String:
	match key(p):
		"flag":
			return "Flag"
		"sell":
			return BuySpot.name_of(p)
		"boards":
			return "Boarded window" if p.get("window", false) == true else "Boarded doorway"
	return "Lightning gate"


static func stand_in(p: Dictionary) -> Node3D:
	match key(p):
		"flag":
			return FlagStand.stand_in(p)
		"boards":
			return Boards.stand_in(p)
		"arc":
			return ArcGate.stand_in(p)
	return BuySpot.stand_in(p)


## Its entry in the palette.
static func brush(p: Dictionary) -> String:
	match key(p):
		"boards":
			return "boards:window" if p.get("window", false) == true else "boards"
		"arc":
			return "arc_gate"
	return "%s:%s" % [key(p), p[key(p)]]
