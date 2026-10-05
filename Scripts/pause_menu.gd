extends CanvasLayer

@onready var control = $Control
@onready var title = $Control/MarginContainer/VBoxContainer/Title
@onready var btn_resume = $Control/MarginContainer/VBoxContainer/VBoxContainer/ResumeButton
@onready var btn_levels = $Control/MarginContainer/VBoxContainer/VBoxContainer/LevelsButton
@onready var btn_quit = $Control/MarginContainer/VBoxContainer/VBoxContainer/QuitButton
@onready var background = $Control/Background

var _is_transitioning = false

var hover_color = Color(0.5, 0.9, 1.0)
var normal_color = Color(1.0, 1.0, 1.0)
var hover_scale = Vector2(1.2, 1.2)
var normal_scale = Vector2(1.0, 1.0)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	control.hide()
	
	await get_tree().process_frame
	
	title.pivot_offset = title.size / 2.0
	_bounce_title()
	
	for btn in [btn_resume, btn_levels, btn_quit]:
		btn.pivot_offset = btn.size / 2.0
		btn.mouse_entered.connect(_on_btn_hovered.bind(btn))
		btn.mouse_exited.connect(_on_btn_unhovered.bind(btn))
		btn.focus_entered.connect(_on_btn_hovered.bind(btn))
		btn.focus_exited.connect(_on_btn_unhovered.bind(btn))
	
	btn_resume.pressed.connect(_on_resume_pressed)
	btn_levels.pressed.connect(_on_levels_pressed)
	btn_quit.pressed.connect(_on_quit_pressed)

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("ui_cancel"):
		toggle_pause()

func toggle_pause() -> void:
	var is_paused = get_tree().paused
	if is_paused:
		get_tree().paused = false
		control.hide()
	else:
		_is_transitioning = false
		get_tree().paused = true
		control.show()
		
		for btn in [btn_resume, btn_levels, btn_quit]:
			btn.release_focus()
			btn.scale = normal_scale
			btn.modulate = normal_color

func _bounce_title() -> void:
	var tween = create_tween().set_loops()
	tween.tween_property(title, "rotation_degrees", 5.0, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(title, "rotation_degrees", -5.0, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _on_btn_hovered(btn: Button) -> void:
	var tween = create_tween().set_parallel(true)
	tween.tween_property(btn, "scale", hover_scale, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(btn, "modulate", hover_color, 0.2)

func _on_btn_unhovered(btn: Button) -> void:
	var tween = create_tween().set_parallel(true)
	tween.tween_property(btn, "scale", normal_scale, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(btn, "modulate", normal_color, 0.2)

func _on_resume_pressed() -> void:
	toggle_pause()

func _on_levels_pressed() -> void:
	if _is_transitioning: return
	print("Levels button pressed!")

func _on_quit_pressed() -> void:
	_punch_button(btn_quit, func():
		get_tree().quit()
	)

func _punch_button(btn: Button, callback: Callable) -> void:
	if _is_transitioning: return
	_is_transitioning = true
	var tween = create_tween()
	tween.tween_property(btn, "scale", Vector2(0.8, 0.8), 0.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(btn, "scale", hover_scale, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(callback).set_delay(0.1)
