extends Control

@onready var background: Panel = $Background
@onready var title: Label = $CenterContainer/Interface/MarginContainer/VBoxContainer/TitleContainer/Title
@onready var main_buttons_container: VBoxContainer = $CenterContainer/Interface/MarginContainer/VBoxContainer/Buttons
@onready var btn_continue: Button = $CenterContainer/Interface/MarginContainer/VBoxContainer/Buttons/Continue
@onready var btn_leaderboard: Button = $CenterContainer/Interface/MarginContainer/VBoxContainer/Buttons/Leaderboard
@onready var btn_restart: Button = $CenterContainer/Interface/MarginContainer/VBoxContainer/Buttons/Restart
@onready var btn_customize: Button = $CenterContainer/Interface/MarginContainer/VBoxContainer/Buttons/Customize
@onready var btn_tomain: Button = $CenterContainer/Interface/MarginContainer/VBoxContainer/Buttons/ToMain

@onready var customize_buttons_container: VBoxContainer = $CenterContainer/Interface/MarginContainer/VBoxContainer/CustomizeButtons
@onready var btn_shape: Button = $CenterContainer/Interface/MarginContainer/VBoxContainer/CustomizeButtons/Shape
@onready var btn_theme: Button = $CenterContainer/Interface/MarginContainer/VBoxContainer/CustomizeButtons/Theme
@onready var btn_back_customize: Button = $CenterContainer/Interface/MarginContainer/VBoxContainer/CustomizeButtons/BackCustomize

@onready var theme_buttons_container: VBoxContainer = $CenterContainer/Interface/MarginContainer/VBoxContainer/ThemeMenuButtons
@onready var btn_palette: Button = $CenterContainer/Interface/MarginContainer/VBoxContainer/ThemeMenuButtons/Palette
@onready var btn_style: Button = $CenterContainer/Interface/MarginContainer/VBoxContainer/ThemeMenuButtons/Style
@onready var btn_lock: Button = $CenterContainer/Interface/MarginContainer/VBoxContainer/ThemeMenuButtons/LockTheme
@onready var btn_back_theme: Button = $CenterContainer/Interface/MarginContainer/VBoxContainer/ThemeMenuButtons/BackTheme


@onready var interface: Node2D = $CenterContainer/Interface

var _is_transitioning: bool = false
var is_in_theme_menu: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if is_instance_valid(background):
		background.modulate = Color(1, 1, 1, 1)
	
	await get_tree().process_frame
	
	var all_buttons = [
		btn_continue, btn_leaderboard, btn_restart, btn_customize, btn_tomain,
		btn_shape, btn_theme, btn_back_customize,
		btn_palette, btn_style, btn_lock, btn_back_theme
	]
	for btn in all_buttons:
		if is_instance_valid(btn) and "enable_slide" in btn:
			btn.enable_slide = true

	if is_instance_valid(btn_continue):
		btn_continue.pressed.connect(_on_continue_pressed)
	if is_instance_valid(btn_leaderboard):
		btn_leaderboard.pressed.connect(_on_leaderboard_pressed)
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
	if is_instance_valid(btn_back_customize):
		btn_back_customize.pressed.connect(_on_back_customize_pressed)

	if is_instance_valid(btn_palette):
		btn_palette.pressed.connect(_on_palette_pressed)
	if is_instance_valid(btn_style):
		btn_style.pressed.connect(_on_style_pressed)
	if is_instance_valid(btn_lock):
		btn_lock.pressed.connect(_on_lock_pressed)
	if is_instance_valid(btn_back_theme):
		btn_back_theme.pressed.connect(_on_back_theme)
		
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if global_node.has_signal("theme_color_changed"):
			global_node.theme_color_changed.connect(_on_theme_color_changed)
		if global_node.has_signal("theme_lock_changed"):
			global_node.theme_lock_changed.connect(_on_theme_lock_changed)
		if global_node.has_signal("style_changed"):
			global_node.style_changed.connect(_on_style_changed)
		if "theme_locked" in global_node:
			_update_lock_text(global_node.theme_locked)
		if "current_style" in global_node:
			_update_style_visuals(global_node.current_style)
		if "current_theme_colors" in global_node and not global_node.current_theme_colors.is_empty():
			_update_theme_colors(global_node.current_theme_colors)
		_update_theme_button_text()
		_update_style_button_text()
	_update_shape_button_text()
	
	interface.scale = Vector2.ONE

func _on_style_changed(new_style: String) -> void:
	_update_style_button_text()
	_update_style_visuals(new_style)

func _update_style_visuals(style: String) -> void:
	if not is_instance_valid(title):
		return
	title.text = "pause menu"
	if style == "paper":
		title.material = preload("res://Assets/Textures/Paper/mat_paper_text.tres")
		title.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		title.add_theme_font_override("font", preload("res://Fonts/FirstTimeWriting.ttf"))
		title.remove_theme_color_override("font_shadow_color")
		title.remove_theme_constant_override("shadow_offset_x")
		title.remove_theme_constant_override("shadow_offset_y")
		title.add_theme_constant_override("outline_size", 2)
	else:
		title.material = null
		title.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		title.add_theme_font_override("font", preload("res://Fonts/Desert 6.ttf"))
		title.add_theme_font_size_override("font_size", 16)
		title.remove_theme_color_override("font_shadow_color")
		title.remove_theme_constant_override("shadow_offset_x")
		title.remove_theme_constant_override("shadow_offset_y")
		title.remove_theme_constant_override("outline_size")
		title.remove_theme_color_override("font_outline_color")
		title.remove_theme_color_override("font_color")

func _on_theme_color_changed(color_key: String, color: Color) -> void:
	if color_key == "text" and is_instance_valid(title):
		title.modulate = color
	_update_theme_button_text()

func _update_theme_colors(colors: Dictionary) -> void:
	if colors.has("text") and is_instance_valid(title):
		title.modulate = colors["text"]

func _on_theme_lock_changed(is_locked: bool) -> void:
	_update_lock_text(is_locked)

func _update_lock_text(is_locked: bool) -> void:
	if is_instance_valid(btn_lock):
		btn_lock.text = "lock: on" if is_locked else "lock: off"

func _update_style_button_text() -> void:
	if is_instance_valid(btn_style):
		var s_name = "classic"
		if Global.current_style == "paper":
			s_name = "paper"
		elif Global.current_style == "hatched":
			s_name = "hatched"
		btn_style.text = "style:" + s_name
	_update_theme_button_text()

func _clear_focus() -> void:
	var focus_owner = get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus_owner):
		focus_owner.release_focus()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_P or event.keycode == KEY_ESCAPE)):
		if is_in_theme_menu:
			_on_back_theme()
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(customize_buttons_container) and customize_buttons_container.visible:
			_on_back_customize_pressed()
			get_viewport().set_input_as_handled()
			return
		toggle_pause()
		get_viewport().set_input_as_handled()
		return

	if get_tree().paused:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_1:
			_on_shape_pressed()
			get_viewport().set_input_as_handled()
			return
		elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_2:
			_on_palette_pressed()
			get_viewport().set_input_as_handled()
			return
		elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_3:
			_on_style_pressed()
			get_viewport().set_input_as_handled()
			return
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE:
			_on_style_pressed()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_W or event.keycode == KEY_S or event.keycode == KEY_UP or event.keycode == KEY_DOWN or event.keycode == KEY_TAB)):
			var current_focus = get_viewport().gui_get_focus_owner()
			if not is_instance_valid(current_focus):
				if is_in_theme_menu:
					if is_instance_valid(btn_palette):
						btn_palette.grab_focus()
						get_viewport().set_input_as_handled()
						return
				elif is_instance_valid(customize_buttons_container) and customize_buttons_container.visible:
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

func toggle_pause(pause_only: bool = false) -> void:
	var is_paused = get_tree().paused
	
	if pause_only or not is_paused:
		if get_tree().paused == true: return
		
		_is_transitioning = true
		get_tree().paused = true
		visible = true
		modulate.a = 0.0
		
		if Global.current_style == "paper":
			interface.scale = Vector2(0.95, 0.95)
		else:
			interface.scale = Vector2.ONE
		
		_on_back_theme()
		_on_back_customize_pressed()
		_update_shape_button_text()
		_update_theme_button_text()
		_update_style_button_text()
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
		if Global.current_style == "paper":
			menu_tween.tween_property(interface, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			interface.scale = Vector2.ONE
		
		await menu_tween.finished
		_is_transitioning = false
		if is_instance_valid(btn_continue) and btn_continue.visible:
			btn_continue.grab_focus()
		else:
			_clear_focus()
	else:
		get_tree().paused = false
		_is_transitioning = true
		if menu_tween and menu_tween.is_valid():
			menu_tween.kill()
			
		menu_tween = create_tween()
		menu_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		menu_tween.set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		menu_tween.tween_property(self, "modulate:a", 0.0, 0.15)
		if Global.current_style == "paper":
			menu_tween.tween_property(interface, "scale", Vector2(0.95, 0.95), 0.15)
		else:
			interface.scale = Vector2.ONE
		
		await menu_tween.finished
		visible = false
		_is_transitioning = false
		
		_on_back_theme()
		_on_back_customize_pressed()
		
		if _pending_shape_change:
			_pending_shape_change = false
			_apply_pending_shape_change()

func _on_continue_pressed() -> void:
	toggle_pause()

func _on_leaderboard_pressed() -> void:
	var curr = get_tree().current_scene
	if is_instance_valid(curr) and curr.has_method("open_leaderboard_view"):
		visible = false
		curr.open_leaderboard_view(func():
			_play_return_animation(btn_leaderboard)
		)

func _play_return_animation(focus_target: Button = null) -> void:
	_is_transitioning = true
	visible = true
	modulate.a = 0.0
	if Global.current_style == "paper":
		interface.scale = Vector2(0.95, 0.95)
	else:
		interface.scale = Vector2.ONE
	if menu_tween and menu_tween.is_valid():
		menu_tween.kill()
	menu_tween = create_tween()
	menu_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	menu_tween.set_parallel(true)
	menu_tween.tween_property(self, "modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if Global.current_style == "paper":
		menu_tween.tween_property(interface, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		interface.scale = Vector2.ONE
	await menu_tween.finished
	_is_transitioning = false
	if is_instance_valid(focus_target) and focus_target.visible:
		focus_target.grab_focus()
	else:
		_clear_focus()

func _on_restart_pressed() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and global_node.has_method("reload_scene_smooth"):
		global_node.reload_scene_smooth()
	else:
		get_tree().paused = false
		get_tree().reload_current_scene()

func _on_customize_pressed() -> void:
	is_in_theme_menu = false
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(theme_buttons_container):
		theme_buttons_container.hide()
	if is_instance_valid(customize_buttons_container):
		customize_buttons_container.show()
	_clear_focus()

func _on_back_customize_pressed() -> void:
	is_in_theme_menu = false
	if is_instance_valid(theme_buttons_container):
		theme_buttons_container.hide()
	if is_instance_valid(customize_buttons_container):
		customize_buttons_container.hide()
	if is_instance_valid(main_buttons_container):
		main_buttons_container.show()
	_clear_focus()

func _on_shape_pressed() -> void:
	var shapes = ["Square", "Circle", "Triangle", "Star"]
	var next_idx = (Global.current_shape_index + 1) % shapes.size()
	Global.current_shape_index = next_idx
	_apply_pending_shape_change()
	_update_shape_button_text()

func _update_shape_button_text() -> void:
	if is_instance_valid(btn_shape):
		btn_shape.text = "shape"

func _update_theme_button_text() -> void:
	if is_instance_valid(btn_theme):
		btn_theme.text = "theme"
	if is_instance_valid(btn_palette):
		btn_palette.text = "palette"
		btn_palette.disabled = false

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
	is_in_theme_menu = true
	if is_instance_valid(customize_buttons_container):
		customize_buttons_container.hide()
	if is_instance_valid(theme_buttons_container):
		theme_buttons_container.show()
	_update_style_button_text()
	_clear_focus()

func _on_palette_pressed() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and global_node.has_method("cycle_theme"):
		global_node.cycle_theme()
		_update_theme_button_text()

func _on_style_pressed() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and global_node.has_method("toggle_style"):
		global_node.toggle_style()
		_update_style_button_text()

func _on_back_theme() -> void:
	is_in_theme_menu = false
	if is_instance_valid(theme_buttons_container):
		theme_buttons_container.hide()
	if is_instance_valid(customize_buttons_container):
		customize_buttons_container.show()
	_clear_focus()

func _on_lock_pressed() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and global_node.has_method("toggle_theme_lock"):
		var is_locked = global_node.toggle_theme_lock()
		_update_lock_text(is_locked)

func _on_tomain_pressed() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and global_node.has_method("change_scene_smooth"):
		global_node.change_scene_smooth("res://Scenes/UI/Menu.tscn")
	else:
		get_tree().paused = false
		get_tree().change_scene_to_file("res://Scenes/UI/Menu.tscn")
