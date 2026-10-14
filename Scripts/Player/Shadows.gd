extends Node2D

@export var shadow_opacity: float = 0.35
@export var force_black: bool = true

@onready var player = get_parent().get_parent()

func _ready():
	var canvas = get_tree().get_first_node_in_group("shadow_tilemaps")
	if canvas:
		get_parent().call_deferred("remove_child", self)
		canvas.call_deferred("add_child", self)
			
	if force_black:
		self.modulate = Color(0, 0, 0, shadow_opacity)
	else:
		self.modulate.a = shadow_opacity

func update_shadows(offset, delta: float) -> void:
	var lavas = get_tree().get_nodes_in_group("enemy")
	var j_scale = player.jump_scale if ("jump_scale" in player and player.jump_scale > 0.001) else 1.0
	
	for shadow in get_children():
		var shape_name = shadow.name.replace("Shadow", "")
		var shape_node = player.get_node("PlayerCanvas/ForegroundVisuals").get_node_or_null(shape_name)
		if shape_node and shape_node.visible:
			shadow.visible = true
			shadow.global_rotation = shape_node.global_rotation
			if j_scale > 1.001:
				shadow.global_scale = shape_node.global_scale / j_scale
			else:
				shadow.global_scale = shape_node.global_scale
			
			var base_pos = player.to_global(player.visuals.position)
			if shape_name == "DirectionTriangle":
				base_pos += Vector2(40, 0).rotated(player.visuals.global_rotation) * player.global_scale
			
			var final_pos = base_pos + offset
			var lava_offset = Vector2.ZERO
			for lava in lavas:
				if lava is TileMapLayer and lava.name.begins_with("Lava"):
					var local_pos = lava.to_local(final_pos)
					var map_pos = lava.local_to_map(local_pos)
					if lava.get_cell_source_id(map_pos) != -1:
						lava_offset = Vector2(0, 1)
						break
						
			shadow.global_position = final_pos + lava_offset
		else:
			shadow.visible = false
