extends Node

var current_theme_idx: int = 0
const SAVE_PATH: String = "user://settings.cfg"

const MUSIC_VOLUME_DB: float = -12.0
const MUSIC_LEADERBOARD_VOLUME_DB: float = -14.5
const MUSIC_PAUSED_VOLUME_DB: float = -18.0
const MUSIC_LAUNCH_START_DB: float = -38.0
const MUSIC_LAUNCH_FADE_DURATION: float = 3.2
const MUSIC_CUTOFF_NORMAL_HZ: float = 20500.0
const MUSIC_CUTOFF_LEADERBOARD_HZ: float = 1500.0
const MUSIC_CUTOFF_PAUSED_HZ: float = 650.0
const SFX_BOOST_DB: float = 0.0

const THEME_TRANSITION_DURATION: float = 1.5
const THEME_STEP_INTERVAL_MS: int = 28

const FONT_PAPER = preload("res://Fonts/FirstTimeWriting.ttf")
const FONT_PIXEL = preload("res://Fonts/Desert 6.ttf")
const SHADER_STYLE_TRANSITION = preload("res://Shaders/style_transition.gdshader")
const SHADER_PALETTE_SWAP = preload("res://Shaders/palette_swap.gdshader")
const MAT_PAPER_TEXT = preload("res://Assets/Textures/Paper/mat_paper_text.tres")
const SFX_DASH = preload("res://Assets/Sounds/dash.wav")

const BASE_SHADER_PARAMS: Dictionary = {
	"bg": &"base_bg",
	"main": &"base_main",
	"caret": &"base_caret",
	"sub": &"base_sub",
	"subAlt": &"base_subAlt",
	"text": &"base_text",
	"error": &"base_error",
	"errorExtra": &"base_errorExtra",
	"colorfulError": &"base_colorfulError",
	"colorfulErrorExtra": &"base_colorfulErrorExtra"
}

const NEW_SHADER_PARAMS: Dictionary = {
	"bg": &"new_bg",
	"main": &"new_main",
	"caret": &"new_caret",
	"sub": &"new_sub",
	"subAlt": &"new_subAlt",
	"text": &"new_text",
	"error": &"new_error",
	"errorExtra": &"new_errorExtra",
	"colorfulError": &"new_colorfulError",
	"colorfulErrorExtra": &"new_colorfulErrorExtra"
}

var _config: ConfigFile
var _config_loaded: bool = false
var _suppress_config_save: bool = false

func _get_config() -> ConfigFile:
	if not _config_loaded:
		_config = ConfigFile.new()
		_config.load(SAVE_PATH)
		_config_loaded = true
	return _config

func _save_config() -> void:
	if _suppress_config_save:
		return
	_get_config().save(SAVE_PATH)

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
	var cfg = _get_config()
	cfg.set_value("game", "last_level_played", last_played_level_path)
	_save_config()

func load_last_played_level() -> void:
	last_played_level_path = _get_config().get_value("game", "last_level_played", "res://Scenes/Levels/Level1.tscn")

var last_game_mode: String = "none"

func save_last_game_mode() -> void:
	var cfg = _get_config()
	cfg.set_value("game", "last_mode", last_game_mode)
	_save_config()

func load_last_game_mode() -> void:
	last_game_mode = _get_config().get_value("game", "last_mode", "none")

func save_tutorial() -> void:
	var cfg = _get_config()
	cfg.set_value("tutorial", "tutorial_played", tutorial_played)
	_save_config()

func load_tutorial() -> void:
	tutorial_played = _get_config().get_value("tutorial", "tutorial_played", false)

func save_shape() -> void:
	var cfg = _get_config()
	cfg.set_value("player", "shape_index", current_shape_index)
	_save_config()

func load_shape() -> void:
	current_shape_index = _get_config().get_value("player", "shape_index", 0)

func save_style() -> void:
	var cfg = _get_config()
	cfg.set_value("display", "style", current_style)
	cfg.set_value("display", "pixelated", pixelated)
	_save_config()

func load_style() -> void:
	var st = _get_config().get_value("display", "style", "default")
	if st == "pixel":
		st = "default"
	current_style = st
	pixelated = (current_style == "default" or current_style == "hatched")

func save_theme() -> void:
	var cfg = _get_config()
	cfg.set_value("theme", "theme_idx", current_theme_idx)
	_save_config()

func load_theme() -> void:
	current_theme_idx = clampi(_get_config().get_value("theme", "theme_idx", 0), 0, themes.size() - 1)

var dash_trail_enabled: bool = true
signal dash_trail_changed(enabled: bool)

func save_dash_trail() -> void:
	var cfg = _get_config()
	cfg.set_value("customization", "dash_trail", dash_trail_enabled)
	_save_config()

func load_dash_trail() -> bool:
	dash_trail_enabled = _get_config().get_value("customization", "dash_trail", true)
	return dash_trail_enabled

func toggle_dash_trail() -> bool:
	dash_trail_enabled = !dash_trail_enabled
	save_dash_trail()
	dash_trail_changed.emit(dash_trail_enabled)
	return dash_trail_enabled

func save_lock() -> void:
	var cfg = _get_config()
	cfg.set_value("customization", "locked", theme_locked)
	_save_config()

func load_lock() -> bool:
	theme_locked = _get_config().get_value("customization", "locked", false)
	return theme_locked

func record_level_time(level_key: String, time_ms: int) -> void:
	if time_ms <= 0:
		return
	var cfg = _get_config()
	var prev = cfg.get_value("best_times", level_key, 0)
	if prev <= 0 or time_ms < prev:
		cfg.set_value("best_times", level_key, time_ms)
		_save_config()

func get_level_best_time(level_key: String) -> int:
	return int(_get_config().get_value("best_times", level_key, 0))

func record_level_stars(level_key: String, stars: int) -> void:
	var clamped_stars: int = clampi(stars, 0, 3)
	var cfg = _get_config()
	var prev: int = int(cfg.get_value("best_stars", level_key, 0))
	if clamped_stars > prev:
		cfg.set_value("best_stars", level_key, clamped_stars)
		_save_config()

func get_level_stars(level_key: String) -> int:
	return int(_get_config().get_value("best_stars", level_key, 0))

func get_total_stars() -> int:
	var cfg = _get_config()
	if not cfg.has_section("best_stars"):
		return 0
	var total: int = 0
	for key in cfg.get_section_keys("best_stars"):
		total += int(cfg.get_value("best_stars", key, 0))
	return total

func record_infinite_score(points: int) -> void:
	if points <= 0:
		return
	var cfg = _get_config()
	var prev = int(cfg.get_value("best_times", "infinite_points", 0))
	if points > prev:
		cfg.set_value("best_times", "infinite_points", points)
		_save_config()

func get_infinite_best_score() -> int:
	return int(_get_config().get_value("best_times", "infinite_points", 0))

var last_level_scene_path: String = ""

func pick_next_shape_for_level(scene_path: String = "") -> void:
	if theme_locked:
		return
	if not scene_path.is_empty() and scene_path == last_level_scene_path:
		return
	last_level_scene_path = scene_path
	current_shape_index = (current_shape_index + 1 + (randi() % 3)) % 4

func get_theme_for_style(theme: Dictionary, _style: String) -> Dictionary:
	if _style == "default":
		return theme
	var copy = theme.duplicate()
	if _style == "hatched":
		var theme_name = copy.get("name", "")
		if theme_name == "camping":
			copy["bg"] = Color("#121a15")
			copy["subAlt"] = Color("#0b120e")
			copy["text"] = Color("#f5ede0")
			copy["sub"] = Color("#5c7a67")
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
	mat.shader = SHADER_STYLE_TRANSITION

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

	mat.set_shader_parameter(&"wipe_color", w_col)
	mat.set_shader_parameter(&"edge_color", e_col)
	mat.set_shader_parameter(&"progress", 0.0)
	rect.material = mat
	canvas.add_child(rect)
	add_child(canvas)

	var swoosh = AudioStreamPlayer.new()
	swoosh.stream = SFX_DASH
	swoosh.pitch_scale = randf_range(1.3, 1.5)
	swoosh.volume_db = -5.0
	swoosh.set_meta("_sfx_boosted", true)
	add_child(swoosh)
	swoosh.play()
	swoosh.finished.connect(swoosh.queue_free)

	var tw = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_method(func(val: float): mat.set_shader_parameter(&"progress", val), 0.0, 0.5, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): _apply_style_immediate(new_style))
	tw.tween_interval(0.02)
	tw.tween_method(func(val: float): mat.set_shader_parameter(&"progress", val), 0.5, 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
		palette_shader.set_shader_parameter(&"hatch_theme", do_hatch)
		palette_shader.set_shader_parameter(&"hatch_lava", do_hatch)
		hatch_theme_changed.emit(do_hatch)
	style_changed.emit(current_style)
	pixelated_changed.emit(pixelated)
	apply_theme(themes[current_theme_idx])

var palette_overlay_canvas: CanvasLayer
var palette_overlay_panel: PanelContainer
var palette_overlay_panel_style: StyleBoxFlat
var palette_overlay_title: Label
var palette_overlay_meta: Label
var palette_overlay_grid: GridContainer
var palette_overlay_swatches: Dictionary = {}
var palette_overlay_labels: Array[Label] = []
var palette_overlay_tween: Tween
var is_palette_overlay_visible: bool = false

const OVERLAY_SWATCH_KEYS = [
	{"key": "bg", "label": "bg"},
	{"key": "subAlt", "label": "alt"},
	{"key": "sub", "label": "sub"},
	{"key": "text", "label": "txt"},
	{"key": "main", "label": "main"},
	{"key": "caret", "label": "crt"},
	{"key": "error", "label": "err"},
	{"key": "errorExtra", "label": "ext"}
]

func toggle_palette_overlay() -> void:
	if is_palette_overlay_visible:
		hide_palette_overlay()
	else:
		show_palette_overlay()

func show_palette_overlay() -> void:
	if not is_instance_valid(palette_overlay_canvas):
		_build_palette_overlay()
	_update_palette_overlay()
	is_palette_overlay_visible = true
	palette_overlay_canvas.visible = true

	if palette_overlay_tween and palette_overlay_tween.is_running():
		palette_overlay_tween.kill()

	palette_overlay_panel.modulate.a = 0.0
	palette_overlay_panel.position.y = 4.0
	palette_overlay_tween = create_tween()
	palette_overlay_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	palette_overlay_tween.set_parallel(true)
	palette_overlay_tween.set_trans(Tween.TRANS_CUBIC)
	palette_overlay_tween.set_ease(Tween.EASE_OUT)
	palette_overlay_tween.tween_property(palette_overlay_panel, "modulate:a", 1.0, 0.16)
	palette_overlay_tween.tween_property(palette_overlay_panel, "position:y", 8.0, 0.16)

func hide_palette_overlay() -> void:
	is_palette_overlay_visible = false
	if not is_instance_valid(palette_overlay_canvas) or not is_instance_valid(palette_overlay_panel):
		return

	if palette_overlay_tween and palette_overlay_tween.is_running():
		palette_overlay_tween.kill()

	palette_overlay_tween = create_tween()
	palette_overlay_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	palette_overlay_tween.set_parallel(true)
	palette_overlay_tween.set_trans(Tween.TRANS_CUBIC)
	palette_overlay_tween.set_ease(Tween.EASE_IN)
	palette_overlay_tween.tween_property(palette_overlay_panel, "modulate:a", 0.0, 0.12)
	palette_overlay_tween.tween_property(palette_overlay_panel, "position:y", 4.0, 0.12)
	await palette_overlay_tween.finished
	if not is_palette_overlay_visible and is_instance_valid(palette_overlay_canvas):
		palette_overlay_canvas.visible = false

func _build_palette_overlay() -> void:
	palette_overlay_canvas = CanvasLayer.new()
	palette_overlay_canvas.layer = 200
	palette_overlay_canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	palette_overlay_canvas.visible = false

	palette_overlay_panel = PanelContainer.new()
	palette_overlay_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	palette_overlay_panel.anchors_preset = Control.PRESET_CENTER_TOP
	palette_overlay_panel.anchor_left = 0.5
	palette_overlay_panel.anchor_right = 0.5
	palette_overlay_panel.offset_left = -116.0
	palette_overlay_panel.offset_right = 116.0
	palette_overlay_panel.offset_top = 8.0

	palette_overlay_panel_style = StyleBoxFlat.new()
	palette_overlay_panel_style.set_border_width_all(1)
	palette_overlay_panel.add_theme_stylebox_override("panel", palette_overlay_panel_style)

	var margin = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 5)

	var vbox = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)

	var header = HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 4)

	palette_overlay_title = Label.new()
	palette_overlay_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	palette_overlay_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	palette_overlay_title.clip_text = true
	header.add_child(palette_overlay_title)

	palette_overlay_meta = Label.new()
	palette_overlay_meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	palette_overlay_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(palette_overlay_meta)

	vbox.add_child(header)

	palette_overlay_grid = GridContainer.new()
	palette_overlay_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	palette_overlay_grid.columns = 4
	palette_overlay_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	palette_overlay_grid.add_theme_constant_override("h_separation", 6)
	palette_overlay_grid.add_theme_constant_override("v_separation", 2)

	palette_overlay_swatches.clear()
	palette_overlay_labels.clear()

	for item in OVERLAY_SWATCH_KEYS:
		var slot = HBoxContainer.new()
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.alignment = BoxContainer.ALIGNMENT_BEGIN
		slot.add_theme_constant_override("separation", 3)

		var swatch_box = PanelContainer.new()
		swatch_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		swatch_box.custom_minimum_size = Vector2(10, 10)
		swatch_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER

		var sb = StyleBoxFlat.new()
		sb.set_border_width_all(1)
		swatch_box.add_theme_stylebox_override("panel", sb)

		var lbl = Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.text = item["label"]

		slot.add_child(swatch_box)
		slot.add_child(lbl)
		palette_overlay_grid.add_child(slot)

		palette_overlay_swatches[item["key"]] = {
			"stylebox": sb,
			"box": swatch_box
		}
		palette_overlay_labels.append(lbl)

	vbox.add_child(palette_overlay_grid)
	margin.add_child(vbox)
	palette_overlay_panel.add_child(margin)
	palette_overlay_canvas.add_child(palette_overlay_panel)
	add_child(palette_overlay_canvas)

func _update_palette_overlay() -> void:
	if not is_instance_valid(palette_overlay_panel):
		return

	var base_theme: Dictionary = themes[current_theme_idx]
	var active_theme: Dictionary = get_theme_for_style(base_theme, current_style)
	var is_paper: bool = (current_style == "paper")
	var font = FONT_PAPER if is_paper else FONT_PIXEL
	var tex_filter = Control.TEXTURE_FILTER_LINEAR if is_paper else Control.TEXTURE_FILTER_NEAREST
	var pixel_font_size: int = 16

	palette_overlay_panel.texture_filter = tex_filter

	var card_bg: Color = active_theme.get("subAlt", Color("#1b1f27"))
	var border_col: Color = active_theme.get("sub", Color("#8b97a8"))
	var text_col: Color = active_theme.get("text", Color("#edf0f5"))
	var accent_col: Color = active_theme.get("main", Color("#a6e22e"))

	if is_paper:
		card_bg = Color(0.95, 0.94, 0.91, 0.96)
		border_col = Color(0.28, 0.27, 0.25, 1.0)
		text_col = Color(0.14, 0.14, 0.14, 1.0)
		accent_col = active_theme.get("caret", Color(0.2, 0.2, 0.2, 1.0))
	else:
		card_bg.a = 0.96

	palette_overlay_panel_style.bg_color = card_bg
	palette_overlay_panel_style.border_color = border_col
	palette_overlay_panel_style.set_corner_radius_all(0 if pixelated else 4)

	var display_name: String = base_theme.get("name", "unknown").replace("_", " ").to_lower()
	palette_overlay_title.text = display_name
	palette_overlay_title.texture_filter = tex_filter
	palette_overlay_title.add_theme_font_override("font", font)
	palette_overlay_title.add_theme_font_size_override("font_size", 13 if is_paper else pixel_font_size)
	palette_overlay_title.add_theme_color_override("font_color", accent_col)

	var lock_tag: String = "*" if theme_locked else ""
	palette_overlay_meta.text = "%d/%d%s" % [current_theme_idx + 1, themes.size(), lock_tag]
	palette_overlay_meta.texture_filter = tex_filter
	palette_overlay_meta.add_theme_font_override("font", font)
	palette_overlay_meta.add_theme_font_size_override("font_size", 11 if is_paper else pixel_font_size)
	palette_overlay_meta.add_theme_color_override("font_color", text_col)

	var swatch_dim: Vector2 = Vector2(14, 14) if is_paper else Vector2(10, 10)
	for key in palette_overlay_swatches.keys():
		var entry: Dictionary = palette_overlay_swatches[key]
		var sb: StyleBoxFlat = entry["stylebox"]
		var box: PanelContainer = entry["box"]
		box.custom_minimum_size = swatch_dim
		var swatch_col: Color = active_theme.get(key, Color.MAGENTA)
		sb.bg_color = swatch_col
		sb.border_color = Color(1.0, 1.0, 1.0, 0.45) if swatch_col.get_luminance() < 0.45 else Color(0.0, 0.0, 0.0, 0.45)

	for lbl in palette_overlay_labels:
		lbl.texture_filter = tex_filter
		lbl.add_theme_font_override("font", font)
		lbl.add_theme_font_size_override("font_size", 11 if is_paper else pixel_font_size)
		lbl.add_theme_color_override("font_color", text_col)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_3:
			toggle_style()
		elif event.keycode == KEY_4:
			toggle_palette_overlay()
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
		"bg": Color("#242933"),
		"main": Color("#ff73a1"),
		"caret": Color("#ffc2d6"),
		"sub": Color("#8894a6"),
		"subAlt": Color("#191d24"),
		"text": Color("#eef1f6"),
		"error": Color("#f51663"),
		"errorExtra": Color("#a80d48"),
		"colorfulError": Color("#ff4785"),
		"colorfulErrorExtra": Color("#9c0c42")
	},
	{
		"name": "80s_after_dark",
		"bg": Color("#191b33"),
		"main": Color("#fca6d1"),
		"caret": Color("#5cf2ff"),
		"sub": Color("#666ca8"),
		"subAlt": Color("#111326"),
		"text": Color("#e6ebf0"),
		"error": Color("#f02d5e"),
		"errorExtra": Color("#9e1946"),
		"colorfulError": Color("#ff3b6b"),
		"colorfulErrorExtra": Color("#9e1946")
	},
	{
		"name": "arch",
		"bg": Color("#0c0e12"),
		"main": Color("#6ec4be"),
		"caret": Color("#a6ebe6"),
		"sub": Color("#4b506e"),
		"subAlt": Color("#151821"),
		"text": Color("#f4f6f7"),
		"error": Color("#ff4757"),
		"errorExtra": Color("#a82432"),
		"colorfulError": Color("#ff4757"),
		"colorfulErrorExtra": Color("#a82432")
	},
	{
		"name": "anti_hero",
		"bg": Color("#03042b"),
		"main": Color("#ffaba8"),
		"caret": Color("#ffffff"),
		"sub": Color("#e63980"),
		"subAlt": Color("#090a42"),
		"text": Color("#f3e3f1"),
		"error": Color("#5ce1ff"),
		"errorExtra": Color("#2b7ea1"),
		"colorfulError": Color("#5ce1ff"),
		"colorfulErrorExtra": Color("#2b7ea1")
	},
	{
		"name": "bingsu",
		"bg": Color("#cbbac0"),
		"main": Color("#694652"),
		"caret": Color("#9e1946"),
		"sub": Color("#7d6870"),
		"subAlt": Color("#b8a4ab"),
		"text": Color("#291d21"),
		"error": Color("#b81d38"),
		"errorExtra": Color("#6e1122"),
		"colorfulError": Color("#b81d38"),
		"colorfulErrorExtra": Color("#6e1122")
	},
	{
		"name": "camping",
		"bg": Color("#16211b"),
		"main": Color("#7ec472"),
		"caret": Color("#ffbe55"),
		"sub": Color("#5c7a67"),
		"subAlt": Color("#0e1712"),
		"text": Color("#f5ede0"),
		"error": Color("#eb4d3d"),
		"errorExtra": Color("#9e2b25"),
		"colorfulError": Color("#eb4d3d"),
		"colorfulErrorExtra": Color("#9e2b25")
	},
	{
		"name": "chaos_theory",
		"bg": Color("#131121"),
		"main": Color("#f56cd0"),
		"caret": Color("#dce6f2"),
		"sub": Color("#636a8a"),
		"subAlt": Color("#1d1a30"),
		"text": Color("#e4ebf2"),
		"error": Color("#ff3b5c"),
		"errorExtra": Color("#a3243b"),
		"colorfulError": Color("#ff5869"),
		"colorfulErrorExtra": Color("#a3243b")
	},
	{
		"name": "dino",
		"bg": Color("#1b211e"),
		"main": Color("#42d974"),
		"caret": Color("#ff8c42"),
		"sub": Color("#759e89"),
		"subAlt": Color("#131815"),
		"text": Color("#eff5f1"),
		"error": Color("#ff4757"),
		"errorExtra": Color("#b8323e"),
		"colorfulError": Color("#ff4757"),
		"colorfulErrorExtra": Color("#b8323e")
	},
	{
		"name": "dracula",
		"bg": Color("#1b1926"),
		"main": Color("#c68cff"),
		"caret": Color("#6ef2d6"),
		"sub": Color("#6e6399"),
		"subAlt": Color("#12101a"),
		"text": Color("#f5f3fa"),
		"error": Color("#ff3b5c"),
		"errorExtra": Color("#9e1936"),
		"colorfulError": Color("#ff3b5c"),
		"colorfulErrorExtra": Color("#9e1936")
	},
	{
		"name": "earthsong",
		"bg": Color("#26221e"),
		"main": Color("#6eb870"),
		"caret": Color("#f5b031"),
		"sub": Color("#34a4bf"),
		"subAlt": Color("#1b1815"),
		"text": Color("#ebd2b7"),
		"error": Color("#ff5c4d"),
		"errorExtra": Color("#99352c"),
		"colorfulError": Color("#ff5c4d"),
		"colorfulErrorExtra": Color("#99352c")
	},
	{
		"name": "ez_mode",
		"bg": Color("#0062bd"),
		"main": Color("#ff66d9"),
		"caret": Color("#ffe659"),
		"sub": Color("#369eff"),
		"subAlt": Color("#004f99"),
		"text": Color("#ffffff"),
		"error": Color("#e62958"),
		"errorExtra": Color("#8c1438"),
		"colorfulError": Color("#4ee858"),
		"colorfulErrorExtra": Color("#2b9e33")
	},
	{
		"name": "fleuriste",
		"bg": Color("#cbb89b"),
		"main": Color("#2f5247"),
		"caret": Color("#a64526"),
		"sub": Color("#7d6e56"),
		"subAlt": Color("#b8a486"),
		"text": Color("#12211c"),
		"error": Color("#b82525"),
		"errorExtra": Color("#661c2e"),
		"colorfulError": Color("#b82525"),
		"colorfulErrorExtra": Color("#661c2e")
	},
	{
		"name": "hammerhead",
		"bg": Color("#060c1c"),
		"main": Color("#4cd4be"),
		"caret": Color("#8ff5e5"),
		"sub": Color("#3d6c94"),
		"subAlt": Color("#0b172e"),
		"text": Color("#e4f2f7"),
		"error": Color("#ff4d5a"),
		"errorExtra": Color("#295275"),
		"colorfulError": Color("#ff4d5a"),
		"colorfulErrorExtra": Color("#295275")
	},
	{
		"name": "honey",
		"bg": Color("#362104"),
		"main": Color("#ffea38"),
		"caret": Color("#fff9d6"),
		"sub": Color("#a86d08"),
		"subAlt": Color("#261702"),
		"text": Color("#fff6cc"),
		"error": Color("#f03a3a"),
		"errorExtra": Color("#d98a00"),
		"colorfulError": Color("#f03a3a"),
		"colorfulErrorExtra": Color("#d98a00")
	},
	{
		"name": "husqy",
		"bg": Color("#0b0417"),
		"main": Color("#c78cff"),
		"caret": Color("#f2e3ff"),
		"sub": Color("#8f38eb"),
		"subAlt": Color("#170929"),
		"text": Color("#eee0ff"),
		"error": Color("#ff4258"),
		"errorExtra": Color("#6424a6"),
		"colorfulError": Color("#ff4258"),
		"colorfulErrorExtra": Color("#6424a6")
	},
	{
		"name": "joker",
		"bg": Color("#190d24"),
		"main": Color("#9be31e"),
		"caret": Color("#c5ff52"),
		"sub": Color("#8a68bd"),
		"subAlt": Color("#12081b"),
		"text": Color("#ece5f7"),
		"error": Color("#ff3b52"),
		"errorExtra": Color("#684396"),
		"colorfulError": Color("#ff3b52"),
		"colorfulErrorExtra": Color("#684396")
	},
	{
		"name": "laser",
		"bg": Color("#1b1438"),
		"main": Color("#00c8de"),
		"caret": Color("#d9ff3b"),
		"sub": Color("#5c4da1"),
		"subAlt": Color("#120d26"),
		"text": Color("#e1ecef"),
		"error": Color("#e61960"),
		"errorExtra": Color("#870d3b"),
		"colorfulError": Color("#e61960"),
		"colorfulErrorExtra": Color("#870d3b")
	},
	{
		"name": "lilac_mist",
		"bg": Color("#2b1931"),
		"main": Color("#e673b8"),
		"caret": Color("#ffb3e0"),
		"sub": Color("#9c79a8"),
		"subAlt": Color("#1f1124"),
		"text": Color("#f8edf6"),
		"error": Color("#ff4d5e"),
		"errorExtra": Color("#a63259"),
		"colorfulError": Color("#ff4d5e"),
		"colorfulErrorExtra": Color("#a63259")
	},
	{
		"name": "lime",
		"bg": Color("#111c17"),
		"main": Color("#9ef01a"),
		"caret": Color("#e0ff70"),
		"sub": Color("#457359"),
		"subAlt": Color("#0a120e"),
		"text": Color("#eef7f0"),
		"error": Color("#ff385c"),
		"errorExtra": Color("#9e1b36"),
		"colorfulError": Color("#ff385c"),
		"colorfulErrorExtra": Color("#9e1b36")
	},
	{
		"name": "matcha_moccha",
		"bg": Color("#331e14"),
		"main": Color("#82c963"),
		"caret": Color("#aee892"),
		"sub": Color("#bfa088"),
		"subAlt": Color("#24140d"),
		"text": Color("#f0e2d3"),
		"error": Color("#fa4834"),
		"errorExtra": Color("#9e5a3c"),
		"colorfulError": Color("#fa4834"),
		"colorfulErrorExtra": Color("#9e5a3c")
	},
	{
		"name": "matrix",
		"bg": Color("#030d04"),
		"main": Color("#24f016"),
		"caret": Color("#adffa6"),
		"sub": Color("#217d29"),
		"subAlt": Color("#071c09"),
		"text": Color("#d9ffd6"),
		"error": Color("#ff3b3b"),
		"errorExtra": Color("#145219"),
		"colorfulError": Color("#ff3b3b"),
		"colorfulErrorExtra": Color("#145219")
	},
	{
		"name": "menthol",
		"bg": Color("#0c3825"),
		"main": Color("#78f0c4"),
		"caret": Color("#ffffff"),
		"sub": Color("#3ec99c"),
		"subAlt": Color("#072619"),
		"text": Color("#ffffff"),
		"error": Color("#ff4757"),
		"errorExtra": Color("#00a878"),
		"colorfulError": Color("#ff4757"),
		"colorfulErrorExtra": Color("#00a878")
	},
	{
		"name": "miami",
		"bg": Color("#300e1e"),
		"main": Color("#0ce3dc"),
		"caret": Color("#9efad0"),
		"sub": Color("#9e2f54"),
		"subAlt": Color("#210914"),
		"text": Color("#f5eef1"),
		"error": Color("#ffd93d"),
		"errorExtra": Color("#ff4d88"),
		"colorfulError": Color("#ffd93d"),
		"colorfulErrorExtra": Color("#ff4d88")
	},
	{
		"name": "miami_nights",
		"bg": Color("#16161a"),
		"main": Color("#ff75b5"),
		"caret": Color("#5ce6ed"),
		"sub": Color("#46aeb5"),
		"subAlt": Color("#0d0d10"),
		"text": Color("#ffffff"),
		"error": Color("#ffcf48"),
		"errorExtra": Color("#a63268"),
		"colorfulError": Color("#ffcf48"),
		"colorfulErrorExtra": Color("#a63268")
	},
	{
		"name": "night_runner",
		"bg": Color("#131424"),
		"main": Color("#ffd23f"),
		"caret": Color("#48e5ff"),
		"sub": Color("#5d5499"),
		"subAlt": Color("#0b0c17"),
		"text": Color("#f2f2f7"),
		"error": Color("#ff335f"),
		"errorExtra": Color("#991738"),
		"colorfulError": Color("#ff335f"),
		"colorfulErrorExtra": Color("#991738")
	},
	{
		"name": "red_samurai",
		"bg": Color("#26080c"),
		"main": Color("#deb57e"),
		"caret": Color("#f5dec0"),
		"sub": Color("#752d37"),
		"subAlt": Color("#190407"),
		"text": Color("#eae2d8"),
		"error": Color("#ff4733"),
		"errorExtra": Color("#d98a2b"),
		"colorfulError": Color("#38c2db"),
		"colorfulErrorExtra": Color("#8c222e")
	},
	{
		"name": "retrocast",
		"bg": Color("#052e33"),
		"main": Color("#82dfe3"),
		"caret": Color("#f5df42"),
		"sub": Color("#379fa6"),
		"subAlt": Color("#031f22"),
		"text": Color("#ffffff"),
		"error": Color("#ff525a"),
		"errorExtra": Color("#187d85"),
		"colorfulError": Color("#ff525a"),
		"colorfulErrorExtra": Color("#187d85")
	},
	{
		"name": "slambook",
		"bg": Color("#161829"),
		"main": Color("#6ef77b"),
		"caret": Color("#ffe45e"),
		"sub": Color("#38b6ff"),
		"subAlt": Color("#0e101c"),
		"text": Color("#f5f7ff"),
		"error": Color("#ff3399"),
		"errorExtra": Color("#9e1960"),
		"colorfulError": Color("#ff3399"),
		"colorfulErrorExtra": Color("#9e1960")
	},
	{
		"name": "solarized_dark",
		"bg": Color("#041d26"),
		"main": Color("#3be8b0"),
		"caret": Color("#ffd166"),
		"sub": Color("#288c8a"),
		"subAlt": Color("#021218"),
		"text": Color("#f2efe6"),
		"error": Color("#ff4757"),
		"errorExtra": Color("#a32132"),
		"colorfulError": Color("#ff4757"),
		"colorfulErrorExtra": Color("#a32132")
	},
	{
		"name": "solarized_osaka",
		"bg": Color("#00151c"),
		"main": Color("#b8d41c"),
		"caret": Color("#38f5ff"),
		"sub": Color("#24a8b8"),
		"subAlt": Color("#00232e"),
		"text": Color("#f0ead8"),
		"error": Color("#d92b4b"),
		"errorExtra": Color("#82142b"),
		"colorfulError": Color("#d92b4b"),
		"colorfulErrorExtra": Color("#82142b")
	},
	{
		"name": "sonokai",
		"bg": Color("#1b1d24"),
		"main": Color("#a6e36b"),
		"caret": Color("#ffd45e"),
		"sub": Color("#66d9ef"),
		"subAlt": Color("#121318"),
		"text": Color("#f0f0f5"),
		"error": Color("#ff5268"),
		"errorExtra": Color("#a62639"),
		"colorfulError": Color("#ff5268"),
		"colorfulErrorExtra": Color("#a62639")
	},
	{
		"name": "strawberry",
		"bg": Color("#3d131c"),
		"main": Color("#ff9eb5"),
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
		"bg": Color("#0c110e"),
		"main": Color("#8bc957"),
		"caret": Color("#ebd078"),
		"sub": Color("#496b2e"),
		"subAlt": Color("#131c17"),
		"text": Color("#f2efd6"),
		"error": Color("#e85d48"),
		"errorExtra": Color("#9c4335"),
		"colorfulError": Color("#e85d48"),
		"colorfulErrorExtra": Color("#9c4335")
	},
	{
		"name": "terminal",
		"bg": Color("#121415"),
		"main": Color("#8ec91e"),
		"caret": Color("#b3ed37"),
		"sub": Color("#666b70"),
		"subAlt": Color("#1a1c1e"),
		"text": Color("#ebede4"),
		"error": Color("#e03838"),
		"errorExtra": Color("#4f5254"),
		"colorfulError": Color("#e03838"),
		"colorfulErrorExtra": Color("#4f5254")
	},
	{
		"name": "trance",
		"bg": Color("#02041f"),
		"main": Color("#ff3399"),
		"caret": Color("#ffffff"),
		"sub": Color("#5c72ad"),
		"subAlt": Color("#121942"),
		"text": Color("#ffffff"),
		"error": Color("#00e0bc"),
		"errorExtra": Color("#388f82"),
		"colorfulError": Color("#00e0bc"),
		"colorfulErrorExtra": Color("#388f82")
	},
	{
		"name": "vaporwave",
		"bg": Color("#aeb1ed"),
		"main": Color("#651c85"),
		"caret": Color("#009ec2"),
		"sub": Color("#248fb8"),
		"subAlt": Color("#989cd9"),
		"text": Color("#1b122e"),
		"error": Color("#d61f8a"),
		"errorExtra": Color("#4a2578"),
		"colorfulError": Color("#d61f8a"),
		"colorfulErrorExtra": Color("#4a2578")
	},
	{
		"name": "voc",
		"bg": Color("#1a0719"),
		"main": Color("#e3cca8"),
		"caret": Color("#f7ead4"),
		"sub": Color("#7a3373"),
		"subAlt": Color("#290c27"),
		"text": Color("#f0ece6"),
		"error": Color("#e64545"),
		"errorExtra": Color("#8c2b2b"),
		"colorfulError": Color("#e64545"),
		"colorfulErrorExtra": Color("#8c2b2b")
	},
	{
		"name": "wavez",
		"bg": Color("#0b1c26"),
		"main": Color("#5ef275"),
		"caret": Color("#4ef2ff"),
		"sub": Color("#2a859e"),
		"subAlt": Color("#061117"),
		"text": Color("#eaf7f0"),
		"error": Color("#ff475e"),
		"errorExtra": Color("#9e1e34"),
		"colorfulError": Color("#ff475e"),
		"colorfulErrorExtra": Color("#9e1e34")
	},
	{
		"name": "rgb",
		"bg": Color("#111113"),
		"main": Color("#e2e2e6"),
		"caret": Color("#ffffff"),
		"sub": Color("#525259"),
		"subAlt": Color("#1b1b1f"),
		"text": Color("#f5f5f7"),
		"error": Color("#ff3b4e"),
		"errorExtra": Color("#a62633"),
		"colorfulError": Color("#ff3b4e"),
		"colorfulErrorExtra": Color("#a62633")
	},
	{
		"name": "codeboy",
		"bg": Color("#000000"),
		"main": Color("#68e155"),
		"caret": Color("#56abf8"),
		"sub": Color("#4b5bab"),
		"subAlt": Color("#12182e"),
		"text": Color("#d4d6db"),
		"error": Color("#ff3859"),
		"errorExtra": Color("#9e1738"),
		"colorfulError": Color("#ff3859"),
		"colorfulErrorExtra": Color("#ee7fa7")
	}
]

var mouse_instance: Node
var music_player: AudioStreamPlayer
var music_bus_idx: int = -1
var music_lowpass_effect_idx: int = -1
var music_lowpass_filter: AudioEffectLowPassFilter
var music_tween: Tween
var _music_intro_stream: AudioStreamWAV
var _music_loop_stream: AudioStreamWAV
var _music_using_sample_mode: bool = false
var is_leaderboard_open: bool = false
var _was_leaderboard_open: bool = false
var _music_muffle_state: int = 0
var _tracked_leaderboards: Array[Node] = []
var current_theme_colors: Dictionary = {}
var current_mouse_color: Color = Color.WHITE
var color_tween: Tween

var _active_theme_lerps: Array = []
var _active_shadow_targets: Array = []
var _mouse_start_color: Color = Color.WHITE
var _mouse_target_color: Color = Color.WHITE
var _lerp_mouse_color: bool = false
var _last_theme_step_ms: int = 0

var _transition_canvas: CanvasLayer
var _transition_rect: ColorRect
var _scene_cache: Dictionary = {}
var _resolved_paths_cache: Dictionary = {}
var _level_info_cache: Dictionary = {}
var _regex_level_num: RegEx = RegEx.create_from_string("Level(\\d+)")
var _regex_level_title: RegEx = RegEx.create_from_string('level_title\\s*=\\s*"([^"]+)"')


func _setup_transition_overlay() -> void:
	if is_instance_valid(_transition_canvas):
		return
	_transition_canvas = CanvasLayer.new()
	_transition_canvas.layer = 210
	_transition_canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	_transition_canvas.visible = false

	_transition_rect = ColorRect.new()
	_transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transition_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_transition_rect.color = Color.BLACK
	_transition_rect.modulate.a = 0.0
	_transition_rect.process_mode = Node.PROCESS_MODE_ALWAYS

	_transition_canvas.add_child(_transition_rect)
	add_child(_transition_canvas)


func _setup_sfx_boost() -> void:
	var sfx_bus_idx: int = AudioServer.get_bus_index("SFX")
	if sfx_bus_idx != -1 and not is_zero_approx(SFX_BOOST_DB):
		AudioServer.set_bus_volume_db(sfx_bus_idx, AudioServer.get_bus_volume_db(sfx_bus_idx) + SFX_BOOST_DB)

	if is_inside_tree():
		var tree := get_tree()
		tree.node_added.connect(_on_node_added)
		_boost_existing_audio_nodes(tree.root)


func _boost_existing_audio_nodes(node: Node) -> void:
	_on_node_added(node)
	for child in node.get_children():
		_boost_existing_audio_nodes(child)


func _on_node_added(node: Node) -> void:
	if node is CanvasLayer or node is Control:
		if node.has_method("show_leaderboards_browser") or node.name == &"LevelCompleteUI":
			if not _tracked_leaderboards.has(node):
				_tracked_leaderboards.append(node)
		return

	if is_zero_approx(SFX_BOOST_DB):
		return

	if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
		if node == music_player or node.has_meta("_sfx_boosted"):
			return
		var lower_name: String = String(node.name).to_lower()
		if "music" in lower_name or "bgm" in lower_name:
			return
		if node.bus == &"Master":
			node.volume_db += SFX_BOOST_DB
			node.set_meta("_sfx_boosted", true)


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	load_lock()
	if theme_locked:
		load_shape()
		load_style()
		load_theme()
	else:
		_suppress_config_save = true
		current_shape_index = randi() % 4
		current_style = "default"
		pixelated = true
		save_style()
		current_theme_idx = randi() % themes.size()
		save_theme()
		_suppress_config_save = false
		_save_config()

	palette_canvas = CanvasLayer.new()
	palette_canvas.layer = 128

	var rect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)

	palette_shader = ShaderMaterial.new()
	palette_shader.shader = SHADER_PALETTE_SWAP
	rect.material = palette_shader

	palette_canvas.add_child(rect)
	add_child(palette_canvas)
	_setup_transition_overlay()
	_apply_display_settings()

	load_tutorial()
	load_last_played_level()
	load_last_game_mode()
	load_dash_trail()

	if not DisplayServer.is_touchscreen_available():
		var mouse_scene = load("res://Scenes/UI/mouse.tscn")
		if mouse_scene:
			mouse_instance = mouse_scene.instantiate()
			mouse_instance.process_mode = Node.PROCESS_MODE_ALWAYS
			if mouse_instance is CanvasLayer:
				mouse_instance.layer = 260
				add_child(mouse_instance)
			else:
				var mouse_canvas := CanvasLayer.new()
				mouse_canvas.name = "MouseCanvas"
				mouse_canvas.layer = 260
				mouse_canvas.process_mode = Node.PROCESS_MODE_ALWAYS
				mouse_canvas.add_child(mouse_instance)
				add_child(mouse_canvas)

	for key in BASE_REFERENCE_COLORS.keys():
		palette_shader.set_shader_parameter(BASE_SHADER_PARAMS[key], BASE_REFERENCE_COLORS[key])
		current_theme_colors[key] = BASE_REFERENCE_COLORS[key]

	var final_theme = get_theme_for_style(themes[current_theme_idx], current_style)

	for key in NEW_SHADER_PARAMS.keys():
		if final_theme.has(key):
			var col: Color = final_theme[key]
			palette_shader.set_shader_parameter(NEW_SHADER_PARAMS[key], col)
			current_theme_colors[key] = col

	if is_instance_valid(palette_shader):
		var do_hatch = is_hatch_theme()
		palette_shader.set_shader_parameter(&"hatch_theme", do_hatch)
		palette_shader.set_shader_parameter(&"hatch_lava", do_hatch)
		hatch_theme_changed.emit(do_hatch)

	if current_style == "default" and not pixelated and current_theme_colors.has("bg"):
		RenderingServer.set_default_clear_color(current_theme_colors["bg"])

	current_mouse_color = get_contrasting_cursor_color(final_theme)
	if mouse_instance and mouse_instance.has_method("set_cursor_color"):
		mouse_instance.set_cursor_color(current_mouse_color)

	_setup_music()
	_setup_sfx_boost()
	call_deferred(&"_precache_campaign_levels")


func _precache_campaign_levels() -> void:
	var paths_to_cache: Array[String] = []
	for extra_path in ["res://Scenes/Main.tscn", "res://Scenes/Levels/Tutorial.tscn", "res://Scenes/Levels/Infinite.tscn"]:
		if ResourceLoader.exists(extra_path):
			paths_to_cache.append(extra_path)
	for i in range(1, 12):
		var lvl_path := "res://Scenes/Levels/Level%d.tscn" % i
		if ResourceLoader.exists(lvl_path):
			paths_to_cache.append(lvl_path)

	for path in paths_to_cache:
		if _scene_cache.has(path):
			continue
		if is_scene_transitioning:
			while is_scene_transitioning:
				await get_tree().process_frame
		if _scene_cache.has(path):
			continue
		var req_err := ResourceLoader.load_threaded_request(path, "PackedScene", true, ResourceLoader.CACHE_MODE_REUSE)
		if req_err == OK:
			while true:
				if is_scene_transitioning:
					await get_tree().process_frame
					continue
				var status := ResourceLoader.load_threaded_get_status(path)
				if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					await get_tree().process_frame
				elif status == ResourceLoader.THREAD_LOAD_LOADED:
					var packed := ResourceLoader.load_threaded_get(path) as PackedScene
					if packed != null:
						_scene_cache[path] = packed
					break
				else:
					break
		await get_tree().process_frame

func set_leaderboard_open(open: bool) -> void:
	is_leaderboard_open = open

func _is_leaderboard_open() -> bool:
	if is_leaderboard_open:
		return true
	for i in range(_tracked_leaderboards.size() - 1, -1, -1):
		var lb := _tracked_leaderboards[i]
		if not is_instance_valid(lb):
			_tracked_leaderboards.remove_at(i)
		elif lb is CanvasItem:
			if lb.is_visible_in_tree():
				return true
		elif "visible" in lb and lb.visible:
			return true
	return false

func _is_on_main_menu() -> bool:
	if not is_inside_tree():
		return false
	var curr := get_tree().current_scene
	if not is_instance_valid(curr):
		return false
	var scene_path := curr.scene_file_path
	if not scene_path.is_empty():
		return not is_campaign_level_path(scene_path) and not ("Infinite" in scene_path)
	return "Main" in String(curr.name)

func _get_music_muffle_state(is_paused: bool, lb_open: bool) -> int:
	if lb_open:
		return 1
	if is_paused:
		return 2
	return 0

func _process(_delta: float) -> void:
	if not is_inside_tree():
		return
	var lb_open_now: bool = _is_leaderboard_open()
	if _was_leaderboard_open and not lb_open_now and _is_on_main_menu() and get_tree().paused:
		get_tree().paused = false
	_was_leaderboard_open = lb_open_now

	var paused_now: bool = get_tree().paused
	var target_state: int = _get_music_muffle_state(paused_now, lb_open_now)
	if target_state != _music_muffle_state:
		_music_muffle_state = target_state
		_apply_music_muffle_state(target_state)

func _setup_music() -> void:
	_music_intro_stream = load("res://Assets/Music/polyhop_Intro.wav") as AudioStreamWAV
	_music_loop_stream = load("res://Assets/Music/polyhop_Loop.wav") as AudioStreamWAV
	if not _music_intro_stream or not _music_loop_stream:
		return

	_music_loop_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_music_loop_stream.loop_begin = 0
	_music_loop_stream.loop_end = int(round(_music_loop_stream.get_length() * _music_loop_stream.mix_rate))

	music_player = AudioStreamPlayer.new()
	music_player.name = "MusicPlayer"
	music_player.process_mode = Node.PROCESS_MODE_ALWAYS
	music_player.volume_db = MUSIC_LAUNCH_START_DB
	music_player.set_meta("_sfx_boosted", true)

	_was_leaderboard_open = _is_leaderboard_open()
	var paused_now: bool = is_inside_tree() and get_tree().paused
	_music_muffle_state = _get_music_muffle_state(paused_now, _was_leaderboard_open)

	var target_db: float = MUSIC_VOLUME_DB
	if _music_muffle_state == 1:
		target_db = MUSIC_LEADERBOARD_VOLUME_DB
	elif _music_muffle_state == 2:
		target_db = MUSIC_PAUSED_VOLUME_DB

	if OS.has_feature("web"):
		_music_using_sample_mode = true
		music_player.bus = &"Master"
		if AudioServer.has_method(&"register_stream_as_sample"):
			AudioServer.register_stream_as_sample(_music_intro_stream)
			AudioServer.register_stream_as_sample(_music_loop_stream)
		if "playback_type" in music_player:
			music_player.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
		music_player.stream = _music_intro_stream
		music_player.finished.connect(_on_music_intro_finished, CONNECT_ONE_SHOT)
		add_child(music_player)
		music_player.play()
	else:
		_music_using_sample_mode = false
		music_bus_idx = AudioServer.get_bus_index("Music")
		if music_bus_idx == -1:
			music_bus_idx = AudioServer.bus_count
			AudioServer.add_bus(music_bus_idx)
			AudioServer.set_bus_name(music_bus_idx, "Music")
			AudioServer.set_bus_send(music_bus_idx, "Master")

		music_lowpass_filter = AudioEffectLowPassFilter.new()
		music_lowpass_filter.cutoff_hz = MUSIC_CUTOFF_NORMAL_HZ
		music_lowpass_filter.resonance = 0.5
		AudioServer.add_bus_effect(music_bus_idx, music_lowpass_filter)
		music_lowpass_effect_idx = AudioServer.get_bus_effect_count(music_bus_idx) - 1

		var playlist = AudioStreamPlaylist.new()
		playlist.stream_count = 2
		playlist.shuffle = false
		playlist.loop = true
		playlist.fade_time = 0.0
		playlist.set_list_stream(0, _music_intro_stream)
		playlist.set_list_stream(1, _music_loop_stream)

		music_player.bus = &"Music"
		music_player.stream = playlist
		add_child(music_player)
		music_player.play()

		if _music_muffle_state == 1:
			AudioServer.set_bus_effect_enabled(music_bus_idx, music_lowpass_effect_idx, true)
			music_lowpass_filter.cutoff_hz = MUSIC_CUTOFF_LEADERBOARD_HZ
			music_lowpass_filter.resonance = 0.52
		elif _music_muffle_state == 2:
			AudioServer.set_bus_effect_enabled(music_bus_idx, music_lowpass_effect_idx, true)
			music_lowpass_filter.cutoff_hz = MUSIC_CUTOFF_PAUSED_HZ
			music_lowpass_filter.resonance = 0.65
		else:
			AudioServer.set_bus_effect_enabled(music_bus_idx, music_lowpass_effect_idx, false)

	music_tween = create_tween()
	music_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	music_tween.tween_property(music_player, "volume_db", target_db, MUSIC_LAUNCH_FADE_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _on_music_intro_finished() -> void:
	if not is_instance_valid(music_player) or not _music_loop_stream:
		return
	music_player.stream = _music_loop_stream
	if "playback_type" in music_player:
		music_player.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
	music_player.play()

func _apply_music_muffle_state(state: int) -> void:
	if not is_instance_valid(music_player):
		return
	if music_tween and music_tween.is_running():
		music_tween.kill()

	var target_db: float = MUSIC_VOLUME_DB
	var target_cutoff: float = MUSIC_CUTOFF_NORMAL_HZ
	var target_res: float = 0.5
	if state == 1:
		target_db = MUSIC_LEADERBOARD_VOLUME_DB
		target_cutoff = MUSIC_CUTOFF_LEADERBOARD_HZ
		target_res = 0.52
	elif state == 2:
		target_db = MUSIC_PAUSED_VOLUME_DB
		target_cutoff = MUSIC_CUTOFF_PAUSED_HZ
		target_res = 0.65

	var has_filter: bool = (not _music_using_sample_mode) and music_bus_idx != -1 and music_lowpass_effect_idx != -1 and is_instance_valid(music_lowpass_filter)
	if has_filter and state != 0:
		AudioServer.set_bus_effect_enabled(music_bus_idx, music_lowpass_effect_idx, true)

	var current_cutoff: float = music_lowpass_filter.cutoff_hz if has_filter else MUSIC_CUTOFF_NORMAL_HZ
	var ease_dir := Tween.EASE_OUT if target_cutoff < current_cutoff else Tween.EASE_IN

	music_tween = create_tween()
	music_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	music_tween.set_parallel(true)
	music_tween.tween_property(music_player, "volume_db", target_db, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if has_filter:
		music_tween.tween_property(music_lowpass_filter, "cutoff_hz", target_cutoff, 0.28).set_trans(Tween.TRANS_EXPO).set_ease(ease_dir)
		music_tween.tween_property(music_lowpass_filter, "resonance", target_res, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if state == 0:
			music_tween.chain().tween_callback(func():
				if _music_muffle_state == 0 and music_bus_idx != -1 and music_lowpass_effect_idx != -1:
					AudioServer.set_bus_effect_enabled(music_bus_idx, music_lowpass_effect_idx, false)
			)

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

func pick_random_theme(instant: bool = false) -> void:
	if theme_locked:
		return
	if themes.size() <= 1:
		return
	var next_idx = randi() % themes.size()
	while next_idx == current_theme_idx:
		next_idx = randi() % themes.size()
	current_theme_idx = next_idx
	apply_theme(themes[current_theme_idx], instant)

func toggle_theme_lock() -> bool:
	theme_locked = !theme_locked
	save_lock()
	if theme_locked:
		_suppress_config_save = true
		save_shape()
		save_style()
		save_theme()
		_suppress_config_save = false
		_save_config()
	theme_lock_changed.emit(theme_locked)
	if is_palette_overlay_visible:
		_update_palette_overlay()
	return theme_locked

func get_contrasting_cursor_color(theme: Dictionary) -> Color:
	var bg_color = theme.get("bg", Color.BLACK)
	if bg_color.get_luminance() < 0.5:
		return Color.WHITE
	else:
		return Color.BLACK

func apply_theme(theme: Dictionary, instant: bool = false) -> void:
	if is_palette_overlay_visible:
		_update_palette_overlay()
	var final_theme = get_theme_for_style(theme, current_style)

	if color_tween and color_tween.is_running():
		color_tween.kill()

	var valid_shadow_nodes: Array = []
	_active_shadow_targets.clear()
	for tm in shadow_tilemaps:
		if is_instance_valid(tm):
			valid_shadow_nodes.append(tm)
			var target_mat = tm.material if ("material" in tm and tm.material is ShaderMaterial) else tm
			if not _active_shadow_targets.has(target_mat):
				_active_shadow_targets.append(target_mat)
	shadow_tilemaps = valid_shadow_nodes

	if is_instance_valid(palette_shader):
		var do_hatch = is_hatch_theme()
		palette_shader.set_shader_parameter(&"hatch_theme", do_hatch)
		palette_shader.set_shader_parameter(&"hatch_lava", do_hatch)
		hatch_theme_changed.emit(do_hatch)

	if instant:
		var has_shader: bool = is_instance_valid(palette_shader)
		var update_clear_col: bool = (current_style == "default" and not pixelated)
		for key in NEW_SHADER_PARAMS.keys():
			if final_theme.has(key):
				var target_col: Color = final_theme[key]
				var uniform_name: StringName = NEW_SHADER_PARAMS[key]
				current_theme_colors[key] = target_col
				if has_shader:
					palette_shader.set_shader_parameter(uniform_name, target_col)
				if update_clear_col and key == "bg":
					RenderingServer.set_default_clear_color(target_col)
				for target in _active_shadow_targets:
					if is_instance_valid(target):
						target.set_shader_parameter(uniform_name, target_col)
				theme_color_changed.emit(key, target_col)

		current_mouse_color = get_contrasting_cursor_color(final_theme)
		if is_instance_valid(mouse_instance) and mouse_instance.has_method("set_cursor_color"):
			mouse_instance.set_cursor_color(current_mouse_color)
		return

	_active_theme_lerps.clear()
	for key in NEW_SHADER_PARAMS.keys():
		if final_theme.has(key):
			var target_col: Color = final_theme[key]
			var start_col: Color = current_theme_colors.get(key, target_col)
			if not start_col.is_equal_approx(target_col):
				_active_theme_lerps.append([key, NEW_SHADER_PARAMS[key], start_col, target_col])
			else:
				current_theme_colors[key] = target_col

	_mouse_start_color = current_mouse_color
	_mouse_target_color = get_contrasting_cursor_color(final_theme)
	_lerp_mouse_color = is_instance_valid(mouse_instance) and mouse_instance.has_method("set_cursor_color") and not _mouse_start_color.is_equal_approx(_mouse_target_color)

	if _active_theme_lerps.is_empty() and not _lerp_mouse_color:
		return

	_last_theme_step_ms = 0
	color_tween = create_tween()
	color_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	color_tween.tween_method(_step_theme_transition, 0.0, 1.0, THEME_TRANSITION_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

func _step_theme_transition(progress: float) -> void:
	if progress > 0.0 and progress < 1.0:
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - _last_theme_step_ms < THEME_STEP_INTERVAL_MS:
			return
		_last_theme_step_ms = now_ms
	else:
		_last_theme_step_ms = Time.get_ticks_msec()

	var has_shader: bool = is_instance_valid(palette_shader)
	var update_clear_col: bool = (current_style == "default" and not pixelated)
	var has_shadows: bool = not _active_shadow_targets.is_empty()

	for entry in _active_theme_lerps:
		var color_key: String = entry[0]
		var uniform_name: StringName = entry[1]
		var c: Color = entry[2].lerp(entry[3], progress)
		current_theme_colors[color_key] = c
		if has_shader:
			palette_shader.set_shader_parameter(uniform_name, c)
		if update_clear_col and color_key == "bg":
			RenderingServer.set_default_clear_color(c)
		if has_shadows:
			for target in _active_shadow_targets:
				if is_instance_valid(target):
					target.set_shader_parameter(uniform_name, c)
		theme_color_changed.emit(color_key, c)

	if _lerp_mouse_color and is_instance_valid(mouse_instance):
		current_mouse_color = _mouse_start_color.lerp(_mouse_target_color, progress)
		mouse_instance.set_cursor_color(current_mouse_color)

var shadow_tilemaps: Array = []

func register_shadow_tilemap(tm) -> void:
	if not shadow_tilemaps.has(tm):
		shadow_tilemaps.append(tm)

	for key in BASE_SHADER_PARAMS.keys():
		tm.set_shader_parameter(BASE_SHADER_PARAMS[key], BASE_REFERENCE_COLORS[key])
		var color = current_theme_colors.get(key, BASE_REFERENCE_COLORS[key])
		tm.set_shader_parameter(NEW_SHADER_PARAMS[key], color)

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
	if _resolved_paths_cache.has(path):
		return _resolved_paths_cache[path]
	if path.begins_with("uid://"):
		var id = ResourceUID.text_to_id(path)
		if ResourceUID.has_id(id):
			var res_path = ResourceUID.get_id_path(id)
			if not res_path.is_empty():
				_resolved_paths_cache[path] = res_path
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
							_resolved_paths_cache[path] = full_p
							return full_p
				fn = dir.get_next()
	_resolved_paths_cache[path] = path
	return path

func is_campaign_level_path(path: String) -> bool:
	if path.is_empty() or "Infinite" in path:
		return false
	if path.contains("Scenes/Levels/Level") or path.contains("Scenes/Levels/Test"):
		return true
	return false

func _swap_to_packed_scene(packed_scene: PackedScene, fallback_path: String) -> void:
	get_tree().paused = false
	if packed_scene == null:
		get_tree().change_scene_to_file(fallback_path)
		await get_tree().process_frame
		return

	var old_scene := get_tree().current_scene
	if is_instance_valid(old_scene):
		old_scene.queue_free()
	await get_tree().process_frame

	var new_scene: Node = packed_scene.instantiate()
	await get_tree().process_frame

	get_tree().root.add_child(new_scene)
	get_tree().current_scene = new_scene
	await get_tree().process_frame

func change_scene_smooth(target_path: String, duration: float = 0.45, use_cache: bool = true, is_reload: bool = false) -> void:
	if is_scene_transitioning:
		return
	is_scene_transitioning = true

	if not is_instance_valid(_transition_canvas):
		_setup_transition_overlay()

	target_path = resolve_scene_path(target_path)
	var is_campaign_level = is_campaign_level_path(target_path) and not is_reload
	var cache_mode = ResourceLoader.CACHE_MODE_REUSE if use_cache else ResourceLoader.CACHE_MODE_IGNORE

	var has_cached: bool = use_cache and _scene_cache.has(target_path)
	var threaded_started: bool = false
	if not has_cached:
		threaded_started = (ResourceLoader.load_threaded_request(target_path, "PackedScene", true, cache_mode) == OK)

	_transition_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_transition_rect.color = current_theme_colors.get("bg", Color.BLACK)
	_transition_rect.modulate.a = 0.0
	_transition_canvas.visible = true

	var fade_in = create_tween()
	fade_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_in.tween_property(_transition_rect, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await fade_in.finished

	var packed_scene: PackedScene = null
	if has_cached:
		packed_scene = _scene_cache[target_path]
	else:
		if not threaded_started:
			threaded_started = (ResourceLoader.load_threaded_request(target_path, "PackedScene", true, cache_mode) == OK)
		if threaded_started:
			while true:
				var status = ResourceLoader.load_threaded_get_status(target_path)
				if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					await get_tree().process_frame
				elif status == ResourceLoader.THREAD_LOAD_LOADED:
					packed_scene = ResourceLoader.load_threaded_get(target_path) as PackedScene
					break
				else:
					break
		if packed_scene == null:
			packed_scene = ResourceLoader.load(target_path, "PackedScene", cache_mode) as PackedScene
		if packed_scene != null:
			_scene_cache[target_path] = packed_scene

	if is_campaign_level and not theme_locked:
		pick_random_theme(true)
	_transition_rect.color = current_theme_colors.get("bg", Color.BLACK)

	await _swap_to_packed_scene(packed_scene, target_path)

	if is_campaign_level:
		var info = get_level_info(target_path)
		var lvl_num = info.get("number", "")
		var lvl_title = info.get("title", "")
		if not lvl_num.is_empty() or not lvl_title.is_empty():
			var is_paper = (current_style == "paper")
			var font = FONT_PAPER if is_paper else FONT_PIXEL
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
					num_lbl.material = MAT_PAPER_TEXT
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
					title_lbl.material = MAT_PAPER_TEXT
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

			_transition_canvas.add_child(container)

			if SFX_DASH:
				var snd = AudioStreamPlayer.new()
				snd.stream = SFX_DASH
				snd.pitch_scale = randf_range(1.65, 1.85)
				snd.volume_db = -19.0
				snd.set_meta("_sfx_boosted", true)
				_transition_canvas.add_child(snd)
				snd.play()
				snd.finished.connect(snd.queue_free)

			container.position.y = base_y - 3.0
			var tw_in = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tw_in.set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw_in.tween_property(container, "modulate:a", 1.0, 0.30)
			tw_in.tween_property(container, "position:y", base_y, 0.30)
			await tw_in.finished

			var total_wait_time = 0.65
			var elapsed = 0.0
			while elapsed < total_wait_time:
				await get_tree().process_frame
				elapsed += get_process_delta_time()
				if Input.is_anything_pressed():
					break

			if is_instance_valid(container):
				var tw_out = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
				tw_out.set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
				tw_out.tween_property(container, "modulate:a", 0.0, 0.25)
				tw_out.tween_property(container, "position:y", base_y + 2.0, 0.25)
				await tw_out.finished
				container.queue_free()

	var fade_out = create_tween()
	fade_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_out.tween_property(_transition_rect, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await fade_out.finished

	_transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transition_canvas.visible = false
	is_scene_transitioning = false

func reload_scene_smooth(duration: float = 0.25) -> void:
	var curr_scene = get_tree().current_scene
	var curr_path = curr_scene.scene_file_path if is_instance_valid(curr_scene) else level_path
	if not curr_path.is_empty():
		change_scene_smooth(curr_path, duration, true, true)
		return
	if is_scene_transitioning:
		return
	is_scene_transitioning = true

	if not is_instance_valid(_transition_canvas):
		_setup_transition_overlay()

	_transition_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_transition_rect.color = current_theme_colors.get("bg", Color.BLACK)
	_transition_rect.modulate.a = 0.0
	_transition_canvas.visible = true

	var fade_in = create_tween()
	fade_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_in.tween_property(_transition_rect, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await fade_in.finished

	get_tree().paused = false
	get_tree().reload_current_scene()

	await get_tree().process_frame

	_transition_rect.color = current_theme_colors.get("bg", Color.BLACK)

	var fade_out = create_tween()
	fade_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_out.tween_property(_transition_rect, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await fade_out.finished

	_transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transition_canvas.visible = false
	is_scene_transitioning = false

func play_level_start_transition(duration: float = 0.45) -> void:
	if is_scene_transitioning:
		return
	is_scene_transitioning = true

	if not is_instance_valid(_transition_canvas):
		_setup_transition_overlay()

	_transition_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_transition_rect.color = current_theme_colors.get("bg", Color.BLACK)
	_transition_rect.modulate.a = 1.0
	_transition_canvas.visible = true

	await get_tree().process_frame

	var fade_out = create_tween()
	fade_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_out.tween_property(_transition_rect, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await fade_out.finished

	_transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transition_canvas.visible = false
	is_scene_transitioning = false

func get_level_info(path: String) -> Dictionary:
	if _level_info_cache.has(path):
		return _level_info_cache[path]

	var m = _regex_level_num.search(path)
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
			var m_title = _regex_level_title.search(content)
			if m_title:
				title_str = m_title.get_string(1)

	var result := {
		"number": num_str,
		"title": title_str
	}
	_level_info_cache[path] = result
	return result
