@tool
class_name NinjaStarSpawner
extends Node2D

enum SpawnMode {
	FROM_SCREEN_EDGE,
	FROM_SPAWNER,
}

@export_group("Timing")
@export var interval: float = 3.5:
	set(val):
		interval = maxf(0.05, val)
		min_interval = interval
		max_interval = interval
		initial_delay_min = interval
		initial_delay_max = interval

@export var min_interval: float = 3.5:
	set(val):
		min_interval = maxf(0.05, val)

@export var max_interval: float = 3.5:
	set(val):
		max_interval = maxf(min_interval, val)

@export var initial_delay_min: float = 0.0:
	set(val):
		initial_delay_min = maxf(0.0, val)
		if initial_delay_max < initial_delay_min:
			initial_delay_max = initial_delay_min

@export var initial_delay_max: float = 0.0:
	set(val):
		initial_delay_max = maxf(initial_delay_min, val)

@export_group("Spawning")
@export var spawn_mode: SpawnMode = SpawnMode.FROM_SCREEN_EDGE:
	set(val):
		spawn_mode = val
		queue_redraw()

@export var star_speed: float = 125.0:
	set(val):
		star_speed = maxf(10.0, val)

@export var speed_variance: float = 0.0:
	set(val):
		speed_variance = maxf(0.0, val)

@export var aim_lead: float = 0.0:
	set(val):
		aim_lead = maxf(0.0, val)

@export var aim_spread_degrees: float = 0.0:
	set(val):
		aim_spread_degrees = clampf(val, 0.0, 90.0)

@export var destroy_on_wall: bool = false

@export var max_lifetime: float = 5.0:
	set(val):
		max_lifetime = maxf(0.5, val)

@export var play_sfx: bool = true

@export_group("Editor")
@export var show_editor_gizmo: bool = true:
	set(val):
		show_editor_gizmo = val
		queue_redraw()

@export var star_scene: PackedScene = preload("res://Scenes/GameObjects/Hazards/NinjaStar.tscn")

var is_active: bool = false
var has_started: bool = false
var spawn_timer: float = 0.0
var player_ref: Node2D = null
var player_start_pos: Vector2 = Vector2.ZERO
var active_stars: Array[Node2D] = []

func _ready() -> void:
	add_to_group("ninja_star_spawners")
	add_to_group("hazards")
	if Engine.is_editor_hint():
		queue_redraw()
		return
	if min_interval == max_interval and min_interval > 0.0:
		interval = min_interval
	_reset_state()

func _reset_state() -> void:
	has_started = false
	is_active = false
	spawn_timer = 0.0
	player_ref = null
	_acquire_player()

func _acquire_player() -> void:
	if not is_inside_tree():
		return
	var tree = get_tree()
	if not is_instance_valid(tree):
		return
	player_ref = tree.get_first_node_in_group("player")
	if is_instance_valid(player_ref):
		player_start_pos = player_ref.global_position

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not is_inside_tree():
		return

	if not is_instance_valid(player_ref):
		_acquire_player()
		if not is_instance_valid(player_ref):
			return

	var tree = get_tree()
	if is_instance_valid(tree):
		var cur_lvl = tree.current_scene
		if is_instance_valid(cur_lvl) and "is_level_completed" in cur_lvl and cur_lvl.is_level_completed:
			if is_active or has_started:
				is_active = false
				has_started = false
				clear_stars()
			return

	if player_ref.dead:
		if has_started or is_active:
			has_started = false
			is_active = false
			clear_stars()
		player_start_pos = player_ref.global_position
		return

	if not has_started:
		if _has_player_moved():
			has_started = true
			is_active = true
			if initial_delay_max > 0.0:
				spawn_timer = randf_range(initial_delay_min, initial_delay_max)
			else:
				spawn_timer = interval
		return

	if is_active:
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			spawn_star()
			if min_interval != max_interval and min_interval > 0.0 and max_interval >= min_interval:
				spawn_timer = randf_range(min_interval, max_interval)
			else:
				spawn_timer = interval

func _has_player_moved() -> bool:
	if not is_instance_valid(player_ref):
		return false
	if "velocity" in player_ref and player_ref.velocity.length_squared() > 1.0:
		return true
	if Input.is_action_just_pressed("dash") or Input.is_action_just_pressed("change_dir"):
		return true
	if player_ref.global_position.distance_to(player_start_pos) > 2.0:
		return true
	return false

func spawn_star() -> void:
	if not is_instance_valid(player_ref) or player_ref.dead:
		return
	var target = player_ref.global_position
	if aim_lead > 0.0 and "velocity" in player_ref:
		target += player_ref.velocity * aim_lead
	var spawn_pos = Vector2.ZERO
	if spawn_mode == SpawnMode.FROM_SPAWNER:
		spawn_pos = global_position
	else:
		spawn_pos = _get_screen_edge_spawn_pos(target)
	var dir = (target - spawn_pos).normalized()
	if dir.length_squared() < 0.0001:
		dir = Vector2.RIGHT
	if aim_spread_degrees > 0.0:
		var spread_rad = deg_to_rad(aim_spread_degrees)
		dir = dir.rotated(randf_range(-spread_rad, spread_rad))
	var min_spd = maxf(10.0, star_speed - speed_variance)
	var max_spd = maxf(min_spd, star_speed + speed_variance)
	var spd = randf_range(min_spd, max_spd) if max_spd > min_spd else star_speed
	var star: Area2D = null
	if star_scene:
		star = star_scene.instantiate()
	else:
		star = preload("res://Scripts/Hazards/NinjaStar.gd").new()
	var parent_container = get_tree().current_scene if is_instance_valid(get_tree()) and is_instance_valid(get_tree().current_scene) else get_parent()
	if not is_instance_valid(parent_container):
		parent_container = self
	parent_container.add_child(star)
	star.global_position = spawn_pos
	if is_instance_valid(star.visuals):
		star.visuals.global_position = spawn_pos
	star.velocity = dir * spd
	star.destroy_on_wall = destroy_on_wall
	star.max_lifetime = max_lifetime
	star.play_sfx = play_sfx
	active_stars.append(star)
	_cleanup_dead_stars()

func _cleanup_dead_stars() -> void:
	for i in range(active_stars.size() - 1, -1, -1):
		if not is_instance_valid(active_stars[i]):
			active_stars.remove_at(i)

func clear_stars() -> void:
	for star in active_stars:
		if is_instance_valid(star):
			if star.has_method("disappear"):
				star.disappear(0.2)
			else:
				star.queue_free()
	active_stars.clear()

func _get_screen_edge_spawn_pos(target_pos: Vector2) -> Vector2:
	var cam = get_viewport().get_camera_2d() if is_instance_valid(get_viewport()) else null
	var center = cam.get_screen_center_position() if is_instance_valid(cam) else target_pos
	var vp_size = get_viewport_rect().size if is_instance_valid(get_viewport()) else Vector2(256.0, 144.0)
	if is_instance_valid(cam) and cam.zoom.x > 0.0 and cam.zoom.y > 0.0:
		vp_size = Vector2(vp_size.x / cam.zoom.x, vp_size.y / cam.zoom.y)
	var half_w = vp_size.x * 0.5 - 3.0
	var half_h = vp_size.y * 0.5 - 3.0
	var edge = randi() % 4
	if edge == 0:
		return center + Vector2(randf_range(-half_w, half_w), -half_h)
	elif edge == 1:
		return center + Vector2(randf_range(-half_w, half_w), half_h)
	elif edge == 2:
		return center + Vector2(-half_w, randf_range(-half_h, half_h))
	return center + Vector2(half_w, randf_range(-half_h, half_h))

func _draw() -> void:
	if not Engine.is_editor_hint() or not show_editor_gizmo:
		return
	var pts = PackedVector2Array()
	for i in range(8):
		var a = (float(i) / 8.0) * TAU
		var r = 8.0 if (i % 2 == 0) else 4.0
		pts.append(Vector2(cos(a) * r, sin(a) * r))
	draw_polygon(pts, [Color(0.92, 0.22, 0.28, 0.85)])
	draw_polyline(pts, Color.WHITE, 1.0)
	if pts.size() > 1:
		draw_line(pts[pts.size() - 1], pts[0], Color.WHITE, 1.0)
	draw_circle(Vector2.ZERO, 2.0, Color.WHITE)
