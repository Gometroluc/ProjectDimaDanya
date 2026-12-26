extends State

var tween: Tween = null
var death_timer: float = 0.5

var balls: Array = []
var teleporters: Array = []

func enter():
	if player.owner is InfiniteLevel:
		Haptics.play("vibrate", 240)
	
	death_timer = 0.7
	player.dead = true
	player.friction = 6.0
	player.is_jumping = false
	player.is_dashing = false
	
	if tween and tween.is_valid():
		tween.kill()
	if player.landing_tween and player.landing_tween.is_valid():
		player.landing_tween.kill()
	if player.wall_bounce_tween and player.wall_bounce_tween.is_valid():
		player.wall_bounce_tween.kill()
	if is_instance_valid(player.visuals):
		player.visuals.position = Vector2.ZERO
	
	balls = get_tree().get_nodes_in_group("exploding_ball")
	for ball in balls:
		if is_instance_valid(ball) and ball.has_method("disappear"):
			ball.disappear(0.5)
	
	teleporters = get_tree().get_nodes_in_group("teleporter")
	for teleporter in teleporters:
		if is_instance_valid(teleporter) and teleporter.has_method("reset_teleporter"):
			teleporter.disappear(0.5)

	var cur_lvl = get_tree().current_scene
	var custom_death = false
	if is_instance_valid(cur_lvl) and cur_lvl.has_method("start_custom_player_death"):
		custom_death = cur_lvl.start_custom_player_death(player)

	if not custom_death:
		tween = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
		tween.tween_property(player.visuals, "scale", Vector2.ZERO, 0.6)
		play_death_sound()
		if is_instance_valid(cur_lvl) and cur_lvl.has_method("on_player_died"):
			cur_lvl.on_player_died()
	else:
		death_timer = 999.0

	if not custom_death and Global.has_method("pick_random_theme"):
		var scene_path := str(cur_lvl.scene_file_path) if is_instance_valid(cur_lvl) else ""
		if not ("Infinite" in scene_path):
			Global.pick_random_theme()

func play_death_sound():
	if is_instance_valid(player) and "dash_sound" in player and is_instance_valid(player.dash_sound):
		var death_snd = player.dash_sound.duplicate()
		player.add_child(death_snd)
		death_snd.pitch_scale = randf_range(0.22, 0.28)
		death_snd.volume_db = -1.5
		death_snd.play()
		
		var sound_tween = death_snd.create_tween()
		sound_tween.tween_property(death_snd, "pitch_scale", 0.12, 0.5)
		death_snd.finished.connect(death_snd.queue_free)

func update_process(delta: float):
	player.apply_friction(delta)
	
	if death_timer > 0.0:
		death_timer -= delta
	else:
		if is_any_ball_exploding():
			return

		var cur_lvl = get_tree().current_scene
		if is_instance_valid(cur_lvl) and cur_lvl.has_method("on_player_death_finished"):
			if cur_lvl.on_player_death_finished():
				return
			
		for ball in balls:
			if is_instance_valid(ball) and ball.has_method("reset_ball"):
				ball.reset_ball()
		
		for teleporter in teleporters:
			if is_instance_valid(teleporter) and teleporter.has_method("reset_teleporter"):
				teleporter.reset_teleporter()
				
		player.respawn()

func is_any_ball_exploding() -> bool:
	for ball in balls:
		if is_instance_valid(ball) and "exploding" in ball and ball.exploding:
			return true
	return false

func handle_input(event: InputEvent):
	pass

func exit():
	if tween and tween.is_valid():
		tween.kill()
	if is_instance_valid(player):
		player.dead = false
