extends State

var jump_timer: float = 0.8
var jump_velocity: float = 80.0
var tween: Tween = null

func enter():
	player.spin_velocity = 0.08
	player.is_jumping = true
	jump_timer = 0.8
	
	if player.jumped:
		player.velocity = jump_velocity * player.absolute_direction
	
	player.dash_sound.pitch_scale = randf_range(1.2, 1.4)
	player.dash_sound.volume_db = -2.0
	player.dash_sound.play()
	
	if tween and tween.is_valid():
		tween.kill()
		
	tween = create_tween()
	
	# Jump UP
	tween.tween_property(player.visuals, "scale", Vector2(1.8, 1.8), 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(player, "jump_scale", 1.8, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	
	# Fall DOWN
	tween.tween_property(player.visuals, "scale", Vector2.ONE, 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(player, "jump_scale", 1.0, 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	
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
		fsm.change_state(fsm.idle)
	
	player.apply_spinning(delta)
	# Player keeps their current velocity but applies friction slightly slower in air
	player.velocity = player.velocity.move_toward(Vector2.ZERO, player.friction * 0.5 * delta)

func handle_input(event: InputEvent):
	if event.is_action_pressed("ui_left"):
		player.spin_dir = -1
	if event.is_action_pressed("ui_right"):
		player.spin_dir = 1
	if event.is_action_pressed("change_dir"):
		player.spin_dir = -player.spin_dir
	if event.is_action_pressed("dash"):
		if player.jumped: return
		elif player.is_on_jump_pad:
			player.jumped = true
			if player.check_pads_collisions(false, true):
				fsm.change_state(fsm.jumped)

func exit():
	if tween and tween.is_valid():
		tween.kill()
	player.visuals.scale = Vector2.ONE
	var fg = player.get_node_or_null("PlayerCanvas/ForegroundVisuals")
	if fg:
		fg.scale = Vector2.ONE
	player.jump_scale = 1.0
