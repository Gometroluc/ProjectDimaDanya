extends Node2D

@export var shadow_opacity: float = 0.25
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
	var lava_offset = Vector2.ZERO
	var lavas = get_tree().get_nodes_in_group("enemy")
	
	for shadow in get_children():
		var shape_name = shadow.name.replace("Shadow", "")
		var shape_node = player.get_node("PlayerCanvas/ForegroundVisuals").get_node_or_null(shape_name)
		if shape_node:
			var base_transform = shape_node.global_transform
			if "jump_scale" in player and abs(player.jump_scale - 1.0) > 0.001:
				var rel_pos = base_transform.origin - player.global_position
				rel_pos /= player.jump_scale
				base_transform.origin = player.global_position + rel_pos
				base_transform.x /= player.jump_scale
				base_transform.y /= player.jump_scale
			
			shadow.global_transform = base_transform
			var final_pos = shadow.global_position + offset
			
			lava_offset = Vector2.ZERO
			for lava in lavas:
				if lava is TileMapLayer and lava.name.begins_with("Lava"):
					var local_pos = lava.to_local(final_pos)
					var map_pos = lava.local_to_map(local_pos)
					if lava.get_cell_source_id(map_pos) != -1:
						lava_offset = Vector2(0, 1)
						break
						
			shadow.global_position = final_pos + lava_offset
