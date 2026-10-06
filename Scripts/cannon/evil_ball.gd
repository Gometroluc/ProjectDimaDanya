@tool
extends StaticBody2D

var explosion_timer: float = 3
var safe_timer: float = 1.5
var blinking: bool = false
var exploding: bool = false
var tween: Tween = null
var explode_tween: Tween = null

@onready var poly: Polygon2D = $BallCanvas/Polygon
@onready var danger_circle: Sprite2D = $BallCanvas/DangerCircle
@onready var explosion_circle: Sprite2D = $BallCanvas/ExplosionCircle
@onready var shape: CollisionShape2D = $Shape
@onready var shadow_generator: Node = $ShadowGenerator
@onready var camera: Camera2D = %Camera

func _ready():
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

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		return
	
	if exploding: return
	update_timers(delta)
	
	poly.global_position = global_position
	explosion_circle.global_position = global_position
	danger_circle.global_position = global_position
	
func _draw():
	if Engine.is_editor_hint():
		draw_colored_polygon(poly.polygon, poly.color)
		
func update_timers(delta):
	# EXPLOSION TIMER
	if explosion_timer > 0.0:
		explosion_timer -= delta
	else:
		explode()
	
	# SAFE TIMER
	if safe_timer > 0.0:
		safe_timer -= delta
	else:
		blink()
		
func explode():
	exploding = true
	
	shape.disabled = false
	
	if explode_tween and explode_tween.is_valid():
		explode_tween.kill()
		
	explode_tween = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_EXPO)
	
	explode_tween.tween_property(explosion_circle, "modulate:a", 1.5, 0.1)
	explode_tween.tween_property(explosion_circle, "modulate:a", 0.0, 0.3)
	explode_tween.parallel().tween_property(poly, "modulate:a", 0.0, 0.3)
	
	await tween.finished
	queue_free()

func blink():
	if blinking: return
	blinking = true
	
	if tween and tween.is_valid():
		tween.kill()
	
	tween = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	
	tween.tween_property(danger_circle, "modulate:a", 0.6, 0.3)
	tween.tween_property(danger_circle, "modulate:a", 0.0, 0.3)
	
	await tween.finished
	blinking = false

func _on_theme_color_changed(color_key, color):
	if color_key == "error":
		poly.color = color
		
		explosion_circle.modulate.r = color.r
		explosion_circle.modulate.g = color.g
		explosion_circle.modulate.b = color.b
		
		danger_circle.modulate.r = color.r
		danger_circle.modulate.g = color.g
		danger_circle.modulate.b = color.b
	
