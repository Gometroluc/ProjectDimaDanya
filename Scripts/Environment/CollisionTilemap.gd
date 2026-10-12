@tool
class_name CollisionTilemap extends TileMapLayer

@export var shadow_offset: Vector2 = Vector2(3, 3)
@export var shadow_opacity: float = 0.35
@export var cast_shadow: bool = true
@export var is_invisible: bool = false

var shadow_tilemap: TileMapLayer = null

func _ready() -> void:
	if not Engine.is_editor_hint():
		if is_invisible:
			visible = false
			if tile_set:
				tile_set.set_physics_layer_collision_layer(0, 16)
		if cast_shadow and not is_invisible:
			call_deferred("_create_shadow")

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

func _process(_delta: float) -> void:
	if is_instance_valid(shadow_tilemap):
		shadow_tilemap.visible = visible and is_visible_in_tree()
		shadow_tilemap.global_position = global_position + shadow_offset

func _exit_tree() -> void:
	if is_instance_valid(shadow_tilemap):
		shadow_tilemap.queue_free()
