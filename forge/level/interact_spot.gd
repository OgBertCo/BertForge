class_name InteractSpot
extends Area3D
## An E-to-interact spot ("?" cells, or props with an "interact" row): a "look at" line, a
## dialogue, or a life-sim action (sleep, eat, shop:<id>, job_board, save, rest, cutscene:<id>).

signal used(by: Node)

var spot_id := ""
var prompt := "Interact"
var dialogue := ""
var action := ""
var line := ""
var radius := 1.6


func _ready() -> void:
	add_to_group("interactable")
	collision_layer = Layers.INTERACT
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = radius
	cs.shape = sp
	cs.position.y = 1.0
	add_child(cs)


func interact_prompt(actor: Node) -> String:
	return prompt


func interact(actor: Node) -> void:
	used.emit(actor)
	Story.emit_event("interact", {"id": spot_id, "action": action})
	if dialogue != "":
		DialogueRunner.start(dialogue, self)
	elif action != "":
		Life.do_action(action, self)
	elif line != "":
		DialogueRunner.say(prompt, line)
