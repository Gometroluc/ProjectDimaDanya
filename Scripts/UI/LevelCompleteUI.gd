class_name LevelCompleteUI
extends CanvasLayer

signal next_level_pressed
signal retry_pressed
signal menu_pressed
signal view_closed

@onready var background: Panel = $Background
@onready var title_label: Label = $MarginContainer/MainLayout/LeftCol/TitleLabel
@onready var subtitle_label: Label = $MarginContainer/MainLayout/LeftCol/SubTitleLabel
@onready var time_header: Label = $MarginContainer/MainLayout/LeftCol/TimeHeader
@onready var time_label: Label = $MarginContainer/MainLayout/LeftCol/TimeLabel
@onready var status_label: Label = $MarginContainer/MainLayout/LeftCol/StatusLabel
@onready var btn_next: Button = $MarginContainer/MainLayout/LeftCol/ButtonsContainer/BtnNext
@onready var btn_retry: Button = $MarginContainer/MainLayout/LeftCol/ButtonsContainer/BtnRetry
@onready var btn_menu: Button = $MarginContainer/MainLayout/LeftCol/ButtonsContainer/BtnMenu
@onready var btn_back: Button = $MarginContainer/MainLayout/LeftCol/ButtonsContainer/BtnBack

@onready var leaderboard_header: Label = $MarginContainer/MainLayout/RightCol/LeaderboardHeader
@onready var header_row: HBoxContainer = $MarginContainer/MainLayout/RightCol/HeaderRow
@onready var hdr_rank: Label = $MarginContainer/MainLayout/RightCol/HeaderRow/HdrRank
@onready var hdr_name: Label = $MarginContainer/MainLayout/RightCol/HeaderRow/HdrName
@onready var hdr_time: Label = $MarginContainer/MainLayout/RightCol/HeaderRow/HdrTime
@onready var leaderboard_box: PanelContainer = $MarginContainer/MainLayout/RightCol/LeaderboardBox
@onready var scroll_container: ScrollContainer = $MarginContainer/MainLayout/RightCol/LeaderboardBox/ScrollContainer
@onready var rows_container: VBoxContainer = $MarginContainer/MainLayout/RightCol/LeaderboardBox/ScrollContainer/RowsContainer
@onready var margin_container: MarginContainer = $MarginContainer
@onready var selection: Control = get_node_or_null("Selection")

var current_leaderboard_key: String = "level_1"
var current_time_ms: int = 0
var next_scene_path: String = ""
var is_view_only: bool = false
var is_final_screen: bool = false
var is_showing_total: bool = false
var on_close_callback: Callable = Callable()

var _cached_items: Array = []
var _cached_is_fallback: bool = false
var anim_tween: Tween = null
var is_transitioning_out: bool = false

var is_browsing: bool = false
var is_points_board: bool = false
var browsing_index: int = 0
var _board_cache: Dictionary = {}
var _browse_req_counter: int = 0
var nav_row: HBoxContainer = null
var btn_prev_board: Button = null
var btn_next_board: Button = null
var _touch_start_pos: Vector2 = Vector2.ZERO
var _touch_tracking: bool = false

var _button_borders: Dictionary = {}
var _wave_phase: float = 0.0
var _btn_focus_color: Color = Color("#66d9ef")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 150
	visible = false
	_setup_nav_header()
	if is_instance_valid(background):
		background.modulate.a = 0.0
	if is_instance_valid(margin_container):
		margin_container.modulate.a = 0.0

	if is_instance_valid(header_row) and not header_row.has_node("HeaderSpacer"):
		var spacer = Control.new()
		spacer.name = "HeaderSpacer"
		spacer.custom_minimum_size = Vector2(3, 0)
		header_row.add_child(spacer)
		header_row.move_child(spacer, 0)

	var all_btns: Array[Button] = [btn_next, btn_retry, btn_menu, btn_back]
	for btn in all_btns:
		if is_instance_valid(btn) and "enable_slide" in btn:
			btn.enable_slide = true

	_setup_button_borders()

	if is_instance_valid(btn_next):
		btn_next.pressed.connect(_on_next_pressed)
	if is_instance_valid(btn_retry):
		btn_retry.pressed.connect(_on_retry_pressed)
	if is_instance_valid(btn_menu):
		btn_menu.pressed.connect(_on_menu_pressed)
	if is_instance_valid(btn_back):
		btn_back.pressed.connect(_on_back_pressed)

	var global = get_node_or_null("/root/Global")
	if is_instance_valid(global):
		if global.has_signal("theme_color_changed"):
			global.theme_color_changed.connect(_on_theme_color_changed)
		if global.has_signal("style_changed"):
			global.style_changed.connect(_on_style_changed)

	_apply_theme_colors()

func _process(delta: float) -> void:
	if not visible:
		return
	_wave_phase += 2.6 * delta
	if _wave_phase > TAU:
		_wave_phase -= TAU
	_sync_button_borders()

func _generate_wavy_rect(hw: float, hh: float, r: float, amp: float, wave_len: float, phase: float) -> PackedVector2Array:
	r = clampf(r, 0.0, minf(hw, hh))
	var straight_w: float = 2.0 * (hw - r)
	var straight_h: float = 2.0 * (hh - r)
	var corner_arc: float = 0.5 * PI * r
	var perimeter: float = 2.0 * straight_w + 2.0 * straight_h + 4.0 * corner_arc
	var num_waves: int = maxi(4, roundi(perimeter / wave_len))
	var total_samples: int = num_waves * 8
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(total_samples):
		var t: float = float(i) / float(total_samples)
		var s: float = t * perimeter
		var wave_val: float = amp * sin(t * float(num_waves) * TAU + phase)
		var p: Vector2 = Vector2.ZERO
		var n: Vector2 = Vector2.ZERO
		if s < straight_w:
			p = Vector2(-hw + r + s, -hh)
			n = Vector2(0, -1)
		elif s < straight_w + corner_arc:
			var cs: float = s - straight_w
			var ang: float = -PI * 0.5 + (cs / corner_arc) * (PI * 0.5)
			n = Vector2(cos(ang), sin(ang))
			p = Vector2(hw - r, -hh + r) + n * r
		elif s < straight_w + corner_arc + straight_h:
			var ss: float = s - (straight_w + corner_arc)
			p = Vector2(hw, -hh + r + ss)
			n = Vector2(1, 0)
		elif s < straight_w + 2.0 * corner_arc + straight_h:
			var cs: float = s - (straight_w + corner_arc + straight_h)
			var ang: float = (cs / corner_arc) * (PI * 0.5)
			n = Vector2(cos(ang), sin(ang))
			p = Vector2(hw - r, hh - r) + n * r
		elif s < 2.0 * straight_w + 2.0 * corner_arc + straight_h:
			var ss: float = s - (straight_w + 2.0 * corner_arc + straight_h)
			p = Vector2(hw - r - ss, hh)
			n = Vector2(0, 1)
		elif s < 2.0 * straight_w + 3.0 * corner_arc + straight_h:
			var cs: float = s - (2.0 * straight_w + 2.0 * corner_arc + straight_h)
			var ang: float = PI * 0.5 + (cs / corner_arc) * (PI * 0.5)
			n = Vector2(cos(ang), sin(ang))
			p = Vector2(-hw + r, hh - r) + n * r
		elif s < 2.0 * straight_w + 3.0 * corner_arc + 2.0 * straight_h:
			var ss: float = s - (2.0 * straight_w + 3.0 * corner_arc + straight_h)
			p = Vector2(-hw, hh - r - ss)
			n = Vector2(-1, 0)
		else:
			var cs: float = s - (2.0 * straight_w + 3.0 * corner_arc + 2.0 * straight_h)
			var ang: float = PI + (cs / corner_arc) * (PI * 0.5)
			n = Vector2(cos(ang), sin(ang))
			p = Vector2(-hw + r, -hh + r) + n * r
		pts.append(p + n * wave_val)
	return pts

func _setup_button_borders() -> void:
	var all_btns: Array[Button] = [btn_next, btn_retry, btn_menu, btn_back]
	for btn in all_btns:
		if not is_instance_valid(btn):
			continue
		if "spinning_edges" in btn:
			btn.spinning_edges = true
		if btn.has_method("_update_polygon_size"):
			btn._update_polygon_size()
		var line: Line2D = _button_borders.get(btn) as Line2D
		if not is_instance_valid(line):
			line = Line2D.new()
			line.name = "ButtonBorder"
			line.closed = true
			line.width = 1.0
			line.joint_mode = Line2D.LINE_JOINT_ROUND
			line.z_index = 2
			btn.add_child(line)
			_button_borders[btn] = line
	_sync_button_borders()

func _sync_button_borders() -> void:
	var global: Node = get_node_or_null("/root/Global")
	var is_paper: bool = is_instance_valid(global) and ("current_style" in global) and global.current_style == "paper"
	for btn in _button_borders.keys():
		if not is_instance_valid(btn):
			continue
		var line: Line2D = _button_borders[btn] as Line2D
		if not is_instance_valid(line):
			continue
		var focused: bool = btn.has_focus() or btn.is_hovered()
		line.visible = btn.visible and focused
		if not line.visible:
			continue
		line.antialiased = is_paper
		line.default_color = _btn_focus_color
		var poly: Polygon2D = btn.get_node_or_null("Polygon") as Polygon2D
		if is_instance_valid(poly) and poly.polygon.size() > 0:
			line.position = poly.position
			line.points = poly.polygon
		else:
			var hw: float = maxf(btn.size.x, btn.custom_minimum_size.x) * 0.5
			var hh: float = maxf(btn.size.y, btn.custom_minimum_size.y) * 0.5
			line.position = Vector2(hw, hh)
			line.points = _generate_wavy_rect(hw, hh, 4.0, 1.4, 7.5, _wave_phase)

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if is_browsing:
		if event.is_action_pressed("ui_left") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_A or event.keycode == KEY_LEFT)):
			_change_browsing_board(-1)
			get_viewport().set_input_as_handled()
			return
		elif event.is_action_pressed("ui_right") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_D or event.keycode == KEY_RIGHT)):
			_change_browsing_board(1)
			get_viewport().set_input_as_handled()
			return
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_RIGHT:
				_change_browsing_board(-1)
				get_viewport().set_input_as_handled()
				return
			elif event.button_index == MOUSE_BUTTON_WHEEL_LEFT:
				_change_browsing_board(1)
				get_viewport().set_input_as_handled()
				return
		elif event is InputEventScreenTouch:
			if event.pressed:
				_touch_start_pos = event.position
				_touch_tracking = true
			else:
				if _touch_tracking:
					_touch_tracking = false
					var swipe_delta = event.position - _touch_start_pos
					if abs(swipe_delta.x) > 24.0 and abs(swipe_delta.x) > abs(swipe_delta.y) * 1.3:
						if swipe_delta.x < 0:
							_change_browsing_board(1)
						else:
							_change_browsing_board(-1)
						get_viewport().set_input_as_handled()
						return

	elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") or (event is InputEventJoypadMotion and abs(event.axis_value) > 0.45):
		_ensure_button_focus()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_2:
			var global = get_node_or_null("/root/Global")
			if is_instance_valid(global) and global.has_method("cycle_theme"):
				global.cycle_theme()
			get_viewport().set_input_as_handled()
			return
		elif event.keycode == KEY_3:
			var global = get_node_or_null("/root/Global")
			if is_instance_valid(global) and global.has_method("toggle_style"):
				global.toggle_style()
			get_viewport().set_input_as_handled()
			return
		elif is_view_only and (event.keycode == KEY_ESCAPE or event.keycode == KEY_P or event.is_action_pressed("ui_cancel")):
			close_view()
			get_viewport().set_input_as_handled()
			return
		elif event.keycode == KEY_W or event.keycode == KEY_S or event.keycode == KEY_UP or event.keycode == KEY_DOWN or event.keycode == KEY_TAB:
			_ensure_button_focus()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE:
		var global = get_node_or_null("/root/Global")
		if is_instance_valid(global) and global.has_method("toggle_style"):
			global.toggle_style()
		get_viewport().set_input_as_handled()
		return

func _ensure_button_focus() -> void:
	var cur_foc = get_viewport().gui_get_focus_owner()
	if not is_instance_valid(cur_foc):
		var target_btn: Button = null
		if is_instance_valid(btn_next) and btn_next.visible:
			target_btn = btn_next
		elif is_instance_valid(btn_retry) and btn_retry.visible:
			target_btn = btn_retry
		elif is_instance_valid(btn_back) and btn_back.visible:
			target_btn = btn_back
		elif is_instance_valid(btn_menu) and btn_menu.visible:
			target_btn = btn_menu
		if is_instance_valid(target_btn):
			target_btn.grab_focus()

func _on_theme_color_changed(_key: String, _color: Color) -> void:
	_apply_theme_colors()
	_update_rows_colors()

func _on_style_changed(_new_style: String) -> void:
	_apply_theme_colors()
	if not visible:
		return
	if is_instance_valid(rows_container):
		rows_container.modulate.a = 1.0
	if _cached_is_fallback:
		_render_fallback()
	elif not _cached_items.is_empty():
		_render_rows(_cached_items)

func _update_rows_colors() -> void:
	if not is_instance_valid(rows_container):
		return
	var global = get_node_or_null("/root/Global")
	var is_paper = is_instance_valid(global) and "current_style" in global and global.current_style == "paper"
	var c_accent = Color("#66d9ef")
	if is_instance_valid(global) and "current_theme_colors" in global:
		c_accent = global.current_theme_colors.get("caret", Color("#66d9ef"))
	for row_panel in rows_container.get_children():
		if not is_instance_valid(row_panel) or not row_panel.has_meta("is_me"):
			continue
		var is_me = row_panel.get_meta("is_me")
		if not is_paper and is_me:
			var sb = row_panel.get_theme_stylebox("panel")
			if sb is StyleBoxFlat:
				sb.bg_color = Color(c_accent.r, c_accent.g, c_accent.b, 0.18)
				sb.border_color = c_accent
			if row_panel.get_child_count() > 0:
				var row = row_panel.get_child(0)
				if is_instance_valid(row):
					for lbl in row.get_children():
						if lbl is Label:
							lbl.add_theme_color_override("font_color", c_accent)

func _apply_theme_colors() -> void:
	var global = get_node_or_null("/root/Global")
	var is_paper = is_instance_valid(global) and "current_style" in global and global.current_style == "paper"

	var target_font = preload("res://Fonts/FirstTimeWriting.ttf") if is_paper else preload("res://Fonts/Desert 6.ttf")
	var target_size = 9 if is_paper else 16
	var target_filter = CanvasItem.TEXTURE_FILTER_LINEAR if is_paper else CanvasItem.TEXTURE_FILTER_NEAREST

	var c_accent = Color("#66d9ef")
	var c_title = Color("#66d9ef")
	var c_text = Color.WHITE
	var c_sub = Color("#aaaaaa")
	var c_box_border = Color(0.2, 0.2, 0.25, 0.6)

	if is_paper:
		c_title = Color(0.85, 0.22, 0.18, 1.0)
		c_accent = Color(0.18, 0.35, 0.72, 1.0)
		c_text = Color(0.88, 0.86, 0.90, 1.0)
		c_sub = Color(0.72, 0.70, 0.76, 1.0)
		c_box_border = Color(0.65, 0.62, 0.72, 0.55)
		_btn_focus_color = c_accent
	else:
		if is_instance_valid(global) and "current_theme_colors" in global:
			c_accent = global.current_theme_colors.get("caret", Color("#66d9ef"))
			c_title = c_accent
			var raw_sub = global.current_theme_colors.get("sub", Color("#9e9eb0"))
			if raw_sub.get_luminance() < 0.45:
				c_sub = raw_sub.lerp(Color.WHITE, 0.55)
			else:
				c_sub = raw_sub
			if c_sub.get_luminance() < 0.42:
				c_sub = Color("#a4a8b8")
			c_box_border = Color(c_accent.r, c_accent.g, c_accent.b, 0.3)
		_btn_focus_color = c_accent

	for btn in [btn_next, btn_retry, btn_menu, btn_back]:
		if is_instance_valid(btn):
			if "spinning_edges" in btn:
				btn.spinning_edges = true
			if btn.has_method("_update_style") and is_instance_valid(global) and "current_style" in global:
				btn._update_style(global.current_style)
	_sync_button_borders()

	var labels = [title_label, subtitle_label, time_header, time_label, status_label, leaderboard_header, hdr_rank, hdr_name, hdr_time]
	for lbl in labels:
		if is_instance_valid(lbl):
			lbl.material = null
			lbl.texture_filter = target_filter
			lbl.add_theme_font_override("font", target_font)
			lbl.add_theme_font_size_override("font_size", target_size)
			lbl.remove_theme_color_override("font_shadow_color")
			lbl.remove_theme_constant_override("shadow_offset_x")
			lbl.remove_theme_constant_override("shadow_offset_y")

	if is_instance_valid(title_label):
		title_label.add_theme_color_override("font_color", c_title)
	if is_instance_valid(subtitle_label):
		subtitle_label.add_theme_color_override("font_color", c_text)
	if is_instance_valid(time_header):
		time_header.add_theme_color_override("font_color", c_sub)
	if is_instance_valid(time_label):
		time_label.add_theme_color_override("font_color", c_text)
	if is_instance_valid(status_label):
		status_label.add_theme_color_override("font_color", c_accent)
	if is_instance_valid(leaderboard_header):
		leaderboard_header.add_theme_color_override("font_color", c_accent)
	if is_instance_valid(hdr_rank):
		hdr_rank.add_theme_color_override("font_color", c_sub)
	if is_instance_valid(hdr_name):
		hdr_name.add_theme_color_override("font_color", c_sub)
	if is_instance_valid(hdr_time):
		hdr_time.add_theme_color_override("font_color", c_sub)

	if is_instance_valid(btn_prev_board):
		btn_prev_board.material = null
		btn_prev_board.texture_filter = target_filter
		btn_prev_board.add_theme_font_override("font", target_font)
		btn_prev_board.add_theme_font_size_override("font_size", target_size)
		btn_prev_board.add_theme_color_override("font_color", c_sub)
		btn_prev_board.add_theme_color_override("font_hover_color", c_accent)
		btn_prev_board.add_theme_color_override("font_pressed_color", c_accent)

	if is_instance_valid(btn_next_board):
		btn_next_board.material = null
		btn_next_board.texture_filter = target_filter
		btn_next_board.add_theme_font_override("font", target_font)
		btn_next_board.add_theme_font_size_override("font_size", target_size)
		btn_next_board.add_theme_color_override("font_color", c_sub)
		btn_next_board.add_theme_color_override("font_hover_color", c_accent)
		btn_next_board.add_theme_color_override("font_pressed_color", c_accent)

	if is_instance_valid(leaderboard_box):
		var sb = StyleBoxFlat.new()
		if is_paper:
			sb.bg_color = Color(0.12, 0.125, 0.105, 0.4)
			sb.border_width_left = 1
			sb.border_width_top = 1
			sb.border_width_right = 1
			sb.border_width_bottom = 1
			sb.border_color = c_box_border
		else:
			sb.bg_color = Color(0.04, 0.04, 0.06, 0.85)
			sb.border_width_left = 1
			sb.border_width_top = 1
			sb.border_width_right = 1
			sb.border_width_bottom = 1
			sb.border_color = c_box_border
		leaderboard_box.add_theme_stylebox_override("panel", sb)

func _animate_entrance(focus_target: Control) -> void:
	if anim_tween and anim_tween.is_valid():
		anim_tween.kill()

	var vp = get_viewport()
	if is_instance_valid(vp):
		var curr_focus = vp.gui_get_focus_owner()
		if is_instance_valid(curr_focus):
			curr_focus.release_focus()

	if is_instance_valid(selection):
		selection.visible = false

	if is_instance_valid(background):
		background.modulate.a = 0.0

	if is_instance_valid(margin_container):
		margin_container.modulate.a = 0.0
		margin_container.position.y = 6.0

	visible = true
	_sync_button_borders()

	anim_tween = create_tween()
	anim_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	anim_tween.set_parallel(true)

	if is_instance_valid(background):
		anim_tween.tween_property(background, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	if is_instance_valid(margin_container):
		anim_tween.tween_property(margin_container, "modulate:a", 1.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		anim_tween.tween_property(margin_container, "position:y", 0.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	anim_tween.chain().tween_callback(func():
		if is_instance_valid(focus_target) and focus_target.visible:
			focus_target.grab_focus()
	)

func _setup_nav_header() -> void:
	if is_instance_valid(nav_row):
		return
	if not is_instance_valid(leaderboard_header):
		return
	var right_col = leaderboard_header.get_parent()
	if not is_instance_valid(right_col):
		return

	nav_row = HBoxContainer.new()
	nav_row.name = "NavHeaderRow"
	nav_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_row.alignment = BoxContainer.ALIGNMENT_CENTER
	nav_row.add_theme_constant_override("separation", 4)

	var empty_sb = StyleBoxEmpty.new()

	btn_prev_board = Button.new()
	btn_prev_board.name = "BtnPrevBoard"
	btn_prev_board.text = "<"
	btn_prev_board.flat = true
	btn_prev_board.focus_mode = Control.FOCUS_NONE
	btn_prev_board.custom_minimum_size = Vector2(24, 20)
	btn_prev_board.add_theme_stylebox_override("normal", empty_sb)
	btn_prev_board.add_theme_stylebox_override("pressed", empty_sb)
	btn_prev_board.add_theme_stylebox_override("hover", empty_sb)
	btn_prev_board.add_theme_stylebox_override("focus", empty_sb)
	btn_prev_board.pressed.connect(func(): _change_browsing_board(-1))

	btn_next_board = Button.new()
	btn_next_board.name = "BtnNextBoard"
	btn_next_board.text = ">"
	btn_next_board.flat = true
	btn_next_board.focus_mode = Control.FOCUS_NONE
	btn_next_board.custom_minimum_size = Vector2(24, 20)
	btn_next_board.add_theme_stylebox_override("normal", empty_sb)
	btn_next_board.add_theme_stylebox_override("pressed", empty_sb)
	btn_next_board.add_theme_stylebox_override("hover", empty_sb)
	btn_next_board.add_theme_stylebox_override("focus", empty_sb)
	btn_next_board.pressed.connect(func(): _change_browsing_board(1))

	var header_idx = leaderboard_header.get_index()
	right_col.remove_child(leaderboard_header)

	leaderboard_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leaderboard_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	nav_row.add_child(btn_prev_board)
	nav_row.add_child(leaderboard_header)
	nav_row.add_child(btn_next_board)

	right_col.add_child(nav_row)
	right_col.move_child(nav_row, header_idx)

	btn_prev_board.visible = false
	btn_next_board.visible = false

func show_complete(level_name: String, time_sec: float, l_key: String, next_path: String = "", is_final: bool = false, lvl_title: String = "") -> void:
	_setup_nav_header()
	is_browsing = false
	is_points_board = false
	if is_instance_valid(btn_prev_board):
		btn_prev_board.visible = false
	if is_instance_valid(btn_next_board):
		btn_next_board.visible = false
	is_transitioning_out = false
	is_view_only = false
	is_final_screen = is_final
	is_showing_total = false
	on_close_callback = Callable()
	get_tree().paused = true
	current_leaderboard_key = l_key
	next_scene_path = next_path
	current_time_ms = int(time_sec * 1000.0)

	if current_time_ms > 0:
		var global = get_node_or_null("/root/Global")
		if is_instance_valid(global) and global.has_method("record_level_time"):
			global.record_level_time(current_leaderboard_key, current_time_ms)

	_apply_theme_colors()

	if is_instance_valid(leaderboard_header):
		leaderboard_header.text = "leaderboard"
	if is_instance_valid(hdr_time):
		hdr_time.text = "time"
	if is_instance_valid(title_label):
		title_label.text = level_name.to_lower()
	if is_instance_valid(subtitle_label):
		if not lvl_title.strip_edges().is_empty():
			subtitle_label.text = lvl_title.strip_edges().to_lower()
		else:
			subtitle_label.text = "complete"
	if is_instance_valid(time_header):
		time_header.text = "time"
	if is_instance_valid(time_label):
		time_label.text = LootLockerManager.format_time_sec(time_sec)
	if is_instance_valid(status_label):
		status_label.text = "submitting..."

	if is_instance_valid(btn_next):
		btn_next.visible = is_final_screen or not next_scene_path.is_empty()
		if not next_scene_path.is_empty():
			var n_info = Global.get_level_info(next_scene_path) if Global.has_method("get_level_info") else {}
			var n_num = n_info.get("number", "")
			if not n_num.is_empty():
				btn_next.text = "next: " + n_num.replace("level ", "lvl ")
			else:
				btn_next.text = "next"
		else:
			btn_next.text = "next"
	if is_instance_valid(btn_retry):
		btn_retry.visible = true
	if is_instance_valid(btn_menu):
		btn_menu.visible = true
	if is_instance_valid(btn_back):
		btn_back.visible = false

	_sync_button_borders()
	var primary_btn = btn_next if (is_instance_valid(btn_next) and btn_next.visible) else btn_retry

	_clear_rows()
	_animate_entrance(primary_btn)

	if current_time_ms <= 0:
		if is_instance_valid(status_label):
			status_label.text = "invalid time"
		_load_leaderboard()
		return

	var self_ref = weakref(self)
	LootLockerManager.submit_score(current_leaderboard_key, current_time_ms, func(success: bool, rank: int, _score: int):
		var ui = self_ref.get_ref()
		if not is_instance_valid(ui) or not ui.is_inside_tree():
			return
		ui._on_score_submitted_for_complete(success, rank)
	)

func _on_score_submitted_for_complete(success: bool, rank: int) -> void:
	if not is_inside_tree() or is_showing_total or is_browsing or is_transitioning_out:
		return
	if success and is_instance_valid(status_label):
		status_label.text = "rank #" + str(rank)
	elif is_instance_valid(status_label):
		status_label.text = "offline"
	_load_leaderboard()

func show_infinite_complete(points: int) -> void:
	_setup_nav_header()
	is_browsing = false
	is_points_board = true
	if is_instance_valid(btn_prev_board):
		btn_prev_board.visible = false
	if is_instance_valid(btn_next_board):
		btn_next_board.visible = false
	is_transitioning_out = false
	is_view_only = false
	is_final_screen = false
	is_showing_total = false
	on_close_callback = Callable()
	get_tree().paused = true
	current_leaderboard_key = "infinite"
	next_scene_path = ""
	current_time_ms = points

	if points > 0:
		var global = get_node_or_null("/root/Global")
		if is_instance_valid(global) and global.has_method("record_infinite_score"):
			global.record_infinite_score(points)

	_apply_theme_colors()

	if is_instance_valid(leaderboard_header):
		leaderboard_header.text = "infinite"
	if is_instance_valid(hdr_time):
		hdr_time.text = "pts"
	if is_instance_valid(title_label):
		title_label.text = "infinite"
	if is_instance_valid(subtitle_label):
		subtitle_label.text = "survived"
	if is_instance_valid(time_header):
		time_header.text = "points"
	if is_instance_valid(time_label):
		time_label.text = str(points) + (" pt" if points == 1 else " pts")
	if is_instance_valid(status_label):
		status_label.text = "submitting..."

	if is_instance_valid(btn_next):
		btn_next.visible = false
	if is_instance_valid(btn_retry):
		btn_retry.visible = true
	if is_instance_valid(btn_menu):
		btn_menu.visible = true
	if is_instance_valid(btn_back):
		btn_back.visible = false

	_sync_button_borders()
	_clear_rows()
	_animate_entrance(btn_retry)

	if points <= 0:
		if is_instance_valid(status_label):
			status_label.text = "0 pts"
		_load_leaderboard()
		return

	var self_ref = weakref(self)
	LootLockerManager.submit_score("infinite", points, func(success: bool, rank: int, _score: int):
		var ui = self_ref.get_ref()
		if not is_instance_valid(ui) or not ui.is_inside_tree():
			return
		ui._on_infinite_score_submitted(success, rank)
	)

func _on_infinite_score_submitted(success: bool, rank: int) -> void:
	if not is_inside_tree() or is_showing_total or is_browsing or is_transitioning_out:
		return
	if success and is_instance_valid(status_label):
		status_label.text = "rank #" + str(maxi(1, rank))
	elif is_instance_valid(status_label):
		status_label.text = "offline"
	_load_leaderboard()

func _get_level_number(key: String) -> int:
	var regex = RegEx.create_from_string("level_(\\d+)")
	var m = regex.search(key)
	if m:
		return int(m.get_string(1))
	return 11

func show_total_leaderboard() -> void:
	_setup_nav_header()
	is_browsing = false
	is_points_board = false
	if is_instance_valid(btn_prev_board):
		btn_prev_board.visible = false
	if is_instance_valid(btn_next_board):
		btn_next_board.visible = false
	is_showing_total = true
	is_view_only = false
	get_tree().paused = true

	_apply_theme_colors()

	if is_instance_valid(hdr_time):
		hdr_time.text = "time"
	if is_instance_valid(title_label):
		title_label.text = "polyhop"
	if is_instance_valid(subtitle_label):
		subtitle_label.text = "all levels completed"
	if is_instance_valid(time_header):
		time_header.text = "total time"
	if is_instance_valid(time_label):
		time_label.text = "--:--.--"
	if is_instance_valid(status_label):
		status_label.text = "calculating..."
	if is_instance_valid(leaderboard_header):
		leaderboard_header.text = "total fastest"

	if is_instance_valid(btn_next):
		btn_next.visible = false
	if is_instance_valid(btn_retry):
		btn_retry.visible = true
	if is_instance_valid(btn_menu):
		btn_menu.visible = true
	if is_instance_valid(btn_back):
		btn_back.visible = false

	_sync_button_borders()
	_clear_rows()
	_create_message_row("loading total leaderboard...")

	var primary_btn = btn_menu if is_instance_valid(btn_menu) else btn_retry
	_animate_entrance(primary_btn)

	var all_keys: Array = []
	var final_num = _get_level_number(current_leaderboard_key)
	if final_num <= 0:
		final_num = 11
	for i in range(1, final_num + 1):
		all_keys.append("level_" + str(i))

	var self_ref = weakref(self)
	LootLockerManager.get_total_fastest_leaderboard(all_keys, func(success: bool, items: Array):
		var ui = self_ref.get_ref()
		if not is_instance_valid(ui) or not ui.is_inside_tree():
			return
		ui._on_total_leaderboard_loaded(success, items)
	)

func _on_total_leaderboard_loaded(success: bool, items: Array) -> void:
	if not is_inside_tree() or not is_showing_total or is_browsing or is_transitioning_out:
		return
	_clear_rows()
	if not success:
		if is_instance_valid(status_label):
			status_label.text = "offline"
		_create_message_row("could not load total leaderboard")
		return

	if items.is_empty():
		if is_instance_valid(status_label):
			status_label.text = "none"
		_create_message_row("no players completed all levels")
		return

	_render_rows(items)

	var my_id = LootLockerManager.player_id
	var my_name = LootLockerManager.player_name
	var found_my_item = null
	for it in items:
		var mid = int(it.get("member_id", 0))
		var p_dict = it.get("player", {})
		var pn = p_dict.get("name", "") if p_dict is Dictionary else ""
		if (my_id > 0 and mid == my_id) or (not my_name.is_empty() and pn == my_name):
			found_my_item = it
			break

	if found_my_item != null:
		var total_ms = int(found_my_item.get("score", 0))
		var rank = int(found_my_item.get("rank", 1))
		if is_instance_valid(time_label):
			time_label.text = LootLockerManager.format_time_ms(total_ms)
		if is_instance_valid(status_label):
			status_label.text = "rank #" + str(rank)
	else:
		if is_instance_valid(time_label):
			time_label.text = "--:--.--"
		if is_instance_valid(status_label):
			status_label.text = "incomplete"

func show_view_only(level_name: String, l_key: String, on_close: Callable = Callable()) -> void:
	_setup_nav_header()
	is_browsing = false
	is_points_board = (l_key == "infinite")
	if is_instance_valid(btn_prev_board):
		btn_prev_board.visible = false
	if is_instance_valid(btn_next_board):
		btn_next_board.visible = false
	is_transitioning_out = false
	is_view_only = true
	is_final_screen = false
	is_showing_total = false
	on_close_callback = on_close
	current_leaderboard_key = l_key
	next_scene_path = ""
	current_time_ms = 0
	get_tree().paused = true

	_apply_theme_colors()

	if is_instance_valid(leaderboard_header):
		leaderboard_header.text = "infinite" if is_points_board else "leaderboard"
	if is_instance_valid(hdr_time):
		hdr_time.text = "pts" if is_points_board else "time"
	if is_instance_valid(title_label):
		title_label.text = level_name.to_lower()
	if is_instance_valid(subtitle_label):
		subtitle_label.text = "leaderboard"
	if is_instance_valid(time_header):
		time_header.text = "player"
	if is_instance_valid(time_label):
		var p_name = LootLockerManager.player_name
		time_label.text = p_name if not p_name.is_empty() else "player"
	if is_instance_valid(status_label):
		status_label.text = "top 50"

	if is_instance_valid(btn_next):
		btn_next.visible = false
	if is_instance_valid(btn_retry):
		btn_retry.visible = false
	if is_instance_valid(btn_menu):
		btn_menu.visible = false
	if is_instance_valid(btn_back):
		btn_back.visible = true

	_sync_button_borders()
	_clear_rows()
	_animate_entrance(btn_back)
	_load_leaderboard()

func show_leaderboards_browser(initial_index: int = 0, on_close: Callable = Callable()) -> void:
	_setup_nav_header()
	is_transitioning_out = false
	is_view_only = true
	is_browsing = true
	is_final_screen = false
	is_showing_total = false
	on_close_callback = on_close
	browsing_index = initial_index
	next_scene_path = ""
	current_time_ms = 0
	get_tree().paused = true

	if is_instance_valid(btn_prev_board):
		btn_prev_board.visible = true
	if is_instance_valid(btn_next_board):
		btn_next_board.visible = true

	if is_instance_valid(btn_next):
		btn_next.visible = false
	if is_instance_valid(btn_retry):
		btn_retry.visible = false
	if is_instance_valid(btn_menu):
		btn_menu.visible = false
	if is_instance_valid(btn_back):
		btn_back.visible = true

	_sync_button_borders()
	_show_current_board()
	_animate_entrance(btn_back)

func _get_boards_list() -> Array[Dictionary]:
	var known_subtitles = {
		1: "easy goings",
		2: "two hop",
		3: "bouncy introduction",
		4: "hot complication",
		5: "bouncy boingy",
		6: "dont trip on the lasers",
		7: "teleportation",
		8: "put it all together",
		9: "ball of fire",
		10: "yikes ]:",
		11: "spin spin windmills"
	}
	var boards: Array[Dictionary] = []
	boards.append({
		"type": "total",
		"header": "total fastest",
		"title": "total time",
		"subtitle": "all levels"
	})
	boards.append({
		"type": "infinite",
		"key": "infinite",
		"header": "infinite",
		"title": "infinite",
		"subtitle": "survival points"
	})
	for i in range(1, 12):
		boards.append({
			"type": "level",
			"key": "level_" + str(i),
			"level_num": i,
			"header": "level " + str(i),
			"title": "level " + str(i),
			"subtitle": known_subtitles.get(i, "")
		})
	return boards

func _change_browsing_board(dir: int) -> void:
	if not is_browsing:
		return
	var boards = _get_boards_list()
	if boards.is_empty():
		return
	browsing_index = (browsing_index + dir) % boards.size()
	if browsing_index < 0:
		browsing_index += boards.size()
	_show_current_board()

func _show_current_board() -> void:
	var boards = _get_boards_list()
	if boards.is_empty() or browsing_index < 0 or browsing_index >= boards.size():
		return
	var b = boards[browsing_index]
	_browse_req_counter += 1
	var req_id = _browse_req_counter

	var b_type = b.get("type", "")
	is_points_board = (b_type == "infinite")

	_apply_theme_colors()

	if is_instance_valid(hdr_time):
		hdr_time.text = "pts" if is_points_board else "time"
	if is_instance_valid(title_label):
		title_label.text = b.get("title", "")
	if is_instance_valid(subtitle_label):
		subtitle_label.text = b.get("subtitle", "")
	if is_instance_valid(leaderboard_header):
		leaderboard_header.text = b.get("header", "")

	_clear_rows()

	var self_ref = weakref(self)

	if b_type == "total":
		if is_instance_valid(time_header):
			time_header.text = "total time"
		if is_instance_valid(time_label):
			time_label.text = "--:--.--"
		if is_instance_valid(status_label):
			status_label.text = "calculating..."

		if _board_cache.has("total"):
			_display_total_items(_board_cache["total"])
			return

		_create_message_row("loading total leaderboard...")
		var all_keys: Array = []
		for i in range(1, 12):
			all_keys.append("level_" + str(i))
		LootLockerManager.get_total_fastest_leaderboard(all_keys, func(success: bool, items: Array):
			var ui = self_ref.get_ref()
			if not is_instance_valid(ui) or not ui.is_inside_tree():
				return
			ui._on_browse_total_loaded(req_id, success, items)
		)
	elif b_type == "infinite":
		current_leaderboard_key = "infinite"
		if is_instance_valid(time_header):
			time_header.text = "best score"
		var best_pts = Global.get_infinite_best_score() if Global.has_method("get_infinite_best_score") else 0
		if is_instance_valid(time_label):
			time_label.text = str(best_pts) + (" pt" if best_pts == 1 else " pts") if best_pts > 0 else "0 pts"
		if is_instance_valid(status_label):
			status_label.text = "top 50"

		if _board_cache.has("infinite"):
			_display_level_items(_board_cache["infinite"])
			return

		_create_message_row("loading leaderboard...")
		LootLockerManager.get_leaderboard("infinite", 50, func(success: bool, items: Array):
			var ui = self_ref.get_ref()
			if not is_instance_valid(ui) or not ui.is_inside_tree():
				return
			ui._on_browse_board_loaded("infinite", req_id, success, items)
		)
	else:
		var key = b.get("key", "level_1")
		current_leaderboard_key = key
		if is_instance_valid(time_header):
			time_header.text = "best time"
		var best_ms = Global.get_level_best_time(key) if Global.has_method("get_level_best_time") else 0
		if is_instance_valid(time_label):
			time_label.text = LootLockerManager.format_time_ms(best_ms) if best_ms > 0 else "--:--.--"
		if is_instance_valid(status_label):
			status_label.text = "top 50"

		if _board_cache.has(key):
			_display_level_items(_board_cache[key])
			return

		_create_message_row("loading leaderboard...")
		LootLockerManager.get_leaderboard(key, 50, func(success: bool, items: Array):
			var ui = self_ref.get_ref()
			if not is_instance_valid(ui) or not ui.is_inside_tree():
				return
			ui._on_browse_board_loaded(key, req_id, success, items)
		)

func _on_browse_total_loaded(req_id: int, success: bool, items: Array) -> void:
	if not is_inside_tree() or req_id != _browse_req_counter or not is_browsing or is_transitioning_out:
		return
	if not success:
		if is_instance_valid(status_label):
			status_label.text = "offline"
		_clear_rows()
		_create_message_row("could not load total leaderboard")
		return
	_board_cache["total"] = items
	_display_total_items(items)

func _on_browse_board_loaded(key: String, req_id: int, success: bool, items: Array) -> void:
	if not is_inside_tree() or req_id != _browse_req_counter or not is_browsing or is_transitioning_out:
		return
	if not success:
		if is_instance_valid(status_label):
			status_label.text = "offline"
		_clear_rows()
		_create_message_row("offline")
		return
	_board_cache[key] = items
	_display_level_items(items)

func _display_total_items(items: Array) -> void:
	_clear_rows()
	if items.is_empty():
		if is_instance_valid(status_label):
			status_label.text = "none"
		_create_message_row("no players completed all levels")
		return

	_render_rows(items)

	var my_id = LootLockerManager.player_id
	var my_name = LootLockerManager.player_name
	var found_my_item = null
	for it in items:
		var mid = int(it.get("member_id", 0))
		var p_dict = it.get("player", {})
		var pn = p_dict.get("name", "") if p_dict is Dictionary else ""
		if (my_id > 0 and mid == my_id) or (not my_name.is_empty() and pn == my_name):
			found_my_item = it
			break

	if found_my_item != null:
		var total_ms = int(found_my_item.get("score", 0))
		var rank = int(found_my_item.get("rank", 1))
		if is_instance_valid(time_label):
			time_label.text = LootLockerManager.format_time_ms(total_ms)
		if is_instance_valid(status_label):
			status_label.text = "rank #" + str(rank)
	else:
		if is_instance_valid(time_label):
			time_label.text = "--:--.--"
		if is_instance_valid(status_label):
			status_label.text = "incomplete"

func _display_level_items(items: Array) -> void:
	_clear_rows()
	if items.is_empty():
		_create_message_row("no scores yet")
		return

	_render_rows(items)

	var my_id = LootLockerManager.player_id
	var my_name = LootLockerManager.player_name
	var found_rank = -1
	var found_score = -1
	for it in items:
		var mid = int(it.get("member_id", 0))
		var p_dict = it.get("player", {})
		var pn = p_dict.get("name", "") if p_dict is Dictionary else ""
		if (my_id > 0 and mid == my_id) or (not my_name.is_empty() and pn == my_name):
			found_rank = int(it.get("rank", -1))
			found_score = int(it.get("score", -1))
			break

	if found_rank > 0 and is_instance_valid(status_label):
		status_label.text = "rank #" + str(found_rank)
	if found_score > 0 and is_instance_valid(time_label):
		if is_points_board:
			time_label.text = str(found_score) + (" pt" if found_score == 1 else " pts")
		else:
			time_label.text = LootLockerManager.format_time_ms(found_score)

func close_view() -> void:
	if not is_view_only:
		return
	if anim_tween and anim_tween.is_valid():
		anim_tween.kill()

	if is_instance_valid(btn_prev_board):
		btn_prev_board.visible = false
	if is_instance_valid(btn_next_board):
		btn_next_board.visible = false

	if is_instance_valid(selection):
		selection.visible = false

	var tw = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	if is_instance_valid(background):
		tw.tween_property(background, "modulate:a", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if is_instance_valid(margin_container):
		tw.tween_property(margin_container, "modulate:a", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(margin_container, "position:y", 6.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	var self_ref = weakref(self)
	tw.chain().tween_callback(func():
		var ui = self_ref.get_ref()
		if not is_instance_valid(ui) or not ui.is_inside_tree():
			return
		ui.is_view_only = false
		ui.is_browsing = false
		ui.visible = false
		ui.view_closed.emit()
		if ui.on_close_callback.is_valid():
			ui.on_close_callback.call()
			ui.on_close_callback = Callable()
	)

func _on_back_pressed() -> void:
	close_view()

func _load_leaderboard() -> void:
	var self_ref = weakref(self)
	LootLockerManager.get_leaderboard(current_leaderboard_key, 50, func(success: bool, items: Array):
		var ui = self_ref.get_ref()
		if not is_instance_valid(ui) or not ui.is_inside_tree():
			return
		ui._on_leaderboard_loaded(success, items)
	)

func _on_leaderboard_loaded(success: bool, items: Array) -> void:
	if not is_inside_tree() or is_transitioning_out:
		return
	if not success or items.is_empty():
		_cached_items = []
		_cached_is_fallback = true
		_render_fallback()
		_fade_in_rows()
		return
	_cached_items = items
	_cached_is_fallback = false
	_render_rows(items)
	_fade_in_rows()

func _fade_in_rows() -> void:
	if not is_instance_valid(rows_container):
		return
	rows_container.modulate.a = 0.0
	var tw = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(rows_container, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _clear_rows() -> void:
	if not is_instance_valid(rows_container):
		return
	for c in rows_container.get_children():
		c.queue_free()

func _render_fallback() -> void:
	_clear_rows()
	if is_instance_valid(rows_container):
		rows_container.modulate.a = 1.0
	var p_name = LootLockerManager.player_name
	if p_name.is_empty():
		p_name = "player"
	if current_time_ms > 0:
		_create_row(1, p_name, current_time_ms, true)
	else:
		_create_message_row("no scores yet")

func _render_rows(items: Array) -> void:
	_clear_rows()
	if is_instance_valid(rows_container):
		rows_container.modulate.a = 1.0
	var my_id = LootLockerManager.player_id
	var my_name = LootLockerManager.player_name

	var display_rank = 1
	for item in items:
		if not item is Dictionary:
			continue
		var score = int(item.get("score", 0))
		if score <= 0:
			continue
		var member_id = int(item.get("member_id", 0))
		var p_dict = item.get("player", {})
		var p_name = ""
		if p_dict is Dictionary:
			p_name = p_dict.get("name", "")
		if p_name.is_empty():
			p_name = "player " + str(member_id)

		var is_me = (member_id == my_id or (not my_name.is_empty() and p_name == my_name))
		_create_row(display_rank, p_name, score, is_me)
		display_rank += 1

func _create_message_row(msg: String) -> void:
	if not is_instance_valid(rows_container):
		return
	var global = get_node_or_null("/root/Global")
	var is_paper = is_instance_valid(global) and "current_style" in global and global.current_style == "paper"
	var font = preload("res://Fonts/FirstTimeWriting.ttf") if is_paper else preload("res://Fonts/Desert 6.ttf")
	var font_size = 9 if is_paper else 16
	var filter = CanvasItem.TEXTURE_FILTER_LINEAR if is_paper else CanvasItem.TEXTURE_FILTER_NEAREST
	var lbl = Label.new()
	lbl.text = msg
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.material = null
	lbl.texture_filter = filter
	lbl.add_theme_font_override("font", font)
	lbl.add_theme_font_size_override("font_size", font_size)
	var c = Color(0.72, 0.70, 0.76, 1.0) if is_paper else Color("#888888")
	lbl.add_theme_color_override("font_color", c)
	rows_container.add_child(lbl)

func _create_row(rank: int, p_name: String, score_ms: int, is_me: bool) -> void:
	if not is_instance_valid(rows_container):
		return

	var global = get_node_or_null("/root/Global")
	var is_paper = is_instance_valid(global) and "current_style" in global and global.current_style == "paper"
	var font = preload("res://Fonts/FirstTimeWriting.ttf") if is_paper else preload("res://Fonts/Desert 6.ttf")
	var font_size = 9 if is_paper else 16
	var filter = CanvasItem.TEXTURE_FILTER_LINEAR if is_paper else CanvasItem.TEXTURE_FILTER_NEAREST

	var row_panel = PanelContainer.new()
	row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_panel.set_meta("is_me", is_me)

	var sb = StyleBoxFlat.new()
	sb.content_margin_left = 2
	sb.content_margin_right = 2
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	if is_me:
		if is_paper:
			sb.bg_color = Color(0.95, 0.88, 0.45, 0.35)
			sb.border_width_left = 1
			sb.border_width_top = 1
			sb.border_width_right = 1
			sb.border_width_bottom = 1
			sb.border_color = Color(0.85, 0.45, 0.15, 0.7)
		else:
			var c_accent = Color("#66d9ef")
			if is_instance_valid(global) and "current_theme_colors" in global:
				c_accent = global.current_theme_colors.get("caret", Color("#66d9ef"))
			sb.bg_color = Color(c_accent.r, c_accent.g, c_accent.b, 0.18)
			sb.border_width_left = 1
			sb.border_width_top = 1
			sb.border_width_right = 1
			sb.border_width_bottom = 1
			sb.border_color = c_accent
	else:
		sb.bg_color = Color.TRANSPARENT
	row_panel.add_theme_stylebox_override("panel", sb)

	var row = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 2)
	row_panel.add_child(row)

	var c_rank = Color("#666666")
	var c_name = Color("#e2e2dc")
	var c_time = Color("#aaaaaa")
	
	if rank == 1:
		c_name = Color("f5dc62ff")
		c_time = Color("d3c07aff")

	if is_paper:
		c_rank = Color(0.72, 0.70, 0.76, 1.0)
		if rank != 1:
			c_name = Color(0.88, 0.86, 0.90, 1.0)
			c_time = Color(0.80, 0.78, 0.84, 1.0)
		if is_me:
			c_rank = Color(0.85, 0.22, 0.18, 1.0)
			c_name = Color(0.15, 0.35, 0.75, 1.0)
			c_time = Color(0.85, 0.22, 0.18, 1.0)
	else:
		if is_me:
			var c_accent = Color("#66d9ef")
			if is_instance_valid(global) and "current_theme_colors" in global:
				c_accent = global.current_theme_colors.get("caret", Color("#66d9ef"))
			c_rank = c_accent
			c_name = c_accent
			c_time = c_accent

	var rank_lbl = Label.new()
	rank_lbl.text = "%02d" % rank
	rank_lbl.custom_minimum_size = Vector2(22, 0)
	rank_lbl.material = null
	rank_lbl.texture_filter = filter
	rank_lbl.add_theme_font_override("font", font)
	rank_lbl.add_theme_font_size_override("font_size", font_size)
	rank_lbl.add_theme_color_override("font_color", c_rank)
	row.add_child(rank_lbl)

	var star_lbl = Label.new()
	star_lbl.text = "★" if rank == 1 else ""
	star_lbl.custom_minimum_size = Vector2(6, 0)
	star_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	star_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	star_lbl.texture_filter = filter
	star_lbl.add_theme_font_override("font", font)
	star_lbl.add_theme_font_size_override("font_size", 6 if is_paper else 7)
	star_lbl.add_theme_color_override("font_color", Color("f5dc62ff"))
	row.add_child(star_lbl)

	var name_lbl = Label.new()
	name_lbl.text = p_name
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	name_lbl.material = null
	name_lbl.texture_filter = filter
	name_lbl.add_theme_font_override("font", font)
	name_lbl.add_theme_font_size_override("font_size", font_size)
	name_lbl.add_theme_color_override("font_color", c_name)
	row.add_child(name_lbl)

	var time_lbl = Label.new()
	time_lbl.text = (str(score_ms) + " pts") if is_points_board else LootLockerManager.format_time_ms(score_ms)
	time_lbl.custom_minimum_size = Vector2(46, 0)
	time_lbl.material = null
	time_lbl.texture_filter = filter
	time_lbl.add_theme_font_override("font", font)
	time_lbl.add_theme_font_size_override("font_size", font_size)
	time_lbl.add_theme_color_override("font_color", c_time)
	time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(time_lbl)

	rows_container.add_child(row_panel)

func _transition_to_scene(target_path: String, use_cache: bool = true, is_reload: bool = false) -> void:
	if is_transitioning_out:
		return
	is_transitioning_out = true

	if is_instance_valid(selection):
		selection.visible = false

	var tw = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	if is_instance_valid(margin_container):
		tw.tween_property(margin_container, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(margin_container, "position:y", 4.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	var global = get_node_or_null("/root/Global")
	if is_instance_valid(global) and global.has_method("change_scene_smooth"):
		global.change_scene_smooth(target_path, 0.35, use_cache, is_reload)
	else:
		get_tree().paused = false
		visible = false
		get_tree().change_scene_to_file(target_path)

func _on_next_pressed() -> void:
	next_level_pressed.emit()
	if is_final_screen and not is_showing_total:
		show_total_leaderboard()
		return
	if not next_scene_path.is_empty():
		_transition_to_scene(next_scene_path, true)

func _on_retry_pressed() -> void:
	retry_pressed.emit()
	var curr_path = get_tree().current_scene.scene_file_path if is_instance_valid(get_tree().current_scene) else ""
	if curr_path.is_empty() and "level_path" in Global:
		curr_path = Global.level_path
	if not curr_path.is_empty():
		_transition_to_scene(curr_path, false, true)

func _on_menu_pressed() -> void:
	menu_pressed.emit()
	_transition_to_scene("res://Scenes/UI/Menu.tscn")
