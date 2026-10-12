extends Control

@onready var title: Label = $MarginContainer/VBoxContainer/TitleContainer/Title
@onready var main_buttons_container: VBoxContainer = $MarginContainer/VBoxContainer/Buttons
@onready var btn_continue: Button = $MarginContainer/VBoxContainer/Buttons/Continue
@onready var btn_restart: Button = $MarginContainer/VBoxContainer/Buttons/Restart
@onready var btn_customize: Button = $MarginContainer/VBoxContainer/Buttons/Customize
@onready var btn_tomain: Button = $MarginContainer/VBoxContainer/Buttons/ToMain

@onready var customize_buttons_container: VBoxContainer = $MarginContainer/VBoxContainer/CustomizeButtons
@onready var btn_shape: Button = $MarginContainer/VBoxContainer/CustomizeButtons/Shape
@onready var btn_theme: Button = $MarginContainer/VBoxContainer/CustomizeButtons/Theme
@onready var btn_lock: Button = $MarginContainer/VBoxContainer/CustomizeButtons/LockTheme
@onready var btn_back_customize: Button = $MarginContainer/VBoxContainer/CustomizeButtons/BackCustomize

@onready var background: Panel = $Background

var _is_transitioning = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	
	await get_tree().process_frame
	
	for btn in [btn_continue, btn_restart, btn_customize, btn_tomain, btn_shape, btn_theme, btn_lock, btn_back_customize]:
		if is_instance_valid(btn) and "enable_slide" in btn:
			btn.enable_slide = true

	if is_instance_valid(btn_continue):
		btn_continue.pressed.connect(_on_continue_pressed)
	if is_instance_valid(btn_restart):
		btn_restart.pressed.connect(_on_restart_pressed)
	if is_instance_valid(btn_customize):
		btn_customize.pressed.connect(_on_customize_pressed)
	if is_instance_valid(btn_tomain):
		btn_tomain.pressed.connect(_on_tomain_pressed)
		
	if is_instance_valid(btn_shape):
		btn_shape.pressed.connect(_on_shape_pressed)
	if is_instance_valid(btn_theme):
		btn_theme.pressed.connect(_on_theme_pressed)
	if is_instance_valid(btn_lock):
		btn_lock.pressed.connect(_on_lock_pressed)
	if is_instance_valid(btn_back_customize):
		btn_back_customize.pressed.connect(_on_back_customize_pressed)
		
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if global_node.has_signal("theme_color_changed"):
			global_node.theme_color_changed.connect(_on_theme_color_changed)
			global_node.theme_color_changed.connect(func(_k, _c): _update_theme_button_text())
		if global_node.has_signal("theme_lock_changed"):
			global_node.theme_lock_changed.connect(_on_theme_lock_changed)
		if "theme_locked" in global_node:
			_update_lock_text(global_node.theme_locked)
		if "current_theme_colors" in global_node and not global_node.current_theme_colors.is_empty():
			_update_theme_colors(global_node.current_theme_colors)
		_update_theme_button_text()
	_update_shape_button_text()

func _on_theme_color_changed(color_key: String, color: Color) -> void:
	if color_key == "text" and is_instance_valid(title):
		title.modulate = color

func _update_theme_colors(colors: Dictionary) -> void:
	if colors.has("text") and is_instance_valid(title):
		title.modulate = colors["text"]

func _on_theme_lock_changed(is_locked: bool) -> void:
	_update_lock_text(is_locked)

func _update_lock_text(is_locked: bool) -> void:
	if is_instance_valid(btn_lock):
		btn_lock.text = "Lock: ON" if is_locked else "Lock: OFF"

func _clear_focus() -> void:
	var focus_owner = get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus_owner):
		focus_owner.release_focus()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_P or event.keycode == KEY_ESCAPE)):
		if is_instance_valid(customize_buttons_container) and customize_buttons_container.visible:
			_on_back_customize_pressed()
			get_viewport().set_input_as_handled()
			return
		toggle_pause()
		get_viewport().set_input_as_handled()
		return

	if get_tree().paused:
		if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_W or event.keycode == KEY_S or event.keycode == KEY_UP or event.keycode == KEY_DOWN or event.keycode == KEY_TAB)):
			var current_focus = get_viewport().gui_get_focus_owner()
			if not is_instance_valid(current_focus):
				if is_instance_valid(customize_buttons_container) and customize_buttons_container.visible:
					if is_instance_valid(btn_shape):
						btn_shape.grab_focus()
						get_viewport().set_input_as_handled()
						return
				else:
					if is_instance_valid(main_buttons_container) and main_buttons_container.visible:
						if is_instance_valid(btn_continue):
							btn_continue.grab_focus()
							get_viewport().set_input_as_handled()
							return

var menu_tween: Tween = null
var _pending_shape_change: bool = false

func toggle_pause() -> void:
	if _is_transitioning:
		return
		
	pivot_offset = size / 2.0
	var is_paused = get_tree().paused
	
	if is_paused:
		_is_transitioning = true
		if menu_tween and menu_tween.is_valid():
			menu_tween.kill()
			
		menu_tween = create_tween()
		menu_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		menu_tween.set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		menu_tween.tween_property(self, "modulate:a", 0.0, 0.15)
		menu_tween.tween_property(self, "scale", Vector2(0.95, 0.95), 0.15)
		
		await menu_tween.finished
		get_tree().paused = false
		visible = false
		_is_transitioning = false
		
		_on_back_customize_pressed()
		
		if _pending_shape_change:
			_pending_shape_change = false
			_apply_pending_shape_change()
	else:
		_is_transitioning = true
		get_tree().paused = true
		visible = true
		modulate.a = 0.0
		scale = Vector2(0.95, 0.95)
		
		_on_back_customize_pressed()
		_update_shape_button_text()
		_update_theme_button_text()
		_clear_focus()
		
		var global_node = get_node_or_null("/root/Global")
		if is_instance_valid(global_node) and "theme_locked" in global_node:
			_update_lock_text(global_node.theme_locked)
			
		if menu_tween and menu_tween.is_valid():
			menu_tween.kill()
			
		menu_tween = create_tween()
		menu_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		menu_tween.set_parallel(true)
		menu_tween.tween_property(self, "modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		menu_tween.tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		
		await menu_tween.finished
		_is_transitioning = false
		_clear_focus()

func _on_continue_pressed() -> void:
	toggle_pause()

func _on_restart_pressed() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and global_node.has_method("reload_scene_smooth"):
		global_node.reload_scene_smooth()
	else:
		get_tree().paused = false
		get_tree().reload_current_scene()

func _on_customize_pressed() -> void:
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(customize_buttons_container):
		customize_buttons_container.show()
	_clear_focus()

func _on_back_customize_pressed() -> void:
	if is_instance_valid(customize_buttons_container):
		customize_buttons_container.hide()
	if is_instance_valid(main_buttons_container):
		main_buttons_container.show()
	_clear_focus()

func _on_shape_pressed() -> void:
	var shapes = ["Square", "Circle", "Triangle", "Star"]
	var next_idx = (Global.current_shape_index + 1) % shapes.size()
	Global.current_shape_index = next_idx
	_pending_shape_change = true
	_update_shape_button_text()

func _update_shape_button_text() -> void:
	if is_instance_valid(btn_shape):
		btn_shape.text = "Shape"

func _update_theme_button_text() -> void:
	if is_instance_valid(btn_theme):
		btn_theme.text = "Theme"

func _apply_pending_shape_change() -> void:
	var player = get_tree().get_first_node_in_group("player")
	if is_instance_valid(player):
		var shapes = ["Square", "Circle", "Triangle", "Star"]
		var shape_name = shapes[Global.current_shape_index % shapes.size()]
		player.current_shape_index = Global.current_shape_index
		if player.has_method("set_shape"):
			player.set_shape(shape_name)
		if "dash_sound" in player and is_instance_valid(player.dash_sound):
			var switch_snd = player.dash_sound.duplicate()
			player.add_child(switch_snd)
			switch_snd.pitch_scale = randf_range(1.8, 2.2)
			switch_snd.volume_db = -8.0
			switch_snd.play()
			switch_snd.finished.connect(switch_snd.queue_free)

func _on_theme_pressed() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and global_node.has_method("cycle_theme"):
		global_node.cycle_theme()
		_update_theme_button_text()

func _on_lock_pressed() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and global_node.has_method("toggle_theme_lock"):
		var is_locked = global_node.toggle_theme_lock()
		_update_lock_text(is_locked)

func _on_tomain_pressed() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and global_node.has_method("change_scene_smooth"):
		global_node.change_scene_smooth("res://Scenes/UI/Menu.tscn")
	else:
		get_tree().paused = false
		get_tree().change_scene_to_file("res://Scenes/UI/Menu.tscn")
