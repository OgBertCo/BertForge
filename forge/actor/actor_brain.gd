class_name ActorBrain
extends Node
## Base class for whatever drives an actor body. Override think().

var body: Node3D
var dives := true                # in water, looking down and swimming means going down (bots say so with crouch)


func think(input: ActorInput, real: float) -> void:
	input.clear()
	input.commit()
