class_name AmericanoCorpse
extends Node3D
## Keeps a ragdolled Chibi no Americano body's skin on its falling limbs (BERT-FORGE §9.7).

var bodies := {}                   # part -> RigidBody3D
var skeleton: Skeleton3D


func _process(_delta: float) -> void:
	if skeleton == null:
		return
	var inv := skeleton.global_transform.affine_inverse()
	for n: String in bodies:
		var b: RigidBody3D = bodies[n]
		if is_instance_valid(b):
			skeleton.set_bone_pose(skeleton.find_bone(n), inv * b.global_transform)
