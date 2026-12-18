extends Node2D

const SELECTION_FADE_IN_DURATION: float = 0.12
const SELECTION_FADE_OUT_DURATION: float = 0.22

@export_multiline var about_text: String = "by Dima and Danya"
@export var about_button_padding_x: float = 3.0
@export var customize_min_button_width: float = 72.0
@export var customize_button_padding_x: float = 6.0
@export var theme_split_gap: int = 4

@onready var main_control: Control = get_node_or_null("UI/Main") if has_node("UI/Main") else find_child("Main", true, false)
@onready var bg: Control = main_control.get_node_or_null("Background") if is_instance_valid(main_control) else null
@onready var title: Label = main_control.find_child("Title", true, false) if is_instance_valid(main_control) else null
@onready var title_shadow: Label = main_control.find_child("TitleShadow", true, false) if is_instance_valid(main_control) else null
@onready var title_container: Control = main_control.find_child("TitleContainer", true, false) if is_instance_valid(main_control) else null

var title_hatch_mat: ShaderMaterial = null

func _get_or_create_title_hatch_mat() -> ShaderMaterial:
	if title_hatch_mat == null:
		title_hatch_mat = ShaderMaterial.new()
		title_hatch_mat.shader = preload("res://Shaders/hatch_pattern.gdshader")
		title_hatch_mat.set_shader_parameter("stripe_interval", 2)
		title_hatch_mat.set_shader_parameter("transparent_bg", true)
		title_hatch_mat.set_shader_parameter("direction", 2)
	return title_hatch_mat

@onready var main_buttons_container: Control = main_control.find_child("Buttons", true, false) if is_instance_valid(main_control) else null
@onready var btn_play: Button = main_control.find_child("Play", true, false) if is_instance_valid(main_control) else null
@onready var btn_leaderboard: Button = main_control.find_child("Leaderboard", true, false) if is_instance_valid(main_control) else null
@onready var btn_options: Button = main_control.find_child("Options", true, false) if is_instance_valid(main_control) else null

@onready var play_buttons_container: Control = main_control.find_child("PlayButtons", true, false) if is_instance_valid(main_control) else null
@onready var btn_regular: Button = main_control.find_child("Regular", true, false) if is_instance_valid(main_control) else null
@onready var btn_infinite: Button = main_control.find_child("Infinite", true, false) if is_instance_valid(main_control) else null
@onready var btn_levels: Button = main_control.find_child("Levels", true, false) if is_instance_valid(main_control) else null
@onready var btn_back_play: Button = main_control.find_child("BackPlay", true, false) if is_instance_valid(main_control) else null

@onready var selection_indicator: Control = main_control.find_child("Selection", true, false) if is_instance_valid(main_control) else null

@onready var options_buttons_container: Control = main_control.find_child("OptionsButtons", true, false) if is_instance_valid(main_control) else null
@onready var btn_shape: Button = main_control.find_child("Shape", true, false) if is_instance_valid(main_control) else null
@onready var btn_name: Button = main_control.find_child("Name", true, false) if is_instance_valid(main_control) else null
@onready var btn_back_options: Button = main_control.find_child("BackOptions", true, false) if is_instance_valid(main_control) else null

var shape_split_row: HBoxContainer = null
var btn_shape_lock: Button = null
var _is_shape_locked: bool = false

var theme_split_row: HBoxContainer = null
var btn_palette: Button = null
var btn_lock: Button = null
var _is_theme_locked: bool = false

var _active_split_selection: Button = null

@onready var btn_about: Button = main_control.find_child("AboutButton", true, false) if is_instance_valid(main_control) else null
@onready var about_overlay: Control = main_control.find_child("AboutOverlay", true, false) if is_instance_valid(main_control) else null

var about_buttons_container: Control = null
var btn_back_about: Button = null
var _about_generated_buttons: bool = false
var _about_previous_focus: Control = null
var is_in_about_menu: bool = false

var level_select: Control = null
var player_preview: Node2D = null
var name_modal: NameEntryModal = null
var leaderboard_browser: LevelCompleteUI = null

var is_customizing: bool = false
var is_in_play_menu: bool = false
var is_in_levels_menu: bool = false
var is_transitioning: bool = false
var is_magnified: bool = false
var is_btn_shape_focused: bool = false
var _is_keyboard_nav: bool = false
var _selection_fade_tween: Tween = null
var _is_fading_out_selection: bool = false
var sim_dash_timer: float = 1.0
var sim_switch_timer: float = 3.5
var roam_center: Vector2 = Vector2(-70.0, -10.0)
var last_spin_switch_time: float = 0.0

var player_idle_pos: Vector2 = Vector2(-70.0, -12.0)
var player_idle_scale: Vector2 = Vector2(0.28, 0.28)
var player_zoom_pos: Vector2 = Vector2(-70.0, 0.0)
var player_zoom_scale: Vector2 = Vector2(0.78, 0.78)

var _idle_dir_shadow_radius: float = -1.0
var _idle_dir_shadow_scale: Vector2 = Vector2.ZERO
var _idle_dir_shadow_offset: Vector2 = Vector2.ZERO
var _idle_dir_shadow_angle_diff: float = 0.0

var is_touch_screen: bool = false

var magnification_tween: Tween
var _title_base_y: float = 0.0
var _title_base_y_set: bool = false
var _title_pos_tween: Tween

var _title_letters_root: Control = null
var _title_letter_labels: Array[Label] = []
var _title_letter_shadows: Array[Label] = []
var _title_letter_base_positions: Array[Vector2] = []
var _title_letter_tweens: Array[Tween] = []
var _is_mouse_over_title: bool = false
var _title_ripple_cooldown: float = 0.0
var _is_title_playing_entrance: bool = false
var _last_title_text: String = ""
var _last_title_font: Font = null
var _last_title_font_size: int = -1
var _last_title_size: Vector2 = Vector2(-1.0, -1.0)

func _get_screen_center_y() -> float:
	var cam := get_viewport().get_camera_2d()
	if is_instance_valid(cam):
		return cam.get_screen_center_position().y
	return 0.0

func _find_level_select_node() -> Control:
	if not is_instance_valid(main_control):
		return null
	var candidate := main_control.find_child("LevelSelect", true, false)
	if is_instance_valid(candidate):
		if candidate is LevelSelect or candidate.has_method("open"):
			return candidate as Control
		for child in candidate.find_children("*", "Control", true, false):
			if child is LevelSelect or child.has_method("open"):
				return child as Control
	for child in main_control.find_children("*", "Control", true, false):
		if child is LevelSelect or child.has_method("open"):
			return child as Control
	return candidate as Control

func _ready() -> void:
	is_touch_screen = DisplayServer.is_touchscreen_available()
	
	_setup_paper_background()
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	
	if not is_instance_valid(main_control):
		main_control = find_child("Main", true, false)
	if is_instance_valid(main_control):
		level_select = _find_level_select_node()
		selection_indicator = main_control.find_child("Selection", true, false)
		bg = main_control.get_node_or_null("Background")
		title = main_control.find_child("Title", true, false)
		title_shadow = main_control.find_child("TitleShadow", true, false)
		title_container = main_control.find_child("TitleContainer", true, false)
		if is_instance_valid(title):
			title.visibility_changed.connect(_on_title_visibility_changed)
			title.resized.connect(_on_title_resized)
		main_buttons_container = main_control.find_child("Buttons", true, false)
		btn_play = main_control.find_child("Play", true, false)
		btn_leaderboard = main_control.find_child("Leaderboard", true, false)
		btn_options = main_control.find_child("Options", true, false)
		play_buttons_container = main_control.find_child("PlayButtons", true, false)
		btn_regular = main_control.find_child("Regular", true, false)
		btn_infinite = main_control.find_child("Infinite", true, false)
		btn_levels = main_control.find_child("Levels", true, false)
		btn_back_play = main_control.find_child("BackPlay", true, false)
		options_buttons_container = main_control.find_child("OptionsButtons", true, false)
		btn_shape = main_control.find_child("Shape", true, false)
		btn_name = main_control.find_child("Name", true, false)
		btn_back_options = main_control.find_child("BackOptions", true, false)
		btn_about = main_control.find_child("AboutButton", true, false)
		about_overlay = main_control.find_child("AboutOverlay", true, false)

	if is_instance_valid(btn_about):
		btn_about.focus_mode = Control.FOCUS_NONE

	if is_instance_valid(bg):
		bg.visible = false
	if is_instance_valid(about_overlay):
		about_overlay.visible = false
		
	player_preview = find_child("PlayerPreview", true, false)
	if not is_instance_valid(player_preview):
		var player_scene = load("res://Scenes/GameObjects/Player.tscn")
		if player_scene:
			player_preview = player_scene.instantiate()
			add_child(player_preview)
			player_preview.position = player_idle_pos

	if is_instance_valid(player_preview):
		player_idle_pos = Vector2(-70.0, -12.0)
		player_preview.position = player_idle_pos
		player_idle_scale = player_preview.scale
		player_zoom_pos = Vector2(-70.0, _get_screen_center_y())
		player_preview.is_preview = true
		
		var player_canvas = player_preview.get_node_or_null("PlayerCanvas")
		if is_instance_valid(player_canvas):
			player_canvas.layer = 135
			
		var visuals = player_preview.get_node_or_null("Visuals")
		if is_instance_valid(visuals):
			visuals.scale = Vector2.ONE
			visuals.modulate.a = 1.0

	if not RenderingServer.frame_pre_draw.is_connected(_on_pre_draw):
		RenderingServer.frame_pre_draw.connect(_on_pre_draw)
	if not get_viewport().gui_focus_changed.is_connected(_on_gui_focus_changed):
		get_viewport().gui_focus_changed.connect(_on_gui_focus_changed)
		
	await get_tree().process_frame
	var title_node := _get_title_move_target()
	if is_instance_valid(title_node):
		_title_base_y = title_node.position.y
		_title_base_y_set = true
	_sync_level_select_spacing()
	_setup_customize_menu()
	_setup_about_menu()
	_connect_menu_button_hover()

	if is_instance_valid(btn_play):
		btn_play.pressed.connect(_on_play_pressed)
	if is_instance_valid(btn_leaderboard):
		btn_leaderboard.pressed.connect(_on_leaderboard_pressed)
	if is_instance_valid(btn_options):
		btn_options.pressed.connect(_on_options_pressed)
	if is_instance_valid(btn_regular):
		btn_regular.pressed.connect(_on_regular_pressed)
	if is_instance_valid(btn_infinite):
		btn_infinite.pressed.connect(_on_infinite_pressed)
	if is_instance_valid(btn_levels):
		btn_levels.pressed.connect(_on_levels_pressed)
	if is_instance_valid(btn_back_play):
		btn_back_play.pressed.connect(_on_back_play)
		
	if is_instance_valid(level_select) and level_select.has_signal("back_pressed"):
		if not level_select.back_pressed.is_connected(_on_back_from_levels):
			level_select.back_pressed.connect(_on_back_from_levels)
		
	if is_instance_valid(btn_shape):
		btn_shape.pressed.connect(_on_shape_pressed)
		btn_shape.focus_entered.connect(_on_btn_shape_focus.bind(true))
		btn_shape.focus_exited.connect(_on_btn_shape_focus.bind(false))
		_update_shape_button_text()
	if is_instance_valid(btn_shape_lock) and not btn_shape_lock.pressed.is_connected(_on_shape_lock_pressed):
		btn_shape_lock.pressed.connect(_on_shape_lock_pressed)
	if is_instance_valid(btn_name):
		btn_name.pressed.connect(_on_name_pressed)
		_update_name_button_text()
	if is_instance_valid(btn_back_options):
		btn_back_options.pressed.connect(_on_back_to_main)
	if is_instance_valid(btn_palette) and not btn_palette.pressed.is_connected(_on_palette_pressed):
		btn_palette.pressed.connect(_on_palette_pressed)
	if is_instance_valid(btn_lock) and not btn_lock.pressed.is_connected(_on_lock_pressed):
		btn_lock.pressed.connect(_on_lock_pressed)
	if is_instance_valid(btn_about):
		btn_about.focus_mode = Control.FOCUS_NONE
		if not btn_about.pressed.is_connected(_on_about_pressed):
			btn_about.pressed.connect(_on_about_pressed)
		if not btn_about.mouse_entered.is_connected(_on_about_mouse_entered):
			btn_about.mouse_entered.connect(_on_about_mouse_entered)

	_sync_about_menu_style()
		
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if global_node.has_signal("theme_color_changed"):
			global_node.theme_color_changed.connect(_on_theme_color_changed)
		if global_node.has_signal("theme_lock_changed"):
			global_node.theme_lock_changed.connect(_on_theme_lock_changed)
		if global_node.has_signal("shape_lock_changed"):
			global_node.shape_lock_changed.connect(_on_shape_lock_changed)
		if global_node.has_signal("style_changed"):
			global_node.style_changed.connect(_on_style_changed)
		if "theme_locked" in global_node:
			_is_theme_locked = bool(global_node.get("theme_locked"))
		if "shape_locked" in global_node:
			_is_shape_locked = bool(global_node.get("shape_locked"))
		if "current_style" in global_node:
			_update_style_visuals(global_node.current_style)
		else:
			_setup_animated_title(true)
		_update_theme_button_text()
		_update_shape_button_text()
		_update_name_button_text()
		_update_title_contrast()
	else:
		_setup_animated_title(true)

	_sync_customize_menu_style()
	_clear_focus()
	call_deferred("_check_first_time_name")
	call_deferred("_sync_level_select_spacing")
	call_deferred("_sync_customize_menu_style")
	call_deferred("_update_title_position")
	call_deferred("_sync_hover_focus")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT and not _is_keyboard_nav and not is_touch_screen and not _is_modal_open():
		_start_selection_fade_out()

func _is_modal_open() -> bool:
	if is_instance_valid(name_modal) and name_modal.visible:
		return true
	if is_instance_valid(leaderboard_browser) and leaderboard_browser.visible:
		return true
	return false

func _is_split_primary_button(btn: Control) -> bool:
	return is_instance_valid(btn) and (btn == btn_shape or btn == btn_palette)

func _is_split_secondary_button(btn: Control) -> bool:
	return is_instance_valid(btn) and (btn == btn_shape_lock or btn == btn_lock)

func _get_split_proxy_button(btn: Button) -> Button:
	if btn == btn_shape_lock:
		return btn_shape
	if btn == btn_lock:
		return btn_palette
	return btn

func _get_split_pair_right(btn: Button) -> Button:
	if btn == btn_shape:
		return btn_shape_lock
	if btn == btn_palette:
		return btn_lock
	return null

func _get_lock_label(is_locked: bool) -> String:
	return "lock: on" if is_locked else "lock: off"

func _is_button_logically_selected(btn: Button) -> bool:
	if not is_instance_valid(btn) or btn == btn_about:
		return false
	if _is_split_primary_button(btn) or _is_split_secondary_button(btn):
		var proxy := _get_split_proxy_button(btn)
		if not is_instance_valid(proxy) or not proxy.has_focus():
			return false
		if is_instance_valid(_active_split_selection) and (_active_split_selection == proxy or _get_split_proxy_button(_active_split_selection) == proxy):
			return _active_split_selection == btn
		return btn == proxy
	return btn.has_focus()

func _on_gui_focus_changed(node: Control) -> void:
	if is_instance_valid(node) and node is Button:
		var btn := node as Button
		if _is_split_primary_button(btn):
			var pair_right := _get_split_pair_right(btn)
			if _active_split_selection != btn and _active_split_selection != pair_right:
				_active_split_selection = btn
		else:
			_active_split_selection = null
	else:
		_active_split_selection = null
	_refresh_all_menu_button_colors()

func _apply_menu_button_colors(btn: Button, is_selected: bool, is_split: bool, normal_color: Color, selection_color: Color, press_color: Color) -> void:
	if not is_instance_valid(btn):
		return
	if btn.focus_mode == Control.FOCUS_NONE and not _is_split_secondary_button(btn) and btn != btn_about:
		return

	if not btn.get_meta("_hover_sb_suppressed", false):
		btn.set_meta("_base_has_hover_sb", btn.has_theme_stylebox_override("hover"))
		btn.set_meta("_base_hover_sb", btn.get_theme_stylebox("hover") if btn.has_theme_stylebox("hover") else null)

	if is_split:
		if is_selected:
			btn.add_theme_color_override("font_color", selection_color)
			btn.add_theme_color_override("font_focus_color", selection_color)
			btn.add_theme_color_override("font_hover_color", selection_color)
			btn.add_theme_color_override("font_hover_pressed_color", selection_color)
			btn.add_theme_color_override("font_pressed_color", press_color)
		else:
			btn.add_theme_color_override("font_color", normal_color)
			btn.add_theme_color_override("font_focus_color", normal_color)
			btn.add_theme_color_override("font_hover_color", normal_color if _is_keyboard_nav else selection_color)
			btn.add_theme_color_override("font_hover_pressed_color", normal_color if _is_keyboard_nav else press_color)
			btn.add_theme_color_override("font_pressed_color", press_color)
	else:
		btn.add_theme_color_override("font_color", normal_color)
		btn.add_theme_color_override("font_focus_color", selection_color)
		btn.add_theme_color_override("font_pressed_color", press_color)
		if _is_keyboard_nav and not is_selected:
			btn.add_theme_color_override("font_hover_color", normal_color)
			btn.add_theme_color_override("font_hover_pressed_color", normal_color)
		else:
			btn.add_theme_color_override("font_hover_color", selection_color)
			btn.add_theme_color_override("font_hover_pressed_color", press_color)

	var should_suppress_sb: bool = _is_keyboard_nav and not is_selected
	if should_suppress_sb:
		if btn.has_theme_stylebox("normal"):
			btn.add_theme_stylebox_override("hover", btn.get_theme_stylebox("normal"))
			btn.set_meta("_hover_sb_suppressed", true)
	elif btn.get_meta("_hover_sb_suppressed", false):
		var had_override: bool = bool(btn.get_meta("_base_has_hover_sb", false))
		var base_sb: StyleBox = btn.get_meta("_base_hover_sb", null) as StyleBox
		if had_override and is_instance_valid(base_sb):
			btn.add_theme_stylebox_override("hover", base_sb)
		else:
			btn.remove_theme_stylebox_override("hover")
		btn.set_meta("_hover_sb_suppressed", false)

func _refresh_level_select_hover_colors() -> void:
	if not is_instance_valid(level_select) or not level_select.visible:
		return
	for node in level_select.find_children("*", "BaseButton", true, false):
		if not (node is BaseButton):
			continue
		var lb := node as BaseButton
		if lb.disabled or lb.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if not lb.get_meta("_ls_hover_saved", false):
			lb.set_meta("_ls_hover_saved", true)
			lb.set_meta("_ls_has_font_hover", lb.has_theme_color_override("font_hover_color"))
			lb.set_meta("_ls_font_hover", lb.get_theme_color("font_hover_color"))
			lb.set_meta("_ls_has_font_hover_pressed", lb.has_theme_color_override("font_hover_pressed_color"))
			lb.set_meta("_ls_font_hover_pressed", lb.get_theme_color("font_hover_pressed_color"))
			lb.set_meta("_ls_has_hover_sb", lb.has_theme_stylebox_override("hover"))
			lb.set_meta("_ls_hover_sb", lb.get_theme_stylebox("hover") if lb.has_theme_stylebox("hover") else null)

		if _is_keyboard_nav and not lb.has_focus():
			var normal_c: Color = lb.get_theme_color("font_color")
			lb.add_theme_color_override("font_hover_color", normal_c)
			lb.add_theme_color_override("font_hover_pressed_color", normal_c)
			if lb.has_theme_stylebox("normal"):
				lb.add_theme_stylebox_override("hover", lb.get_theme_stylebox("normal"))
			lb.set_meta("_ls_hover_suppressed", true)
		elif lb.get_meta("_ls_hover_suppressed", false):
			if bool(lb.get_meta("_ls_has_font_hover", false)):
				lb.add_theme_color_override("font_hover_color", lb.get_meta("_ls_font_hover"))
			else:
				lb.remove_theme_color_override("font_hover_color")
			if bool(lb.get_meta("_ls_has_font_hover_pressed", false)):
				lb.add_theme_color_override("font_hover_pressed_color", lb.get_meta("_ls_font_hover_pressed"))
			else:
				lb.remove_theme_color_override("font_hover_pressed_color")
			var base_sb: StyleBox = lb.get_meta("_ls_hover_sb", null) as StyleBox
			if bool(lb.get_meta("_ls_has_hover_sb", false)) and is_instance_valid(base_sb):
				lb.add_theme_stylebox_override("hover", base_sb)
			else:
				lb.remove_theme_stylebox_override("hover")
			lb.set_meta("_ls_hover_suppressed", false)

func _refresh_all_menu_button_colors() -> void:
	var normal_color: Color = _get_normal_text_color()
	var selection_color: Color = _get_selection_color()
	var press_color: Color = _get_press_color()

	for btn in _get_menu_buttons():
		var is_split: bool = _is_split_primary_button(btn) or _is_split_secondary_button(btn)
		var is_selected: bool = _is_button_logically_selected(btn)
		_apply_menu_button_colors(btn, is_selected, is_split, normal_color, selection_color, press_color)

	if is_instance_valid(btn_about):
		var about_normal := normal_color
		var about_accent := selection_color
		var about_press := press_color
		var global_node = get_node_or_null("/root/Global")
		if is_instance_valid(global_node) and "current_theme_colors" in global_node and not global_node.current_theme_colors.is_empty():
			about_normal = global_node.current_theme_colors.get("text", about_normal)
			about_accent = global_node.current_theme_colors.get("caret", global_node.current_theme_colors.get("main", about_accent))
			about_press = global_node.current_theme_colors.get("main", about_accent)
		_apply_menu_button_colors(btn_about, false, false, about_normal, about_accent, about_press)

	_refresh_level_select_hover_colors()

func _kill_selection_fade_tween() -> void:
	if _selection_fade_tween and _selection_fade_tween.is_valid():
		_selection_fade_tween.kill()
	_selection_fade_tween = null

func _fade_selection_alpha(target_alpha: float, base_duration: float, clear_on_finish: bool) -> void:
	_kill_selection_fade_tween()
	if not is_instance_valid(selection_indicator):
		if clear_on_finish:
			_clear_focus()
		return
	var current_alpha: float = selection_indicator.modulate.a
	var delta_alpha: float = absf(target_alpha - current_alpha)
	if delta_alpha < 0.01:
		selection_indicator.modulate.a = target_alpha
		if clear_on_finish:
			_clear_focus()
		return
	var dur: float = maxf(0.04, base_duration * delta_alpha)
	_selection_fade_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_selection_fade_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_selection_fade_tween.tween_property(selection_indicator, "modulate:a", target_alpha, dur)
	if clear_on_finish:
		_selection_fade_tween.tween_callback(func():
			if _is_fading_out_selection:
				_clear_focus()
		)

func _focus_button_with_selection(btn: BaseButton) -> void:
	if not _is_base_button_hover_selectable(btn):
		return
	var focus_target: BaseButton = btn
	if btn is Button:
		var as_btn := btn as Button
		if _is_split_primary_button(as_btn) or _is_split_secondary_button(as_btn):
			_active_split_selection = as_btn
			var proxy := _get_split_proxy_button(as_btn)
			if is_instance_valid(proxy):
				focus_target = proxy
		else:
			_active_split_selection = null
	else:
		_active_split_selection = null

	var was_hidden: bool = is_instance_valid(selection_indicator) and not selection_indicator.visible
	var was_fading_out: bool = _is_fading_out_selection
	_kill_selection_fade_tween()
	_is_fading_out_selection = false

	if is_instance_valid(selection_indicator):
		if was_hidden:
			if "is_first" in selection_indicator:
				selection_indicator.is_first = true
			selection_indicator.modulate.a = 0.0
			selection_indicator.visible = true
			_fade_selection_alpha(1.0, SELECTION_FADE_IN_DURATION, false)
		elif was_fading_out or selection_indicator.modulate.a < 0.99:
			_fade_selection_alpha(1.0, SELECTION_FADE_IN_DURATION, false)

	if not focus_target.has_focus():
		focus_target.grab_focus()
	_refresh_all_menu_button_colors()

func _show_selection_and_focus_keyboard(btn: Control) -> void:
	if not is_instance_valid(btn) or btn == btn_about or not btn.is_visible_in_tree():
		return
	var focus_target: Control = btn
	if btn is Button:
		var as_btn := btn as Button
		if _is_split_primary_button(as_btn) or _is_split_secondary_button(as_btn):
			_active_split_selection = as_btn
			var proxy := _get_split_proxy_button(as_btn)
			if is_instance_valid(proxy):
				focus_target = proxy
		else:
			_active_split_selection = null
	else:
		_active_split_selection = null

	_kill_selection_fade_tween()
	_is_fading_out_selection = false
	if is_instance_valid(selection_indicator):
		selection_indicator.modulate.a = 1.0
		selection_indicator.visible = true
	if not focus_target.has_focus():
		focus_target.grab_focus()
	_refresh_all_menu_button_colors()

func _start_selection_fade_out() -> void:
	var focus_owner := get_viewport().gui_get_focus_owner()
	if not is_instance_valid(focus_owner):
		if is_instance_valid(selection_indicator) and selection_indicator.visible:
			_clear_focus()
		return
	if not is_instance_valid(selection_indicator) or not selection_indicator.visible:
		_clear_focus()
		return
	if _is_fading_out_selection:
		return
	_is_fading_out_selection = true
	_fade_selection_alpha(0.0, SELECTION_FADE_OUT_DURATION, true)

func _is_mouse_over_control(ctrl: Control) -> bool:
	if not is_instance_valid(ctrl) or not ctrl.is_visible_in_tree():
		return false
	return Rect2(Vector2.ZERO, ctrl.size).has_point(ctrl.get_local_mouse_position())

func _get_rect_in_container(ctrl: Control, container: Control) -> Rect2:
	var xform: Transform2D = container.get_global_transform_with_canvas().affine_inverse() * ctrl.get_global_transform_with_canvas()
	return xform * Rect2(Vector2.ZERO, ctrl.size)

func _is_base_button_hover_selectable(btn: BaseButton) -> bool:
	var is_secondary: bool = _is_split_secondary_button(btn)
	return (
		is_instance_valid(btn)
		and btn != btn_about
		and btn.is_visible_in_tree()
		and not btn.disabled
		and (btn.focus_mode != Control.FOCUS_NONE or is_secondary)
		and btn.mouse_filter != Control.MOUSE_FILTER_IGNORE
	)

func _find_menu_container_for_control(ctrl: Control) -> Control:
	if not is_instance_valid(ctrl):
		return null
	var containers: Array[Control] = [main_buttons_container, play_buttons_container, options_buttons_container, about_buttons_container]
	for container in containers:
		if is_instance_valid(container) and container.visible and container.is_ancestor_of(ctrl):
			return container
	if is_instance_valid(level_select) and level_select.visible and bool(level_select.get("is_active")) and level_select.is_ancestor_of(ctrl):
		return level_select
	return null

func _is_mouse_in_container_button_span(container: Control) -> bool:
	if not is_instance_valid(container) or not container.is_visible_in_tree():
		return false
	var local_mouse: Vector2 = container.get_local_mouse_position()
	var container_rect := Rect2(Vector2.ZERO, container.size)
	var clip_to_container: bool = (container == level_select)
	if clip_to_container and not container_rect.has_point(local_mouse):
		return false

	var has_span: bool = false
	var span_rect := Rect2()
	var buttons: Array[Node] = container.find_children("*", "BaseButton", true, false)
	for node in buttons:
		if not (node is BaseButton):
			continue
		var btn := node as BaseButton
		if not _is_base_button_hover_selectable(btn):
			continue
		if btn.size.x <= 0.0 or btn.size.y <= 0.0:
			continue
		var btn_rect := _get_rect_in_container(btn, container)
		if clip_to_container:
			if not btn_rect.intersects(container_rect):
				continue
			btn_rect = btn_rect.intersection(container_rect)
		if not has_span:
			span_rect = btn_rect
			has_span = true
		else:
			span_rect = span_rect.merge(btn_rect)

	return has_span and span_rect.has_point(local_mouse)

func _get_menu_buttons() -> Array[Button]:
	var result: Array[Button] = []
	var containers: Array[Control] = [main_buttons_container, play_buttons_container, options_buttons_container, about_buttons_container]
	for container in containers:
		if not is_instance_valid(container):
			continue
		for node in container.find_children("*", "Button", true, false):
			var btn := node as Button
			if is_instance_valid(btn) and btn != btn_about:
				result.append(btn)
	return result

func _register_button_hover(btn: Button) -> void:
	if not is_instance_valid(btn) or btn == btn_about or btn.has_meta("_hover_focus_bound"):
		return
	btn.set_meta("_hover_focus_bound", true)
	btn.mouse_entered.connect(_on_button_mouse_entered.bind(btn))
	btn.mouse_exited.connect(_on_button_mouse_exited)

func _connect_menu_button_hover() -> void:
	for btn in _get_menu_buttons():
		_register_button_hover(btn)

func _on_about_mouse_entered() -> void:
	if is_touch_screen or _is_keyboard_nav or _is_modal_open():
		return
	_start_selection_fade_out()

func _on_button_mouse_entered(btn: Button) -> void:
	if is_touch_screen or _is_keyboard_nav or _is_modal_open():
		return
	if not _is_base_button_hover_selectable(btn):
		return
	_focus_button_with_selection(btn)

func _on_button_mouse_exited() -> void:
	if is_touch_screen or _is_keyboard_nav or _is_modal_open():
		return
	call_deferred("_sync_hover_focus")

func _sync_hover_focus() -> void:
	if is_touch_screen or _is_keyboard_nav or _is_modal_open():
		return

	if is_instance_valid(level_select) and level_select.visible and bool(level_select.get("is_active")):
		if _is_mouse_over_control(level_select):
			for node in level_select.find_children("*", "BaseButton", true, false):
				if node is BaseButton:
					var lb := node as BaseButton
					if _is_base_button_hover_selectable(lb) and _is_mouse_over_control(lb):
						_focus_button_with_selection(lb)
						return
		var level_focus := get_viewport().gui_get_focus_owner()
		if is_instance_valid(level_focus) and level_select.is_ancestor_of(level_focus) and _is_mouse_in_container_button_span(level_select):
			if _is_fading_out_selection or (is_instance_valid(selection_indicator) and selection_indicator.modulate.a < 0.99):
				_is_fading_out_selection = false
				_fade_selection_alpha(1.0, SELECTION_FADE_IN_DURATION, false)
			return
		_start_selection_fade_out()
		return

	for btn in _get_menu_buttons():
		if _is_base_button_hover_selectable(btn) and _is_mouse_over_control(btn):
			_focus_button_with_selection(btn)
			return

	var current_focus := get_viewport().gui_get_focus_owner()
	if is_instance_valid(current_focus) and current_focus != btn_about:
		var active_container := _find_menu_container_for_control(current_focus)
		if is_instance_valid(active_container) and _is_mouse_in_container_button_span(active_container):
			if _is_fading_out_selection or (is_instance_valid(selection_indicator) and selection_indicator.modulate.a < 0.99):
				_is_fading_out_selection = false
				_fade_selection_alpha(1.0, SELECTION_FADE_IN_DURATION, false)
			return

	_start_selection_fade_out()

func _deferred_grab_focus(btn: Control) -> void:
	if _is_keyboard_nav and not is_touch_screen and not _is_modal_open() and is_instance_valid(btn) and btn != btn_about and btn.is_visible_in_tree():
		_show_selection_and_focus_keyboard(btn)

func _focus_default_or_hover(default_btn: Control) -> void:
	if _is_keyboard_nav and not is_touch_screen and is_instance_valid(default_btn) and default_btn != btn_about:
		call_deferred("_deferred_grab_focus", default_btn)
	else:
		call_deferred("_sync_hover_focus")

func _is_keyboard_confirm_event(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		return event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] or event.is_action_pressed("ui_accept")
	return event.is_action_pressed("ui_accept")

func _is_keyboard_nav_event(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_W, KEY_S, KEY_A, KEY_D, KEY_TAB, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			return true
		if (
			event.is_action_pressed("ui_up")
			or event.is_action_pressed("ui_down")
			or event.is_action_pressed("ui_left")
			or event.is_action_pressed("ui_right")
			or event.is_action_pressed("ui_focus_next")
			or event.is_action_pressed("ui_focus_prev")
			or event.is_action_pressed("ui_accept")
		):
			return true
	elif event is InputEventJoypadButton and event.pressed:
		return true
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		return true
	return false

func _get_customize_nav_rows() -> Array:
	var rows: Array = []
	if not is_instance_valid(options_buttons_container):
		return rows
	for child in options_buttons_container.get_children():
		if child is Button:
			var b := child as Button
			if is_instance_valid(b) and b.is_visible_in_tree() and b.focus_mode != Control.FOCUS_NONE:
				var single_row: Array[Button] = [b]
				rows.append(single_row)
		elif child == shape_split_row and is_instance_valid(shape_split_row) and shape_split_row.is_visible_in_tree():
			var s_row: Array[Button] = []
			if is_instance_valid(btn_shape) and btn_shape.is_visible_in_tree():
				s_row.append(btn_shape)
			if is_instance_valid(btn_shape_lock) and btn_shape_lock.is_visible_in_tree():
				s_row.append(btn_shape_lock)
			if not s_row.is_empty():
				rows.append(s_row)
		elif child == theme_split_row and is_instance_valid(theme_split_row) and theme_split_row.is_visible_in_tree():
			var t_row: Array[Button] = []
			if is_instance_valid(btn_palette) and btn_palette.is_visible_in_tree():
				t_row.append(btn_palette)
			if is_instance_valid(btn_lock) and btn_lock.is_visible_in_tree():
				t_row.append(btn_lock)
			if not t_row.is_empty():
				rows.append(t_row)
	return rows

func _handle_customize_keyboard_nav(event: InputEvent) -> bool:
	if not is_customizing or is_in_about_menu or not is_instance_valid(options_buttons_container) or not options_buttons_container.visible:
		return false

	var rows := _get_customize_nav_rows()
	if rows.is_empty():
		return false

	var active_btn: Button = _active_split_selection if is_instance_valid(_active_split_selection) else null
	if not is_instance_valid(active_btn):
		var fo := get_viewport().gui_get_focus_owner()
		if fo is Button:
			active_btn = fo as Button
	if not is_instance_valid(active_btn):
		return false

	var row_idx: int = -1
	var col_idx: int = -1
	var flat_buttons: Array[Button] = []
	var flat_idx: int = -1
	for i in range(rows.size()):
		var r: Array = rows[i]
		for j in range(r.size()):
			var rb := r[j] as Button
			if rb == active_btn:
				row_idx = i
				col_idx = j
				flat_idx = flat_buttons.size()
			flat_buttons.append(rb)

	if row_idx == -1:
		return false

	var is_key_press: bool = event is InputEventKey and event.pressed and not event.echo
	var is_confirm: bool = _is_keyboard_confirm_event(event)
	if is_confirm:
		if _is_split_secondary_button(active_btn):
			if active_btn == btn_shape_lock:
				_on_shape_lock_pressed()
			elif active_btn == btn_lock:
				_on_lock_pressed()
			return true
		return false

	var is_left: bool = event.is_action_pressed("ui_left") or (is_key_press and (event as InputEventKey).keycode in [KEY_LEFT, KEY_A])
	var is_right: bool = event.is_action_pressed("ui_right") or (is_key_press and (event as InputEventKey).keycode in [KEY_RIGHT, KEY_D])
	var is_up: bool = event.is_action_pressed("ui_up") or (is_key_press and (event as InputEventKey).keycode in [KEY_UP, KEY_W])
	var is_down: bool = event.is_action_pressed("ui_down") or (is_key_press and (event as InputEventKey).keycode in [KEY_DOWN, KEY_S])
	var is_prev: bool = event.is_action_pressed("ui_focus_prev") or (is_key_press and (event as InputEventKey).keycode == KEY_TAB and (event as InputEventKey).shift_pressed)
	var is_next: bool = (not is_prev) and (event.is_action_pressed("ui_focus_next") or (is_key_press and (event as InputEventKey).keycode == KEY_TAB and not (event as InputEventKey).shift_pressed))

	var cur_row: Array = rows[row_idx]
	if is_left:
		if cur_row.size() > 1 and col_idx > 0:
			_show_selection_and_focus_keyboard(cur_row[col_idx - 1] as Button)
		return true
	if is_right:
		if cur_row.size() > 1 and col_idx < cur_row.size() - 1:
			_show_selection_and_focus_keyboard(cur_row[col_idx + 1] as Button)
		return true
	if is_up:
		if row_idx > 0:
			var prev_row: Array = rows[row_idx - 1]
			var target_col: int = mini(col_idx, prev_row.size() - 1)
			_show_selection_and_focus_keyboard(prev_row[target_col] as Button)
		return true
	if is_down:
		if row_idx < rows.size() - 1:
			var next_row: Array = rows[row_idx + 1]
			var target_col: int = mini(col_idx, next_row.size() - 1)
			_show_selection_and_focus_keyboard(next_row[target_col] as Button)
		return true
	if is_prev and not flat_buttons.is_empty():
		var prev_fb := flat_buttons[(flat_idx - 1 + flat_buttons.size()) % flat_buttons.size()]
		_show_selection_and_focus_keyboard(prev_fb)
		return true
	if is_next and not flat_buttons.is_empty():
		var next_fb := flat_buttons[(flat_idx + 1) % flat_buttons.size()]
		_show_selection_and_focus_keyboard(next_fb)
		return true

	return false

func _input(event: InputEvent) -> void:
	if _is_modal_open():
		return

	if _is_fading_out_selection and _is_keyboard_confirm_event(event):
		_clear_focus()
		get_viewport().set_input_as_handled()
		return

	if _is_keyboard_nav_event(event):
		var was_keyboard: bool = _is_keyboard_nav
		_is_keyboard_nav = true
		if _is_fading_out_selection or (is_instance_valid(selection_indicator) and selection_indicator.visible and selection_indicator.modulate.a < 0.99):
			_kill_selection_fade_tween()
			_is_fading_out_selection = false
			if is_instance_valid(selection_indicator):
				selection_indicator.modulate.a = 1.0
		if _handle_customize_keyboard_nav(event):
			get_viewport().set_input_as_handled()
			if not was_keyboard:
				_refresh_all_menu_button_colors()
			return
		if not was_keyboard:
			_refresh_all_menu_button_colors()
		return

	if event is InputEventMouseMotion and event.relative.length_squared() > 0.0:
		var was_keyboard: bool = _is_keyboard_nav
		_is_keyboard_nav = false
		if was_keyboard:
			_refresh_all_menu_button_colors()
		_sync_hover_focus()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			var was_keyboard: bool = _is_keyboard_nav
			_is_keyboard_nav = false
			if was_keyboard:
				_refresh_all_menu_button_colors()
			call_deferred("_sync_hover_focus")

func _get_customize_ref_container() -> Control:
	if is_instance_valid(main_buttons_container):
		return main_buttons_container
	if is_instance_valid(play_buttons_container):
		return play_buttons_container
	return options_buttons_container

func _get_customize_ref_button() -> Button:
	if is_instance_valid(btn_play):
		return btn_play
	if is_instance_valid(btn_regular):
		return btn_regular
	if is_instance_valid(btn_back_play):
		return btn_back_play
	if is_instance_valid(btn_name):
		return btn_name
	return btn_back_options

func _get_selection_color() -> Color:
	var fallback := Color(0.4, 0.8509804, 0.9372549, 1.0)
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_theme_colors" in global_node and not global_node.current_theme_colors.is_empty():
		return global_node.current_theme_colors.get("caret", global_node.current_theme_colors.get("main", fallback))
	var ref_btn := _get_customize_ref_button()
	if is_instance_valid(ref_btn) and ref_btn.has_theme_color_override("font_focus_color"):
		return ref_btn.get_theme_color("font_focus_color")
	return fallback

func _get_press_color() -> Color:
	var fallback := _get_selection_color()
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_theme_colors" in global_node and not global_node.current_theme_colors.is_empty():
		return global_node.current_theme_colors.get("main", fallback)
	return fallback

func _get_normal_text_color() -> Color:
	var fallback := Color(0.9384497, 0.9384497, 0.93844944, 1.0)
	var ref_btn := _get_customize_ref_button()
	if is_instance_valid(ref_btn) and ref_btn.has_theme_color_override("font_color"):
		return ref_btn.get_theme_color("font_color")
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_theme_colors" in global_node and not global_node.current_theme_colors.is_empty():
		return global_node.current_theme_colors.get("text", fallback)
	return fallback

func _setup_customize_menu() -> void:
	if not is_instance_valid(main_control) or not is_instance_valid(options_buttons_container):
		return

	var ref_btn := _get_customize_ref_button()

	var legacy_trail: Node = options_buttons_container.find_child("Trail", true, false)
	if not is_instance_valid(legacy_trail):
		legacy_trail = main_control.find_child("Trail", true, false)
	if is_instance_valid(legacy_trail):
		if legacy_trail.get_parent():
			legacy_trail.get_parent().remove_child(legacy_trail)
		legacy_trail.queue_free()

	# --- Shape split row: [Shape | LockShape] ---
	var shape_insert_idx: int = 0
	if is_instance_valid(btn_shape) and btn_shape.get_parent() == options_buttons_container:
		shape_insert_idx = btn_shape.get_index()

	shape_split_row = options_buttons_container.find_child("ShapeSplitRow", true, false) as HBoxContainer
	if not is_instance_valid(shape_split_row):
		shape_split_row = HBoxContainer.new()
		shape_split_row.name = "ShapeSplitRow"
		shape_split_row.alignment = BoxContainer.ALIGNMENT_BEGIN
		shape_split_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shape_split_row.size_flags_horizontal = Control.SIZE_FILL
		shape_split_row.add_theme_constant_override("separation", theme_split_gap)
		options_buttons_container.add_child(shape_split_row)
		options_buttons_container.move_child(shape_split_row, mini(shape_insert_idx, options_buttons_container.get_child_count() - 1))

	if is_instance_valid(btn_shape):
		if btn_shape.get_parent() != shape_split_row:
			if btn_shape.get_parent():
				btn_shape.get_parent().remove_child(btn_shape)
			shape_split_row.add_child(btn_shape)
	else:
		btn_shape = _duplicate_styled_button(ref_btn, "Shape", "shape")
		shape_split_row.add_child(btn_shape)

	if not is_instance_valid(btn_shape_lock):
		btn_shape_lock = options_buttons_container.find_child("LockShape", true, false) as Button
	if not is_instance_valid(btn_shape_lock):
		btn_shape_lock = main_control.find_child("LockShape", true, false) as Button
	if is_instance_valid(btn_shape_lock):
		if btn_shape_lock.get_parent() != shape_split_row:
			if btn_shape_lock.get_parent():
				btn_shape_lock.get_parent().remove_child(btn_shape_lock)
			shape_split_row.add_child(btn_shape_lock)
	else:
		btn_shape_lock = _duplicate_styled_button(ref_btn, "LockShape", _get_lock_label(_is_shape_locked))
		shape_split_row.add_child(btn_shape_lock)

	btn_shape.text = "shape"
	btn_shape.visible = true
	btn_shape.disabled = false
	btn_shape.focus_mode = Control.FOCUS_ALL
	btn_shape.mouse_filter = Control.MOUSE_FILTER_STOP
	shape_split_row.move_child(btn_shape, 0)

	btn_shape_lock.text = _get_lock_label(_is_shape_locked)
	btn_shape_lock.visible = true
	btn_shape_lock.disabled = false
	btn_shape_lock.focus_mode = Control.FOCUS_NONE
	btn_shape_lock.mouse_filter = Control.MOUSE_FILTER_STOP
	shape_split_row.move_child(btn_shape_lock, 1)

	# --- Theme split row: [Palette | LockTheme] ---
	var legacy_theme_container: Control = main_control.find_child("ThemeMenuButtons", true, false) as Control
	var legacy_btn_theme: Button = options_buttons_container.find_child("Theme", true, false) as Button
	var insert_idx: int = (shape_split_row.get_index() + 1) if (is_instance_valid(shape_split_row) and shape_split_row.get_parent() == options_buttons_container) else 1
	if is_instance_valid(legacy_btn_theme) and legacy_btn_theme.get_parent() == options_buttons_container:
		insert_idx = legacy_btn_theme.get_index()

	theme_split_row = options_buttons_container.find_child("ThemeSplitRow", true, false) as HBoxContainer
	if not is_instance_valid(theme_split_row):
		theme_split_row = HBoxContainer.new()
		theme_split_row.name = "ThemeSplitRow"
		theme_split_row.alignment = BoxContainer.ALIGNMENT_BEGIN
		theme_split_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		theme_split_row.size_flags_horizontal = Control.SIZE_FILL
		theme_split_row.add_theme_constant_override("separation", theme_split_gap)
		options_buttons_container.add_child(theme_split_row)
		options_buttons_container.move_child(theme_split_row, mini(insert_idx, options_buttons_container.get_child_count() - 1))

	if not is_instance_valid(btn_palette):
		btn_palette = options_buttons_container.find_child("Palette", true, false) as Button
	if not is_instance_valid(btn_palette):
		btn_palette = main_control.find_child("Palette", true, false) as Button
	if is_instance_valid(btn_palette):
		if btn_palette.get_parent() != theme_split_row:
			if btn_palette.get_parent():
				btn_palette.get_parent().remove_child(btn_palette)
			theme_split_row.add_child(btn_palette)
	else:
		btn_palette = _duplicate_styled_button(ref_btn, "Palette", "palette")
		theme_split_row.add_child(btn_palette)

	if not is_instance_valid(btn_lock):
		btn_lock = options_buttons_container.find_child("LockTheme", true, false) as Button
	if not is_instance_valid(btn_lock):
		btn_lock = options_buttons_container.find_child("Lock", true, false) as Button
	if not is_instance_valid(btn_lock):
		btn_lock = main_control.find_child("LockTheme", true, false) as Button
	if is_instance_valid(btn_lock):
		if btn_lock.get_parent() != theme_split_row:
			if btn_lock.get_parent():
				btn_lock.get_parent().remove_child(btn_lock)
			theme_split_row.add_child(btn_lock)
	else:
		btn_lock = _duplicate_styled_button(ref_btn, "LockTheme", _get_lock_label(_is_theme_locked))
		theme_split_row.add_child(btn_lock)

	btn_palette.text = "palette"
	btn_palette.visible = true
	btn_palette.disabled = false
	btn_palette.focus_mode = Control.FOCUS_ALL
	btn_palette.mouse_filter = Control.MOUSE_FILTER_STOP
	theme_split_row.move_child(btn_palette, 0)

	btn_lock.text = _get_lock_label(_is_theme_locked)
	btn_lock.visible = true
	btn_lock.disabled = false
	btn_lock.focus_mode = Control.FOCUS_NONE
	btn_lock.mouse_filter = Control.MOUSE_FILTER_STOP
	theme_split_row.move_child(btn_lock, 1)

	if is_instance_valid(legacy_btn_theme):
		if legacy_btn_theme.get_parent():
			legacy_btn_theme.get_parent().remove_child(legacy_btn_theme)
		legacy_btn_theme.queue_free()

	if is_instance_valid(legacy_theme_container):
		legacy_theme_container.hide()

	_sync_customize_menu_style()

func _duplicate_styled_button(ref_btn: Button, node_name: String, label_text: String) -> Button:
	var btn: Button = null
	if is_instance_valid(ref_btn):
		btn = ref_btn.duplicate(Node.DUPLICATE_GROUPS | Node.DUPLICATE_SCRIPTS) as Button
	if not is_instance_valid(btn):
		btn = Button.new()
	btn.name = node_name
	btn.text = label_text
	btn.visible = true
	btn.disabled = false
	return btn

func _sync_button_style_from_ref(btn: Button, ref_btn: Button) -> void:
	if not is_instance_valid(btn) or not is_instance_valid(ref_btn) or btn == ref_btn:
		return
	btn.material = ref_btn.material
	btn.texture_filter = ref_btn.texture_filter
	btn.theme = ref_btn.theme
	btn.theme_type_variation = ref_btn.theme_type_variation
	btn.alignment = ref_btn.alignment
	if ref_btn.has_theme_font_override("font"):
		btn.add_theme_font_override("font", ref_btn.get_theme_font("font"))
	else:
		btn.remove_theme_font_override("font")
	if ref_btn.has_theme_font_size_override("font_size"):
		btn.add_theme_font_size_override("font_size", ref_btn.get_theme_font_size("font_size"))
	else:
		btn.remove_theme_font_size_override("font_size")
	if ref_btn.has_theme_constant_override("outline_size"):
		btn.add_theme_constant_override("outline_size", ref_btn.get_theme_constant("outline_size"))
	else:
		btn.remove_theme_constant_override("outline_size")
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_outline_color"]:
		if ref_btn.has_theme_color_override(k):
			btn.add_theme_color_override(k, ref_btn.get_theme_color(k))
		else:
			btn.remove_theme_color_override(k)
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		if ref_btn.has_theme_stylebox_override(s):
			btn.add_theme_stylebox_override(s, ref_btn.get_theme_stylebox(s))
		else:
			btn.remove_theme_stylebox_override(s)
	btn.set_meta("_hover_sb_suppressed", false)

func _enforce_button_horizontal_padding(btn: Button, min_pad_x: float) -> void:
	if not is_instance_valid(btn):
		return
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		if btn.has_theme_stylebox(s):
			var sb: StyleBox = btn.get_theme_stylebox(s)
			if is_instance_valid(sb):
				var left_m: float = maxf(0.0, sb.get_margin(SIDE_LEFT))
				var right_m: float = maxf(0.0, sb.get_margin(SIDE_RIGHT))
				if left_m < min_pad_x or right_m < min_pad_x:
					var sb_copy: StyleBox = sb.duplicate() as StyleBox
					if is_instance_valid(sb_copy):
						sb_copy.content_margin_left = maxf(left_m, min_pad_x)
						sb_copy.content_margin_right = maxf(right_m, min_pad_x)
						btn.add_theme_stylebox_override(s, sb_copy)
	btn.set_meta("_hover_sb_suppressed", false)

func _set_button_exact_horizontal_padding(btn: Button, pad_x: float) -> void:
	if not is_instance_valid(btn):
		return
	var clamped_pad: float = maxf(0.0, pad_x)
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		if btn.has_theme_stylebox(s):
			var sb: StyleBox = btn.get_theme_stylebox(s)
			if is_instance_valid(sb):
				var sb_copy: StyleBox = sb.duplicate() as StyleBox
				if is_instance_valid(sb_copy):
					sb_copy.content_margin_left = clamped_pad
					sb_copy.content_margin_right = clamped_pad
					btn.add_theme_stylebox_override(s, sb_copy)
	btn.set_meta("_hover_sb_suppressed", false)

func _size_flag_for_alignment(align: HorizontalAlignment) -> int:
	match align:
		HORIZONTAL_ALIGNMENT_LEFT:
			return Control.SIZE_SHRINK_BEGIN
		HORIZONTAL_ALIGNMENT_RIGHT:
			return Control.SIZE_SHRINK_END
		_:
			return Control.SIZE_SHRINK_CENTER

func _get_customize_buttons() -> Array[Button]:
	var result: Array[Button] = []
	if not is_instance_valid(options_buttons_container):
		return result
	for node in options_buttons_container.find_children("*", "Button", true, false):
		var btn := node as Button
		if is_instance_valid(btn):
			result.append(btn)
	return result

func _sync_customize_menu_style() -> void:
	if not is_instance_valid(options_buttons_container):
		return
	var ref_container := _get_customize_ref_container()
	var ref_btn := _get_customize_ref_button()

	if is_instance_valid(ref_container) and ref_container != options_buttons_container:
		if options_buttons_container is BoxContainer and ref_container is BoxContainer:
			(options_buttons_container as BoxContainer).alignment = (ref_container as BoxContainer).alignment
		if ref_container.has_theme_constant_override("separation"):
			options_buttons_container.add_theme_constant_override("separation", ref_container.get_theme_constant("separation"))

	if is_instance_valid(shape_split_row):
		shape_split_row.alignment = BoxContainer.ALIGNMENT_BEGIN
		shape_split_row.add_theme_constant_override("separation", theme_split_gap)
	if is_instance_valid(theme_split_row):
		theme_split_row.alignment = BoxContainer.ALIGNMENT_BEGIN
		theme_split_row.add_theme_constant_override("separation", theme_split_gap)

	for btn in _get_customize_buttons():
		if is_instance_valid(ref_btn):
			_sync_button_style_from_ref(btn, ref_btn)
		btn.autowrap_mode = TextServer.AUTOWRAP_OFF
		btn.clip_text = false
		btn.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		_enforce_button_horizontal_padding(btn, customize_button_padding_x)

	_update_lock_visuals()
	_update_customize_menu_layout()
	_update_customize_focus_neighbors()
	_refresh_all_menu_button_colors()

func _compute_button_height(btn: Button, fallback_h: float = 18.0) -> float:
	if not is_instance_valid(btn):
		return fallback_h
	if btn.size.y > 0.0:
		return btn.size.y
	if btn.custom_minimum_size.y > 0.0:
		return btn.custom_minimum_size.y
	return fallback_h

func _compute_text_width(btn: Button, text_str: String, min_pad_x: float = 0.0) -> float:
	if not is_instance_valid(btn):
		return ceilf(min_pad_x * 2.0)
	var font: Font = btn.get_theme_font("font")
	var font_size: int = btn.get_theme_font_size("font_size")
	var text_w: float = 0.0
	if is_instance_valid(font):
		text_w = font.get_string_size(text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x

	var outline_size: int = btn.get_theme_constant("outline_size") if btn.has_theme_constant("outline_size") else 0
	var sb_pad_x: float = 0.0
	for s in ["normal", "hover", "pressed", "focus"]:
		if btn.has_theme_stylebox(s):
			var sb: StyleBox = btn.get_theme_stylebox(s)
			if is_instance_valid(sb):
				var cur_pad: float = maxf(0.0, sb.get_margin(SIDE_LEFT)) + maxf(0.0, sb.get_margin(SIDE_RIGHT))
				sb_pad_x = maxf(sb_pad_x, cur_pad)

	var total_pad_x: float = maxf(min_pad_x * 2.0, sb_pad_x)
	return ceilf(text_w + total_pad_x + maxf(0.0, float(outline_size) * 2.0) + 2.0)

func _compute_button_text_width(btn: Button, min_pad_x: float = 0.0) -> float:
	if not is_instance_valid(btn):
		return ceilf(min_pad_x * 2.0)
	return _compute_text_width(btn, btn.text, min_pad_x)

func _compute_tight_button_width(btn: Button, pad_x: float = 0.0) -> float:
	if not is_instance_valid(btn):
		return ceilf(maxf(0.0, pad_x) * 2.0)
	var font: Font = btn.get_theme_font("font")
	var font_size: int = btn.get_theme_font_size("font_size")
	var text_w: float = 0.0
	if is_instance_valid(font):
		text_w = font.get_string_size(btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var outline_size: int = btn.get_theme_constant("outline_size") if btn.has_theme_constant("outline_size") else 0
	var outline_pad: float = 0.0
	if outline_size > 0 and btn.get_theme_color("font_outline_color").a > 0.0:
		outline_pad = float(outline_size) * 2.0
	return ceilf(text_w + maxf(0.0, pad_x) * 2.0 + outline_pad)

func _compute_lock_button_min_width(btn: Button) -> float:
	if not is_instance_valid(btn):
		return 0.0
	return maxf(
		_compute_text_width(btn, "lock: on", customize_button_padding_x),
		_compute_text_width(btn, "lock: off", customize_button_padding_x)
	)

func _update_customize_menu_layout() -> void:
	if not is_instance_valid(options_buttons_container):
		return

	var ref_container := _get_customize_ref_container()
	var ref_btn := _get_customize_ref_button()
	var ref_h: float = _compute_button_height(ref_btn, 18.0)
	var ref_w: float = ref_btn.size.x if is_instance_valid(ref_btn) and ref_btn.size.x > 0.0 else 0.0

	var max_single_w: float = 0.0
	var single_buttons: Array[Button] = []
	for child in options_buttons_container.get_children():
		if child is Button:
			var sb := child as Button
			single_buttons.append(sb)
			var needed: float = _compute_button_text_width(sb, customize_button_padding_x)
			max_single_w = maxf(max_single_w, needed)

	var shape_min: float = _compute_button_text_width(btn_shape, customize_button_padding_x) if is_instance_valid(btn_shape) else 0.0
	var shape_lock_min: float = _compute_lock_button_min_width(btn_shape_lock)
	var pal_min: float = _compute_button_text_width(btn_palette, customize_button_padding_x) if is_instance_valid(btn_palette) else 0.0
	var theme_lock_min: float = _compute_lock_button_min_width(btn_lock)

	var left_col_min: float = maxf(shape_min, pal_min)
	var lock_col_min: float = maxf(shape_lock_min, theme_lock_min)
	var has_split_pair: bool = (is_instance_valid(btn_shape) and is_instance_valid(btn_shape_lock)) or (is_instance_valid(btn_palette) and is_instance_valid(btn_lock))
	var split_min: float = (left_col_min + float(theme_split_gap) + lock_col_min) if has_split_pair else maxf(left_col_min, lock_col_min)

	var row_w: float = maxf(maxf(customize_min_button_width, ref_w), maxf(max_single_w, split_min))

	for sb in single_buttons:
		sb.size_flags_horizontal = Control.SIZE_FILL
		sb.custom_minimum_size = Vector2(row_w, ref_h)
		sb.reset_size()

	var extra_w: float = maxf(0.0, row_w - split_min)
	var left_w: float = left_col_min + floorf(extra_w * 0.5)
	var right_w: float = row_w - float(theme_split_gap) - left_w

	var split_configs: Array = [
		[shape_split_row, btn_shape, btn_shape_lock],
		[theme_split_row, btn_palette, btn_lock]
	]
	for cfg in split_configs:
		var row: HBoxContainer = cfg[0] as HBoxContainer
		var l_btn: Button = cfg[1] as Button
		var r_btn: Button = cfg[2] as Button
		if not is_instance_valid(row):
			continue
		row.size_flags_horizontal = Control.SIZE_FILL
		row.custom_minimum_size = Vector2(row_w, ref_h)
		if is_instance_valid(l_btn) and is_instance_valid(r_btn):
			l_btn.size_flags_horizontal = Control.SIZE_FILL
			r_btn.size_flags_horizontal = Control.SIZE_FILL
			l_btn.custom_minimum_size = Vector2(left_w, ref_h)
			r_btn.custom_minimum_size = Vector2(right_w, ref_h)
			l_btn.reset_size()
			r_btn.reset_size()
		elif is_instance_valid(l_btn):
			l_btn.custom_minimum_size = Vector2(row_w, ref_h)
			l_btn.reset_size()
		elif is_instance_valid(r_btn):
			r_btn.custom_minimum_size = Vector2(row_w, ref_h)
			r_btn.reset_size()
		row.queue_sort()
		row.reset_size()

	options_buttons_container.custom_minimum_size.x = row_w
	if is_instance_valid(ref_container) and is_equal_approx(options_buttons_container.anchor_left, options_buttons_container.anchor_right):
		if ref_container.grow_horizontal == Control.GROW_DIRECTION_BEGIN:
			options_buttons_container.offset_right = ref_container.offset_right
			options_buttons_container.offset_left = ref_container.offset_right - row_w
		elif ref_container.grow_horizontal == Control.GROW_DIRECTION_BOTH:
			var center_x: float = (ref_container.offset_left + ref_container.offset_right) * 0.5
			options_buttons_container.offset_left = center_x - row_w * 0.5
			options_buttons_container.offset_right = center_x + row_w * 0.5
		else:
			options_buttons_container.offset_left = ref_container.offset_left
			options_buttons_container.offset_right = ref_container.offset_left + row_w

		var parent_ctrl: Control = options_buttons_container.get_parent() as Control
		if is_instance_valid(parent_ctrl) and parent_ctrl.size.x > row_w + 8.0:
			var anchor_x: float = parent_ctrl.size.x * options_buttons_container.anchor_left
			var max_right_offset: float = parent_ctrl.size.x - 4.0 - anchor_x
			if options_buttons_container.offset_right > max_right_offset:
				var shift_l: float = options_buttons_container.offset_right - max_right_offset
				options_buttons_container.offset_left -= shift_l
				options_buttons_container.offset_right -= shift_l
			var min_left_offset: float = 4.0 - anchor_x
			if options_buttons_container.offset_left < min_left_offset:
				var shift_r: float = min_left_offset - options_buttons_container.offset_left
				options_buttons_container.offset_left += shift_r
				options_buttons_container.offset_right += shift_r

	if options_buttons_container is Container:
		(options_buttons_container as Container).queue_sort()
	options_buttons_container.reset_size()

func _update_customize_focus_neighbors() -> void:
	if not is_instance_valid(options_buttons_container) or not options_buttons_container.is_inside_tree():
		return

	var focus_buttons: Array[Button] = []
	for child in options_buttons_container.get_children():
		if child is Button:
			var b := child as Button
			if is_instance_valid(b) and b.is_inside_tree() and b.focus_mode != Control.FOCUS_NONE:
				focus_buttons.append(b)
		elif child == shape_split_row and is_instance_valid(btn_shape) and btn_shape.is_inside_tree():
			focus_buttons.append(btn_shape)
		elif child == theme_split_row and is_instance_valid(btn_palette) and btn_palette.is_inside_tree():
			focus_buttons.append(btn_palette)

	for i in range(focus_buttons.size()):
		var b: Button = focus_buttons[i]
		var prev_b: Button = focus_buttons[i - 1] if i > 0 else null
		var next_b: Button = focus_buttons[i + 1] if i < focus_buttons.size() - 1 else null
		b.focus_neighbor_top = prev_b.get_path() if is_instance_valid(prev_b) else NodePath("")
		b.focus_neighbor_bottom = next_b.get_path() if is_instance_valid(next_b) else NodePath("")
		b.focus_neighbor_left = b.get_path()
		b.focus_neighbor_right = b.get_path()
		b.focus_previous = focus_buttons[(i - 1 + focus_buttons.size()) % focus_buttons.size()].get_path()
		b.focus_next = focus_buttons[(i + 1) % focus_buttons.size()].get_path()

func _get_about_ref_container() -> Control:
	if is_instance_valid(play_buttons_container):
		return play_buttons_container
	if is_instance_valid(main_buttons_container):
		return main_buttons_container
	return options_buttons_container

func _get_about_ref_button() -> Button:
	if is_instance_valid(btn_back_play):
		return btn_back_play
	if is_instance_valid(btn_regular):
		return btn_regular
	return btn_play

func _setup_about_menu() -> void:
	if not is_instance_valid(main_control):
		return

	if not is_instance_valid(about_buttons_container):
		var existing := main_control.find_child("AboutMenuButtons", true, false)
		if not is_instance_valid(existing):
			existing = main_control.find_child("AboutButtons", true, false)
		if is_instance_valid(existing) and existing is Control:
			about_buttons_container = existing as Control
			about_buttons_container.hide()
			btn_back_about = about_buttons_container.find_child("BackAbout", true, false) as Button
			if is_instance_valid(btn_back_about) and not btn_back_about.pressed.is_connected(_on_back_about):
				btn_back_about.pressed.connect(_on_back_about)
			for child in about_buttons_container.get_children():
				if child is Button:
					_register_button_hover(child as Button)
			_update_about_menu_width()
			return

	var ref_container := _get_about_ref_container()
	if not is_instance_valid(ref_container) or not is_instance_valid(ref_container.get_parent()):
		return

	if not is_instance_valid(about_buttons_container):
		var container := VBoxContainer.new()
		container.name = "AboutMenuButtons"
		container.visible = false
		container.theme = ref_container.theme
		container.anchor_left = ref_container.anchor_left
		container.anchor_top = ref_container.anchor_top
		container.anchor_right = ref_container.anchor_right
		container.anchor_bottom = ref_container.anchor_bottom
		container.offset_left = ref_container.offset_left
		container.offset_top = ref_container.offset_top
		container.offset_right = ref_container.offset_right
		container.offset_bottom = ref_container.offset_bottom
		container.grow_horizontal = ref_container.grow_horizontal
		container.grow_vertical = ref_container.grow_vertical
		container.size_flags_horizontal = ref_container.size_flags_horizontal
		container.size_flags_vertical = ref_container.size_flags_vertical
		if ref_container is BoxContainer:
			container.alignment = ref_container.alignment
		if ref_container.has_theme_constant_override("separation"):
			container.add_theme_constant_override("separation", ref_container.get_theme_constant("separation"))
		ref_container.get_parent().add_child(container)
		about_buttons_container = container
		_about_generated_buttons = true

	if _about_generated_buttons:
		_rebuild_about_menu_buttons()

func _rebuild_about_menu_buttons() -> void:
	if not is_instance_valid(about_buttons_container):
		return

	for child in about_buttons_container.get_children():
		about_buttons_container.remove_child(child)
		child.queue_free()

	var ref_btn := _get_about_ref_button()
	var lines := about_text.split("\n", false)
	for i in range(lines.size()):
		var line_text := lines[i].strip_edges()
		if line_text.is_empty():
			continue
		var info_btn := _create_about_menu_button(line_text, "AboutLine_%d" % i, false, ref_btn)
		about_buttons_container.add_child(info_btn)

	btn_back_about = _create_about_menu_button("back", "BackAbout", true, ref_btn)
	btn_back_about.pressed.connect(_on_back_about)
	about_buttons_container.add_child(btn_back_about)
	_register_button_hover(btn_back_about)
	_sync_about_buttons_from_ref()

func _create_about_menu_button(label_text: String, node_name: String, is_interactive: bool, ref_btn: Button) -> Button:
	var btn: Button = null
	if is_instance_valid(ref_btn):
		btn = ref_btn.duplicate(Node.DUPLICATE_GROUPS | Node.DUPLICATE_SCRIPTS) as Button
	if not is_instance_valid(btn):
		btn = Button.new()

	btn.name = node_name
	btn.text = label_text
	btn.visible = true
	btn.disabled = false
	btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	btn.clip_text = false
	btn.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	btn.custom_minimum_size.x = 0.0
	btn.focus_neighbor_top = NodePath("")
	btn.focus_neighbor_bottom = NodePath("")
	btn.focus_neighbor_left = NodePath("")
	btn.focus_neighbor_right = NodePath("")
	btn.focus_next = NodePath("")
	btn.focus_previous = NodePath("")

	if is_interactive:
		btn.focus_mode = Control.FOCUS_ALL
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
	else:
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return btn

func _update_about_menu_width() -> void:
	if not is_instance_valid(about_buttons_container):
		return

	var max_w: float = 0.0
	for child in about_buttons_container.get_children():
		if not (child is Button):
			continue
		var btn := child as Button
		btn.autowrap_mode = TextServer.AUTOWRAP_OFF
		btn.clip_text = false
		btn.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		_set_button_exact_horizontal_padding(btn, about_button_padding_x)
		btn.size_flags_horizontal = _size_flag_for_alignment(btn.alignment)
		var needed_w: float = _compute_tight_button_width(btn, about_button_padding_x)
		btn.custom_minimum_size = Vector2(needed_w, btn.custom_minimum_size.y)
		btn.reset_size()
		max_w = maxf(max_w, needed_w)

	if max_w <= 0.0:
		return

	about_buttons_container.custom_minimum_size.x = max_w
	var ref_container := _get_about_ref_container()
	if is_instance_valid(ref_container) and is_equal_approx(about_buttons_container.anchor_left, about_buttons_container.anchor_right):
		if ref_container.grow_horizontal == Control.GROW_DIRECTION_BEGIN:
			about_buttons_container.offset_right = ref_container.offset_right
			about_buttons_container.offset_left = ref_container.offset_right - max_w
		elif ref_container.grow_horizontal == Control.GROW_DIRECTION_BOTH:
			var center_x: float = (ref_container.offset_left + ref_container.offset_right) * 0.5
			about_buttons_container.offset_left = center_x - max_w * 0.5
			about_buttons_container.offset_right = center_x + max_w * 0.5
		else:
			about_buttons_container.offset_left = ref_container.offset_left
			about_buttons_container.offset_right = ref_container.offset_left + max_w

		var parent_ctrl := about_buttons_container.get_parent() as Control
		if is_instance_valid(parent_ctrl) and parent_ctrl.size.x > max_w + 8.0:
			var anchor_x: float = parent_ctrl.size.x * about_buttons_container.anchor_left
			var max_right_offset: float = parent_ctrl.size.x - 4.0 - anchor_x
			if about_buttons_container.offset_right > max_right_offset:
				var shift_l: float = about_buttons_container.offset_right - max_right_offset
				about_buttons_container.offset_left -= shift_l
				about_buttons_container.offset_right -= shift_l
			var min_left_offset: float = 4.0 - anchor_x
			if about_buttons_container.offset_left < min_left_offset:
				var shift_r: float = min_left_offset - about_buttons_container.offset_left
				about_buttons_container.offset_left += shift_r
				about_buttons_container.offset_right += shift_r

	if about_buttons_container is Container:
		(about_buttons_container as Container).queue_sort()
	about_buttons_container.reset_size()
	_refresh_all_menu_button_colors()

func _sync_about_buttons_from_ref() -> void:
	if not is_instance_valid(about_buttons_container):
		return

	if _about_generated_buttons:
		var ref_btn := _get_about_ref_button()
		if is_instance_valid(ref_btn):
			for child in about_buttons_container.get_children():
				if not (child is Button):
					continue
				var btn := child as Button
				_sync_button_style_from_ref(btn, ref_btn)

	_update_about_menu_width()

func _sync_about_menu_style() -> void:
	var text_color := Color(0.9384497, 0.9384497, 0.93844944, 1.0)
	var accent_color := Color(0.4, 0.8509804, 0.9372549, 1.0)
	var press_color := accent_color
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_theme_colors" in global_node and not global_node.current_theme_colors.is_empty():
		text_color = global_node.current_theme_colors.get("text", text_color)
		accent_color = global_node.current_theme_colors.get("caret", global_node.current_theme_colors.get("main", accent_color))
		press_color = global_node.current_theme_colors.get("main", accent_color)
	var is_paper := _is_paper_style_active()
	var body_font: Font = preload("res://Fonts/FirstTimeWriting.ttf") if is_paper else preload("res://Fonts/Desert 6.ttf")
	var text_filter := CanvasItem.TEXTURE_FILTER_LINEAR if is_paper else CanvasItem.TEXTURE_FILTER_NEAREST
	var body_size := 9 if is_paper else 16
	var text_mat: Material = preload("res://Assets/Textures/Paper/mat_paper_text.tres") if is_paper else null
	if is_instance_valid(btn_about):
		btn_about.focus_mode = Control.FOCUS_NONE
		btn_about.material = text_mat
		btn_about.texture_filter = text_filter
		btn_about.add_theme_font_override("font", body_font)
		btn_about.add_theme_font_size_override("font_size", body_size)
		btn_about.add_theme_color_override("font_color", text_color)
		btn_about.add_theme_color_override("font_hover_color", accent_color)
		btn_about.add_theme_color_override("font_focus_color", accent_color)
		btn_about.add_theme_color_override("font_pressed_color", press_color)
		btn_about.set_meta("_hover_sb_suppressed", false)
	call_deferred("_sync_about_buttons_from_ref")
	call_deferred("_refresh_all_menu_button_colors")

func _sync_level_select_spacing() -> void:
	if not is_instance_valid(level_select):
		return

	var ref_container: Control = play_buttons_container if is_instance_valid(play_buttons_container) else main_buttons_container
	var ref_btn_1: Button = btn_regular if is_instance_valid(btn_regular) else btn_play
	var ref_btn_2: Button = btn_infinite if is_instance_valid(btn_infinite) else btn_leaderboard
	if not is_instance_valid(ref_container) or not is_instance_valid(ref_btn_1):
		return

	if level_select.get_parent() == ref_container.get_parent():
		level_select.offset_top = ref_container.offset_top
		level_select.position.y = ref_container.position.y

	var row_height: float = _compute_button_height(ref_btn_1, 18.0)

	var row_gap: float = float(ref_container.get_theme_constant("separation"))
	if is_instance_valid(ref_btn_2) and ref_btn_2.position.y > ref_btn_1.position.y:
		row_gap = ref_btn_2.position.y - (ref_btn_1.position.y + row_height)

	var top_offset: float = ref_btn_1.position.y
	if level_select.has_method("sync_menu_layout"):
		level_select.sync_menu_layout(row_height, maxf(0.0, row_gap), top_offset)

func _get_title_move_target() -> Control:
	return title_container if is_instance_valid(title_container) else title

func _is_paper_style_active() -> bool:
	var global_node = get_node_or_null("/root/Global")
	return is_instance_valid(global_node) and str(global_node.get("current_style")) == "paper"

func _on_title_visibility_changed() -> void:
	if not is_instance_valid(title):
		return
	if is_instance_valid(title_shadow):
		title_shadow.visible = title.visible
	var is_paper := _is_paper_style_active()
	if is_instance_valid(_title_letters_root):
		_title_letters_root.visible = title.visible and not is_paper
	if title.visible and not is_paper:
		_play_title_entrance()

func _on_title_resized() -> void:
	if not is_instance_valid(title) or _is_paper_style_active():
		return
	if is_instance_valid(_title_letters_root) and not title.size.is_equal_approx(_last_title_size):
		_setup_animated_title(_is_title_playing_entrance)

func _kill_title_letter_tweens() -> void:
	for tw in _title_letter_tweens:
		if tw and tw.is_valid():
			tw.kill()
	_title_letter_tweens.clear()
	_is_title_playing_entrance = false

func _get_title_shadow_offset() -> Vector2:
	if is_instance_valid(title_shadow):
		return Vector2(title_shadow.offset_left, title_shadow.offset_top)
	return Vector2(3.0, 3.0)

func _get_title_shadow_alpha() -> float:
	if is_instance_valid(title_shadow):
		return title_shadow.modulate.a
	return 0.35

func _set_static_paper_title_mode() -> void:
	_kill_title_letter_tweens()
	if is_instance_valid(_title_letters_root):
		_title_letters_root.visible = false
	if is_instance_valid(title):
		title.self_modulate.a = 1.0
	if is_instance_valid(title_shadow):
		title_shadow.self_modulate.a = 1.0

func _setup_animated_title(play_entrance: bool = true) -> void:
	if not is_instance_valid(title):
		return

	if _is_paper_style_active():
		_set_static_paper_title_mode()
		return

	var font: Font = title.get_theme_font("font")
	var font_size: int = title.get_theme_font_size("font_size")
	var text_str: String = title.text
	if text_str.is_empty():
		return

	var needs_rebuild := (
		not is_instance_valid(_title_letters_root)
		or _title_letter_labels.size() != text_str.length()
		or _last_title_text != text_str
		or _last_title_font != font
		or _last_title_font_size != font_size
		or not title.size.is_equal_approx(_last_title_size)
	)

	if not is_instance_valid(_title_letters_root):
		_title_letters_root = Control.new()
		_title_letters_root.name = "AnimatedTitleLetters"
		_title_letters_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_title_letters_root.set_anchors_preset(Control.PRESET_FULL_RECT)
		title.add_child(_title_letters_root)

	_title_letters_root.visible = title.visible
	title.self_modulate.a = 0.0
	if is_instance_valid(title_shadow):
		title_shadow.self_modulate.a = 0.0

	if needs_rebuild:
		_kill_title_letter_tweens()
		for child in _title_letters_root.get_children():
			_title_letters_root.remove_child(child)
			child.queue_free()
		_title_letter_labels.clear()
		_title_letter_shadows.clear()
		_title_letter_base_positions.clear()

		_last_title_text = text_str
		_last_title_font = font
		_last_title_font_size = font_size
		_last_title_size = title.size

		var total_size: Vector2 = font.get_string_size(text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size) if font else Vector2.ZERO
		var start_x := 0.0
		match title.horizontal_alignment:
			HORIZONTAL_ALIGNMENT_CENTER:
				start_x = (title.size.x - total_size.x) * 0.5
			HORIZONTAL_ALIGNMENT_RIGHT:
				start_x = title.size.x - total_size.x

		var start_y := 0.0
		match title.vertical_alignment:
			VERTICAL_ALIGNMENT_CENTER:
				start_y = (title.size.y - total_size.y) * 0.5
			VERTICAL_ALIGNMENT_BOTTOM:
				start_y = title.size.y - total_size.y

		var shadow_offset := _get_title_shadow_offset()

		for i in range(text_str.length()):
			var ch := text_str.substr(i, 1)
			var prefix := text_str.substr(0, i)
			var prefix_x := font.get_string_size(prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if font else float(i * font_size)
			var char_size := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size) if font else Vector2(font_size, font_size)
			var base_pos := Vector2(start_x + prefix_x, start_y)

			var sh_lbl := Label.new()
			sh_lbl.name = "CharShadow_%d" % i
			sh_lbl.text = ch
			sh_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sh_lbl.size = char_size
			sh_lbl.pivot_offset = char_size * 0.5
			sh_lbl.position = base_pos + shadow_offset
			_title_letters_root.add_child(sh_lbl)

			var ch_lbl := Label.new()
			ch_lbl.name = "Char_%d" % i
			ch_lbl.text = ch
			ch_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ch_lbl.size = char_size
			ch_lbl.pivot_offset = char_size * 0.5
			ch_lbl.position = base_pos
			_title_letters_root.add_child(ch_lbl)

			_title_letter_shadows.append(sh_lbl)
			_title_letter_labels.append(ch_lbl)
			_title_letter_base_positions.append(base_pos)

		_title_letter_tweens.resize(text_str.length())

	_sync_title_letters_style()

	if play_entrance:
		_play_title_entrance()
	else:
		_kill_title_letter_tweens()
		_title_letter_tweens.resize(_title_letter_labels.size())
		var shadow_offset := _get_title_shadow_offset()
		for i in range(_title_letter_labels.size()):
			var base_pos := _title_letter_base_positions[i]
			_title_letter_labels[i].position = base_pos
			_title_letter_labels[i].scale = Vector2.ONE
			_title_letter_labels[i].rotation = 0.0
			_title_letter_labels[i].modulate.a = 1.0
			_title_letter_shadows[i].position = base_pos + shadow_offset
			_title_letter_shadows[i].scale = Vector2.ONE
			_title_letter_shadows[i].rotation = 0.0
			_title_letter_shadows[i].modulate.a = _get_title_shadow_alpha()
			if i == 0:
				_start_letter_idle_loop(i)
			else:
				var stagger_tw := create_tween()
				_title_letter_tweens[i] = stagger_tw
				stagger_tw.tween_interval(i * 0.055)
				stagger_tw.tween_callback(_start_letter_idle_loop.bind(i))

func _sync_title_letters_style() -> void:
	if not is_instance_valid(title) or _title_letter_labels.is_empty():
		return

	var font: Font = title.get_theme_font("font")
	var font_size: int = title.get_theme_font_size("font_size")
	var has_color := title.has_theme_color_override("font_color")
	var font_color := title.get_theme_color("font_color") if has_color else Color.WHITE
	var has_outline := title.has_theme_constant_override("outline_size")
	var outline_size := title.get_theme_constant("outline_size") if has_outline else 0
	var has_outline_color := title.has_theme_color_override("font_outline_color")
	var outline_color := title.get_theme_color("font_outline_color") if has_outline_color else Color.BLACK

	var sh_font: Font = title_shadow.get_theme_font("font") if is_instance_valid(title_shadow) else font
	var sh_font_size: int = title_shadow.get_theme_font_size("font_size") if is_instance_valid(title_shadow) else font_size
	var sh_color: Color = title_shadow.get_theme_color("font_color") if is_instance_valid(title_shadow) and title_shadow.has_theme_color_override("font_color") else Color.BLACK
	var sh_mod: Color = title_shadow.modulate if is_instance_valid(title_shadow) else Color(0, 0, 0, 0.35)
	var sh_mat: Material = title_shadow.material if is_instance_valid(title_shadow) else null
	var sh_filter: CanvasItem.TextureFilter = title_shadow.texture_filter if is_instance_valid(title_shadow) else title.texture_filter

	for i in range(_title_letter_labels.size()):
		var lbl := _title_letter_labels[i]
		if is_instance_valid(lbl):
			lbl.material = title.material
			lbl.texture_filter = title.texture_filter
			if font:
				lbl.add_theme_font_override("font", font)
			lbl.add_theme_font_size_override("font_size", font_size)
			if has_color:
				lbl.add_theme_color_override("font_color", font_color)
			else:
				lbl.remove_theme_color_override("font_color")
			if has_outline and outline_size > 0:
				lbl.add_theme_constant_override("outline_size", outline_size)
			else:
				lbl.remove_theme_constant_override("outline_size")
			if has_outline_color:
				lbl.add_theme_color_override("font_outline_color", outline_color)
			else:
				lbl.remove_theme_color_override("font_outline_color")

		var sh := _title_letter_shadows[i]
		if is_instance_valid(sh):
			sh.material = sh_mat
			sh.texture_filter = sh_filter
			if sh_font:
				sh.add_theme_font_override("font", sh_font)
			sh.add_theme_font_size_override("font_size", sh_font_size)
			sh.add_theme_color_override("font_color", sh_color)
			var current_alpha := sh.modulate.a if _is_title_playing_entrance else sh_mod.a
			sh.modulate = Color(sh_mod.r, sh_mod.g, sh_mod.b, current_alpha)

func _play_title_entrance() -> void:
	if _title_letter_labels.is_empty() or _is_paper_style_active():
		return
	_kill_title_letter_tweens()
	_title_letter_tweens.resize(_title_letter_labels.size())
	_is_title_playing_entrance = true

	var shadow_offset := _get_title_shadow_offset()
	var shadow_alpha := _get_title_shadow_alpha()
	var last_idx := _title_letter_labels.size() - 1

	for i in range(_title_letter_labels.size()):
		var lbl := _title_letter_labels[i]
		var sh := _title_letter_shadows[i]
		var base_pos := _title_letter_base_positions[i]
		if not is_instance_valid(lbl) or not is_instance_valid(sh):
			continue

		var start_rot := (-0.18 if i % 2 == 0 else 0.18)
		lbl.position = base_pos + Vector2(0.0, 9.0)
		lbl.scale = Vector2(0.4, 0.4)
		lbl.rotation = start_rot
		lbl.modulate.a = 0.0

		sh.position = base_pos + shadow_offset + Vector2(0.0, 9.0)
		sh.scale = Vector2(0.4, 0.4)
		sh.rotation = start_rot
		sh.modulate.a = 0.0

		var tw := create_tween()
		_title_letter_tweens[i] = tw
		tw.tween_interval(i * 0.055)
		tw.tween_property(lbl, "modulate:a", 1.0, 0.18)
		tw.parallel().tween_property(lbl, "position", base_pos, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(lbl, "scale", Vector2.ONE, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(lbl, "rotation", 0.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(sh, "modulate:a", shadow_alpha, 0.18)
		tw.parallel().tween_property(sh, "position", base_pos + shadow_offset, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(sh, "scale", Vector2.ONE, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(sh, "rotation", 0.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if i == last_idx:
			tw.tween_callback(func():
				_is_title_playing_entrance = false
				_start_letter_idle_loop(i)
			)
		else:
			tw.tween_callback(_start_letter_idle_loop.bind(i))

func _start_letter_idle_loop(index: int) -> void:
	if index < 0 or index >= _title_letter_labels.size() or _is_paper_style_active():
		return
	var lbl := _title_letter_labels[index]
	var sh := _title_letter_shadows[index]
	if not is_instance_valid(lbl) or not is_instance_valid(sh):
		return

	if index < _title_letter_tweens.size() and _title_letter_tweens[index] and _title_letter_tweens[index].is_valid():
		_title_letter_tweens[index].kill()

	var base_pos := _title_letter_base_positions[index]
	var shadow_offset := _get_title_shadow_offset()
	var tilt := 0.048 if index % 2 == 0 else -0.048

	var tw := create_tween().set_loops()
	_title_letter_tweens[index] = tw

	tw.tween_property(lbl, "position:y", base_pos.y - 3.2, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(lbl, "scale", Vector2(1.06, 1.06), 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(lbl, "rotation", tilt, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(sh, "position", base_pos + shadow_offset + Vector2(1.2, 1.5), 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(sh, "scale", Vector2(0.94, 0.94), 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(sh, "rotation", tilt, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	tw.tween_property(lbl, "position:y", base_pos.y + 2.1, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(lbl, "scale", Vector2(0.96, 0.96), 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(lbl, "rotation", -tilt, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(sh, "position", base_pos + shadow_offset, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(sh, "scale", Vector2.ONE, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(sh, "rotation", -tilt, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _trigger_title_ripple() -> void:
	if _title_letter_labels.is_empty() or _is_paper_style_active():
		return
	_title_ripple_cooldown = 0.8
	_kill_title_letter_tweens()
	_title_letter_tweens.resize(_title_letter_labels.size())

	var shadow_offset := _get_title_shadow_offset()

	for i in range(_title_letter_labels.size()):
		var lbl := _title_letter_labels[i]
		var sh := _title_letter_shadows[i]
		var base_pos := _title_letter_base_positions[i]
		if not is_instance_valid(lbl) or not is_instance_valid(sh):
			continue

		var tw := create_tween()
		_title_letter_tweens[i] = tw
		tw.tween_interval(i * 0.045)
		tw.tween_property(lbl, "position:y", base_pos.y - 6.2, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(lbl, "scale", Vector2(1.16, 0.88), 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(sh, "position", base_pos + shadow_offset + Vector2(2.2, 2.5), 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(lbl, "position:y", base_pos.y, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(lbl, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(lbl, "rotation", 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(sh, "position", base_pos + shadow_offset, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(sh, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_callback(_start_letter_idle_loop.bind(i))

func _update_title_position() -> void:
	var target := _get_title_move_target()
	if not is_instance_valid(target):
		return
	if not _title_base_y_set:
		_title_base_y = target.position.y
		_title_base_y_set = true

	var active_buttons: Control = null
	var containers: Array[Control] = [main_buttons_container, play_buttons_container, options_buttons_container, about_buttons_container, level_select]
	for container in containers:
		if is_instance_valid(container) and container.visible:
			active_buttons = container
			break

	var desired_y := _title_base_y
	if is_instance_valid(active_buttons):
		var title_rect_node: Control = title if is_instance_valid(title) else target
		var current_shift := target.position.y - _title_base_y
		var rest_title_rect := title_rect_node.get_global_rect()
		rest_title_rect.position.y -= current_shift

		var min_gap := 6.0
		var buttons_top := active_buttons.get_global_rect().position.y
		var overlap := (rest_title_rect.end.y + min_gap) - buttons_top
		if overlap > 0.0:
			var min_top := main_control.get_global_rect().position.y + 4.0 if is_instance_valid(main_control) else 4.0
			var max_upward_shift := maxf(0.0, rest_title_rect.position.y - min_top)
			desired_y = _title_base_y - minf(overlap, max_upward_shift)

	if is_equal_approx(target.position.y, desired_y):
		return

	if _title_pos_tween and _title_pos_tween.is_valid():
		_title_pos_tween.kill()
	_title_pos_tween = create_tween()
	_title_pos_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_title_pos_tween.tween_property(target, "position:y", desired_y, 0.15)

func _exit_tree() -> void:
	_kill_title_letter_tweens()
	_kill_selection_fade_tween()
	if RenderingServer.frame_pre_draw.is_connected(_on_pre_draw):
		RenderingServer.frame_pre_draw.disconnect(_on_pre_draw)
	var vp := get_viewport()
	if is_instance_valid(vp) and vp.gui_focus_changed.is_connected(_on_gui_focus_changed):
		vp.gui_focus_changed.disconnect(_on_gui_focus_changed)

func _get_direction_triangle_node() -> Node2D:
	if not is_instance_valid(player_preview):
		return null
	if "direction_triangle" in player_preview and is_instance_valid(player_preview.direction_triangle):
		return player_preview.direction_triangle as Node2D
	return player_preview.get_node_or_null("PlayerCanvas/ForegroundVisuals/DirectionTriangle") as Node2D

func _get_direction_triangle_shadow_node() -> Node2D:
	if not is_instance_valid(player_preview):
		return null
	var shadow := player_preview.get_node_or_null("Visuals/Shadows/DirectionTriangleShadow") as Node2D
	if not is_instance_valid(shadow):
		shadow = player_preview.find_child("DirectionTriangleShadow", true, false) as Node2D
	return shadow

func _sync_split_row_shift(row: HBoxContainer, left_btn: Button, right_btn: Button) -> void:
	if not is_instance_valid(row) or not row.is_visible_in_tree():
		return
	if not is_instance_valid(left_btn) or not is_instance_valid(right_btn):
		return
	if left_btn.size.x <= 0.0:
		return
	var rest_right_x: float = left_btn.size.x + float(theme_split_gap)
	var shift_x: float = left_btn.position.x
	right_btn.position.x = rest_right_x + shift_x

func _on_pre_draw() -> void:
	_sync_split_row_shift(shape_split_row, btn_shape, btn_shape_lock)
	_sync_split_row_shift(theme_split_row, btn_palette, btn_lock)

	if not is_instance_valid(player_preview) or not player_preview.visible:
		return

	var dir_triangle := _get_direction_triangle_node()
	var dir_shadow := _get_direction_triangle_shadow_node()
	if not is_instance_valid(dir_triangle) or not is_instance_valid(dir_shadow):
		return

	var parent_2d := dir_shadow.get_parent() as Node2D
	var body_shadow_in_parent: Vector2
	if is_instance_valid(parent_2d):
		body_shadow_in_parent = parent_2d.to_local(player_preview.global_position + player_preview.shadows_offset)
	else:
		body_shadow_in_parent = player_preview.shadows_offset

	var rel_vec: Vector2 = dir_shadow.position - body_shadow_in_parent
	var is_at_idle: bool = not is_magnified and player_preview.scale.is_equal_approx(player_idle_scale) and is_equal_approx(player_preview.jump_scale, 1.0)

	if is_at_idle or _idle_dir_shadow_radius < 0.0:
		if rel_vec.length_squared() > 0.0001:
			_idle_dir_shadow_radius = rel_vec.length()
			_idle_dir_shadow_angle_diff = wrapf(dir_shadow.rotation - rel_vec.angle(), -PI, PI)
		_idle_dir_shadow_scale = dir_shadow.scale
		if "offset" in dir_shadow:
			_idle_dir_shadow_offset = dir_shadow.offset
		return

	var aim_angle: float = rel_vec.angle() if rel_vec.length_squared() > 0.0001 else dir_triangle.rotation
	dir_shadow.position = body_shadow_in_parent + Vector2.RIGHT.rotated(aim_angle) * _idle_dir_shadow_radius
	dir_shadow.rotation = aim_angle + _idle_dir_shadow_angle_diff
	dir_shadow.scale = _idle_dir_shadow_scale
	if "offset" in dir_shadow:
		dir_shadow.offset = _idle_dir_shadow_offset

func _check_first_time_name() -> void:
	if not LootLockerManager.has_player_name():
		_open_name_modal(true)

func _open_name_modal(is_mandatory: bool) -> void:
	if not is_instance_valid(name_modal):
		var modal_scene = preload("res://Scenes/UI/NameEntryModal.tscn")
		name_modal = modal_scene.instantiate()
		add_child(name_modal)
		name_modal.name_confirmed.connect(func(_n): _update_name_button_text())
	name_modal.open_prompt(is_mandatory)

func _on_name_pressed() -> void:
	set_magnified(false)
	_open_name_modal(false)

func _update_name_button_text() -> void:
	if is_instance_valid(btn_name):
		var n = LootLockerManager.player_name
		if n.is_empty():
			btn_name.text = "name: none"
		else:
			btn_name.text = "name: " + n.to_lower()
		_update_customize_menu_layout()

func _on_theme_color_changed(k: String, _c: Color) -> void:
	if k == "bg" or k == "text":
		_update_theme_button_text()
		_update_title_contrast()
	_sync_about_menu_style()
	_update_lock_visuals()
	call_deferred("_sync_customize_menu_style")

func _on_style_changed(new_style: String) -> void:
	_update_theme_button_text()
	_update_style_visuals(new_style)
	_sync_about_menu_style()
	_update_lock_visuals()
	call_deferred("_sync_customize_menu_style")

func _update_style_visuals(style: String) -> void:
	var is_paper = (style == "paper")
	var is_hatch = (style == "hatched")
	var bg_canvas = get_node_or_null("PaperBackgroundCanvas")
	if is_instance_valid(bg_canvas):
		var bg_tex = bg_canvas.get_node_or_null("BackgroundTexture") as TextureRect
		if is_instance_valid(bg_tex):
			bg_tex.texture = preload("res://Assets/Textures/Paper/paper_crumpled_graph.jpg")
			bg_tex.modulate = Color.WHITE
		bg_canvas.visible = is_paper

	if is_instance_valid(title):
		if is_paper:
			title.material = preload("res://Assets/Textures/Paper/mat_paper_text.tres")
			title.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			title.add_theme_font_override("font", preload("res://Fonts/FirstTimeWriting.ttf"))
			title.add_theme_font_size_override("font_size", 9)
			title.remove_theme_color_override("font_shadow_color")
			title.remove_theme_constant_override("shadow_offset_x")
			title.remove_theme_constant_override("shadow_offset_y")
			title.add_theme_constant_override("outline_size", 2)
			_update_title_contrast()
		else:
			title.material = null
			title.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			title.add_theme_font_override("font", preload("res://Fonts/Awesome 9.ttf"))
			title.add_theme_font_size_override("font_size", 16)
			title.remove_theme_color_override("font_shadow_color")
			title.remove_theme_constant_override("shadow_offset_x")
			title.remove_theme_constant_override("shadow_offset_y")
			title.remove_theme_constant_override("outline_size")
			title.remove_theme_color_override("font_color")
			title.remove_theme_color_override("font_outline_color")

	if is_instance_valid(title_shadow):
		if is_paper:
			title_shadow.material = preload("res://Assets/Textures/Paper/mat_paper_text.tres")
			title_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			title_shadow.add_theme_font_override("font", preload("res://Fonts/FirstTimeWriting.ttf"))
			title_shadow.add_theme_font_size_override("font_size", 9)
			title_shadow.add_theme_color_override("font_color", Color.BLACK)
			title_shadow.modulate = Color(0, 0, 0, 0.25)
			title_shadow.offset_left = 3.0
			title_shadow.offset_top = 3.0
			title_shadow.offset_right = 3.0
			title_shadow.offset_bottom = 3.0
		elif is_hatch:
			title_shadow.material = _get_or_create_title_hatch_mat()
			title_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			title_shadow.add_theme_font_override("font", preload("res://Fonts/Awesome 9.ttf"))
			title_shadow.add_theme_font_size_override("font_size", 16)
			title_shadow.add_theme_color_override("font_color", Color.BLACK)
			title_shadow.modulate = Color(0, 0, 0, 1.0)
			title_shadow.offset_left = 3.0
			title_shadow.offset_top = 3.0
			title_shadow.offset_right = 3.0
			title_shadow.offset_bottom = 3.0
		else:
			title_shadow.material = null
			title_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			title_shadow.add_theme_font_override("font", preload("res://Fonts/Awesome 9.ttf"))
			title_shadow.add_theme_font_size_override("font_size", 16)
			title_shadow.add_theme_color_override("font_color", Color.BLACK)
			title_shadow.modulate = Color(0, 0, 0, 0.35)
			title_shadow.offset_left = 3.0
			title_shadow.offset_top = 3.0
			title_shadow.offset_right = 3.0
			title_shadow.offset_bottom = 3.0

	if is_paper:
		_set_static_paper_title_mode()
	else:
		_setup_animated_title(true)
	call_deferred("_update_title_position")

func _setup_paper_background() -> void:
	if has_node("PaperBackgroundCanvas"):
		return
	var bg_canvas = CanvasLayer.new()
	bg_canvas.name = "PaperBackgroundCanvas"
	bg_canvas.layer = -120
	var bg_tex = TextureRect.new()
	bg_tex.name = "BackgroundTexture"
	bg_tex.texture = preload("res://Assets/Textures/Paper/paper_crumpled_graph.jpg")
	bg_tex.modulate = Color.WHITE
	bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_canvas.add_child(bg_tex)
	add_child(bg_canvas)
	bg_canvas.visible = (Global.current_style == "paper")

func _update_title_contrast() -> void:
	if not is_instance_valid(title):
		return
	var global_node = get_node_or_null("/root/Global")
	if not is_instance_valid(global_node) or global_node.current_theme_colors.is_empty():
		return
	if global_node.current_style != "paper":
		_sync_title_letters_style()
		return
	var caret_color: Color = global_node.current_theme_colors.get("caret", Color.WHITE)
	var text_color: Color = global_node.current_theme_colors.get("text", Color.WHITE)
	var bg_color: Color = global_node.current_theme_colors.get("bg", Color(0.12, 0.12, 0.14))
	if caret_color.get_luminance() > 0.45:
		title.add_theme_color_override("font_color", bg_color)
		title.add_theme_color_override("font_outline_color", Color(0.95, 0.95, 0.92, 0.9))
	else:
		title.add_theme_color_override("font_color", text_color)
		title.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.12, 0.9))

func _clear_focus() -> void:
	_kill_selection_fade_tween()
	_is_fading_out_selection = false
	_active_split_selection = null
	is_btn_shape_focused = false
	var focus_owner = get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus_owner):
		focus_owner.release_focus()
	if is_instance_valid(selection_indicator):
		selection_indicator.visible = false
		selection_indicator.modulate.a = 1.0
		if "is_first" in selection_indicator:
			selection_indicator.is_first = true
	_refresh_all_menu_button_colors()

func _on_theme_lock_changed(is_locked: bool) -> void:
	_is_theme_locked = is_locked
	_update_lock_visuals()

func _on_shape_lock_changed(is_locked: bool) -> void:
	_is_shape_locked = is_locked
	_update_lock_visuals()

func _update_lock_visuals() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if "theme_locked" in global_node:
			_is_theme_locked = bool(global_node.get("theme_locked"))
		if "shape_locked" in global_node:
			_is_shape_locked = bool(global_node.get("shape_locked"))
	if is_instance_valid(btn_lock):
		btn_lock.text = _get_lock_label(_is_theme_locked)
	if is_instance_valid(btn_shape_lock):
		btn_shape_lock.text = _get_lock_label(_is_shape_locked)
	_refresh_all_menu_button_colors()

func _process(delta: float) -> void:
	if _title_ripple_cooldown > 0.0:
		_title_ripple_cooldown = maxf(0.0, _title_ripple_cooldown - delta)

	if is_instance_valid(title) and title.is_visible_in_tree() and not _is_paper_style_active():
		var over_title := title.get_global_rect().has_point(get_global_mouse_position())
		if over_title and not _is_mouse_over_title and _title_ripple_cooldown <= 0.0:
			_trigger_title_ripple()
		_is_mouse_over_title = over_title
	else:
		_is_mouse_over_title = false

	if not is_instance_valid(player_preview) or not player_preview.visible:
		return

	if not is_customizing or is_in_about_menu:
		is_btn_shape_focused = false
	else:
		if is_instance_valid(btn_shape) and btn_shape.is_visible_in_tree():
			is_btn_shape_focused = btn_shape.has_focus()
		else:
			is_btn_shape_focused = false

	var should_magnify: bool = is_customizing and is_btn_shape_focused
	if should_magnify != is_magnified:
		set_magnified(should_magnify)

	_update_simulated_player_input(delta)

func _update_simulated_player_input(delta: float) -> void:
	if not is_instance_valid(player_preview) or not is_instance_valid(player_preview.fsm) or not player_preview.visible or is_transitioning:
		return
	if is_instance_valid(level_select) and level_select.visible and bool(level_select.get("is_active")):
		return
	if is_instance_valid(leaderboard_browser) and leaderboard_browser.visible:
		return
	if is_magnified:
		player_preview.velocity = Vector2.ZERO
		return

	sim_switch_timer -= delta
	if sim_switch_timer <= 0.0:
		sim_switch_timer = randf_range(3.5, 6.0)
		var now = Time.get_ticks_msec() / 1000.0
		if now - last_spin_switch_time > 2.5:
			last_spin_switch_time = now
			player_preview.spin_dir = -player_preview.spin_dir

	sim_dash_timer -= delta
	if sim_dash_timer <= 0.0:
		var cur_state = player_preview.fsm.current_state
		if cur_state == player_preview.fsm.idle:
			var cur_pos = player_preview.position
			var to_center = (roam_center - cur_pos).normalized()
			var dist_to_center = cur_pos.distance_to(roam_center)
			
			var can_dash = false
			if dist_to_center > 24.0:
				var dot = player_preview.direction.dot(to_center)
				if dot > 0.15:
					can_dash = true
			else:
				can_dash = true

			if can_dash:
				player_preview.fsm.change_state(player_preview.fsm.dash)
				sim_dash_timer = randf_range(1.5, 2.8)
				var now = Time.get_ticks_msec() / 1000.0
				if randf() < 0.25 and now - last_spin_switch_time > 3.0:
					last_spin_switch_time = now
					player_preview.spin_dir = -player_preview.spin_dir

func _on_btn_shape_focus(focused: bool) -> void:
	is_btn_shape_focused = focused
	var should_magnify: bool = is_customizing and is_btn_shape_focused
	if should_magnify != is_magnified:
		set_magnified(should_magnify)

func set_magnified(magnify: bool) -> void:
	is_magnified = magnify
	if not is_instance_valid(player_preview):
		return

	if is_instance_valid(player_preview.fsm) and player_preview.fsm.current_state != player_preview.fsm.idle:
		player_preview.fsm.change_state(player_preview.fsm.idle)

	player_preview.velocity = Vector2.ZERO

	if is_instance_valid(player_preview.direction_triangle):
		player_preview.direction_triangle.offset.x = 0.0
	if is_instance_valid(player_preview.visuals):
		player_preview.visuals.scale = Vector2.ONE

	if magnification_tween and magnification_tween.is_valid():
		magnification_tween.kill()

	player_zoom_pos = Vector2(-70.0, _get_screen_center_y())

	magnification_tween = create_tween().set_parallel(true)
	if is_magnified:
		player_preview.spin_velocity = 0.04
		magnification_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		magnification_tween.tween_property(player_preview, "position", player_zoom_pos, 0.25)
		magnification_tween.tween_property(player_preview, "scale", player_zoom_scale, 0.25)
		magnification_tween.tween_property(player_preview, "shadows_offset", Vector2(10.0, 10.0), 0.25)
		magnification_tween.tween_property(player_preview, "jump_scale", 2.0, 0.25)
		if is_instance_valid(player_preview.visuals):
			magnification_tween.tween_property(player_preview.visuals, "scale", Vector2.ONE, 0.25)
	else:
		player_preview.spin_velocity = 0.08
		magnification_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		magnification_tween.tween_property(player_preview, "position", player_idle_pos, 0.5)
		magnification_tween.tween_property(player_preview, "scale", player_idle_scale, 0.5)
		magnification_tween.tween_property(player_preview, "shadows_offset", Vector2(3.0, 3.0), 0.5)
		magnification_tween.tween_property(player_preview, "jump_scale", 1.0, 0.5)
		if is_instance_valid(player_preview.visuals):
			magnification_tween.tween_property(player_preview.visuals, "scale", Vector2.ONE, 0.5)
		magnification_tween.chain().tween_callback(func():
			sim_dash_timer = randf_range(1.0, 1.8)
		)

func _on_shape_pressed() -> void:
	if is_customizing and is_instance_valid(btn_shape) and btn_shape.is_visible_in_tree():
		if _is_keyboard_nav:
			_show_selection_and_focus_keyboard(btn_shape)
		elif _is_mouse_over_control(btn_shape):
			_focus_button_with_selection(btn_shape)
	_cycle_player_shape()

func _on_shape_lock_pressed() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and global_node.has_method("toggle_shape_lock"):
		_is_shape_locked = bool(global_node.toggle_shape_lock())
	else:
		_is_shape_locked = not _is_shape_locked
		if is_instance_valid(global_node) and "shape_locked" in global_node:
			global_node.set("shape_locked", _is_shape_locked)
	_update_lock_visuals()

func _unhandled_input(event: InputEvent) -> void:
	if is_in_about_menu:
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
			_on_back_about()
			get_viewport().set_input_as_handled()
			return
		if _is_keyboard_nav_event(event):
			if not is_instance_valid(get_viewport().gui_get_focus_owner()) and is_instance_valid(btn_back_about):
				_show_selection_and_focus_keyboard(btn_back_about)
				get_viewport().set_input_as_handled()
		return
	if is_instance_valid(leaderboard_browser) and leaderboard_browser.visible:
		return
	if is_instance_valid(level_select) and level_select.visible and bool(level_select.get("is_active")):
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			_is_keyboard_nav = true
			_on_shape_pressed()
			get_viewport().set_input_as_handled()
			return
		elif event.keycode == KEY_2:
			_is_keyboard_nav = true
			_on_palette_pressed()
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		if is_customizing:
			_on_back_to_main()
			get_viewport().set_input_as_handled()
			return
		elif is_in_play_menu:
			_on_back_play()
			get_viewport().set_input_as_handled()
			return

	if _is_keyboard_nav_event(event):
		var current_focus = get_viewport().gui_get_focus_owner()
		if not is_instance_valid(current_focus):
			if is_customizing:
				var target_opt: Control = btn_shape if is_instance_valid(btn_shape) else btn_palette
				if is_instance_valid(target_opt):
					_show_selection_and_focus_keyboard(target_opt)
					get_viewport().set_input_as_handled()
					return
			elif is_in_play_menu:
				if is_instance_valid(btn_regular):
					_show_selection_and_focus_keyboard(btn_regular)
					get_viewport().set_input_as_handled()
					return
			else:
				if is_instance_valid(main_buttons_container) and main_buttons_container.visible:
					if is_instance_valid(btn_play):
						_show_selection_and_focus_keyboard(btn_play)
						get_viewport().set_input_as_handled()
						return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if is_instance_valid(title) and title.is_visible_in_tree() and not _is_paper_style_active():
			if title.get_global_rect().has_point(get_global_mouse_position()):
				_trigger_title_ripple()
		if is_instance_valid(player_preview) and is_customizing:
			var global_mouse = get_global_mouse_position()
			var hit_dist = 42.0 if is_magnified else 24.0
			if global_mouse.distance_to(player_preview.global_position) < hit_dist:
				_on_shape_pressed()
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
		btn_shape.text = "shape"
	if is_instance_valid(btn_shape_lock):
		btn_shape_lock.text = _get_lock_label(_is_shape_locked)

func _update_theme_button_text() -> void:
	if is_instance_valid(btn_palette):
		btn_palette.text = "palette"
		btn_palette.disabled = false
	if is_instance_valid(btn_lock):
		btn_lock.text = _get_lock_label(_is_theme_locked)
	_update_customize_menu_layout()

func _on_palette_pressed() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and global_node.has_method("cycle_theme"):
		global_node.cycle_theme()
		_update_theme_button_text()
		
		if is_instance_valid(player_preview) and "dash_sound" in player_preview and is_instance_valid(player_preview.dash_sound):
			var swoosh = player_preview.dash_sound.duplicate()
			player_preview.add_child(swoosh)
			swoosh.pitch_scale = randf_range(0.3, 0.4)
			swoosh.volume_db = -2.0
			swoosh.play()
			swoosh.finished.connect(swoosh.queue_free)

func _on_lock_pressed() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and global_node.has_method("toggle_theme_lock"):
		_is_theme_locked = bool(global_node.toggle_theme_lock())
		_update_lock_visuals()

func _on_play_pressed() -> void:
	is_in_play_menu = true
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(play_buttons_container):
		play_buttons_container.show()
	_clear_focus()
	call_deferred("_update_title_position")
	_focus_default_or_hover(btn_regular)

func _on_back_play() -> void:
	is_in_play_menu = false
	if is_instance_valid(play_buttons_container):
		play_buttons_container.hide()
	if is_instance_valid(main_buttons_container):
		main_buttons_container.show()
	_clear_focus()
	call_deferred("_update_title_position")
	_focus_default_or_hover(btn_play)

func _on_regular_pressed() -> void:
	_load_level(Global.last_played_level_path)

func _on_infinite_pressed() -> void:
	if is_transitioning:
		return
	is_transitioning = true
	var path = "res://Scenes/Levels/InfiniteMode.tscn"
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		global_node.level_path = ""
		if global_node.has_method("change_scene_smooth"):
			global_node.change_scene_smooth(path)
			return
	get_tree().change_scene_to_file(path)

func _load_level(path: String) -> void:
	if is_transitioning:
		return
	is_transitioning = true
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		global_node.saved_level_path = path
		if global_node.has_method("change_scene_smooth"):
			global_node.change_scene_smooth(path)
			return
	get_tree().change_scene_to_file(path)

func _on_levels_pressed() -> void:
	is_in_levels_menu = true
	is_in_about_menu = false
	_sync_level_select_spacing()
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(play_buttons_container):
		play_buttons_container.hide()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.hide()
	if is_instance_valid(about_buttons_container):
		about_buttons_container.hide()
	if is_instance_valid(level_select):
		level_select.hide()
	if is_instance_valid(title):
		title.show()
	if is_instance_valid(btn_about):
		btn_about.show()
	_clear_focus()
	if is_instance_valid(level_select) and level_select.has_method("open"):
		level_select.open()
	_refresh_level_select_hover_colors()
	if not _is_keyboard_nav:
		_clear_focus()
		call_deferred("_sync_hover_focus")
	call_deferred("_update_title_position")

func _on_back_from_levels() -> void:
	is_customizing = false
	is_in_play_menu = true
	is_in_levels_menu = false
	is_in_about_menu = false
	is_btn_shape_focused = false
	set_magnified(false)

	if is_instance_valid(level_select) and level_select.has_method("close"):
		level_select.close()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.hide()
	if is_instance_valid(about_buttons_container):
		about_buttons_container.hide()
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(play_buttons_container):
		play_buttons_container.show()
	if is_instance_valid(title):
		title.show()
	if is_instance_valid(btn_about):
		btn_about.show()
	_clear_focus()
	call_deferred("_update_title_position")
	_focus_default_or_hover(btn_levels)

func _on_leaderboard_pressed() -> void:
	is_in_about_menu = false
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(play_buttons_container):
		play_buttons_container.hide()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.hide()
	if is_instance_valid(about_buttons_container):
		about_buttons_container.hide()
	if is_instance_valid(level_select):
		level_select.hide()
	if is_instance_valid(title):
		title.hide()
	if is_instance_valid(selection_indicator):
		selection_indicator.hide()
	if is_instance_valid(btn_about):
		btn_about.hide()
	if is_instance_valid(player_preview):
		player_preview.visible = false
		var player_canvas = player_preview.get_node_or_null("PlayerCanvas")
		if is_instance_valid(player_canvas):
			player_canvas.visible = false
		var player_shadow_canvas = player_preview.get_node_or_null("PlayerShadowCanvas")
		if is_instance_valid(player_shadow_canvas):
			player_shadow_canvas.visible = false

	if not is_instance_valid(leaderboard_browser):
		var lb_scene = load("res://Scenes/UI/LevelCompleteUI.tscn")
		if lb_scene:
			leaderboard_browser = lb_scene.instantiate()
			add_child(leaderboard_browser)

	if is_instance_valid(leaderboard_browser):
		leaderboard_browser.show_leaderboards_browser(0, _on_back_from_leaderboard)
	_clear_focus()

func _on_about_pressed() -> void:
	if is_in_about_menu:
		_on_back_about()
		return
	if not is_instance_valid(about_buttons_container):
		_setup_about_menu()
	if not is_instance_valid(about_buttons_container):
		return

	if _about_generated_buttons:
		_rebuild_about_menu_buttons()
	else:
		_update_about_menu_width()

	var prev_focus := get_viewport().gui_get_focus_owner()
	_about_previous_focus = prev_focus if (is_instance_valid(prev_focus) and prev_focus != btn_about) else null
	is_in_about_menu = true
	set_magnified(false)
	_clear_focus()

	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(play_buttons_container):
		play_buttons_container.hide()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.hide()
	if is_instance_valid(level_select):
		level_select.hide()

	if is_instance_valid(title):
		title.show()
	if is_instance_valid(btn_about):
		btn_about.show()
	about_buttons_container.show()

	call_deferred("_update_title_position")
	_focus_default_or_hover(btn_back_about)

func _on_back_about() -> void:
	if not is_in_about_menu:
		return
	is_in_about_menu = false
	_clear_focus()

	if is_instance_valid(about_buttons_container):
		about_buttons_container.hide()
	if is_instance_valid(title):
		title.show()
	if is_instance_valid(btn_about):
		btn_about.show()

	if is_customizing:
		if is_instance_valid(options_buttons_container):
			options_buttons_container.show()
	elif is_in_levels_menu:
		if is_instance_valid(level_select):
			level_select.show()
	elif is_in_play_menu:
		if is_instance_valid(play_buttons_container):
			play_buttons_container.show()
	else:
		if is_instance_valid(main_buttons_container):
			main_buttons_container.show()

	call_deferred("_update_title_position")

	var target_focus: Control = btn_play
	if is_in_levels_menu:
		if is_instance_valid(level_select) and "back_button" in level_select and is_instance_valid(level_select.back_button):
			target_focus = level_select.back_button
	elif is_instance_valid(_about_previous_focus) and _about_previous_focus != btn_about and _about_previous_focus.is_visible_in_tree():
		target_focus = _about_previous_focus
	elif is_customizing:
		target_focus = btn_palette if is_instance_valid(btn_palette) else btn_shape
	elif is_in_play_menu:
		target_focus = btn_regular
	_focus_default_or_hover(target_focus)
	_about_previous_focus = null

func _on_back_from_leaderboard() -> void:
	if is_instance_valid(title):
		title.show()
	if is_instance_valid(btn_about):
		btn_about.show()
	if is_instance_valid(player_preview):
		player_preview.visible = true
		player_preview.modulate.a = 1.0
		var player_canvas = player_preview.get_node_or_null("PlayerCanvas")
		if is_instance_valid(player_canvas):
			player_canvas.visible = true
		var player_shadow_canvas = player_preview.get_node_or_null("PlayerShadowCanvas")
		if is_instance_valid(player_shadow_canvas):
			player_shadow_canvas.visible = true
	if is_instance_valid(main_buttons_container):
		main_buttons_container.show()
	_clear_focus()
	call_deferred("_update_title_position")
	_focus_default_or_hover(btn_play)

func _on_options_pressed() -> void:
	is_customizing = true
	is_in_play_menu = false
	is_in_about_menu = false
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(play_buttons_container):
		play_buttons_container.hide()
	if is_instance_valid(about_buttons_container):
		about_buttons_container.hide()
	if is_instance_valid(level_select) and level_select.has_method("close"):
		level_select.close()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.show()
	if is_instance_valid(title):
		title.show()
	if is_instance_valid(btn_about):
		btn_about.show()

	_sync_customize_menu_style()
	_enter_customization_view()
	_clear_focus()
	call_deferred("_update_title_position")
	_focus_default_or_hover(btn_palette if is_instance_valid(btn_palette) else btn_shape)

func _enter_customization_view() -> void:
	if not is_instance_valid(player_preview):
		return

	player_preview.visible = true
	player_preview.modulate.a = 1.0
	var player_canvas = player_preview.get_node_or_null("PlayerCanvas")
	if is_instance_valid(player_canvas):
		player_canvas.visible = true
	var player_shadow_canvas = player_preview.get_node_or_null("PlayerShadowCanvas")
	if is_instance_valid(player_shadow_canvas):
		player_shadow_canvas.visible = true

	var dir_triangle = player_preview.get_node_or_null("PlayerCanvas/ForegroundVisuals/DirectionTriangle")
	if is_instance_valid(dir_triangle):
		dir_triangle.visible = true
	var dir_shadow = player_preview.get_node_or_null("Visuals/Shadows/DirectionTriangleShadow")
	if not is_instance_valid(dir_shadow):
		dir_shadow = player_preview.find_child("DirectionTriangleShadow", true, false)
	if is_instance_valid(dir_shadow):
		dir_shadow.visible = true

	is_btn_shape_focused = is_instance_valid(btn_shape) and btn_shape.has_focus()
	set_magnified(is_customizing and is_btn_shape_focused)

func _on_back_to_main() -> void:
	is_customizing = false
	is_in_play_menu = false
	is_in_levels_menu = false
	is_in_about_menu = false
	is_btn_shape_focused = false
	set_magnified(false)

	if is_instance_valid(level_select) and level_select.has_method("close"):
		level_select.close()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.hide()
	if is_instance_valid(play_buttons_container):
		play_buttons_container.hide()
	if is_instance_valid(about_buttons_container):
		about_buttons_container.hide()
	if is_instance_valid(title):
		title.show()
	if is_instance_valid(btn_about):
		btn_about.show()
	if is_instance_valid(main_buttons_container):
		main_buttons_container.show()
	_clear_focus()
	call_deferred("_update_title_position")

	_exit_customization_view()
	_focus_default_or_hover(btn_play)

func _exit_customization_view() -> void:
	if is_instance_valid(player_preview):
		player_preview.visible = true
		player_preview.modulate.a = 1.0
		var player_canvas = player_preview.get_node_or_null("PlayerCanvas")
		if is_instance_valid(player_canvas):
			player_canvas.visible = true
		var player_shadow_canvas = player_preview.get_node_or_null("PlayerShadowCanvas")
		if is_instance_valid(player_shadow_canvas):
			player_shadow_canvas.visible = true

		set_magnified(false)

		var dir_triangle = player_preview.get_node_or_null("PlayerCanvas/ForegroundVisuals/DirectionTriangle")
		if is_instance_valid(dir_triangle):
			dir_triangle.visible = true
		var dir_shadow = player_preview.get_node_or_null("Visuals/Shadows/DirectionTriangleShadow")
		if not is_instance_valid(dir_shadow):
			dir_shadow = player_preview.find_child("DirectionTriangleShadow", true, false)
		if is_instance_valid(dir_shadow):
			dir_shadow.visible = true
