extends Control

@onready var pause: Button = $PauseContainer/Pause
var pause_tween: Tween = null

func _ready() -> void:
	if not DisplayServer.is_touchscreen_available():
		queue_free()
		
	Global.theme_color_changed.connect(_on_theme_color_changed)
	
	if not Global.current_theme_colors.is_empty():
			for key in Global.current_theme_colors.keys():
				_on_theme_color_changed(key, Global.current_theme_colors[key])
				
	pause.pivot_offset = pause.size * 0.5

func _on_change_dir_pressed() -> void:
	simulate_action("change_dir")

func _on_dash_pressed() -> void:
	simulate_action("dash")

func _on_pause_pressed() -> void:
	simulate_action("ui_cancel")
	play_pause_click()

func simulate_action(action_name: String) -> void:
	var event_down = InputEventAction.new()
	event_down.action = action_name
	event_down.pressed = true
	Input.parse_input_event(event_down)
	
	var event_up = InputEventAction.new()
	event_up.action = action_name
	event_up.pressed = false
	Input.parse_input_event(event_up)

func _on_theme_color_changed(key: String, color: Color) -> void:
	if key == "colorfulError":
		pause.modulate = color

func play_pause_click():
	if pause_tween and pause_tween.is_valid():
		pause_tween.kill()
	
	pause_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	
	pause_tween.tween_property(pause, "scale", Vector2(0.6,0.6), 0.1)
	pause_tween.tween_property(pause, "scale", Vector2.ONE, 0.2)
