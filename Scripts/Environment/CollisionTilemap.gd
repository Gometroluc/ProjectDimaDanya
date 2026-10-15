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
		if is_invisible:
			visible = false
			if tile_set:
				tile_set.set_physics_layer_collision_layer(0, 16)
		else:
			super._ready()
			var global_node = get_node_or_null("/root/Global")
			if is_instance_valid(global_node):
				if global_node.has_signal("hatch_theme_changed"):
					global_node.hatch_theme_changed.connect(_update_shadow_visibilities)
			if cast_shadow:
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

func _on_style_changed(new_style: String) -> void:
	super._on_style_changed(new_style)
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
				s.modulate = Color(0, 0, 0, 1.0)
			else:
				s.material = null
				s.color = Color(0, 0, 0, shadow_opacity)
				s.modulate = Color(1, 1, 1, 1.0)

func _create_shadow() -> void:
	if shadow_tilemap or not is_inside_tree() or not cast_shadow or is_invisible:
		return
		
	var canvas = get_tree().get_first_node_in_group("shadow_tilemaps")
	if not canvas:
		return
		
	shadow_tilemap = TileMapLayer.new()
	shadow_tilemap.tile_set = tile_set
	shadow_tilemap.tile_map_data = tile_map_data
	shadow_tilemap.collision_enabled = false
	shadow_tilemap.modulate = Color(0, 0, 0, shadow_opacity)
	shadow_tilemap.z_index = -1
	shadow_tilemap.global_position = global_position + shadow_offset
	
	canvas.add_child(shadow_tilemap)
	
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_style" in global_node:
		_update_shadow_visibilities(global_node.current_style)

func _create_paper_shadows() -> void:
	if not is_inside_tree() or not cast_shadow or is_invisible:
		return

	var canvas = get_tree().get_first_node_in_group("shadow_tilemaps")
	if not canvas:
		return

	if generated_polygons.is_empty():
		await get_tree().process_frame
		if generated_polygons.is_empty():
			await get_tree().process_frame

	for poly in generated_polygons:
		if is_instance_valid(poly):
			var shadow = Polygon2D.new()
			shadow.polygon = poly.polygon
			shadow.color = Color(0, 0, 0, shadow_opacity)
			shadow.z_index = -1
			shadow.global_position = poly.global_position + shadow_offset
			canvas.add_child(shadow)
			shadow_polygons.append(shadow)

	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_style" in global_node:
		_update_shadow_visibilities(global_node.current_style)

func _process(_delta: float) -> void:
	var global_node = get_node_or_null("/root/Global")
	var is_paper = false
	var is_pix = true
	if is_instance_valid(global_node):
		if "current_style" in global_node:
			is_paper = (global_node.current_style == "paper")
		if "pixelated" in global_node:
			is_pix = global_node.pixelated

	var use_vector_mesh = is_paper or (not is_pix)
	if is_instance_valid(shadow_tilemap):
		shadow_tilemap.visible = (not use_vector_mesh) and visible and is_visible_in_tree()
		shadow_tilemap.global_position = global_position + shadow_offset

	for shadow in shadow_polygons:
		if is_instance_valid(shadow):
			shadow.visible = use_vector_mesh and visible and is_visible_in_tree()

func _exit_tree() -> void:
	if is_instance_valid(shadow_tilemap):
		shadow_tilemap.queue_free()
	for shadow in shadow_polygons:
		if is_instance_valid(shadow):
			shadow.queue_free()
	shadow_polygons.clear()
