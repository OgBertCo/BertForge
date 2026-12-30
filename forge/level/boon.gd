class_name Boon
extends Node3D
## A power-up that somebody has left lying in a game of waves (BERT-FORGE §7.14): walk over it, and everybody has it. Which there are and what they do
## stands in WaveBoons. The host says where one lies and who has taken it; on every machine it only looks like this.

const LIES := 26.0               # seconds until it's gone
const BLINKS := 7.0              # and that long before, it says so
const REACH := 1.5

var id := ""
var key := 0
var left := LIES
var _turn: Node3D
var _t := randf() * TAU


static func make(id_: String, key_: int) -> Boon:
	var b := Boon.new()
	b.id = id_
	b.key = key_
	return b


func _ready() -> void:
	add_to_group("boon")
	_turn = Node3D.new()
	add_child(_turn)
	model(_turn, id)
	var l := OmniLight3D.new()
	l.light_color = WaveBoons.color(id).lerp(Color.WHITE, 0.35)
	l.light_energy = 1.6
	l.omni_range = 5.0
	l.position.y = 0.9
	l.set_meta("no_shine", true)
	add_child(l)


## A medal with its sign on both sides, over a ring on the floor.
static func model(on: Node3D, id_: String) -> void:
	var c := WaveBoons.color(id_)
	var lamp := Elevator._lamp(c, 1.5)
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.33
	tm.outer_radius = 0.42
	tm.rings = 24
	tm.ring_segments = 8
	rim.mesh = tm
	rim.rotation.x = PI / 2.0
	rim.position.y = 0.95
	rim.material_override = lamp
	on.add_child(rim)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.35
	cm.bottom_radius = 0.35
	cm.height = 0.06
	cm.radial_segments = 24
	cm.rings = 1
	disc.mesh = cm
	disc.rotation.x = PI / 2.0
	disc.position.y = 0.95
	disc.material_override = Elevator._metal(c.darkened(0.72))
	on.add_child(disc)
	for back: bool in [false, true]:
		var l := Label3D.new()
		l.text = str(WaveBoons.row(id_).get("glyph", "?"))
		l.font_size = 110
		l.pixel_size = 0.0032
		l.outline_size = 0
		l.modulate = c.lightened(0.35)
		l.double_sided = false
		l.position = Vector3(0, 0.95, -0.045 if back else 0.045)
		l.rotation.y = PI if back else 0.0
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		on.add_child(l)


func _process(delta: float) -> void:
	_t += delta
	left -= delta
	_turn.rotation.y = _t * 1.8
	_turn.position.y = sin(_t * 2.4) * 0.08
	visible = left > BLINKS or fmod(left, 0.5) > 0.16
	if left <= 0.0:
		queue_free()
