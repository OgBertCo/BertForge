class_name ObjectiveBase
extends RefCounted
## One mission objective. The MissionDirector runs objectives in stages: every objective with the
## same "stage" runs together, and the next stage starts when all required ones are done.
## Def keys (level sidecar "objectives"): type, id, text, stage, optional, plus per-type keys.
##
## For any type: "after": "<id>" (it starts once that one is done, though they're of the same stage).
## In a game of waves (§7.14) the others of its stage are goals. Nobody has to do them, and they can also have
##   "wave": n        starts when that wave comes (with "after": and not before that)
##   "within": n      waves to do it in, then it's gone        "again": n   and back so many waves after it's done or gone
##   "pay": n         points for each player                   "boon": id   a power-up for everybody (WaveBoons)
##   "ends": true     when it's done the game is over, and won: the way out

var director: MissionDirector
var def := {}
var id := ""
var text := ""
var stage := 0
var optional := false
var active := false
var done := false
var failed := false
var at_end := false              # runs from start to finish, and counts as done when the mission is over
var is_goal := false                # something to do in a game of waves: nobody has to
var due_wave := -1                    # the wave a goal has to be done by, -1: whenever


func setup(d: MissionDirector, row: Dictionary, index: int) -> void:
	director = d
	def = row
	id = row.get("id", "obj_%d" % index)
	text = row.get("text", "")
	stage = int(row.get("stage", index if not row.has("stage") and d.sequential else 0))
	optional = bool(row.get("optional", false))
	if text == "":
		text = default_text()


func default_text() -> String:
	return def.get("type", "objective").capitalize()


func start() -> void:
	active = true
	_start()


func _start() -> void:
	pass


func tick(real: float) -> void:
	pass


## Extra line for the HUD (counters, timers).
func progress_text() -> String:
	return text


## A line for the results, once the mission is won.
func result() -> String:
	return ""


func complete() -> void:
	if done or failed:
		return
	done = true
	active = false
	director.on_objective_done(self)


func fail(reason := "") -> void:
	if done or failed:
		return
	failed = true
	active = false
	director.on_objective_failed(self, reason)


## Where it has to be done, for the map and the bearings (Wayfinder): [{pos, node}], node if there is one.
## Nothing: nobody can say, unless the sidecar does ("at", "area").
func spots() -> Array:
	return []


## spots() for a list of nodes.
static func at_nodes(nodes: Array) -> Array:
	return nodes.filter(func(n: Variant) -> bool: return is_instance_valid(n)).map(func(n: Node3D) -> Dictionary: return {"pos": n.global_position, "node": n})


## What a checkpoint has to remember beyond done / not done: counters and clocks. load_state() is called
## straight after start().
func save_state() -> Dictionary:
	return {}


func load_state(_d: Dictionary) -> void:
	pass


func level() -> GridLevel:
	return director.level


func tree() -> SceneTree:
	return director.get_tree()


## Nodes in a group, optionally filtered by their "tag".
func tagged(group: String) -> Array:
	var t: String = def.get("tag", "")
	return tree().get_nodes_in_group(group).filter(func(n: Node) -> bool: return t == "" or str(n.get("tag")) == t)
