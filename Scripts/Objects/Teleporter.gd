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
	
	spawn_appearance()
	
	shadow_generator.set_poly(polygon)
		
	Global.theme_color_changed.connect(_on_theme_color_changed)
	if not Global.current_theme_colors.is_empty():
		for key in Global.current_theme_colors.keys():
			_on_theme_color_changed(key, Global.current_theme_colors[key])

func _on_theme_color_changed(key: String, color: Color) -> void:
	if key == main_color_key:
		polygon.color = color
	if key == secondary_color_key:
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
	if is_instance_valid(shadow_generator) and "shadow" in shadow_generator and is_instance_valid(shadow_generator.shadow):
		tween.tween_property(shadow_generator.shadow, "modulate:a", 0.0, duration)

func spawn_appearance():
	visuals.visible = false
	shadow_generator.set_poly(polygon)
	shadow_generator.modulate(Color(1, 1, 1, 0))
	
	await get_tree().create_timer(0.5).timeout
	
	visuals.scale = Vector2.ZERO
	visuals.modulate.a = 0.0
	visuals.visible = true
	
	if tween and tween.is_valid():
		tween.kill()
	
	tween = create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(visuals, "scale", Vector2.ONE, 0.45)
	tween.tween_property(visuals, "modulate:a", 1.0, 0.45)
	
	if is_instance_valid(shadow_generator) and "shadow" in shadow_generator and is_instance_valid(shadow_generator.shadow):
		tween.tween_property(shadow_generator.shadow, "modulate:a", 0.2, 0.45)

func get_positions():
	if target_teleporter == null:
		print("target_teleporter not set")
		return null
	
	return [global_position, target_teleporter.global_position]
	
