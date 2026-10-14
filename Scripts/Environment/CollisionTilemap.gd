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
			if is_instance_valid(global_node) and global_node.has_signal("style_changed"):
				global_node.style_changed.connect(_on_style_changed)
			if cast_shadow:
				call_deferred("_create_shadow")
				call_deferred("_create_paper_shadows")

func _on_style_changed(new_style: String) -> void:
	super._on_style_changed(new_style)
	_update_shadow_visibilities(new_style)

func _update_shadow_visibilities(style: String) -> void:
	var is_paper = (style == "paper")
	if is_instance_valid(shadow_tilemap):
		shadow_tilemap.visible = (not is_paper) and visible and is_visible_in_tree()
	for s in shadow_polygons:
		if is_instance_valid(s):
			s.visible = is_paper and visible and is_visible_in_tree()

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
	if is_instance_valid(global_node) and "current_style" in global_node:
		is_paper = (global_node.current_style == "paper")

	if is_instance_valid(shadow_tilemap):
		shadow_tilemap.visible = (not is_paper) and visible and is_visible_in_tree()
		shadow_tilemap.global_position = global_position + shadow_offset

	for shadow in shadow_polygons:
		if is_instance_valid(shadow):
			shadow.visible = is_paper and visible and is_visible_in_tree()

func _exit_tree() -> void:
	if is_instance_valid(shadow_tilemap):
		shadow_tilemap.queue_free()
	for shadow in shadow_polygons:
		if is_instance_valid(shadow):
			shadow.queue_free()
	shadow_polygons.clear()
