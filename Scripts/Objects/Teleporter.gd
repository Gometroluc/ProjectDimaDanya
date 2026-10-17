@tool
class_name Teleporter
extends Area2D

@export var main_color_key: String = "caret":
	set(val):
		main_color_key = val
		queue_redraw()

@export var secondary_color_key: String = "errorExtra":
	set(val):
		secondary_color_key = val
		queue_redraw()

@export var target_teleporter: Area2D = null

var initial_pos: Vector2 = Vector2.ZERO

@onready var visuals: Node2D = $TeleporterCanvas/Visuals
@onready var polygon = $TeleporterCanvas/Visuals/Polygon
@onready var center: Polygon2D = $TeleporterCanvas/Visuals/Center
@onready var shadow_generator: Node = $ShadowGenerator
@onready var shape: CollisionShape2D = $Shape

var tween: Tween = null

func _ready():
	if Engine.is_editor_hint():
		return
	
	initial_pos = global_position
	visuals.scale = Vector2.ZERO
	
	if is_instance_valid(shadow_generator):
		shadow_generator.set_poly(polygon)
	
	spawn_appearance()
		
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

func _on_hatch_theme_changed(_is_hatch: bool) -> void:
	if "current_style" in Global:
		_update_style(Global.current_style)

func _get_pixel_outer() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-1, -3), Vector2(1, -3), Vector2(1, -2), Vector2(2, -2),
		Vector2(2, -1), Vector2(3, -1), Vector2(3, 1), Vector2(2, 1),
		Vector2(2, 2), Vector2(1, 2), Vector2(1, 3), Vector2(-1, 3),
		Vector2(-1, 2), Vector2(-2, 2), Vector2(-2, 1), Vector2(-3, 1),
		Vector2(-3, -1), Vector2(-2, -1), Vector2(-2, -2), Vector2(-1, -2)
	])

func _get_pixel_center() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)
	])

func _get_circle_polygon(radius: float, segments: int) -> PackedVector2Array:
	var pts = PackedVector2Array()
	for i in range(segments):
		var angle = float(i) * TAU / float(segments)
		pts.append(Vector2(cos(angle), sin(angle)) * radius)
	return pts

func _update_style(style: String) -> void:
	if style == "paper":
		var mat = preload("res://Assets/Textures/Paper/mat_paper_portal.tres")
		if is_instance_valid(polygon):
			polygon.material = mat
			polygon.polygon = _get_circle_polygon(3.0, 32)
		if is_instance_valid(center):
			center.material = mat
			center.polygon = _get_circle_polygon(1.2, 24)
		if is_instance_valid(shadow_generator) and is_instance_valid(polygon):
			shadow_generator.set_poly(polygon)
	else:
		if is_instance_valid(polygon):
			polygon.material = null
			polygon.polygon = _get_pixel_outer()
		if is_instance_valid(center):
			center.material = null
			center.polygon = _get_pixel_center()
		if is_instance_valid(shadow_generator) and is_instance_valid(polygon):
			shadow_generator.set_poly(polygon)
	if not Global.current_theme_colors.is_empty():
		if Global.current_theme_colors.has(main_color_key) and is_instance_valid(polygon):
			polygon.color = Global.current_theme_colors[main_color_key]
		if Global.current_theme_colors.has(secondary_color_key) and is_instance_valid(center):
			center.color = Global.current_theme_colors[secondary_color_key]

func _on_theme_color_changed(key: String, color: Color) -> void:
	if key == main_color_key and is_instance_valid(polygon):
		polygon.color = color
	if key == secondary_color_key and is_instance_valid(center):
		center.color = color

func reset_teleporter():
	shape.disabled = false
	global_position = initial_pos
	scale = Vector2.ONE
	visuals.scale = Vector2.ZERO
	spawn_appearance()

func disappear(duration: float = 0.5) -> void:
	shape.disabled = true
	
	if tween and tween.is_valid():
		tween.kill()
		
	tween = create_tween().set_parallel(true).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(visuals, "scale", Vector2.ZERO, duration)
	tween.tween_property(visuals, "modulate:a", 0.0, duration)
	tween.chain().tween_callback(func():
		if is_instance_valid(shadow_generator):
			shadow_generator.hide_shadow()
	)

func spawn_appearance():
	visuals.visible = false
	if is_instance_valid(shadow_generator):
		shadow_generator.set_poly(polygon)
		shadow_generator.hide_shadow()
	
	await get_tree().create_timer(0.5).timeout
	if not is_inside_tree():
		return
	
	visuals.scale = Vector2.ZERO
	visuals.modulate.a = 0.0
	visuals.visible = true
	if is_instance_valid(shadow_generator):
		shadow_generator.show_shadow()
	
	if tween and tween.is_valid():
		tween.kill()
	
	tween = create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(visuals, "scale", Vector2.ONE, 0.45)
	tween.tween_property(visuals, "modulate:a", 1.0, 0.45)

func get_positions():
	if target_teleporter == null:
		print("target_teleporter not set")
		return null
	
	return [global_position, target_teleporter.global_position]
	
