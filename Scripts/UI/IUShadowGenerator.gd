class_name UIShadowGenerator
extends Node

func generate_shadow(parent, poly: Polygon2D, shadow_offset := Vector2(2,2)):
	if not is_instance_valid(parent) or not is_instance_valid(poly):
		return
	var shadow = Polygon2D.new()
	shadow.color = Color.BLACK
	shadow.modulate.a = 0.35
	shadow.z_index = -8
	parent.add_child(shadow)
	shadow.polygon = poly.polygon
	shadow.position = poly.position + shadow_offset
	return shadow
