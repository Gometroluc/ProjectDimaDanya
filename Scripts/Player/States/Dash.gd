extends State

var dash_velocity: float = 240.0
var dash_timer: float = 0.3
var tween: Tween = null

func enter():
	if not player.is_preview:
		Haptics.play("tick")
		player.dash_sound.pitch_scale = randf_range(0.6, 0.7)
		player.dash_sound.play()
	
	player.dash_buffer_timer = 0.0
	player.spin_velocity = 0.03
	player.is_dashing = true
	dash_timer = 0.3
	player.velocity = dash_velocity * player.direction
	
	if tween and tween.is_valid():
		tween.kill()
	if player.landing_tween and player.landing_tween.is_valid():
		player.landing_tween.kill()
		
	tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	
	tween.tween_property(player, "shadows_offset", Vector2(5,5), 0.08)
	tween.parallel().tween_property(player.visuals, "scale", Vector2(1.28, 0.72), 0.08)
	
	tween.parallel().tween_property(player.direction_triangle, "offset:x", 6.0, 0.12)
	
	tween.tween_property(player, "shadows_offset", Vector2(3,3), 0.18)
	tween.parallel().tween_property(player.visuals, "scale", Vector2.ONE, 0.1)
	
	tween.parallel().tween_property(player.direction_triangle, "offset:x", 0.0, 0.15)
	
	#Engine.time_scale = 0.1
	#await get_tree().create_timer(0.0334, true, false, true).timeout
	#Engine.time_scale = 1.0

func update_process(delta: float):
	if dash_timer > 0.0:
		dash_timer -= delta
	else:
		fsm.change_state(fsm.idle)
		return
		
	player.apply_spinning(delta)
	player.apply_friction(delta)
	player.check_collisions()
	player.update_ghost(delta)
	
	for i in player.hitbox.get_overlapping_bodies():
		if i.is_in_group('enemy') and not (i is TileMapLayer and i.name.begins_with("Lava")):
			if not player.dead and not player.is_preview:
				fsm.change_state(fsm.dead)

func handle_input(event: InputEvent):
	if is_instance_valid(player) and not player.dead and player.is_dash_event_just_pressed(event):
		player.dash_buffer_timer = player.DASH_BUFFER_DURATION
	player.handle_rotation_input(event)

func exit():
	if tween and tween.is_valid():
		tween.kill()
	player.visuals.scale = Vector2.ONE
