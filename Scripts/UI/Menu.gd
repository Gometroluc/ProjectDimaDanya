extends Node2D

@export_multiline var about_text: String = "by Dima and Danya"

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
@onready var btn_theme: Button = main_control.find_child("Theme", true, false) if is_instance_valid(main_control) else null
@onready var btn_name: Button = main_control.find_child("Name", true, false) if is_instance_valid(main_control) else null
@onready var btn_trail: Button = main_control.find_child("Trail", true, false) if is_instance_valid(main_control) else null
@onready var btn_back_options: Button = main_control.find_child("BackOptions", true, false) if is_instance_valid(main_control) else null

@onready var theme_buttons_container: Control = main_control.find_child("ThemeMenuButtons", true, false) if is_instance_valid(main_control) else null
@onready var btn_palette: Button = main_control.find_child("Palette", true, false) if is_instance_valid(main_control) else null
@onready var btn_style: Button = main_control.find_child("Style", true, false) if is_instance_valid(main_control) else null
@onready var btn_lock: Button = main_control.find_child("LockTheme", true, false) if is_instance_valid(main_control) else null
@onready var btn_back_theme: Button = main_control.find_child("BackTheme", true, false) if is_instance_valid(main_control) else null

@onready var btn_about: Button = main_control.find_child("AboutButton", true, false) if is_instance_valid(main_control) else null
@onready var about_overlay: Control = main_control.find_child("AboutOverlay", true, false) if is_instance_valid(main_control) else null
@onready var about_background: ColorRect = main_control.find_child("AboutBackground", true, false) if is_instance_valid(main_control) else null
@onready var about_title: Label = main_control.find_child("AboutTitle", true, false) if is_instance_valid(main_control) else null
@onready var about_label: Label = main_control.find_child("AboutLabel", true, false) if is_instance_valid(main_control) else null
@onready var btn_about_close: Button = main_control.find_child("AboutClose", true, false) if is_instance_valid(main_control) else null

var _about_previous_focus: Control = null
var _about_fade_tween: Tween
var _about_is_open: bool = false
var _about_title_letters_root: Control = null
var _about_title_letter_labels: Array[Label] = []
var _about_title_letter_shadows: Array[Label] = []
var _about_title_letter_base_positions: Array[Vector2] = []
var _about_title_letter_tweens: Array[Tween] = []
var _last_about_title_size: Vector2 = Vector2(-1.0, -1.0)
var _last_about_title_font: Font = null
var _last_about_title_font_size: int = -1

var level_select: Control = null
var player_preview: Node2D = null
var name_modal: NameEntryModal = null
var leaderboard_browser: LevelCompleteUI = null

var is_customizing: bool = false
var is_in_theme_menu: bool = false
var is_in_play_menu: bool = false
var is_in_levels_menu: bool = false
var is_transitioning: bool = false
var is_magnified: bool = false
var is_btn_shape_focused: bool = false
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
		btn_theme = main_control.find_child("Theme", true, false)
		btn_name = main_control.find_child("Name", true, false)
		btn_trail = main_control.find_child("Trail", true, false)
		btn_back_options = main_control.find_child("BackOptions", true, false)
		theme_buttons_container = main_control.find_child("ThemeMenuButtons", true, false)
		btn_palette = main_control.find_child("Palette", true, false)
		btn_style = main_control.find_child("Style", true, false)
		btn_lock = main_control.find_child("LockTheme", true, false)
		btn_back_theme = main_control.find_child("BackTheme", true, false)
		btn_about = main_control.find_child("AboutButton", true, false)
		about_overlay = main_control.find_child("AboutOverlay", true, false)
		about_background = main_control.find_child("AboutBackground", true, false)
		about_title = main_control.find_child("AboutTitle", true, false)
		about_label = main_control.find_child("AboutLabel", true, false)
		btn_about_close = main_control.find_child("AboutClose", true, false)
	
	if is_instance_valid(bg):
		bg.visible = false
		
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
		
	await get_tree().process_frame
	var title_node := _get_title_move_target()
	if is_instance_valid(title_node):
		_title_base_y = title_node.position.y
		_title_base_y_set = true
	_sync_level_select_spacing()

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
	if is_instance_valid(btn_theme):
		btn_theme.pressed.connect(_on_theme_pressed)
		_update_theme_button_text()
	if is_instance_valid(btn_name):
		btn_name.pressed.connect(_on_name_pressed)
		_update_name_button_text()
	if is_instance_valid(btn_trail):
		btn_trail.pressed.connect(_on_trail_pressed)
		_update_trail_button_text()
	if is_instance_valid(btn_back_options):
		btn_back_options.pressed.connect(_on_back_to_main)

	if is_instance_valid(btn_palette):
		btn_palette.pressed.connect(_on_palette_pressed)
	if is_instance_valid(btn_style):
		btn_style.pressed.connect(_on_style_pressed)
		_update_style_button_text()
	if is_instance_valid(btn_lock):
		btn_lock.pressed.connect(_on_lock_pressed)
	if is_instance_valid(btn_back_theme):
		btn_back_theme.pressed.connect(_on_back_theme)
	if is_instance_valid(btn_about):
		btn_about.pressed.connect(_on_about_pressed)
	if is_instance_valid(btn_about_close):
		btn_about_close.pressed.connect(_close_about_overlay)
	if is_instance_valid(about_overlay):
		about_overlay.visible = false
	_sync_about_overlay_style()
		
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
		else:
			_setup_animated_title(true)
		_update_theme_button_text()
		_update_style_button_text()
		_update_name_button_text()
		_update_trail_button_text()
		_update_title_contrast()
	else:
		_setup_animated_title(true)

	_clear_focus()
	call_deferred("_check_first_time_name")
	call_deferred("_sync_level_select_spacing")
	call_deferred("_update_title_position")
	
	if not is_touch_screen and is_instance_valid(btn_play):
		btn_play.call_deferred("grab_focus")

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

	var row_height: float = ref_btn_1.size.y if ref_btn_1.size.y > 0.0 else ref_btn_1.custom_minimum_size.y
	if row_height <= 0.0:
		row_height = 18.0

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
	for container in [main_buttons_container, play_buttons_container, options_buttons_container, theme_buttons_container, level_select]:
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
	_kill_about_title_letter_tweens()
	if RenderingServer.frame_pre_draw.is_connected(_on_pre_draw):
		RenderingServer.frame_pre_draw.disconnect(_on_pre_draw)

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

func _on_pre_draw() -> void:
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

func _update_trail_button_text() -> void:
	if is_instance_valid(btn_trail):
		btn_trail.text = "trail: on" if Global.dash_trail_enabled else "trail: off"

func _on_trail_pressed() -> void:
	Global.toggle_dash_trail()
	_update_trail_button_text()

func _on_theme_color_changed(k: String, _c: Color) -> void:
	if k == "bg" or k == "text":
		_update_theme_button_text()
		_update_title_contrast()
	_sync_about_overlay_style()

func _on_style_changed(new_style: String) -> void:
	_update_style_button_text()
	_update_style_visuals(new_style)
	_sync_about_overlay_style()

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
	is_btn_shape_focused = false
	var focus_owner = get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus_owner):
		focus_owner.release_focus()
	if is_instance_valid(selection_indicator):
		selection_indicator.visible = false

func _on_theme_lock_changed(is_locked: bool) -> void:
	_update_lock_text(is_locked)

func _update_lock_text(is_locked: bool) -> void:
	if is_instance_valid(btn_lock):
		btn_lock.text = "lock: on" if is_locked else "lock: off"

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

	if not is_customizing:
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
	if is_instance_valid(level_select) and bool(level_select.get("is_active")):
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
	if is_customizing and is_instance_valid(btn_shape) and btn_shape.is_visible_in_tree() and not btn_shape.has_focus():
		btn_shape.grab_focus()
	_cycle_player_shape()

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(about_overlay) and about_overlay.visible:
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
			_close_about_overlay()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(leaderboard_browser) and leaderboard_browser.visible:
		return
	if is_instance_valid(level_select) and bool(level_select.get("is_active")):
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			_on_shape_pressed()
			get_viewport().set_input_as_handled()
			return
		elif event.keycode == KEY_2:
			_on_palette_pressed()
			get_viewport().set_input_as_handled()
			return
		elif event.keycode == KEY_3:
			_on_style_pressed()
			get_viewport().set_input_as_handled()
			return
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE:
		_on_style_pressed()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		if is_in_theme_menu:
			_on_back_theme()
			get_viewport().set_input_as_handled()
			return
		elif is_customizing:
			_on_back_to_main()
			get_viewport().set_input_as_handled()
			return
		elif is_in_play_menu:
			_on_back_play()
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
			elif is_customizing:
				if is_instance_valid(btn_shape):
					btn_shape.grab_focus()
					get_viewport().set_input_as_handled()
					return
			elif is_in_play_menu:
				if is_instance_valid(btn_regular):
					btn_regular.grab_focus()
					get_viewport().set_input_as_handled()
					return
			else:
				if is_instance_valid(main_buttons_container) and main_buttons_container.visible:
					if is_instance_valid(btn_play):
						btn_play.grab_focus()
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

func _update_theme_button_text() -> void:
	if is_instance_valid(btn_theme):
		btn_theme.text = "theme"
	if is_instance_valid(btn_palette):
		btn_palette.text = "change palette"
		btn_palette.disabled = false

func _update_style_button_text() -> void:
	if is_instance_valid(btn_style):
		var s_name = "classic"
		if Global.current_style == "paper":
			s_name = "paper"
		elif Global.current_style == "hatched":
			s_name = "hatched"
		btn_style.text = "style:" + s_name
	_update_theme_button_text()

func _on_theme_pressed() -> void:
	is_in_theme_menu = true
	set_magnified(false)
	if is_instance_valid(options_buttons_container):
		options_buttons_container.hide()
	if is_instance_valid(theme_buttons_container):
		theme_buttons_container.show()
	_update_style_button_text()
	_clear_focus()
	call_deferred("_update_title_position")
	
	if not is_touch_screen and is_instance_valid(btn_palette):
		btn_palette.grab_focus()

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

func _on_style_pressed() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and global_node.has_method("toggle_style"):
		global_node.toggle_style()
		_update_style_button_text()

func _on_back_theme() -> void:
	is_in_theme_menu = false
	if is_instance_valid(theme_buttons_container):
		theme_buttons_container.hide()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.show()
	_clear_focus()
	call_deferred("_update_title_position")
	
	if not is_touch_screen and is_instance_valid(btn_theme):
		btn_theme.grab_focus()

func _on_lock_pressed() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and global_node.has_method("toggle_theme_lock"):
		var is_locked = global_node.toggle_theme_lock()
		_update_lock_text(is_locked)

func _on_play_pressed() -> void:
	is_in_play_menu = true
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(play_buttons_container):
		play_buttons_container.show()
	_clear_focus()
	call_deferred("_update_title_position")
	if not is_touch_screen and is_instance_valid(btn_regular):
		btn_regular.grab_focus()

func _on_back_play() -> void:
	is_in_play_menu = false
	if is_instance_valid(play_buttons_container):
		play_buttons_container.hide()
	if is_instance_valid(main_buttons_container):
		main_buttons_container.show()
	_clear_focus()
	call_deferred("_update_title_position")
	if not is_touch_screen and is_instance_valid(btn_play):
		btn_play.grab_focus()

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
	_sync_level_select_spacing()
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(play_buttons_container):
		play_buttons_container.hide()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.hide()
	if is_instance_valid(theme_buttons_container):
		theme_buttons_container.hide()
	if is_instance_valid(level_select):
		level_select.hide()
	if is_instance_valid(title):
		title.show()
	if is_instance_valid(selection_indicator):
		selection_indicator.show()
	if is_instance_valid(btn_about):
		btn_about.show()
	_clear_focus()
	if is_instance_valid(level_select) and level_select.has_method("open"):
		level_select.open()
	call_deferred("_update_title_position")

func _on_back_from_levels() -> void:
	is_customizing = false
	is_in_theme_menu = false
	is_in_play_menu = true
	is_in_levels_menu = false
	is_btn_shape_focused = false
	set_magnified(false)

	if is_instance_valid(level_select) and level_select.has_method("close"):
		level_select.close()
	if is_instance_valid(theme_buttons_container):
		theme_buttons_container.hide()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.hide()
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(play_buttons_container):
		play_buttons_container.show()
	if is_instance_valid(title):
		title.show()
	if is_instance_valid(selection_indicator):
		selection_indicator.show()
	if is_instance_valid(btn_about):
		btn_about.show()
	_clear_focus()
	call_deferred("_update_title_position")

	if not is_touch_screen and is_instance_valid(btn_levels):
		btn_levels.grab_focus()

func _on_leaderboard_pressed() -> void:
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(play_buttons_container):
		play_buttons_container.hide()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.hide()
	if is_instance_valid(theme_buttons_container):
		theme_buttons_container.hide()
	if is_instance_valid(level_select):
		level_select.hide()
	if is_instance_valid(title):
		title.hide()
	if is_instance_valid(selection_indicator):
		selection_indicator.hide()
	if is_instance_valid(btn_about):
		btn_about.hide()
	_close_about_overlay()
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
	if not is_instance_valid(about_overlay):
		return
	if _about_is_open:
		_close_about_overlay()
		return
	_about_is_open = true
	_about_previous_focus = get_viewport().gui_get_focus_owner()
	set_magnified(false)
	if _about_fade_tween and _about_fade_tween.is_valid():
		_about_fade_tween.kill()
	_sync_about_overlay_style()
	if is_instance_valid(about_label):
		about_label.text = about_text
	about_overlay.modulate.a = 0.0
	about_overlay.show()
	await get_tree().process_frame
	await get_tree().process_frame
	if not _about_is_open or not is_instance_valid(about_overlay):
		return
	_setup_about_animated_title(true)
	_about_fade_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_about_fade_tween.tween_property(about_overlay, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _about_fade_tween.finished
	if not _about_is_open:
		return
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(play_buttons_container):
		play_buttons_container.hide()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.hide()
	if is_instance_valid(theme_buttons_container):
		theme_buttons_container.hide()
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
	if not is_touch_screen and is_instance_valid(btn_about_close):
		btn_about_close.call_deferred("grab_focus")

func _close_about_overlay() -> void:
	if not is_instance_valid(about_overlay) or (not _about_is_open and not about_overlay.visible):
		return
	_about_is_open = false
	if _about_fade_tween and _about_fade_tween.is_valid():
		_about_fade_tween.kill()
	if is_instance_valid(selection_indicator):
		selection_indicator.visible = false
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
	if is_in_theme_menu:
		if is_instance_valid(theme_buttons_container):
			theme_buttons_container.show()
	elif is_customizing:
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
	_about_fade_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_about_fade_tween.tween_property(about_overlay, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await _about_fade_tween.finished
	if _about_is_open or not is_instance_valid(about_overlay):
		return
	_kill_about_title_letter_tweens()
	about_overlay.hide()
	if is_instance_valid(selection_indicator):
		selection_indicator.is_first = true
	if is_in_levels_menu:
		if is_instance_valid(level_select) and "back_button" in level_select and is_instance_valid(level_select.back_button):
			level_select.back_button.call_deferred("grab_focus")
	elif is_instance_valid(_about_previous_focus) and _about_previous_focus.is_visible_in_tree():
		_about_previous_focus.call_deferred("grab_focus")
	elif not is_touch_screen and is_instance_valid(btn_play) and btn_play.is_visible_in_tree():
		btn_play.call_deferred("grab_focus")
	_about_previous_focus = null

func _kill_about_title_letter_tweens() -> void:
	for tw in _about_title_letter_tweens:
		if tw and tw.is_valid():
			tw.kill()
	_about_title_letter_tweens.clear()

func _setup_about_animated_title(play_entrance: bool = true) -> void:
	if not is_instance_valid(about_title):
		return
	if _is_paper_style_active():
		_kill_about_title_letter_tweens()
		if is_instance_valid(_about_title_letters_root):
			_about_title_letters_root.visible = false
		about_title.self_modulate.a = 1.0
		return
	var font: Font = about_title.get_theme_font("font")
	var font_size: int = about_title.get_theme_font_size("font_size")
	var text_str: String = about_title.text
	if text_str.is_empty():
		return
	var needs_rebuild := (
		not is_instance_valid(_about_title_letters_root)
		or _about_title_letter_labels.size() != text_str.length()
		or _last_about_title_font != font
		or _last_about_title_font_size != font_size
		or not about_title.size.is_equal_approx(_last_about_title_size)
	)
	if not is_instance_valid(_about_title_letters_root):
		_about_title_letters_root = Control.new()
		_about_title_letters_root.name = "AnimatedAboutTitleLetters"
		_about_title_letters_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_about_title_letters_root.set_anchors_preset(Control.PRESET_FULL_RECT)
		about_title.add_child(_about_title_letters_root)
	_about_title_letters_root.visible = true
	about_title.self_modulate.a = 0.0
	if needs_rebuild:
		_kill_about_title_letter_tweens()
		for child in _about_title_letters_root.get_children():
			_about_title_letters_root.remove_child(child)
			child.queue_free()
		_about_title_letter_labels.clear()
		_about_title_letter_shadows.clear()
		_about_title_letter_base_positions.clear()
		_last_about_title_size = about_title.size
		_last_about_title_font = font
		_last_about_title_font_size = font_size
		var box_width := maxf(about_title.size.x, about_title.custom_minimum_size.x)
		var box_height := maxf(about_title.size.y, about_title.custom_minimum_size.y)
		var total_size: Vector2 = font.get_string_size(text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size) if font else Vector2.ZERO
		var start_x := (box_width - total_size.x) * 0.5
		var start_y := (box_height - total_size.y) * 0.5
		var shadow_offset := Vector2(3.0, 3.0)
		for i in range(text_str.length()):
			var ch := text_str.substr(i, 1)
			var prefix := text_str.substr(0, i)
			var prefix_x := font.get_string_size(prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if font else float(i * font_size)
			var char_size := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size) if font else Vector2(font_size, font_size)
			var base_pos := Vector2(start_x + prefix_x, start_y)
			var sh_lbl := Label.new()
			sh_lbl.name = "AboutCharShadow_%d" % i
			sh_lbl.text = ch
			sh_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sh_lbl.size = char_size
			sh_lbl.pivot_offset = char_size * 0.5
			sh_lbl.position = base_pos + shadow_offset
			_about_title_letters_root.add_child(sh_lbl)
			var ch_lbl := Label.new()
			ch_lbl.name = "AboutChar_%d" % i
			ch_lbl.text = ch
			ch_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ch_lbl.size = char_size
			ch_lbl.pivot_offset = char_size * 0.5
			ch_lbl.position = base_pos
			_about_title_letters_root.add_child(ch_lbl)
			_about_title_letter_shadows.append(sh_lbl)
			_about_title_letter_labels.append(ch_lbl)
			_about_title_letter_base_positions.append(base_pos)
		_about_title_letter_tweens.resize(text_str.length())
	var font_color := about_title.get_theme_color("font_color") if about_title.has_theme_color_override("font_color") else Color.WHITE
	var is_hatch := false
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_style" in global_node:
		is_hatch = (global_node.current_style == "hatched")
	for i in range(_about_title_letter_labels.size()):
		var lbl := _about_title_letter_labels[i]
		if is_instance_valid(lbl):
			lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			if font:
				lbl.add_theme_font_override("font", font)
			lbl.add_theme_font_size_override("font_size", font_size)
			lbl.add_theme_color_override("font_color", font_color)
		var sh := _about_title_letter_shadows[i]
		if is_instance_valid(sh):
			sh.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sh.material = _get_or_create_title_hatch_mat() if is_hatch else null
			if font:
				sh.add_theme_font_override("font", font)
			sh.add_theme_font_size_override("font_size", font_size)
			sh.add_theme_color_override("font_color", Color.BLACK)
			sh.modulate = Color(0, 0, 0, 1.0 if is_hatch else 0.35)
	if play_entrance:
		_play_about_title_entrance()

func _play_about_title_entrance() -> void:
	if _about_title_letter_labels.is_empty() or _is_paper_style_active():
		return
	_kill_about_title_letter_tweens()
	_about_title_letter_tweens.resize(_about_title_letter_labels.size())
	var shadow_offset := Vector2(3.0, 3.0)
	var shadow_alpha := 1.0 if (is_instance_valid(get_node_or_null("/root/Global")) and get_node_or_null("/root/Global").get("current_style") == "hatched") else 0.35
	for i in range(_about_title_letter_labels.size()):
		var lbl := _about_title_letter_labels[i]
		var sh := _about_title_letter_shadows[i]
		var base_pos := _about_title_letter_base_positions[i]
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
		_about_title_letter_tweens[i] = tw
		tw.tween_interval(i * 0.055)
		tw.tween_property(lbl, "modulate:a", 1.0, 0.18)
		tw.parallel().tween_property(lbl, "position", base_pos, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(lbl, "scale", Vector2.ONE, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(lbl, "rotation", 0.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(sh, "modulate:a", shadow_alpha, 0.18)
		tw.parallel().tween_property(sh, "position", base_pos + shadow_offset, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(sh, "scale", Vector2.ONE, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(sh, "rotation", 0.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_callback(_start_about_letter_idle_loop.bind(i))

func _start_about_letter_idle_loop(index: int) -> void:
	if index < 0 or index >= _about_title_letter_labels.size() or _is_paper_style_active():
		return
	var lbl := _about_title_letter_labels[index]
	var sh := _about_title_letter_shadows[index]
	if not is_instance_valid(lbl) or not is_instance_valid(sh):
		return
	if index < _about_title_letter_tweens.size() and _about_title_letter_tweens[index] and _about_title_letter_tweens[index].is_valid():
		_about_title_letter_tweens[index].kill()
	var base_pos := _about_title_letter_base_positions[index]
	var shadow_offset := Vector2(3.0, 3.0)
	var tilt := 0.048 if index % 2 == 0 else -0.048
	var tw := create_tween().set_loops()
	_about_title_letter_tweens[index] = tw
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

func _sync_about_overlay_style() -> void:
	var bg_color := Color(0.15294118, 0.15686275, 0.13333334, 1.0)
	var text_color := Color(0.9384497, 0.9384497, 0.93844944, 1.0)
	var accent_color := Color(0.4, 0.8509804, 0.9372549, 1.0)
	var press_color := accent_color
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_theme_colors" in global_node and not global_node.current_theme_colors.is_empty():
		bg_color = global_node.current_theme_colors.get("bg", bg_color)
		text_color = global_node.current_theme_colors.get("text", text_color)
		accent_color = global_node.current_theme_colors.get("caret", global_node.current_theme_colors.get("main", accent_color))
		press_color = global_node.current_theme_colors.get("main", accent_color)
	var is_paper := _is_paper_style_active()
	var body_font: Font = preload("res://Fonts/FirstTimeWriting.ttf") if is_paper else preload("res://Fonts/Desert 6.ttf")
	var title_font: Font = preload("res://Fonts/FirstTimeWriting.ttf") if is_paper else preload("res://Fonts/Awesome 9.ttf")
	var text_filter := CanvasItem.TEXTURE_FILTER_LINEAR if is_paper else CanvasItem.TEXTURE_FILTER_NEAREST
	var body_size := 9 if is_paper else 16
	var title_size := 11 if is_paper else 16
	var text_mat: Material = preload("res://Assets/Textures/Paper/mat_paper_text.tres") if is_paper else null
	if is_instance_valid(about_background):
		about_background.color = Color.WHITE if is_paper else bg_color
		about_background.material = preload("res://Assets/Textures/Paper/mat_paper_portal.tres") if is_paper else null
	if is_instance_valid(btn_about):
		btn_about.material = text_mat
		btn_about.texture_filter = text_filter
		btn_about.add_theme_font_override("font", body_font)
		btn_about.add_theme_font_size_override("font_size", body_size)
		btn_about.add_theme_color_override("font_color", text_color)
		btn_about.add_theme_color_override("font_hover_color", accent_color)
		btn_about.add_theme_color_override("font_focus_color", accent_color)
		btn_about.add_theme_color_override("font_pressed_color", press_color)
	if is_instance_valid(about_title):
		about_title.material = text_mat
		about_title.texture_filter = text_filter
		about_title.add_theme_font_override("font", title_font)
		about_title.add_theme_font_size_override("font_size", title_size)
		about_title.add_theme_color_override("font_color", accent_color)
	if is_instance_valid(about_label):
		about_label.material = text_mat
		about_label.texture_filter = text_filter
		about_label.add_theme_font_override("font", body_font)
		about_label.add_theme_font_size_override("font_size", body_size)
		about_label.add_theme_color_override("font_color", text_color)

func _on_back_from_leaderboard() -> void:
	if is_instance_valid(title):
		title.show()
	if is_instance_valid(selection_indicator):
		selection_indicator.show()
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
	if not is_touch_screen and is_instance_valid(btn_play):
		btn_play.grab_focus()

func _on_options_pressed() -> void:
	is_customizing = true
	is_in_theme_menu = false
	is_in_play_menu = false
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(play_buttons_container):
		play_buttons_container.hide()
	if is_instance_valid(level_select) and level_select.has_method("close"):
		level_select.close()
	if is_instance_valid(theme_buttons_container):
		theme_buttons_container.hide()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.show()
	if is_instance_valid(title):
		title.show()
	if is_instance_valid(selection_indicator):
		selection_indicator.show()
	if is_instance_valid(btn_about):
		btn_about.show()

	_enter_customization_view()
	_clear_focus()
	call_deferred("_update_title_position")
	
	if not is_touch_screen and is_instance_valid(btn_theme):
		btn_theme.grab_focus()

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
	is_in_theme_menu = false
	is_in_play_menu = false
	is_in_levels_menu = false
	is_btn_shape_focused = false
	set_magnified(false)

	if is_instance_valid(level_select) and level_select.has_method("close"):
		level_select.close()
	if is_instance_valid(theme_buttons_container):
		theme_buttons_container.hide()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.hide()
	if is_instance_valid(play_buttons_container):
		play_buttons_container.hide()
	if is_instance_valid(title):
		title.show()
	if is_instance_valid(selection_indicator):
		selection_indicator.show()
	if is_instance_valid(btn_about):
		btn_about.show()
	if is_instance_valid(main_buttons_container):
		main_buttons_container.show()
	_clear_focus()
	call_deferred("_update_title_position")

	_exit_customization_view()
	
	if not is_touch_screen and is_instance_valid(btn_play):
		btn_play.grab_focus()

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
