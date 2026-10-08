@tool
extends StaticBody2D

signal exploded

@export var explosion_timer: float = 3
var safe_timer: float = 0.0
var detonation_delay: float = 0.1
var blinking: bool = false
var exploding: bool = false
var tween: Tween = null
var explode_tween: Tween = null

var initial_explosion_timer: float = 3.0
var is_exploded: bool = false
var is_disappearing: bool = false

@onready var poly: Polygon2D = $BallCanvas/Polygon
@onready var danger_circle: Line2D = $BallCanvas/DangerCircle
@onready var shockwave: Line2D = $BallCanvas/Shockwave
@onready var detonation_area: Area2D = $DetonationArea
@onready var shockwave_area: Area2D = $ShockwaveArea
@onready var wave_shape: CollisionShape2D = $ShockwaveArea/Shape
@onready var shape: CollisionShape2D = $Shape
@onready var shadow_generator: Node = $ShadowGenerator

func _ready():
	add_to_group("exploding_ball")
	initial_explosion_timer = explosion_timer
	safe_timer = explosion_timer - 1.6
	
	if not Engine.is_editor_hint():
		spawn_appearance()
		
		var global_node = get_node_or_null("/root/Global")
		if global_node:
			if global_node.has_signal("theme_color_changed"):
				global_node.theme_color_changed.connect(_on_theme_color_changed)
			if "current_theme_colors" in global_node and not global_node.current_theme_colors.is_empty():
				for key in global_node.current_theme_colors.keys():
					_on_theme_color_changed(key, global_node.current_theme_colors[key])
	else:
		if poly:
			poly.visible = false

func spawn_appearance():
	if poly:
		poly.visible = false
		shadow_generator.set_poly(poly)
		shadow_generator.modulate(Color(1, 1, 1, 0))
		
		await get_tree().create_timer(0.5).timeout
		
		if is_instance_valid(poly) and not exploding and not is_exploded:
			poly.scale = Vector2.ZERO
			poly.modulate.a = 0.0
			poly.visible = true
			
			var spawn_tween = create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			spawn_tween.tween_property(poly, "scale", Vector2.ONE, 0.45)
			spawn_tween.tween_property(poly, "modulate:a", 1.0, 0.45)
			
			if is_instance_valid(shadow_generator) and "shadow" in shadow_generator and is_instance_valid(shadow_generator.shadow):
				spawn_tween.tween_property(shadow_generator.shadow, "modulate:a", 0.2, 0.45)

func disappear(duration: float = 0.5) -> void:
	if exploding or is_exploded or is_disappearing:
		return
	
	is_disappearing = true
	
	if tween and tween.is_valid():
		tween.kill()
	if explode_tween and explode_tween.is_valid():
		explode_tween.kill()
		
	if is_instance_valid(danger_circle):
		danger_circle.modulate.a = 0.0
		
	tween = create_tween().set_parallel(true).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	if is_instance_valid(poly):
		tween.tween_property(poly, "scale", Vector2.ZERO, duration)
		tween.tween_property(poly, "modulate:a", 0.0, duration)
	if is_instance_valid(shadow_generator) and "shadow" in shadow_generator and is_instance_valid(shadow_generator.shadow):
		tween.tween_property(shadow_generator.shadow, "modulate:a", 0.0, duration)

func reset_ball():
	if explode_tween and explode_tween.is_valid():
		explode_tween.kill()
	if tween and tween.is_valid():
		tween.kill()
		
	explosion_timer = initial_explosion_timer
	safe_timer = explosion_timer - 1.6
	blinking = false
	exploding = false
	is_exploded = false
	is_disappearing = false
	
	shape.disabled = true
	wave_shape.disabled = true
	if is_instance_valid(danger_circle): danger_circle.modulate.a = 0.0
	if is_instance_valid(shockwave): shockwave.modulate.a = 0.0
	if is_instance_valid(poly):
		poly.scale = Vector2.ZERO
		poly.modulate.a = 0.0
		poly.visible = false
	if is_instance_valid(shadow_generator) and "shadow" in shadow_generator and is_instance_valid(shadow_generator.shadow):
		shadow_generator.shadow.modulate.a = 0.0
	
	spawn_appearance()

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		return
	
	if exploding or is_exploded or is_disappearing: return
	update_timers(delta)
	
	if is_instance_valid(poly): poly.global_position = global_position
	if is_instance_valid(shockwave): shockwave.global_position = global_position
	if is_instance_valid(danger_circle): danger_circle.global_position = global_position
	
func _draw():
	if Engine.is_editor_hint():
		draw_colored_polygon(poly.polygon, poly.color)
		
func update_timers(delta):
	if exploding or is_exploded or is_disappearing: return
	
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
	if exploding or is_exploded: return
	exploding = true
	
	play_explosion_sound()
	
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	
	shape.disabled = false
	wave_shape.set_deferred("disabled", false)
	
	var camera = get_tree().get_first_node_in_group("camera")
	if is_instance_valid(camera) and camera.has_method("shake"):
		camera.shake()

func play_explosion_sound() -> void:
	var audio_stream = load("res://Assets/Sounds/dash.wav")
	if audio_stream:
		var sound = AudioStreamPlayer.new()
		sound.stream = audio_stream
		sound.bus = &"Master"
		sound.volume_db = 4.0
		sound.pitch_scale = randf_range(0.2, 0.26)
		sound.process_mode = Node.PROCESS_MODE_ALWAYS
		
		var parent_node = get_tree().current_scene
		if not is_instance_valid(parent_node):
			parent_node = get_tree().root
		parent_node.add_child(sound)
		sound.play()
		
		var tw = sound.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(sound, "pitch_scale", 0.06, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		sound.finished.connect(sound.queue_free)
	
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
	exploded.emit()
	is_exploded = true
	exploding = false
	shape.disabled = true
	wave_shape.disabled = true
	if is_instance_valid(poly): poly.visible = false
	if is_instance_valid(danger_circle): danger_circle.modulate.a = 0.0
	if is_instance_valid(shockwave): shockwave.modulate.a = 0.0

func blink():
	if blinking or exploding or is_exploded or is_disappearing: return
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
	if exploding or is_exploded: return
	explode(detonation_delay)
