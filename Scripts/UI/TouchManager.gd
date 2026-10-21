extends Control

@onready var pause: Button = $PauseContainer/Pause

func _ready() -> void:
	if not DisplayServer.is_touchscreen_available():
		queue_free()
		
	Global.theme_color_changed.connect(_on_theme_color_changed)
	
	if not Global.current_theme_colors.is_empty():
			for key in Global.current_theme_colors.keys():
				_on_theme_color_changed(key, Global.current_theme_colors[key])

func _on_change_dir_pressed() -> void:
	simulate_action("change_dir")

func _on_dash_pressed() -> void:
	simulate_action("dash")

func _on_pause_pressed() -> void:
	simulate_action("ui_cancel")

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
