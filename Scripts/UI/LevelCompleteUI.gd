class_name LevelCompleteUI extends CanvasLayer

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
var on_close_callback: Callable = Callable()

var _cached_items: Array = []
var _cached_is_fallback: bool = false
var anim_tween: Tween = null
var is_transitioning_out: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 150
	visible = false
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

	var all_btns = [btn_next, btn_retry, btn_menu, btn_back]
	for btn in all_btns:
		if is_instance_valid(btn) and "enable_slide" in btn:
			btn.enable_slide = true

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

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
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
		elif is_view_only and (event.keycode == KEY_ESCAPE or event.keycode == KEY_P):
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
		c_text = Color(0.18, 0.16, 0.22, 1.0)
		c_sub = Color(0.45, 0.42, 0.48, 1.0)
		c_box_border = Color(0.4, 0.38, 0.45, 0.5)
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

func show_complete(level_name: String, time_sec: float, l_key: String, next_path: String) -> void:
	is_transitioning_out = false
	is_view_only = false
	on_close_callback = Callable()
	get_tree().paused = true
	current_leaderboard_key = l_key
	next_scene_path = next_path
	current_time_ms = int(time_sec * 1000.0)

	_apply_theme_colors()

	if is_instance_valid(title_label):
		title_label.text = level_name.to_lower()
	if is_instance_valid(subtitle_label):
		subtitle_label.text = "complete"
	if is_instance_valid(time_header):
		time_header.text = "time"
	if is_instance_valid(time_label):
		time_label.text = LootLockerManager.format_time_sec(time_sec)
	if is_instance_valid(status_label):
		status_label.text = "submitting..."

	if is_instance_valid(btn_next):
		btn_next.visible = not next_scene_path.is_empty()
	if is_instance_valid(btn_retry):
		btn_retry.visible = true
	if is_instance_valid(btn_menu):
		btn_menu.visible = true
	if is_instance_valid(btn_back):
		btn_back.visible = false

	var primary_btn = btn_next if (is_instance_valid(btn_next) and btn_next.visible) else btn_retry

	_clear_rows()
	_animate_entrance(primary_btn)

	LootLockerManager.submit_score(current_leaderboard_key, current_time_ms, func(success: bool, rank: int, _score: int):
		if not is_inside_tree():
			return
		if success and is_instance_valid(status_label):
			status_label.text = "rank #" + str(rank)
		elif is_instance_valid(status_label):
			status_label.text = "offline"

		_load_leaderboard()
	)

func show_view_only(level_name: String, l_key: String, on_close: Callable = Callable()) -> void:
	is_transitioning_out = false
	is_view_only = true
	on_close_callback = on_close
	current_leaderboard_key = l_key
	next_scene_path = ""
	current_time_ms = 0
	get_tree().paused = true

	_apply_theme_colors()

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

	_clear_rows()
	_animate_entrance(btn_back)
	_load_leaderboard()

func close_view() -> void:
	if not is_view_only:
		return
	if anim_tween and anim_tween.is_valid():
		anim_tween.kill()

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

	tw.chain().tween_callback(func():
		is_view_only = false
		visible = false
		view_closed.emit()
		if on_close_callback.is_valid():
			on_close_callback.call()
			on_close_callback = Callable()
	)

func _on_back_pressed() -> void:
	close_view()

func _load_leaderboard() -> void:
	LootLockerManager.get_leaderboard(current_leaderboard_key, 50, func(success: bool, items: Array):
		if not is_inside_tree():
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
	)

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

	for item in items:
		if not item is Dictionary:
			continue
		var rank = int(item.get("rank", 0))
		var score = int(item.get("score", 0))
		var member_id = int(item.get("member_id", 0))
		var p_dict = item.get("player", {})
		var p_name = ""
		if p_dict is Dictionary:
			p_name = p_dict.get("name", "")
		if p_name.is_empty():
			p_name = "player " + str(member_id)

		var is_me = (member_id == my_id or (not my_name.is_empty() and p_name == my_name))
		_create_row(rank, p_name, score, is_me)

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
	var c = Color(0.45, 0.42, 0.48, 1.0) if is_paper else Color("#888888")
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

	if is_paper:
		c_rank = Color(0.45, 0.42, 0.48, 1.0)
		c_name = Color(0.18, 0.16, 0.22, 1.0)
		c_time = Color(0.3, 0.28, 0.35, 1.0)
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
	time_lbl.text = LootLockerManager.format_time_ms(score_ms)
	time_lbl.custom_minimum_size = Vector2(46, 0)
	time_lbl.material = null
	time_lbl.texture_filter = filter
	time_lbl.add_theme_font_override("font", font)
	time_lbl.add_theme_font_size_override("font_size", font_size)
	time_lbl.add_theme_color_override("font_color", c_time)
	time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(time_lbl)

	rows_container.add_child(row_panel)

func _transition_to_scene(target_path: String) -> void:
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
		global.change_scene_smooth(target_path)
	else:
		get_tree().paused = false
		visible = false
		get_tree().change_scene_to_file(target_path)

func _on_next_pressed() -> void:
	next_level_pressed.emit()
	if not next_scene_path.is_empty():
		_transition_to_scene(next_scene_path)

func _on_retry_pressed() -> void:
	retry_pressed.emit()
	var curr_path = get_tree().current_scene.scene_file_path
	if not curr_path.is_empty():
		_transition_to_scene(curr_path)

func _on_menu_pressed() -> void:
	menu_pressed.emit()
	_transition_to_scene("res://Scenes/UI/Menu.tscn")
