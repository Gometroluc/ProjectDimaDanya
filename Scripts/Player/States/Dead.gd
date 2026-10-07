extends State

var tween: Tween = null
var death_timer: float = 0.5

func enter():
	death_timer = 0.7
	player.friction = 6.0
	player.is_jumping = false
	player.is_dashing = false
	
	if tween and tween.is_valid():
		tween.kill()
	
	tween = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(player.visuals, "scale", Vector2.ZERO, 0.6)

func update_process(delta: float):
	player.apply_friction(delta)
	
	if death_timer > 0.0:
		death_timer -= delta
	else:
		if is_any_ball_exploding():
			return
			
		Global.register_death(player.global_position)
		if Global.has_method("pick_random_theme"):
			Global.pick_random_theme()
		get_tree().reload_current_scene()

func is_any_ball_exploding() -> bool:
	var balls = get_tree().get_nodes_in_group("exploding_ball")
	for ball in balls:
		if is_instance_valid(ball) and "exploding" in ball and ball.exploding:
			return true
	return false

func handle_input(event: InputEvent):
	pass

func exit():
	if tween and tween.is_valid():
		tween.kill()
