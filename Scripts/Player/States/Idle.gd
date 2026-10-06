extends State


func enter():
	player.spin_velocity = 0.08
	player.is_jumping = false
	player.is_dashing = false
	
func update_process(delta: float):
	player.apply_spinning(delta)
	player.apply_friction(delta)
	
	if not player.check_pads_collisions():
		if player.check_lava_death():
			if not player.dead:
				fsm.change_state(fsm.dead)
		else:
			for i in player.hitbox.get_overlapping_bodies():
				if i.is_in_group('enemy') and not (i is TileMapLayer and i.name.begins_with("Lava")):
					if not player.dead:
						fsm.change_state(fsm.dead)
	
func handle_input(event: InputEvent):
	if event.is_action_pressed("dash"):
		fsm.change_state(fsm.dash)
	if event.is_action_pressed("ui_left"):
		player.spin_dir = -1
	if event.is_action_pressed("ui_right"):
		player.spin_dir = 1
	if event.is_action_pressed("change_dir"):
		player.spin_dir = -player.spin_dir

func exit():
	pass
