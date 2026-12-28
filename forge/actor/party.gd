class_name Party
extends Node
## Who has come along on a mission (BERT-FORGE §7.11): brings them in, passes on what the player tells them,
## and remembers them for the checkpoint. A mission's companions are, in this order:
##   Game.params "companions": [ids]
##   "companions" in the level's sidecar: [ids] (false: nobody may come)
##   in the story, whoever has joined the player (Life.party)
## A list in the list is a choice: [["mox", "ida"]] is Mox, or Ida for somebody playing Mox.
## Anyone can join on the way: dialogue action ["join", id], or an NPC cell with "companion": id.

static var current: Party

signal joined(c: Companion)

const HOLD := 0.35               # seconds on the command key that mean "come back" instead of "go there"

var level: GridLevel
var leader: ForgePlayer
var members: Array[Companion] = []
var _held := 0.0


func _exit_tree() -> void:
	if current == self:
		current = null


func setup(lv: GridLevel, p: ForgePlayer) -> void:
	current = self
	level = lv
	leader = p


static func ids_for(params: Dictionary, meta: Dictionary, who: String) -> Array:
	var list: Array = []
	if params.has("companions"):
		list = params.companions
	elif meta.get("companions") is bool:
		return []
	else:
		list = (meta.get("companions", []) as Array).duplicate()
		if params.get("story", false) == true:
			list.append_array(Life.party)
	var out := []
	for e: Variant in list:
		for id: String in (e if e is Array else [e]):
			if not Registry.companion(id).is_empty() and character_of(id) != who:
				if not out.has(id):
					out.append(id)
				break
	return out


static func character_of(id: String) -> String:
	return str(Registry.companion(id).get("character", id))


func find(id: String) -> Companion:
	for c in members:
		if c.id == id:
			return c
	return null


## Brings somebody in, at `at` or next to the player.
func join(id: String, at := Vector3.INF, face := 0.0, quietly := false) -> Companion:
	if find(id) != null or Registry.companion(id).is_empty() or character_of(id) == leader.char_id:
		return find(id)
	var c := Companion.create(id)
	c.leader = leader
	members.append(c)
	c.position = (at if at != Vector3.INF else CompanionBrain.beside(level, leader, 1.8 + members.size() * 0.5)) + Vector3.UP * 0.05
	c.rotation.y = face if at != Vector3.INF else leader.rotation.y
	leader.get_parent().add_child(c)
	c.level = level
	joined.emit(c)
	if not quietly:
		c.say("join", true)
	Story.emit_event("companion_joined", {"id": id})
	return c


func leave(id: String) -> void:
	var c := find(id)
	if c:
		c.say("leave", true)
		members.erase(c)
		c.queue_free()


## Somebody joins or leaves for good, wherever that is: in the story they come on the next jobs too, in a
## mission they start (or stop) following at once, and their NPC makes way for them.
static func recruit(id: String) -> void:
	if Progress.in_story and not Life.party.has(id):
		if Life.party.size() >= Registry.companion_max:
			HUD.toast(Lang.n("%d can come along at a time", "%d can come along at a time", Registry.companion_max), UiKit.WARN)
			return
		Life.party.append(id)
	if current == null:
		HUD.toast(Lang.t("%s will come along", name_of(id)), UiKit.OK)
		return
	var npc: ForgeNPC = null
	for n: ForgeNPC in current.get_tree().get_nodes_in_group("npc"):
		if n.companion == id:
			npc = n
	if npc:
		current.join(id, npc.global_position, npc.rotation.y)
		npc.queue_free()
	else:
		current.join(id)


static func dismiss(id: String) -> void:
	Life.party.erase(id)
	if current:
		current.leave(id)
	else:
		HUD.toast(Lang.t("%s stays here", name_of(id)), UiKit.TEXT)


static func has(id: String) -> bool:
	return current.find(id) != null if current else Life.party.has(id)


static func name_of(id: String) -> String:
	var r := Registry.companion(id)
	return str(r.get("name", Registry.character(str(r.get("character", id))).get("name", id)))


# ------------------------------------------------------------------ orders

func _physics_process(delta: float) -> void:
	if members.is_empty() or not is_instance_valid(leader) or leader.dead:
		return
	if leader.input.is_held("command"):
		if _held >= 0.0:
			_held += delta
		if _held > HOLD:
			_held = -1.0
			call_back()
	elif leader.input.just_released("command"):
		if _held >= 0.0:
			point(leader.aim_transform())
		_held = 0.0


## "Get them" if somebody is there, "over there" if not.
func point(aim: Transform3D) -> void:
	var up := members.filter(func(c: Companion) -> bool: return not c.dead)
	if up.is_empty():
		return
	var dir := -aim.basis.z
	var hit := Combat.ray(leader.get_world_3d().direct_space_state, aim.origin, aim.origin + dir * 60.0, [leader] + Combat.friends(leader))
	var who: Node3D = _pointed_at(aim.origin, dir, 60.0 if hit.is_empty() else (hit.position as Vector3).distance_to(aim.origin))
	if who:
		for c: Companion in up:
			(c.brain as CompanionBrain).ordered = who
			c.waiting = false
		_say(up, "fight")
		Fx.ring(leader, who.global_position, 1.2, UiKit.OK)
	elif not hit.is_empty():
		var at := level.nearest_floor(hit.position) if (hit.normal as Vector3).y < 0.6 else hit.position as Vector3
		for i in up.size():
			(up[i].brain as CompanionBrain).ordered = null
			up[i].stay(at + Vector3((i - (up.size() - 1) * 0.5) * 1.2, 0, 0))
		_say(up, "go")
		Fx.ring(leader, at, 1.0, UiKit.OK)
	Sfx.play("ui_click", -4.0)


func call_back() -> void:
	for c in members:
		c.come(true)
	_say(members, "come")
	Sfx.play("ui_click", -4.0)


func _say(list: Array, what: String) -> void:
	if not list.is_empty():
		(list.pick_random() as Companion).say(what, true)


## The enemy closest to where the player is looking, within a few degrees and not behind a wall.
func _pointed_at(from: Vector3, dir: Vector3, reach: float) -> Node3D:
	var best: Node3D = null
	var bs := 0.996
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		if not e.is_alive():
			continue
		var to := e.aim_point() - from
		var s := dir.dot(to.normalized())
		if s > bs and to.length() < reach + 2.0:
			bs = s
			best = e
	return best


# ------------------------------------------------------------------ checkpoints

func save_state() -> Array:
	return members.map(func(c: Companion) -> Dictionary: return c.save_state())


func load_state(list: Array) -> void:
	for d: Dictionary in list:
		var c := join(str(d.id), d.pos, float(d.yaw), true)
		if c:
			c.load_state(d)
