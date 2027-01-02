class_name GridLevel
extends Node3D
## A level built from LevelData (BERT-FORGE §10.6): geometry, environment, world entities
## (doors, windows, pickups, props, objectives...), the path graph and the room graph, and the
## queries enemies and the player use. Game modes (missions, arena, hub) build one of these and
## spawn players / enemies at its markers.

signal noise(pos: Vector3, radius: float, source: Node)
signal cell_changed(cell: Vector3i)

const C := LevelData.CELL
const H := LevelData.STOREY
## What somebody can do to get where they're going, for find_path().
const CLIMB := 1
const SWIM := 2
const RIDE := 4                 # elevators
const ZIP := 8                  # ziplines
const HOOK := 16                # grapple points with a ledge
const BREAK := 32               # in through a boarded-up window (Boards): only enemies do

var data: LevelData
var markers := {}              # char -> Array of {cell, pos, rot, opts}
var astar := AStar3D.new()      # for somebody who walks and climbs ladders; others: graph_for()
var water: WaterMap
var ladders: Array[Ladder] = []
var pickups: PickupMap          # where everything lies that can be picked up; null in the editor
var ziplines: Array[Zipline] = []
var grapples: Array[GrapplePoint] = []
var flag_stands: Array[FlagStand] = []
var _sills := {}                # Vector3i -> true: a window only enemies climb through (Boards)
var vehicles: Array[Vehicle] = []        # what can be driven (§4.14)
var _drive: DriveMap
var room_of := {}              # point id -> room index
var room_links := {}           # room -> {room: true}
var placed := {}               # "f:x:y", or "prop:<n>" for the sidecar's -> the node made for it
var doors := {}                # "f:x:y" -> Door
var windows := {}              # Vector3i -> WindowPane
var areas: LevelAreas          # the level's areas (§10.8); null in the editor's walk mode
var preview := false           # editor walk mode: no AI, no pickups respawn logic
var geometry: Node3D
var entities: Node3D
var env: WorldEnvironment
var sun: DirectionalLight3D
var wires: Wires               # what the switches turn, and what it works (§10.11)
var falls: Falls               # puts back whoever drops out of the level (§10.12)
var weather: Weather           # rain, snow, wind (§10.14); its `on` says whether there is any
var under_water: UnderWater
var stealth: Stealth           # who has noticed what, the alarm, light and dark (§7.13)
var shine := 1.0               # how much of the sky's light there is (Blackout)
var _blackout: Blackout
var drops := false             # is there anywhere to fall out of it? Then those who think for themselves look where they step
var land: Land                 # hills and roads (§10.16); null on level ground
var space: Space               # stars, rocks and nothing that falls (§10.19); null on the ground
var _broken := {}
## Optional hook: enemies path through and ride elevators. Off unless the level sidecar sets
## "ai_elevators": true or the project setting bert_forge/ai_elevators is true.
var ai_elevators := false
var elevators := {}            # Vector2i cell -> Elevator
var built_on := -1                  # frames drawn when it was built: still the same = nobody has seen it yet


static func create(d: LevelData, preview_mode := false) -> GridLevel:
	var g := GridLevel.new()
	g.name = "Level"
	g.data = d
	g.preview = preview_mode
	return g


func _exit_tree() -> void:
	if land and LevelData.land == land:
		LevelData.land = null


func _ready() -> void:
	built_on = Engine.get_frames_drawn()
	add_to_group("level")
	if data:
		build()


func build() -> void:
	for c in get_children():
		c.queue_free()
	geometry = Node3D.new()
	geometry.name = "Geometry"
	add_child(geometry)
	entities = Node3D.new()
	entities.name = "Entities"
	add_child(entities)
	land = Land.of(data)
	LevelData.land = land
	water = WaterMap.new(data)
	ladders = Ladder.all(data)
	AmericanoLook.begin(data)
	_build_geometry()
	_build_environment()
	_build_surroundings()
	wires = Wires.new()
	wires.setup(self)
	add_child(wires)
	stealth = Stealth.new()
	stealth.setup(self)
	add_child(stealth)
	if not preview:
		pickups = PickupMap.new()
		add_child(pickups)
	space = null
	if Space.wanted(data):
		space = Space.new()
		space.setup(self)
	_scan_and_spawn()
	_spawn_props()
	if space:
		add_child(space)
	if wide():
		for n in entities.get_children():
			if n is Prop:
				(n as Prop).seen_from_afar()
	_spawn_elevators()
	_auto_lights()
	stealth.count_lamps()
	weather = Weather.new()
	weather.setup(self)
	add_child(weather)
	Blood.warm(self)
	Fx.warm()
	if AmericanoLook.active:
		AmericanoLook.dress(entities)
	build_graph()
	if not water.is_empty() and not Game.no_screen:
		under_water = UnderWater.new(self)
		add_child(under_water)
	drops = ["`", "\"", "_", "~"].any(func(c: String) -> bool: return data.find_all(c).any(func(at: Vector3i) -> bool: return at.z == 0))
	falls = Falls.new()
	falls.setup(self)
	add_child(falls)
	if not preview:
		var md := MusicDirector.new()
		md.name = "Music"
		add_child(md)
		md.setup(self)
		areas = LevelAreas.new()
		areas.name = "Areas"
		add_child(areas)
		areas.setup(self)


## The lights go out, or come back (§10.18).
func blackout(yes: bool) -> void:
	if _blackout == null:
		if not yes:
			return
		_blackout = Blackout.new()
		_blackout.setup(self)
		add_child(_blackout)
	_blackout.turn(yes)


func is_dark() -> bool:
	return _blackout != null and _blackout.out


## More than two pieces across (LevelMesher): what's far away is drawn more simply then.
func wide() -> bool:
	return maxi(data.width, data.height) > LevelMesher.PIECE * 2


## How far a camera has to see here, in metres: over a big level nearly all of it.
static func sight(tree: SceneTree) -> float:
	var lv := tree.get_first_node_in_group("level") as GridLevel if tree else null
	if lv and lv.space:
		return clampf(lv.space.radius * 2.4, 600.0, 8000.0)
	return clampf(maxf(lv.data.width, lv.data.height) * C, 400.0, 1000.0) if lv and lv.data else 400.0


func _build_geometry() -> void:
	for c in geometry.get_children():
		c.queue_free()
	var m := LevelMesher.new(data)
	m.skip = _broken
	m.build()
	m.commit(geometry)
	m.collision_body(geometry)


func rebuild_geometry() -> void:
	_build_geometry()


# ------------------------------------------------------------------ environment

func _build_environment() -> void:
	var th: Dictionary = Registry.theme(data.meta.get("env_theme", data.theme_for(0)))
	var e: Dictionary = (th.get("env", {}) as Dictionary).merged(data.meta.get("env", {}), true)      # a level can change the light
	env = WorldEnvironment.new()
	var en := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(e.get("sky_top", "#1a2a48"))
	sm.sky_horizon_color = Color(e.get("sky_horizon", "#6a7a98"))
	sm.ground_horizon_color = Color(e.get("sky_horizon", "#6a7a98"))
	sm.ground_bottom_color = Color(e.get("ground", "#20242c"))
	sm.sun_angle_max = 20.0
	sky.sky_material = Space.sky(data) if Space.wanted(data) else sm
	en.background_mode = Environment.BG_SKY
	en.sky = sky
	en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	en.ambient_light_color = Color(e.get("ambient", "#8890a8"))
	en.ambient_light_energy = float(e.get("ambient_energy", 0.55))
	en.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	en.tonemap_exposure = float(e.get("exposure", 1.0))
	en.glow_enabled = bool(e.get("glow", true))
	en.glow_intensity = 0.6
	en.glow_bloom = 0.05
	en.ssao_enabled = bool(e.get("ssao", true))
	en.ssao_radius = 1.2
	en.ssao_intensity = 1.6
	if float(e.get("fog_density", 0.0)) > 0.0:
		en.fog_enabled = true
		en.fog_light_color = Color(e.get("fog", "#6a7a98"))
		en.fog_density = float(e.get("fog_density", 0.0))
		en.fog_sky_affect = float(e.get("fog_sky", 1.0))
	en.adjustment_enabled = true
	en.adjustment_saturation = 1.0
	en.adjustment_contrast = 1.06
	if AmericanoLook.active:
		AmericanoLook.environment(en, e)
		var ink := AmericanoLook.ink_pass()
		if ink:
			add_child(ink)
	env.environment = en
	Video.adopt(env)
	add_child(env)
	sun = DirectionalLight3D.new()
	var ang: Array = e.get("sun_angle", [-55.0, 35.0])
	sun.rotation_degrees = Vector3(float(ang[0]), float(ang[1]), 0)
	sun.light_color = Color(e.get("sun", "#fff4e0"))
	sun.light_energy = float(e.get("sun_energy", 1.0))
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0 if not Space.wanted(data) else 420.0
	add_child(sun)


static func _ground_material(theme_id: String) -> Material:
	return LevelMesher.material(theme_id, "ground" if Registry.theme(theme_id).has("ground") else "floor")


## What each surface pattern sounds like to walk on (the numbers: themes), where its row has no "steps" of its own.
const FEET := {0: "stone", 1: "tile", 2: "wood", 3: "stone", 4: "tile", 5: "metal", 6: "grate", 7: "soft", 8: "stone", 9: "soft", 10: "tile", 11: "metal", 12: "tile", 13: "grass", 14: "dirt",
	15: "wood", 16: "stone"}


## What's under somebody's feet, for the sound of their steps: stone, tile, wood, metal, grate, soft, grass, dirt, gravel, sand, snow or mud.
func underfoot(at: Vector3) -> String:
	var c := LevelData.world_to_cell(at)
	var inside := data.roofed(c.x, c.y, c.z)
	if weather and weather.on and weather.cover > 0.3 and weather.open_at(at + Vector3.UP):
		return weather.lies()
	var row := {}
	if land and not inside:
		row = Land.ground(land.look_at(at.x, at.z))
	if row.is_empty():
		var th: Dictionary = Registry.theme(data.theme_for(c.z))
		row = th.get("ground", {}) if th.has("ground") and not inside else th.get("floor", {})
	return str(row.get("steps", FEET.get(int(row.get("pattern", 0)), "stone")))


## The theme of the walls here: the storey's, or that of the last of the sidecar's "walls" the cell is in (§10.4).
static func theme_at(d: LevelData, cell: Vector3i) -> String:
	var out := d.theme_for(cell.z)
	for r: Dictionary in d.meta.get("walls", []):
		if cell.x >= int(r.rect[0]) and cell.y >= int(r.rect[1]) and cell.x <= int(r.rect[2]) and cell.y <= int(r.rect[3]):
			if not r.has("storey") or int(r.storey) == cell.z:
				out = str(r.theme)
	return out


## Two sidecar extras for levels out in the open. "ground": true (or a theme id) carries the floor on
## to the horizon; "fence": true stops people at the edge of the grid with a wall nobody sees.
func _build_surroundings() -> void:
	var w := data.width * C
	var d := data.height * C
	var g: Variant = data.meta.get("ground", false)
	if g is String or g == true:
		var mi := MeshInstance3D.new()
		mi.name = "Ground"
		mi.mesh = _ground_mesh(w, d)
		mi.position.y = data.street() * LevelData.STOREY
		mi.material_override = LevelMesher.material("land:" + land.looks[0], "ground") if land else _ground_material(g if g is String else data.theme_for(data.street()))
		geometry.add_child(mi)
	if data.meta.get("fence", false) == true:
		var body := StaticBody3D.new()
		body.name = "Fence"
		body.collision_layer = Layers.SNAG
		body.collision_mask = 0
		for s: Array in [[Vector3(w * 0.5, 0, -0.5), Vector3(w + 2, 200, 1)], [Vector3(w * 0.5, 0, d + 0.5), Vector3(w + 2, 200, 1)],
				[Vector3(-0.5, 0, d * 0.5), Vector3(1, 200, d + 2)], [Vector3(w + 0.5, 0, d * 0.5), Vector3(1, 200, d + 2)]]:
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = s[1]
			cs.shape = bs
			cs.position = s[0]
			body.add_child(cs)
		geometry.add_child(body)


## Flat to the horizon, but for the cells where there's water, or a way down to a basement.
func _ground_mesh(w: float, d: float) -> Mesh:
	var far := 800.0
	var rects: Array[Rect2] = []
	var f := data.street()
	if land == null and water.is_empty() and f == 0 and data.find_all("`").is_empty() and data.find_all("\"").is_empty():
		rects.append(Rect2(w * 0.5 - far, d * 0.5 - far, far * 2.0, far * 2.0))
	else:
		rects = [Rect2(-far, -far, far * 2.0 + w, far), Rect2(-far, d, far * 2.0 + w, far), Rect2(-far, 0, far, d), Rect2(w, 0, far, d)]
		for y in (0 if land else data.height):
			var from := 0
			for x in data.width + 1:
				if x == data.width or water.cells.has(Vector3i(x, y, f)) or f > 0 and data.ch(x, y, f) in ["_", "~", "E", "`", "\""] or f == 0 and data.ch(x, y, f) in ["`", "\""]:
					if x > from:
						rects.append(Rect2(from * C, y * C, (x - from) * C, C))
					from = x + 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rects:
		for p: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(r.position.x + r.size.x * p.x, -0.04, r.position.y + r.size.y * p.y))
	return st.commit()


# ------------------------------------------------------------------ entities

func _scan_and_spawn() -> void:
	markers.clear()
	doors.clear()
	placed.clear()
	ziplines.clear()
	grapples.clear()
	for f in data.used():
		for y in data.height:
			for x in data.width:
				var c := data.ch(x, y, f)
				if c == "#" or c == "." or c == "," or c == "~" or c == "_" or c == "`" or c == "=" or c == "|" or LevelData.is_water(c) or LevelData.is_ramp(c):
					continue
				var cell := Vector3i(x, y, f)
				var pos := LevelData.cell_center(x, y, f)
				var info := {"cell": cell, "pos": pos, "rot": data.rot(x, y, f), "opts": data.opts(x, y, f), "char": c}
				if not markers.has(c):
					markers[c] = []
				markers[c].append(info)
				_spawn_cell(c, info)


## What the game puts in a cell for the characters that need no more than the level to be built: doors, glass, walls
## that break, lamps, hazards, pickups, jump pads. null for the rest. The editor shows the same ones.
static func fitting(d: LevelData, cell: Vector3i, c: String, o: Dictionary) -> Node3D:
	match c:
		"D", "1", "2", "3":
			var door := Door.new()
			door.lock_color = LevelData.KEY_COLORS.get(c, "")
			door.style = o.get("door", "swing")
			door.paint = Registry.theme(theme_at(d, cell)).get("door", {})
			if not Wires.heard(o).is_empty():              # the colour of the switch that works it
				door.paint = door.paint.merged({"strip": Wires.color_of(d, Wires.heard(o)[0])}, true)
				door.emblem = Wires.emblem_of(d, Wires.heard(o)[0])
			door.along_z = LevelMesher.opening_along_z(d, cell.x, cell.y, cell.z)
			door.cell = cell
			return door
		"(", "[", "{":
			var w := WindowPane.new()
			w.sill = LevelData.WINDOW_SILL[c]
			w.along_z = LevelMesher.opening_along_z(d, cell.x, cell.y, cell.z)
			return w
		"&":
			var bw := BreakableWall.new()
			bw.cell = cell
			bw.theme_id = theme_at(d, cell)
			return bw
		"l":
			return hanging_light(d, cell, o)
		":":
			return Hazards.spawn(o.get("hazard", "oil"), o, d.rot(cell.x, cell.y, cell.z))
		"x":
			return ExplosiveBarrel.new()
		"h", "+", "a", "s", "*", "c", "!", "@", "$", "L":
			var p := Pickup.new()
			p.kind = {"h": "health", "+": "armor", "a": "ammo", "s": "ammo", "*": "ammo", "c": "ammo",
				"!": "key", "@": "key", "$": "key", "L": "collectible"}[c]
			if c == "L" and str(o.get("give", "")) != "":      # something to eat, or whatever else is in ITEMS
				p.kind = "item"
				p.amount = 1.0
				o = o.merged({"item": o.give}, true)
			p.id = {"a": "bullets", "s": "shells", "*": "rockets", "c": "cells", "!": "red", "@": "blue", "$": "gold"}.get(c, o.get("item", ""))
			p.amount = float(o.get("amount", {"h": 25, "+": 25, "a": 40, "s": 12, "*": 3, "c": 30}.get(c, 1)))
			p.respawn = float(o.get("respawn", d.meta.get("pickup_respawn", 0.0)))
			return p
		"J":
			var jp := JumpPad.new()
			jp.power = float(o.get("power", 16.0))
			return jp
		Switch.CHAR:
			var sw := Switch.make(o, Switch.wall_behind(d, cell, d.rot(cell.x, cell.y, cell.z)), Wires.color_of(d, str(o.get("wire", ""))))
			sw.emblem = Wires.emblem_of(d, str(o.get("wire", "")))
			return sw
		MovingPlatform.CHAR:
			var mp := MovingPlatform.make(o, MovingPlatform.tint(d, cell, o))
			mp.emblem = Wires.emblem_of(d, (Wires.heard(o) + [""])[0])
			mp.look = Registry.theme(d.theme_for(cell.z)).get("platform", {})
			return mp
		Zipline.CHAR:
			var zl := Zipline.make(o, Zipline.tint(d, o))
			zl.emblem = Wires.emblem_of(d, (Wires.heard(o) + [""])[0])
			return zl
		_:
			var lc: Dictionary = Registry.level_char(c)
			if lc.get("kind", "") == "pickup":
				var gp := Pickup.new()
				gp.kind = "weapon" if Registry.weapons.has(lc.id) else "item"
				gp.id = lc.id
				gp.respawn = float(o.get("respawn", d.meta.get("pickup_respawn", 0.0)))
				return gp
	return null


func _spawn_cell(c: String, info: Dictionary) -> void:
	var pos: Vector3 = info.pos
	var cell: Vector3i = info.cell
	var o: Dictionary = info.opts
	var node := fitting(data, cell, c, o)
	if node is Door:
		doors[LevelData.key(cell.z, cell.x, cell.y)] = node
	elif node is WindowPane:
		windows[cell] = node
	elif node is Switch or node is MovingPlatform or node is Zipline:
		node.set("level", self)
		if node is Zipline:
			ziplines.append(node)
	match c:
		"K":
			var t := DestroyTarget.new()
			t.hp = float(o.get("hp", 300.0))
			t.tag = o.get("tag", "")
			node = t
		"%":
			var term := Terminal.new()
			term.tag = o.get("tag", "")
			term.unlocks = o.get("unlocks", "")
			term.dialogue = o.get("dialogue", "")
			node = term
		"T":
			node = TrainingDummy.new()
		";":
			var zone := TriggerZone.new()
			zone.trigger_id = o.get("trigger", "t_%d_%d_%d" % [cell.z, cell.x, cell.y])
			zone.size = Vector3(float(o.get("w", 1)) * C, H, float(o.get("d", 1)) * C)
			zone.once = bool(o.get("once", true))
			zone.cutscene = o.get("cutscene", "")
			zone.checkpoint = o.get("checkpoint", false) == true
			node = zone
		"Z":
			var z := TriggerZone.new()
			z.trigger_id = o.get("zone", "zone")
			z.size = Vector3(float(o.get("w", 1)) * C, H, float(o.get("d", 1)) * C)
			z.once = false
			z.is_zone = true
			node = z
		"?":
			var sp := InteractSpot.new()
			sp.spot_id = o.get("spot", "")
			sp.prompt = o.get("prompt", "Interact")
			sp.dialogue = o.get("dialogue", "")
			sp.action = o.get("action", "")
			node = sp
		"X":
			var ex := TriggerZone.new()
			ex.trigger_id = "exit"
			ex.size = Vector3(C, H, C)
			ex.once = false
			ex.is_exit = true
			node = ex
		"N", "H":
			if not preview:
				var npc := ForgeNPC.new()
				npc.npc_id = o.get("npc", "")
				npc.escort = c == "H"
				npc.opts = o
				node = npc
		_:
			var lc: Dictionary = Registry.level_char(c)
			if lc.get("kind", "") == "prop":
				node = Prop.create(lc.id, o)
	if node == null:
		return
	node.position = pos
	node.rotation.y = -info.rot * PI / 2.0
	if node is TriggerZone:                        # beside something, not in the middle of its cell
		node.position += node.basis * Vector3(float(o.get("dx", 0.0)), 0.0, float(o.get("dz", 0.0)))
	node.set_meta("cell", cell)
	node.set_meta("key", LevelData.key(cell.z, cell.x, cell.y))
	placed[LevelData.key(cell.z, cell.x, cell.y)] = node
	entities.add_child(node)
	_wire_up(node, o)


## Its options "on" (what works it) and "wire" (what it turns when it's done, taken, blown up).
func _wire_up(node: Node, o: Dictionary) -> void:
	if o.has("on"):
		wires.link(node, o.on, o.get("any", false) == true)
	var w := str(o.get("wire", ""))
	if w == "" or node is Switch:
		return
	node.set_meta("wire", w)
	if node is Terminal:
		(node as Terminal).finished.connect(func() -> void: wires.turn(w, true))
	elif node is DestroyTarget:
		(node as DestroyTarget).destroyed.connect(func(_t: Node) -> void: wires.turn(w, true))
	elif node is Pickup:
		(node as Pickup).taken.connect(func(_b: Node, _p: Pickup) -> void: wires.turn(w, true))
	elif node is InteractSpot:
		(node as InteractSpot).used.connect(func(_b: Node) -> void: wires.toggle(w))
	elif node is BreakableWall:
		(node as BreakableWall).broke.connect(func() -> void: wires.turn(w, true))
	elif node is TriggerZone:
		var z := node as TriggerZone
		if z.once:
			z.entered_zone.connect(func(b: Node) -> void: if b.is_in_group("player"): wires.turn(w, true))
		else:                                  # as long as somebody is in it
			z.entered_zone.connect(func(_b: Node) -> void: wires.hold(w, z, not z.players_inside().is_empty()))
			z.left_zone.connect(func(_b: Node) -> void: wires.hold(w, z, not z.players_inside().is_empty()))


static func hanging_light(d: LevelData, cell: Vector3i, o: Dictionary) -> Node3D:
	var th: Dictionary = Registry.theme(theme_at(d, cell))
	var lt: Dictionary = th.get("light", {})
	var root := Node3D.new()
	root.set_meta("hanging", true)
	var col := Color(o.get("color", lt.get("color", "#fff2dc")))
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = float(o.get("energy", lt.get("energy", 2.2)))
	l.omni_range = float(o.get("range", lt.get("range", 10.0)))
	l.shadow_enabled = bool(o.get("shadow", true))
	l.position = Vector3(0, H - 1.1, 0)
	root.add_child(l)
	if bool(o.get("beat", false)):
		l.add_child(BeatPulse.new())
	var fix := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.6, 0.12, 0.6)
	fix.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 3.0
	fix.material_override = m
	fix.position = Vector3(0, H - 0.75, 0)
	fix.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fix)
	var cord := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.03, 0.45, 0.03)
	cord.mesh = cm
	cord.position = Vector3(0, H - 0.5, 0)
	root.add_child(cord)
	return root


## Free-placed decor and lights from the sidecar (§10.4). Free decor never blocks the path graph.
func _spawn_props() -> void:
	var n := -1
	for p: Dictionary in data.meta.get("props", []):
		n += 1
		var pos: Array = p.get("pos", [0, 0, 0])
		var node: Node3D
		if p.has("light"):
			var l := OmniLight3D.new()
			var lc: Array = p.light
			l.light_color = Color(float(lc[0]), float(lc[1]), float(lc[2]))
			l.light_energy = float(p.get("energy", 2.0))
			l.omni_range = float(p.get("range", 9.0))
			l.shadow_enabled = bool(p.get("shadow", false))
			node = l
		elif p.has("grapple"):
			var g := GrapplePoint.make(p)
			g.level = self
			grapples.append(g)
			node = g
		elif p.has("camera"):
			var w := WatchCamera.make(p)
			w.level = self
			stealth.cameras.append(w)
			node = w
		elif p.has("alarm"):
			var a := AlarmPanel.make(p)
			a.level = self
			node = a
		elif p.has("flag"):
			var fl := FlagStand.make(p)
			flag_stands.append(fl)
			node = fl
		elif p.has("sell"):
			var b := BuySpot.make(p)
			b.level = self
			node = b
		elif p.has("boards"):
			var b := Boards.make(p)
			b.level = self
			node = b
		elif p.has("arc"):
			node = ArcGate.make(p)
		elif p.has("socket") or p.has("panel") or p.has("rip") or p.has("cough"):
			if p.has("socket"):
				node = CellSocket.make(p)
			elif p.has("panel"):
				node = HackPanel.make(p)
			elif p.has("rip"):
				node = TearOff.make(p)
			else:
				node = EngineCough.make(p)
			node.set("level", self)
		elif p.has("dock"):
			node = DockRing.make(p)
			(node as DockRing).level = self
		elif p.has("hatch"):
			node = SpaceDoor.make(p)
		else:
			var prop_id := str(p.get("prop", ""))
			if Registry.vehicles.has(prop_id):
				node = Vehicle.make(prop_id)
				if p.has("crew"):
					node.set_meta("crew", int(p.crew))
			elif Registry.props.get(prop_id, {}).has("drift") and not preview:
				node = Drifter.make(prop_id, p)
			else:
				node = Prop.create(prop_id, p)
		if node == null:
			continue
		node.position = Vector3(float(pos[0]), float(pos[1]) + LevelData.rise(float(pos[0]), float(pos[2])), float(pos[2]))
		node.rotation.y = deg_to_rad(float(p.get("yaw", 0.0)))
		placed["prop:%d" % n] = node
		node.set_meta("key", "prop:%d" % n)
		entities.add_child(node)
		if p.has("on"):
			wires.link(node, p.on, p.get("any", false) == true)


## Optional auto-lights: one light per few roofed cells where the author placed none.
func _auto_lights() -> void:
	if not bool(data.meta.get("auto_lights", false)):
		return
	var step := int(data.meta.get("auto_light_step", 3))
	for f in data.used():
		var th: Dictionary = Registry.theme(data.theme_for(f))
		var lt: Dictionary = th.get("light", {})
		for y in range(1, data.height, step):
			for x in range(1, data.width, step):
				if not data.roofed(x, y, f) or data.ch(x, y, f) in ["#", "E"]:
					continue
				var l := OmniLight3D.new()
				l.light_color = Color(lt.get("color", "#fff2dc"))
				l.light_energy = float(lt.get("energy", 1.6)) * 0.8
				l.omni_range = float(lt.get("range", 10.0))
				l.position = LevelData.cell_center(x, y, f) + Vector3(0, H - 1.0, 0)
				entities.add_child(l)


# ------------------------------------------------------------------ path graph (§7.3)

func pid(x: int, y: int, f: int) -> int:
	return (f * data.height + y) * data.width + x


func walkable(x: int, y: int, f: int, how := 0) -> bool:
	if not data.inside(x, y, f) or not how & BREAK and _sills.has(Vector3i(x, y, f)):
		return false
	var c := data.ch(x, y, f)
	if c == "," or c == "." or not _broken.is_empty() and _broken.has(LevelData.key(f, x, y)):
		return true
	if c == "E" and not data.elevator_is_platform(x, y, f):
		return false                   # through its doors only: _link_elevators()
	if data.blocks(x, y, f) or c == "=" or LevelData.is_void(c) or c == "K" or data.is_shaft_void(x, y, f) and c != "/" or c == "/" and not how & SWIM:
		return false
	return true


func _point_pos(x: int, y: int, f: int) -> Vector3:
	var p := LevelData.cell_center(x, y, f)
	var c := data.ch(x, y, f)
	if LevelData.is_ramp(c):
		var d: Vector2i = LevelData.RAMP_DIR[c]
		var part := 1 if data.ch(x - d.x, y - d.y, f) == c else 0
		p.y += H * (0.25 + part * 0.5)
	elif LevelData.is_water(c):
		var w: Dictionary = water.cells.get(Vector3i(x, y, f), {})
		if c == "/":
			p.y += H * 0.35 if w.get("full", false) else -water.below - Wading.FLOAT
		else:
			p.y -= water.dig(Vector3i(x, y, f), p.x, p.z)
	return p


var _graphs := {}                # what somebody can do (CLIMB | SWIM) -> their graph
var _blocked := {}               # point id -> true
var _deep := false               # is there water to swim in


func build_graph() -> void:
	_graphs.clear()
	_sills.clear()
	for p: Dictionary in data.meta.get("props", []):
		if p.has("boards") and p.get("window", false) == true:
			_sills[LevelPiece.cell_of(data, p)] = true
	_deep = water != null and water.cells.values().any(func(w: Dictionary) -> bool: return w.deep)
	ai_elevators = bool(data.meta.get("ai_elevators", ProjectSettings.get_setting("bert_forge/ai_elevators", false)))
	astar = graph_for(CLIMB)
	for k in doors:
		var d: Door = doors[k]
		if d.lock_color != "" and not d.unlocked:
			set_cell_blocked(d.cell, true)
	_build_rooms()


## An elevator goes to a floor it was locked for, or a zipline got its power: the graphs with those in them are made anew
## when somebody asks.
func forget_rides(what := RIDE) -> void:
	for how: int in _graphs.keys():
		if how & what:
			_graphs.erase(how)
	astar = graph_for(CLIMB)


## The path graph for somebody who can do this much. Levels without ladders, deep water or elevators have only one.
func graph_for(how: int) -> AStar3D:
	if ladders.is_empty():
		how &= ~CLIMB
	if not _deep:
		how &= ~SWIM
	if elevators.is_empty():
		how &= ~RIDE
	elif ai_elevators:
		how |= RIDE
	if ziplines.is_empty():
		how &= ~ZIP
	if not grapples.any(func(g: GrapplePoint) -> bool: return g.lands):
		how &= ~HOOK
	if _sills.is_empty():
		how &= ~BREAK
	if not _graphs.has(how):
		_graphs[how] = _make_graph(how)
		for id: int in _blocked:
			if (_graphs[how] as AStar3D).has_point(id):
				_graphs[how].set_point_disabled(id, true)
	return _graphs[how]


const STEPS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]
const SILL := 5.0                # a boarded-up window counts for as many cells: rather a few steps round than through another one
const CLUTTER := 3.0             # and so does one with furniture in it: there's a way past, but a free one is better

func _make_graph(how: int) -> AStar3D:
	var graph := AStar3D.new()
	var w := data.width
	var go := PackedByteArray()                    # by point id: can they stand there (1, on a ramp 2, in a door 3)? Big levels ask a million times
	go.resize(w * data.height * data.floors())
	var with_something := data.used()
	var things := furniture(data)
	for f in with_something:
		for y in data.height:
			var row: String = data.storeys[f][y]
			for x in w:
				var c := row[x]
				if c == "~" and _broken.is_empty():
					continue
				if walkable(x, y, f, how):
					go[pid(x, y, f)] = 2 if LevelData.is_ramp(c) else 3 if LevelData.is_door(c) else 1
					graph.add_point(pid(x, y, f), _point_pos(x, y, f), SILL if how & BREAK and _sills.has(Vector3i(x, y, f)) else CLUTTER if things.has(c) or things.has(Vector3i(x, y, f)) else 1.0)
	var corners := _taken_corners()
	for f in with_something:
		for y in data.height:
			for x in w:
				var a := pid(x, y, f)
				if go[a] == 0:
					continue
				if go[a] == 2:
					var c := data.ch(x, y, f)
					var d: Vector2i = LevelData.RAMP_DIR[c]
					var part := 1 if data.ch(x - d.x, y - d.y, f) == c else 0
					if part == 0:
						if walkable(x - d.x, y - d.y, f, how):
							graph.connect_points(a, pid(x - d.x, y - d.y, f))
						if data.ch(x + d.x, y + d.y, f) == c:
							graph.connect_points(a, pid(x + d.x, y + d.y, f))
					else:
						var lx := x + d.x
						var ly := y + d.y
						if walkable(lx, ly, f + 1, how):
							graph.connect_points(a, pid(lx, ly, f + 1))
					continue
				for d: Vector2i in STEPS:
					var nx := x + d.x
					if nx < 0 or nx >= w or y + d.y >= data.height:
						continue
					var b := a + d.y * w + d.x
					if go[b] == 0 or go[b] == 2:
						continue
					if d.x != 0 and d.y != 0 and (go[a + d.x] == 0 or go[a + w] == 0 or go[a] == 3 or go[b] == 3):
						continue
					if d.x != 0 and d.y != 0 and not corners.is_empty() and corners.has(Vector3i(x + maxi(d.x, 0), y + 1, f)):
						continue
					if land and f == 0 and absf(land.mid(x, y) - land.mid(nx, y + d.y)) > Land.WALK * (1.0 if d.x == 0 or d.y == 0 else 1.414):
						continue
					graph.connect_points(a, b)
				# up and down through deep water
				if how & SWIM and f + 1 < data.floors() and data.ch(x, y, f) == "/" and data.ch(x, y, f + 1) == "/":
					graph.connect_points(a, pid(x, y, f + 1))
	if how & CLIMB:
		for l in ladders:
			for e in l.exits:
				if graph.has_point(pid(l.cell.x, l.cell.y, l.cell.z)) and graph.has_point(pid(e.x, e.y, e.z)):
					graph.connect_points(pid(l.cell.x, l.cell.y, l.cell.z), pid(e.x, e.y, e.z))
	_link_elevators(graph, how & RIDE != 0)
	if how & ZIP:
		for z in ziplines:
			if not z.runs():
				continue
			for l: Array in z.links():
				_link(graph, l[0], l[1])
	if how & HOOK:
		for g in grapples:
			if g.lands and g.runs():
				for c in g.near_stands():
					_link(graph, c, LevelData.world_to_cell(g.land + Vector3.UP * 0.05))
	return graph


## Characters and cells that have something in them to bump into, though there's room beside it.
static func furniture(d: LevelData) -> Dictionary:
	var out := {}
	for c: String in Registry.prop_for:
		if Registry.prop(str(Registry.prop_for[c])).get("collide", true) != false:
			out[c] = true
	for p: Dictionary in d.meta.get("props", []):
		var row := Registry.prop(str(p.get("prop", "")))
		if p.get("pos") is Array and not row.is_empty() and row.get("collide", true) != false:
			var at := Space.vec(p.pos) + Vector3.UP * 0.1
			var cell := LevelData.world_to_cell(at)
			var mid := LevelData.cell_center(cell.x, cell.y, cell.z)
			if maxf(absf(at.x - mid.x), absf(at.z - mid.z)) < (1.35 if row.get("solid", false) == true else 0.9) and absf(at.y - mid.y) < 1.0:
				out[cell] = true
	return out


## Where four cells meet and a tree or the like stands: nobody goes from one to the other across there.
func _taken_corners() -> Dictionary:
	var out := {}
	for p: Dictionary in data.meta.get("props", []):
		if not p.has("prop") or Registry.prop(str(p.prop)).get("solid", false) != true or not p.get("pos") is Array:
			continue
		var x := float(p.pos[0]) / C
		var y := float(p.pos[2]) / C
		if absf(x - roundf(x)) < 0.25 and absf(y - roundf(y)) < 0.25:
			out[Vector3i(roundi(x), roundi(y), floori((float(p.pos[1]) + 0.5) / H))] = true
	return out


func _link(graph: AStar3D, a: Vector3i, b: Vector3i) -> void:
	if graph.has_point(pid(a.x, a.y, a.z)) and graph.has_point(pid(b.x, b.y, b.z)):
		graph.connect_points(pid(a.x, a.y, a.z), pid(b.x, b.y, b.z), false)


## The zipline that takes you from one of these points of a path to the other, null if none does.
func zip_between(a: Vector3, b: Vector3) -> Zipline:
	if a.distance_to(b) < C * 1.8:
		return null
	for z in ziplines:
		if is_instance_valid(z) and z.runs():
			for l: Array in z.links():
				if LevelData.world_to_cell(a + Vector3.UP * 0.05) == l[0] and LevelData.world_to_cell(b + Vector3.UP * 0.05) == l[1]:
					return z
	return null


## And the grapple point.
func hook_between(a: Vector3, b: Vector3) -> GrapplePoint:
	if a.distance_to(b) < C * 1.2:
		return null
	for g in grapples:
		if is_instance_valid(g) and g.lands and g.runs() and Vector2(b.x - g.land.x, b.z - g.land.z).length() < 0.6 and absf(b.y - g.land.y) < 1.0 \
				and g.near_stands().has(LevelData.world_to_cell(a + Vector3.UP * 0.05)):
			return g
	return null


func set_cell_blocked(cell: Vector3i, blocked: bool) -> void:
	var id := pid(cell.x, cell.y, cell.z)
	if blocked:
		_blocked[id] = true
	else:
		_blocked.erase(id)
	for g: AStar3D in _graphs.values():
		if g.has_point(id):
			g.set_point_disabled(id, blocked)


## The ladder that joins these two points of a path, null if they aren't its foot and one of its exits.
func ladder_between(a: Vector3, b: Vector3) -> Ladder:
	if absf(a.y - b.y) < 2.0:
		return null
	for l in ladders:
		var low := a if a.y < b.y else b
		var high := b if a.y < b.y else a
		var foot := LevelData.cell_center(l.cell.x, l.cell.y, l.cell.z)
		if absf(low.x - foot.x) + absf(low.z - foot.z) > 0.6 or absf(low.y - foot.y) > 1.0:
			continue
		for e in l.exits:
			var p := LevelData.cell_center(e.x, e.y, e.z)
			if absf(high.x - p.x) + absf(high.z - p.z) < 0.6 and absf(high.y - p.y) < 1.0:
				return l
	return null


## Waypoints from one world position to another along the grid graph, for somebody who can do `how`.
## The point of a graph nearest to somewhere. Mostly it's the one of the cell itself, and nobody has to look through all of them.
func _nearest_id(g: AStar3D, pos: Vector3) -> int:
	var c := LevelData.world_to_cell(pos + Vector3.UP * 0.1)
	if data.inside(c.x, c.y, c.z):
		var id := pid(c.x, c.y, c.z)
		if land and c.z == 0:
			pos.y = maxf(pos.y, land.at(pos.x, pos.z))            # nobody who asks means somewhere under the hill
		if g.has_point(id) and not g.is_point_disabled(id) and absf(g.get_point_position(id).y - pos.y) < (Land.WALK if land and not land.level[c.y * data.width + c.x] else 0.5) and not LevelData.is_ramp(data.ch(c.x, c.y, c.z)):
			return id
	return g.get_closest_point(pos)


func find_path(from: Vector3, to: Vector3, how := CLIMB) -> PackedVector3Array:
	var graph := graph_for(how)
	if graph.get_point_count() == 0:
		return PackedVector3Array()
	var a := _nearest_id(graph, from)
	var b := _nearest_id(graph, to)
	if a < 0 or b < 0:
		return PackedVector3Array()
	var path := graph.get_point_path(a, b)
	# The path starts at the graph point nearest `from` (our cell's centre). If we're already past
	# it toward the next point, drop it: walking back to it on every replan pinned slow walkers
	# (brutes, escorts) inside their first cell.
	if path.size() > 1 and ladder_between(path[0], path[1]) == null and not (how & ZIP and zip_between(path[0], path[1])) and not (how & HOOK and hook_between(path[0], path[1])):
		var ab := Vector2(path[1].x - path[0].x, path[1].z - path[0].z)
		var ap := Vector2(from.x - path[0].x, from.z - path[0].z)
		if ab.dot(ap) > 0.0 and absf(from.y - path[0].y) < 1.5:
			path.remove_at(0)
	return path


## On the way to somewhere far off on a big level: a place on the ground so many metres ahead, or the goal itself once it's
## near. Whoever looks for the way again every second needn't search a square kilometre each time.
const LEG := 110.0

func leg(from: Vector3, goal: Vector3) -> Vector3:
	var to := Vector3(goal.x - from.x, 0, goal.z - from.z)
	if not wide() or goal == Vector3.INF or to.length() < LEG * 1.3:
		return goal
	return nearest_floor(Vector3(from.x, data.street() * H, from.z) + to.normalized() * LEG)


func reachable(from: Vector3, to: Vector3, how := CLIMB) -> bool:
	var g := astar if how == CLIMB else graph_for(how)
	var a := _nearest_id(g, from)
	var b := _nearest_id(g, to)
	if a < 0 or b < 0:
		return false
	return a == b or g.get_id_path(a, b).size() > 0


## How many metres it is on foot, INF if there's no way.
func way_length(from: Vector3, to: Vector3, how := CLIMB) -> float:
	var g := astar if how == CLIMB else graph_for(how)
	var a := _nearest_id(g, from)
	var b := _nearest_id(g, to)
	if a < 0 or b < 0:
		return INF
	var way := g.get_point_path(a, b)
	var out := 0.0 if not way.is_empty() else INF
	for i in range(1, way.size()):
		out += way[i - 1].distance_to(way[i])
	return out


## The middle of the nearest cell somebody could stand in.
func nearest_floor(pos: Vector3) -> Vector3:
	var id := _nearest_id(astar, pos)
	if id < 0:
		return pos
	var at := astar.get_point_position(id)
	var el := elevator_at(at)
	if el and el.car:                 # not where the car may not be: outside its doors
		var c := LevelData.world_to_cell(at)
		for s in data.elevator_doors(c.x, c.y, c.z):
			return LevelData.cell_center(c.x + s.x, c.y + s.y, c.z)
	return at


## Up where the path graph knows nothing: on a roof, or on top of a wall.
func on_roof(pos: Vector3) -> bool:
	var c := LevelData.world_to_cell(pos)
	if c.z < 1 or not data.inside(c.x, c.y, 0) or LevelData.RAMP_DIR.has(data.ch(c.x, c.y, c.z - 1)):          # the top of a ramp is no roof
		return false
	return c.z >= data.floors() or LevelData.is_void(data.ch(c.x, c.y, c.z))


## The middle of the nearest cell under the open sky that somebody up here (on a roof, in the air) could come down on, or
## go out to. INF: there is none within `reach` cells.
func open_near(pos: Vector3, reach := 14) -> Vector3:
	var c := LevelData.world_to_cell(pos)
	var top := mini(c.z, data.floors() - 1)
	var best := Vector3.INF
	var near := INF
	for r in range(0, reach + 1):
		if best != Vector3.INF and float(r - 1) * C > near:
			break
		for y in range(c.y - r, c.y + r + 1):
			for x in range(c.x - r, c.x + r + 1):
				if maxi(absi(x - c.x), absi(y - c.y)) != r or not data.inside(x, y, 0):
					continue
				var at := Vector2((x + 0.5) * C - pos.x, (y + 0.5) * C - pos.z).length()
				if at >= near:
					continue
				for f in range(top, -1, -1):
					if walkable(x, y, f):
						if not data.roofed(x, y, f):
							near = at
							best = LevelData.cell_center(x, y, f)
						break
					if not LevelData.is_void(data.ch(x, y, f)):
						break
	return best


func random_point_near(pos: Vector3, radius: float) -> Vector3:
	var best := pos
	for i in 8:
		var p := pos + Vector3(randf_range(-radius, radius), 0, randf_range(-radius, radius))
		var id := astar.get_closest_point(p)
		if id >= 0 and elevator_at(astar.get_point_position(id)) == null:
			best = astar.get_point_position(id)
			if best.distance_to(pos) <= radius * 1.5:
				return best
	return best


# ------------------------------------------------------------------ rooms (hearing travels by room)

func _build_rooms() -> void:
	room_of.clear()
	room_links.clear()
	var room := 0
	for id in astar.get_point_ids():
		if room_of.has(id) or _is_portal(id):
			continue
		var stack := [id]
		room_of[id] = room
		while not stack.is_empty():
			var cur: int = stack.pop_back()
			for n in astar.get_point_connections(cur):
				if room_of.has(n) or _is_portal(n):
					continue
				room_of[n] = room
				stack.append(n)
		room_links[room] = {}
		room += 1
	# portals join the rooms they touch (and each other)
	for id in astar.get_point_ids():
		if not _is_portal(id):
			continue
		var touching := {}
		var stack := [id]
		var seen := {id: true}
		while not stack.is_empty():
			var cur: int = stack.pop_back()
			for n in astar.get_point_connections(cur):
				if seen.has(n):
					continue
				seen[n] = true
				if _is_portal(n):
					stack.append(n)
				elif room_of.has(n):
					touching[room_of[n]] = true
		for r in touching:
			for r2 in touching:
				if r != r2:
					room_links[r][r2] = true
		if not touching.is_empty():
			room_of[id] = touching.keys()[0]


func _is_portal(id: int) -> bool:
	var f := id / (data.width * data.height)
	var rem := id % (data.width * data.height)
	var c := data.ch(rem % data.width, rem / data.width, f)
	return LevelData.is_door(c) or LevelData.is_ramp(c) or c == "_" or c == "|" or c == "E" and not data.elevator_is_platform(rem % data.width, rem / data.width, f)


func room_at(pos: Vector3) -> int:
	return room_of.get(_nearest_id(astar, pos), -1)


## Rooms apart (0 = same room, 1 = next door ...), or 99 when unconnected.
func room_hops(a: Vector3, b: Vector3, max_hops := 3) -> int:
	var ra := room_at(a)
	var rb := room_at(b)
	if ra < 0 or rb < 0:
		return 99
	if ra == rb:
		return 0
	var frontier := [ra]
	var seen := {ra: true}
	for hop in range(1, max_hops + 1):
		var next := []
		for r in frontier:
			for n in room_links.get(r, {}):
				if n == rb:
					return hop
				if not seen.has(n):
					seen[n] = true
					next.append(n)
		frontier = next
	return 99


## Makes a noise: enemies within `radius` and `hops` rooms of it hear it (§7.3).
func alert_near(pos: Vector3, radius: float, source: Node = null) -> void:
	if PlayScene.guest():                 # whoever could hear it is at the host's
		if PlayScene.counts(source):
			PlayScene.here.send_noise(pos, radius)
		return
	noise.emit(pos, radius * (lerpf(1.0, weather.hears(pos), 0.6) if weather else 1.0), source)


# ------------------------------------------------------------------ queries

func ch_at(pos: Vector3) -> String:
	var c := LevelData.world_to_cell(pos)
	return data.ch(c.x, c.y, c.z)


func floor_of(pos: Vector3) -> int:
	return LevelData.world_to_cell(pos).z


## Is somebody with their feet here inside a wall, or under the ground? Not merely against it.
func in_wall(pos: Vector3) -> bool:
	var c := LevelData.world_to_cell(pos + Vector3.UP * 0.5)
	if not data.inside(c.x, c.y, 0) or c.z >= data.floors():
		return false
	if c.z < 0:
		return pos.y < -0.8 and data.ch(c.x, c.y, 0) in ["#", "&", ",", ".", "=", "D", "(", "[", "{"]
	if land and pos.y < land.at(pos.x, pos.z) - 0.8 and not LevelData.is_water(data.ch(c.x, c.y, 0)):
		return true
	var ch := data.ch(c.x, c.y, c.z)
	if ch != "#" and (ch != "&" or _broken.has(LevelData.key(c.z, c.x, c.y))):
		return false
	var x := pos.x - c.x * C
	var y := pos.z - c.y * C
	return minf(minf(x, C - x), minf(y, C - y)) > 0.12


## True if there is a real floor (not a roof) at this world point, for mantling.
func is_ledge_floor(pos: Vector3) -> bool:
	var c := LevelData.world_to_cell(pos + Vector3.UP * 0.2)
	var ch := data.ch(c.x, c.y, c.z)
	return not LevelData.is_void(ch) and ch != "#"


func door_ahead(pos: Vector3, dir: Vector3, reach := 2.0) -> Door:
	var best: Door = null
	var best_d := reach
	for k in doors:
		var d: Door = doors[k]
		if not is_instance_valid(d):
			continue
		var to := d.global_position - pos
		to.y = 0
		var dist := to.length()
		if dist < best_d and (dist < 0.8 or to.normalized().dot(dir) > 0.5):
			best = d
			best_d = dist
	return best


## The nearest window in front of somebody whose feet are at `pos`, on the storey their chest is on.
func window_near(pos: Vector3, dir: Vector3, reach := 2.2) -> WindowPane:
	if windows.is_empty():
		return null
	var best: WindowPane = null
	var chest := pos + Vector3.UP
	var from := LevelData.world_to_cell(chest - Vector3(reach, 0, reach))
	var upto := LevelData.world_to_cell(chest + Vector3(reach, 0, reach))
	for y in range(from.y, upto.y + 1):
		for x in range(from.x, upto.x + 1):
			var w: WindowPane = windows.get(Vector3i(x, y, from.z))
			if w == null:
				continue
			var to := w.global_position - pos
			to.y = 0
			if to.length() < reach and to.normalized().dot(dir) > 0.5:
				best = w
				reach = to.length()
	return best


## A breakable wall gave way: the cell becomes floor and the graphs update live.
func break_wall(cell: Vector3i) -> void:
	_broken[LevelData.key(cell.z, cell.x, cell.y)] = true
	if not wide() or not _open_up(cell):
		build_graph()
	cell_changed.emit(cell)


## One more cell to walk on, in the graphs there are: on a big level making them anew takes a second or two. False: it can't be
## done like that here, because stairs come into it.
func _open_up(cell: Vector3i) -> bool:
	var around := []
	for y in range(cell.y - 1, cell.y + 2):
		for x in range(cell.x - 1, cell.x + 2):
			if data.inside(x, y, cell.z):
				if LevelData.is_ramp(data.ch(x, y, cell.z)) or cell.z > 0 and LevelData.is_ramp(data.ch(x, y, cell.z - 1)):
					return false
				around.append(Vector2i(x, y))
	var id := pid(cell.x, cell.y, cell.z)
	var corners := _taken_corners()
	for g: AStar3D in _graphs.values():
		g.add_point(id, _point_pos(cell.x, cell.y, cell.z))
		for a: Vector2i in around:
			for d: Vector2i in STEPS:
				if around.has(a + d) and _steps_over(g, a, d, cell.z, corners):
					g.connect_points(pid(a.x, a.y, cell.z), pid(a.x + d.x, a.y + d.y, cell.z))
	# to whoever listens it's a doorway between the rooms it touches
	var touching := {}
	for n in astar.get_point_connections(id):
		if room_of.has(n):
			touching[room_of[n]] = true
	for r: int in touching:
		room_of[id] = r
		for r2: int in touching:
			if r != r2:
				room_links[r][r2] = true
	return true


## May somebody go from one cell to the next one there? As in _make_graph(), where it's written out because it has to be quick.
func _steps_over(g: AStar3D, a: Vector2i, d: Vector2i, f: int, corners: Dictionary) -> bool:
	var b := a + d
	if not g.has_point(pid(a.x, a.y, f)) or not g.has_point(pid(b.x, b.y, f)):
		return false
	var askew := d.x != 0 and d.y != 0
	if askew and (not g.has_point(pid(b.x, a.y, f)) or not g.has_point(pid(a.x, b.y, f)) or LevelData.is_door(data.ch(a.x, a.y, f)) or LevelData.is_door(data.ch(b.x, b.y, f)) \
			or corners.has(Vector3i(a.x + maxi(d.x, 0), a.y + 1, f))):
		return false
	return not land or f > 0 or absf(land.mid(a.x, a.y) - land.mid(b.x, b.y)) <= Land.WALK * (1.414 if askew else 1.0)


## Where wheels can go, worked out when somebody first wants to know.
func drive_map() -> DriveMap:
	if _drive == null:
		_drive = DriveMap.new(data, land)
	return _drive


func spawn_points(chars: String) -> Array:
	var out := []
	for c in chars:
		out.append_array(markers.get(c, []))
	return out


func bounds() -> AABB:
	return AABB(Vector3(0, -1, 0), Vector3(data.width * C, data.floors() * H + 2 + (land.most if land else 0.0), data.height * C))


## One Elevator per column of "E" cells, standing at the lowest stop.
func _spawn_elevators() -> void:
	elevators.clear()
	for f in data.used():
		for y in data.height:
			for x in data.width:
				if data.ch(x, y, f) != "E" or data.ch(x, y, f - 1) == "E":
					continue
				var stops := data.elevator_stops(x, y, f)
				if stops.size() < 2:
					continue
				var el := Elevator.create(self, x, y, f)
				entities.add_child(el)
				elevators[Vector2i(x, y)] = el
				for i in stops.size():
					var o := data.opts(x, y, stops[i])
					if o.has("on"):
						wires.link(el.give_power.bind(i), o.on, o.get("any", false) == true)
				placed[LevelData.key(f, x, y)] = el
				el.set_meta("key", LevelData.key(f, x, y))


func elevator_at(pos: Vector3) -> Elevator:
	if elevators.is_empty():
		return null
	var c := LevelData.world_to_cell(pos)
	return elevators.get(Vector2i(c.x, c.y), null)


## Every stop is a point of its own, joined to the cells its doors open to; a bare platform's to all four sides.
## For those who ride (`ride`) the stops are joined to each other too, but not where a keycard is still needed.
## The others only know the first door: they couldn't call the car to walk through.
func _link_elevators(graph: AStar3D, ride: bool) -> void:
	for cell: Vector2i in elevators:
		var el: Elevator = elevators[cell]
		if el.car == null and not ride:
			continue
		var prev := -1
		for i in el.stops.size():
			var f: int = el.stops[i]
			var id := pid(cell.x, cell.y, f)
			if not graph.has_point(id):
				graph.add_point(id, LevelData.cell_center(cell.x, cell.y, f))
			var out := false
			for d: Vector2i in (data.elevator_doors(cell.x, cell.y, f) if el.car else LevelData.SIDES.values()):
				var n := pid(cell.x + d.x, cell.y + d.y, f)
				if data.inside(cell.x + d.x, cell.y + d.y, f) and graph.has_point(n):
					if ride or not out:
						graph.connect_points(id, n)
					out = true
			if ride and not el.locks.has(i) and not el.dark.has(i):
				if prev >= 0:
					graph.connect_points(prev, id)
				prev = id


## The elevator somebody is riding right now, null if they're on their own feet.
func riding(who: Node3D) -> Elevator:
	for el: Elevator in elevators.values():
		if el.moving and el.holds(who):
			return el
	return null