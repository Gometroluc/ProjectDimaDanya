extends State

var dash_velocity: float = 180.0
var dash_timer: float = 0.4
var tween: Tween = null

func enter():
	player.spin_velocity = 0.04
	player.is_dashing = true
	player.jumped = false
	dash_timer = 0.4
	player.velocity = dash_velocity * player.direction
	player.dash_sound.pitch_scale = randf_range(0.6, 0.7)
	player.dash_sound.play()
	
	if tween and tween.is_valid():
		tween.kill()
		
	tween = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	
	tween.tween_property(player, "shadows_offset", Vector2(5,5), 0.1)
	tween.parallel().tween_property(player.visuals, "scale", Vector2(1.15,0.85), 0.1)
	tween.parallel().tween_property(player.direction_triangle, "offset:x", 4, 0.1)
	
	tween.tween_property(player, "shadows_offset", Vector2(3,3), 0.3)
	tween.parallel().tween_property(player.visuals, "scale", Vector2.ONE, 0.1)
	
	tween.parallel().tween_property(player.direction_triangle, "offset:x", -5.0, 0.2)
	tween.tween_property(player.direction_triangle, "offset:x", 0.0, 0.15)

var ghost_timer: float = 0.0

func update_process(delta: float):
	if dash_timer > 0.0:
		dash_timer -= delta
		ghost_timer += delta
		if ghost_timer >= 0.05:
			ghost_timer = 0.0
			spawn_ghost()
	else:
		fsm.change_state(fsm.idle)
		
	player.apply_spinning(delta)
	player.apply_friction(delta)
	player.check_pads_collisions(true)
	
	for i in player.hitbox.get_overlapping_bodies():
		if i.is_in_group('enemy'):
			if not player.dead:
				fsm.change_state(fsm.dead)

@export_range(0.0, 1.0) var ghost_opacity: float = 0.4
@export_enum("inherit", "bg", "main", "sub", "subAlt", "text", "error", "errorExtra", "colorfulError", "colorfulErrorExtra", "caret") var ghost_color: String = "inherit"

func spawn_ghost() -> void:
	var active_shape_name = player.shape_names[player.current_shape_index]
	if not player.foreground_visuals.has_node(active_shape_name): return
	var active_shape = player.foreground_visuals.get_node(active_shape_name)
	
	var ghost = Polygon2D.new()
	ghost.polygon = active_shape.polygon
	
	var target_color_key = ghost_color
	
	if target_color_key == "inherit":
		for key in Global.BASE_REFERENCE_COLORS.keys():
			var base_c = Global.BASE_REFERENCE_COLORS[key]
			if active_shape.color.is_equal_approx(base_c) or (
				abs(active_shape.color.r - base_c.r) < 0.05 and
				abs(active_shape.color.g - base_c.g) < 0.05 and
				abs(active_shape.color.b - base_c.b) < 0.05
			):
				target_color_key = key
				break
				
	if Global.current_theme_colors.has(target_color_key):
		ghost.color = Global.current_theme_colors[target_color_key]
	else:
		ghost.color = active_shape.color
	
	ghost.z_index = active_shape.z_index - 1
	var canvas_layer = get_tree().get_first_node_in_group("shadow_tilemaps")
	if canvas_layer:
		canvas_layer.add_child(ghost)
	else:
		player.get_parent().add_child(ghost)
	ghost.global_transform = active_shape.global_transform
	
	ghost.modulate.a = ghost_opacity
	
	var t = ghost.create_tween()
	t.tween_property(ghost, "modulate:a", 0.0, 0.4).set_trans(Tween.TRANS_SINE)
	t.tween_callback(ghost.queue_free)

func handle_input(event: InputEvent):
	if event.is_action_pressed("ui_left"):
		player.spin_dir = -1
	if event.is_action_pressed("ui_right"):
		player.spin_dir = 1
	if event.is_action_pressed("change_dir"):
		player.spin_dir = -player.spin_dir
	if event.is_action_pressed("dash"):
		if player.is_on_jump_pad:
			player.check_pads_collisions()
			player.jumped = true
			fsm.change_state(fsm.jumped)

func exit():
	if tween and tween.is_valid():
		tween.kill()
