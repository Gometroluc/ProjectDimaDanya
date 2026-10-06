@tool
extends Area2D

@export var color_key: String = "caret":
	set(val):
		color_key = val
		queue_redraw()

@onready var poly = $PadCanvas/Polygon
@onready var shadow_generator: Node = $ShadowGenerator

func _ready():
	print(3)
	if not Engine.is_editor_hint():
		if poly:
			poly.visible = true
			shadow_generator.set_poly(poly)
			
		Global.theme_color_changed.connect(_on_theme_color_changed)
		if not Global.current_theme_colors.is_empty():
			for key in Global.current_theme_colors.keys():
				_on_theme_color_changed(key, Global.current_theme_colors[key])
	else:
		if poly:
			poly.visible = false

func _process(delta):
	if Engine.is_editor_hint():
		queue_redraw()

func _draw():
	if Engine.is_editor_hint() and has_node("PadCanvas/Polygon"):
		var p = $PadCanvas/Polygon
		draw_colored_polygon(p.polygon, p.color)

func _on_theme_color_changed(key: String, color: Color) -> void:
	if key == color_key and is_instance_valid(poly):
		poly.color = color
