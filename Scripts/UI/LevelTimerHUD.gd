class_name LevelTimerHUD extends CanvasLayer

@onready var timer_box: PanelContainer = $TimerBox
@onready var timer_label: Label = $TimerBox/TimerLabel

var current_time_text: String = "00:00.00"
var _last_time_sec: float = 0.0
var is_points_mode: bool = false
var _last_points: int = 0
var _pop_tween: Tween = null

func _ready() -> void:
	layer = 148
	if is_instance_valid(timer_label):
		timer_label.draw.connect(_on_timer_label_draw)
	_update_style()
	set_time(0.0)
	var global = get_node_or_null("/root/Global")
	if is_instance_valid(global):
		if global.has_signal("style_changed"):
			global.style_changed.connect(func(_s): _update_style())
		if global.has_signal("theme_color_changed"):
			global.theme_color_changed.connect(_on_theme_color_changed)
		if global.has_signal("hatch_theme_changed"):
			global.hatch_theme_changed.connect(func(_h): _update_style())

func _on_theme_color_changed(key: String, color: Color) -> void:
	if key == "caret":
		if is_instance_valid(timer_label):
			timer_label.add_theme_color_override("font_color", color)
			timer_label.queue_redraw()
	elif key == "bg":
		if is_instance_valid(timer_box):
			var sb = timer_box.get_theme_stylebox("panel")
			if sb is StyleBoxFlat:
				sb.bg_color = color

func _refresh_box_dimensions() -> void:
	if not is_instance_valid(timer_label) or not is_instance_valid(timer_box):
		return
	var global = get_node_or_null("/root/Global")
	var is_hatched = is_instance_valid(global) and ((global.has_method("is_hatch_theme") and global.is_hatch_theme()) or ("current_style" in global and global.current_style == "hatched"))
	if is_points_mode:
		var str_w = maxi(current_time_text.length() * 4 - 1, 3)
		var w = float(str_w) if is_hatched else 24.0
		var h = 9.0 if is_hatched else 11.0
		timer_label.custom_minimum_size = Vector2(w, h)
		var box_w = w + 2.0
		timer_box.custom_minimum_size = Vector2(box_w, h)
		var l_off = -floor(box_w * 0.5)
		var r_off = l_off + box_w
		timer_box.offset_left = l_off
		timer_box.offset_right = r_off
		timer_box.offset_top = 2.0
		timer_box.offset_bottom = 2.0 + h
	else:
		var w = 29.0 if is_hatched else 32.0
		var h = 9.0 if is_hatched else 11.0
		timer_label.custom_minimum_size = Vector2(w, h)
		var box_w = w + 2.0
		timer_box.custom_minimum_size = Vector2(box_w, h)
		if is_hatched:
			timer_box.offset_left = -15.0
			timer_box.offset_right = 16.0
		else:
			var half_w = box_w * 0.5
			timer_box.offset_left = -half_w
			timer_box.offset_right = half_w
		timer_box.offset_top = 2.0
		timer_box.offset_bottom = 2.0 + h

func _on_timer_label_draw() -> void:
	var global = get_node_or_null("/root/Global")
	var is_paper = is_instance_valid(global) and "current_style" in global and global.current_style == "paper"
	if is_paper or not is_instance_valid(timer_label):
		return
	var font = preload("res://Fonts/Desert 6.ttf")
	var c_col = Color("#66d9ef")
	if is_instance_valid(global) and "current_theme_colors" in global:
		c_col = global.current_theme_colors.get("caret", Color("#66d9ef"))
	var y = int((timer_label.size.y - font.get_height(16)) * 0.5) + font.get_ascent(16)
	if is_points_mode:
		var char_w = 4
		var str_w = maxi(current_time_text.length() * 4 - 1, 3)
		var sx = int((timer_label.size.x - str_w) * 0.5)
		for i in range(current_time_text.length()):
			var ch = current_time_text[i]
			timer_label.draw_string(font, Vector2(sx + i * char_w, y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, c_col)
		return
	var total_w = 29.0
	var start_x = int((timer_label.size.x - total_w) * 0.5)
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

	_refresh_box_dimensions()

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
			sb.corner_radius_top_left = 1
			sb.corner_radius_top_right = 1
			sb.corner_radius_bottom_left = 1
			sb.corner_radius_bottom_right = 1
			sb.content_margin_left = 1
			sb.content_margin_right = 1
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
	var mode_changed = is_points_mode
	is_points_mode = false
	if mode_changed:
		_refresh_box_dimensions()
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

func set_points(pts: int) -> void:
	var mode_changed = not is_points_mode
	is_points_mode = true
	if mode_changed:
		_refresh_box_dimensions()
	var gained = (pts > _last_points and pts > 0)
	_last_points = pts
	current_time_text = str(pts)
	var global = get_node_or_null("/root/Global")
	var is_hatched = is_instance_valid(global) and ((global.has_method("is_hatch_theme") and global.is_hatch_theme()) or ("current_style" in global and global.current_style == "hatched"))
	if is_instance_valid(timer_box):
		if is_hatched:
			if _pop_tween and _pop_tween.is_valid():
				_pop_tween.kill()
			timer_box.scale = Vector2.ONE
		elif gained:
			timer_box.pivot_offset = timer_box.size * 0.5
			if _pop_tween and _pop_tween.is_valid():
				_pop_tween.kill()
			_pop_tween = create_tween()
			_pop_tween.tween_property(timer_box, "scale", Vector2(1.22, 1.22), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_pop_tween.tween_property(timer_box, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	if not is_instance_valid(timer_label):
		return
	var is_paper = is_instance_valid(global) and "current_style" in global and global.current_style == "paper"
	if is_paper:
		timer_label.text = current_time_text
	else:
		timer_label.text = ""
		timer_label.queue_redraw()
