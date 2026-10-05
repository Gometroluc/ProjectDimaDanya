extends Node2D

func update_shadows(offset, delta: float) -> void:
	for shadow in get_children():
		var shape_name = shadow.name.replace("Shadow", "")
		var shape_node = get_parent().get_node_or_null(shape_name)
		if shape_node:
			shadow.global_position = shape_node.global_position + offset
