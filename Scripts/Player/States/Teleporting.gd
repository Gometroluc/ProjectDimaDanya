extends State

var target_pos: Vector2 = Vector2.ZERO
var teleporter_pos: Vector2 = Vector2.ZERO

var jump_velocity: float = 120.0
var jump_timer: float = 0.6
var direction: Vector2 = Vector2.ZERO

var tween: Tween = null


func enter():
	if not is_instance_valid(player.current_teleporter) or \
	null in player.current_teleporter.get_positions_and_dir():
		fsm.change_state(fsm.idle)
		return

	jump_timer = 0.6

	player.velocity = Vector2.ZERO
	player.spin_velocity = 0.08
	player.is_jumping = false
	player.friction = 2.0
	teleporter_pos = player.current_teleporter.get_positions_and_dir()[0]
	target_pos = player.current_teleporter.get_positions_and_dir()[1]
	direction = player.current_teleporter.get_positions_and_dir()[2]

	animate_to_pos(teleporter_pos, target_pos, direction)

	Haptics.play("vibrate", 160)
	await get_tree().create_timer(0.22).timeout
	Haptics.play("click")


func update_process(delta: float):
	if not player.is_jumping:
		return

	if jump_timer > 0.0:
		jump_timer -= delta
	else:
		player.is_jumping = false
		if not player.check_collisions():
			fsm.change_state(fsm.idle)
		return

	player.apply_spinning(delta)
	player.apply_friction(delta)


func exit():
	if tween and tween.is_valid():
		tween.kill()

	player.jump_scale = 1.0
	player.shadows_offset = Vector2(3, 3)
	player.visuals.scale = Vector2.ONE
	player.friction = 5.3
	var fg = player.get_node_or_null("PlayerCanvas/ForegroundVisuals")
	if fg:
		fg.scale = Vector2.ONE


func animate_to_pos(start, target, dir):
	if tween and tween.is_valid():
		tween.kill()

	var current_teleporter = player.current_teleporter
	var target_teleporter = player.current_teleporter.target_teleporter

	play_teleport_enter_sound()
	tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tween.tween_property(player, "global_position", start, 0.1)
	tween.parallel().tween_property(player.visuals, "scale", Vector2.ZERO, 0.1)
	tween.parallel().tween_property(current_teleporter, "global_position", start - dir * 4, 0.16)

	await tween.finished

	if is_instance_valid(current_teleporter):
		if current_teleporter.has_method("use_pad"):
			current_teleporter.use_pad(-dir, 0.65)
		else:
			current_teleporter.disappear(0.65)

	tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tween.tween_property(player, "global_position", target, 0.2)
	tween.parallel().tween_property(player.visuals, "scale", Vector2.ONE, 0.2)
	if is_instance_valid(current_teleporter):
		tween.parallel().tween_property(current_teleporter, "global_position", start, 0.12)
	if is_instance_valid(target_teleporter) and target_teleporter.has_method("squish_pad"):
		tween.parallel().tween_callback(func():
			if is_instance_valid(target_teleporter):
				target_teleporter.squish_pad(-dir)
		).set_delay(0.1)

	await tween.finished

	play_teleport_exit_sound()
	if is_instance_valid(target_teleporter):
		if target_teleporter.has_method("use_pad"): 
			target_teleporter.use_pad(dir, 0.2)
		else:
			target_teleporter.disappear(0.85)

	player.velocity = jump_velocity * dir
	player.is_jumping = true

	tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tween.tween_property(player.visuals, "scale", Vector2(1.4, 1.4), 0.3)
	tween.parallel().tween_property(player, "jump_scale", 1.8, 0.3)
	tween.parallel().tween_property(player, "shadows_offset", Vector2(7, 7), 0.3)

	tween.set_ease(Tween.EASE_IN)
	tween.tween_property(player.visuals, "scale", Vector2.ONE, 0.3)
	tween.parallel().tween_property(player, "jump_scale", 1.0, 0.3)
	tween.parallel().tween_property(player, "shadows_offset", Vector2(3, 3), 0.3)


func play_teleport_enter_sound() -> void:
	var audio_stream = load("res://Assets/Sounds/dash.wav")
	if not audio_stream:
		return
	var sound = AudioStreamPlayer.new()
	sound.stream = audio_stream
	sound.bus = &"Master"
	sound.volume_db = -8.0
	sound.pitch_scale = 0.58
	sound.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(sound)
	sound.play()

	var tw = sound.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(sound, "pitch_scale", 1.25, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(sound, "volume_db", 1.5, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(sound, "volume_db", -14.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	sound.finished.connect(sound.queue_free)


func play_teleport_exit_sound() -> void:
	var audio_stream = load("res://Assets/Sounds/dash.wav")
	if not audio_stream:
		return
	var sound = AudioStreamPlayer.new()
	sound.stream = audio_stream
	sound.bus = &"Master"
	sound.volume_db = -6.0
	sound.pitch_scale = 1.3
	sound.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(sound)
	sound.play()

	var tw = sound.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(sound, "pitch_scale", 0.65, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(sound, "volume_db", 2.0, 0.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(sound, "volume_db", -14.0, 0.19).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	sound.finished.connect(sound.queue_free)
