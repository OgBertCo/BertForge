class_name Prop
extends Node3D
## A decor prop from Registry.props: a voxel model (or a Chibi no Americano sculpt by that name) with optional collider, health (breaks into
## voxel chunks), light, and an E-to-interact action (beds, fridges, shop counters, job boards).
## Row keys: name, model, size (m per voxel), collide, solid (grid char blocks paths), hp, metal,
## light {color, energy, range, y}, warm {range, degrees} and fire {lit, y, wide, high, color, range} (OpenFire, §7.15), water (WaterFX), interact {prompt, action, dialogue}, group.

var prop_id := ""
var def := {}
var hp := 0.0
var team := Combat.TEAM_NEUTRAL
var model: Node3D
var _body: StaticBody3D
var _fire: OpenFire
var _sky: Weather


static func create(id: String, overrides := {}) -> Prop:
	var p := Prop.new()
	p.prop_id = id
	p.def = Registry.prop(id)
	for k in ["collide", "destructible", "hp", "interact", "warm", "fire"]:
		if overrides.has(k):
			p.def[k] = overrides[k]
	if overrides.has("lit") and p.def.has("fire"):        # a fire nobody has lit yet
		p.def.fire["lit"] = overrides.lit
	if overrides.has("destructible") and not bool(overrides.destructible):
		p.def["hp"] = 0
	p.name = "Prop_" + id
	return p


static func build_model(def_row: Dictionary) -> Node3D:
	var model_id := str(def_row.get("model", def_row.get("key", "")))
	if AmericanoProp.has(model_id):
		return AmericanoProp.make(model_id)
	var path := Registry.vox("props", model_id)
	if FileAccess.file_exists(path):
		return VoxModel.make(path, float(def_row.get("size", 0.05)))
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var s: Array = def_row.get("box", [1.0, 1.0, 1.0])
	bm.size = Vector3(float(s[0]), float(s[1]), float(s[2]))
	mi.mesh = bm
	mi.position.y = bm.size.y * 0.5
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(def_row.get("color", "#8a8f9a"))
	mi.material_override = m
	return mi


func _ready() -> void:
	add_to_group("prop")
	model = build_model(def)
	model.rotation.y = PI            # vox art faces +z; every placeable faces -z at rot 0 / yaw 0
	add_child(model)
	hp = float(def.get("hp", 0.0))
	if bool(def.get("collide", true)):
		_body = StaticBody3D.new()
		_body.collision_layer = Layers.WORLD if bool(def.get("solid", false)) or bool(def.get("cover", false)) else Layers.WORLD | Layers.SNAG
		_body.collision_mask = 0
		var aabb := _model_aabb()
		if def.has("body"):                       # what's in people's way isn't all of it: a tree's trunk
			var b: Array = def.body
			aabb = AABB(Vector3(-float(b[0]) * 0.5, 0, -float(b[2]) * 0.5), Vector3(float(b[0]), float(b[1]), float(b[2])))
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = aabb.size.max(Vector3(0.1, 0.1, 0.1))
		cs.shape = bs
		cs.position = aabb.get_center()
		_body.add_child(cs)
		add_child(_body)
	if def.has("light"):
		var lt: Dictionary = def.light
		var l := OmniLight3D.new()
		l.light_color = Color(lt.get("color", "#fff0d0"))
		l.light_energy = float(lt.get("energy", 1.5))
		l.omni_range = float(lt.get("range", 6.0))
		l.position.y = float(lt.get("y", 1.0))
		l.shadow_enabled = bool(lt.get("shadow", false))
		add_child(l)
	if def.has("warm"):
		add_to_group("warm")
		set_meta("warm", def.warm)
	if def.has("fire"):
		_fire = OpenFire.make(self, def.fire)
		add_child(_fire)
	if def.has("water"):
		WaterFX.dress(self, def.water)
	if def.has("interact"):
		var it: Dictionary = def.interact
		var spot := InteractSpot.new()
		spot.spot_id = it.get("id", prop_id)
		spot.prompt = it.get("prompt", Lang.later("Use"))
		spot.action = it.get("action", "")
		spot.dialogue = it.get("dialogue", "")
		spot.line = it.get("line", "")
		add_child(spot)


## On a big level: from this far off (metres) it's drawn in coarse blocks, and small things not at all from GONE on.
const COARSE := 55.0
const GONE := 260.0

func seen_from_afar() -> void:
	far_look(model as VoxModel)


static func far_look(m: VoxModel) -> void:
	if m == null or m.mesh == null or m.mesh.get_surface_count() == 0:
		return
	var tall := m.mesh.get_aabb().size.y
	if (m.mesh as ArrayMesh).surface_get_array_index_len(0) < 6000:
		if tall < 1.8:
			m.visibility_range_end = GONE
		return
	m.visibility_range_end = COARSE
	m.visibility_range_end_margin = 2.0
	var far := MeshInstance3D.new()
	far.name = "Far"
	far.mesh = VoxLoader.get_far_mesh(m.vox_path, m.voxel_size, m.custom_origin if m.use_custom_origin else null)
	far.visibility_range_begin = COARSE
	far.visibility_range_begin_margin = 2.0
	if tall < 1.8:
		far.visibility_range_end = GONE
	m.add_child(far)


func _model_aabb() -> AABB:
	if model is MeshInstance3D and (model as MeshInstance3D).mesh:
		return model.transform * (model as MeshInstance3D).mesh.get_aabb()
	return AABB(Vector3(-0.5, 0, -0.5), Vector3(1, 1, 1))


## The weather it stands in, null without any.
func sky() -> Weather:
	if _sky == null:
		_sky = Weather.here(get_tree())
	return _sky


## Somebody lights its fire. (Beds and counters have an InteractSpot of their own.)
func interact(_who: Node) -> void:
	if _fire:
		_fire.set_lit(true)


func save_state() -> Dictionary:
	return {"lit": _fire.lit} if _fire and _fire.lit != (_fire.row.get("lit", true) == true) else {}


func load_state(d: Dictionary) -> void:
	if _fire:
		_fire.set_lit(d.get("lit", _fire.row.get("lit", true)) == true)


## Props with hp are damageable: their static body forwards here through Combat.damageable_of.
## Non-metal props with health burn (§6.11); "flammable": false opts out, true opts in.
func flammable() -> bool:
	if def.has("flammable"):
		return bool(def.flammable)
	return not bool(def.get("metal", false)) and hp > 0.0


func take_damage(info: Dictionary) -> Dictionary:
	var metal := bool(def.get("metal", false))
	var p: Vector3 = info.get("point", global_position)
	if info.get("kind", "") == "fire":
		pass
	elif metal:
		Fx.sparks(self, p, -info.get("dir", Vector3.FORWARD))
	else:
		Fx.dust(self, p, -info.get("dir", Vector3.FORWARD), Color(def.get("color", "#8a7a6a")))
	if hp <= 0.0:
		return {"dealt": 0.0}
	hp -= float(info.get("amount", 0.0))
	if hp <= 0.0:
		net_gone()
		return {"killed": true, "dealt": info.amount}
	return {"dealt": info.amount}


func net_gone() -> void:
	Sfx.play_at("hit_metal" if def.get("metal", false) == true else "impact", global_position, 3.0)
	Fx.burst(self, global_position + Vector3.UP * 0.5, Vector3.UP, Color(def.get("color", "#8a7a6a")), 24, 5.0, 0.12, 0.0, 16.0, 1.0)
	queue_free()
