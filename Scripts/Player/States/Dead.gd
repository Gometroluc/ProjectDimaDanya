extends State

var tween: Tween = null
var death_timer: float = 0.5

func enter():
	death_timer = 0.5
	player.friction = 6.0
	
	if tween and tween.is_valid():
		tween.kill()
	
	tween = create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_EXPO)
	tween.tween_property(player.visuals, "scale", Vector2.ZERO, 0.3)

func update_process(delta: float):
	player.apply_friction(delta)
	
	if death_timer > 0.0:
		death_timer -= delta
	else:
		player.global_position = Global.start_pos
		player.friction = 4.0
		
		player.visuals.scale = Vector2.ZERO
		var respawn_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
		respawn_tween.tween_property(player.visuals, "scale", Vector2.ONE, 0.8)
		
		fsm.change_state(fsm.idle)
	
func handle_input(event: InputEvent):
	pass

func exit():
	if tween and tween.is_valid():
		tween.kill()
