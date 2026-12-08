extends CanvasLayer

@onready var content: Control = $Content
@onready var bg: ColorRect = $Content/Background
@onready var paper_bg: TextureRect = $Content/PaperBg
@onready var title_shadow: Label = $Content/TitleShadow
@onready var title_label: Label = $Content/TitleLabel

var is_skipping: bool = false
var audio_stream: AudioStream = preload("res://Assets/Sounds/dash.wav")
var shape_hatch_mat: ShaderMaterial = null
var shadow_hatch_mat: ShaderMaterial = null
var orig_shadow_polygons: Dictionary = {}
var clipped_shadow_polygons: Dictionary = {}

func _get_shape_node(s_name: String) -> Polygon2D:
	return content.find_child(s_name, true, false) as Polygon2D

func _get_shadow_node(s_name: String) -> Polygon2D:
	return content.find_child(s_name + "Shadow", true, false) as Polygon2D

func _get_or_create_shape_hatch_mat() -> ShaderMaterial:
	if shape_hatch_mat == null:
		shape_hatch_mat = ShaderMaterial.new()
		shape_hatch_mat.shader = preload("res://Shaders/hatch_pattern.gdshader")
		shape_hatch_mat.set_shader_parameter("stripe_interval", 2)
		shape_hatch_mat.set_shader_parameter("transparent_bg", true)
		shape_hatch_mat.set_shader_parameter("direction", 1)
	return shape_hatch_mat

func _get_or_create_shadow_hatch_mat() -> ShaderMaterial:
	if shadow_hatch_mat == null:
		shadow_hatch_mat = ShaderMaterial.new()
		shadow_hatch_mat.shader = preload("res://Shaders/hatch_pattern.gdshader")
		shadow_hatch_mat.set_shader_parameter("stripe_interval", 2)
		shadow_hatch_mat.set_shader_parameter("transparent_bg", true)
		shadow_hatch_mat.set_shader_parameter("direction", 2)
	return shadow_hatch_mat

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	if Global.has_seen_intro:
		get_tree().change_scene_to_file("res://Scenes/UI/Menu.tscn")
		return

	Global.has_seen_intro = true
	_setup_visuals()
	_animate_intro()

func _setup_visuals() -> void:
	var global = get_node_or_null("/root/Global")
	var is_hatch = is_instance_valid(global) and global.has_method("is_hatch_theme") and global.is_hatch_theme()
	var is_paper = is_instance_valid(global) and ("current_style" in global) and global.current_style == "paper"

	if is_instance_valid(global) and global.current_theme_colors.has("bg"):
		bg.color = global.current_theme_colors["bg"]
	else:
		bg.color = Color(0.15294118, 0.15686275, 0.13333334, 1.0)

	if is_paper and is_instance_valid(paper_bg):
		paper_bg.visible = true
		paper_bg.texture = preload("res://Assets/Textures/Paper/paper_crumpled_graph.jpg")
	elif is_instance_valid(paper_bg):
		paper_bg.visible = false

	var shape_colors = {
		"Square": "main",
		"Circle": "caret",
		"Triangle": "error",
		"Star": "sub"
	}
	var default_colors = {
		"Square": Color(0.6509804, 0.8862745, 0.18039216, 1.0),
		"Circle": Color(0.4, 0.8509804, 0.9372549, 1.0),
		"Triangle": Color(0.9764706, 0.14901961, 0.44705883, 1.0),
		"Star": Color(0.9019608, 0.85882354, 0.45490196, 1.0)
	}

	var shape_names = ["Square", "Circle", "Triangle", "Star"]
	for s_name in shape_names:
		var shape_node = _get_shape_node(s_name)
		var shadow_node = _get_shadow_node(s_name)
		if not is_instance_valid(shape_node) or not is_instance_valid(shadow_node):
			continue

		var color_key = shape_colors.get(s_name, "main")
		if is_instance_valid(global) and global.current_theme_colors.has(color_key):
			shape_node.color = global.current_theme_colors[color_key]
		else:
			shape_node.color = default_colors.get(s_name, Color.WHITE)

		orig_shadow_polygons[s_name] = shadow_node.polygon.duplicate()

		var shape_in_shadow = PackedVector2Array()
		for pt in shape_node.polygon:
			shape_in_shadow.append(shadow_node.to_local(shape_node.to_global(pt)))
		var bands = Geometry2D.clip_polygons(shadow_node.polygon, shape_in_shadow)
		clipped_shadow_polygons[s_name] = bands

		if is_hatch:
			shape_node.material = _get_or_create_shape_hatch_mat()
			shadow_node.material = _get_or_create_shadow_hatch_mat()
			shadow_node.color = Color.BLACK
			shadow_node.modulate = Color(0, 0, 0, 1.0)
		elif is_paper:
			shape_node.material = preload("res://Assets/Textures/Paper/mat_paper_player.tres")
			shadow_node.material = null
			shadow_node.color = Color.BLACK
			shadow_node.modulate = Color(0, 0, 0, 0.35)
		else:
			shape_node.material = null
			shadow_node.material = null
			shadow_node.color = Color.BLACK
			shadow_node.modulate = Color(0, 0, 0, 0.35)

	if is_paper:
		title_label.material = preload("res://Assets/Textures/Paper/mat_paper_text.tres")
		title_label.texture_filter = Control.TEXTURE_FILTER_LINEAR
		title_label.add_theme_font_override("font", preload("res://Fonts/FirstTimeWriting.ttf"))
		title_label.add_theme_font_size_override("font_size", 9)
		title_label.add_theme_constant_override("outline_size", 2)
		var text_col = Color(0.0471, 0.051, 0.0667, 1.0)
		var outline_col = Color(0.95, 0.95, 0.92, 0.9)
		if is_instance_valid(global) and not global.current_theme_colors.is_empty():
			var caret_color: Color = global.current_theme_colors.get("caret", Color.WHITE)
			var bg_color: Color = global.current_theme_colors.get("bg", Color(0.12, 0.12, 0.14))
			var t_color: Color = global.current_theme_colors.get("text", Color.WHITE)
			if caret_color.get_luminance() > 0.45:
				text_col = bg_color
				outline_col = Color(0.95, 0.95, 0.92, 0.9)
			else:
				text_col = t_color
				outline_col = Color(0.1, 0.1, 0.12, 0.9)
		title_label.add_theme_color_override("font_color", text_col)
		title_label.add_theme_color_override("font_outline_color", outline_col)

		title_shadow.material = preload("res://Assets/Textures/Paper/mat_paper_text.tres")
		title_shadow.texture_filter = Control.TEXTURE_FILTER_LINEAR
		title_shadow.add_theme_font_override("font", preload("res://Fonts/FirstTimeWriting.ttf"))
		title_shadow.add_theme_font_size_override("font_size", 9)
		title_shadow.remove_theme_constant_override("outline_size")
		title_shadow.remove_theme_color_override("font_outline_color")
		title_shadow.add_theme_color_override("font_color", Color.BLACK)
		title_shadow.modulate = Color(0, 0, 0, 0.25)
	else:
		title_label.material = null
		title_label.texture_filter = Control.TEXTURE_FILTER_NEAREST
		title_label.add_theme_font_override("font", preload("res://Fonts/Awesome 9.ttf"))
		title_label.add_theme_font_size_override("font_size", 16)
		title_label.remove_theme_constant_override("outline_size")
		title_label.remove_theme_color_override("font_outline_color")
		var text_col = Color(0.8862745, 0.8862745, 0.8627451, 1.0)
		if is_instance_valid(global) and global.current_theme_colors.has("text"):
			text_col = global.current_theme_colors["text"]
		title_label.add_theme_color_override("font_color", text_col)

		title_shadow.texture_filter = Control.TEXTURE_FILTER_NEAREST
		title_shadow.add_theme_font_override("font", preload("res://Fonts/Awesome 9.ttf"))
		title_shadow.add_theme_font_size_override("font_size", 16)
		title_shadow.remove_theme_constant_override("outline_size")
		title_shadow.remove_theme_color_override("font_outline_color")
		title_shadow.add_theme_color_override("font_color", Color.BLACK)
		if is_hatch:
			title_shadow.material = _get_or_create_shadow_hatch_mat()
			title_shadow.modulate = Color(0, 0, 0, 1.0)
		else:
			title_shadow.material = null
			title_shadow.modulate = Color(0, 0, 0, 0.35)

func _apply_clipped_shadow(s_name: String) -> void:
	var shadow_node = _get_shadow_node(s_name)
	if not is_instance_valid(shadow_node):
		return
	var bands: Array = clipped_shadow_polygons.get(s_name, [])
	if bands.is_empty():
		shadow_node.visible = false
		return
	shadow_node.visible = true
	shadow_node.polygon = bands[0]
	for c in shadow_node.get_children():
		if c is Polygon2D:
			shadow_node.remove_child(c)
			c.queue_free()
	for idx in range(1, bands.size()):
		var extra = Polygon2D.new()
		extra.polygon = bands[idx]
		extra.color = shadow_node.color
		extra.material = shadow_node.material
		shadow_node.add_child(extra)

func _unhandled_input(event: InputEvent) -> void:
	if is_skipping:
		return
	if (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventJoypadButton and event.pressed):
		_skip_to_game()
		get_viewport().set_input_as_handled()

func _play_pop_sound(pitch: float) -> void:
	if not audio_stream:
		return
	var snd = AudioStreamPlayer.new()
	snd.stream = audio_stream
	snd.pitch_scale = pitch
	snd.volume_db = -16.0
	add_child(snd)
	snd.play()
	snd.finished.connect(snd.queue_free)

func _animate_intro() -> void:
	var shape_names = ["Square", "Circle", "Triangle", "Star"]
	var pitches = [1.65, 1.95, 2.25, 2.55]

	var global = get_node_or_null("/root/Global")
	var is_hatch = is_instance_valid(global) and global.has_method("is_hatch_theme") and global.is_hatch_theme()
	var is_paper = is_instance_valid(global) and ("current_style" in global) and global.current_style == "paper"
	var target_shadow_alpha = 1.0 if is_hatch else 0.35

	# Cache the layout authored in the scene. The script only applies temporary
	# animation offsets; it does not choose final positions for the shapes.
	var shape_rest_transforms: Dictionary = {}
	var shadow_rest_scales: Dictionary = {}

	for s_name in shape_names:
		var shape_node = _get_shape_node(s_name)
		var shadow_node = _get_shadow_node(s_name)

		if is_instance_valid(shape_node):
			shape_rest_transforms[s_name] = {
				"position": shape_node.position,
				"scale": shape_node.scale
			}
			shape_node.position += Vector2(0.0, -30.0)
			shape_node.scale = shape_node.scale * Vector2(0.3, 1.8)

		if is_instance_valid(shadow_node):
			shadow_rest_scales[s_name] = shadow_node.scale
			shadow_node.scale = shadow_node.scale * Vector2(0.55, 0.55)
			shadow_node.modulate.a = 0.0
			if orig_shadow_polygons.has(s_name):
				shadow_node.polygon = orig_shadow_polygons[s_name].duplicate()

	# Keep the labels exactly where the scene/layout puts them; animate opacity only.
	title_label.modulate.a = 0.0
	title_shadow.modulate.a = 0.0

	var main_tw = create_tween().set_parallel(false)

	for i in range(shape_names.size()):
		var s_name = shape_names[i]
		var p = pitches[i]
		var shape_node = _get_shape_node(s_name)
		var shadow_node = _get_shadow_node(s_name)

		var drop_tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

		if is_instance_valid(shape_node) and shape_rest_transforms.has(s_name):
			var rest: Dictionary = shape_rest_transforms[s_name]
			drop_tw.tween_property(shape_node, "position", rest["position"], 0.32)
			drop_tw.tween_property(shape_node, "scale", rest["scale"], 0.32)

		if is_instance_valid(shadow_node) and shadow_rest_scales.has(s_name):
			drop_tw.tween_property(shadow_node, "scale", shadow_rest_scales[s_name], 0.32)
			drop_tw.tween_property(shadow_node, "modulate:a", target_shadow_alpha, 0.22)

		drop_tw.tween_callback(func():
			_play_pop_sound(p)
			if is_hatch:
				_apply_clipped_shadow(s_name)
		).set_delay(0.20)

		drop_tw.finished.connect(func():
			if is_hatch:
				_apply_clipped_shadow(s_name)
		)

		main_tw.tween_interval(0.09)

	main_tw.tween_interval(0.12)

	var target_title_shadow_alpha = 1.0 if is_hatch else (0.25 if is_paper else 0.35)
	var title_tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	title_tw.tween_property(title_label, "modulate:a", 1.0, 0.35)
	title_tw.tween_property(title_shadow, "modulate:a", target_title_shadow_alpha, 0.35)
	await title_tw.finished

	await get_tree().create_timer(0.70).timeout
	if not is_skipping:
		_load_game(false)

func _skip_to_game() -> void:
	if is_skipping:
		return
	is_skipping = true
	_load_game(true)

func _load_game(instant: bool = false) -> void:
	if not is_instance_valid(self) or not is_inside_tree():
		return
	
	match Global.last_game_mode:
		"none":
			_change_scene("res://Scenes/UI/Menu.tscn", instant)
		"levels":
			_change_scene(Global.last_played_level_path, instant)
		"infinite":
			_change_scene("res://Scenes/Levels/InfiniteMode.tscn", instant)

func _change_scene(scene, instant):
	if Global.has_method("change_scene_smooth"):
		Global.change_scene_smooth(scene, 0.25 if instant else 0.45, true, true)
	else:
		get_tree().change_scene_to_file(scene)
