class_name LevelTimerHUD extends CanvasLayer

@onready var timer_box: PanelContainer = $TimerBox
@onready var timer_label: Label = $TimerBox/TimerLabel

var current_time_text: String = "00:00.00"
var _last_time_sec: float = 0.0

func _ready() -> void:
	layer = 148
	if is_instance_valid(timer_label):
		timer_label.draw.connect(_on_timer_label_draw)
		timer_label.custom_minimum_size = Vector2(30, 11)
	if is_instance_valid(timer_box):
		timer_box.custom_minimum_size = Vector2(34, 13)
	_update_style()
	set_time(0.0)
	var global = get_node_or_null("/root/Global")
	if is_instance_valid(global):
		if global.has_signal("style_changed"):
			global.style_changed.connect(func(_s): _update_style())
		if global.has_signal("theme_color_changed"):
			global.theme_color_changed.connect(func(_k, _c): _update_style())

func _on_timer_label_draw() -> void:
	var global = get_node_or_null("/root/Global")
	var is_paper = is_instance_valid(global) and "current_style" in global and global.current_style == "paper"
	if is_paper or not is_instance_valid(timer_label):
		return
	var font = preload("res://Fonts/Desert 6.ttf")
	var c_col = Color("#66d9ef")
	if is_instance_valid(global) and "current_theme_colors" in global:
		c_col = global.current_theme_colors.get("caret", Color("#66d9ef"))
	var total_w = 30.0
	var start_x = int((timer_label.size.x - total_w) * 0.5)
	var y = int((timer_label.size.y - font.get_height(16)) * 0.5) + font.get_ascent(16)
	var offsets = [0, 4, 8, 11, 15, 19, 22, 26]
	for i in range(mini(current_time_text.length(), offsets.size())):
		var c = current_time_text[i]
		var x = start_x + offsets[i]
		timer_label.draw_string(font, Vector2(x, y), c, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, c_col)

func _update_style() -> void:
	if not is_instance_valid(timer_label):
		return
	var global = get_node_or_null("/root/Global")
	var is_paper = is_instance_valid(global) and "current_style" in global and global.current_style == "paper"
	var is_hatched = is_instance_valid(global) and ((global.has_method("is_hatch_theme") and global.is_hatch_theme()) or ("current_style" in global and global.current_style == "hatched"))

	timer_label.remove_theme_color_override("font_shadow_color")
	timer_label.remove_theme_constant_override("shadow_offset_x")
	timer_label.remove_theme_constant_override("shadow_offset_y")

	var bg_col = Color(0.15294118, 0.15686275, 0.13333334, 1.0)
	if is_instance_valid(global) and "current_theme_colors" in global:
		bg_col = global.current_theme_colors.get("bg", bg_col)

	var c_col = Color("#66d9ef")
	if is_instance_valid(global) and "current_theme_colors" in global:
		c_col = global.current_theme_colors.get("caret", Color("#66d9ef"))

	if is_instance_valid(timer_box):
		if is_hatched:
			var sb = StyleBoxFlat.new()
			sb.bg_color = bg_col
			sb.corner_radius_top_left = 2
			sb.corner_radius_top_right = 2
			sb.corner_radius_bottom_left = 2
			sb.corner_radius_bottom_right = 2
			sb.content_margin_left = 2
			sb.content_margin_right = 2
			sb.content_margin_top = 0
			sb.content_margin_bottom = 0
			timer_box.add_theme_stylebox_override("panel", sb)
		else:
			var empty_sb = StyleBoxEmpty.new()
			timer_box.add_theme_stylebox_override("panel", empty_sb)

	if is_paper:
		timer_label.material = null
		timer_label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		timer_label.add_theme_font_override("font", preload("res://Fonts/FirstTimeWriting.ttf"))
		timer_label.add_theme_font_size_override("font_size", 9)
		timer_label.add_theme_color_override("font_color", Color(0.18, 0.16, 0.22, 1.0))
		timer_label.text = current_time_text
	else:
		timer_label.material = null
		timer_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		timer_label.add_theme_font_override("font", preload("res://Fonts/Desert 6.ttf"))
		timer_label.add_theme_font_size_override("font_size", 16)
		timer_label.add_theme_color_override("font_color", c_col)
		timer_label.text = ""
		timer_label.queue_redraw()

func set_time(time_sec: float) -> void:
	_last_time_sec = time_sec
	current_time_text = LootLockerManager.format_time_sec(time_sec)
	if not is_instance_valid(timer_label):
		return
	var global = get_node_or_null("/root/Global")
	var is_paper = is_instance_valid(global) and "current_style" in global and global.current_style == "paper"
	if is_paper:
		timer_label.text = current_time_text
	else:
		timer_label.text = ""
		timer_label.queue_redraw()
