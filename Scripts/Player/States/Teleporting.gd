extends State

var target_pos: Vector2 = Vector2.ZERO
var teleporter_pos: Vector2 = Vector2.ZERO

var jump_velocity: float = 120.0
var jump_timer: float = 0.6
var direction: Vector2 = Vector2.ZERO

var player_tween: Tween = null

func enter():
	if not is_instance_valid(player.current_teleporter):
		fsm.change_state(fsm.idle)
		return
	
	jump_timer = 0.6
	
	player.velocity = Vector2.ZERO
	player.spin_velocity = 0.08
	player.is_jumping = false
	player.friction = 2.0
	teleporter_pos = player.current_teleporter.get_positions()[0]
	target_pos = player.current_teleporter.get_positions()[1]
	
	var offset = teleporter_pos - target_pos
	direction = -offset.normalized()
	
	animate_to_pos(teleporter_pos, target_pos, direction)
	

func update_process(delta: float):
	var current_teleporter = player.current_teleporter
	var target_teleporter = player.current_teleporter.target_teleporter
	print(current_teleporter.global_position, target_teleporter.global_position, player.global_position)
	if not player.is_jumping:
		return
	
	if jump_timer > 0.0:
		jump_timer -= delta
	else:
		player.is_jumping = false
		fsm.change_state(fsm.idle)
	
	player.apply_spinning(delta)
	player.apply_friction(delta)
	
func handle_input(event: InputEvent):
	pass

func exit():
	player.jump_scale = 1.0
	player.shadows_offset = Vector2(3, 3)
	player.visuals.scale = Vector2.ONE
	player.friction = 4.0
	var fg = player.get_node_or_null("PlayerCanvas/ForegroundVisuals")
	if fg:
		fg.scale = Vector2.ONE

func animate_to_pos(start, target, dir):
	if player_tween and player_tween.is_valid():
		player_tween.kill()
	
	var current_teleporter = player.current_teleporter
	var target_teleporter = player.current_teleporter.target_teleporter
	
	player_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	
	player_tween.tween_property(player, "global_position", start, 0.1)
	player_tween.parallel().tween_property(player.visuals, "scale", Vector2.ZERO, 0.1)
	
	player_tween.parallel().tween_property(current_teleporter, "global_position", start - dir * 4, 0.2)
	
	await player_tween.finished
	player_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	current_teleporter.disappear(0.1)
	
	player_tween.tween_property(player, "global_position", target, 0.2)
	player_tween.parallel().tween_property(player.visuals, "scale", Vector2.ONE, 0.2)
	player_tween.parallel().tween_property(current_teleporter, "global_position", start, 0.1)
	
	await player_tween.finished

	target_teleporter.disappear(0.1)
	player.velocity = jump_velocity * dir
	player.is_jumping = true
	
	player_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	
	player_tween.tween_property(player.visuals, "scale", Vector2(1.4, 1.4), 0.3)
	player_tween.parallel().tween_property(player, "jump_scale", 1.8, 0.3)
	player_tween.parallel().tween_property(player, "shadows_offset", Vector2(7, 7), 0.3)
	
	
	player_tween.set_ease(Tween.EASE_IN)
	
	player_tween.tween_property(player.visuals, "scale", Vector2.ONE, 0.3)
	player_tween.parallel().tween_property(player, "jump_scale", 1.0, 0.3)
	player_tween.parallel().tween_property(player, "shadows_offset", Vector2(3, 3), 0.3)
	
	
