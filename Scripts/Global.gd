extends Node

#region ThemesManagement
var current_theme_idx: int = 0
var current_shape_index: int = 0
signal theme_color_changed(color_key: String, color: Color)
var start_pos: Vector2 = Vector2.ZERO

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
	var canvas = CanvasLayer.new()
	canvas.layer = 128 
	
	var rect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	
	palette_shader = ShaderMaterial.new()
	palette_shader.shader = load("res://Shaders/palette_swap.gdshader")
	rect.material = palette_shader
	
	canvas.add_child(rect)
	add_child(canvas)
	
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
	if final_theme["bg"].get_luminance() < final_theme["subAlt"].get_luminance():
		var temp = final_theme["bg"]
		final_theme["bg"] = final_theme["subAlt"]
		final_theme["subAlt"] = temp

	for key in final_theme.keys():
		if key != "name" and typeof(final_theme[key]) == TYPE_COLOR:
			palette_shader.set_shader_parameter("new_" + key, final_theme[key])
			current_theme_colors[key] = final_theme[key]
			
	current_mouse_color = get_contrasting_cursor_color(final_theme)
	if mouse_instance and mouse_instance.has_method("set_cursor_color"):
		mouse_instance.set_cursor_color(current_mouse_color)

func cycle_theme() -> void:
	current_theme_idx = (current_theme_idx + 1) % themes.size()
	apply_theme(themes[current_theme_idx])

func pick_random_theme() -> void:
	if themes.size() <= 1:
		return
	var next_idx = randi() % themes.size()
	while next_idx == current_theme_idx:
		next_idx = randi() % themes.size()
	current_theme_idx = next_idx
	apply_theme(themes[current_theme_idx])

func get_contrasting_cursor_color(theme: Dictionary) -> Color:
	var brightest = Color.BLACK
	var darkest = Color.WHITE
	var max_lum = -1.0
	var min_lum = 2.0
	
	for key in theme.keys():
		if key != "name" and typeof(theme[key]) == TYPE_COLOR:
			var lum = theme[key].get_luminance()
			if lum > max_lum:
				max_lum = lum
				brightest = theme[key]
			if lum < min_lum:
				min_lum = lum
				darkest = theme[key]
				
	# If background is bright use darkest color. if not use the brightest.
	if theme["bg"].get_luminance() > 0.5:
		return darkest
	else:
		return brightest

func apply_theme(theme: Dictionary) -> void:
	var final_theme = theme.duplicate()
	
	if final_theme["bg"].get_luminance() < final_theme["subAlt"].get_luminance():
		var temp = final_theme["bg"]
		final_theme["bg"] = final_theme["subAlt"]
		final_theme["subAlt"] = temp

	var target_mouse_color = get_contrasting_cursor_color(final_theme)
	
	if color_tween and color_tween.is_running():
		color_tween.kill()
		
	color_tween = create_tween()
	color_tween.set_parallel(true)
	color_tween.set_trans(Tween.TRANS_CUBIC)
	color_tween.set_ease(Tween.EASE_IN_OUT)

	for key in final_theme.keys():
		if key != "name" and typeof(final_theme[key]) == TYPE_COLOR:
			color_tween.tween_method(
				func(c: Color):
					current_theme_colors[key] = c
					palette_shader.set_shader_parameter("new_" + key, c)
					theme_color_changed.emit(key, c)
					for tm in shadow_tilemaps:
						if is_instance_valid(tm):
							tm.set_shader_parameter("new_" + key, c)
							if tm.has_method("set_lava_colors"):
								tm.set_lava_colors([
									current_theme_colors.get("error", Color.RED),
									current_theme_colors.get("errorExtra", Color.RED),
									current_theme_colors.get("colorfulError", Color.RED),
									current_theme_colors.get("colorfulErrorExtra", Color.RED),
									current_theme_colors.get("main", Color.RED)
								]),
				current_theme_colors[key],
				final_theme[key],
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
		
	if tm.has_method("set_lava_colors"):
		tm.set_lava_colors([
			current_theme_colors.get("error", Color.RED),
			current_theme_colors.get("errorExtra", Color.RED),
			current_theme_colors.get("colorfulError", Color.RED),
			current_theme_colors.get("colorfulErrorExtra", Color.RED),
			current_theme_colors.get("main", Color.RED)
		])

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
	print(death_markers)
#endregion
