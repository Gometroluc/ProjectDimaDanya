@tool
extends Area2D

@export var color_key: String = "caret":
	set(val):
		color_key = val
		queue_redraw()
@export var arrow_color_key: String = "sub":
	set(val):
		arrow_color_key = val
		queue_redraw()

@export var spin_speed: float = 0.0

@onready var poly = $PadCanvas/Visuals/Polygon
@onready var shadow_generator: Node = $ShadowGenerator
@onready var arrow: Polygon2D = get_node_or_null("PadCanvas/Visuals/ArrowPolygon")

func _ready():
	if not Engine.is_editor_hint():
		spin_dir = 1.0 if randf() > 0.5 else -1.0
		if is_in_group("jump_pad"):
			_randomize_jump_pad_shape()
		if poly:
			poly.visible = true
			shadow_generator.set_poly(poly)
		if arrow:
			arrow.visible = true
			
		Global.theme_color_changed.connect(_on_theme_color_changed)
		if Global.has_signal("hatch_theme_changed"):
			Global.hatch_theme_changed.connect(_on_hatch_theme_changed)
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
		if arrow:
			arrow.visible = false

func _randomize_jump_pad_shape() -> void:
	if not is_instance_valid(poly):
		return
	var shape_variant = randi() % 10
	var pts = PackedVector2Array()
	match shape_variant:
		0:
			var n = 3
			for i in range(36):
				var a = i * TAU / 36.0
				var r = 11.0 + 1.5 * cos(n * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		1:
			var n = 4
			for i in range(40):
				var a = i * TAU / 40.0
				var r = 11.2 + 1.4 * cos(n * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		2:
			var n = 5
			for i in range(40):
				var a = i * TAU / 40.0
				var r = 11.3 + 1.3 * cos(n * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		3:
			var n = 6
			for i in range(48):
				var a = i * TAU / 48.0
				var r = 11.4 + 1.2 * cos(n * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		4:
			for i in range(40):
				var a = i * TAU / 40.0
				var r = 11.2 + 1.5 * cos(4.0 * a) - 0.25 * cos(8.0 * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		5:
			for i in range(36):
				var a = i * TAU / 36.0
				var r = 11.0 + 1.6 * cos(3.0 * a) - 0.25 * cos(6.0 * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		6:
			for i in range(40):
				var a = i * TAU / 40.0
				var r = 11.2 + 1.4 * sin(4.0 * a + 0.3 * sin(2.0 * a))
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		7:
			for i in range(40):
				var a = i * TAU / 40.0
				var r = 11.3 + 1.2 * sin(5.0 * a + 0.25 * cos(a))
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		8:
			for i in range(40):
				var a = i * TAU / 40.0
				var r = 11.3 + 1.3 * cos(4.0 * a) + 0.4 * cos(2.0 * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		9:
			for i in range(36):
				var a = i * TAU / 36.0
				var r = 11.1 + 1.4 * cos(3.0 * a) + 0.35 * sin(a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
	if not pts.is_empty():
		poly.polygon = pts

var spin_dir: float = 1.0
var hatch_mat: ShaderMaterial = null

func _get_or_create_hatch_mat() -> ShaderMaterial:
	if hatch_mat == null:
		hatch_mat = ShaderMaterial.new()
		hatch_mat.shader = preload("res://Shaders/hatch_pattern.gdshader")
		hatch_mat.set_shader_parameter("direction", 3)
		hatch_mat.set_shader_parameter("stripe_interval", 2)
		hatch_mat.set_shader_parameter("transparent_bg", true)
	return hatch_mat

func _on_hatch_theme_changed(_is_hatch: bool) -> void:
	_update_style(Global.current_style)

func _update_style(style: String) -> void:
	if is_instance_valid(poly):
		if style == "paper":
			poly.material = preload("res://Assets/Textures/Paper/mat_paper_pads.tres")
		else:
			if Global.has_method("is_hatch_theme") and Global.is_hatch_theme():
				poly.material = _get_or_create_hatch_mat()
			else:
				poly.material = null
		if Global.current_theme_colors.has(color_key):
			poly.color = Global.current_theme_colors[color_key]
	
	if is_instance_valid(arrow):
		if style == "paper":
			arrow.material = preload("res://Assets/Textures/Paper/mat_paper_pads.tres")
		else:
			if Global.has_method("is_hatch_theme") and Global.is_hatch_theme():
				arrow.material = _get_or_create_hatch_mat()
			else:
				arrow.material = null
		if Global.current_theme_colors.has(arrow_color_key):
			arrow.color = Global.current_theme_colors[arrow_color_key]

func _process(delta):
	if Engine.is_editor_hint():
		queue_redraw()
	else:
		if spin_speed != 0.0 and is_instance_valid(poly):
			poly.rotation += spin_speed * spin_dir * delta

func _draw():
	if not Engine.is_editor_hint(): return
	
	if has_node("PadCanvas/Visuals/Polygon"):
		var p = $PadCanvas/Visuals/Polygon
		draw_colored_polygon(p.polygon, p.color)
	
	if has_node("PadCanvas/Visuals/ArrowPolygon"):
		var a = $PadCanvas/Visuals/ArrowPolygon
		draw_colored_polygon(a.polygon, a.color)

func _on_theme_color_changed(key: String, color: Color) -> void:
	if key == color_key and is_instance_valid(poly):
		poly.color = color
	
	if key == arrow_color_key and is_instance_valid(arrow):
		arrow.color = color
