class_name ActorBrain
extends Node
## Base class for whatever drives an actor body. Override think().

var body: Node3D


func think(input: ActorInput, real: float) -> void:
	input.clear()
	input.commit()
