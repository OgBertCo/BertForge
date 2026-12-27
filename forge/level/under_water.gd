class_name UnderWater
extends Node
## Under water with the camera: everything takes the water's colour, thickens with distance and sounds far off.
## Whoever's camera it is, first person, third person or a cutscene's.

var level: GridLevel
var under := false
var _tint: ColorRect
var _was := {}


func _init(l: GridLevel) -> void:
	level = l
	process_priority = 100


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_tint = ColorRect.new()
	_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.visible = false
	layer.add_child(_tint)


## Something changed the level's fog while we have our own up: that's what it will come back to.
func keep(what: String, v: Variant) -> void:
	_was[what] = v


func _exit_tree() -> void:
	if under:
		Sfx.under_water(false)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var w := level.water.at(cam.global_position) if cam else {}
	if not w.is_empty() == under:
		return
	under = not under
	Sfx.under_water(under)
	_tint.visible = under
	var en := level.env.environment
	if under:
		var look := WaterMap.look_of(level.data, level.floor_of(cam.global_position))
		var c := Color(look.deep).lerp(Color(look.shallow), 0.45)
		_tint.color = Color(c, lerpf(0.16, 0.34, float(look.murk)))
		for k in ["fog_enabled", "fog_light_color", "fog_light_energy", "fog_density", "fog_sky_affect", "fog_aerial_perspective"]:
			_was[k] = en.get(k)
		en.fog_enabled = true
		en.fog_light_color = c
		en.fog_light_energy = 0.8
		en.fog_density = lerpf(0.04, 0.16, float(look.murk))
		en.fog_sky_affect = 1.0
		en.fog_aerial_perspective = 0.0
	else:
		for k: String in _was:
			en.set(k, _was[k])
