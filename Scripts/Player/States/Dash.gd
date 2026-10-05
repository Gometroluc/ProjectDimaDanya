extends State

var dash_velocity: float = 180.0
var dash_timer: float = 0.4
var tween: Tween = null

func enter():
	player.spin_velocity = 0.04
	player.is_jumping = true
	dash_timer = 0.4
	player.velocity = dash_velocity * player.direction
	
	player.dash_sound.pitch_scale = randf_range(0.95, 1.05)
	player.dash_sound.play()
	
	if tween and tween.is_valid():
		tween.kill()
		
	tween = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	
	tween.tween_property(player, "shadows_offset", Vector2(5,5), 0.1)
	tween.parallel().tween_property(player.visuals, "scale", Vector2(1.1,0.9), 0.1)
	tween.parallel().tween_property(player.direction_triangle, "offset:x", 4, 0.1)
	
	tween.tween_property(player, "shadows_offset", Vector2(3,3), 0.3)
	tween.parallel().tween_property(player.visuals, "scale", Vector2.ONE, 0.1)
	
	tween.parallel().tween_property(player.direction_triangle, "offset:x", -5.0, 0.2)
	tween.tween_property(player.direction_triangle, "offset:x", 0.0, 0.15)

func update_process(delta: float):
	if dash_timer > 0.0:
		dash_timer -= delta
	else:
		fsm.change_state(fsm.idle)
		
	player.apply_spinning(delta)
	player.apply_friction(delta)
	player.check_bouce_pad_collisions()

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
