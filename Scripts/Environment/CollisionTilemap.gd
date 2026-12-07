@tool
class_name CollisionTilemap extends PaperTilemap

@export var shadow_offset: Vector2 = Vector2(3, 3)
@export var shadow_opacity: float = 0.35
@export var cast_shadow: bool = true
@export var is_invisible: bool = false

var shadow_tilemap: TileMapLayer = null
var shadow_polygons: Array[Polygon2D] = []

func _ready() -> void:
	if not Engine.is_editor_hint():
		if z_index == 0:
			z_index = 5
		if is_invisible:
			visible = false
			if tile_set:
				tile_set.set_physics_layer_collision_layer(0, 16)
		else:
			add_to_group("collision_tilemaps")
			super._ready()
			var global_node = get_node_or_null("/root/Global")
			if is_instance_valid(global_node):
				if global_node.has_signal("hatch_theme_changed"):
					global_node.hatch_theme_changed.connect(_update_shadow_visibilities)
			if cast_shadow:
				mesh_generated.connect(func():
					if cast_shadow and shadow_polygons.is_empty():
						_create_paper_shadows()
				)
				call_deferred("_create_shadow")
				call_deferred("_create_paper_shadows")

var hatch_mat: ShaderMaterial = null

func _get_or_create_hatch_mat() -> ShaderMaterial:
	if hatch_mat == null:
		hatch_mat = ShaderMaterial.new()
		hatch_mat.shader = preload("res://Shaders/hatch_pattern.gdshader")
		hatch_mat.set_shader_parameter("stripe_interval", 2)
		hatch_mat.set_shader_parameter("transparent_bg", true)
	hatch_mat.set_shader_parameter("direction", 2)
	return hatch_mat

func _on_pixelated_changed(is_pix: bool) -> void:
	super._on_pixelated_changed(is_pix)
	_update_shadow_visibilities()

var paper_shadow_gen_id: int = 0

func _on_style_changed(new_style: String) -> void:
	super._on_style_changed(new_style)
	var is_paper = (new_style == "paper")
	var is_pix = true
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "pixelated" in global_node:
		is_pix = global_node.pixelated
	if (is_paper or not is_pix) and shadow_polygons.is_empty() and cast_shadow:
		_create_paper_shadows()
	_update_shadow_visibilities()

func _update_shadow_visibilities(_arg = null) -> void:
	var global_node = get_node_or_null("/root/Global")
	var is_paper = false
	var is_pix = true
	var is_hatch = false
	if is_instance_valid(global_node):
		if "current_style" in global_node:
			is_paper = (global_node.current_style == "paper")
		if "pixelated" in global_node:
			is_pix = global_node.pixelated
		if global_node.has_method("is_hatch_theme"):
			is_hatch = global_node.is_hatch_theme()

	var use_vector_mesh = is_paper or (not is_pix)
	if is_instance_valid(shadow_tilemap):
		shadow_tilemap.visible = (not use_vector_mesh) and visible and is_visible_in_tree()
		if is_hatch:
			shadow_tilemap.material = _get_or_create_hatch_mat()
			shadow_tilemap.modulate = Color(0, 0, 0, 1.0)
		else:
			shadow_tilemap.material = null
			shadow_tilemap.modulate = Color(0, 0, 0, shadow_opacity)
	for s in shadow_polygons:
		if is_instance_valid(s):
			s.visible = use_vector_mesh and visible and is_visible_in_tree()
			if is_hatch:
				s.material = _get_or_create_hatch_mat()
				s.color = Color.BLACK
				s.modulate = Color(1, 1, 1, 1.0)
			else:
				s.material = null
				s.color = Color(0, 0, 0, shadow_opacity)
				s.modulate = Color(1, 1, 1, 1.0)

func _create_shadow() -> void:
	if shadow_tilemap or not is_inside_tree() or not cast_shadow or is_invisible:
		return
		
	shadow_tilemap = TileMapLayer.new()
	shadow_tilemap.tile_set = tile_set
	shadow_tilemap.collision_enabled = false
	shadow_tilemap.modulate = Color(0, 0, 0, shadow_opacity)

	var shift_steps = int(round(max(abs(shadow_offset.x), abs(shadow_offset.y))))
	var sign_x = int(sign(shadow_offset.x))
	var sign_y = int(sign(shadow_offset.y))
	if shift_steps <= 0:
		shift_steps = 3
		sign_x = 1
		sign_y = 1
	var shift_offsets: Array[Vector2i] = []
	for step in range(1, shift_steps + 1):
		shift_offsets.append(Vector2i(step * sign_x, step * sign_y))

	var used = get_used_cells()
	for cell in used:
		for offset in shift_offsets:
			var target_cell = cell + offset
			if get_cell_source_id(target_cell) == -1:
				shadow_tilemap.set_cell(target_cell, 2, Vector2i(0, 0))

	var canvas = get_tree().get_first_node_in_group("shadow_tilemaps")
	if is_instance_valid(canvas):
		shadow_tilemap.global_position = global_position
		shadow_tilemap.global_rotation = global_rotation
		shadow_tilemap.global_scale = global_scale
		canvas.add_child(shadow_tilemap)
	else:
		shadow_tilemap.z_index = -1
		shadow_tilemap.show_behind_parent = true
		shadow_tilemap.position = Vector2.ZERO
		add_child(shadow_tilemap)
	
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_style" in global_node:
		_update_shadow_visibilities(global_node.current_style)

func _create_paper_shadows() -> void:
	if not is_inside_tree() or not cast_shadow or is_invisible:
		return

	paper_shadow_gen_id += 1
	var gen_id = paper_shadow_gen_id

	for s in shadow_polygons:
		if is_instance_valid(s):
			s.queue_free()
	shadow_polygons.clear()

	if generated_polygons.is_empty():
		if has_signal("mesh_generated"):
			await mesh_generated
		else:
			await get_tree().process_frame
		if gen_id != paper_shadow_gen_id or not is_inside_tree():
			return

	for poly in generated_polygons:
		if is_instance_valid(poly):
			var shadow = Polygon2D.new()
			shadow.polygon = poly.polygon
			shadow.color = Color(0, 0, 0, shadow_opacity)
			shadow.z_index = -1
			shadow.show_behind_parent = true
			shadow.position = poly.position + shadow_offset
			add_child(shadow)
			shadow_polygons.append(shadow)

	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_style" in global_node:
		_update_shadow_visibilities(global_node.current_style)

func _process(_delta: float) -> void:
	if Engine.is_editor_hint(): return
	
	var global_node = Global
	var is_paper = false
	var is_pix = true
	if is_instance_valid(global_node):
		is_paper = (global_node.current_style == "paper")
		is_pix = global_node.pixelated

	var vis_tree = visible and is_visible_in_tree()
	var use_vector_mesh = is_paper or (not is_pix)
	if is_instance_valid(shadow_tilemap):
		var want_tm_vis = (not use_vector_mesh) and vis_tree
		if shadow_tilemap.visible != want_tm_vis:
			shadow_tilemap.visible = want_tm_vis
		if want_tm_vis:
			if shadow_tilemap.get_parent() != self:
				if shadow_tilemap.global_position != global_position:
					shadow_tilemap.global_position = global_position
				if shadow_tilemap.global_rotation != global_rotation:
					shadow_tilemap.global_rotation = global_rotation
				if shadow_tilemap.global_scale != global_scale:
					shadow_tilemap.global_scale = global_scale
			elif shadow_tilemap.position != Vector2.ZERO:
				shadow_tilemap.position = Vector2.ZERO

	var want_poly_vis = use_vector_mesh and vis_tree
	for shadow in shadow_polygons:
		if is_instance_valid(shadow) and shadow.visible != want_poly_vis:
			shadow.visible = want_poly_vis

func _exit_tree() -> void:
	if is_instance_valid(shadow_tilemap):
		shadow_tilemap.queue_free()
	for shadow in shadow_polygons:
		if is_instance_valid(shadow):
			shadow.queue_free()
	shadow_polygons.clear()
