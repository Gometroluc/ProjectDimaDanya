class_name LevelTimerHUD extends CanvasLayer

@onready var timer_box: PanelContainer = $TimerBox
@onready var timer_label: Label = $TimerBox/TimerLabel

func _ready() -> void:
	layer = 148
	_update_style()
	var global = get_node_or_null("/root/Global")
	if is_instance_valid(global):
		if global.has_signal("style_changed"):
			global.style_changed.connect(func(_s): _update_style())
		if global.has_signal("theme_color_changed"):
			global.theme_color_changed.connect(func(_k, _c): _update_style())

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
	else:
		timer_label.material = null
		timer_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		timer_label.add_theme_font_override("font", preload("res://Fonts/Desert 6.ttf"))
		timer_label.add_theme_font_size_override("font_size", 16)
		timer_label.add_theme_color_override("font_color", c_col)

func set_time(time_sec: float) -> void:
	if is_instance_valid(timer_label):
		timer_label.text = LootLockerManager.format_time_sec(time_sec)
