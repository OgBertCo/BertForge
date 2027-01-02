class_name HackPanel
extends StaticBody3D
## A panel on the outside of something (BERT-FORGE §10.19). A claw that bites it works on it for as long as it's held there; somebody
## who floats or stands there does it by hand, holding the interact key. Once it's done it turns on a wire. In the sidecar's
## props: {"panel": "lock", "pos", "yaw", "pitch", "time": 4, "on": "lock_power", "wire": "lock_open", "says": "Cargo lock"}. Until what
## it listens to ("on") is on, it's dark and does nothing.

signal done(panel: HackPanel)

const FORGETS := 0.35              # of what has been done, a second, once nobody is at it
const keep_using := 0.05

var wire := ""
var time_ := 4.0
var powered := true
var far := 0.0                     # 0..1
var finished := false
var row := {}
var level: GridLevel
var _label: Label3D
var _lamp: OmniLight3D
var _left := 0.0                   # seconds it still counts as being worked on
var _beep := 0.0
var _asked := false


static func make(r: Dictionary) -> HackPanel:
	var p := HackPanel.new()
	p.row = r
	p.wire = str(r.get("wire", ""))
	p.time_ = maxf(float(r.get("time", 4.0)), 0.1)
	p.powered = not r.has("on")
	p.name = "Panel"
	return p


func _ready() -> void:
	add_to_group("hack_panel")
	add_to_group("grippable")
	add_to_group("interactable")
	collision_layer = Layers.WORLD
	collision_mask = 0
	rotation.x = -deg_to_rad(float(row.get("pitch", 0.0)))
	var m := Prop.build_model({"model": str(row.get("model", "hack_panel")), "size": row.get("size", 0.06), "box": [1.5, 1.8, 0.5], "color": "#6b7380"})
	Still.make(m)
	var box := Drifter._bounds(m)
	m.position = Vector3(-box.get_center().x, -box.get_center().y, -box.position.z)
	add_child(m)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = box.size
	cs.shape = b
	cs.position.z = box.size.z * 0.5
	add_child(cs)
	_lamp = OmniLight3D.new()
	_lamp.position.z = 1.3
	_lamp.omni_range = 6.0
	add_child(_lamp)
	_label = Label3D.new()
	_label.position = Vector3(0, box.size.y * 0.5 + 0.35, box.size.z)
	_label.pixel_size = 0.008
	_label.font_size = 36
	_label.outline_size = 8
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.visibility_range_end = 45.0
	add_child(_label)
	_look()


func set_power(yes: bool) -> void:
	if finished or powered == yes:
		return
	powered = yes
	if is_inside_tree():
		_look()
		if yes:
			Sfx.play_at("beep", global_position, 0.0)


func _look() -> void:
	if _lamp == null:
		return
	var c := Color("#62e6ff") if finished or powered else Color("#ff5a3c")
	if finished:
		c = Color("#7dff6a")
	_lamp.light_color = c
	_lamp.light_energy = 1.8 if powered or finished else 0.5
	_label.modulate = c
	_label.text = Lang.t("Open") if finished else Lang.t("No power") if not powered else ("%d %%" % roundi(far * 100.0) if far > 0.0 else Lang.t(str(row.get("says", Lang.later("Locked")))))


func _physics_process(delta: float) -> void:
	if finished or far <= 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		far = maxf(far - FORGETS * delta, 0.0)
		_look()


## Somebody's at it, for this long.
func _work(sec: float) -> void:
	if finished or not powered:
		return
	_left = maxf(_left, 0.25)
	far = minf(far + sec / time_, 1.0)
	_beep -= sec
	if _beep <= 0.0:
		_beep = 0.28
		Sfx.play_at("hack", global_position, -4.0, 30.0, 0.0)
	_look()
	if far >= 1.0:
		finish()


func finish() -> void:
	if PlayScene.guest():
		if not _asked:
			_asked = true
			PlayScene.here.ask(&"_panel_done", [str(get_meta("key", ""))])
		return
	if finished:
		return
	_open()
	if wire != "" and level:
		level.wires.turn(wire, true)


func _open() -> void:
	finished = true
	far = 1.0
	_look()
	Sfx.play_at("objective", global_position, 0.0)
	done.emit(self)


# ------------------------------------------------------------------ a claw

func grip_kind() -> String:
	return "work" if powered and not finished else ""


func grip_size() -> float:
	return 0.8


func worked(_arm: FrameArm, delta: float) -> float:
	_work(delta)
	return 0.0 if not finished else 1.0


# ------------------------------------------------------------------ by hand

func hand_at(_who: Node3D) -> Vector3:
	return global_position + global_basis.z * 0.3


func interact_prompt(_who: Node) -> String:
	return "" if finished else Lang.t("No power: it needs a cell in its socket") if not powered else Lang.t("Hold to hack it")


func interact(_who: Node) -> void:
	_work(0.06)


func net_state() -> Dictionary:
	return {"done": true} if finished else {}


func net_load(d: Dictionary) -> void:
	if d.get("done", false) == true and not finished:
		_open()


func save_state() -> Dictionary:
	return {"done": finished}


func load_state(d: Dictionary) -> void:
	if d.get("done", false) == true and not finished:
		finished = true
		far = 1.0
		_look()
