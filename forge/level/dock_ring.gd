class_name DockRing
extends StaticBody3D
## The ring round an airlock (BERT-FORGE §10.19): whoever comes close enough is drawn in until it has hold of them, and then, once
## everybody who can still fly is there, its wire is on. In the sidecar's props: {"dock": 12 (metres from which it pulls), "pos",
## "yaw", "on": "dock_free", "wire": "docked", "model": "airlock", "size": 0.16}. It faces +z, like every model.
## With "inside": [x, y, z] and "facing": 90 they go aboard: for as long as the clamps take the picture is dark, and then they stand in there
## on their own feet, pods left outside. Its wire comes on once they do.

const OTHERS := 34.0               # metres within which the rest have to be
const SPEED := 7.0

var row := {}
var wire := ""
var reach := 12.0
var level: GridLevel
var held := false                  # somebody is on it
var _power := true
var _stand := 2.0                  # how far in front of it they end up
var _lamp: OmniLight3D
var _t := 0.0
var _count := -1.0                 # seconds since it has had hold of them, while they go aboard
var _dark: ColorRect

const SHUTS := 0.55                # the picture goes dark
const GOES := 1.5                  # they're inside
const OPENS := 0.9                 # and it comes back


static func make(r: Dictionary) -> DockRing:
	var d := DockRing.new()
	d.row = r
	d.wire = str(r.get("wire", ""))
	d.reach = float(r.dock)
	d._power = not r.has("on")
	d.name = "DockRing"
	return d


func _ready() -> void:
	add_to_group("dock_ring")
	collision_layer = Layers.WORLD
	collision_mask = 0
	rotation.x = -deg_to_rad(float(row.get("pitch", 0.0)))
	var m := Prop.build_model({"model": str(row.get("model", "airlock")), "size": float(row.get("size", 0.16)), "box": [10, 10, 2], "color": "#d8d4c8"})
	Still.make(m)
	var box := Drifter._bounds(m)
	m.position = Vector3(-box.get_center().x, -box.get_center().y, -box.position.z)
	add_child(m)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(box.size.x, box.size.y, box.size.z * 0.4)
	cs.shape = b
	cs.position.z = b.size.z * 0.5
	add_child(cs)
	_stand = box.size.z + 1.9
	_lamp = OmniLight3D.new()
	_lamp.position.z = box.size.z + 3.0
	_lamp.omni_range = 18.0
	_lamp.light_energy = 2.2
	add_child(_lamp)
	set_power(_power)


func set_power(yes: bool) -> void:
	_power = yes
	_lamp.light_color = Color("#7dff8a") if yes else Color("#ff5a4a")


func spot() -> Vector3:
	return to_global(Vector3(0, 0, _stand))


func _physics_process(delta: float) -> void:
	_t += delta
	if _count >= 0.0:
		_go_aboard(delta)
	if not _power or held:
		return
	_lamp.light_energy = 2.0 + 1.2 * sin(_t * 4.0)
	var at := spot()
	var here := 0
	var near := 0
	var on := false
	for p: ForgePlayer in get_tree().get_nodes_in_group("player"):
		if not p.is_alive():
			continue
		here += 1
		var body := SpaceFoe.body_of(p)
		var far := (body.global_position - at).length()
		if far < OTHERS:
			near += 1
		if far > reach:
			continue
		if far < 1.5:
			on = true
		if not p.puppet:
			var v: Variant = body.get("velocity")
			if v is Vector3:
				body.set("velocity", (v as Vector3).lerp((at - body.global_position).limit_length(1.0) * SPEED * clampf(far / 2.5, 0.25, 1.0), 1.0 - exp(-5.0 * delta)))
	if on and near >= here and not PlayScene.guest():
		if not row.has("inside"):
			level.wires.turn(wire, true)
		_hold()


func _hold() -> void:
	held = true
	_lamp.light_energy = 4.0
	Sfx.play_at("plug_in*0.7", global_position, 8.0, 90.0)
	Sfx.play_at("hatch", global_position, 4.0, 90.0)
	Game.shake(0.3)
	if row.has("inside"):
		_count = 0.0


## The same on every machine, each with the players that are its own.
func _go_aboard(delta: float) -> void:
	var was := _count
	_count += delta
	if _dark == null and not Game.no_screen:
		var over := CanvasLayer.new()
		over.layer = 40
		_dark = ColorRect.new()
		_dark.color = Color(0, 0, 0, 0)
		_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
		_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		over.add_child(_dark)
		add_child(over)
	if _dark:
		_dark.color.a = clampf(_count / SHUTS, 0.0, 1.0) if _count < GOES else clampf(1.0 - (_count - GOES) / OPENS, 0.0, 1.0)
	if was < GOES and _count >= GOES:
		_set_down()
	if _count >= GOES + OPENS:
		_count = -1.0
		if _dark:
			_dark.get_parent().queue_free()
			_dark = null
	elif was < GOES + 0.3 and _count >= GOES + 0.3 and wire != "" and not PlayScene.guest():      # a stage begins with that, and a checkpoint: where they are now
		level.wires.turn(wire, true)


func _set_down() -> void:
	var at := Space.vec(row.inside)
	var face := deg_to_rad(float(row.get("facing", 0.0)))
	Sfx.play_at("hatch*0.8", at, 2.0, 60.0)
	var i := 0
	var all: Array = get_tree().get_nodes_in_group("player")
	all.sort_custom(func(a: Node, b: Node) -> bool: return str(a.name) < str(b.name))
	for p: ForgePlayer in all:
		var aside := Vector3(0, 0, [0.0, 1.3, -1.3, 2.6][i % 4]).rotated(Vector3.UP, face + PI * 0.5)
		i += 1
		if p.puppet or p.dead:
			continue
		if p.ride.on:
			p.ride.leave()
		p.velocity = Vector3.ZERO
		p.global_transform = Transform3D(Basis(Vector3.UP, face), at + aside + Vector3.UP * 0.05)
		if p.afloat.on:
			p.afloat.stop()
		p.pitch = 0.0
		p.set_facing(face)
		p.reset_physics_interpolation()


func net_state() -> Dictionary:
	return {"held": true} if held else {}


func net_load(d: Dictionary) -> void:
	if d.get("held", false) == true and not held:
		_hold()
