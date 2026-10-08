extends CanvasLayer

@onready var tilemap = $ShadowTilemap

func _ready() -> void:
	if tilemap:
		tilemap.modulate.a = 0.25
	if Global.has_method("register_shadow_tilemap"):
		Global.register_shadow_tilemap(self)
	call_deferred("generate_lava_shadows")

func set_shader_parameter(param_name: String, value: Variant) -> void:
	if tilemap and tilemap.material:
		tilemap.material.set_shader_parameter(param_name, value)

func generate_lava_shadows() -> void:
	if not is_instance_valid(tilemap):
		return
		
	var lavas = get_tree().get_nodes_in_group("lava")
	if lavas.is_empty():
		lavas = get_tree().get_nodes_in_group("enemy")
		
	tilemap.clear()
		
	for lava in lavas:
		if lava is TileMapLayer and lava.name.begins_with("Lava"):
			var used_cells = lava.get_used_cells()
			
			# Exact diagonal shift vectors along the shadow direction (down and right)
			var shift_offsets: Array[Vector2i] = [
				Vector2i(1, 1),
				Vector2i(2, 2),
				Vector2i(3, 3)
			]
			
			for cell in used_cells:
				var is_in_shadow = false
				# A lava cell receives shadow if shifting back (-offset) lands on ground (empty in lava)
				for offset in shift_offsets:
					var check_ground_cell = cell - offset
					if lava.get_cell_source_id(check_ground_cell) == -1:
						is_in_shadow = true
						break
				
				if is_in_shadow:
					var local_pos = lava.map_to_local(cell)
					var global_pos = lava.to_global(local_pos)
					var shadow_cell = tilemap.local_to_map(tilemap.to_local(global_pos))
					tilemap.set_cell(shadow_cell, 2, Vector2i(0, 0))
