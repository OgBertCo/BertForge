class_name Boards
extends Node3D
## Planks across an opening one cell wide (BERT-FORGE §7.14): a row in the sidecar's "props",
##   {"boards": 5, "pos": [x, y, z], "yaw": 0}
##   boards   how many planks there are to begin with (0 to 6)      "most": how many there can be (6)
##   window   true: a window with a sill. They climb in through it, players never get out that way
## Enemies who want to get through tear them off one by one; shots go between them. Holding the use key puts them back, one at
## a time, and pays a little in a game of waves. In a doorway a player's punch or blade takes one off, so nobody is shut in.
## The host decides about them (net_state).

const MOST := 6
const PUTS := 0.75               # seconds for a plank to go up while the key is held
const TEARS := 1.5               # and for one enemy to have one off
const NEAR := 1.7                # metres from the planks, on either side
const WIDE := 1.8                # the gap between the posts
const HIGH := 2.8                # no lower than the tallest who want in
const TRIM := 0.2                # how far the frame stands out on either side; the planks are nailed on in front of it

var level: GridLevel
var row := {}
var most := MOST
var up := MOST                   # planks that are there now
var window := false
var _planks: Array[Node3D] = []
var _stop: StaticBody3D
var _wait := 0.0
var _tear := {}                  # instance id of an enemy -> seconds until it has one off
var _look := 0.0
var _out_t := 0.0


static func make(p: Dictionary) -> Boards:
	var b := Boards.new()
	b.row = p
	b.window = p.get("window", false) == true
	b.most = clampi(int(p.get("most", MOST)), 1, MOST)
	b.up = clampi(int(p.get("boards", b.most)), 0, b.most)
	return b


static func problem(d: LevelData, p: Dictionary) -> String:
	var pos: Array = p.get("pos", [0, 0, 0])
	var c := LevelData.world_to_cell(Vector3(float(pos[0]), float(pos[1]) + 0.1, float(pos[2])))
	if not d.inside(c.x, c.y, c.z) or LevelData.is_solid(d.ch(c.x, c.y, c.z)):
		return "These boards are inside a wall."
	var a := _side(d, c, Vector2i(1, 0)) and _side(d, c, Vector2i(-1, 0))
	var b := _side(d, c, Vector2i(0, 1)) and _side(d, c, Vector2i(0, -1))
	if not a and not b:
		return "Boards go across an opening one cell wide, with a wall on either side."
	var across := absf(sin(deg_to_rad(float(p.get("yaw", 0.0))))) > 0.7
	if across and not b or not across and not a:
		return "These boards stand along the opening instead of across it: turn them a quarter."
	return ""


static func _side(d: LevelData, c: Vector3i, to: Vector2i) -> bool:
	return not d.inside(c.x + to.x, c.y + to.y, c.z) or LevelData.is_solid(d.ch(c.x + to.x, c.y + to.y, c.z))


func _ready() -> void:
	add_to_group("boards")
	add_to_group("interactable")
	set_meta("no_shine", true)
	model(self, row, true)
	_stop = StaticBody3D.new()
	_stop.collision_layer = Layers.BOARDS
	_stop.collision_mask = 0
	Elevator._shape(_stop, Vector3(LevelData.CELL, HIGH, 0.3), Vector3(0, HIGH * 0.5, 0))
	add_child(_stop)
	if window:                                   # for players it's shut for good
		var sill := StaticBody3D.new()
		sill.collision_layer = Layers.SNAG
		sill.collision_mask = 0
		Elevator._shape(sill, Vector3(LevelData.CELL, HIGH, 0.3), Vector3(0, HIGH * 0.5, 0))
		add_child(sill)
	for i in most:
		_planks.append(_plank(self, i))
	_show(true)


# ------------------------------------------------------------------ how it looks

## The posts and what's over them; planks are put on by _plank(). The editor shows the same.
static func model(on: Node3D, p: Dictionary, solid := false) -> void:
	var wood := Elevator._metal(Color("#4a3426"))
	wood.metallic = 0.0
	wood.roughness = 0.9
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	on.add_child(body)
	var side := (LevelData.CELL - WIDE) * 0.5
	for k: float in [-1.0, 1.0]:
		Elevator._box(body, Vector3(side, HIGH, 0.3), Vector3(k * (WIDE + side) * 0.5, HIGH * 0.5, 0), wood, solid)
		Elevator._box(body, Vector3(0.14, HIGH, TRIM * 2.0), Vector3(k * (WIDE * 0.5 + 0.02), HIGH * 0.5, 0), Elevator._metal(Color("#5d4331")))
	var over := LevelData.STOREY - 0.12 - HIGH
	Elevator._box(body, Vector3(LevelData.CELL, over, 0.3), Vector3(0, HIGH + over * 0.5, 0), wood, solid)
	Elevator._box(body, Vector3(WIDE + 0.3, 0.14, 0.42), Vector3(0, HIGH, 0), Elevator._metal(Color("#5d4331")))
	if p.get("window", false) == true:
		Elevator._box(body, Vector3(WIDE, 0.55, 0.26), Vector3(0, 0.275, 0), wood)
		Elevator._box(body, Vector3(WIDE + 0.2, 0.08, 0.44), Vector3(0, 0.58, 0), Elevator._metal(Color("#6d5140")))


static func _plank(on: Node3D, i: int) -> Node3D:
	var n := Node3D.new()
	on.add_child(n)
	var tone := Color("#b98a55").lerp(Color("#8d6237"), float((i * 5) % 4) / 3.0)
	var m := Elevator._metal(tone)
	m.metallic = 0.0
	m.roughness = 0.95
	var h := 0.24
	var thick := 0.06
	var b := Elevator._box(n, Vector3(WIDE + 0.34, h, thick), Vector3.ZERO, m)
	b.rotation.z = [0.06, -0.09, 0.03, -0.05, 0.11, -0.04][i % 6]
	for k: float in [-1.0, 1.0]:
		Elevator._box(b, Vector3(0.05, 0.05, 0.03), Vector3(k * (WIDE * 0.5 + 0.06), 0, 0.045), Elevator._metal(Color("#2b2b30")))
		Elevator._box(b, Vector3(0.05, 0.05, 0.03), Vector3(k * (WIDE * 0.5 + 0.06), 0, -0.045), Elevator._metal(Color("#2b2b30")))
	var out := TRIM + 0.012 + thick * 0.5          # level with the frame, the two would flicker
	n.position = Vector3(0, 0.36 + (HIGH - 0.6) * (float([0, 3, 1, 4, 2, 5][i % 6]) / 5.0), out if i % 2 == 0 else -out)
	n.set_meta("home", n.position)
	return n


func _show(at_once := false) -> void:
	for i in _planks.size():
		_planks[i].visible = i < up
		if at_once:
			_planks[i].position = _planks[i].get_meta("home")
	_stop.collision_layer = Layers.BOARDS if up > 0 else 0


# ------------------------------------------------------------------ up and down

func set_up(n: int) -> void:
	n = clampi(n, 0, most)
	if n == up:
		return
	var at := global_position + Vector3.UP * 1.2
	if n < up:
		for i in range(n, up):
			_fly(_planks[i])
		Sfx.play_at("plank_off", at, -2.0)
		Fx.burst(self, at, global_basis.z, Color("#b98a55"), 8, 2.5, 0.05, 1.5, 9.0, 0.6)
	else:
		for i in range(up, n):
			var pl := _planks[i]
			var home: Vector3 = pl.get_meta("home")
			pl.position = home + Vector3(0, 0, signf(home.z) * 0.5)
			create_tween().tween_property(pl, "position", home, 0.12).set_ease(Tween.EASE_IN)
		Sfx.play_at("plank", at, -2.0)
	up = n
	_show()


## A plank comes off: a copy of it goes flying.
func _fly(pl: Node3D) -> void:
	if Game.no_screen:
		return
	var c := pl.duplicate() as Node3D
	get_parent().add_child(c)
	c.global_transform = pl.global_transform
	var way := global_basis.z * (1.0 if randf() < 0.5 else -1.0) * randf_range(0.6, 1.4) + global_basis.x * randf_range(-0.5, 0.5)
	var to := Vector3(c.position.x + way.x, position.y + 0.06, c.position.z + way.z)
	var tw := c.create_tween()
	tw.set_parallel()
	tw.tween_property(c, "position", to, 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(c, "rotation", c.rotation + Vector3(PI * 0.5, randf_range(-1, 1), randf_range(-1, 1)), 0.4)
	tw.chain().tween_interval(2.5)
	tw.chain().tween_property(c, "scale", Vector3.ONE * 0.01, 0.3)
	tw.chain().tween_callback(c.queue_free)


func mend_all() -> void:
	set_up(most)


## Somebody has hit it with their hands or a blade.
func struck(_by: Node) -> void:
	if window or up == 0:
		return
	if PlayScene.guest():
		PlayScene.here.send_touch(self, &"struck", [_by])
		return
	set_up(up - 1)


## Is this one within reach of a blow from `from` along `dir`?
func in_reach(from: Vector3, dir: Vector3, reach: float) -> bool:
	var a := to_local(from)
	var b := to_local(from + dir * (reach + 0.4))
	if signf(a.z) == signf(b.z):
		return false
	var x := lerpf(a.x, b.x, absf(a.z) / maxf(absf(a.z) + absf(b.z), 0.001))
	return absf(x) < WIDE * 0.6 and a.y > 0.0 and a.y < HIGH + 0.5


# ------------------------------------------------------------------ hands

var net_use := true              # a guest's hands work it where the host is
var keep_using := PUTS           # held down, the key goes on using it (ForgePlayer)


func interact_prompt(actor: Node) -> String:
	if up >= most or not actor is ForgePlayer:
		return ""
	return Lang.t("Board it up (hold)")


func interact(actor: Node) -> void:
	var p := actor as ForgePlayer
	if p == null or up >= most or _wait > 0.0 or _crowded():
		return
	_wait = PUTS * 0.8
	set_up(up + 1)
	if MissionScene.current:
		MissionScene.current.plank_up(p)


## Nobody puts a plank through somebody who's climbing in.
func _crowded() -> bool:
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		var at := to_local(e.global_position)
		if e.is_alive() and absf(at.z) < 0.45 and absf(at.x) < WIDE and absf(at.y) < 2.0:
			return true
	return false


# ------------------------------------------------------------------ and claws

func _physics_process(delta: float) -> void:
	_wait = maxf(_wait - delta, 0.0)
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.1
	_climb()
	if up <= 0 or PlayScene.guest():
		_tear.clear()
		return
	_out_t -= 0.1
	if _out_t <= 0.0:
		_out_t = 0.5
		_let_out()
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		var id := e.get_instance_id()
		if not e.is_alive() or e.puppet or not _wants_in(e):
			_tear.erase(id)
			continue
		if not _tear.has(id):
			_tear[id] = TEARS * 0.7
		_tear[id] -= 0.1
		e.held_up(self, 0.25)
		if _tear[id] <= 0.0:
			_tear[id] = TEARS / (3.0 if e.boss else 2.0 if e.elite or e.rank() == "miniboss" else 1.0)
			e.claw()
			set_up(up - 1)
			if up <= 0:
				_tear.clear()
				return


## Companions and bots don't wait for planks to go away by themselves.
func _let_out() -> void:
	for p: ForgePlayer in get_tree().get_nodes_in_group("player"):
		if p.puppet or not p.is_alive() or not p.brain is BotBrain or window:
			continue
		var at := to_local(p.global_position)
		if absf(at.z) < 0.95 and absf(at.x) < LevelData.CELL * 0.5 and absf(at.y) < 1.5 and Array((p.brain as BotBrain).way_ahead()).any(func(to: Vector3) -> bool: return signf(to_local(to).z) != signf(at.z)):
			set_up(up - 1)
			return


## Is it up against the planks, with somewhere to be on the other side?
func _wants_in(e: Enemy) -> bool:
	var at := to_local(e.global_position)
	if absf(at.z) > (0.75 + e.wide()) or absf(at.x) > LevelData.CELL * 0.5 or absf(at.y) > 1.5:
		return false
	return e.way_ahead().any(func(to: Vector3) -> bool: return signf(to_local(to).z) != signf(at.z) and absf(to_local(to).z) > 0.3)


## Whoever comes in through a window is lifted over the sill, on every machine. And nobody stops in the opening.
func _climb() -> void:
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		var at := to_local(e.global_position)
		if absf(at.x) < LevelData.CELL * 0.5 and absf(at.y) < 1.5 and absf(at.z) < 1.4:
			e.go_through()
			if window:
				e.step_over(0.62 * smoothstep(1.2, 0.35, absf(at.z)))


# ------------------------------------------------------------------ for others, and for a checkpoint

func net_state() -> Dictionary:
	return {"up": up}


func net_load(d: Dictionary) -> void:
	set_up(int(d.get("up", most)))


func save_state() -> Dictionary:
	return {"up": up}


func load_state(d: Dictionary) -> void:
	up = clampi(int(d.get("up", most)), 0, most)
	_show(true)


# ------------------------------------------------------------------ the editor

static func palette() -> Array:
	return [{"id": "boards", "label": "Boards, doorway", "sub": "Waves: to hold", "row": {"boards": MOST}, "color": "#b98a55",
			"desc": "Planks across a gap one cell wide. Enemies tear them down, players put them back for a few points, and can break through themselves. Shots go between them."},
		{"id": "boards:window", "label": "Boards, window", "sub": "Waves: to hold", "row": {"boards": MOST, "window": true}, "color": "#8d6237",
			"desc": "A boarded-up window in a gap one cell wide. Enemies climb in through it; players can only shoot out."}]


## The row when it's put at `at`: in the middle of its cell, across the opening.
static func put(d: LevelData, row_: Dictionary, at: Vector3, yaw: float) -> Dictionary:
	var c := LevelData.world_to_cell(at + Vector3.UP * 0.1)
	var mid := LevelData.cell_center(c.x, c.y, c.z)
	var turn := yaw
	if _side(d, c, Vector2i(1, 0)) and _side(d, c, Vector2i(-1, 0)):
		turn = 180.0 if absf(yaw - 180.0) < 90.0 else 0.0
	elif _side(d, c, Vector2i(0, 1)) and _side(d, c, Vector2i(0, -1)):
		turn = 270.0 if yaw > 180.0 else 90.0
	return row_.merged({"pos": [snappedf(mid.x, 0.01), snappedf(at.y, 0.01), snappedf(mid.z, 0.01)], "yaw": turn})


static func stand_in(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	model(root, p)
	for i in clampi(int(p.get("boards", MOST)), 0, MOST):
		_plank(root, i)
	return root
