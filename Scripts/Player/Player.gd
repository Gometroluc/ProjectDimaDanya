class_name Player
extends CharacterBody2D

const PAPER_MAT: ShaderMaterial = preload("res://Assets/Textures/Paper/mat_paper_player.tres")
const HATCH_SHADER: Shader = preload("res://Shaders/hatch_pattern.gdshader")
const DASH_BUFFER_DURATION: float = 0.15
const SFX_POOL_SIZE: int = 8
const GHOST_POOL_SIZE: int = 14
const SQUARE_SCALE_MULTIPLIER: float = 0.9

@onready var visuals: Node2D = $Visuals
@onready var player_canvas: CanvasLayer = $PlayerCanvas
@onready var foreground_visuals: Node2D = $PlayerCanvas/ForegroundVisuals
@onready var shadows: Node2D = $Visuals/Shadows if has_node("Visuals/Shadows") else find_child("Shadows", true, false)
@onready var collider: CollisionShape2D = $Collider
@onready var hitbox: Area2D = $Hitbox
@onready var dash_sound: AudioStreamPlayer = $DashSound
@onready var direction_triangle: Polygon2D = $PlayerCanvas/ForegroundVisuals/DirectionTriangle
@onready var direction_triangle_shadow: Polygon2D = $Visuals/Shadows/DirectionTriangleShadow if has_node("Visuals/Shadows/DirectionTriangleShadow") else find_child("DirectionTriangleShadow", true, false)
@onready var bounce_pad_detection: Area2D = $BouncePadDetection
@onready var fsm: FiniteStateMachine = $FSM

var current_bounce_pad: Area2D = null
var current_jump_pad: Area2D = null
var current_teleporter: Area2D = null
var jump_scale: float = 1.0
var shadows_offset: Vector2 = Vector2(3, 3)
var friction: float = 5.3
var spin_dir: float = 1.0:
	set(val):
		if val != 0 and val != spin_dir:
			spin_dir = val
			if is_node_ready() and not dead:
				play_spin_switch_sound()
var direction: Vector2 = Vector2.ZERO
var absolute_direction: Vector2 = Vector2.ZERO
var spin_velocity: float = 0.08
var is_dashing: bool = false
var is_jumping: bool = false
var dead: bool = false
var last_wall_bounce_time: float = 0.0
var dash_buffer_timer: float = 0.0

var ghost_color: String = "inherit"
var ghost_opacity: float = 0.15
var ghost_timer: float = 0.0
var ghost_delay: float = 1.0 / 24.0

var is_kickflipping: bool = false
var kickflip_elapsed: float = 0.0
var kickflip_duration: float = 0.72
var kickflip_along_x: bool = true
var shape_base_transforms: Dictionary = {}
var _shape_nodes: Dictionary = {}
var _shadow_nodes: Dictionary = {}
var _circle_node: Node2D = null
var _circle_shadow_node: Node2D = null

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_tweens: Array[Tween] = []
var _sfx_pool_idx: int = 0

var _ghost_pool: Array[Polygon2D] = []
var _ghost_tweens: Array[Tween] = []
var _ghost_pool_idx: int = 0

var hatch_mat: ShaderMaterial = null
var landing_tween: Tween = null
var wall_bounce_tween: Tween = null
var current_spin_velocity: float = 0.0
var current_shape_index: int = 0
var shape_names: Array = ["Square", "Circle", "Triangle", "Star"]
var last_pan_time: float = 0.0
var cached_lavas: Array[TileMapLayer] = []
var _lavas_dirty: bool = true
var spawn_pos: Vector2 = Vector2.ZERO

@export var wall_bounce_multiplier: float = 0.45
@export var is_preview: bool = false


func _ready() -> void:
	add_to_group("player")
	_init_sfx_pool()
	_init_ghost_pool()
	_get_or_create_hatch_mat()

	if is_instance_valid(foreground_visuals):
		for shape in shape_names:
			var shape_node := foreground_visuals.get_node_or_null(shape) as Node2D
			if is_instance_valid(shape_node):
				if shape == "Square":
					shape_node.scale *= SQUARE_SCALE_MULTIPLIER
				_shape_nodes[shape] = shape_node
				shape_base_transforms[shape] = shape_node.transform
		_circle_node = _shape_nodes.get("Circle") as Node2D

	if is_instance_valid(shadows):
		for shape in shape_names:
			var shadow_node := shadows.get_node_or_null(shape + "Shadow") as Node2D
			if is_instance_valid(shadow_node):
				if shape == "Square":
					shadow_node.scale *= SQUARE_SCALE_MULTIPLIER
				_shadow_nodes[shape] = shadow_node
		_circle_shadow_node = _shadow_nodes.get("Circle") as Node2D

	spawn_pos = global_position
	Global.start_pos = global_position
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

	var tree := get_tree()
	if tree:
		if not tree.node_added.is_connected(_on_tree_node_changed):
			tree.node_added.connect(_on_tree_node_changed)
		if not tree.node_removed.is_connected(_on_tree_node_changed):
			tree.node_removed.connect(_on_tree_node_changed)

	var curr_scene := get_tree().current_scene
	var scene_p := curr_scene.scene_file_path if is_instance_valid(curr_scene) else ""
	var is_infinite := ("Infinite" in scene_p)
	if not is_preview:
		if not is_infinite and not Global.theme_locked:
			Global.pick_next_shape_for_level(scene_p)
	current_shape_index = Global.current_shape_index
	set_shape(shape_names[current_shape_index], true)

	set_collision_mask_value(1, true)
	set_collision_mask_value(5, true)

	visuals.scale = Vector2.ZERO
	visuals.modulate.a = 0.0
	var spawn_tween := create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	spawn_tween.tween_property(visuals, "scale", Vector2.ONE, 0.6)
	spawn_tween.tween_property(visuals, "modulate:a", 1.0, 0.5)

func _get_shape_base_scale(shape_name: String) -> Vector2:
	var base_xform: Transform2D = shape_base_transforms.get(shape_name, Transform2D.IDENTITY)
	return base_xform.get_scale()

func _init_sfx_pool() -> void:
	if not is_instance_valid(dash_sound):
		return
	_sfx_pool.resize(SFX_POOL_SIZE)
	_sfx_tweens.resize(SFX_POOL_SIZE)
	for i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.stream = dash_sound.stream
		p.bus = dash_sound.bus
		add_child(p)
		_sfx_pool[i] = p
		_sfx_tweens[i] = null

func _acquire_sfx_player() -> int:
	if _sfx_pool.is_empty():
		return -1
	var idx := _sfx_pool_idx
	_sfx_pool_idx = (_sfx_pool_idx + 1) % SFX_POOL_SIZE
	var tw := _sfx_tweens[idx]
	if tw != null and tw.is_valid():
		tw.kill()
	_sfx_tweens[idx] = null
	var p := _sfx_pool[idx]
	if is_instance_valid(dash_sound) and p.stream != dash_sound.stream:
		p.stream = dash_sound.stream
	return idx

func _play_pooled_sfx(volume_db: float, pitch_scale: float) -> void:
	var idx := _acquire_sfx_player()
	if idx == -1:
		return
	var p := _sfx_pool[idx]
	p.volume_db = volume_db
	p.pitch_scale = pitch_scale
	p.play()

func _init_ghost_pool() -> void:
	var parent_node: Node = player_canvas if is_instance_valid(player_canvas) else get_parent()
	if not is_instance_valid(parent_node):
		return
	_ghost_pool.resize(GHOST_POOL_SIZE)
	_ghost_tweens.resize(GHOST_POOL_SIZE)
	for i in GHOST_POOL_SIZE:
		var g := Polygon2D.new()
		g.visible = false
		g.z_index = -5 if is_instance_valid(player_canvas) else 0
		parent_node.add_child.call_deferred(g)
		_ghost_pool[i] = g
		_ghost_tweens[i] = null

func _get_or_create_hatch_mat() -> ShaderMaterial:
	if hatch_mat == null:
		hatch_mat = ShaderMaterial.new()
		hatch_mat.shader = HATCH_SHADER
		hatch_mat.set_shader_parameter("transparent_bg", true)
	hatch_mat.set_shader_parameter("stripe_interval", 2)
	hatch_mat.set_shader_parameter("direction", 3)
	return hatch_mat

func _on_hatch_theme_changed(_is_hatch: bool) -> void:
	_update_style(Global.current_style)

func _on_theme_color_changed(color_key: String, color: Color) -> void:
	if Global.current_style == "paper":
		if color_key == "subAlt":
			for sh in _shadow_nodes.values():
				if is_instance_valid(sh):
					sh.color = color
			if is_instance_valid(direction_triangle_shadow):
				direction_triangle_shadow.color = color
		return
	if color_key == "main":
		for s in _shape_nodes.values():
			if is_instance_valid(s):
				s.color = color
	elif color_key == "error":
		if is_instance_valid(direction_triangle):
			direction_triangle.color = color
	elif color_key == "subAlt":
		if is_instance_valid(shadows) and shadows.has_method("update_shadow_style"):
			shadows.update_shadow_style()

func _update_style(style: String) -> void:
	var mat: Material = null
	if style == "paper":
		mat = PAPER_MAT
	elif style == "default" or style == "hatched":
		if Global.has_method("is_hatch_theme") and Global.is_hatch_theme():
			mat = _get_or_create_hatch_mat()
	if is_instance_valid(foreground_visuals):
		for child in foreground_visuals.get_children():
			if child is CanvasItem:
				child.material = mat
				if style == "paper":
					if child == direction_triangle:
						child.color = Color(0.85, 0.22, 0.18, 1.0)
					else:
						child.color = Color(1.0, 0.985, 0.91, 1.0)
				elif style == "default" or style == "hatched":
					if child == direction_triangle:
						child.color = Global.current_theme_colors.get("error", Color.RED)
					else:
						child.color = Global.current_theme_colors.get("main", Color.WHITE)
	if is_instance_valid(shadows) and shadows.has_method("update_shadow_style"):
		shadows.update_shadow_style()
	if not (Global.has_method("is_hatch_theme") and Global.is_hatch_theme()):
		if is_instance_valid(direction_triangle_shadow):
			direction_triangle_shadow.material = null

func _process(delta: float) -> void:
	if dash_buffer_timer > 0.0:
		dash_buffer_timer = maxf(0.0, dash_buffer_timer - delta)

	if velocity != Vector2.ZERO:
		absolute_direction = velocity.normalized()

	var pre_velocity := velocity
	move_and_slide()
	_handle_wall_bounce(pre_velocity)

	_update_kickflip(delta)
	shadows.update_shadows(shadows_offset, delta)

func _handle_wall_bounce(pre_velocity: Vector2) -> void:
	if dead:
		return
	if get_slide_collision_count() > 0 and pre_velocity.length_squared() > 400.0:
		var current_time := Time.get_ticks_msec() * 0.001
		if current_time - last_wall_bounce_time < 0.14:
			return

		var collision := get_slide_collision(0)
		var normal := collision.get_normal()

		if pre_velocity.dot(normal) < -5.0:
			last_wall_bounce_time = current_time
			dash_buffer_timer = 0.0
			var bounce_speed := clampf(pre_velocity.length() * wall_bounce_multiplier, 35.0, 140.0)
			velocity = pre_velocity.bounce(normal).normalized() * bounce_speed
			play_wall_bounce_effect(normal)

func play_kickflip_sound() -> void:
	var idx := _acquire_sfx_player()
	if idx == -1:
		return
	var flip_snd := _sfx_pool[idx]
	flip_snd.volume_db = -7.0
	var base_pitch := randf_range(1.2, 1.32)
	flip_snd.pitch_scale = base_pitch
	flip_snd.play()

	var tw := flip_snd.create_tween()
	tw.tween_property(flip_snd, "pitch_scale", base_pitch * 1.24, kickflip_duration * 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(flip_snd, "pitch_scale", base_pitch * 0.94, kickflip_duration * 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_sfx_tweens[idx] = tw

func try_kickflip(chance: float = 0.5) -> void:
	if dead or is_preview or randf() > chance:
		return

	_reset_kickflip()

	kickflip_along_x = randf() < 0.5
	kickflip_elapsed = 0.0
	is_kickflipping = true
	play_kickflip_sound()

func _update_kickflip(delta: float) -> void:
	if not is_kickflipping:
		return

	kickflip_elapsed += delta
	var t := clampf(kickflip_elapsed / kickflip_duration, 0.0, 1.0)
	if t >= 1.0:
		_reset_kickflip()
		return

	var flip_scale := maxf(0.06, absf(cos(t * PI)))
	var perp_scale := 1.0 + 0.1 * sin(t * PI)

	var active_shape_name: String = shape_names[current_shape_index]
	var active_shape: Node2D = _shape_nodes.get(active_shape_name)
	if is_instance_valid(active_shape):
		var local_scale := Vector2(flip_scale, perp_scale) if kickflip_along_x else Vector2(perp_scale, flip_scale)
		active_shape.scale = _get_shape_base_scale(active_shape_name) * local_scale

func _reset_kickflip() -> void:
	if not is_kickflipping:
		return
	is_kickflipping = false
	kickflip_elapsed = 0.0
	for shape in _shape_nodes:
		var s: Node2D = _shape_nodes[shape]
		if is_instance_valid(s):
			s.scale = _get_shape_base_scale(shape)

func play_landing_effect() -> void:
	if dead:
		return
	_reset_kickflip()
	if is_instance_valid(visuals):
		if landing_tween and landing_tween.is_valid():
			landing_tween.kill()
		if wall_bounce_tween and wall_bounce_tween.is_valid():
			wall_bounce_tween.kill()
		landing_tween = visuals.create_tween()
		landing_tween.tween_property(visuals, "scale", Vector2(1.28, 0.76), 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		landing_tween.tween_property(visuals, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	_play_pooled_sfx(-8.0, randf_range(0.85, 1.05))

func play_wall_bounce_effect(normal: Vector2) -> void:
	if not is_instance_valid(visuals):
		return
	if wall_bounce_tween and wall_bounce_tween.is_valid():
		wall_bounce_tween.kill()
	if landing_tween and landing_tween.is_valid():
		landing_tween.kill()

	visuals.position = Vector2.ZERO

	if is_jumping:
		spin_dir = -spin_dir
		current_spin_velocity = -current_spin_velocity
	else:
		var base_scale := Vector2.ONE * jump_scale
		var squash_target := (Vector2(0.72, 1.28) if absf(normal.x) > absf(normal.y) else Vector2(1.28, 0.72)) * jump_scale

		wall_bounce_tween = visuals.create_tween()
		wall_bounce_tween.tween_property(visuals, "scale", squash_target, 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		wall_bounce_tween.tween_property(visuals, "scale", base_scale, 0.26).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	_play_pooled_sfx(-10.0, randf_range(1.6, 1.9))

func apply_friction(delta: float) -> void:
	velocity = velocity.lerp(Vector2.ZERO, friction * delta)

func apply_spinning(delta: float) -> void:
	current_spin_velocity = lerpf(current_spin_velocity, spin_velocity * spin_dir, clampf(12.0 * delta, 0.0, 1.0))
	visuals.rotation += current_spin_velocity * (delta * 60.0)
	direction = Vector2.from_angle(visuals.rotation)

	if is_instance_valid(_circle_node):
		_circle_node.global_rotation = 0.0
	if is_instance_valid(_circle_shadow_node):
		_circle_shadow_node.global_rotation = 0.0

func _unhandled_input(event: InputEvent) -> void:
	if is_preview:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			if is_instance_valid(Global) and Global.has_method("reload_scene_smooth"):
				Global.reload_scene_smooth()
			else:
				get_tree().reload_current_scene()
		elif event.keycode == KEY_1:
			current_shape_index = (current_shape_index + 1) % shape_names.size()
			Global.current_shape_index = current_shape_index
			set_shape(shape_names[current_shape_index])
			_play_pooled_sfx(-8.0, randf_range(1.8, 2.2))
		elif event.keycode == KEY_2:
			if Global.has_method("cycle_theme"):
				Global.cycle_theme()
				_play_pooled_sfx(-2.0, randf_range(0.3, 0.4))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE:
		if Global.has_method("toggle_style"):
			Global.toggle_style()

func get_active_players() -> Array[Node]:
	var tree := get_tree()
	if not tree:
		return []
	var result: Array[Node] = []
	for p in tree.get_nodes_in_group("player"):
		if is_instance_valid(p) and not p.is_queued_for_deletion() and not ("is_preview" in p and p.is_preview):
			result.append(p)
	return result

func is_two_player_mode() -> bool:
	return get_active_players().size() >= 2

func get_player_index() -> int:
	return get_active_players().find(self)

func _is_key_event(event: InputEvent, target_key: Key) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		return event.keycode == target_key or event.physical_keycode == target_key
	return false

func is_dash_input_pressed() -> bool:
	if is_two_player_mode():
		var idx := get_player_index()
		if idx == 0:
			return Input.is_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_W)
		elif idx == 1:
			return Input.is_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_UP)
		return false
	return Input.is_action_pressed("dash")

func is_dash_event_just_pressed(event: InputEvent) -> bool:
	if is_two_player_mode():
		var idx := get_player_index()
		if idx == 0:
			return _is_key_event(event, KEY_W)
		elif idx == 1:
			return _is_key_event(event, KEY_UP)
		return false
	return event.is_action_pressed("dash")

func handle_rotation_input(event: InputEvent) -> void:
	if dead or is_preview:
		return

	if is_two_player_mode():
		var idx := get_player_index()
		if idx == 0:
			if _is_key_event(event, KEY_A):
				spin_dir = -1.0
			elif _is_key_event(event, KEY_D):
				spin_dir = 1.0
			elif _is_key_event(event, KEY_S):
				spin_dir = -spin_dir
		elif idx == 1:
			if _is_key_event(event, KEY_LEFT):
				spin_dir = -1.0
			elif _is_key_event(event, KEY_RIGHT):
				spin_dir = 1.0
			elif _is_key_event(event, KEY_DOWN):
				spin_dir = -spin_dir
		return

	var current_time := Time.get_ticks_msec() * 0.001

	if event is InputEventPanGesture:
		if absf(event.delta.x) > 0.15 or absf(event.delta.y) > 0.15:
			if current_time - last_pan_time > 0.15:
				last_pan_time = current_time
				if absf(event.delta.x) > absf(event.delta.y):
					spin_dir = 1.0 if event.delta.x > 0 else -1.0
				else:
					spin_dir = 1.0 if event.delta.y > 0 else -1.0
			return

	if event.is_action_pressed("change_dir"):
		spin_dir = -spin_dir
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
			if current_time - last_pan_time > 0.15:
				last_pan_time = current_time
				spin_dir = -spin_dir
			return
		match event.button_index:
			MOUSE_BUTTON_XBUTTON2:
				spin_dir = 1
				return
			MOUSE_BUTTON_XBUTTON1:
				spin_dir = -1
				return
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_A or event.keycode == KEY_LEFT:
			spin_dir = -1.0
		elif event.keycode == KEY_D or event.keycode == KEY_RIGHT:
			spin_dir = 1.0
	elif event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_LEFT_X:
			if absf(event.axis_value) > 0.35 and current_time - last_pan_time > 0.12:
				last_pan_time = current_time
				spin_dir = 1.0 if event.axis_value > 0.0 else -1.0
	elif event.is_action_pressed("ui_left"):
		spin_dir = -1.0
	elif event.is_action_pressed("ui_right"):
		spin_dir = 1.0

func play_spin_switch_sound() -> void:
	var idx := _acquire_sfx_player()
	if idx == -1:
		return
	var switch_snd := _sfx_pool[idx]
	switch_snd.volume_db = -12.0 if is_preview else -6.0
	var start_pitch: float = 1.1 if spin_dir > 0 else 1.5
	var target_pitch: float = 1.5 if spin_dir > 0 else 1.1

	switch_snd.pitch_scale = start_pitch
	switch_snd.play()

	var tw := switch_snd.create_tween()
	tw.tween_property(switch_snd, "pitch_scale", target_pitch, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_sfx_tweens[idx] = tw

func kill() -> void:
	dash_buffer_timer = 0.0
	if not dead and not is_preview:
		fsm.change_state(fsm.dead)

func respawn() -> void:
	dash_buffer_timer = 0.0
	_reset_kickflip()
	global_position = spawn_pos
	velocity = Vector2.ZERO
	friction = 5.3
	spin_dir = 1
	is_jumping = false
	is_dashing = false
	dead = false
	jump_scale = 1.0
	shadows_offset = Vector2(3, 3)
	if is_instance_valid(player_canvas):
		player_canvas.layer = 135
	set_collision_mask_value(1, true)
	set_collision_mask_value(5, true)
	current_spin_velocity = 0.0
	visuals.rotation = randf_range(0.0, TAU)
	visuals.position = Vector2.ZERO
	direction = Vector2.from_angle(visuals.rotation)

	if is_instance_valid(shadows):
		if shadows.has_method("update_shadow_style"):
			shadows.update_shadow_style()
		else:
			shadows.modulate.a = shadows.shadow_opacity

	var lvl := get_tree().current_scene
	if is_instance_valid(lvl) and "is_level_completed" in lvl and lvl.is_level_completed:
		return
	if is_instance_valid(lvl) and lvl.has_method("reset_timer"):
		lvl.reset_timer()
		shadows.update_shadows(shadows_offset, 0.0)

	if visuals:
		visuals.scale = Vector2.ZERO
		visuals.modulate.a = 0.0
		var spawn_tween := create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		spawn_tween.tween_property(visuals, "scale", Vector2.ONE, 0.6)
		spawn_tween.tween_property(visuals, "modulate:a", 1.0, 0.5)

	fsm.change_state(fsm.idle)

func set_shape(shape_name: String, skip_tween: bool = false) -> void:
	_reset_kickflip()
	var active_shape: Node2D = null

	for shape in shape_names:
		var is_active: bool = (shape == shape_name)
		var s: Node2D = _shape_nodes.get(shape)
		if is_instance_valid(s):
			s.visible = is_active
			if is_active:
				active_shape = s
			else:
				s.scale = _get_shape_base_scale(shape)
		var sh: Node2D = _shadow_nodes.get(shape)
		if is_instance_valid(sh):
			sh.visible = is_active

	if active_shape:
		var base_scale := _get_shape_base_scale(shape_name)
		if skip_tween:
			active_shape.scale = base_scale
		else:
			var t := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CIRC)
			t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			t.tween_property(active_shape, "scale", base_scale * 0.7, 0.05)
			t.set_trans(Tween.TRANS_ELASTIC)
			t.tween_property(active_shape, "scale", base_scale, 0.6)

	if is_instance_valid(shadows) and shadows.has_method("update_shadows"):
		shadows.update_shadows(shadows_offset, 0.0)

func update_ghost(delta: float) -> void:
	ghost_timer += delta
	if ghost_timer >= ghost_delay:
		ghost_timer = 0.0
		spawn_ghost()

func spawn_ghost() -> void:
	if not Global.dash_trail_enabled or Global.current_style != "default" or _ghost_pool.is_empty():
		return
	var active_shape_name: String = shape_names[current_shape_index]
	var active_shape: Polygon2D = _shape_nodes.get(active_shape_name) as Polygon2D
	if not is_instance_valid(active_shape):
		return

	var idx := _ghost_pool_idx
	_ghost_pool_idx = (_ghost_pool_idx + 1) % GHOST_POOL_SIZE
	var ghost := _ghost_pool[idx]
	if not is_instance_valid(ghost):
		return

	var prev_tw := _ghost_tweens[idx]
	if prev_tw != null and prev_tw.is_valid():
		prev_tw.kill()

	ghost.polygon = active_shape.polygon

	var target_color_key := ghost_color
	if target_color_key == "inherit":
		target_color_key = "main"

	if Global.current_theme_colors.has(target_color_key):
		ghost.color = Global.current_theme_colors[target_color_key]
	else:
		ghost.color = active_shape.color

	if not is_instance_valid(player_canvas):
		ghost.z_index = active_shape.z_index - 1
	ghost.global_transform = active_shape.global_transform
	ghost.modulate.a = ghost_opacity
	ghost.visible = true

	var t := ghost.create_tween()
	t.tween_property(ghost, "modulate:a", 0.0, 0.4).set_trans(Tween.TRANS_SINE)
	t.tween_callback(ghost.hide)
	_ghost_tweens[idx] = t

func check_collisions() -> bool:
	if dead:
		return false
	for i in bounce_pad_detection.get_overlapping_areas():
		if i.is_in_group("teleporter"):
			if not is_jumping or fsm.current_state == fsm.bounced:
				current_teleporter = i
				current_bounce_pad = null
				fsm.change_state(fsm.teleporting)
			return true
		if i.is_in_group("jump_pad"):
			if not is_jumping or fsm.current_state == fsm.bounced:
				current_jump_pad = i
				current_bounce_pad = null
				dash_buffer_timer = 0.0
				current_jump_pad.activate_pad(self)
				fsm.change_state(fsm.jumped)
				try_kickflip(0.5)
			return true
		elif i.is_in_group("bounce_pad"):
			if i != current_bounce_pad:
				current_bounce_pad = i
				current_jump_pad = null
				current_bounce_pad.activate_pad(self)
				fsm.change_state(fsm.bounced)
			return true
	current_bounce_pad = null
	current_jump_pad = null
	return false

func _exit_tree() -> void:
	var tree := get_tree()
	if tree:
		if tree.node_added.is_connected(_on_tree_node_changed):
			tree.node_added.disconnect(_on_tree_node_changed)
		if tree.node_removed.is_connected(_on_tree_node_changed):
			tree.node_removed.disconnect(_on_tree_node_changed)

func _on_tree_node_changed(node: Node) -> void:
	if node is TileMapLayer and node.name.begins_with("Lava"):
		_lavas_dirty = true

func _update_cached_lavas() -> void:
	cached_lavas.clear()
	var tree := get_tree()
	if not tree:
		return
	for group_name in ["lava", "enemy"]:
		for n in tree.get_nodes_in_group(group_name):
			if n is TileMapLayer and n.name.begins_with("Lava") and not cached_lavas.has(n):
				cached_lavas.append(n)
	_lavas_dirty = false

func check_lava_death() -> bool:
	if dead or is_jumping:
		return false
	var lvl := get_tree().current_scene
	if is_instance_valid(lvl) and lvl.has_method("is_point_in_lava"):
		if lvl.is_point_in_lava(global_position):
			return true
	if _lavas_dirty:
		_update_cached_lavas()
	for lava in cached_lavas:
		if is_instance_valid(lava):
			var local_pos := lava.to_local(global_position)
			var map_pos := lava.local_to_map(local_pos)
			if lava.get_cell_source_id(map_pos) != -1:
				return true
	return false
