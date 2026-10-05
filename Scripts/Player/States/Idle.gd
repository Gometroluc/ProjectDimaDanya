extends State

var spin_velocity: float = 0.1

func enter():
	pass

func update_process(delta: float):
	var new_spin_velocity = lerp(0.0, spin_velocity * player.spin_dir, 0.8)
	player.visuals.rotation += new_spin_velocity
	player.direction = Vector2.from_angle(player.visuals.rotation)
	player.shadows_offset = player.shadows_offset.lerp(Vector2(3,3), 0.2)
	player.apply_friction()
	
func handle_input(event: InputEvent):
	if event.is_action_pressed("dash"):
		fsm.change_state(fsm.dash)
	if event.is_action_pressed("ui_left"):
		player.spin_dir = -1
	if event.is_action_pressed("ui_right"):
		player.spin_dir = 1

func exit():
	pass
