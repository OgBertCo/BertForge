class_name SpaceDoor
extends Node3D
## A door big enough to fly through (BERT-FORGE §10.19): two halves that slide apart once what it listens to is on. In the sidecar's
## props: {"hatch": [wide, high], "pos", "yaw", "pitch", "on": "lock_open", "thick": 0.8, "look": "hull"}. `pos` is its middle; its
## halves go to the left and the right.
## "near": 24 (metres) opens it for whoever comes that close, a machine that's after somebody too, and shuts it behind them; with "on"
## as well it's locked until then, and "says" is what stands on it: {"says": "No power"}.
## With "field": true it's a screen of light instead: see-through, as solid as the other, and gone once "on" is. Give it the wires of
## whatever holds it up ({"rip": ..., "hp": 200, "shoots": true, "wire": ...}) and it gets thinner with each.

const TAKES := 2.6                 # seconds

var row := {}
var open := false
var wide := 8.0
var high := 8.0
var _t := 0.0                      # 0 shut, 1 open
var _halves: Array[AnimatableBody3D] = []
var _lamps: Array[MeshInstance3D] = []
var _screen: ShaderMaterial        # of a field
var _wall: CollisionShape3D
var _held := 1.0
var _look_t := 0.0
var _near := 0.0                   # metres; 0: it only goes by its wire
var _power := false
var _sign: Array[Label3D] = []


static func make(r: Dictionary) -> SpaceDoor:
	var d := SpaceDoor.new()
	d.row = r
	d.wide = float(r.hatch[0])
	d.high = float(r.hatch[1])
	d.open = false
	d._near = float(r.get("near", 0.0))
	d._power = not r.has("on")
	d.name = "Hatch"
	return d


func _ready() -> void:
	rotation.x = -deg_to_rad(float(row.get("pitch", 0.0)))
	add_to_group("space_door")
	var thick := float(row.get("thick", 0.8))
	if row.get("field", false) == true:
		_field(thick)
		return
	for s: int in [-1, 1]:
		var b := AnimatableBody3D.new()
		b.sync_to_physics = false
		b.collision_layer = Layers.WORLD
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(wide * 0.5, high, thick)
		cs.shape = bs
		b.add_child(cs)
		b.add_child(_leaf(bs.size, s))
		b.position.x = s * wide * 0.25
		_halves.append(b)
		add_child(b)
	if str(row.get("says", "")) != "":
		for s: float in [-1.0, 1.0]:
			var l := Label3D.new()
			l.text = Lang.t(str(row.says))
			l.font_size = 64
			l.outline_size = 12
			l.pixel_size = clampf(high * 0.0016, 0.012, 0.05)
			l.modulate = Color("#ff8a6a")
			l.position = Vector3(0, high * 0.16, s * (thick * 0.5 + 0.12))
			l.rotation.y = 0.0 if s > 0.0 else PI
			l.visibility_range_end = 120.0
			_sign.append(l)
			add_child(l)
	_place()


func _field(thick: float) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.WORLD
	b.collision_mask = 0
	_wall = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(wide, high, thick)
	_wall.shape = bs
	b.add_child(_wall)
	add_child(b)
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(wide, high)
	mi.mesh = qm
	_screen = ShaderMaterial.new()
	_screen.shader = preload("res://forge/shaders/force_field.gdshader")
	_screen.set_shader_parameter("half_size", qm.size * 0.5)
	_screen.set_shader_parameter("paint", Color(row.get("color", "#ff6a2e")))
	_screen.set_shader_parameter("still_", 0.0 if Game.settings.get("flashes", true) == true else 1.0)
	mi.material_override = _screen
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## How much of what holds a field up is still there.
func _strength() -> float:
	var w := Wires.here(get_tree())
	var on: Variant = row.get("on", "")
	if w == null or not on is Array or (on as Array).is_empty():
		return 1.0
	return 1.0 - float((on as Array).filter(func(x: Variant) -> bool: return w.test(x)).size()) / (on as Array).size()


func _leaf(size: Vector3, s: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := ShaderMaterial.new()
	m.shader = preload("res://forge/shaders/space_door.gdshader")
	m.set_shader_parameter("half_size", size * 0.5)
	m.set_shader_parameter("side", float(s))
	m.set_shader_parameter("paint", Color(row.get("color", "#8a6a3a")))
	mi.material_override = m
	_lamps.append(mi)
	return mi


func set_power(yes: bool) -> void:
	_power = yes
	if _near <= 0.0:
		_go(yes)
	elif not _halves.is_empty():
		_place()


func _go(yes: bool) -> void:
	if open == yes:
		return
	open = yes
	if is_inside_tree():
		if _near > 0.0:
			Sfx.play_at("hatch*1.5", global_position, 0.0, 70.0)
		else:
			Sfx.play_at("shield_gone*0.5" if _screen else "hatch", global_position, 6.0 if _screen else 4.0, 160.0)
	set_physics_process(true)


## Shut, and nobody gets through by just coming closer.
func is_locked() -> bool:
	return not _power and _t < 0.8


## Is there anybody it opens for?
func _wanted() -> bool:
	for g: String in ["player", "space_foe"]:
		for n: Node3D in get_tree().get_nodes_in_group(g):
			if n is SpaceFoe and ((n as SpaceFoe).acts in ["gun", "mine"] or not (n as SpaceFoe).is_alive() or (n as SpaceFoe).state == "idle" and not (n as SpaceFoe).puppet):
				continue
			if n.global_position.distance_to(global_position) < _near * (1.0 if n is ForgePlayer else 0.7):
				return true
	return false


func _physics_process(delta: float) -> void:
	if _screen:
		_look_t -= delta
		if _look_t <= 0.0:
			_look_t = 0.15
			var now := _strength()
			if now < _held and not open:
				Sfx.play_at("shield_hit*0.7", global_position, 4.0, 160.0)
			_held = now
			_screen.set_shader_parameter("held", _held)
		_t = move_toward(_t, 1.0 if open else 0.0, delta / 0.9)
		_screen.set_shader_parameter("gone", _t)
		_wall.disabled = _t > 0.3
		visible = _t < 1.0
		return
	if _near > 0.0:
		_look_t -= delta
		if _look_t <= 0.0:
			_look_t = 0.2
			_go(_power and _wanted())
	var was := _t
	_t = move_toward(_t, 1.0 if open else 0.0, delta / (TAKES if _near <= 0.0 else float(row.get("takes", 1.1))))
	if _t != was:
		_place()
	elif _near <= 0.0:
		set_physics_process(false)


func _place() -> void:
	var far := ease(_t, -2.0) * wide * 0.48
	for i in _halves.size():
		var s := -1 if i == 0 else 1
		_halves[i].position.x = s * (wide * 0.25 + far)
		(_lamps[i].material_override as ShaderMaterial).set_shader_parameter("lit", Color("#7dff6a") if open else (Color("#ff5a3c") if not _power or _near <= 0.0 else Color("#7fd4ff")))
	for l in _sign:
		l.visible = not _power and _t < 0.1


func is_open() -> bool:
	return _t > 0.8
