extends Control

@onready var pause_poly: Polygon2D = $PauseContainer/Pause/Polygon
@onready var buttons_container: Control = get_node_or_null("ButtonsContainer")
var pause_tween: Tween = null
var _last_paused_state: int = -1

var pause_poly_bars: PackedVector2Array = PackedVector2Array([Vector2(6, -5), Vector2(6, 2), Vector2(4, 2), Vector2(4, -5), Vector2(2, -5), Vector2(2, 2), Vector2(0, 2), Vector2(0, -5)])
var pause_offset_bars: Vector2 = Vector2(-3, 2)
var play_poly_tri: PackedVector2Array = PackedVector2Array([Vector2(-2, -4), Vector2(4, 0), Vector2(-2, 4)])
var play_offset_tri: Vector2 = Vector2.ZERO

func _ready() -> void:
	if not DisplayServer.is_touchscreen_available():
		queue_free()
		return
	
	var cur = get_tree().current_scene
	if is_instance_valid(cur) and (cur.name == "Menu" or cur.name.begins_with("Menu")):
		var pc = get_node_or_null("PauseContainer")
		if is_instance_valid(pc):
			pc.visible = false
			pc.queue_free()
		
	Global.theme_color_changed.connect(_on_theme_color_changed)
	
	if not Global.current_theme_colors.is_empty():
		for key in Global.current_theme_colors.keys():
			_on_theme_color_changed(key, Global.current_theme_colors[key])

func _process(_delta: float) -> void:
	var is_paused: bool = get_tree().paused
	var paused_state: int = 1 if is_paused else 0
	if paused_state != _last_paused_state:
		_last_paused_state = paused_state
		_update_pause_icon()
		if is_instance_valid(buttons_container):
			buttons_container.visible = not is_paused

func _update_pause_icon() -> void:
	if not is_instance_valid(pause_poly):
		return
	if get_tree().paused:
		pause_poly.polygon = play_poly_tri
		pause_poly.offset = play_offset_tri
	else:
		pause_poly.polygon = pause_poly_bars
		pause_poly.offset = pause_offset_bars

func _on_change_dir_down() -> void:
	simulate_action("change_dir")

func _on_dash_down() -> void:
	simulate_action("dash")

func _get_in_level() -> Node:
	var p = get_parent()
	if is_instance_valid(p) and p.has_node("InLevel"):
		return p.get_node("InLevel")
	var cur = get_tree().current_scene
	if is_instance_valid(cur) and cur.has_node("PauseUI/InLevel"):
		return cur.get_node("PauseUI/InLevel")
	return null

var _last_pause_frame: int = -1

func _on_pause_gui_input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		_trigger_pause()
		get_viewport().set_input_as_handled()

func _on_pause_pressed() -> void:
	_trigger_pause()

func _on_pause_down() -> void:
	_trigger_pause()

func _trigger_pause() -> void:
	var cur_frame = Engine.get_process_frames()
	if cur_frame == _last_pause_frame:
		return
	_last_pause_frame = cur_frame
	var in_lvl = _get_in_level()
	if is_instance_valid(in_lvl) and in_lvl.has_method("toggle_pause"):
		in_lvl.toggle_pause()
		play_pause_click()
		return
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
	if not is_instance_valid(pause_poly):
		return
	if Global.current_style == "paper":
		pause_poly.color = Color(0.18, 0.16, 0.22, 1.0)
		return
	if key == "caret":
		pause_poly.color = color

func play_pause_click():
	if pause_tween and pause_tween.is_valid():
		pause_tween.kill()
	
	pause_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	
	pause_tween.tween_property(pause_poly, "scale", Vector2(0.6,0.6), 0.1)
	pause_tween.tween_property(pause_poly, "scale", Vector2.ONE, 0.2)
