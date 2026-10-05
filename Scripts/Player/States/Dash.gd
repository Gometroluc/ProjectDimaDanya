extends State

var dash_velocity: float = 160.0
var dash_timer: float = 0.4
var shadows_tween: Tween

func enter():
	dash_timer = 0.4
	player.velocity = dash_velocity * player.direction
	
	player.dash_sound.pitch_scale = randf_range(0.95, 1.05)
	player.dash_sound.play()
	
	if shadows_tween and shadows_tween.is_valid():
		shadows_tween.kill()
		
	shadows_tween = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	shadows_tween.tween_property(player, "shadows_offset", Vector2(5,5), 0.1)
	shadows_tween.tween_property(player, "shadows_offset", Vector2(3,3), 0.3)

func update_process(delta: float):
	if dash_timer > 0.0:
		dash_timer -= delta
	else:
		fsm.change_state(fsm.idle)
	player.apply_friction()
	
func handle_input(event: InputEvent):
	pass

func exit():
	pass
