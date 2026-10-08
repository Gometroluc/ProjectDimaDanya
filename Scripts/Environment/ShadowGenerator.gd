extends Node

var shadow: Polygon2D
var poly = null

func set_poly(polygon):
	poly = polygon
	if is_instance_valid(shadow):
		return
	var canvas = get_tree().get_first_node_in_group("shadow_tilemaps")
	if canvas:
		shadow = Polygon2D.new()
		shadow.polygon = poly.polygon
		shadow.color = Color.BLACK
		shadow.modulate.a = 0.25
		var group = canvas.get_node_or_null("ShadowGroup")
		if group:
			group.call_deferred("add_child", shadow)
		else:
			canvas.call_deferred("add_child", shadow)

func _process(delta):
	if poly == null: return
	if is_instance_valid(shadow) and is_instance_valid(poly):
		shadow.visible = poly.visible and poly.is_visible_in_tree()
		shadow.global_rotation = poly.global_rotation
		shadow.global_scale = poly.global_scale
		var final_pos = poly.global_position + Vector2(3, 3)
		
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
