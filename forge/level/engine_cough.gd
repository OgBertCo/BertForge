class_name EngineCough
extends Node3D
## A dead engine that isn't quite (BERT-FORGE §10.19): every now and then fire comes out of it, and whoever is in there is burnt and
## blown back out. It gives a warning. In the sidecar's props: {"cough": [wide, long], "pos" (where the fire begins), "yaw", "pitch",
## "every": 9, "lasts": 1.6, "damage": 90, "on": "!fuel_cut", "burner": {...}}. It goes along its +z.
##
## "burner" is what the fire comes out of: a ring of jets at its foot, {"model": "burner_jet", "count": 12, "size": 0.1, "r": 6.6
## (metres from the middle to the jets)}. A small flame burns in each as long as there's fuel; before the big one comes they glow and spark.

const WARNS := 1.9                 # seconds between the glow and the fire
const LEANS := 0.2                 # radians the jets look towards the middle

var row := {}
var on := true
var level: GridLevel
var _t := 0.0
var _flame: MeshInstance3D
var _mat: ShaderMaterial
var _light: OmniLight3D
var _roar := 0.0
var _hurt := {}
var _jets: Array[Node3D] = []
var _rush: MeshInstance3D          # what comes out of the jets, until it's one fire
var _rush_mat: ShaderMaterial
var _pilot: MeshInstance3D         # the small flames
var _pilot_mat: ShaderMaterial
var _mouth: StandardMaterial3D     # and how hot they are inside
var _heat := 0.0
var _spark := 0.0


static func make(r: Dictionary) -> EngineCough:
	var e := EngineCough.new()
	e.row = r
	e.name = "Cough"
	return e


func _ready() -> void:
	rotation.x = -deg_to_rad(float(row.get("pitch", 0.0)))
	var wide := float(row.cough[0])
	var long := float(row.cough[1])
	var starts := 0.0
	if row.get("burner") is Dictionary:
		starts = _burner(row.burner)
	_flame = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.bottom_radius = wide * (0.3 if starts > 0.0 else 0.42)
	c.top_radius = wide * 0.5
	c.height = long - starts
	c.cap_bottom = false
	c.cap_top = false
	c.radial_segments = 20
	c.rings = 10
	_flame.mesh = c
	_mat = _fire()
	_flame.material_override = _mat
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame.rotation.x = PI * 0.5
	_flame.position.z = starts + (long - starts) * 0.5
	_flame.visible = false
	add_child(_flame)
	_light = OmniLight3D.new()
	_light.light_color = Color("#6fd0ff")
	_light.omni_range = wide * 2.5
	_light.light_energy = 0.0
	_light.position.z = maxf(starts, 2.0)
	add_child(_light)


static func _fire() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://forge/shaders/engine_fire.gdshader")
	return m


func set_power(yes: bool) -> void:
	on = yes


# ------------------------------------------------------------------ what it comes out of

## The ring of jets. Says how far out their flames have become one.
func _burner(b: Dictionary) -> float:
	var n := maxi(int(b.get("count", 12)), 1)
	var r := float(b.get("r", float(row.cough[0]) * 0.44))
	var size := float(b.get("size", 0.1))
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	add_child(body)
	_mouth = StandardMaterial3D.new()
	_mouth.albedo_color = Color.BLACK
	_mouth.emission_enabled = true
	_mouth.emission = Color("#ff7a2a")
	var mouths := LevelMesher.Faces.new()
	var box := AABB()
	for i in n:
		var a := TAU * (i + 0.5) / n
		var in_ := -Vector3(cos(a), sin(a), 0.0)
		var ahead := Vector3.BACK.rotated(in_.cross(Vector3.BACK).normalized(), -LEANS)
		var hold := Node3D.new()
		hold.basis = Basis(in_.cross(ahead).normalized(), ahead.cross(in_.cross(ahead)).normalized(), ahead)
		hold.position = -in_ * r
		add_child(hold)
		var m := Prop.build_model({"model": str(b.get("model", "burner_jet")), "size": size, "box": [1.6, 1.6, 3.0], "color": "#8b8580"})
		Still.make(m)
		hold.add_child(m)
		if i == 0:
			box = Drifter._bounds(m)
		m.position = Vector3(-box.get_center().x, -box.end.y + minf(box.size.x, box.size.y) * 0.5, -box.position.z)
		_jets.append(hold)
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = box.size
		cs.shape = s
		cs.transform = hold.transform * Transform3D(Basis.IDENTITY, Vector3(0, box.get_center().y + m.position.y, box.size.z * 0.5))
		body.add_child(cs)
		# its mouth: a plate that glows, a little way in
		var mid := hold.transform * Vector3(0, 0, box.size.z * 0.62)
		var w := minf(box.size.x, box.size.y) * 0.24
		HullKit._quad(mouths, mid + hold.basis * Vector3(-w, -w, 0), mid + hold.basis * Vector3(w, -w, 0), mid + hold.basis * Vector3(w, w, 0), mid + hold.basis * Vector3(-w, w, 0), ahead)
	var plate := MeshInstance3D.new()
	plate.mesh = _mesh_of(mouths)
	plate.material_override = _mouth
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plate)
	var wide := minf(box.size.x, box.size.y) * 0.5
	var far := maxf(r * 1.5, 4.0)
	_rush = _flames(box.size.z * 0.62, far + box.size.z, wide * 0.55, r * 0.34)
	_rush_mat = _rush.material_override
	_rush.visible = false
	_pilot = _flames(box.size.z * 0.62, box.size.z * 1.05, wide * 0.3, wide * 0.24)
	_pilot_mat = _pilot.material_override
	# the pipe that feeds them
	var pipe := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = r + wide * 0.35
	t.outer_radius = r + wide * 0.95
	t.rings = 36
	t.ring_segments = 8
	pipe.mesh = t
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color("#6a4a3c")
	pm.metallic = 0.6
	pm.roughness = 0.5
	pipe.material_override = Fx.keep(pm)
	pipe.rotation.x = PI * 0.5
	pipe.position.z = box.size.z * 0.12
	add_child(pipe)
	return far * 0.55 + box.size.z


static func _mesh_of(f: LevelMesher.Faces) -> ArrayMesh:
	var m := ArrayMesh.new()
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = f.at
	all[Mesh.ARRAY_NORMAL] = f.out
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return m


## A flame out of every jet, all in one piece: from `from` to `to` metres along it, `r0` wide where it begins, `r1` where it ends.
func _flames(from: float, to: float, r0: float, r1: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ROUND := 8
	const LONG := 5
	for j in _jets.size():
		var t := _jets[j].transform
		for k in LONG:
			for i in ROUND:
				var at: Array[Vector3] = []
				var uv: Array[Vector2] = []
				for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var a := TAU * (i + q.x) / ROUND
					var l := float(k + q.y) / LONG
					var r := lerpf(r0, r1, l)
					at.append(t * Vector3(cos(a) * r, sin(a) * r, lerpf(from, to, l)))
					uv.append(Vector2(float(i + q.x) / ROUND + j * 0.37, (1.0 - l) * 0.5))      # as the shader reads a cylinder's
				for v: int in [0, 1, 2, 0, 2, 3]:
					st.set_uv(uv[v])
					st.add_vertex(at[v])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _fire()
	(mi.material_override as ShaderMaterial).set_shader_parameter("sway", 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _jets_look(p: int, delta: float) -> void:
	if _jets.is_empty():
		return
	var want := 0.0 if not on else (0.22 if p == 0 else (0.22 + 0.78 * _t / WARNS if p == 1 else 1.0))
	_heat = lerpf(_heat, want, 1.0 - exp(-(9.0 if want > _heat else 1.1) * delta))
	_mouth.emission = Color("#ff6a1e").lerp(Color("#ffe9c8"), clampf(_heat * 1.3 - 0.4, 0.0, 1.0))
	_mouth.emission_energy_multiplier = _heat * 5.0
	_pilot.visible = on and p < 2
	_pilot_mat.set_shader_parameter("grown", (0.75 + 0.15 * sin(Time.get_ticks_msec() * 0.021)) if p == 0 else 1.2)
	_rush.visible = p == 2
	if p == 2:
		_rush_mat.set_shader_parameter("grown", clampf(_t / 0.12, 0.0, 1.0) * 1.35)
		_rush_mat.set_shader_parameter("dying", _mat.get_shader_parameter("dying"))
	elif p == 1:
		_spark -= delta
		if _spark <= 0.0:                                      # the igniters
			_spark = lerpf(0.22, 0.05, _t / WARNS)
			var j: Node3D = _jets.pick_random()
			Fx.sparks(self, j.global_position + j.global_basis.z * 3.0, j.global_basis.z)


# ------------------------------------------------------------------ its round

## Where it is in its round, the same on every machine: 0 quiet, 1 glowing, 2 on fire.
func phase() -> int:
	if not on:
		return 0
	var every := float(row.get("every", 9.0))
	var at := fposmod((level.wires.time() if level and level.wires else 0.0) + float(row.get("ahead", 0.0)), every)
	var burns := float(row.get("lasts", 1.6))
	if at > every - burns:
		_t = at - (every - burns)
		return 2
	if at > every - burns - WARNS:
		_t = at - (every - burns - WARNS)
		return 1
	return 0


func _physics_process(delta: float) -> void:
	var p := phase()
	_flame.visible = p == 2
	if p == 1:
		_light.light_energy = _t / WARNS * 5.0 * randf_range(0.7, 1.0)
		if _roar != 1.0:
			_roar = 1.0
			Sfx.play_at("engine_wind", global_position, 2.0, 90.0)
	elif p == 2:
		_light.light_energy = randf_range(9.0, 12.0)
		var burns := float(row.get("lasts", 1.6))
		_mat.set_shader_parameter("grown", clampf(_t / 0.25, 0.0, 1.0))
		_mat.set_shader_parameter("dying", clampf((_t - burns + 0.35) / 0.35, 0.0, 1.0))
		if _roar != 2.0:
			_roar = 2.0
			_hurt.clear()
			Sfx.play_at("engine_cough", global_position, 7.0, 160.0)
		_burn(delta)
	else:
		_light.light_energy = lerpf(_light.light_energy, 0.0 if not on else (0.3 if _jets.is_empty() else 1.1), 1.0 - exp(-4.0 * delta))
		_roar = 0.0
	_jets_look(p, delta)


func _burn(delta: float) -> void:
	var out := global_basis.z.normalized()
	var wide := float(row.cough[0]) * 0.5
	var long := float(row.cough[1]) * clampf(_t / 0.25, 0.1, 1.0)
	var all: Array = get_tree().get_nodes_in_group("vehicle") + get_tree().get_nodes_in_group("combatant") + get_tree().get_nodes_in_group("drifter")
	for n: Node3D in all:
		var at := to_local(n.global_position)
		if at.z < -1.0 or at.z > long or Vector2(at.x, at.y).length() > wide + 0.5:
			continue
		if n is Drifter:
			(n as Drifter).shove(out * (n as Drifter).mass * 20.0 * delta, n.global_position)
			continue
		if n is ForgePlayer and (n as ForgePlayer).ride.on or not PlayScene.mine(n) and not (n is Vehicle and (n as Vehicle).runs_here()):
			continue
		var v: Variant = n.get("velocity")
		if v is Vector3 and (not n is Vehicle or (n as Vehicle).runs_here()):
			n.set("velocity", (v as Vector3) + out * 55.0 * delta)
		if PlayScene.mine(n) and not n is Exoframe or n is Exoframe and PlayScene.mine(n):
			var k := n.get_instance_id()
			if Time.get_ticks_msec() - int(_hurt.get(k, -9999)) > 250:
				_hurt[k] = Time.get_ticks_msec()
				Combat.apply(n, {"amount": float(row.get("damage", 90.0)) * 0.25 / maxf(float(row.get("lasts", 1.6)), 0.3), "point": n.global_position, "dir": out, "kind": "fire", "headshot_ok": false})
