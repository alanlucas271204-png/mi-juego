extends Node
## Copia el movimiento de las 12 piezas PS1 a los huesos del modelo de Messi (piel suave).

var parts_root: Node3D
var skeleton: Skeleton3D

func _ready() -> void:
	process_priority = 100  # despues del AnimationPlayer
	_process(0.0)

func _process(_delta: float) -> void:
	for i in skeleton.get_bone_count():
		var part := parts_root.get_node_or_null(NodePath(skeleton.get_bone_name(i))) as Node3D
		if part != null:
			skeleton.set_bone_pose_position(i, part.position)
			skeleton.set_bone_pose_rotation(i, part.quaternion)
