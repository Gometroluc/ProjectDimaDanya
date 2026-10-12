extends Node2D

@onready var main_control: Control = get_node_or_null("UI/Main") if has_node("UI/Main") else find_child("Main", true, false)
@onready var bg: Control = main_control.get_node_or_null("Background") if is_instance_valid(main_control) else null
@onready var title: Label = main_control.find_child("Title", true, false) if is_instance_valid(main_control) else null

@onready var main_buttons_container: VBoxContainer = main_control.find_child("Buttons", true, false) if is_instance_valid(main_control) else null
@onready var btn_play: Button = main_control.find_child("Play", true, false) if is_instance_valid(main_control) else null
@onready var btn_levels: Button = main_control.find_child("Levels", true, false) if is_instance_valid(main_control) else null
@onready var btn_options: Button = main_control.find_child("Options", true, false) if is_instance_valid(main_control) else null

@onready var level_select: LevelSelect = main_control.find_child("LevelSelect", true, false) if is_instance_valid(main_control) else null
@onready var selection_indicator: Control = main_control.find_child("Selection", true, false) if is_instance_valid(main_control) else null

@onready var options_buttons_container: VBoxContainer = main_control.find_child("OptionsButtons", true, false) if is_instance_valid(main_control) else null
@onready var btn_shape: Button = main_control.find_child("Shape", true, false) if is_instance_valid(main_control) else null
@onready var btn_theme: Button = main_control.find_child("Theme", true, false) if is_instance_valid(main_control) else null
@onready var btn_lock: Button = main_control.find_child("LockTheme", true, false) if is_instance_valid(main_control) else null
@onready var btn_back_options: Button = main_control.find_child("BackOptions", true, false) if is_instance_valid(main_control) else null

var player_preview: Node2D = null

var is_customizing: bool = false
var is_magnified: bool = false
var is_mouse_over_player: bool = false
var is_btn_shape_hovered: bool = false

var player_idle_pos: Vector2 = Vector2(-64, 17)
var player_idle_scale: Vector2 = Vector2(0.28, 0.28)
var player_zoom_pos: Vector2 = Vector2(-62, 14)
var player_zoom_scale: Vector2 = Vector2(0.78, 0.78)

var magnification_tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	
	if not is_instance_valid(main_control):
		main_control = find_child("Main", true, false)
	if is_instance_valid(main_control):
		level_select = main_control.find_child("LevelSelect", true, false)
		selection_indicator = main_control.find_child("Selection", true, false)
		bg = main_control.get_node_or_null("Background")
		title = main_control.find_child("Title", true, false)
		main_buttons_container = main_control.find_child("Buttons", true, false)
		btn_play = main_control.find_child("Play", true, false)
		btn_levels = main_control.find_child("Levels", true, false)
		btn_options = main_control.find_child("Options", true, false)
		options_buttons_container = main_control.find_child("OptionsButtons", true, false)
		btn_shape = main_control.find_child("Shape", true, false)
		btn_theme = main_control.find_child("Theme", true, false)
		btn_lock = main_control.find_child("LockTheme", true, false)
		btn_back_options = main_control.find_child("BackOptions", true, false)
	
	if is_instance_valid(bg):
		bg.visible = false
		
	player_preview = find_child("PlayerPreview", true, false)
	if not is_instance_valid(player_preview):
		var player_scene = load("res://Scenes/GameObjects/Player.tscn")
		if player_scene:
			player_preview = player_scene.instantiate()
			add_child(player_preview)
			player_preview.position = Vector2(-64, 17)

	if is_instance_valid(player_preview):
		player_idle_pos = player_preview.position
		player_idle_scale = player_preview.scale
		player_preview.is_preview = true
		player_preview.set_physics_process(false)
		
		var player_canvas = player_preview.get_node_or_null("PlayerCanvas")
		if is_instance_valid(player_canvas):
			player_canvas.layer = 135
			
		var visuals = player_preview.get_node_or_null("Visuals")
		if is_instance_valid(visuals):
			visuals.scale = Vector2.ONE
			visuals.modulate.a = 1.0
		
	await get_tree().process_frame
	if is_instance_valid(btn_play):
		btn_play.pressed.connect(_on_play_pressed)
	if is_instance_valid(btn_levels):
		btn_levels.pressed.connect(_on_levels_pressed)
	if is_instance_valid(btn_options):
		btn_options.pressed.connect(_on_options_pressed)
		
	if is_instance_valid(level_select):
		level_select.back_pressed.connect(_on_back_to_main)
		
	if is_instance_valid(btn_shape):
		btn_shape.pressed.connect(_cycle_player_shape)
		btn_shape.mouse_entered.connect(_on_btn_shape_hover.bind(true))
		btn_shape.mouse_exited.connect(_on_btn_shape_hover.bind(false))
		btn_shape.focus_entered.connect(_on_btn_shape_hover.bind(true))
		btn_shape.focus_exited.connect(_on_btn_shape_hover.bind(false))
		_update_shape_button_text()
	if is_instance_valid(btn_theme):
		btn_theme.pressed.connect(_on_theme_pressed)
		_update_theme_button_text()
	if is_instance_valid(btn_lock):
		btn_lock.pressed.connect(_on_lock_pressed)
	if is_instance_valid(btn_back_options):
		btn_back_options.pressed.connect(_on_back_to_main)
		
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if global_node.has_signal("theme_color_changed"):
			global_node.theme_color_changed.connect(func(_k, _c): _update_theme_button_text())
		if global_node.has_signal("theme_lock_changed"):
			global_node.theme_lock_changed.connect(_on_theme_lock_changed)
		if "theme_locked" in global_node:
			_update_lock_text(global_node.theme_locked)
		_update_theme_button_text()

	_clear_focus()

func _clear_focus() -> void:
	var focus_owner = get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus_owner):
		focus_owner.release_focus()

func _on_theme_lock_changed(is_locked: bool) -> void:
	_update_lock_text(is_locked)

func _update_lock_text(is_locked: bool) -> void:
	if is_instance_valid(btn_lock):
		btn_lock.text = "Lock: ON" if is_locked else "Lock: OFF"

func _process(_delta: float) -> void:
	if not is_instance_valid(player_preview) or not player_preview.visible:
		return

	var global_mouse = get_global_mouse_position()
	var threshold: float = 38.0 if is_magnified else 20.0
	is_mouse_over_player = global_mouse.distance_to(player_preview.global_position) < threshold

	var should_magnify: bool = is_customizing and (is_mouse_over_player or is_btn_shape_hovered)
	if should_magnify != is_magnified:
		set_magnified(should_magnify)

func _on_btn_shape_hover(hovered: bool) -> void:
	is_btn_shape_hovered = hovered
	var should_magnify: bool = is_customizing and (is_mouse_over_player or is_btn_shape_hovered)
	if should_magnify != is_magnified:
		set_magnified(should_magnify)

func set_magnified(magnify: bool) -> void:
	is_magnified = magnify
	if not is_instance_valid(player_preview):
		return

	if magnification_tween and magnification_tween.is_valid():
		magnification_tween.kill()

	magnification_tween = create_tween().set_parallel(true)
	if is_magnified:
		magnification_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		magnification_tween.tween_property(player_preview, "position", player_zoom_pos, 0.35)
		magnification_tween.tween_property(player_preview, "scale", player_zoom_scale, 0.35)
	else:
		magnification_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		magnification_tween.tween_property(player_preview, "position", player_idle_pos, 0.28)
		magnification_tween.tween_property(player_preview, "scale", player_idle_scale, 0.28)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			_cycle_player_shape()
			get_viewport().set_input_as_handled()
			return
		elif event.keycode == KEY_2:
			_on_theme_pressed()
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		if is_customizing:
			_on_back_to_main()
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_W or event.keycode == KEY_S or event.keycode == KEY_UP or event.keycode == KEY_DOWN or event.keycode == KEY_TAB)):
		var current_focus = get_viewport().gui_get_focus_owner()
		if not is_instance_valid(current_focus):
			if is_customizing:
				if is_instance_valid(btn_shape):
					btn_shape.grab_focus()
					get_viewport().set_input_as_handled()
					return
			else:
				if is_instance_valid(main_buttons_container) and main_buttons_container.visible:
					if is_instance_valid(btn_play):
						btn_play.grab_focus()
						get_viewport().set_input_as_handled()
						return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if is_instance_valid(player_preview) and is_customizing:
			var global_mouse = get_global_mouse_position()
			var hit_dist = 42.0 if is_magnified else 24.0
			if global_mouse.distance_to(player_preview.global_position) < hit_dist:
				_cycle_player_shape()
				get_viewport().set_input_as_handled()

func _cycle_player_shape() -> void:
	if not is_instance_valid(player_preview):
		return
	
	var shapes: Array = player_preview.shape_names if "shape_names" in player_preview else ["Square", "Circle", "Triangle", "Star"]
	var current_idx = Global.current_shape_index
	var next_idx = (current_idx + 1) % shapes.size()
	
	Global.current_shape_index = next_idx
	
	player_preview.current_shape_index = next_idx
	if player_preview.has_method("set_shape"):
		player_preview.set_shape(shapes[next_idx], false)
		
	if "dash_sound" in player_preview and is_instance_valid(player_preview.dash_sound):
		var switch_snd = player_preview.dash_sound.duplicate()
		player_preview.add_child(switch_snd)
		switch_snd.pitch_scale = randf_range(1.8, 2.2)
		switch_snd.volume_db = -8.0
		switch_snd.play()
		switch_snd.finished.connect(switch_snd.queue_free)
		
	_update_shape_button_text()

func _update_shape_button_text() -> void:
	if is_instance_valid(btn_shape):
		btn_shape.text = "Shape"

func _update_theme_button_text() -> void:
	if is_instance_valid(btn_theme):
		btn_theme.text = "Theme"

func _on_theme_pressed() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and global_node.has_method("cycle_theme"):
		global_node.cycle_theme()
		_update_theme_button_text()
		
		if is_instance_valid(player_preview) and "dash_sound" in player_preview and is_instance_valid(player_preview.dash_sound):
			var swoosh = player_preview.dash_sound.duplicate()
			player_preview.add_child(swoosh)
			swoosh.pitch_scale = randf_range(0.3, 0.4)
			swoosh.volume_db = 2.0
			swoosh.play()
			swoosh.finished.connect(swoosh.queue_free)

func _on_lock_pressed() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and global_node.has_method("toggle_theme_lock"):
		var is_locked = global_node.toggle_theme_lock()
		_update_lock_text(is_locked)

func _on_play_pressed() -> void:
	var global_node = get_node_or_null("/root/Global")
	var target_scene = "res://Scenes/Levels/Test.tscn"
	if is_instance_valid(global_node) and "saved_level_path" in global_node and global_node.saved_level_path != "":
		target_scene = global_node.saved_level_path
	_load_level(target_scene)

func _load_level(path: String) -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		global_node.saved_level_path = path
		if global_node.has_method("change_scene_smooth"):
			global_node.change_scene_smooth(path)
			return
	get_tree().change_scene_to_file(path)

func _on_levels_pressed() -> void:
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.hide()
	if is_instance_valid(title):
		title.hide()
	if is_instance_valid(selection_indicator):
		selection_indicator.hide()
	if is_instance_valid(player_preview):
		player_preview.visible = false
		var player_canvas = player_preview.get_node_or_null("PlayerCanvas")
		if is_instance_valid(player_canvas):
			player_canvas.visible = false
	if is_instance_valid(level_select):
		level_select.open()
	_clear_focus()

func _on_options_pressed() -> void:
	is_customizing = true
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(level_select):
		level_select.close()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.show()
	if is_instance_valid(title):
		title.show()
	if is_instance_valid(selection_indicator):
		selection_indicator.show()

	_enter_customization_view()
	_clear_focus()

func _enter_customization_view() -> void:
	if not is_instance_valid(player_preview):
		return

	player_preview.visible = true
	player_preview.modulate.a = 1.0
	var player_canvas = player_preview.get_node_or_null("PlayerCanvas")
	if is_instance_valid(player_canvas):
		player_canvas.visible = true

	var dir_triangle = player_preview.get_node_or_null("PlayerCanvas/ForegroundVisuals/DirectionTriangle")
	if is_instance_valid(dir_triangle):
		dir_triangle.visible = true
	var dir_shadow = player_preview.get_node_or_null("Visuals/Shadows/DirectionTriangleShadow")
	if is_instance_valid(dir_shadow):
		dir_shadow.visible = true

	set_magnified(is_btn_shape_hovered or is_mouse_over_player)

func _on_back_to_main() -> void:
	is_customizing = false
	is_btn_shape_hovered = false
	is_mouse_over_player = false
	set_magnified(false)

	if is_instance_valid(level_select):
		level_select.close()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.hide()
	if is_instance_valid(title):
		title.show()
	if is_instance_valid(selection_indicator):
		selection_indicator.show()
	if is_instance_valid(main_buttons_container):
		main_buttons_container.show()
	_clear_focus()

	_exit_customization_view()

func _exit_customization_view() -> void:
	if is_instance_valid(player_preview):
		player_preview.visible = true
		player_preview.modulate.a = 1.0
		var player_canvas = player_preview.get_node_or_null("PlayerCanvas")
		if is_instance_valid(player_canvas):
			player_canvas.visible = true

		if magnification_tween and magnification_tween.is_valid():
			magnification_tween.kill()

		magnification_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		magnification_tween.tween_property(player_preview, "position", player_idle_pos, 0.30)
		magnification_tween.tween_property(player_preview, "scale", player_idle_scale, 0.30)

		var dir_triangle = player_preview.get_node_or_null("PlayerCanvas/ForegroundVisuals/DirectionTriangle")
		if is_instance_valid(dir_triangle):
			dir_triangle.visible = true
		var dir_shadow = player_preview.get_node_or_null("Visuals/Shadows/DirectionTriangleShadow")
		if is_instance_valid(dir_shadow):
			dir_shadow.visible = true
