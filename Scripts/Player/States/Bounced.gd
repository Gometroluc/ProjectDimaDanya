extends State

var bounce_velocity: float = 200.0
var bounce_timer: float = 0.6
var target_dir: Vector2 = Vector2.ZERO
var tween: Tween = null

func enter():
	player.spin_velocity = 0.04
	player.is_jumping = true
	bounce_timer = 0.6
	
	if abs(player.current_bounce_pad.rotation_degrees) == 0 or abs(player.current_bounce_pad.rotation_degrees) == 180:
		target_dir.x = player.absolute_direction.x
		target_dir.y = -player.absolute_direction.y
	else:
		target_dir.x = -player.absolute_direction.x
		target_dir.y = player.absolute_direction.y
	
	player.velocity = bounce_velocity * target_dir
	
	player.dash_sound.pitch_scale = randf_range(0.35, 0.45)
	player.dash_sound.volume_db = -1.0
	player.dash_sound.play()
	
	if tween and tween.is_valid():
		tween.kill()
		
	tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	
	tween.tween_property(player, "shadows_offset", Vector2(6,6), 0.05)
	tween.parallel().tween_property(player.visuals, "scale", Vector2(1.2, 0.8), 0.05)
	
	tween.tween_property(player, "shadows_offset", Vector2(3,3), 0.4)
	tween.parallel().tween_property(player.visuals, "scale", Vector2.ONE, 0.4)
	
	if player.current_bounce_pad.has_node("PadCanvas/Polygon"):
		var pad_poly = player.current_bounce_pad.get_node("PadCanvas/Polygon")
		var pad_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
		pad_tween.tween_property(pad_poly, "scale", Vector2(1.2, 0.3), 0.05)
		pad_tween.tween_property(pad_poly, "scale", Vector2.ONE, 0.5)
	

var ghost_timer: float = 0.0

func update_process(delta: float):
	if bounce_timer > 0.0:
		bounce_timer -= delta
		ghost_timer += delta
		if ghost_timer >= 0.05:
			ghost_timer = 0.0
			if fsm.has_node("Dash"):
				fsm.get_node("Dash").spawn_ghost()
	else:
		fsm.change_state(fsm.idle)
		
	player.apply_spinning(delta)
	player.apply_friction(delta)
	player.check_pads_collisions()
	
	for i in player.hitbox.get_overlapping_bodies():
		if i.is_in_group('enemy'):
			if not player.dead:
				fsm.change_state(fsm.dead)

func handle_input(event: InputEvent):
	if event.is_action_pressed("ui_left"):
		player.spin_dir = -1
	if event.is_action_pressed("ui_right"):
		player.spin_dir = 1
	if event.is_action_pressed("change_dir"):
		player.spin_dir = -player.spin_dir

func exit():
	if tween and tween.is_valid():
		tween.kill()
