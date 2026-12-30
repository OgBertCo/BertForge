class_name ArcGate
extends Node3D
## Two posts with lightning between them while its wire is on (BERT-FORGE §6.11): a row in the sidecar's "props",
##   {"arc": true, "on": "gate", "pos": [x, y, z], "yaw": 0, "width": 2.6}
## Everybody who walks through is hurt: it takes a share of what an enemy can stand, so it's as good against the thirtieth
## wave as against the third, and stuns them. Bosses lose less. Sold as a trap in a game of waves (BuySpot "trap"), or worked
## by a switch or a clock like any other.

const SHARE := 0.55              # of an enemy's health each time...
const BOSS := 0.02
const LEAST := 60.0              # ...but no less than this
const PLAYER := 22.0
const AGAIN := 0.5               # seconds between two shocks for the same one

var on := false
var width := 2.6
var _bolts: Array[MeshInstance3D] = []
var _lamp: StandardMaterial3D
var _light: OmniLight3D
var _next := {}                  # instance id -> when it can be hurt again
var _t := 0.0
var _flick := 0.0


static func make(p: Dictionary) -> ArcGate:
	var a := ArcGate.new()
	a.width = clampf(float(p.get("width", 2.6)), 1.0, 8.0)
	return a


static func problem(_d: LevelData, p: Dictionary) -> String:
	return "This lightning gate hangs on no wire (\"on\"): it will never be lit." if Wires.heard(p).is_empty() else ""


func _ready() -> void:
	add_to_group("trap")
	set_meta("no_shine", true)
	_lamp = Elevator._lamp(Color("#7fd6ff"), 1.8)
	model(self, width, _lamp, true)
	var glow := Elevator._lamp(Color("#c4ecff"), 4.0)
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 4:
		var m := MeshInstance3D.new()
		m.mesh = ImmediateMesh.new()
		m.material_override = glow
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_bolts.append(m)
	_light = OmniLight3D.new()
	_light.light_color = Color("#8fdcff")
	_light.omni_range = 7.0
	_light.position.y = 1.4
	_light.set_meta("no_shine", true)
	add_child(_light)
	set_power(false)


static func model(at: Node3D, wide: float, lamp: Material, solid := false) -> void:
	var dark := Elevator._metal(Color("#2c313c"))
	var brass := Elevator._metal(Color("#a7793a"))
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	at.add_child(body)
	for k: float in [-1.0, 1.0]:
		var x := k * wide * 0.5
		Elevator._box(body, Vector3(0.34, 0.3, 0.5), Vector3(x, 0.15, 0), dark, solid)
		Elevator._box(body, Vector3(0.18, 2.1, 0.22), Vector3(x, 1.2, 0), dark, solid)
		for y: float in [0.6, 1.1, 1.6, 2.1]:
			Elevator._box(body, Vector3(0.28, 0.12, 0.32), Vector3(x, y, 0), brass)
			Elevator._box(body, Vector3(0.1, 0.09, 0.12), Vector3(x - k * 0.15, y, 0), lamp)


func set_power(yes: bool) -> void:
	on = yes
	_lamp.emission_energy_multiplier = 3.2 if yes else 0.35
	_light.visible = yes
	for b in _bolts:
		b.visible = yes
	if yes:
		_next.clear()
		Sfx.play_at("arc", global_position + Vector3.UP, 2.0)


func _physics_process(delta: float) -> void:
	if not on:
		return
	_t += delta
	_flick -= delta
	if _flick <= 0.0:
		_flick = 0.05
		_bolt()
		if randf() < 0.12:
			Sfx.play_at("arc", global_position + Vector3.UP, -7.0)
	for n: Node in get_tree().get_nodes_in_group("combatant"):
		var b := n as Node3D
		if b == null or not PlayScene.mine(b) or _t < float(_next.get(b.get_instance_id(), 0.0)):
			continue
		var at := to_local(b.global_position)
		if absf(at.z) < 0.6 and absf(at.x) < width * 0.5 and at.y > -1.0 and at.y < 2.2:
			_next[b.get_instance_id()] = _t + AGAIN
			_shock(b)


func _shock(b: Node3D) -> void:
	var at := b.global_position + Vector3.UP
	var hurt := PLAYER
	var e := b as Enemy
	if e:
		hurt = maxf(e.max_hp * (BOSS if e.boss else SHARE), LEAST)
	Combat.apply(b, {"amount": hurt, "point": at, "dir": Vector3.UP, "source": null, "kind": "energy", "headshot_ok": false, "trap": self})
	if is_instance_valid(b) and e and e.is_alive() and not e.boss:
		e.stun(0.35)
	Fx.burst(self, at, Vector3.UP, Color("#a8e4ff"), 10, 3.5, 0.05, 2.0, 3.0, 0.4)
	Sfx.play_at("arc", at, 0.0)


func _bolt() -> void:
	if Game.no_screen:
		return
	for i in _bolts.size():
		var im := _bolts[i].mesh as ImmediateMesh
		im.clear_surfaces()
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var y0 := 0.6 + 0.5 * i
		for k in 13:
			var f := k / 12.0
			var wob := sin(f * PI) * 0.22
			var p := Vector3(lerpf(-width * 0.5 + 0.1, width * 0.5 - 0.1, f), y0 + randf_range(-wob, wob), randf_range(-wob, wob) * 0.5)
			im.surface_add_vertex(p + Vector3(0, 0.018, 0))
			im.surface_add_vertex(p - Vector3(0, 0.018, 0))
		im.surface_end()
	_light.light_energy = randf_range(1.6, 3.2)


static func palette() -> Array:
	return [{"id": "arc_gate", "label": "Lightning gate", "sub": "Waves: to hold", "row": {"arc": true}, "color": "#7fd6ff",
		"desc": "Hurts everybody who walks between its posts while its wire is on. Select it, press N and click the switch, the clock or the buying point \"Trap\" that lights it."}]


## In the middle of its cell, across the way.
static func put(d: LevelData, row_: Dictionary, at: Vector3, yaw: float) -> Dictionary:
	return Boards.put(d, row_, at, yaw)


static func stand_in(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	model(root, clampf(float(p.get("width", 2.6)), 1.0, 8.0), Elevator._lamp(Color("#7fd6ff"), 1.8))
	return root
