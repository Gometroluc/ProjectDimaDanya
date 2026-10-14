extends CanvasLayer

@onready var tilemap = $ShadowTilemap

var generated_shadow_polys: Array[Polygon2D] = []

func _ready() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if global_node.has_method("register_shadow_tilemap"):
			global_node.register_shadow_tilemap(self)
		if global_node.has_signal("style_changed"):
			global_node.style_changed.connect(_on_style_changed)
	call_deferred("generate_lava_shadows")

func _on_style_changed(_s: String) -> void:
	generate_lava_shadows()

func set_shader_parameter(param_name: String, value: Variant) -> void:
	if tilemap and tilemap.material:
		tilemap.material.set_shader_parameter(param_name, value)

func generate_lava_shadows() -> void:
	for p in generated_shadow_polys:
		if is_instance_valid(p):
			p.queue_free()
	generated_shadow_polys.clear()

	if not is_instance_valid(tilemap):
		return

	tilemap.clear()

	var is_paper = false
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_style" in global_node:
		is_paper = (global_node.current_style == "paper")

	if is_paper:
		tilemap.modulate.a = 0.0
		_generate_paper_shadows()
	else:
		tilemap.modulate.a = 0.35
		_generate_pixel_shadows()

func _generate_paper_shadows() -> void:
	var lavas = get_tree().get_nodes_in_group("lava")
	if lavas.is_empty():
		lavas = get_tree().get_nodes_in_group("enemy")

	for lava in lavas:
		if lava is TileMapLayer and lava.name.begins_with("Lava"):
			var loops: Array = []
			if lava.has_method("get_boundary_loops"):
				loops = lava.get_boundary_loops()
			if loops.is_empty() and lava.has_signal("mesh_generated"):
				if lava.get("generated_polygons") == null or lava.generated_polygons.is_empty():
					await lava.mesh_generated
				if is_instance_valid(lava) and lava.has_method("get_boundary_loops"):
					loops = lava.get_boundary_loops()
			if loops.is_empty():
				await get_tree().process_frame
				if is_instance_valid(lava) and lava.has_method("get_boundary_loops"):
					loops = lava.get_boundary_loops()

			var shadow_offset = Vector2(2.5, 2.5)
			for loop_data in loops:
				var l: PackedVector2Array = loop_data
				var is_hole = Geometry2D.is_polygon_clockwise(l)
				var shifted = PackedVector2Array()
				for pt in l:
					shifted.append(pt + shadow_offset)
				var shadow_bands: Array[PackedVector2Array] = []
				if is_hole:
					shadow_bands = Geometry2D.clip_polygons(shifted, l)
				else:
					shadow_bands = Geometry2D.clip_polygons(l, shifted)
				for band in shadow_bands:
					if band.size() >= 3:
						var shadow_poly = Polygon2D.new()
						shadow_poly.polygon = band
						shadow_poly.color = Color(0, 0, 0, 0.35)
						shadow_poly.z_index = 1
						lava.add_child(shadow_poly)
						generated_shadow_polys.append(shadow_poly)

func _generate_pixel_shadows() -> void:
	var lavas = get_tree().get_nodes_in_group("lava")
	if lavas.is_empty():
		lavas = get_tree().get_nodes_in_group("enemy")

	tilemap.clear()

	for lava in lavas:
		if lava is TileMapLayer and lava.name.begins_with("Lava"):
			var used_cells = lava.get_used_cells()
			var shift_offsets: Array[Vector2i] = [
				Vector2i(1, 1),
				Vector2i(2, 2),
				Vector2i(3, 3)
			]

			for cell in used_cells:
				var is_in_shadow = false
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
