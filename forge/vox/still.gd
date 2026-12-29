class_name Still
extends RefCounted
## Things that only stand there (BERT-FORGE §9.9). A shader with `instance uniform`s (flash, tint, fade) gets a place in a
## buffer for each thing drawn with it, whether it ever flashes or not, and there are only so many places: a map with
## thousands of trees runs out, and what comes after that is drawn wrong. Scenery is drawn with a twin of its material
## where those values are fixed at what they begin with, and needs no place at all.

static var _shaders := {}          # shader -> its twin
static var _materials := {}        # [material, shader] -> its twin


## `root` and everything in it. set_instance_shader_parameter() does nothing to them any more, until wake().
static func make(root: Node) -> void:
	for g in _in(root):
		var m := _of(g)
		if m is ShaderMaterial and not m.has_meta("wakes"):
			var t := material(m)
			if t != m:
				g.material_override = t


## The other way round, for something that is going to flash, fade or change colour after all.
static func wake(root: Node) -> void:
	for g in _in(root):
		if g.material_override and g.material_override.has_meta("wakes"):
			g.material_override = g.material_override.get_meta("wakes")


## Has it got a place in the buffer? What the tests count.
static func has_place(g: GeometryInstance3D) -> bool:
	var m := _of(g)
	while m:
		if m is ShaderMaterial and (m as ShaderMaterial).shader and twin((m as ShaderMaterial).shader) != (m as ShaderMaterial).shader:
			return true
		m = m.next_pass
	return false


## The same material with nothing of its own for each thing drawn; itself if there is nothing like that in it.
static func material(m: ShaderMaterial) -> ShaderMaterial:
	if m.shader == null:
		return m
	var key := [m, m.shader]           # the levels' look puts another shader into the same material (AmericanoLook)
	if not _materials.has(key):
		var next: Material = material(m.next_pass) if m.next_pass is ShaderMaterial else m.next_pass
		var t := m
		if twin(m.shader) != m.shader or next != m.next_pass:
			t = m.duplicate()
			t.shader = twin(m.shader)
			t.next_pass = next
			t.set_meta("wakes", m)
		_materials[key] = t
	return _materials[key]


static func twin(s: Shader) -> Shader:
	if not _shaders.has(s):
		var fixed := _fixed(s.code)
		var t := s
		if fixed != s.code:
			t = Shader.new()
			t.code = fixed
		_shaders[s] = t
	return _shaders[s]


## `instance uniform float fade = 0.0;` becomes `const float fade = 0.0;`, hints and all.
static func _fixed(code: String) -> String:
	var r := RegEx.create_from_string("(?m)^[ \\t]*instance[ \\t]+uniform[ \\t]+(?:lowp[ \\t]+|mediump[ \\t]+|highp[ \\t]+)?(\\w+)[ \\t]+(\\w+)[^;=]*(?:=[ \\t]*([^;]+))?;")
	var out := ""
	var at := 0
	for hit in r.search_all(code):
		var begins := hit.get_string(3)
		out += code.substr(at, hit.get_start() - at) + "const %s %s = %s;" % [hit.get_string(1), hit.get_string(2), begins if begins != "" else hit.get_string(1) + "(0.0)"]
		at = hit.get_end()
	return out + code.substr(at)


static func _in(root: Node) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	if root is GeometryInstance3D:
		out.append(root)
	for g: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		out.append(g)
	return out


## What it's drawn with, if that's one material: models here have one.
static func _of(g: GeometryInstance3D) -> Material:
	if g.material_override or not g is MeshInstance3D:
		return g.material_override
	var mesh := (g as MeshInstance3D).mesh
	return (g as MeshInstance3D).get_active_material(0) if mesh and mesh.get_surface_count() == 1 else null


static func clear_cache() -> void:
	_shaders.clear()
	_materials.clear()
