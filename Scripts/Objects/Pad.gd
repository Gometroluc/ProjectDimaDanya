@tool
extends Area2D

@export var color_key: String = "caret":
	set(val):
		color_key = val
		queue_redraw()

@onready var poly = $PadCanvas/Polygon
@onready var shadow_generator: Node = $ShadowGenerator

func _ready():
	if not Engine.is_editor_hint():
		if poly:
			poly.visible = true
			shadow_generator.set_poly(poly)
			
		Global.theme_color_changed.connect(_on_theme_color_changed)
		if Global.has_signal("style_changed"):
			Global.style_changed.connect(_update_style)
		if "current_style" in Global:
			_update_style(Global.current_style)
		if not Global.current_theme_colors.is_empty():
			for key in Global.current_theme_colors.keys():
				_on_theme_color_changed(key, Global.current_theme_colors[key])
	else:
		if poly:
			poly.visible = false

func _update_style(style: String) -> void:
	if is_instance_valid(poly):
		poly.material = preload("res://Assets/Textures/Paper/mat_paper_pads.tres") if style == "paper" else null

func _get_pad_tint(base_color: Color) -> Color:
	var c = base_color
	if is_in_group("jump_pad"):
		c = c.lightened(0.35)
		c.h = fmod(c.h + 0.06, 1.0)
	else:
		c = c.lightened(0.28)
		c.h = fmod(c.h - 0.05 + 1.0, 1.0)
	return c

func _process(delta):
	if Engine.is_editor_hint():
		queue_redraw()

func _draw():
	if Engine.is_editor_hint() and has_node("PadCanvas/Polygon"):
		var p = $PadCanvas/Polygon
		draw_colored_polygon(p.polygon, _get_pad_tint(p.color))

func _on_theme_color_changed(key: String, color: Color) -> void:
	if key == color_key and is_instance_valid(poly):
		poly.color = _get_pad_tint(color)
