class_name CutsceneStandIn
extends Node3D
## Somebody a cutscene brings on for itself: a body with no brain, health or collision, built from
## an NPC, a playable character, an enemy, or a bare model in one of the vox folders.

var body_model: VoxelCharacter
var row := {}


## o: {"npc": id} | {"character": id} | {"enemy": id} | {"model": name, "kind": "characters", "rig": ""}
static func create(o: Dictionary) -> CutsceneStandIn:
	var kind := "characters"
	var model := ""
	var r := {}
	if o.has("npc"):
		r = Registry.npc(str(o.npc))
		model = r.get("model", "")
		kind = r.get("vox_kind", "characters")
	elif o.has("character"):
		r = Registry.character(str(o.character))
		model = r.get("body", str(o.character))
	elif o.has("enemy"):
		r = Registry.enemy(str(o.enemy))
		model = r.get("model", str(o.enemy))
		kind = r.get("vox_kind", "enemies")
	elif o.has("model"):
		model = str(o.model)
		kind = str(o.get("kind", "characters"))
		r = {"name": o.get("name", model.capitalize()), "rig": o.get("rig", "")}
	if model == "":
		return null
	var body := BodyUtil.make_body(kind, model, r.get("rig", ""))
	if body == null:
		return null
	var n := CutsceneStandIn.new()
	n.row = r
	if o.has("name"):
		n.row["name"] = o.name
	n.body_model = body
	body.rotation.y = PI
	body.scale = Vector3.ONE * float(r.get("scale", 1.0))
	n.add_child(body)
	if r.has("tint"):
		body.call_deferred("set_tint", Color(r.tint))
	if o.has("enemy"):
		var w := Registry.weapon(r.get("weapon", ""))
		if not w.is_empty() and w.get("type", "") != "melee":
			var holder := Node3D.new()
			holder.add_child(BodyUtil.weapon_model(w, 0.012))
			body.call_deferred("attach", "hand_r", holder)
	return n


static func known(o: Dictionary) -> bool:
	if o.has("npc"):
		return Registry.npcs.has(str(o.npc))
	if o.has("character"):
		return Registry.characters.has(str(o.character))
	if o.has("enemy"):
		return Registry.enemies.has(str(o.enemy))
	return o.has("model")


func speaker_name() -> String:
	return row.get("name", "")


func speaker_color() -> Color:
	return Color(row.get("color", "#e8ecf4"))
