class_name FlagStand
extends Node3D
## Where a team's flag stands (BERT-FORGE §16.3): a row {"flag": "red"} or {"flag": "blue"} in the sidecar's "props" of an
## arena. A map without them has its flags in the middle of each team's spawns. Only seen in a match that is about flags.

const TEAMS := ["red", "blue"]

## Of the red team and of the blue one, as the player sees them (Palette).
static var COLORS: Array:
	get: return Palette.teams()

var team := 0


static func make(p: Dictionary) -> FlagStand:
	var s := FlagStand.new()
	s.team = maxi(TEAMS.find(str(p.get("flag", "red"))), 0)
	s.visible = false
	return s


## What's wrong with this one, "" for nothing.
static func problem(d: LevelData, p: Dictionary) -> String:
	if not TEAMS.has(str(p.get("flag", ""))):
		return "This flag is nobody's: say \"red\" or \"blue\"."
	var c := LevelData.world_to_cell(GrapplePoint.at(p) + Vector3.UP * 0.2)
	if c.z >= d.floors() or not Ladder.stands(d, c):
		return "Nobody can get to this flag: there's no floor under it."
	return ""


## Where a team's flag is in this level: its stand, or where its players start.
static func home_in(level: GridLevel, who: int) -> Vector3:
	for s in level.flag_stands:
		if s.team == who:
			return s.global_position
	var pts := level.spawn_points("RB"[who])
	if pts.is_empty():
		pts = level.spawn_points("S")
		if pts.is_empty():
			return Vector3.INF
		return level.nearest_floor(pts[0].pos if who == 0 else pts[pts.size() - 1].pos)
	var mid := Vector3.ZERO
	for p: Dictionary in pts:
		mid += p.pos
	return level.nearest_floor(mid / pts.size())


func _ready() -> void:
	base(self, COLORS[team], team)


## The plate it stands on.
static func base(on: Node3D, c: Color, who := -1) -> void:
	if who >= 0:                         # the team's sign, flat on top
		Emblem.plate(on, Emblem.TEAMS[who], 0.3, Vector3(0, 0.205, 0), Vector3.UP, c, false)
	for r: Array in [[0.85, 0.08, Elevator._metal(Color("#30343f"))], [0.7, 0.14, Elevator._lamp(c, 1.2)], [0.55, 0.2, Elevator._metal(Color("#30343f"))]]:
		var mi := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = r[0]
		m.bottom_radius = r[0]
		m.height = r[1]
		m.radial_segments = 20
		mi.mesh = m
		mi.position.y = float(r[1]) * 0.5
		mi.material_override = r[2]
		on.add_child(mi)


## The flag itself: a pole and a cloth that moves.
static func cloth(c: Color, who := -1) -> Node3D:
	var root := Node3D.new()
	Elevator._box(root, Vector3(0.07, 2.3, 0.07), Vector3(0, 1.15, 0), Elevator._metal(Color("#c9ccd4")))
	Elevator._box(root, Vector3(0.13, 0.13, 0.13), Vector3(0, 2.34, 0), Elevator._lamp(c, 1.5))
	var mat := Elevator._lamp(c, 0.55)
	for i in 6:
		var strip := Elevator._box(root, Vector3(0.19, 0.72 - i * 0.03, 0.035), Vector3(0.13 + i * 0.18, 1.88, 0), mat)
		strip.set_meta("wave", i)
		if i == 2 and who >= 0:
			for s: float in [-1.0, 1.0]:
				Emblem.plate(strip, Emblem.TEAMS[who], 0.19, Vector3(0, 0, s * 0.045), Vector3(0, 0, s), Color("#14161d"), false)
	return root


static func wave(flag: Node3D) -> void:
	var t := Time.get_ticks_msec() * 0.004
	for c: Node3D in flag.get_children():
		if c.has_meta("wave"):
			var i: int = c.get_meta("wave")
			c.position.z = sin(t - i * 0.8) * 0.035 * i
			c.rotation.y = -cos(t - i * 0.8) * 0.16


## For the editor.
static func palette() -> Array:
	return [0, 1].map(func(t: int) -> Dictionary: return {"id": "flag:" + TEAMS[t], "label": ["Red flag", "Blue flag"][t], "sub": "Capture the Flag", "row": {"flag": TEAMS[t]}, "color": "#" + (COLORS[t] as Color).to_html(false),
		"desc": "Where this team's flag stands. Put it far from the other one, with more than one way in. Without one it's in the middle of where the team starts (%s cells)." % "RB"[t]})


## The row for the sidecar when one is put at `at`: in the middle of the cell.
static func put(row: Dictionary, at: Vector3) -> Dictionary:
	var c := LevelData.world_to_cell(at + Vector3.UP * 0.1)
	var mid := LevelData.cell_center(c.x, c.y, c.z)
	return row.merged({"pos": [mid.x, snappedf(at.y, 0.01), mid.z]})


static func stand_in(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	var who := maxi(TEAMS.find(str(p.get("flag", "red"))), 0)
	base(root, COLORS[who], who)
	root.add_child(cloth(COLORS[who], who))
	return root
