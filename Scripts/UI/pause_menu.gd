extends Control

@onready var background: Panel = $Background
@onready var title: Label = $CenterContainer/Interface/MarginContainer/VBoxContainer/TitleContainer/Title
@onready var main_buttons_container: VBoxContainer = $CenterContainer/Interface/MarginContainer/VBoxContainer/Buttons
@onready var btn_continue: Button = $CenterContainer/Interface/MarginContainer/VBoxContainer/Buttons/Continue
@onready var btn_leaderboard: Button = $CenterContainer/Interface/MarginContainer/VBoxContainer/Buttons/Leaderboard
@onready var btn_restart: Button = $CenterContainer/Interface/MarginContainer/VBoxContainer/Buttons/Restart
@onready var btn_levels: Button = get_node_or_null("CenterContainer/Interface/MarginContainer/VBoxContainer/Buttons/Levels") as Button
@onready var btn_tomain: Button = $CenterContainer/Interface/MarginContainer/VBoxContainer/Buttons/ToMain

@onready var interface: Node2D = $CenterContainer/Interface
@onready var level_select: LevelSelect = find_child("LevelSelect", true, false) as LevelSelect

var _is_transitioning: bool = false
var _level_select_closed_frame: int = -1
var menu_tween: Tween = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if is_instance_valid(background):
		background.modulate = Color(1, 1, 1, 1)
	
	await get_tree().process_frame
	
	# Restart is not part of the pause menu anymore.
	if is_instance_valid(btn_restart):
		btn_restart.hide()
	_update_mode_buttons()

	var all_buttons = [
		btn_continue, btn_leaderboard, btn_levels, btn_tomain
	]
	for btn in all_buttons:
		if is_instance_valid(btn):
			if "enable_slide" in btn:
				btn.enable_slide = true
			if "spinning_edges" in btn:
				btn.spinning_edges = true
			if btn.has_method("_update_polygon_size"):
				btn._update_polygon_size()

	if is_instance_valid(btn_continue):
		btn_continue.pressed.connect(_on_continue_pressed)
	if is_instance_valid(btn_leaderboard):
		btn_leaderboard.pressed.connect(_on_leaderboard_pressed)
	if is_instance_valid(btn_levels):
		btn_levels.pressed.connect(_on_levels_pressed)
	if is_instance_valid(btn_tomain):
		btn_tomain.pressed.connect(_on_tomain_pressed)

	if is_instance_valid(level_select) and level_select.has_signal("back_pressed"):
		if not level_select.back_pressed.is_connected(_on_back_from_levels):
			level_select.back_pressed.connect(_on_back_from_levels)
		
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if global_node.has_signal("theme_color_changed"):
			global_node.theme_color_changed.connect(_on_theme_color_changed)
		if global_node.has_signal("style_changed"):
			global_node.style_changed.connect(_on_style_changed)
		if "current_style" in global_node:
			_update_style_visuals(global_node.current_style)
		if "current_theme_colors" in global_node and not global_node.current_theme_colors.is_empty():
			_update_theme_colors(global_node.current_theme_colors)
	
	interface.scale = Vector2.ONE

func _update_mode_buttons() -> void:
	# The Levels button is only available in regular, selectable levels.
	if is_instance_valid(btn_restart):
		btn_restart.hide()
	if is_instance_valid(btn_levels):
		var current_scene: Node = get_tree().current_scene
		var is_infinite_mode: bool = current_scene is InfiniteLevel
		btn_levels.visible = not is_infinite_mode

func _exit_tree() -> void:
	if get_tree():
		get_tree().paused = false

func _on_style_changed(new_style: String) -> void:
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

func _update_theme_colors(colors: Dictionary) -> void:
	if colors.has("text") and is_instance_valid(title):
		title.modulate = colors["text"]

func _clear_focus() -> void:
	var focus_owner = get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus_owner):
		focus_owner.release_focus()

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(level_select) and level_select.is_active:
		return
	if Engine.get_process_frames() == _level_select_closed_frame:
		return

	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_P or event.keycode == KEY_ESCAPE)):
		toggle_pause()
		get_viewport().set_input_as_handled()
		return

	if get_tree().paused:
		if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_W or event.keycode == KEY_S or event.keycode == KEY_UP or event.keycode == KEY_DOWN or event.keycode == KEY_TAB)):
			var current_focus = get_viewport().gui_get_focus_owner()
			if not is_instance_valid(current_focus):
				if is_instance_valid(main_buttons_container) and main_buttons_container.visible:
					if is_instance_valid(btn_continue):
						btn_continue.grab_focus()
						get_viewport().set_input_as_handled()
						return

func toggle_pause(pause_only: bool = false) -> void:
	var is_paused = get_tree().paused
	
	if pause_only or not is_paused:
		if get_tree().paused == true:
			return
		
		_is_transitioning = true
		_update_mode_buttons()
		get_tree().paused = true
		visible = true
		modulate.a = 0.0
		if is_instance_valid(interface):
			interface.visible = true
		if is_instance_valid(main_buttons_container):
			main_buttons_container.show()
		if is_instance_valid(level_select) and level_select.is_active:
			level_select.close()
		
		if Global.current_style == "paper":
			interface.scale = Vector2(0.95, 0.95)
		else:
			interface.scale = Vector2.ONE
		
		_clear_focus()
			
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
		if is_instance_valid(level_select) and level_select.is_active:
			level_select.close()
		if is_instance_valid(interface):
			interface.visible = true

func _on_continue_pressed() -> void:
	toggle_pause()

func _on_leaderboard_pressed() -> void:
	var curr = get_tree().current_scene
	if is_instance_valid(curr) and curr.has_method("open_leaderboard_view"):
		visible = false
		curr.open_leaderboard_view(func():
			_play_return_animation(btn_leaderboard)
		)

func _on_levels_pressed() -> void:
	var curr = get_tree().current_scene
	if curr is InfiniteLevel:
		return
	if is_instance_valid(curr) and curr.has_method("open_level_select"):
		visible = false
		curr.open_level_select(func():
			_play_return_animation(btn_levels)
		)
		return

	if not is_instance_valid(level_select) and ResourceLoader.exists("res://Scenes/UI/LevelSelect.tscn"):
		var ls_scene = load("res://Scenes/UI/LevelSelect.tscn")
		if ls_scene:
			level_select = ls_scene.instantiate() as LevelSelect
			add_child(level_select)
			if is_instance_valid(level_select) and level_select.has_signal("back_pressed"):
				level_select.back_pressed.connect(_on_back_from_levels)

	if is_instance_valid(level_select):
		if is_instance_valid(interface):
			interface.visible = false
		_clear_focus()
		level_select.open()

func _on_back_from_levels() -> void:
	_level_select_closed_frame = Engine.get_process_frames()
	if is_instance_valid(level_select) and level_select.is_active:
		level_select.close()
	if is_instance_valid(interface):
		interface.visible = true
	if is_instance_valid(main_buttons_container):
		main_buttons_container.show()
	_clear_focus()
	if is_instance_valid(btn_levels) and btn_levels.visible:
		btn_levels.grab_focus()

func _play_return_animation(focus_target: Button = null) -> void:
	_is_transitioning = true
	visible = true
	modulate.a = 0.0
	if is_instance_valid(interface):
		interface.visible = true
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
