extends Node

var current_theme_idx: int = 0
const SAVE_PATH: String = "user://settings.cfg"

var has_seen_intro: bool = false

var current_style: String = "default"
signal style_changed(new_style: String)

var pixelated: bool = true
signal pixelated_changed(is_pixelated: bool)

var current_shape_index: int = 0:
	set(val):
		current_shape_index = val
		save_shape()
		
var tutorial_played: bool = false
var last_played_level_path: String = "res://Scenes/Levels/Level1.tscn"

func save_last_played_level() -> void:
	var config = ConfigFile.new()
	config.load(SAVE_PATH)
	config.set_value("level", "last_played", last_played_level_path)
	config.save(SAVE_PATH)

func load_last_played_level() -> void:
	var config = ConfigFile.new()
	var err = config.load(SAVE_PATH)
	if err == OK:
		last_played_level_path = config.get_value("level", "last_played", "res://Scenes/Levels/Level1.tscn")

func save_tutorial() -> void:
	var config = ConfigFile.new()
	config.load(SAVE_PATH)
	config.set_value("tutorial", "tutorial_played", tutorial_played)
	config.save(SAVE_PATH)

func load_tutorial() -> void:
	var config = ConfigFile.new()
	var err = config.load(SAVE_PATH)
	if err == OK:
		tutorial_played = config.get_value("tutorial", "tutorial_played", false)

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
	config.set_value("display", "pixelated", pixelated)
	config.save(SAVE_PATH)

func load_style() -> void:
	var config = ConfigFile.new()
	var err = config.load(SAVE_PATH)
	if err == OK:
		var st = config.get_value("display", "style", "default")
		if st == "pixel":
			st = "default"
		current_style = st
	pixelated = (current_style == "default" or current_style == "hatched")

func save_theme() -> void:
	var config = ConfigFile.new()
	config.load(SAVE_PATH)
	config.set_value("theme", "theme_idx", current_theme_idx)
	config.save(SAVE_PATH)

func load_theme() -> void:
	var config = ConfigFile.new()
	var err = config.load(SAVE_PATH)
	if err == OK:
		current_theme_idx = config.get_value("theme", "theme_idx", 0)

var dash_trail_enabled: bool = true
signal dash_trail_changed(enabled: bool)

func save_dash_trail() -> void:
	var config = ConfigFile.new()
	config.load(SAVE_PATH)
	config.set_value("customization", "dash_trail", dash_trail_enabled)
	config.save(SAVE_PATH)

func load_dash_trail() -> bool:
	var config = ConfigFile.new()
	var err = config.load(SAVE_PATH)
	if err == OK:
		dash_trail_enabled = config.get_value("customization", "dash_trail", true)
	else:
		dash_trail_enabled = true
	return dash_trail_enabled

func toggle_dash_trail() -> bool:
	dash_trail_enabled = !dash_trail_enabled
	save_dash_trail()
	dash_trail_changed.emit(dash_trail_enabled)
	return dash_trail_enabled

func save_lock() -> void:
	var config = ConfigFile.new()
	config.load(SAVE_PATH)
	config.set_value("customization", "locked", theme_locked)
	config.save(SAVE_PATH)

func load_lock() -> bool:
	var config = ConfigFile.new()
	var err = config.load(SAVE_PATH)
	if err == OK:
		theme_locked = config.get_value("customization", "locked", false)
	else:
		theme_locked = false
	return theme_locked

func record_level_time(level_key: String, time_ms: int) -> void:
	if time_ms <= 0:
		return
	var config = ConfigFile.new()
	config.load(SAVE_PATH)
	var prev = config.get_value("best_times", level_key, 0)
	if prev <= 0 or time_ms < prev:
		config.set_value("best_times", level_key, time_ms)
		config.save(SAVE_PATH)

func get_level_best_time(level_key: String) -> int:
	var config = ConfigFile.new()
	var err = config.load(SAVE_PATH)
	if err == OK:
		return config.get_value("best_times", level_key, 0)
	return 0

func record_level_stars(level_key: String, stars: int) -> void:
	var clamped_stars: int = clampi(stars, 0, 3)
	var config = ConfigFile.new()
	config.load(SAVE_PATH)
	var prev: int = int(config.get_value("best_stars", level_key, 0))
	if clamped_stars > prev:
		config.set_value("best_stars", level_key, clamped_stars)
		config.save(SAVE_PATH)

func get_level_stars(level_key: String) -> int:
	var config = ConfigFile.new()
	var err = config.load(SAVE_PATH)
	if err == OK:
		return int(config.get_value("best_stars", level_key, 0))
	return 0

func get_total_stars() -> int:
	var config = ConfigFile.new()
	var err = config.load(SAVE_PATH)
	if err != OK or not config.has_section("best_stars"):
		return 0
	var total: int = 0
	for key in config.get_section_keys("best_stars"):
		total += int(config.get_value("best_stars", key, 0))
	return total

func record_infinite_score(points: int) -> void:
	if points <= 0:
		return
	var config = ConfigFile.new()
	config.load(SAVE_PATH)
	var prev = int(config.get_value("best_times", "infinite_points", 0))
	if points > prev:
		config.set_value("best_times", "infinite_points", points)
		config.save(SAVE_PATH)

func get_infinite_best_score() -> int:
	var config = ConfigFile.new()
	var err = config.load(SAVE_PATH)
	if err == OK:
		return int(config.get_value("best_times", "infinite_points", 0))
	return 0

var last_level_scene_path: String = ""

func pick_next_shape_for_level(scene_path: String = "") -> void:
	if theme_locked:
		return
	if not scene_path.is_empty() and scene_path == last_level_scene_path:
		return
	last_level_scene_path = scene_path
	current_shape_index = (current_shape_index + 1 + (randi() % 3)) % 4

func get_theme_for_style(theme: Dictionary, _style: String) -> Dictionary:
	var copy = theme.duplicate()
	if _style == "hatched":
		var theme_name = copy.get("name", "")
		if theme_name == "camping":
			copy["bg"] = Color("#171d17")
			copy["subAlt"] = Color("#10150f")
			copy["text"] = Color("#faf1e4")
			copy["sub"] = Color("#6c7d68")
		elif theme_name == "bingsu":
			copy["bg"] = Color("#1a1518")
			copy["subAlt"] = Color("#120d10")
			copy["text"] = Color("#ebe6ea")
			copy["sub"] = Color("#664d56")
		elif copy.has("bg") and copy["bg"].get_luminance() > 0.45:
			var orig_bg: Color = copy["bg"]
			copy["bg"] = Color(orig_bg.r * 0.15, orig_bg.g * 0.15, orig_bg.b * 0.15, 1.0)
			if copy.has("subAlt"):
				var orig_sub: Color = copy["subAlt"]
				copy["subAlt"] = Color(orig_sub.r * 0.1, orig_sub.g * 0.1, orig_sub.b * 0.1, 1.0)
			if copy.has("text") and copy["text"].get_luminance() < 0.5:
				copy["text"] = Color("#f0f0f0")
			if copy.has("main") and copy["main"].get_luminance() < 0.15:
				copy["main"] = copy.get("caret", Color("#f0f0f0")).lightened(0.25)
	elif _style == "paper":
		var theme_name = copy.get("name", "")
		if theme_name == "anti_hero":
			copy["caret"] = Color("#2d3164")
			copy["error"] = Color(0.85, 0.16, 0.16, 1.0)
			copy["colorfulError"] = Color(0.85, 0.16, 0.16, 1.0)
		elif theme_name == "bingsu":
			copy["caret"] = Color("#921341")
		elif theme_name == "rgb":
			copy["caret"] = Color("#353535")
			copy["error"] = Color(0.85, 0.16, 0.16, 1.0)
			copy["errorExtra"] = Color(0.7, 0.12, 0.12, 1.0)
			copy["colorfulError"] = Color(0.85, 0.16, 0.16, 1.0)
			copy["colorfulErrorExtra"] = Color(0.7, 0.12, 0.12, 1.0)
		elif theme_name == "chaos_theory":
			copy["caret"] = Color("#fd77d7")
		elif copy.has("caret") and copy["caret"].get_luminance() > 0.75:
			copy["caret"] = copy.get("sub", Color("#333333")).darkened(0.2)
		if copy.has("error") and (copy["error"].get_luminance() > 0.72 or (copy["error"].s < 0.25 and copy["error"].get_luminance() > 0.55)):
			copy["error"] = Color(0.85, 0.16, 0.16, 1.0)
			if copy.has("colorfulError") and (copy["colorfulError"].get_luminance() > 0.72 or (copy["colorfulError"].s < 0.25 and copy["colorfulError"].get_luminance() > 0.55)):
				copy["colorfulError"] = Color(0.85, 0.16, 0.16, 1.0)
	return copy

var is_style_transitioning: bool = false

func toggle_style() -> String:
	var next_style = "default"
	if current_style == "default":
		next_style = "paper"
	elif current_style == "paper":
		next_style = "hatched"
	else:
		next_style = "default"
	set_style(next_style)
	return current_style

func set_style(new_style: String, smooth: bool = true) -> void:
	if new_style == current_style:
		return
	if is_style_transitioning:
		return
	if not smooth or not is_inside_tree():
		_apply_style_immediate(new_style)
		return

	is_style_transitioning = true
	var canvas = CanvasLayer.new()
	canvas.layer = 250
	canvas.process_mode = Node.PROCESS_MODE_ALWAYS

	var rect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.process_mode = Node.PROCESS_MODE_ALWAYS

	var mat = ShaderMaterial.new()
	mat.shader = preload("res://Shaders/style_transition.gdshader")

	var target_theme = get_theme_for_style(themes[current_theme_idx], new_style)
	var w_col = Color(0.12, 0.12, 0.12, 1.0)
	var e_col = Color.WHITE
	if new_style == "paper":
		w_col = Color(0.92, 0.91, 0.88, 1.0)
		e_col = Color(0.3, 0.3, 0.3, 1.0)
	elif new_style == "hatched":
		w_col = target_theme.get("bg", Color(0.12, 0.12, 0.12, 1.0))
		e_col = target_theme.get("main", Color.WHITE)
	else:
		w_col = target_theme.get("bg", Color(0.15, 0.15, 0.15, 1.0))
		e_col = target_theme.get("caret", Color(0.4, 0.85, 0.94, 1.0))

	mat.set_shader_parameter("wipe_color", w_col)
	mat.set_shader_parameter("edge_color", e_col)
	mat.set_shader_parameter("progress", 0.0)
	rect.material = mat
	canvas.add_child(rect)
	add_child(canvas)

	var swoosh = AudioStreamPlayer.new()
	swoosh.stream = preload("res://Assets/Sounds/dash.wav")
	swoosh.pitch_scale = randf_range(1.3, 1.5)
	swoosh.volume_db = -8.0
	add_child(swoosh)
	swoosh.play()
	swoosh.finished.connect(swoosh.queue_free)

	var tw = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_method(func(val: float): mat.set_shader_parameter("progress", val), 0.0, 0.5, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): _apply_style_immediate(new_style))
	tw.tween_interval(0.02)
	tw.tween_method(func(val: float): mat.set_shader_parameter("progress", val), 0.5, 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished

	canvas.queue_free()
	is_style_transitioning = false

func _apply_style_immediate(new_style: String) -> void:
	current_style = new_style
	pixelated = (current_style == "default" or current_style == "hatched")
	save_style()
	_apply_display_settings()
	if is_instance_valid(palette_shader):
		var do_hatch = is_hatch_theme()
		palette_shader.set_shader_parameter("hatch_theme", do_hatch)
		palette_shader.set_shader_parameter("hatch_lava", do_hatch)
		hatch_theme_changed.emit(do_hatch)
	style_changed.emit(current_style)
	pixelated_changed.emit(pixelated)
	apply_theme(themes[current_theme_idx])

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_3:
			toggle_style()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE:
		toggle_style()

func toggle_pixelated() -> bool:
	pixelated = (current_style == "default" or current_style == "hatched")
	return pixelated

func set_pixelated(val: bool) -> void:
	pixelated = (current_style == "default" or current_style == "hatched")

func _apply_display_settings() -> void:
	pixelated = (current_style == "default" or current_style == "hatched")
	if is_inside_tree():
		var tree = get_tree()
		if is_instance_valid(tree) and is_instance_valid(tree.root):
			if pixelated:
				tree.root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
			else:
				tree.root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	if current_style == "paper":
		if is_instance_valid(palette_canvas):
			palette_canvas.visible = false
		RenderingServer.set_default_clear_color(Color(0.92156863, 0.9098039, 0.8784314, 1))
	elif current_style == "hatched":
		if is_instance_valid(palette_canvas):
			palette_canvas.visible = true
		RenderingServer.set_default_clear_color(Color(0.15294118, 0.15686275, 0.13333334, 1))
	else:
		if is_instance_valid(palette_canvas):
			palette_canvas.visible = true
		RenderingServer.set_default_clear_color(Color(0.15294118, 0.15686275, 0.13333334, 1))

signal theme_color_changed(color_key: String, color: Color)
signal hatch_theme_changed(is_hatch: bool)
var saved_level_path: String = "res://Scenes/Levels/Level1.tscn"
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
		"name": "80s_after_dark",
		"bg": Color("#1b1d36"),
		"main": Color("#fca6d1"),
		"caret": Color("#99d6ea"),
		"sub": Color("#686da8"),
		"subAlt": Color("#141528"),
		"text": Color("#e1e7ec"),
		"error": Color("#fffb85"),
		"errorExtra": Color("#4b3b75"),
		"colorfulError": Color("#fffb85"),
		"colorfulErrorExtra": Color("#4b3b75")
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
		"name": "dino",
		"bg": Color("#1d221f"),
		"main": Color("#40d672"),
		"caret": Color("#ff5f5f"),
		"sub": Color("#7fa893"),
		"subAlt": Color("#262e29"),
		"text": Color("#f0f4f1"),
		"error": Color("#ff5f5f"),
		"errorExtra": Color("#8cd9b3"),
		"colorfulError": Color("#ff5f5f"),
		"colorfulErrorExtra": Color("#8cd9b3")
	},
	{
		"name": "dracula",
		"bg": Color("#282a36"),
		"main": Color("#bd93f9"),
		"caret": Color("#f8f8f2"),
		"sub": Color("#8be9fd"),
		"subAlt": Color("#20222c"),
		"text": Color("#f8f8f2"),
		"error": Color("#ff5555"),
		"errorExtra": Color("#536294"),
		"colorfulError": Color("#ff5555"),
		"colorfulErrorExtra": Color("#536294")
	},
	{
		"name": "earthsong",
		"bg": Color("#292521"),
		"main": Color("#6ab06c"),
		"caret": Color("#f5ae2d"),
		"sub": Color("#28a8c7"),
		"subAlt": Color("#1d1b18"),
		"text": Color("#e6c7a8"),
		"error": Color("#ff645a"),
		"errorExtra": Color("#8c3b3b"),
		"colorfulError": Color("#ff645a"),
		"colorfulErrorExtra": Color("#8c3b3b")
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
		"name": "fleuriste",
		"bg": Color("#c6b294"),
		"main": Color("#38594f"),
		"caret": Color("#f5efe6"),
		"sub": Color("#8a785b"),
		"subAlt": Color("#b4a389"),
		"text": Color("#091914"),
		"error": Color("#b82828"),
		"errorExtra": Color("#592c42"),
		"colorfulError": Color("#b82828"),
		"colorfulErrorExtra": Color("#592c42")
	},
	{
		"name": "hammerhead",
		"bg": Color("#050a18"),
		"main": Color("#4fcdb9"),
		"caret": Color("#7ae8d7"),
		"sub": Color("#3b698f"),
		"subAlt": Color("#0a1928"),
		"text": Color("#e2f1f5"),
		"error": Color("#ff4f58"),
		"errorExtra": Color("#264d6e"),
		"colorfulError": Color("#ff4f58"),
		"colorfulErrorExtra": Color("#264d6e")
	},
	{
		"name": "honey",
		"bg": Color("#3b2504"),
		"main": Color("#fff546"),
		"caret": Color("#fffbe0"),
		"sub": Color("#a66b00"),
		"subAlt": Color("#523508"),
		"text": Color("#fff8d6"),
		"error": Color("#e63939"),
		"errorExtra": Color("#d99600"),
		"colorfulError": Color("#e63939"),
		"colorfulErrorExtra": Color("#d99600")
	},
	{
		"name": "husqy",
		"bg": Color("#090312"),
		"main": Color("#c58aff"),
		"caret": Color("#f0e0ff"),
		"sub": Color("#972fff"),
		"subAlt": Color("#1e001e"),
		"text": Color("#ebd7ff"),
		"error": Color("#ff4757"),
		"errorExtra": Color("#5e239d"),
		"colorfulError": Color("#ff4757"),
		"colorfulErrorExtra": Color("#5e239d")
	},
	{
		"name": "joker",
		"bg": Color("#1a0e25"),
		"main": Color("#99de1e"),
		"caret": Color("#b8ff3b"),
		"sub": Color("#8e6bbf"),
		"subAlt": Color("#14081f"),
		"text": Color("#e9e2f5"),
		"error": Color("#ff3b4e"),
		"errorExtra": Color("#64458f"),
		"colorfulError": Color("#ff3b4e"),
		"colorfulErrorExtra": Color("#64458f")
	},
	{
		"name": "laser",
		"bg": Color("#221b44"),
		"main": Color("#00c4d9"),
		"caret": Color("#6ef2ff"),
		"sub": Color("#584999"),
		"subAlt": Color("#1a1436"),
		"text": Color("#dbe7e8"),
		"error": Color("#b8e600"),
		"errorExtra": Color("#b82356"),
		"colorfulError": Color("#b8e600"),
		"colorfulErrorExtra": Color("#b82356")
	},
	{
		"name": "lilac_mist",
		"bg": Color("#2d1b33"),
		"main": Color("#e06cb2"),
		"caret": Color("#b94189"),
		"sub": Color("#9b78a6"),
		"subAlt": Color("#3d2545"),
		"text": Color("#f7eaf5"),
		"error": Color("#ff5964"),
		"errorExtra": Color("#e8c3e2"),
		"colorfulError": Color("#ff5964"),
		"colorfulErrorExtra": Color("#e8c3e2")
	},
	{
		"name": "lime",
		"bg": Color("#2b3033"),
		"main": Color("#93c247"),
		"caret": Color("#b5e665"),
		"sub": Color("#5d666b"),
		"subAlt": Color("#222629"),
		"text": Color("#e6eff5"),
		"error": Color("#f25230"),
		"errorExtra": Color("#7c878e"),
		"colorfulError": Color("#f25230"),
		"colorfulErrorExtra": Color("#7c878e")
	},
	{
		"name": "matcha_moccha",
		"bg": Color("#362116"),
		"main": Color("#7ec160"),
		"caret": Color("#a3e384"),
		"sub": Color("#c9a88d"),
		"subAlt": Color("#291910"),
		"text": Color("#ecddcc"),
		"error": Color("#fb4934"),
		"errorExtra": Color("#9e6749"),
		"colorfulError": Color("#fb4934"),
		"colorfulErrorExtra": Color("#9e6749")
	},
	{
		"name": "matrix",
		"bg": Color("#020a02"),
		"main": Color("#15ff00"),
		"caret": Color("#a8ff9e"),
		"sub": Color("#1f7a26"),
		"subAlt": Color("#051a05"),
		"text": Color("#d1ffcd"),
		"error": Color("#ff3b3b"),
		"errorExtra": Color("#0f4d14"),
		"colorfulError": Color("#ff3b3b"),
		"colorfulErrorExtra": Color("#0f4d14")
	},
	{
		"name": "menthol",
		"bg": Color("#0e3d29"),
		"main": Color("#ffffff"),
		"caret": Color("#e6fff7"),
		"sub": Color("#4cd9ad"),
		"subAlt": Color("#092b1d"),
		"text": Color("#ffffff"),
		"error": Color("#ff4d5a"),
		"errorExtra": Color("#00b380"),
		"colorfulError": Color("#ff4d5a"),
		"colorfulErrorExtra": Color("#00b380")
	},
	{
		"name": "miami",
		"bg": Color("#361021"),
		"main": Color("#05dfd7"),
		"caret": Color("#a3f7bf"),
		"sub": Color("#94294c"),
		"subAlt": Color("#260b17"),
		"text": Color("#f0e9ec"),
		"error": Color("#fff591"),
		"errorExtra": Color("#eb4d80"),
		"colorfulError": Color("#fff591"),
		"colorfulErrorExtra": Color("#eb4d80")
	},
	{
		"name": "miami_nights",
		"bg": Color("#18181a"),
		"main": Color("#ff7eb8"),
		"caret": Color("#6ee7ed"),
		"sub": Color("#47bac0"),
		"subAlt": Color("#0f0f10"),
		"text": Color("#ffffff"),
		"error": Color("#fff591"),
		"errorExtra": Color("#9e3565"),
		"colorfulError": Color("#fff591"),
		"colorfulErrorExtra": Color("#9e3565")
	},
	{
		"name": "night_runner",
		"bg": Color("#1c1c21"),
		"main": Color("#feff04"),
		"caret": Color("#feff04"),
		"sub": Color("#8470cc"),
		"subAlt": Color("#141418"),
		"text": Color("#e8e8e8"),
		"error": Color("#ff4545"),
		"errorExtra": Color("#5c4a9c"),
		"colorfulError": Color("#ff4545"),
		"colorfulErrorExtra": Color("#5c4a9c")
	},
	{
		"name": "red_samurai",
		"bg": Color("#29090d"),
		"main": Color("#d9b17e"),
		"caret": Color("#ebd0ad"),
		"sub": Color("#6e2c35"),
		"subAlt": Color("#1c0609"),
		"text": Color("#e2dad0"),
		"error": Color("#33bbda"),
		"errorExtra": Color("#8c222e"),
		"colorfulError": Color("#33bbda"),
		"colorfulErrorExtra": Color("#8c222e")
	},
	{
		"name": "retrocast",
		"bg": Color("#053338"),
		"main": Color("#88dbdf"),
		"caret": Color("#f3e03b"),
		"sub": Color("#36a6ad"),
		"subAlt": Color("#032326"),
		"text": Color("#ffffff"),
		"error": Color("#ff585d"),
		"errorExtra": Color("#17878f"),
		"colorfulError": Color("#ff585d"),
		"colorfulErrorExtra": Color("#17878f")
	},
{
		"name": "slambook",
		"bg": Color("#25241f"),
		"main": Color("#7de06a"),
		"caret": Color("#52d638"),
		"sub": Color("#3b9ec7"),
		"subAlt": Color("#141617"),
		"text": Color("#f0f0f0"),
		"error": Color("#f900bf"),
		"errorExtra": Color("#1c6e94"),
		"colorfulError": Color("#f900bf"),
		"colorfulErrorExtra": Color("#1c6e94")
	},
	{
		"name": "solarized_dark",
		"bg": Color("#002b36"),
		"main": Color("#9cb300"),
		"caret": Color("#fdf6e3"),
		"sub": Color("#2aa198"),
		"subAlt": Color("#073642"),
		"text": Color("#93a1a1"),
		"error": Color("#dc322f"),
		"errorExtra": Color("#8f2456"),
		"colorfulError": Color("#dc322f"),
		"colorfulErrorExtra": Color("#8f2456")
	},
	{
		"name": "solarized_osaka",
		"bg": Color("#00141a"),
		"main": Color("#9cb300"),
		"caret": Color("#eee8d5"),
		"sub": Color("#b58900"),
		"subAlt": Color("#00222b"),
		"text": Color("#eee8d5"),
		"error": Color("#dc322f"),
		"errorExtra": Color("#1d6e68"),
		"colorfulError": Color("#dc322f"),
		"colorfulErrorExtra": Color("#1d6e68")
	},
	{
		"name": "sonokai",
		"bg": Color("#2c2e34"),
		"main": Color("#9ed072"),
		"caret": Color("#e7c664"),
		"sub": Color("#76cce0"),
		"subAlt": Color("#232429"),
		"text": Color("#e2e2e3"),
		"error": Color("#f38c71"),
		"errorExtra": Color("#a84458"),
		"colorfulError": Color("#f38c71"),
		"colorfulErrorExtra": Color("#a84458")
	},
	{
		"name": "strawberry",
		"bg": Color("#3d131c"),
		"main": Color("#fcfcf8"),
		"caret": Color("#fff3b0"),
		"sub": Color("#d93854"),
		"subAlt": Color("#2b0c13"),
		"text": Color("#fcfcf8"),
		"error": Color("#fcd23f"),
		"errorExtra": Color("#eb6e76"),
		"colorfulError": Color("#fcd23f"),
		"colorfulErrorExtra": Color("#eb6e76")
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
		"name": "terminal",
		"bg": Color("#141516"),
		"main": Color("#8ec41d"),
		"caret": Color("#a8e02b"),
		"sub": Color("#636669"),
		"subAlt": Color("#191a1b"),
		"text": Color("#e7eae0"),
		"error": Color("#d93636"),
		"errorExtra": Color("#48494b"),
		"colorfulError": Color("#d93636"),
		"colorfulErrorExtra": Color("#48494b")
	},
	{
		"name": "trance",
		"bg": Color("#00021b"),
		"main": Color("#ff2e93"),
		"caret": Color("#ffffff"),
		"sub": Color("#586ca3"),
		"subAlt": Color("#18214c"),
		"text": Color("#ffffff"),
		"error": Color("#02d3b0"),
		"errorExtra": Color("#3f887c"),
		"colorfulError": Color("#02d3b0"),
		"colorfulErrorExtra": Color("#3f887c")
	},
	{
		"name": "vaporwave",
		"bg": Color("#a4a7ea"),
		"main": Color("#7a2896"),
		"caret": Color("#f5f2ff"),
		"sub": Color("#28cafe"),
		"subAlt": Color("#8c8fd4"),
		"text": Color("#f1ebf1"),
		"error": Color("#e368da"),
		"errorExtra": Color("#463285"),
		"colorfulError": Color("#e368da"),
		"colorfulErrorExtra": Color("#463285")
	},
	{
		"name": "voc",
		"bg": Color("#190618"),
		"main": Color("#e0caac"),
		"caret": Color("#f5e6d0"),
		"sub": Color("#6e2c68"),
		"subAlt": Color("#2c0c28"),
		"text": Color("#eeeae4"),
		"error": Color("#e04845"),
		"errorExtra": Color("#852b2a"),
		"colorfulError": Color("#e04845"),
		"colorfulErrorExtra": Color("#852b2a")
	},
	{
		"name": "wavez",
		"bg": Color("#1c292f"),
		"main": Color("#6bde3b"),
		"caret": Color("#9cff6e"),
		"sub": Color("#368a9c"),
		"subAlt": Color("#152024"),
		"text": Color("#e9efe6"),
		"error": Color("#ff5964"),
		"errorExtra": Color("#1f5e6b"),
		"colorfulError": Color("#ff5964"),
		"colorfulErrorExtra": Color("#1f5e6b")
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
	},
	{
		"name": "codeboy",
		"bg": Color("#000000"),
		"main": Color("#68e155"),
		"caret": Color("#56abf8"),
		"sub": Color("#ea3352"),
		"subAlt": Color("#202b50"),
		"text": Color("#c2c3c7"),
		"error": Color("#68e155"),
		"errorExtra": Color("#ea3352"),
		"colorfulError": Color("#68e155"),
		"colorfulErrorExtra": Color("#ee7fa7")
	}
]

var mouse_instance: Node
var current_theme_colors = {}
var current_mouse_color = Color.WHITE
var color_tween: Tween


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	load_lock()
	if theme_locked:
		load_shape()
		load_style()
		load_theme()
	else:
		current_shape_index = randi() % 4
		save_shape()
		current_style = "default"
		pixelated = true
		save_style()
		current_theme_idx = randi() % themes.size()
		save_theme()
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
	_apply_display_settings()
	
	load_tutorial()
	load_last_played_level()
	load_dash_trail()
	
	if not DisplayServer.is_touchscreen_available():
		var mouse_scene = load("res://Scenes/UI/mouse.tscn")
		if mouse_scene:
			mouse_instance = mouse_scene.instantiate()
			add_child(mouse_instance)
	
	for key in BASE_REFERENCE_COLORS.keys():
		palette_shader.set_shader_parameter("base_" + key, BASE_REFERENCE_COLORS[key])
		current_theme_colors[key] = BASE_REFERENCE_COLORS[key]
		
	var final_theme = get_theme_for_style(themes[current_theme_idx], current_style)

	for key in final_theme.keys():
		if key != "name" and typeof(final_theme[key]) == TYPE_COLOR:
			palette_shader.set_shader_parameter("new_" + key, final_theme[key])
			current_theme_colors[key] = final_theme[key]
			
	if is_instance_valid(palette_shader):
		var do_hatch = is_hatch_theme()
		palette_shader.set_shader_parameter("hatch_theme", do_hatch)
		palette_shader.set_shader_parameter("hatch_lava", do_hatch)
		hatch_theme_changed.emit(do_hatch)

	if current_style == "default" and not pixelated and current_theme_colors.has("bg"):
		RenderingServer.set_default_clear_color(current_theme_colors["bg"])

	current_mouse_color = get_contrasting_cursor_color(final_theme)
	if mouse_instance and mouse_instance.has_method("set_cursor_color"):
		mouse_instance.set_cursor_color(current_mouse_color)

func is_hatch_theme() -> bool:
	return current_style == "hatched"

var theme_locked: bool = false
signal theme_lock_changed(is_locked: bool)

func cycle_theme() -> void:
	current_theme_idx = (current_theme_idx + 1) % themes.size()
	apply_theme(themes[current_theme_idx])
	if theme_locked:
		save_theme()

func get_theme_index_by_name(theme_name: String) -> int:
	for i in range(themes.size()):
		if themes[i].get("name", "").to_lower() == theme_name.to_lower():
			return i
	return -1

func set_theme_by_name(theme_name: String) -> void:
	var idx = get_theme_index_by_name(theme_name)
	if idx != -1:
		current_theme_idx = idx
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
	save_lock()
	if theme_locked:
		save_shape()
		save_style()
		save_theme()
	theme_lock_changed.emit(theme_locked)
	return theme_locked

func get_contrasting_cursor_color(theme: Dictionary) -> Color:
	var bg_color = theme.get("bg", Color.BLACK)
	if bg_color.get_luminance() < 0.5:
		return Color.WHITE
	else:
		return Color.BLACK


func apply_theme(theme: Dictionary) -> void:
	var final_theme = get_theme_for_style(theme, current_style)

	var target_mouse_color = get_contrasting_cursor_color(final_theme)
	
	if color_tween and color_tween.is_running():
		color_tween.kill()
		
	color_tween = create_tween()
	color_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	color_tween.set_parallel(true)
	color_tween.set_trans(Tween.TRANS_CUBIC)
	color_tween.set_ease(Tween.EASE_IN_OUT)

	shadow_tilemaps = shadow_tilemaps.filter(func(tm): return is_instance_valid(tm))
	if is_instance_valid(palette_shader):
		var do_hatch = is_hatch_theme()
		palette_shader.set_shader_parameter("hatch_theme", do_hatch)
		palette_shader.set_shader_parameter("hatch_lava", do_hatch)
		hatch_theme_changed.emit(do_hatch)

	for key in final_theme.keys():
		if key != "name" and typeof(final_theme[key]) == TYPE_COLOR:
			var color_key = key
			color_tween.tween_method(
				func(c: Color):
					current_theme_colors[color_key] = c
					palette_shader.set_shader_parameter("new_" + color_key, c)
					if current_style == "default" and not pixelated and color_key == "bg":
						RenderingServer.set_default_clear_color(c)
					for tm in shadow_tilemaps:
						if is_instance_valid(tm):
							tm.set_shader_parameter("new_" + color_key, c)
					theme_color_changed.emit(color_key, c),
				current_theme_colors.get(color_key, final_theme[color_key]),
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
		var color = current_theme_colors.get(key, BASE_REFERENCE_COLORS[key])
		tm.set_shader_parameter("new_" + key, color)

var death_markers: Dictionary = {}
var level_path: String = ""

func register_death(position: Vector2) -> void:
	if level_path.is_empty():
		return
		
	if not death_markers.has(level_path):
		death_markers[level_path] = []
	
	death_markers[level_path].append(position)

var is_scene_transitioning: bool = false

func resolve_scene_path(path: String) -> String:
	if path.is_empty():
		return path
	if path.begins_with("uid://"):
		var id = ResourceUID.text_to_id(path)
		if ResourceUID.has_id(id):
			var res_path = ResourceUID.get_id_path(id)
			if not res_path.is_empty():
				return res_path
		var dir = DirAccess.open("res://Scenes/Levels")
		if dir:
			dir.list_dir_begin()
			var fn = dir.get_next()
			while fn != "":
				if fn.ends_with(".tscn"):
					var full_p = "res://Scenes/Levels/" + fn
					var f = FileAccess.open(full_p, FileAccess.READ)
					if f:
						var first_line = f.get_line()
						if path in first_line:
							return full_p
				fn = dir.get_next()
	return path

func is_campaign_level_path(path: String) -> bool:
	if path.is_empty() or "Infinite" in path:
		return false
	if path.contains("Scenes/Levels/Level") or path.contains("Scenes/Levels/Test"):
		return true
	return false

func change_scene_smooth(target_path: String, duration: float = 0.45, use_cache: bool = true, is_reload: bool = false) -> void:
	if is_scene_transitioning:
		return
	is_scene_transitioning = true
	
	target_path = resolve_scene_path(target_path)
	var is_campaign_level = is_campaign_level_path(target_path) and not is_reload
	var cache_mode = ResourceLoader.CACHE_MODE_REUSE if use_cache else ResourceLoader.CACHE_MODE_IGNORE
	var req_err = ResourceLoader.load_threaded_request(target_path, "", false, cache_mode)
	
	var canvas = CanvasLayer.new()
	canvas.layer = 210
	canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	
	var rect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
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
	
	var packed_scene = null
	if req_err == OK:
		while ResourceLoader.load_threaded_get_status(target_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		if ResourceLoader.load_threaded_get_status(target_path) == ResourceLoader.THREAD_LOAD_LOADED:
			packed_scene = ResourceLoader.load_threaded_get(target_path)
	if packed_scene == null:
		packed_scene = ResourceLoader.load(target_path, "", cache_mode)
		
	get_tree().paused = false
	if packed_scene is PackedScene:
		get_tree().change_scene_to_packed(packed_scene)
	else:
		get_tree().change_scene_to_file(target_path)
		
	await get_tree().process_frame
	
	if is_campaign_level and not theme_locked:
		pick_random_theme()
	
	rect.color = current_theme_colors.get("bg", Color.BLACK)
	
	if is_campaign_level:
		var info = get_level_info(target_path)
		var lvl_num = info.get("number", "")
		var lvl_title = info.get("title", "")
		if not lvl_num.is_empty() or not lvl_title.is_empty():
			var is_paper = (current_style == "paper")
			var font = preload("res://Fonts/FirstTimeWriting.ttf") if is_paper else preload("res://Fonts/Desert 6.ttf")
			var text_color = current_theme_colors.get("text", Color("#e2e2dc"))
			var sub_color = current_theme_colors.get("sub", Color("#fae877"))
			if is_paper:
				text_color = Color(0.88, 0.86, 0.90)
				sub_color = Color("#b33939")
			
			var container = VBoxContainer.new()
			container.mouse_filter = Control.MOUSE_FILTER_IGNORE
			container.alignment = BoxContainer.ALIGNMENT_CENTER
			container.add_theme_constant_override("separation", 1 if is_paper else 0)
			container.anchors_preset = Control.PRESET_CENTER_TOP
			container.anchor_left = 0.5
			container.anchor_right = 0.5
			container.offset_left = -110.0
			container.offset_right = 110.0
			var base_y = 38.0
			container.offset_top = base_y
			container.offset_bottom = base_y + 42.0
			container.modulate.a = 0.0
			
			if not lvl_num.is_empty():
				var num_lbl = Label.new()
				num_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				num_lbl.texture_filter = Control.TEXTURE_FILTER_LINEAR if is_paper else Control.TEXTURE_FILTER_NEAREST
				num_lbl.add_theme_font_override("font", font)
				num_lbl.add_theme_font_size_override("font_size", 10 if is_paper else 16)
				num_lbl.add_theme_color_override("font_color", text_color)
				if is_paper:
					num_lbl.material = preload("res://Assets/Textures/Paper/mat_paper_text.tres")
				num_lbl.text = lvl_num.to_lower()
				container.add_child(num_lbl)
				
			if not lvl_title.is_empty():
				var title_lbl = RichTextLabel.new()
				title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				title_lbl.bbcode_enabled = true
				title_lbl.fit_content = true
				title_lbl.scroll_active = false
				title_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
				title_lbl.texture_filter = Control.TEXTURE_FILTER_LINEAR if is_paper else Control.TEXTURE_FILTER_NEAREST
				title_lbl.add_theme_font_override("normal_font", font)
				title_lbl.add_theme_font_size_override("normal_font_size", 13 if is_paper else 16)
				if is_paper:
					title_lbl.material = preload("res://Assets/Textures/Paper/mat_paper_text.tres")
				var hex_text = text_color.to_html(false)
				var hex_sub = sub_color.to_html(false)
				var raw_title = lvl_title.strip_edges().to_lower()
				var words = raw_title.split(" ", false)
				if words.size() <= 1:
					title_lbl.text = "[center][color=#%s]%s[/color][/center]" % [hex_text, raw_title]
				else:
					var last_word = words[-1]
					var first_words = " ".join(words.slice(0, words.size() - 1))
					title_lbl.text = "[center][color=#%s]%s[/color] [color=#%s]%s[/color][/center]" % [hex_text, first_words, hex_sub, last_word]
				container.add_child(title_lbl)
				
			canvas.add_child(container)
			
			var audio_stream = load("res://Assets/Sounds/dash.wav")
			if audio_stream:
				var snd = AudioStreamPlayer.new()
				snd.stream = audio_stream
				snd.pitch_scale = randf_range(1.65, 1.85)
				snd.volume_db = -22.0
				canvas.add_child(snd)
				snd.play()
				snd.finished.connect(snd.queue_free)
				
			container.position.y = base_y - 3.0
			var tw_in = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tw_in.set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw_in.tween_property(container, "modulate:a", 1.0, 0.40)
			tw_in.tween_property(container, "position:y", base_y, 0.40)
			await tw_in.finished
			
			var total_wait_time = 0.8
			var elapsed = 0.0
			
			while elapsed < total_wait_time:
				await get_tree().process_frame
				elapsed += get_process_delta_time()
				
				if Input.is_anything_pressed():
					break
			
			if is_instance_valid(container):
				var tw_out = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
				tw_out.set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
				tw_out.tween_property(container, "modulate:a", 0.0, 0.35)
				tw_out.tween_property(container, "position:y", base_y + 2.0, 0.35)
				await tw_out.finished
				container.queue_free()

	var fade_out = create_tween()
	fade_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_out.tween_property(rect, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await fade_out.finished
	
	canvas.queue_free()
	is_scene_transitioning = false

func reload_scene_smooth(duration: float = 0.40) -> void:
	var curr_scene = get_tree().current_scene
	var curr_path = curr_scene.scene_file_path if is_instance_valid(curr_scene) else level_path
	if not curr_path.is_empty():
		change_scene_smooth(curr_path, duration, false, true)
		return
	if is_scene_transitioning:
		return
	is_scene_transitioning = true
	
	var canvas = CanvasLayer.new()
	canvas.layer = 210
	canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	
	var rect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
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

func play_level_start_transition(duration: float = 0.45) -> void:
	if is_scene_transitioning:
		return
	is_scene_transitioning = true
	
	var canvas = CanvasLayer.new()
	canvas.layer = 210
	canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	
	var rect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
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

func get_level_info(path: String) -> Dictionary:
	var regex_num = RegEx.create_from_string("Level(\\d+)")
	var m = regex_num.search(path)
	var num_str = ""
	if m:
		num_str = "level " + m.get_string(1)
	elif "Test" in path:
		num_str = "test level"
	elif "Infinite" in path:
		num_str = "infinite"

	var title_str = ""
	var known_titles = {
		"res://Scenes/Levels/Level1.tscn": "intro",
		"res://Scenes/Levels/Level2.tscn": "baby hops",
		"res://Scenes/Levels/Level3.tscn": "three jump",
		"res://Scenes/Levels/Level4.tscn": "bounce",
		"res://Scenes/Levels/Level5.tscn": "harder bounce!",
		"res://Scenes/Levels/Level6.tscn": "stick the landing",
		"res://Scenes/Levels/Level7.tscn": "teleportation",
		"res://Scenes/Levels/Level8.tscn": "put it all together",
		"res://Scenes/Levels/Level9.tscn": "ball of fire",
		"res://Scenes/Levels/Level10.tscn": "yikes ]:",
		"res://Scenes/Levels/Level11.tscn": "spin spin windmills"
	}
	if known_titles.has(path):
		title_str = known_titles[path]
	elif FileAccess.file_exists(path):
		var f = FileAccess.open(path, FileAccess.READ)
		if f:
			var content = f.get_as_text()
			var regex_title = RegEx.create_from_string('level_title\\s*=\\s*"([^"]+)"')
			var m_title = regex_title.search(content)
			if m_title:
				title_str = m_title.get_string(1)

	return {
		"number": num_str,
		"title": title_str
	}
