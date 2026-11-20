extends CanvasLayer

@onready var tilemap = $ShadowTilemap
@export var shadow_opacity: float = 0.35

var generated_shadow_polys: Array[Polygon2D] = []
var current_generation_id: int = 0

var hatch_mat: ShaderMaterial = null

func _get_or_create_hatch_mat() -> ShaderMaterial:
	if hatch_mat == null:
		hatch_mat = ShaderMaterial.new()
		hatch_mat.shader = preload("res://Shaders/hatch_pattern.gdshader")
		hatch_mat.set_shader_parameter("stripe_interval", 2)
		hatch_mat.set_shader_parameter("transparent_bg", true)
	hatch_mat.set_shader_parameter("direction", 2)
	return hatch_mat

func _ready() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if global_node.has_method("register_shadow_tilemap"):
			global_node.register_shadow_tilemap(self)
		if global_node.has_signal("style_changed"):
			global_node.style_changed.connect(_on_style_changed)
		if global_node.has_signal("pixelated_changed"):
			global_node.pixelated_changed.connect(_on_pixelated_changed)
		if global_node.has_signal("hatch_theme_changed"):
			global_node.hatch_theme_changed.connect(_on_hatch_theme_changed)
	call_deferred("generate_lava_shadows")

func _on_pixelated_changed(_is_pix: bool) -> void:
	generate_lava_shadows()

func _on_style_changed(_s: String) -> void:
	generate_lava_shadows()

func set_shader_parameter(param_name: String, value: Variant) -> void:
	if tilemap and tilemap.material:
		tilemap.material.set_shader_parameter(param_name, value)

func generate_lava_shadows() -> void:
	current_generation_id += 1
	var gen_id = current_generation_id

	for p in generated_shadow_polys:
		if is_instance_valid(p):
			p.queue_free()
	generated_shadow_polys.clear()

	var lavas = get_tree().get_nodes_in_group("lava")
	if lavas.is_empty():
		lavas = get_tree().get_nodes_in_group("enemy")
	for lava in lavas:
		if lava is TileMapLayer and lava.name.begins_with("Lava"):
			for c in lava.get_children():
				if c is Polygon2D and c.is_in_group("lava_paper_shadows"):
					c.queue_free()

	if not is_instance_valid(tilemap):
		return

	tilemap.clear()

	var is_paper = false
	var is_pix = true
	var is_hatch = false
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if "current_style" in global_node:
			is_paper = (global_node.current_style == "paper")
		if "pixelated" in global_node:
			is_pix = global_node.pixelated
		if global_node.has_method("is_hatch_theme"):
			is_hatch = global_node.is_hatch_theme()

	var use_vector = is_paper or (not is_pix)
	if use_vector:
		tilemap.modulate.a = 0.0
		tilemap.material = null
		_generate_paper_shadows(gen_id)
	else:
		if is_hatch:
			tilemap.material = _get_or_create_hatch_mat()
			tilemap.modulate = Color(0, 0, 0, 1.0)
		else:
			tilemap.material = null
			tilemap.modulate = Color(0, 0, 0, shadow_opacity)
		_generate_pixel_shadows()

func _generate_paper_shadows(gen_id: int) -> void:
	var lavas = get_tree().get_nodes_in_group("lava")
	if lavas.is_empty():
		lavas = get_tree().get_nodes_in_group("enemy")

	for lava in lavas:
		if lava is TileMapLayer and lava.name.begins_with("Lava"):
			
			if "generate_shadows" in lava and not lava.generate_shadows:
				continue
				
			var loops: Array = []
			if lava.has_method("get_boundary_loops"):
				loops = lava.get_boundary_loops()
			if loops.is_empty() and lava.has_signal("mesh_generated"):
				if lava.get("generated_polygons") == null or lava.generated_polygons.is_empty():
					await lava.mesh_generated
				if gen_id != current_generation_id or not is_inside_tree():
					return
				if is_instance_valid(lava) and lava.has_method("get_boundary_loops"):
					loops = lava.get_boundary_loops()
			if loops.is_empty():
				await get_tree().process_frame
				if gen_id != current_generation_id or not is_inside_tree():
					return
				if is_instance_valid(lava) and lava.has_method("get_boundary_loops"):
					loops = lava.get_boundary_loops()

			if gen_id != current_generation_id or not is_inside_tree():
				return

			for c in lava.get_children():
				if c is Polygon2D and c.is_in_group("lava_paper_shadows"):
					c.queue_free()

			var col_nodes = get_tree().get_nodes_in_group("collision_tilemaps")
			if col_nodes.is_empty():
				var root_node = get_tree().current_scene if get_tree() else null
				if is_instance_valid(root_node):
					for child in root_node.find_children("*", "TileMapLayer", true, false):
						if child != tilemap and child.name.find("Collision") != -1 and child.visible and not child.get("is_invisible"):
							col_nodes.append(child)

			var is_h = (Global and Global.has_method("is_hatch_theme") and Global.is_hatch_theme())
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

				for col in col_nodes:
					if not is_instance_valid(col) or not (col is TileMapLayer) or not col.visible or col.get("is_invisible"):
						continue
					var col_loops: Array = []
					if col.has_method("get_boundary_loops"):
						col_loops = col.get_boundary_loops()
					if col_loops.is_empty() and "generated_polygons" in col:
						for p in col.generated_polygons:
							if is_instance_valid(p) and p.polygon.size() >= 3:
								col_loops.append(p.polygon)
					for cl_data in col_loops:
						var cl: PackedVector2Array = cl_data
						if cl.size() < 3 or Geometry2D.is_polygon_clockwise(cl):
							continue
						var cl_in_lava = PackedVector2Array()
						for pt in cl:
							cl_in_lava.append(lava.to_local(col.to_global(pt)))
						var next_bands: Array[PackedVector2Array] = []
						for band in shadow_bands:
							var diff = Geometry2D.clip_polygons(band, cl_in_lava)
							for d in diff:
								if d.size() >= 3:
									next_bands.append(d)
						shadow_bands = next_bands

				for band in shadow_bands:
					if band.size() >= 3:
						var shadow_poly = Polygon2D.new()
						shadow_poly.add_to_group("lava_paper_shadows")
						shadow_poly.polygon = band
						if is_h:
							shadow_poly.material = _get_or_create_hatch_mat()
							shadow_poly.color = Color.BLACK
						else:
							shadow_poly.material = null
							shadow_poly.color = Color(0, 0, 0, shadow_opacity)
						shadow_poly.z_index = 1
						lava.add_child(shadow_poly)
						generated_shadow_polys.append(shadow_poly)

func _generate_pixel_shadows() -> void:
	var lavas = get_tree().get_nodes_in_group("lava")
	if lavas.is_empty():
		lavas = get_tree().get_nodes_in_group("enemy")

	tilemap.clear()

	var col_tilemaps: Array[TileMapLayer] = []
	for node in get_tree().get_nodes_in_group("collision_tilemaps"):
		if node is TileMapLayer and node.visible and not node.get("is_invisible"):
			col_tilemaps.append(node)
	if col_tilemaps.is_empty():
		var root_node = get_tree().current_scene if get_tree() else null
		if is_instance_valid(root_node):
			for child in root_node.find_children("*", "TileMapLayer", true, false):
				if child != tilemap and child.name.find("Collision") != -1 and child.visible and not child.get("is_invisible"):
					col_tilemaps.append(child)

	var shift_offsets: Array[Vector2i] = []
	shift_offsets.append(Vector2i(1, 1))
	shift_offsets.append(Vector2i(2, 2))
	shift_offsets.append(Vector2i(3, 3))

	for lava in lavas:
		if lava is TileMapLayer and lava.name.begins_with("Lava"):
			
			if "generate_shadows" in lava and not lava.generate_shadows:
				continue
			
			var map_offset = tilemap.local_to_map(tilemap.to_local(lava.to_global(lava.map_to_local(Vector2i.ZERO))))
			var used_cells = lava.get_used_cells()

			for cell in used_cells:
				var cell_global_pos = lava.to_global(lava.map_to_local(cell))
				var is_under_wall = false
				for col in col_tilemaps:
					var col_c = col.local_to_map(col.to_local(cell_global_pos))
					if col.get_cell_source_id(col_c) != -1:
						is_under_wall = true
						break
				if is_under_wall:
					continue

				var is_in_shadow = false
				for offset in shift_offsets:
					var check_ground_cell = cell - offset
					if lava.get_cell_source_id(check_ground_cell) == -1:
						is_in_shadow = true
						break

				if is_in_shadow:
					var target_cell = cell + map_offset
					var target_global = tilemap.to_global(tilemap.map_to_local(target_cell))
					var target_on_wall = false
					for col in col_tilemaps:
						var col_c = col.local_to_map(col.to_local(target_global))
						if col.get_cell_source_id(col_c) != -1:
							target_on_wall = true
							break
					if not target_on_wall:
						tilemap.set_cell(target_cell, 2, Vector2i(0, 0))

func _on_hatch_theme_changed(_is_hatch: bool) -> void:
	_update_shadow_appearance()


func _update_shadow_appearance() -> void:
	if not is_instance_valid(tilemap):
		return

	var is_paper := Global.current_style == "paper"
	var is_pix: bool = Global.pixelated
	var is_hatch: bool = Global.is_hatch_theme()

	var use_vector := is_paper or not is_pix

	if use_vector:
		tilemap.modulate.a = 0.0
		tilemap.material = null

		for p in generated_shadow_polys:
			if not is_instance_valid(p):
				continue

			if is_hatch:
				p.material = _get_or_create_hatch_mat()
				p.color = Color.BLACK
			else:
				p.material = null
				p.color = Color(0, 0, 0, shadow_opacity)

	else:
		if is_hatch:
			tilemap.material = _get_or_create_hatch_mat()
			tilemap.modulate = Color(0, 0, 0, 1.0)
		else:
			tilemap.material = null
			tilemap.modulate = Color(0, 0, 0, shadow_opacity)
