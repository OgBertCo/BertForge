class_name BeamLight
extends MeshInstance3D
## What a beam looks like (BERT-FORGE §7.12): a thin line while it's making up its mind, and then a thick one. A SpaceKeeper lays it, and any
## enemy with the move "beam". Told once how long each of the two lasts, on every machine, it counts by itself.

var warns := 0.0
var lasts := 0.0
var wide := 1.0
var _mat: ShaderMaterial
var _hum := 0.0


static func make(color: Color) -> BeamLight:
	var b := BeamLight.new()
	var c := CylinderMesh.new()
	c.top_radius = 1.0
	c.bottom_radius = 1.0
	c.height = 1.0
	c.cap_top = false
	c.cap_bottom = false
	c.radial_segments = 14
	b.mesh = c
	b._mat = ShaderMaterial.new()
	b._mat.shader = preload("res://forge/shaders/beam.gdshader")
	b._mat.set_shader_parameter("color", color)
	b.material_override = b._mat
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.top_level = true
	b.visible = false
	return b


func tell(warns_: float, lasts_: float) -> void:
	warns = warns_
	lasts = lasts_


func is_on() -> bool:
	return lasts > 0.0


func shows() -> bool:
	return warns > 0.0 or lasts > 0.0


func count(delta: float) -> void:
	warns = maxf(warns - delta, 0.0)
	lasts = maxf(lasts - delta, 0.0)


## From here to there, this frame.
func lay(a: Vector3, b: Vector3, delta: float) -> void:
	var on := is_on()
	var d := maxf(a.distance_to(b), 0.5)
	var thick := wide * (1.0 if on else 0.09)
	var y := (b - a) / d
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	global_transform = Transform3D(Basis(x * thick, y * d, x.cross(y) * thick), (a + b) * 0.5)
	_mat.set_shader_parameter("power", 1.0 if on else 0.5 + 0.3 * sin(Time.get_ticks_msec() * 0.03))
	_mat.set_shader_parameter("long", d)
	if on:
		_hum -= delta
		if _hum <= 0.0:
			_hum = 0.09
			Fx.sparks(self, b, -y)
			Fx.burst(self, b, -y, Color("#ffb060"), 5, 8.0 * minf(wide, 1.0), 0.14 * minf(wide + 0.3, 1.0), 4.0, 0.0, 0.35)
