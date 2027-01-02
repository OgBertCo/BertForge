class_name CellSocket
extends StaticBody3D
## Where something loose belongs (BERT-FORGE §10.19): bring it a Drifter whose "plug" is the same word, let go of it near
## enough, and it slides in and turns on a wire. In the sidecar's props: {"socket": "cell", "pos", "yaw", "pitch", "wire": "lock_power",
## "model": "cell_socket", "reach": 5}. Its front is where the thing goes in, +z like every model.

const CATCHES := 3.2               # metres: one that flies past this close is caught

var plug := "cell"
var wire := ""
var reach := 5.0
var deep := 0.45                   # how far into it the middle of the thing ends up
var full := false
var row := {}
var level: GridLevel
var _taking: Node3D
var _lamp: OmniLight3D


static func make(r: Dictionary) -> CellSocket:
	var s := CellSocket.new()
	s.row = r
	s.plug = str(r.socket)
	s.wire = str(r.get("wire", ""))
	s.reach = float(r.get("reach", 5.0))
	s.name = "Socket"
	return s


## The one that's waiting for this, near it.
static func near(d: Drifter) -> CellSocket:
	var want := str(d.drift.get("plug", ""))
	if want == "":
		return null
	for s: CellSocket in d.get_tree().get_nodes_in_group("cell_socket"):
		if not s.full and s.plug == want and s.global_position.distance_to(d.global_position) < s.reach:
			return s
	return null


func _ready() -> void:
	add_to_group("cell_socket")
	collision_layer = Layers.WORLD
	collision_mask = 0
	rotation.x = -deg_to_rad(float(row.get("pitch", 0.0)))
	var m := Prop.build_model({"model": str(row.get("model", "cell_socket")), "size": row.get("size", 0.05), "box": [1.7, 1.7, 0.8], "color": "#6b7380"})
	Still.make(m)
	var box := Drifter._bounds(m)
	m.position = Vector3(-box.get_center().x, -box.get_center().y, -box.position.z)
	add_child(m)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(box.size.x, box.size.y, 0.4)
	cs.shape = b
	cs.position.z = 0.2
	add_child(cs)
	_lamp = OmniLight3D.new()
	_lamp.position.z = 1.4
	_lamp.omni_range = 7.0
	_lamp.light_color = Color("#ff9a3c")
	_lamp.light_energy = 1.4
	add_child(_lamp)


func _process(_delta: float) -> void:
	if not full:
		_lamp.light_energy = 0.9 + 0.7 * sin(Time.get_ticks_msec() * 0.005)


## One that has been thrown at it, or has drifted here, goes in as well.
func _physics_process(_delta: float) -> void:
	if full:
		set_physics_process(false)
		return
	if PlayScene.guest():
		return
	for d: Drifter in get_tree().get_nodes_in_group("drifter"):
		if d.held == null and not d.used and str(d.drift.get("plug", "")) == plug and d.global_position.distance_to(global_position) < CATCHES:
			take(d)
			return


## The host does this; what becomes of it goes to the others with the wire and net_state().
func take(d: Drifter) -> void:
	if full:
		return
	full = true
	d.used = true
	d.freeze = true
	_taking = d
	var into := global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.35 + deep))
	var t := d.create_tween()
	t.tween_property(d, "global_transform", into, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(_in)


func _in() -> void:
	_lit()
	Sfx.play_at("plug_in", global_position, 2.0, 60.0)
	Fx.sparks(self, global_position + global_basis.z, global_basis.z)
	if wire != "" and level and not PlayScene.guest():
		level.wires.turn(wire, true)


func _lit() -> void:
	full = true
	_lamp.light_color = Color("#7dff6a")
	_lamp.light_energy = 2.2


func net_state() -> Dictionary:
	return {"full": true} if full else {}


## On another machine: the cell is where the host has it; here it's only the lamp, and a noise.
func net_load(d: Dictionary) -> void:
	if d.get("full", false) == true and not full:
		_lit()
		Sfx.play_at("plug_in", global_position, 2.0, 60.0)


func save_state() -> Dictionary:
	return {"full": full}


func load_state(d: Dictionary) -> void:
	if d.get("full", false) == true:
		_lit()


# ------------------------------------------------------------------ where to take it

func prompt() -> String:
	return "" if full else Lang.later("Needs a power cell")
