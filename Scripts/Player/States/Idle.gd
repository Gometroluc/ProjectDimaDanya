extends State


func enter():
	player.spin_velocity = 0.08
	player.is_jumping = false
	player.is_dashing = false
	
	if player.check_lava_death():
		fsm.change_state(fsm.dead)
		return
	
	if Input.is_action_pressed("dash"):
		if player.dash_buffer_timer > 0.0:
			player.dash_buffer_timer = 0.0
			fsm.change_state(fsm.dash)
	
func update_process(delta: float):
	player.apply_spinning(delta)
	player.apply_friction(delta)
	
	if not player.check_collisions():
		if player.check_lava_death():
			if not player.dead:
				fsm.change_state(fsm.dead)
		else:
			for i in player.hitbox.get_overlapping_bodies():
				if i.is_in_group('enemy') and not (i is TileMapLayer and i.name.begins_with("Lava")):
					if not player.dead:
						fsm.change_state(fsm.dead)
	
func handle_input(event: InputEvent):
	if is_instance_valid(player) and player.dead:
		return
	if event.is_action_pressed("dash"):
		fsm.change_state(fsm.dash)
	player.handle_rotation_input(event)

func exit():
	pass
