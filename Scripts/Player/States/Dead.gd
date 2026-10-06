extends State

var tween: Tween = null
var death_timer: float = 0.5

func enter():
	death_timer = 0.5
	player.friction = 6.0
	player.is_jumping = false
	player.is_dashing = false
	
	if tween and tween.is_valid():
		tween.kill()
	
	tween = create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_EXPO)
	tween.tween_property(player.visuals, "scale", Vector2.ZERO, 0.3)

func update_process(delta: float):
	player.apply_friction(delta)
	
	if death_timer > 0.0:
		death_timer -= delta
	else:
		var current_level_path = get_tree().current_scene.scene_file_path
		Global.register_death(player.global_position)
		get_tree().reload_current_scene()
	
func handle_input(event: InputEvent):
	pass

func exit():
	if tween and tween.is_valid():
		tween.kill()
