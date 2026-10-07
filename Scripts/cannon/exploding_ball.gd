@tool
extends StaticBody2D

@export var explosion_timer: float = 3
var safe_timer: float = 0.0
var detonation_delay: float = 0.1
var blinking: bool = false
var exploding: bool = false
var tween: Tween = null
var explode_tween: Tween = null

@onready var poly: Polygon2D = $BallCanvas/Polygon
@onready var danger_circle: Line2D = $BallCanvas/DangerCircle
@onready var shockwave: Line2D = $BallCanvas/Shockwave
@onready var detonation_area: Area2D = $DetonationArea
@onready var shockwave_area: Area2D = $ShockwaveArea
@onready var wave_shape: CollisionShape2D = $ShockwaveArea/Shape
@onready var shape: CollisionShape2D = $Shape
@onready var shadow_generator: Node = $ShadowGenerator
@onready var camera: Camera2D = %Camera

func _ready():
	safe_timer = explosion_timer - 1.6
	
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
	shockwave.global_position = global_position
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

func explode(delay := 0.0):
	if exploding: return
	exploding = true
	
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	
	shape.disabled = false
	
	wave_shape.set_deferred("disabled", false)
	
	camera.shake()
	
	shockwave.scale = Vector2.ZERO
	
	shadow_generator.modulate(Color.TRANSPARENT)
	
	if explode_tween and explode_tween.is_valid():
		explode_tween.kill()
	
	if tween and tween.is_valid():
		tween.kill()
	
	explode_tween = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_LINEAR)
	tween = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_EXPO)
	
	tween.tween_property(danger_circle, "modulate:a", 0.0, 0.05)
	explode_tween.tween_property(shockwave, "modulate:a", 1.5, 0.1)
	explode_tween.parallel().tween_property(shockwave, "scale", Vector2.ONE, 0.15)
	explode_tween.parallel().tween_property(poly, "modulate:a", 0.0, 0.05)
	explode_tween.tween_property(shockwave, "modulate:a", 0.0, 0.16)
	explode_tween.parallel().tween_property(shockwave, "scale", Vector2(1.6,1.6), 0.16)
	
	await explode_tween.finished
	
	queue_free()

func blink():
	if blinking: return
	blinking = true
	
	if tween and tween.is_valid():
		tween.kill()
	
	tween = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	
	tween.tween_property(danger_circle, "modulate:a", 0.25, 0.3)
	tween.tween_property(danger_circle, "modulate:a", 0.0, 0.3)
	
	await tween.finished
	blinking = false

func _on_theme_color_changed(color_key, color):
	if color_key == "error":
		poly.color = color
		shockwave.modulate = Color(color, shockwave.modulate.a)
		danger_circle.modulate = Color(color, danger_circle.modulate.a)


func _on_detonation_area_area_entered(area: Area2D) -> void:
	if Engine.is_editor_hint(): return
	if area == shockwave_area: return
	if exploding: return
	explode(detonation_delay)
