extends Node2D


@onready var square_shadow: Polygon2D = $SquareShadow
@onready var triangle_shadow: Polygon2D = $DirectionTriangleShadow

@onready var square: Polygon2D = $"../Square"
@onready var triangle: Polygon2D = $"../DirectionTriangle"


func update_shadows(offset, delta: float) -> void:
	var square_target_pos = square.global_position + offset
	var triangle_target_pos = triangle.global_position + offset
	
	square_shadow.global_position = square_target_pos
	triangle_shadow.global_position = triangle_target_pos
