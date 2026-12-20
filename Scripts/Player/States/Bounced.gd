extends State

var bounce_velocity: float = 200.0
var bounce_timer: float = 0.6
var target_dir: Vector2 = Vector2.ZERO
var tween: Tween = null

func enter():
	Haptics.play("click")
	
	player.spin_velocity = 0.04
	player.is_jumping = true
	bounce_timer = 0.6
	
	if is_instance_valid(player.player_canvas):
		player.player_canvas.layer = 145
	
	player.set_collision_mask_value(1, true)
	player.set_collision_mask_value(5, true)
	
	var pad = player.current_bounce_pad
	var normal = Vector2.UP.rotated(pad.rotation)
	target_dir = player.absolute_direction.bounce(normal).normalized()
	
	player.velocity = bounce_velocity * target_dir
	
	player.dash_sound.pitch_scale = randf_range(0.35, 0.45)
	player.dash_sound.volume_db = -1.0
	player.dash_sound.play()
	
	if tween and tween.is_valid():
		tween.kill()
	if player.landing_tween and player.landing_tween.is_valid():
		player.landing_tween.kill()
		
	tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	
	tween.tween_property(player, "shadows_offset", Vector2(4, 4), 0.05)
	tween.parallel().tween_property(player.visuals, "scale", Vector2(1.2, 0.8), 0.05)
	
	tween.tween_property(player, "shadows_offset", Vector2(3, 3), 0.4)
	tween.parallel().tween_property(player.visuals, "scale", Vector2.ONE, 0.4)
	
	if player.current_bounce_pad and player.current_bounce_pad.has_node("PadCanvas/Visuals"):
		var pad_visuals = player.current_bounce_pad.get_node("PadCanvas/Visuals")
		var pad_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
		pad_tween.tween_property(pad_visuals, "scale", Vector2(1.2, 0.3), 0.05)
		pad_tween.tween_property(pad_visuals, "scale", Vector2.ONE, 0.5)

func update_process(delta: float):
	if bounce_timer > 0.0:
		bounce_timer -= delta
	else:
		fsm.change_state(fsm.idle)
		return
		
	player.apply_spinning(delta)
	player.apply_friction(delta)
	player.check_collisions()
	player.update_ghost(delta)

func handle_input(event: InputEvent):
	if is_instance_valid(player) and not player.dead and player.is_dash_event_just_pressed(event):
		player.dash_buffer_timer = player.DASH_BUFFER_DURATION
	player.handle_rotation_input(event)

func exit():
	if tween and tween.is_valid():
		tween.kill()
	player.is_jumping = false
	player.set_collision_mask_value(1, true)
	if is_instance_valid(player.player_canvas):
		player.player_canvas.layer = 135
	player.visuals.scale = Vector2.ONE
	var fg = player.get_node_or_null("PlayerCanvas/ForegroundVisuals")
	if fg:
		fg.scale = Vector2(0.28, 0.28)
	player.jump_scale = 1.0
	player.shadows_offset = Vector2(3, 3)
