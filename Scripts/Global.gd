extends Node

var current_theme_idx: int = 0
const SAVE_PATH: String = "user://settings.cfg"

var current_style: String = "pixel"
signal style_changed(new_style: String)

var current_shape_index: int = 0:
	set(val):
		current_shape_index = val
		save_shape()

func save_shape() -> void:
	var config = ConfigFile.new()
	config.load(SAVE_PATH)
	config.set_value("player", "shape_index", current_shape_index)
	config.save(SAVE_PATH)

func load_shape() -> void:
	var config = ConfigFile.new()
	var err = config.load(SAVE_PATH)
	if err == OK:
		current_shape_index = config.get_value("player", "shape_index", 0)

func save_style() -> void:
	var config = ConfigFile.new()
	config.load(SAVE_PATH)
	config.set_value("display", "style", current_style)
	config.save(SAVE_PATH)

func load_style() -> void:
	var config = ConfigFile.new()
	var err = config.load(SAVE_PATH)
	if err == OK:
		current_style = config.get_value("display", "style", "pixel")

func toggle_style() -> String:
	if current_style == "pixel":
		set_style("paper")
	else:
		set_style("pixel")
	return current_style

func set_style(new_style: String) -> void:
	current_style = new_style
	save_style()
	_apply_style(current_style)
	style_changed.emit(current_style)

func _apply_style(style_name: String) -> void:
	var root = get_tree().root
	if style_name == "paper":
		if is_instance_valid(palette_canvas):
			palette_canvas.visible = false
		if is_instance_valid(root):
			root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		RenderingServer.set_default_clear_color(Color(0.92156863, 0.9098039, 0.8784314, 1))
	else:
		if is_instance_valid(palette_canvas):
			palette_canvas.visible = true
		if is_instance_valid(root):
			root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		RenderingServer.set_default_clear_color(Color(0.15294118, 0.15686275, 0.13333334, 1))

signal theme_color_changed(color_key: String, color: Color)
var saved_level_path: String = "res://Scenes/Levels/Test.tscn"
var start_pos: Vector2 = Vector2.ZERO

var palette_canvas: CanvasLayer
var palette_shader: ShaderMaterial

const BASE_REFERENCE_COLORS = {
	"bg": Color("#272822"),
	"main": Color("#a6e22e"),
	"caret": Color("#66d9ef"),
	"sub": Color("#e6db74"), 
	"subAlt": Color("#1f201b"),
	"text": Color("#e2e2dc"),
	"error": Color("#f92672"),
	"errorExtra": Color("#fd971f"),
	"colorfulError": Color("#f92672"),
	"colorfulErrorExtra": Color("#fd971f")
}

var themes = [
	#{
		#"name": "monokai",
		#"bg": Color("23241eff"),
		#"main": Color("c0ff42ff"),
		#"caret": Color("fa327bff"),
		#"sub": Color("fff280ff"), 
		#"subAlt": Color("#1f201b"),
		#"text": Color("#e2e2dc"),
		#"error": Color("fa2573ff"),
		#"errorExtra": Color("fff280ff"),
		#"colorfulError": Color("#f92672"),
		#"colorfulErrorExtra": Color("#f92672")
	#},
	{
		"name": "8008",
		"bg": Color("282e38ff"),
		"main": Color("ff78a0ff"),
		"caret": Color("f65885ff"),
		"sub": Color("#939eae"),
		"subAlt": Color("3e4042ff"),
		"text": Color("#e9ecf0"),
		"error": Color("f7007cff"),
		"errorExtra": Color("fdb9bbff"),
		"colorfulError": Color("#c5da33"),
		"colorfulErrorExtra": Color("#849224")
	},
	{
		"name": "arch",
		"bg": Color("#0c0d11"),
		"main": Color("#7ebab5"),
		"caret": Color("#7ebab5"),
		"sub": Color("#454864"),
		"subAlt": Color("#171a25"),
		"text": Color("#f6f5f5"),
		"error": Color("#ff4754"),
		"errorExtra": Color("#b02a33"),
		"colorfulError": Color("#ff4754"),
		"colorfulErrorExtra": Color("#b02a33")
	},
	{
		"name": "anti_hero",
		"bg": Color("#00002e"),
		"main": Color("#ffadad"),
		"caret": Color("#ffffff"),
		"sub": Color("#ff3d8b"),
		"subAlt": Color("#060548"),
		"text": Color("#f1deef"),
		"error": Color("#8fecff"),
		"errorExtra": Color("#558cab"),
		"colorfulError": Color("#8fecff"),
		"colorfulErrorExtra": Color("#558cab")
	},
	{
		"name": "bingsu",
		"bg": Color("#b8a7aa"),
		"main": Color("785965ff"),
		"caret": Color("#ebe6ea"),
		"sub": Color("#48373d"),
		"subAlt": Color("#ab989e"),
		"text": Color("#ebe6ea"),
		"error": Color("#921341"),
		"errorExtra": Color("#640b2c"),
		"colorfulError": Color("#921341"),
		"colorfulErrorExtra": Color("#640b2c")
	},
	{
		"name": "camping",
		"bg": Color("#faf1e4"),
		"main": Color("#618c56"),
		"caret": Color("#618c56"),
		"sub": Color("#c2b8aa"),
		"subAlt": Color("#e7dccb"),
		"text": Color("#3c403b"),
		"error": Color("#ad4f4e"),
		"errorExtra": Color("#7e3a39"),
		"colorfulError": Color("#ad4f4e"),
		"colorfulErrorExtra": Color("#7e3a39")
	},
	{
		"name": "chaos_theory",
		"bg": Color("#141221"),
		"main": Color("#fd77d7"),
		"caret": Color("#dde5ed"),
		"sub": Color("#676e8a"),
		"subAlt": Color("#1e1d2f"),
		"text": Color("#dde5ed"),
		"error": Color("#fd77d7"),
		"errorExtra": Color("#b03c47"),
		"colorfulError": Color("#ff5869"),
		"colorfulErrorExtra": Color("#b03c47")
	},
	{
		"name": "ez_mode",
		"bg": Color("#0068c6"),
		"main": Color("#fa62d5"),
		"caret": Color("#fa62d5"),
		"sub": Color("#138bf7"),
		"subAlt": Color("#005bac"),
		"text": Color("#ffffff"),
		"error": Color("#fa62d5"),
		"errorExtra": Color("#4ddb47"),
		"colorfulError": Color("#4ddb47"),
		"colorfulErrorExtra": Color("#4ddb47")
	},
	{
		"name": "terra",
		"bg": Color("#0c100e"),
		"main": Color("#89c559"),
		"caret": Color("#89c559"),
		"sub": Color("#436029"),
		"subAlt": Color("#0f1d18"),
		"text": Color("#f0edd1"),
		"error": Color("#d3ca78"),
		"errorExtra": Color("#89844d"),
		"colorfulError": Color("#d3ca78"),
		"colorfulErrorExtra": Color("#89844d")
	},
	{
		"name": "rgb",
		"bg": Color("#111111"),
		"main": Color("#eeeeee"),
		"caret": Color("#eeeeee"),
		"sub": Color("#444444"),
		"subAlt": Color("#1a1a1a"),
		"text": Color("#eeeeee"),
		"error": Color("#eeeeee"),
		"errorExtra": Color("#b3b3b3"),
		"colorfulError": Color("#eeeeee"),
		"colorfulErrorExtra": Color("#b3b3b3")
	}
]

var mouse_instance: Node
var current_theme_colors = {}
var current_mouse_color = Color.WHITE
var color_tween: Tween


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_shape()
	load_style()
	palette_canvas = CanvasLayer.new()
	palette_canvas.layer = 128 
	
	var rect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	
	palette_shader = ShaderMaterial.new()
	palette_shader.shader = load("res://Shaders/palette_swap.gdshader")
	rect.material = palette_shader
	
	palette_canvas.add_child(rect)
	add_child(palette_canvas)
	_apply_style(current_style)
	
	# Spawn mouse
	var mouse_scene = load("res://Scenes/UI/mouse.tscn")
	if mouse_scene:
		mouse_instance = mouse_scene.instantiate()
		add_child(mouse_instance)
	
	# Set base reference colors into the shader so it detect pixels
	for key in BASE_REFERENCE_COLORS.keys():
		palette_shader.set_shader_parameter("base_" + key, BASE_REFERENCE_COLORS[key])
		# Initialize current colors to the base for now
		current_theme_colors[key] = BASE_REFERENCE_COLORS[key]
		
	# apply a random theme on launch
	randomize()
	current_theme_idx = randi() % themes.size()
	var final_theme = themes[current_theme_idx].duplicate()

	for key in final_theme.keys():
		if key != "name" and typeof(final_theme[key]) == TYPE_COLOR:
			palette_shader.set_shader_parameter("new_" + key, final_theme[key])
			current_theme_colors[key] = final_theme[key]
			
	current_mouse_color = get_contrasting_cursor_color(final_theme)
	if mouse_instance and mouse_instance.has_method("set_cursor_color"):
		mouse_instance.set_cursor_color(current_mouse_color)

var theme_locked: bool = false
signal theme_lock_changed(is_locked: bool)

func cycle_theme() -> void:
	current_theme_idx = (current_theme_idx + 1) % themes.size()
	apply_theme(themes[current_theme_idx])

func pick_random_theme() -> void:
	if theme_locked:
		return
	if themes.size() <= 1:
		return
	var next_idx = randi() % themes.size()
	while next_idx == current_theme_idx:
		next_idx = randi() % themes.size()
	current_theme_idx = next_idx
	apply_theme(themes[current_theme_idx])

func toggle_theme_lock() -> bool:
	theme_locked = !theme_locked
	theme_lock_changed.emit(theme_locked)
	return theme_locked

func get_contrasting_cursor_color(theme: Dictionary) -> Color:
	var bg_color = theme.get("bg", Color.BLACK)
	if bg_color.get_luminance() < 0.5:
		return Color.WHITE
	else:
		return Color.BLACK

func apply_theme(theme: Dictionary) -> void:
	var final_theme = theme.duplicate()

	var target_mouse_color = get_contrasting_cursor_color(final_theme)
	
	if color_tween and color_tween.is_running():
		color_tween.kill()
		
	color_tween = create_tween()
	color_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	color_tween.set_parallel(true)
	color_tween.set_trans(Tween.TRANS_CUBIC)
	color_tween.set_ease(Tween.EASE_IN_OUT)

	shadow_tilemaps = shadow_tilemaps.filter(func(tm): return is_instance_valid(tm))

	for key in final_theme.keys():
		if key != "name" and typeof(final_theme[key]) == TYPE_COLOR:
			var color_key = key
			color_tween.tween_method(
				func(c: Color):
					current_theme_colors[color_key] = c
					palette_shader.set_shader_parameter("new_" + color_key, c)
					for tm in shadow_tilemaps:
						if is_instance_valid(tm):
							tm.set_shader_parameter("new_" + color_key, c)
					theme_color_changed.emit(color_key, c),
				current_theme_colors[color_key],
				final_theme[color_key],
				1.5
			)
			
	if mouse_instance and mouse_instance.has_method("set_cursor_color"):
		color_tween.tween_method(
			func(c: Color):
				current_mouse_color = c
				mouse_instance.set_cursor_color(c),
			current_mouse_color,
			target_mouse_color,
			1.5
		)

var shadow_tilemaps: Array = []

func register_shadow_tilemap(tm) -> void:
	if not shadow_tilemaps.has(tm):
		shadow_tilemaps.append(tm)
		
	for key in BASE_REFERENCE_COLORS.keys():
		tm.set_shader_parameter("base_" + key, BASE_REFERENCE_COLORS[key])
		tm.set_shader_parameter("new_" + key, current_theme_colors[key])

#endregion

#region DeathManagement
var death_markers: Dictionary = {}
var level_path: String = ""

func register_death(position: Vector2) -> void:
	if level_path.is_empty():
		return
		
	if not death_markers.has(level_path):
		death_markers[level_path] = []
	
	death_markers[level_path].append(position)
#endregion

#region SceneTransitions
var is_scene_transitioning: bool = false

func change_scene_smooth(target_path: String, duration: float = 0.55) -> void:
	if is_scene_transitioning:
		return
	is_scene_transitioning = true
	
	ResourceLoader.load_threaded_request(target_path)
	
	var canvas = CanvasLayer.new()
	canvas.layer = 210
	canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	
	var rect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.color = current_theme_colors.get("bg", Color.BLACK)
	rect.modulate.a = 0.0
	rect.process_mode = Node.PROCESS_MODE_ALWAYS
	
	canvas.add_child(rect)
	add_child(canvas)
	
	var fade_in = create_tween()
	fade_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_in.tween_property(rect, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await fade_in.finished
	
	while ResourceLoader.load_threaded_get_status(target_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
		
	get_tree().paused = false
	var packed_scene = ResourceLoader.load_threaded_get(target_path)
	if packed_scene is PackedScene:
		get_tree().change_scene_to_packed(packed_scene)
	else:
		get_tree().change_scene_to_file(target_path)
		
	await get_tree().process_frame
	
	rect.color = current_theme_colors.get("bg", Color.BLACK)
	
	var fade_out = create_tween()
	fade_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_out.tween_property(rect, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await fade_out.finished
	
	canvas.queue_free()
	is_scene_transitioning = false

func reload_scene_smooth(duration: float = 0.55) -> void:
	if is_scene_transitioning:
		return
	is_scene_transitioning = true
	
	var canvas = CanvasLayer.new()
	canvas.layer = 210
	canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	
	var rect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.color = current_theme_colors.get("bg", Color.BLACK)
	rect.modulate.a = 0.0
	rect.process_mode = Node.PROCESS_MODE_ALWAYS
	
	canvas.add_child(rect)
	add_child(canvas)
	
	var fade_in = create_tween()
	fade_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_in.tween_property(rect, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await fade_in.finished
	
	get_tree().paused = false
	get_tree().reload_current_scene()
	
	await get_tree().process_frame
	
	rect.color = current_theme_colors.get("bg", Color.BLACK)
	
	var fade_out = create_tween()
	fade_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_out.tween_property(rect, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await fade_out.finished
	
	canvas.queue_free()
	is_scene_transitioning = false

func play_level_start_transition(duration: float = 0.35) -> void:
	if is_scene_transitioning:
		return
	is_scene_transitioning = true
	
	var canvas = CanvasLayer.new()
	canvas.layer = 210
	canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	
	var rect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.color = current_theme_colors.get("bg", Color.BLACK)
	rect.modulate.a = 1.0
	rect.process_mode = Node.PROCESS_MODE_ALWAYS
	
	canvas.add_child(rect)
	add_child(canvas)
	
	await get_tree().process_frame
	
	var fade_out = create_tween()
	fade_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_out.tween_property(rect, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await fade_out.finished
	
	canvas.queue_free()
	is_scene_transitioning = false
#endregion
