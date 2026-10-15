@tool
class_name ExplodingBall
extends StaticBody2D

signal exploded

@export var explosion_timer: float = 3
@export var trigger_only_on_player_radius: bool = false
@export var shadow_scale_mult: float = 1.6:
	set(val):
		shadow_scale_mult = maxf(0.5, val)
		if is_instance_valid(shadow_generator):
			shadow_generator.shadow_scale_mult = shadow_scale_mult
@export_group("Bounce Settings")
@export var bounce_in_on_start: bool = false
@export var bounce_from_offset: Vector2 = Vector2(0, -140)
@export var bounce_duration: float = 1.0
@export var bounce_count: int = 2
@export var max_jump_scale: float = 1.8
@export var perspective_lift: float = 0.0
@export var auto_spawn_appearance: bool = true
@export var explode_on_destination: bool = true
@export var destination_detonation_delay: float = 0.0
@export var sky_drop_initial_scale: float = 16.0

var current_sky_scale: float = 16.0
var safe_timer: float = 0.0
var detonation_delay: float = 0.1
var blinking: bool = false
var exploding: bool = false
var tween: Tween = null
var explode_tween: Tween = null
var bounce_tween: Tween = null
var squash_tween: Tween = null
var impact_squash: Vector2 = Vector2.ONE
var idle_pulse_time: float = 0.0

var initial_explosion_timer: float = 3.0
var is_exploded: bool = false
var is_disappearing: bool = false
var is_bouncing_in: bool = false
var last_bounce_phase: int = -1

@onready var ball_canvas: CanvasLayer = $BallCanvas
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
	_recalc_safe_timer()
	if is_instance_valid(shadow_generator):
		shadow_generator.shadow_scale_mult = shadow_scale_mult
	
	if not Engine.is_editor_hint():
		if bounce_in_on_start:
			if trigger_only_on_player_radius:
				_wait_for_player_trigger()
			else:
				bounce_in(global_position, global_position + bounce_from_offset, bounce_duration, bounce_count, max_jump_scale, explosion_timer, explode_on_destination, destination_detonation_delay)
		elif auto_spawn_appearance:
			if trigger_only_on_player_radius:
				_wait_for_player_trigger()
			else:
				spawn_appearance()
		
		var global_node = get_node_or_null("/root/Global")
		if global_node:
			if global_node.has_signal("theme_color_changed"):
				global_node.theme_color_changed.connect(_on_theme_color_changed)
			if global_node.has_signal("hatch_theme_changed"):
				global_node.hatch_theme_changed.connect(_on_hatch_theme_changed)
			if global_node.has_signal("style_changed"):
				global_node.style_changed.connect(_update_style)
			if "current_style" in global_node:
				_update_style(global_node.current_style)
			if "current_theme_colors" in global_node and not global_node.current_theme_colors.is_empty():
				for key in global_node.current_theme_colors.keys():
					_on_theme_color_changed(key, global_node.current_theme_colors[key])
	else:
		if poly:
			poly.visible = false

var hatch_mat: ShaderMaterial = null

func _get_or_create_hatch_mat() -> ShaderMaterial:
	if hatch_mat == null:
		hatch_mat = ShaderMaterial.new()
		hatch_mat.shader = preload("res://Shaders/hatch_pattern.gdshader")
		hatch_mat.set_shader_parameter("stripe_interval", 2)
		hatch_mat.set_shader_parameter("transparent_bg", true)
	hatch_mat.set_shader_parameter("direction", 2)
	return hatch_mat

func _get_explosion_ball_color(theme_colors: Dictionary, is_hatch: bool) -> Color:
	if is_hatch:
		return theme_colors.get("main", Color("#68e155"))
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "themes" in global_node and "current_theme_idx" in global_node:
		if global_node.current_theme_idx >= 0 and global_node.current_theme_idx < global_node.themes.size():
			if global_node.themes[global_node.current_theme_idx].get("name") == "codeboy":
				return Color("#68e155")
	return theme_colors.get("error", Color("#ea3352"))

func _on_hatch_theme_changed(_is_hatch: bool) -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_style" in global_node:
		_update_style(global_node.current_style)

func _update_style(style: String) -> void:
	var global_node = null
	if is_inside_tree():
		global_node = get_node_or_null("/root/Global")
	elif get_tree() and is_instance_valid(get_tree().root):
		global_node = get_tree().root.get_node_or_null("Global")
	var theme_colors = global_node.current_theme_colors if is_instance_valid(global_node) and "current_theme_colors" in global_node else {}
	if not is_instance_valid(poly):
		poly = get_node_or_null("BallCanvas/Polygon")
	if not is_instance_valid(shockwave):
		shockwave = get_node_or_null("BallCanvas/Shockwave")
	if not is_instance_valid(danger_circle):
		danger_circle = get_node_or_null("BallCanvas/DangerCircle")
	if is_instance_valid(poly):
		if style == "paper":
			poly.material = preload("res://Assets/Textures/Paper/mat_paper_ball.tres")
			if theme_colors.has("error"):
				poly.color = theme_colors["error"]
		else:
			var is_hatch = is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme()
			if is_hatch:
				poly.material = _get_or_create_hatch_mat()
			else:
				poly.material = null
			poly.color = _get_explosion_ball_color(theme_colors, is_hatch)
	var is_hatch = is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme()
	var c = _get_explosion_ball_color(theme_colors, is_hatch)
	if is_instance_valid(shockwave):
		shockwave.modulate = Color(c, shockwave.modulate.a)
	if is_instance_valid(danger_circle):
		danger_circle.modulate = Color(c, danger_circle.modulate.a)

var is_waiting_for_radius_trigger: bool = false

func _wait_for_player_trigger() -> void:
	is_waiting_for_radius_trigger = true
	if is_instance_valid(poly):
		poly.visible = false
	if is_instance_valid(shadow_generator) and shadow_generator.has_method("hide_shadow"):
		shadow_generator.hide_shadow()

func _recalc_safe_timer() -> void:
	if explosion_timer > 1.8:
		safe_timer = explosion_timer - 1.6
	else:
		safe_timer = explosion_timer * 0.45

func spawn_appearance():
	if is_instance_valid(ball_canvas):
		ball_canvas.layer = 130
	if poly:
		poly.z_index = 20
		poly.visible = false
		shadow_generator.set_poly(poly)
		shadow_generator.hide_shadow()
		
		await get_tree().create_timer(0.5, false).timeout
		
		if is_instance_valid(poly) and not exploding and not is_exploded:
			poly.scale = Vector2.ZERO
			poly.modulate.a = 0.0
			poly.visible = true
			shadow_generator.show_shadow()
			
			var spawn_tween = create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC).set_pause_mode(Tween.TWEEN_PAUSE_STOP)
			spawn_tween.tween_property(poly, "scale", Vector2.ONE, 0.45)
			spawn_tween.tween_property(poly, "modulate:a", 1.0, 0.45)

func disappear(duration: float = 0.5) -> void:
	if exploding or is_exploded or is_disappearing:
		return
	
	is_disappearing = true
	is_bouncing_in = false
	
	if bounce_tween and bounce_tween.is_valid():
		bounce_tween.kill()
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
	if is_instance_valid(shadow_generator):
		shadow_generator.hide_shadow()

func reset_ball():
	if bounce_tween and bounce_tween.is_valid():
		bounce_tween.kill()
	if explode_tween and explode_tween.is_valid():
		explode_tween.kill()
	if tween and tween.is_valid():
		tween.kill()
		
	explosion_timer = initial_explosion_timer
	_recalc_safe_timer()
	blinking = false
	exploding = false
	is_exploded = false
	is_disappearing = false
	is_bouncing_in = false
	last_bounce_phase = -1
	
	shape.disabled = true
	wave_shape.disabled = true
	if is_instance_valid(danger_circle): danger_circle.modulate.a = 0.0
	if is_instance_valid(shockwave): shockwave.modulate.a = 0.0
	if is_instance_valid(ball_canvas): ball_canvas.layer = 130
	if is_instance_valid(poly):
		poly.z_index = 20
		poly.scale = Vector2.ZERO
		poly.modulate.a = 0.0
		poly.visible = false
	if is_instance_valid(shadow_generator):
		shadow_generator.shadow_scale_mult = shadow_scale_mult
		shadow_generator.hide_shadow()
		shadow_generator.height_offset = 0.0
	
	if bounce_in_on_start:
		if trigger_only_on_player_radius:
			_wait_for_player_trigger()
		else:
			bounce_in(global_position, global_position + bounce_from_offset, bounce_duration, bounce_count, max_jump_scale, explosion_timer, explode_on_destination, destination_detonation_delay)
	elif auto_spawn_appearance:
		if trigger_only_on_player_radius:
			_wait_for_player_trigger()
		else:
			spawn_appearance()

func bounce_in(
	target_pos: Vector2,
	start_pos: Vector2,
	duration: float = 1.0,
	bounces: int = 2,
	jump_magnification: float = 1.8,
	custom_explosion_time: float = -1.0,
	should_explode_on_destination: bool = true,
	dest_delay: float = 0.0,
	sky_scale: float = 16.0
) -> void:
	if bounce_tween and bounce_tween.is_valid():
		bounce_tween.kill()
	if squash_tween and squash_tween.is_valid():
		squash_tween.kill()
	if tween and tween.is_valid():
		tween.kill()
	if explode_tween and explode_tween.is_valid():
		explode_tween.kill()

	is_bouncing_in = true
	exploding = false
	is_exploded = false
	is_disappearing = false
	blinking = false
	last_bounce_phase = -1
	impact_squash = Vector2.ONE
	explode_on_destination = should_explode_on_destination
	destination_detonation_delay = dest_delay
	current_sky_scale = sky_scale
	var is_sky_drop: bool = start_pos.is_equal_approx(target_pos)

	if custom_explosion_time > 0.0:
		explosion_timer = custom_explosion_time
		initial_explosion_timer = custom_explosion_time
	else:
		explosion_timer = initial_explosion_timer
	_recalc_safe_timer()

	shape.disabled = true
	wave_shape.disabled = true
	if is_instance_valid(detonation_area):
		detonation_area.monitoring = false
	var remote_transform = get_node_or_null("RemoteTransform2D")
	if is_instance_valid(remote_transform):
		remote_transform.update_position = false

	global_position = start_pos
	if is_instance_valid(ball_canvas):
		ball_canvas.layer = 140
	if is_instance_valid(poly):
		poly.z_index = 50
		poly.global_position = start_pos
		if is_sky_drop:
			poly.scale = Vector2(current_sky_scale, current_sky_scale)
			poly.modulate.a = 0.0
		else:
			poly.scale = Vector2.ONE
			poly.modulate.a = 1.0
		poly.visible = true
	if is_instance_valid(danger_circle):
		danger_circle.modulate.a = 0.0
		danger_circle.global_position = target_pos
	if is_instance_valid(shockwave):
		shockwave.modulate.a = 0.0
		shockwave.global_position = target_pos
	if is_instance_valid(shadow_generator):
		shadow_generator.set_poly(poly)
		shadow_generator.show_shadow()
		if is_sky_drop:
			shadow_generator.jump_scale = current_sky_scale
			shadow_generator.shadows_offset = Vector2(7, 7)
			shadow_generator.shadow_opacity = 0.0
		else:
			shadow_generator.jump_scale = 1.0
			shadow_generator.shadows_offset = Vector2(3, 3)
			shadow_generator.shadow_opacity = 0.35
		shadow_generator.height_offset = 0.0

	bounce_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	bounce_tween.tween_method(
		_animate_bounce_step.bind(start_pos, target_pos, bounces, jump_magnification),
		0.0,
		1.0,
		duration
	)
	bounce_tween.finished.connect(
		_on_bounce_landed.bind(target_pos)
	)

func _animate_bounce_step(progress: float, start_pos: Vector2, target_pos: Vector2, bounces: int, jump_magnification: float) -> void:
	if not is_instance_valid(poly):
		return

	var current_ground: Vector2 = start_pos
	var current_jump_scale: float = 1.0
	var normalized_alt: float = 0.0
	var is_sky_drop: bool = start_pos.is_equal_approx(target_pos)
	var ground_factor: float = progress

	if is_sky_drop:
		current_ground = target_pos
		if bounces == 1:
			var fall_factor = pow(1.0 - progress, 2.5)
			current_jump_scale = 1.0 + (current_sky_scale - 1.0) * fall_factor
			normalized_alt = fall_factor
			if progress < 0.12:
				poly.modulate.a = clampf(progress / 0.12, 0.0, 1.0)
			else:
				poly.modulate.a = 1.0
		elif bounces == 3:
			if progress < 0.55:
				var u = progress / 0.55
				var fall_factor = pow(1.0 - u, 2.5)
				current_jump_scale = 1.0 + (current_sky_scale - 1.0) * fall_factor
				normalized_alt = fall_factor
				if u < 0.12:
					poly.modulate.a = clampf(u / 0.12, 0.0, 1.0)
				else:
					poly.modulate.a = 1.0
			elif progress < 0.82:
				poly.modulate.a = 1.0
				var v = (progress - 0.55) / 0.27
				var arc = 4.0 * v * (1.0 - v)
				current_jump_scale = 1.0 + (jump_magnification - 1.0) * 0.40 * arc
				normalized_alt = arc * 0.40
				if last_bounce_phase < 1:
					last_bounce_phase = 1
					_play_bounce_impact(0.85, false)
			else:
				poly.modulate.a = 1.0
				var w = (progress - 0.82) / 0.18
				var arc = 4.0 * w * (1.0 - w)
				current_jump_scale = 1.0 + (jump_magnification - 1.0) * 0.15 * arc
				normalized_alt = arc * 0.15
				if last_bounce_phase < 2:
					last_bounce_phase = 2
					_play_bounce_impact(0.55, false)
		else:
			# Default: 2 bounces
			# Stage 1 (0.0 to 0.68): rush in from behind the camera (huge -> normal)
			# Stage 2 (0.68 to 1.0): small ground settling rebound
			if progress < 0.68:
				var u = progress / 0.68
				var fall_factor = pow(1.0 - u, 2.5)
				current_jump_scale = 1.0 + (current_sky_scale - 1.0) * fall_factor
				normalized_alt = fall_factor
				if u < 0.12:
					poly.modulate.a = clampf(u / 0.12, 0.0, 1.0)
				else:
					poly.modulate.a = 1.0
			else:
				poly.modulate.a = 1.0
				var v = (progress - 0.68) / 0.32
				var arc = 4.0 * v * (1.0 - v)
				current_jump_scale = 1.0 + (jump_magnification - 1.0) * 0.35 * arc
				normalized_alt = arc * 0.35
				if last_bounce_phase < 1:
					last_bounce_phase = 1
					_play_bounce_impact(0.85, false)
	elif bounces == 1:
		ground_factor = progress
		var arc = 4.0 * progress * (1.0 - progress)
		current_jump_scale = 1.0 + (jump_magnification - 1.0) * arc
		normalized_alt = arc
	elif bounces == 3:
		# Discrete 3-bounce friction model:
		# Bounce 1 (progress in [0.0, 0.55)): steady high speed covering 64% of distance
		# Impact 1 (progress = 0.55): hits ground, audio + squash, floor friction cuts speed
		# Bounce 2 (progress in [0.55, 0.82)): steady medium speed covering next 24% of distance
		# Impact 2 (progress = 0.82): hits ground, audio + squash, floor friction cuts speed again
		# Bounce 3 (progress in [0.82, 1.0]): steady low speed covering final 12% of distance
		if progress < 0.55:
			var u = progress / 0.55
			ground_factor = u * 0.64
			var arc = 4.0 * u * (1.0 - u)
			current_jump_scale = 1.0 + (jump_magnification - 1.0) * arc
			normalized_alt = arc
		elif progress < 0.82:
			var v = (progress - 0.55) / 0.27
			ground_factor = 0.64 + v * 0.24
			var arc = 4.0 * v * (1.0 - v)
			current_jump_scale = 1.0 + (jump_magnification - 1.0) * 0.40 * arc
			normalized_alt = arc * 0.40
			if last_bounce_phase < 1:
				last_bounce_phase = 1
				_play_bounce_impact(0.85, false)
		else:
			var w = (progress - 0.82) / 0.18
			ground_factor = 0.88 + w * 0.12
			var arc = 4.0 * w * (1.0 - w)
			current_jump_scale = 1.0 + (jump_magnification - 1.0) * 0.15 * arc
			normalized_alt = arc * 0.15
			if last_bounce_phase < 2:
				last_bounce_phase = 2
				_play_bounce_impact(0.55, false)
	else:
		# Standard 2 bounces matching JumpPad / BouncePad
		# Discrete per-bounce friction model:
		# Bounce 1 (progress in [0.0, 0.65)): travels at steady high velocity covering 78% of distance
		# Impact 1 (progress = 0.65): strikes ground, audio + squash, floor friction cuts speed by ~48%
		# Bounce 2 (progress in [0.65, 1.0]): travels at steady lower velocity covering remaining 22% of distance
		if progress < 0.65:
			var u = progress / 0.65
			ground_factor = u * 0.78
			var arc = 4.0 * u * (1.0 - u)
			current_jump_scale = 1.0 + (jump_magnification - 1.0) * arc
			normalized_alt = arc
		else:
			var v = (progress - 0.65) / 0.35
			ground_factor = 0.78 + v * 0.22
			var arc = 4.0 * v * (1.0 - v)
			current_jump_scale = 1.0 + (jump_magnification - 1.0) * 0.35 * arc
			normalized_alt = arc * 0.35
			if last_bounce_phase < 1:
				last_bounce_phase = 1
				_play_bounce_impact(0.85, false)

	if not is_sky_drop:
		current_ground = start_pos.lerp(target_pos, clampf(ground_factor, 0.0, 1.0))

	# Ground position stays true to top-down floor plane
	global_position = current_ground
	poly.global_position = current_ground + Vector2(0, -normalized_alt * perspective_lift)
	
	# Scale swells towards camera/player, blended with elastic impact squash
	var effective_scale_x = current_jump_scale * impact_squash.x
	var effective_scale_y = current_jump_scale * impact_squash.y
	poly.scale = Vector2(effective_scale_x, effective_scale_y)

	if is_instance_valid(shadow_generator):
		shadow_generator.jump_scale = current_jump_scale
		var off_x = lerpf(3.0, 7.0, normalized_alt)
		var off_y = lerpf(3.0, 7.0, normalized_alt)
		shadow_generator.shadows_offset = Vector2(off_x, off_y)
		shadow_generator.height_offset = -normalized_alt * perspective_lift
		if is_sky_drop:
			var sky_shadow_alpha = clampf(1.0 - normalized_alt * 0.65, 0.2, 1.0) * poly.modulate.a
			shadow_generator.shadow_opacity = 0.35 * sky_shadow_alpha

func _play_bounce_impact(strength_factor: float = 1.0, is_final_landing: bool = false) -> void:
	# Deep punchy bounce sound matching Bounced.gd (pitch ~0.38 to 0.46)
	var pitch = lerpf(0.46, 0.38, clampf(strength_factor, 0.0, 1.2))
	var vol = -2.5 + strength_factor * 1.5
	play_bounce_sound(vol, pitch)

	if squash_tween and squash_tween.is_valid():
		squash_tween.kill()

	squash_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	if is_final_landing:
		# Multi-stage organic elastic settling ripple so it smoothly dampens into place without freezing
		squash_tween.tween_property(self, "impact_squash", Vector2(1.26, 0.76), 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		squash_tween.tween_property(self, "impact_squash", Vector2(0.94, 1.06), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		squash_tween.tween_property(self, "impact_squash", Vector2(1.03, 0.97), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		squash_tween.tween_property(self, "impact_squash", Vector2.ONE, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		# Mid-flight bounce squash
		var squash_x = 1.0 + 0.22 * strength_factor
		var squash_y = 1.0 - 0.18 * strength_factor
		squash_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
		squash_tween.tween_property(self, "impact_squash", Vector2(squash_x, squash_y), 0.04)
		squash_tween.tween_property(self, "impact_squash", Vector2.ONE, 0.22)

func _on_bounce_landed(target_pos: Vector2) -> void:
	if not is_instance_valid(self):
		return

	global_position = target_pos
	if is_instance_valid(poly):
		poly.global_position = target_pos
		poly.modulate.a = 1.0
	if is_instance_valid(shadow_generator):
		shadow_generator.jump_scale = 1.0
		shadow_generator.shadows_offset = Vector2(3, 3)
		shadow_generator.height_offset = 0.0
		shadow_generator.shadow_opacity = 0.35

	var remote_transform = get_node_or_null("RemoteTransform2D")
	if is_instance_valid(remote_transform):
		remote_transform.update_position = true

	is_bouncing_in = false

	if explode_on_destination:
		explode(destination_detonation_delay)
		return

	if is_instance_valid(ball_canvas):
		ball_canvas.layer = 130
	if is_instance_valid(poly):
		poly.z_index = 20

	_play_bounce_impact(1.2, true)

	if is_instance_valid(danger_circle):
		danger_circle.global_position = target_pos
		var dc_tw = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
		var target_alpha = 0.15
		dc_tw.tween_property(danger_circle, "modulate:a", target_alpha, 0.25)

	if is_instance_valid(detonation_area):
		detonation_area.monitoring = true

func play_bounce_sound(volume_db: float = -1.0, pitch: float = 0.42) -> void:
	var audio_stream = load("res://Assets/Sounds/dash.wav")
	if audio_stream:
		var sound = AudioStreamPlayer.new()
		sound.stream = audio_stream
		sound.bus = &"Master"
		sound.volume_db = volume_db
		sound.pitch_scale = pitch + randf_range(-0.03, 0.03)
		sound.process_mode = Node.PROCESS_MODE_PAUSABLE
		var parent_node = get_tree().current_scene
		if not is_instance_valid(parent_node):
			parent_node = get_tree().root
		parent_node.add_child(sound)
		sound.play()
		sound.finished.connect(sound.queue_free)

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		return
	
	if is_waiting_for_radius_trigger:
		var player = get_tree().get_first_node_in_group("player")
		if is_instance_valid(player) and not ("dead" in player and player.dead):
			if global_position.distance_to(player.global_position) <= 26.0:
				is_waiting_for_radius_trigger = false
				if bounce_in_on_start:
					bounce_in(global_position, global_position + bounce_from_offset, bounce_duration, bounce_count, max_jump_scale, explosion_timer, explode_on_destination, destination_detonation_delay)
				else:
					spawn_appearance()
		return
	
	if is_bouncing_in:
		return
	
	if not exploding and not is_exploded and not is_disappearing:
		idle_pulse_time += delta * 5.0
		var breath = 1.0 + sin(idle_pulse_time) * 0.02
		if is_instance_valid(poly):
			poly.scale = Vector2(breath * impact_squash.x, breath * impact_squash.y)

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
	
	if explosion_timer > 0.0:
		explosion_timer -= delta
	else:
		explode()
	
	if safe_timer > 0.0:
		safe_timer -= delta
	else:
		blink()

func explode(delay := 0.0):
	if exploding or is_exploded: return
	exploding = true
	
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
		if not is_instance_valid(self) or is_exploded:
			return

	if is_instance_valid(shadow_generator):
		shadow_generator.hide_shadow()
	
	play_explosion_sound()
	
	shape.disabled = false
	wave_shape.set_deferred("disabled", false)
	
	var camera = get_tree().get_first_node_in_group("camera")
	if is_instance_valid(camera) and camera.has_method("shake"):
		camera.shake(3.8, 22.0)

func play_explosion_sound() -> void:
	_play_layered_explosion_audio()
	
	if is_instance_valid(shadow_generator):
		shadow_generator.hide_shadow()
	
	if explode_tween and explode_tween.is_valid():
		explode_tween.kill()
	
	if tween and tween.is_valid():
		tween.kill()
	
	if is_instance_valid(danger_circle):
		var dc_tw = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
		dc_tw.tween_property(danger_circle, "modulate:a", 0.0, 0.04)

	# 1. Fireball / Flash core expanding and collapsing
	_spawn_explosion_core()

	# 2. Debris sparks shooting outward radially
	_spawn_explosion_shards()

	# 3. Expanding shockwave ring with dynamic tapering line width
	_animate_shockwaves()

	await explode_tween.finished
	exploded.emit()
	is_exploded = true
	exploding = false
	shape.disabled = true
	wave_shape.disabled = true
	if is_instance_valid(poly): poly.visible = false
	if is_instance_valid(danger_circle): danger_circle.modulate.a = 0.0
	if is_instance_valid(shockwave): shockwave.modulate.a = 0.0
	if is_instance_valid(shadow_generator):
		shadow_generator.hide_shadow()

func _play_layered_explosion_audio() -> void:
	var audio_stream = load("res://Assets/Sounds/dash.wav")
	if not audio_stream:
		return
		
	var parent_node = get_tree().current_scene
	if not is_instance_valid(parent_node):
		parent_node = get_tree().root

	# Layer 1: Deep sub bass impact rumble
	var sub_sound = AudioStreamPlayer.new()
	sub_sound.stream = audio_stream
	sub_sound.bus = &"Master"
	sub_sound.volume_db = 4.5
	sub_sound.pitch_scale = randf_range(0.20, 0.24)
	sub_sound.process_mode = Node.PROCESS_MODE_PAUSABLE
	parent_node.add_child(sub_sound)
	sub_sound.play()

	var sub_tw = sub_sound.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	sub_tw.tween_property(sub_sound, "pitch_scale", 0.05, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	sub_sound.finished.connect(sub_sound.queue_free)

	# Layer 2: Sharp detonation crack transient
	var crack_sound = AudioStreamPlayer.new()
	crack_sound.stream = audio_stream
	crack_sound.bus = &"Master"
	crack_sound.volume_db = -1.5
	crack_sound.pitch_scale = randf_range(1.2, 1.45)
	crack_sound.process_mode = Node.PROCESS_MODE_PAUSABLE
	parent_node.add_child(crack_sound)
	crack_sound.play()

	var crack_tw = crack_sound.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	crack_tw.tween_property(crack_sound, "pitch_scale", 0.35, 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	crack_sound.finished.connect(crack_sound.queue_free)

func _spawn_explosion_core() -> void:
	if not is_instance_valid(ball_canvas):
		return

	var core = Polygon2D.new()
	if is_instance_valid(shockwave) and not shockwave.points.is_empty():
		core.polygon = shockwave.points
	else:
		core.polygon = poly.polygon
	
	var base_color: Color = poly.color if is_instance_valid(poly) else Color("#f92672")
	core.color = Color.WHITE
	core.modulate = Color(1.3, 1.3, 1.3, 1.0)
	core.global_position = poly.global_position if is_instance_valid(poly) else global_position
	core.scale = Vector2(0.15, 0.15)
	core.z_index = 25
	ball_canvas.add_child(core)

	if is_instance_valid(poly):
		var p_tw = poly.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
		p_tw.tween_property(poly, "scale", Vector2(1.8, 1.8), 0.04)
		p_tw.parallel().tween_property(poly, "modulate:a", 0.0, 0.05)

	var core_tw = core.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	core_tw.set_parallel(true)
	core_tw.tween_property(core, "scale", Vector2(1.15, 1.15), 0.07).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	var tint_color = Color(base_color.r * 1.2, base_color.g * 1.2, base_color.b * 1.2, 0.95)
	core_tw.tween_property(core, "modulate", tint_color, 0.07)
	
	core_tw.chain().set_parallel(true)
	core_tw.tween_property(core, "scale", Vector2(0.35, 0.35), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	core_tw.tween_property(core, "modulate:a", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	core_tw.chain().tween_callback(core.queue_free)

func _animate_shockwaves() -> void:
	if not is_instance_valid(shockwave):
		return

	var base_color: Color = shockwave.modulate
	shockwave.scale = Vector2(0.15, 0.15)
	shockwave.modulate.a = 2.0
	shockwave.width = 4.0
	shockwave.global_position = poly.global_position if is_instance_valid(poly) else global_position

	explode_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	explode_tween.set_parallel(true)
	explode_tween.tween_property(shockwave, "scale", Vector2(1.5, 1.5), 0.25).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	explode_tween.tween_property(shockwave, "width", 0.4, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	explode_tween.tween_property(shockwave, "modulate:a", 0.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	if is_instance_valid(ball_canvas):
		var ripple = Line2D.new()
		ripple.points = shockwave.points
		ripple.closed = true
		ripple.width = 2.5
		ripple.modulate = Color(base_color, 1.5)
		ripple.global_position = shockwave.global_position
		ripple.scale = Vector2(0.1, 0.1)
		ripple.z_index = shockwave.z_index - 1
		ball_canvas.add_child(ripple)

		var rip_tw = ripple.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
		rip_tw.tween_interval(0.03)
		rip_tw.set_parallel(true)
		rip_tw.tween_property(ripple, "scale", Vector2(1.1, 1.1), 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		rip_tw.tween_property(ripple, "width", 0.3, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		rip_tw.tween_property(ripple, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		rip_tw.chain().tween_callback(ripple.queue_free)

func _spawn_explosion_shards() -> void:
	if not is_instance_valid(ball_canvas):
		return

	var global_node = get_node_or_null("/root/Global")
	var spawn_pos: Vector2 = poly.global_position if is_instance_valid(poly) else global_position
	var base_color: Color = poly.color if is_instance_valid(poly) else Color("#f92672")
	var alt_color: Color = Color("#fd971f")
	if is_instance_valid(global_node) and "current_theme_colors" in global_node and global_node.current_theme_colors.has("errorExtra"):
		alt_color = global_node.current_theme_colors["errorExtra"]

	var shard_count: int = 14
	var shard_diamond: PackedVector2Array = PackedVector2Array([
		Vector2(-2.5, 0),
		Vector2(0, -1.2),
		Vector2(2.5, 0),
		Vector2(0, 1.2)
	])

	for i in range(shard_count):
		var shard = Polygon2D.new()
		shard.polygon = shard_diamond
		shard.z_index = 28
		
		var c_pick = randf()
		if c_pick < 0.45:
			shard.color = base_color
		elif c_pick < 0.85:
			shard.color = alt_color
		else:
			shard.color = Color.WHITE

		var angle = (float(i) / float(shard_count)) * TAU + randf_range(-0.25, 0.25)
		var dir = Vector2.from_angle(angle)
		var speed = randf_range(65.0, 150.0)
		var travel_dist = dir * (speed * randf_range(0.20, 0.32))
		
		shard.global_position = spawn_pos + dir * randf_range(2.0, 6.0)
		shard.rotation = angle
		shard.scale = Vector2(1.4, 0.9)
		ball_canvas.add_child(shard)

		var duration = randf_range(0.24, 0.34)
		var s_tw = shard.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
		s_tw.set_parallel(true)
		s_tw.tween_property(shard, "global_position", shard.global_position + travel_dist, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		s_tw.tween_property(shard, "scale", Vector2.ZERO, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		s_tw.tween_property(shard, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		s_tw.chain().tween_callback(shard.queue_free)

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
	var global_node = get_node_or_null("/root/Global")
	var is_hatch = is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme()
	var theme_colors = global_node.current_theme_colors if is_instance_valid(global_node) and "current_theme_colors" in global_node else {}
	if is_hatch and color_key == "main":
		var c = color
		if is_instance_valid(poly):
			poly.color = c
		if is_instance_valid(shockwave):
			shockwave.modulate = Color(c, shockwave.modulate.a)
		if is_instance_valid(danger_circle):
			danger_circle.modulate = Color(c, danger_circle.modulate.a)
	elif not is_hatch and color_key == "error":
		var c = _get_explosion_ball_color(theme_colors, false)
		if is_instance_valid(poly):
			poly.color = c
		if is_instance_valid(shockwave):
			shockwave.modulate = Color(c, shockwave.modulate.a)
		if is_instance_valid(danger_circle):
			danger_circle.modulate = Color(c, danger_circle.modulate.a)

func _on_detonation_area_area_entered(area: Area2D) -> void:
	if Engine.is_editor_hint(): return
	if area == shockwave_area: return
	if exploding or is_exploded: return
	explode(detonation_delay)
