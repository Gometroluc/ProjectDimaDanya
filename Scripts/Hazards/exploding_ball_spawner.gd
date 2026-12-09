@tool
class_name ExplodingBallSpawner
extends Node2D

enum SpawnDirection {
	FROM_TOP,
	FROM_BOTTOM,
	FROM_LEFT,
	FROM_RIGHT,
	FROM_TOP_LEFT,
	FROM_TOP_RIGHT,
	FROM_BOTTOM_LEFT,
	FROM_BOTTOM_RIGHT,
	FROM_SKY,
	CUSTOM_OFFSET,
}

enum IntervalMode {
	AFTER_EXPLOSION,
	CONTINUOUS,
}

@export_group("Timing")
@export var interval: float = 3.5:
	set(val):
		interval = maxf(0.1, val)

@export var initial_delay: float = 0.5:
	set(val):
		initial_delay = maxf(0.0, val)

@export var explode_on_destination: bool = true

@export var destination_detonation_delay: float = 0.0:
	set(val):
		destination_detonation_delay = maxf(0.0, val)

@export var explosion_timer: float = 2.0:
	set(val):
		explosion_timer = maxf(0.0, val)

@export var trigger_only_on_player_radius: bool = false
@export var trigger_radius: float = 26.0:
	set(val):
		trigger_radius = maxf(5.0, val)
		queue_redraw()

@export var trigger_delay: float = 0.0:
	set(val):
		trigger_delay = maxf(0.0, val)

@export var auto_start: bool = true

@export var repeat: bool = true

@export var interval_mode: IntervalMode = IntervalMode.AFTER_EXPLOSION

@export_group("Bounce Settings")
@export var spawn_direction: SpawnDirection = SpawnDirection.FROM_TOP:
	set(val):
		spawn_direction = val
		queue_redraw()

@export var custom_spawn_offset: Vector2 = Vector2(0, -140):
	set(val):
		custom_spawn_offset = val
		queue_redraw()

@export var bounce_duration: float = 1.0:
	set(val):
		bounce_duration = maxf(0.2, val)

@export_range(1, 3) var bounce_count: int = 2

@export var max_jump_scale: float = 1.8

@export var sky_drop_initial_scale: float = 16.0:
	set(val):
		sky_drop_initial_scale = maxf(2.0, val)

@export var perspective_lift: float = 0.0

@export_group("Location")
@export var use_custom_target: bool = false:
	set(val):
		use_custom_target = val
		queue_redraw()

@export var custom_target_position: Vector2 = Vector2.ZERO:
	set(val):
		custom_target_position = val
		queue_redraw()

@export_group("Visuals")
@export var show_editor_gizmo: bool = true:
	set(val):
		show_editor_gizmo = val
		queue_redraw()

@export var ball_scene: PackedScene = preload("res://Scenes/GameObjects/Hazards/exploding_ball.tscn")

var current_active_ball: Node = null
var active_balls: Array[Node] = []
var spawn_timer_tween: Tween = null
var trigger_tween: Tween = null
var is_spawning_active: bool = false
var player_was_inside_zone: bool = false
var is_trigger_pending: bool = false

var exploding: bool:
	get:
		if is_instance_valid(current_active_ball) and "exploding" in current_active_ball:
			return current_active_ball.exploding
		return false

func _ready() -> void:
	add_to_group("exploding_ball")
	add_to_group("exploding_ball_spawner")

	if Engine.is_editor_hint():
		queue_redraw()
		return

	if auto_start and not trigger_only_on_player_radius:
		start()

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if trigger_only_on_player_radius:
		_check_player_trigger_zone()

var _cached_player: Node2D = null

func _check_player_trigger_zone() -> void:
	if not is_instance_valid(_cached_player):
		_cached_player = get_tree().get_first_node_in_group("player")
	if not is_instance_valid(_cached_player):
		player_was_inside_zone = false
		return
	if "dead" in _cached_player and _cached_player.dead:
		player_was_inside_zone = false
		_cancel_trigger_delay()
		return
	var target_pos = get_target_position()
	var is_inside = target_pos.distance_to(_cached_player.global_position) <= trigger_radius
	if is_inside and not player_was_inside_zone:
		player_was_inside_zone = true
		if not is_trigger_pending:
			_start_trigger()
	elif not is_inside:
		player_was_inside_zone = false

func _start_trigger() -> void:
	if trigger_delay <= 0.0:
		spawn_ball()
		return
	is_trigger_pending = true
	if trigger_tween and trigger_tween.is_valid():
		trigger_tween.kill()
	trigger_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	trigger_tween.tween_interval(trigger_delay)
	trigger_tween.tween_callback(func():
		is_trigger_pending = false
		if is_inside_tree():
			var player = get_tree().get_first_node_in_group("player")
			if is_instance_valid(player) and ("dead" not in player or not player.dead):
				spawn_ball()
	)

func _cancel_trigger_delay() -> void:
	is_trigger_pending = false
	if trigger_tween and trigger_tween.is_valid():
		trigger_tween.kill()

func start() -> void:
	is_spawning_active = true
	if trigger_only_on_player_radius:
		return
	if initial_delay > 0.0:
		_schedule_next_spawn(initial_delay)
	else:
		spawn_ball()
		if repeat and interval_mode == IntervalMode.CONTINUOUS:
			_schedule_next_spawn(interval)

func stop() -> void:
	is_spawning_active = false
	_cancel_trigger_delay()
	if spawn_timer_tween and spawn_timer_tween.is_valid():
		spawn_timer_tween.kill()

func reset_spawner() -> void:
	stop()
	_cancel_trigger_delay()
	for b in active_balls:
		if is_instance_valid(b):
			b.queue_free()
	active_balls.clear()
	current_active_ball = null
	player_was_inside_zone = false
	if auto_start and not trigger_only_on_player_radius:
		start()

func disappear(duration: float = 0.5) -> void:
	stop()
	_cancel_trigger_delay()
	player_was_inside_zone = false
	for b in active_balls:
		if is_instance_valid(b) and b.has_method("disappear"):
			b.disappear(duration)

func reset_ball() -> void:
	reset_spawner()

func get_target_position() -> Vector2:
	if use_custom_target:
		return custom_target_position
	return global_position

func get_spawn_offset() -> Vector2:
	match spawn_direction:
		SpawnDirection.FROM_TOP:
			return Vector2(0, -140)
		SpawnDirection.FROM_BOTTOM:
			return Vector2(0, 140)
		SpawnDirection.FROM_LEFT:
			return Vector2(-160, 0)
		SpawnDirection.FROM_RIGHT:
			return Vector2(160, 0)
		SpawnDirection.FROM_TOP_LEFT:
			return Vector2(-150, -120)
		SpawnDirection.FROM_TOP_RIGHT:
			return Vector2(150, -120)
		SpawnDirection.FROM_BOTTOM_LEFT:
			return Vector2(-150, 120)
		SpawnDirection.FROM_BOTTOM_RIGHT:
			return Vector2(150, 120)
		SpawnDirection.FROM_SKY:
			return Vector2.ZERO
		SpawnDirection.CUSTOM_OFFSET:
			return custom_spawn_offset
		_:
			return Vector2(0, -140)

func spawn_ball() -> void:
	if not is_inside_tree():
		return

	if not trigger_only_on_player_radius:
		if is_instance_valid(current_active_ball) and not current_active_ball.is_exploded:
			if interval_mode == IntervalMode.AFTER_EXPLOSION:
				return

	if ball_scene == null:
		return

	var ball = ball_scene.instantiate()
	if "auto_spawn_appearance" in ball:
		ball.auto_spawn_appearance = false

	var parent_node = get_parent()
	if not is_instance_valid(parent_node):
		parent_node = get_tree().current_scene
	if not is_instance_valid(parent_node):
		parent_node = self

	parent_node.add_child(ball)
	current_active_ball = ball
	active_balls.append(ball)

	var target_pos = get_target_position()
	var spawn_pos = target_pos + get_spawn_offset()

	if "perspective_lift" in ball:
		ball.perspective_lift = perspective_lift

	ball.bounce_in(
		target_pos,
		spawn_pos,
		bounce_duration,
		bounce_count,
		max_jump_scale,
		explosion_timer,
		explode_on_destination,
		destination_detonation_delay,
		sky_drop_initial_scale
	)

	ball.exploded.connect(func():
		_on_ball_exploded(ball)
	)

func _on_ball_exploded(ball: Node) -> void:
	if is_instance_valid(ball):
		if "shadow_generator" in ball and is_instance_valid(ball.shadow_generator):
			if ball.shadow_generator.has_method("hide_shadow"):
				ball.shadow_generator.hide_shadow()
	get_tree().create_timer(0.4, false).timeout.connect(func():
		if is_instance_valid(ball):
			ball.queue_free()
	)

	active_balls.erase(ball)
	if current_active_ball == ball:
		current_active_ball = active_balls.back() if active_balls.size() > 0 else null

	if repeat and is_spawning_active and not trigger_only_on_player_radius:
		if interval_mode == IntervalMode.AFTER_EXPLOSION:
			_schedule_next_spawn(interval)

func _schedule_next_spawn(delay: float) -> void:
	if spawn_timer_tween and spawn_timer_tween.is_valid():
		spawn_timer_tween.kill()

	if not is_spawning_active:
		return

	spawn_timer_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	spawn_timer_tween.tween_interval(maxf(0.05, delay))
	spawn_timer_tween.tween_callback(func():
		if is_spawning_active:
			spawn_ball()
			if repeat and interval_mode == IntervalMode.CONTINUOUS:
				_schedule_next_spawn(interval)
	)

func _draw() -> void:
	if not Engine.is_editor_hint() or not show_editor_gizmo:
		return

	var target_local = to_local(get_target_position()) if use_custom_target else Vector2.ZERO
	var spawn_local = target_local + get_spawn_offset()
	var hazard_color = Color(0.98, 0.15, 0.45, 0.85)
	var fill_color = Color(0.98, 0.15, 0.45, 0.12)

	draw_circle(target_local, trigger_radius, fill_color)
	draw_arc(target_local, trigger_radius, 0, TAU, 32, hazard_color, 1.2, false)

	draw_circle(target_local, 3.0, hazard_color)
	draw_line(target_local + Vector2(-6, 0), target_local + Vector2(6, 0), hazard_color, 1.0)
	draw_line(target_local + Vector2(0, -6), target_local + Vector2(0, 6), hazard_color, 1.0)

	if spawn_direction == SpawnDirection.FROM_SKY:
		draw_arc(target_local, 10.0, 0, TAU, 16, hazard_color, 1.0, false)
		draw_line(target_local + Vector2(0, -18), target_local + Vector2(0, -4), hazard_color, 1.5)
		draw_line(target_local + Vector2(-3, -8), target_local + Vector2(0, -4), hazard_color, 1.5)
		draw_line(target_local + Vector2(3, -8), target_local + Vector2(0, -4), hazard_color, 1.5)
	else:
		draw_dashed_line(spawn_local, target_local, hazard_color, 1.2, 4.0)
		var dir = (target_local - spawn_local).normalized()
		if dir != Vector2.ZERO:
			var perp = Vector2(-dir.y, dir.x)
			draw_line(target_local - dir * 8 + perp * 4, target_local, hazard_color, 1.5)
			draw_line(target_local - dir * 8 - perp * 4, target_local, hazard_color, 1.5)
