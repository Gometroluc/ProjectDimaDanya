extends State

var jump_timer: float = 0.8
var jump_velocity: float = 180.0
var tween: Tween = null

func enter():
	player.spin_velocity = 0.08
	player.is_jumping = true
	player.friction = 2.0
	player.ghost_opacity = 0.06
	jump_timer = 0.8
	
	if is_instance_valid(player.player_canvas):
		player.player_canvas.layer = 145
	
	player.set_collision_mask_value(1, false)
	player.set_collision_mask_value(5, true)
	
	player.velocity = jump_velocity * player.absolute_direction
	
	player.dash_sound.pitch_scale = randf_range(1.2, 1.4)
	player.dash_sound.volume_db = -2.0
	player.dash_sound.play()
	
	if tween and tween.is_valid():
		tween.kill()
	if player.landing_tween and player.landing_tween.is_valid():
		player.landing_tween.kill()
	if player.wall_bounce_tween and player.wall_bounce_tween.is_valid():
		player.wall_bounce_tween.kill()
		
	tween = create_tween()
	
	tween.tween_property(player.visuals, "scale", Vector2(1.8, 1.8), 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(player, "jump_scale", 1.8, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(player, "shadows_offset", Vector2(7, 7), 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	
	tween.tween_property(player.visuals, "scale", Vector2.ONE, 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(player, "jump_scale", 1.0, 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(player, "shadows_offset", Vector2(3, 3), 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	
	if player.current_jump_pad and player.current_jump_pad.has_node("PadCanvas/Polygon"):
		var pad_poly = player.current_jump_pad.get_node("PadCanvas/Polygon")
		var pad_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
		pad_tween.tween_property(pad_poly, "scale", Vector2(1.3, 1.3), 0.05)
		pad_tween.tween_property(pad_poly, "scale", Vector2.ONE, 0.5)

func update_process(delta: float):
	if jump_timer > 0.0:
		jump_timer -= delta
	else:
		player.is_jumping = false
		player.set_collision_mask_value(1, true)
		if not player.check_collisions():
			fsm.change_state(fsm.idle)
			player.play_landing_effect()
		return
	
	player.apply_spinning(delta)
	player.apply_friction(delta)
	player.update_ghost(delta)

func handle_input(event: InputEvent):
	player.handle_rotation_input(event)

func exit():
	if tween and tween.is_valid():
		tween.kill()
	if is_instance_valid(player.player_canvas):
		player.player_canvas.layer = 135
	player.set_collision_mask_value(1, true)
	player.visuals.scale = Vector2.ONE
	player.ghost_opacity = 0.15
	player.friction = 5.3
	player.is_jumping = false
	var fg = player.get_node_or_null("PlayerCanvas/ForegroundVisuals")
	if fg:
		fg.scale = Vector2.ONE
	player.jump_scale = 1.0
	player.shadows_offset = Vector2(3, 3)
