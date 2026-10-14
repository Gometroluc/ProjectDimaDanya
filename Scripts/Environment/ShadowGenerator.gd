extends Node

@export var shadow_opacity: float = 0.35
@export var shadow_scale_mult: float = 1.0
var shadow: Polygon2D
var poly = null
var height_offset: float = 0.0
var jump_scale: float = 1.0
var shadows_offset: Vector2 = Vector2(3, 3)
var is_active: bool = true

func set_poly(polygon):
	poly = polygon
	if is_instance_valid(shadow):
		return
	var canvas = get_tree().get_first_node_in_group("shadow_tilemaps")
	if canvas:
		shadow = Polygon2D.new()
		shadow.polygon = poly.polygon
		shadow.color = Color.BLACK
		shadow.modulate.a = shadow_opacity
		canvas.call_deferred("add_child", shadow)

func hide_shadow() -> void:
	is_active = false
	if is_instance_valid(shadow):
		shadow.visible = false
		shadow.modulate.a = 0.0

func show_shadow() -> void:
	is_active = true
	if is_instance_valid(shadow):
		shadow.visible = true
		shadow.modulate.a = shadow_opacity

func _process(delta):
	if poly == null: return
	if is_instance_valid(shadow) and is_instance_valid(poly):
		if not is_active or not poly.visible or not poly.is_visible_in_tree() or poly.modulate.a <= 0.01:
			shadow.visible = false
			return

		shadow.visible = true
		shadow.global_rotation = poly.global_rotation
		if jump_scale > 1.001:
			shadow.global_scale = (poly.global_scale / jump_scale) * shadow_scale_mult
		elif height_offset > 0.0:
			var scale_factor = clampf(1.0 - (height_offset / 100.0) * 0.35, 0.55, 1.0)
			shadow.global_scale = poly.global_scale * scale_factor * shadow_scale_mult
		else:
			shadow.global_scale = poly.global_scale * shadow_scale_mult
		shadow.modulate.a = shadow_opacity * poly.modulate.a
		var final_pos = poly.global_position + shadows_offset + Vector2(0, height_offset)
		
		var lava_offset = Vector2.ZERO
		var lavas = get_tree().get_nodes_in_group("enemy")
		for lava in lavas:
			if lava is TileMapLayer and lava.name.begins_with("Lava"):
				var local_pos = lava.to_local(final_pos)
				var map_pos = lava.local_to_map(local_pos)
				if lava.get_cell_source_id(map_pos) != -1:
					lava_offset = Vector2(0, 1)
					break
					
		shadow.global_position = final_pos + lava_offset

func _exit_tree():
	if is_instance_valid(shadow):
		shadow.queue_free()

func modulate(mod):
	if is_instance_valid(shadow):
		shadow.modulate = mod
	if mod.a <= 0.001:
		hide_shadow()
	else:
		is_active = true
