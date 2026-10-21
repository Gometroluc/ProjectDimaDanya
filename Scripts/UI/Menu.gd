extends Node2D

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

@onready var level_select: LevelSelect = main_control.find_child("LevelSelect", true, false) if is_instance_valid(main_control) else null
@onready var selection_indicator: Control = main_control.find_child("Selection", true, false) if is_instance_valid(main_control) else null

@onready var options_buttons_container: Control = main_control.find_child("OptionsButtons", true, false) if is_instance_valid(main_control) else null
@onready var btn_shape: Button = main_control.find_child("Shape", true, false) if is_instance_valid(main_control) else null
@onready var btn_theme: Button = main_control.find_child("Theme", true, false) if is_instance_valid(main_control) else null
@onready var btn_name: Button = main_control.find_child("Name", true, false) if is_instance_valid(main_control) else null
@onready var btn_back_options: Button = main_control.find_child("BackOptions", true, false) if is_instance_valid(main_control) else null

@onready var theme_buttons_container: Control = main_control.find_child("ThemeMenuButtons", true, false) if is_instance_valid(main_control) else null
@onready var btn_palette: Button = main_control.find_child("Palette", true, false) if is_instance_valid(main_control) else null
@onready var btn_style: Button = main_control.find_child("Style", true, false) if is_instance_valid(main_control) else null
@onready var btn_lock: Button = main_control.find_child("LockTheme", true, false) if is_instance_valid(main_control) else null
@onready var btn_back_theme: Button = main_control.find_child("BackTheme", true, false) if is_instance_valid(main_control) else null

var player_preview: Node2D = null
var name_modal: NameEntryModal = null
var leaderboard_browser: LevelCompleteUI = null

var is_customizing: bool = false
var is_in_theme_menu: bool = false
var is_in_play_menu: bool = false
var is_transitioning: bool = false
var is_magnified: bool = false
var is_mouse_over_player: bool = false
var is_btn_shape_hovered: bool = false
var is_shape_active: bool = false
var sim_dash_timer: float = 1.0
var sim_switch_timer: float = 3.5
var roam_center: Vector2 = Vector2(-70.0, -10.0)
var last_spin_switch_time: float = 0.0

var player_idle_pos: Vector2 = Vector2(-70, -12)
var player_idle_scale: Vector2 = Vector2(0.28, 0.28)
var player_zoom_pos: Vector2 = Vector2(-70, -12)
var player_zoom_scale: Vector2 = Vector2(0.78, 0.78)

var magnification_tween: Tween

func _ready() -> void:
	_setup_paper_background()
	_setup_menu_boundaries()
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	
	if not is_instance_valid(main_control):
		main_control = find_child("Main", true, false)
	if is_instance_valid(main_control):
		level_select = main_control.find_child("LevelSelect", true, false)
		selection_indicator = main_control.find_child("Selection", true, false)
		bg = main_control.get_node_or_null("Background")
		title = main_control.find_child("Title", true, false)
		title_shadow = main_control.find_child("TitleShadow", true, false)
		title_container = main_control.find_child("TitleContainer", true, false)
		if is_instance_valid(title) and is_instance_valid(title_shadow):
			title.visibility_changed.connect(func():
				title_shadow.visible = title.visible
			)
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
		btn_back_options = main_control.find_child("BackOptions", true, false)
		theme_buttons_container = main_control.find_child("ThemeMenuButtons", true, false)
		btn_palette = main_control.find_child("Palette", true, false)
		btn_style = main_control.find_child("Style", true, false)
		btn_lock = main_control.find_child("LockTheme", true, false)
		btn_back_theme = main_control.find_child("BackTheme", true, false)
	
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
		player_idle_pos = Vector2(-70, -12)
		player_preview.position = player_idle_pos
		player_idle_scale = player_preview.scale
		player_zoom_pos = Vector2(-70, -12)
		player_preview.is_preview = true
		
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
		
	if is_instance_valid(level_select):
		level_select.back_pressed.connect(_on_back_to_main)
		
	if is_instance_valid(btn_shape):
		btn_shape.pressed.connect(_on_shape_pressed)
		btn_shape.mouse_entered.connect(_on_btn_shape_hover.bind(true))
		btn_shape.mouse_exited.connect(_on_btn_shape_hover.bind(false))
		btn_shape.focus_entered.connect(_on_btn_shape_hover.bind(true))
		btn_shape.focus_exited.connect(_on_btn_shape_hover.bind(false))
		_update_shape_button_text()
	if is_instance_valid(btn_theme):
		btn_theme.pressed.connect(_on_theme_pressed)
		_update_theme_button_text()
	if is_instance_valid(btn_name):
		btn_name.pressed.connect(_on_name_pressed)
		_update_name_button_text()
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
		_update_theme_button_text()
		_update_style_button_text()
		_update_name_button_text()
		_update_title_contrast()

	_clear_focus()
	call_deferred("_check_first_time_name")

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
	is_shape_active = false
	set_magnified(false)
	_open_name_modal(false)

func _update_name_button_text() -> void:
	if is_instance_valid(btn_name):
		var n = LootLockerManager.player_name
		if n.is_empty():
			btn_name.text = "name: none"
		else:
			btn_name.text = "name: " + n.to_lower()

func _on_theme_color_changed(_k: String, _c: Color) -> void:
	_update_theme_button_text()
	_update_title_contrast()

func _on_style_changed(new_style: String) -> void:
	_update_style_button_text()
	_update_style_visuals(new_style)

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
	if not is_instance_valid(player_preview) or not player_preview.visible:
		return

	var global_mouse = get_global_mouse_position()
	var threshold: float = 38.0 if is_magnified else 20.0
	is_mouse_over_player = global_mouse.distance_to(player_preview.global_position) < threshold

	var should_magnify: bool = is_customizing and (is_shape_active or is_mouse_over_player or is_btn_shape_hovered)
	if should_magnify != is_magnified:
		set_magnified(should_magnify)

	_update_simulated_player_input(delta)

func _setup_menu_boundaries() -> void:
	if has_node("MenuBoundaries"):
		return
	var bounds_body = StaticBody2D.new()
	bounds_body.name = "MenuBoundaries"
	bounds_body.collision_layer = 1
	bounds_body.collision_mask = 0
	add_child(bounds_body)
	
	var walls = [
		{"pos": Vector2(-124.0, -9.0), "size": Vector2(16.0, 110.0)},
		{"pos": Vector2(-16.0, -9.0), "size": Vector2(16.0, 110.0)},
		{"pos": Vector2(-70.0, -62.0), "size": Vector2(110.0, 16.0)},
		{"pos": Vector2(-70.0, 44.0), "size": Vector2(110.0, 16.0)}
	]
	for w in walls:
		var col = CollisionShape2D.new()
		var box = RectangleShape2D.new()
		box.size = w.size
		col.shape = box
		col.position = w.pos
		bounds_body.add_child(col)

func _update_simulated_player_input(delta: float) -> void:
	if not is_instance_valid(player_preview) or not is_instance_valid(player_preview.fsm) or not player_preview.visible or is_transitioning:
		return
	if is_instance_valid(level_select) and level_select.is_active:
		return
	if is_instance_valid(leaderboard_browser) and leaderboard_browser.visible:
		return
	if is_magnified or is_shape_active:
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

func _on_btn_shape_hover(hovered: bool) -> void:
	is_btn_shape_hovered = hovered
	var should_magnify: bool = is_customizing and (is_shape_active or is_mouse_over_player or is_btn_shape_hovered)
	if should_magnify != is_magnified:
		set_magnified(should_magnify)

func set_magnified(magnify: bool) -> void:
	is_magnified = magnify
	if not magnify:
		is_shape_active = false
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

	magnification_tween = create_tween().set_parallel(true)
	if is_magnified:
		magnification_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		magnification_tween.tween_property(player_preview, "position", player_zoom_pos, 0.35)
		magnification_tween.tween_property(player_preview, "scale", player_zoom_scale, 0.35)
		magnification_tween.tween_property(player_preview, "shadows_offset", Vector2(3.0, 3.0), 0.2)
		if is_instance_valid(player_preview.visuals):
			magnification_tween.tween_property(player_preview.visuals, "scale", Vector2.ONE, 0.2)
	else:
		magnification_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		magnification_tween.tween_property(player_preview, "position", player_idle_pos, 0.28)
		magnification_tween.tween_property(player_preview, "scale", player_idle_scale, 0.28)
		magnification_tween.tween_property(player_preview, "shadows_offset", Vector2(3.0, 3.0), 0.2)
		if is_instance_valid(player_preview.visuals):
			magnification_tween.tween_property(player_preview.visuals, "scale", Vector2.ONE, 0.2)
		magnification_tween.chain().tween_callback(func():
			sim_dash_timer = randf_range(1.0, 1.8)
		)

func _on_shape_pressed() -> void:
	if is_customizing:
		is_shape_active = true
		set_magnified(true)
	_cycle_player_shape()

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(leaderboard_browser) and leaderboard_browser.visible:
		return
	if is_instance_valid(level_select) and level_select.is_active:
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
		btn_palette.text = "palette"
		btn_palette.disabled = false

func _update_style_button_text() -> void:
	if is_instance_valid(btn_style):
		var s_name = "classic"
		if Global.current_style == "paper":
			s_name = "paper"
		elif Global.current_style == "hatched":
			s_name = "hatched"
		btn_style.text = "style: " + s_name
	_update_theme_button_text()

func _on_theme_pressed() -> void:
	is_in_theme_menu = true
	is_shape_active = false
	set_magnified(false)
	if is_instance_valid(options_buttons_container):
		options_buttons_container.hide()
	if is_instance_valid(theme_buttons_container):
		theme_buttons_container.show()
	_update_style_button_text()
	_clear_focus()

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

func _on_back_play() -> void:
	is_in_play_menu = false
	if is_instance_valid(play_buttons_container):
		play_buttons_container.hide()
	if is_instance_valid(main_buttons_container):
		main_buttons_container.show()
	_clear_focus()

func _on_regular_pressed() -> void:
	var global_node = get_node_or_null("/root/Global")
	var target_scene = "res://Scenes/Levels/Level1.tscn"
	if is_instance_valid(global_node) and "saved_level_path" in global_node and global_node.saved_level_path != "" and not global_node.saved_level_path.ends_with("InfiniteMode.tscn") and ResourceLoader.exists(global_node.saved_level_path):
		target_scene = global_node.saved_level_path
	_load_level(target_scene)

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
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(play_buttons_container):
		play_buttons_container.hide()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.hide()
	if is_instance_valid(theme_buttons_container):
		theme_buttons_container.hide()
	if is_instance_valid(title):
		title.hide()
	if is_instance_valid(selection_indicator):
		selection_indicator.hide()
	if is_instance_valid(player_preview):
		player_preview.visible = false
		var player_canvas = player_preview.get_node_or_null("PlayerCanvas")
		if is_instance_valid(player_canvas):
			player_canvas.visible = false
		var player_shadow_canvas = player_preview.get_node_or_null("PlayerShadowCanvas")
		if is_instance_valid(player_shadow_canvas):
			player_shadow_canvas.visible = false
	if is_instance_valid(level_select):
		level_select.open()
	_clear_focus()

func _on_leaderboard_pressed() -> void:
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(play_buttons_container):
		play_buttons_container.hide()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.hide()
	if is_instance_valid(theme_buttons_container):
		theme_buttons_container.hide()
	if is_instance_valid(title):
		title.hide()
	if is_instance_valid(selection_indicator):
		selection_indicator.hide()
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

func _on_back_from_leaderboard() -> void:
	if is_instance_valid(title):
		title.show()
	if is_instance_valid(selection_indicator):
		selection_indicator.show()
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
	if is_instance_valid(btn_leaderboard):
		btn_leaderboard.grab_focus()
	_clear_focus()

func _on_options_pressed() -> void:
	is_customizing = true
	is_in_theme_menu = false
	is_in_play_menu = false
	is_shape_active = false
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(play_buttons_container):
		play_buttons_container.hide()
	if is_instance_valid(level_select):
		level_select.close()
	if is_instance_valid(theme_buttons_container):
		theme_buttons_container.hide()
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

	is_shape_active = false
	set_magnified(is_btn_shape_hovered or is_mouse_over_player)

func _on_back_to_main() -> void:
	is_customizing = false
	is_in_theme_menu = false
	is_in_play_menu = false
	is_btn_shape_hovered = false
	is_mouse_over_player = false
	is_shape_active = false
	set_magnified(false)

	if is_instance_valid(level_select):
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
	if is_instance_valid(main_buttons_container):
		main_buttons_container.show()
	_clear_focus()

	_exit_customization_view()

func _exit_customization_view() -> void:
	is_shape_active = false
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
