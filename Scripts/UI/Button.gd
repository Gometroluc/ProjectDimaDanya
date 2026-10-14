class_name UIButton
extends Button

signal action_triggered

var shift_offset: Vector2 = Vector2(6, 0)
var anim_duration: float = 0.15

var shadow: Polygon2D = null

@onready var polygon: Polygon2D = get_node_or_null("Polygon") if has_node("Polygon") else get_node_or_null("../Ground")
@onready var shadow_generator = get_node_or_null("%UIShadowGenerator") if has_node("%UIShadowGenerator") else (get_tree().root.find_child("UIShadowGenerator", true, false) if is_inside_tree() else null)

var tween: Tween

@export var polygon_color_key: String = "bg"
@export var font_color_key: String = "text"

func _ready() -> void:
	resized.connect(_on_resized)
	_update_polygon_size()
	
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)
	mouse_entered.connect(_on_mouse_entered)
	button_down.connect(_on_button_down)
	
	if shadow_generator and is_instance_valid(polygon):
		shadow = shadow_generator.generate_shadow(self, polygon)
		
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if global_node.has_signal("theme_color_changed"):
			global_node.theme_color_changed.connect(_on_theme_color_changed)
		if global_node.has_signal("style_changed"):
			global_node.style_changed.connect(_update_style)
		if "current_style" in global_node:
			_update_style(global_node.current_style)
		if "current_theme_colors" in global_node and not global_node.current_theme_colors.is_empty():
			_update_theme_colors(global_node.current_theme_colors)

func _update_style(style: String) -> void:
	if style == "paper":
		if is_instance_valid(polygon):
			polygon.material = preload("res://Assets/Textures/Paper/mat_paper_portal.tres")
		material = preload("res://Assets/Textures/Paper/mat_paper_text.tres")
		add_theme_font_override("font", preload("res://Fonts/Sniglet-ExtraBold.ttf"))
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	else:
		if is_instance_valid(polygon):
			polygon.material = null
		material = null
		add_theme_font_override("font", preload("res://Fonts/slkscr.ttf"))
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _on_theme_color_changed(color_key: String, color: Color) -> void:
	if color_key == polygon_color_key and is_instance_valid(polygon):
		polygon.color = color
	elif color_key == font_color_key:
		_set_font_color(color)

func _update_theme_colors(colors: Dictionary) -> void:
	if colors.has(polygon_color_key) and is_instance_valid(polygon):
		polygon.color = colors[polygon_color_key]
	if colors.has(font_color_key):
		_set_font_color(colors[font_color_key])

func _set_font_color(color: Color) -> void:
	add_theme_color_override("font_color", color)
	add_theme_color_override("font_hover_color", color)
	add_theme_color_override("font_focus_color", color)
	add_theme_color_override("font_pressed_color", color)

func _on_mouse_entered() -> void:
	grab_focus()

@export var enable_slide: bool = false

func _on_focus_entered() -> void:
	if enable_slide:
		animate_state(shift_offset)
	play_select_sound()

func _on_focus_exited() -> void:
	if enable_slide:
		animate_state(Vector2.ZERO)

func _on_button_down() -> void:
	play_press_sound()
	action_triggered.emit()

func play_select_sound() -> void:
	var audio_stream = load("res://Assets/Sounds/dash.wav")
	if not audio_stream:
		return
	var sound = AudioStreamPlayer.new()
	sound.stream = audio_stream
	sound.bus = &"Master"
	sound.volume_db = -10.0
	sound.pitch_scale = randf_range(2.8, 3.2)
	sound.process_mode = Node.PROCESS_MODE_ALWAYS
	
	var parent_node = get_tree().current_scene
	if not is_instance_valid(parent_node):
		parent_node = get_tree().root
	parent_node.add_child(sound)
	sound.play()
	
	var tw = sound.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(sound, "pitch_scale", randf_range(3.3, 3.6), 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	sound.finished.connect(sound.queue_free)

func play_press_sound() -> void:
	var audio_stream = load("res://Assets/Sounds/dash.wav")
	if not audio_stream:
		return
	var sound = AudioStreamPlayer.new()
	sound.stream = audio_stream
	sound.bus = &"Master"
	sound.volume_db = -4.0
	sound.pitch_scale = randf_range(2.0, 2.2)
	sound.process_mode = Node.PROCESS_MODE_ALWAYS
	
	get_tree().root.add_child(sound)
	sound.play()
	
	var tw = sound.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(sound, "pitch_scale", randf_range(1.6, 1.8), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	sound.finished.connect(sound.queue_free)

func animate_state(target_offset):
	if tween and tween.is_running():
		tween.kill()
		
	tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "offset_transform_position", target_offset, anim_duration)

func _on_resized() -> void:
	_update_polygon_size()

func _update_polygon_size() -> void:
	if has_node("Polygon") and is_instance_valid(polygon):
		var hw = maxf(size.x, custom_minimum_size.x) * 0.5
		var hh = maxf(size.y, custom_minimum_size.y) * 0.5
		polygon.position = size * 0.5
		polygon.polygon = PackedVector2Array([Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh)])
		if shadow and is_instance_valid(shadow):
			shadow.polygon = polygon.polygon
			shadow.position = polygon.position + Vector2(2, 2)
