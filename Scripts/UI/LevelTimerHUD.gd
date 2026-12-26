class_name LevelTimerHUD extends CanvasLayer

@onready var timer_box: PanelContainer = $TimerBox
@onready var timer_label: Label = $TimerBox/TimerLabel

const BOUNCE_OFFSET_Y: float = -2.0
const BOUNCE_UP_TIME: float = 0.05
const BOUNCE_DOWN_TIME: float = 0.14

var current_time_text: String = "00:00.00"
var _last_time_sec: float = 0.0
var is_points_mode: bool = false
var _last_points: int = 0
var _pop_tween: Tween = null
var _box_y_offset: float = 0.0

var _bonus_label: Label = null
var _bonus_text: String = ""
var _bonus_tween: Tween = null
var _bonus_color: Color = Color.WHITE

func _ready() -> void:
	layer = 148
	if is_instance_valid(timer_label):
		timer_label.draw.connect(_on_timer_label_draw)

	_bonus_label = Label.new()
	_bonus_label.name = "BonusLabel"
	_bonus_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bonus_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_bonus_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bonus_label.visible = false
	_bonus_label.modulate.a = 0.0
	_bonus_label.draw.connect(_on_bonus_label_draw)
	add_child(_bonus_label)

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

func _get_bonus_color() -> Color:
	var global = get_node_or_null("/root/Global")
	var is_paper: bool = is_instance_valid(global) and "current_style" in global and global.current_style == "paper"
	if is_paper:
		return Color("#222f3e")
	var tree: SceneTree = get_tree()
	var player: Node = tree.get_first_node_in_group("player") if tree else null
	if is_instance_valid(player):
		if "player_color" in player and player.get("player_color") is Color:
			return player.get("player_color")
		if "visuals" in player and is_instance_valid(player.get("visuals")):
			var vis_node: Node = player.get("visuals")
			for child in vis_node.get_children():
				if child is Polygon2D and child.visible:
					return child.color
	if is_instance_valid(global) and "current_theme_colors" in global:
		return global.current_theme_colors.get("main", Color.WHITE)
	return Color.WHITE

func _on_theme_color_changed(key: String, color: Color) -> void:
	if key == "caret":
		if is_instance_valid(timer_label):
			timer_label.add_theme_color_override("font_color", color)
			timer_label.queue_redraw()
	elif key == "main":
		var global = get_node_or_null("/root/Global")
		var is_paper = is_instance_valid(global) and "current_style" in global and global.current_style == "paper"
		if not is_paper and is_instance_valid(_bonus_label):
			_bonus_color = color
			_bonus_label.add_theme_color_override("font_color", _bonus_color)
			_bonus_label.queue_redraw()
	elif key == "bg":
		if is_instance_valid(timer_box):
			var sb = timer_box.get_theme_stylebox("panel")
			if sb is StyleBoxFlat:
				sb.bg_color = color
		if is_instance_valid(_bonus_label):
			var bsb = _bonus_label.get_theme_stylebox("normal")
			if bsb is StyleBoxFlat:
				bsb.bg_color = color

func _apply_box_y_offset(dy: float) -> void:
	_box_y_offset = dy
	if not is_instance_valid(timer_box):
		return
	var global = get_node_or_null("/root/Global")
	var is_paper = is_instance_valid(global) and "current_style" in global and global.current_style == "paper"
	var applied_dy: float = dy if is_paper else round(dy)
	var h: float = timer_box.custom_minimum_size.y
	timer_box.offset_top = 2.0 + applied_dy
	timer_box.offset_bottom = 2.0 + h + applied_dy

func _reset_score_bounce() -> void:
	if _pop_tween and _pop_tween.is_valid():
		_pop_tween.kill()
	if is_instance_valid(timer_box):
		timer_box.scale = Vector2.ONE
	_apply_box_y_offset(0.0)

func _play_score_bounce() -> void:
	var global = get_node_or_null("/root/Global")
	var is_hatched = is_instance_valid(global) and ((global.has_method("is_hatch_theme") and global.is_hatch_theme()) or ("current_style" in global and global.current_style == "hatched"))
	if is_hatched:
		_reset_score_bounce()
		return
	if _pop_tween and _pop_tween.is_valid():
		_pop_tween.kill()
	_pop_tween = create_tween()
	_pop_tween.tween_method(_apply_box_y_offset, 0.0, BOUNCE_OFFSET_Y, BOUNCE_UP_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pop_tween.tween_method(_apply_box_y_offset, BOUNCE_OFFSET_Y, 0.0, BOUNCE_DOWN_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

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
	_apply_box_y_offset(_box_y_offset)

func _get_score_right_offset() -> float:
	if not is_instance_valid(timer_label) or not is_instance_valid(timer_box):
		return 0.0
	var global = get_node_or_null("/root/Global")
	var is_paper = is_instance_valid(global) and "current_style" in global and global.current_style == "paper"
	var is_hatched = is_instance_valid(global) and ((global.has_method("is_hatch_theme") and global.is_hatch_theme()) or ("current_style" in global and global.current_style == "hatched"))

	if is_hatched:
		return timer_box.offset_right

	var box_w: float = timer_box.offset_right - timer_box.offset_left
	if is_paper:
		var font: Font = preload("res://Fonts/FirstTimeWriting.ttf")
		var text_w: float = font.get_string_size(current_time_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		if timer_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
			return timer_box.offset_left + (box_w + text_w) * 0.5
		elif timer_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			return timer_box.offset_right
		return timer_box.offset_left + text_w

	var str_w: int = maxi(current_time_text.length() * 4 - 1, 3)
	var sx: int = int((box_w - str_w) * 0.5)
	return timer_box.offset_left + sx + str_w

func _update_bonus_label_layout() -> void:
	if not is_instance_valid(_bonus_label) or not is_instance_valid(timer_box):
		return
	var global = get_node_or_null("/root/Global")
	var is_paper = is_instance_valid(global) and "current_style" in global and global.current_style == "paper"
	var is_hatched = is_instance_valid(global) and ((global.has_method("is_hatch_theme") and global.is_hatch_theme()) or ("current_style" in global and global.current_style == "hatched"))

	var right_x: float = _get_score_right_offset()
	var gap: float = 2.0 if is_hatched else 3.0
	var h: float = 9.0 if is_hatched else 11.0
	var bonus_w: float = 0.0
	if is_paper:
		var font: Font = preload("res://Fonts/FirstTimeWriting.ttf")
		bonus_w = ceil(font.get_string_size(_bonus_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x) + 2.0
	else:
		var str_w: int = maxi(_bonus_text.length() * 4 - 1, 3)
		bonus_w = float(str_w) + (2.0 if is_hatched else 0.0)

	_bonus_label.anchor_left = 0.5
	_bonus_label.anchor_right = 0.5
	_bonus_label.anchor_top = 0.0
	_bonus_label.anchor_bottom = 0.0
	_bonus_label.offset_left = right_x + gap
	_bonus_label.offset_right = right_x + gap + bonus_w
	_bonus_label.offset_top = 2.0
	_bonus_label.offset_bottom = 2.0 + h
	_bonus_label.custom_minimum_size = Vector2(bonus_w, h)
	_bonus_label.size = Vector2(bonus_w, h)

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

func _on_bonus_label_draw() -> void:
	var global = get_node_or_null("/root/Global")
	var is_paper = is_instance_valid(global) and "current_style" in global and global.current_style == "paper"
	var is_hatched = is_instance_valid(global) and ((global.has_method("is_hatch_theme") and global.is_hatch_theme()) or ("current_style" in global and global.current_style == "hatched"))
	if is_paper or not is_instance_valid(_bonus_label) or _bonus_text.is_empty():
		return
	var font = preload("res://Fonts/Desert 6.ttf")
	var y = int((_bonus_label.size.y - font.get_height(16)) * 0.5) + font.get_ascent(16)
	var sx: int = 1 if is_hatched else 0
	var char_w: int = 4
	for i in range(_bonus_text.length()):
		var ch = _bonus_text[i]
		_bonus_label.draw_string(font, Vector2(sx + i * char_w, y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, _bonus_color)

func _update_style() -> void:
	if not is_instance_valid(timer_label):
		return
	var global = get_node_or_null("/root/Global")
	var is_paper = is_instance_valid(global) and "current_style" in global and global.current_style == "paper"
	var is_hatched = is_instance_valid(global) and ((global.has_method("is_hatch_theme") and global.is_hatch_theme()) or ("current_style" in global and global.current_style == "hatched"))

	_refresh_box_dimensions()
	_bonus_color = _get_bonus_color()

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

	if is_instance_valid(_bonus_label):
		if is_hatched:
			var bsb = StyleBoxFlat.new()
			bsb.bg_color = bg_col
			bsb.corner_radius_top_left = 1
			bsb.corner_radius_top_right = 1
			bsb.corner_radius_bottom_left = 1
			bsb.corner_radius_bottom_right = 1
			bsb.content_margin_left = 1
			bsb.content_margin_right = 1
			bsb.content_margin_top = 0
			bsb.content_margin_bottom = 0
			_bonus_label.add_theme_stylebox_override("normal", bsb)
		else:
			_bonus_label.add_theme_stylebox_override("normal", StyleBoxEmpty.new())

		if is_paper:
			_bonus_label.material = preload("res://Assets/Textures/Paper/mat_paper_text.tres")
			_bonus_label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			_bonus_label.add_theme_font_override("font", preload("res://Fonts/FirstTimeWriting.ttf"))
			_bonus_label.add_theme_font_size_override("font_size", 9)
			_bonus_label.add_theme_color_override("font_color", _bonus_color)
			_bonus_label.text = _bonus_text
		else:
			_bonus_label.material = null
			_bonus_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_bonus_label.add_theme_font_override("font", preload("res://Fonts/Desert 6.ttf"))
			_bonus_label.add_theme_font_size_override("font_size", 16)
			_bonus_label.add_theme_color_override("font_color", _bonus_color)
			_bonus_label.text = ""
			_bonus_label.queue_redraw()

		if _bonus_label.visible:
			_update_bonus_label_layout()

func show_bonus_popup(text_str: String) -> void:
	if not is_instance_valid(_bonus_label) or text_str.is_empty():
		return
	var global = get_node_or_null("/root/Global")
	var is_paper = is_instance_valid(global) and "current_style" in global and global.current_style == "paper"
	_bonus_color = _get_bonus_color()
	_bonus_text = text_str
	_update_bonus_label_layout()
	_bonus_label.add_theme_color_override("font_color", _bonus_color)
	if is_paper:
		_bonus_label.text = _bonus_text
	else:
		_bonus_label.text = ""
		_bonus_label.queue_redraw()

	if _bonus_tween and _bonus_tween.is_valid():
		_bonus_tween.kill()
	_bonus_label.visible = true
	_bonus_label.modulate.a = 0.0
	_bonus_tween = create_tween()
	_bonus_tween.tween_property(_bonus_label, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_bonus_tween.tween_interval(0.45)
	_bonus_tween.tween_property(_bonus_label, "modulate:a", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_bonus_tween.tween_callback(_hide_bonus_label)

func _hide_bonus_label() -> void:
	_bonus_text = ""
	if is_instance_valid(_bonus_label):
		_bonus_label.visible = false
		_bonus_label.modulate.a = 0.0
		_bonus_label.text = ""
		_bonus_label.queue_redraw()

func _clear_bonus_popup() -> void:
	if _bonus_tween and _bonus_tween.is_valid():
		_bonus_tween.kill()
	_hide_bonus_label()

func set_time(time_sec: float) -> void:
	var mode_changed = is_points_mode
	is_points_mode = false
	if mode_changed:
		_clear_bonus_popup()
		_reset_score_bounce()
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
	var prev_len = current_time_text.length()
	var prev_points = _last_points
	var delta_pts = pts - prev_points
	var mode_changed = not is_points_mode
	is_points_mode = true
	_last_points = pts
	current_time_text = str(pts)
	var gained = (pts > prev_points and pts > 0)

	var global = get_node_or_null("/root/Global")
	var is_hatched = is_instance_valid(global) and ((global.has_method("is_hatch_theme") and global.is_hatch_theme()) or ("current_style" in global and global.current_style == "hatched"))

	if mode_changed or (is_hatched and current_time_text.length() != prev_len):
		_refresh_box_dimensions()

	if pts == 0:
		_reset_score_bounce()
		_clear_bonus_popup()
	elif not mode_changed and gained:
		_play_score_bounce()

	if not is_instance_valid(timer_label):
		return
	var is_paper = is_instance_valid(global) and "current_style" in global and global.current_style == "paper"
	if is_paper:
		timer_label.text = current_time_text
	else:
		timer_label.text = ""
		timer_label.queue_redraw()

	if not mode_changed and delta_pts > 1 and pts > 0:
		show_bonus_popup("+%d" % delta_pts)
	elif is_instance_valid(_bonus_label) and _bonus_label.visible:
		_update_bonus_label_layout()
