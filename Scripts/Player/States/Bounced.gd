extends State

var bounce_velocity: float = 220.0
var bounce_timer: float = 0.6
var target_dir: Vector2 = Vector2.ZERO
var tween: Tween = null

func enter():
	player.spin_velocity = 0.04
	player.is_jumping = true
	bounce_timer = 0.6
	
	var normal = player.bounce_pad_check.get_collision_normal()
	
	if abs(normal) == Vector2.DOWN:
		target_dir.x = player.direction.x
		target_dir.y = -player.direction.y
	else:
		target_dir.x = -player.direction.x
		target_dir.y = player.direction.y
	
	player.velocity = bounce_velocity * target_dir
	
	player.dash_sound.pitch_scale = randf_range(0.95, 1.05)
	player.dash_sound.play()
	
	if tween and tween.is_valid():
		tween.kill()
		
	tween = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	
	tween.tween_property(player, "shadows_offset", Vector2(5,5), 0.1)
	tween.parallel().tween_property(player.visuals, "scale", Vector2(1.1,0.9), 0.1)
	
	tween.tween_property(player, "shadows_offset", Vector2(3,3), 0.3)
	tween.parallel().tween_property(player.visuals, "scale", Vector2.ONE, 0.1)
	

func update_process(delta: float):
	if bounce_timer > 0.0:
		bounce_timer -= delta
	else:
		fsm.change_state(fsm.idle)
		
	player.apply_spinning(delta)
	player.apply_friction(delta)

func handle_input(event: InputEvent):
	if event.is_action_pressed("ui_left"):
		player.spin_dir = -1
	if event.is_action_pressed("ui_right"):
		player.spin_dir = 1
	if event.is_action_pressed("change_dir"):
		player.spin_dir = -player.spin_dir
	if event.is_action_pressed("dash"):
		fsm.change_state(fsm.dash)

func exit():
	if tween and tween.is_valid():
		tween.kill()
