class_name LevelSelect
extends Control

signal back_pressed
signal level_selected(level_data: Dictionary)

@export var levels_dir: String = "res://Scenes/Levels/"
@export var final_level_index: int = 0
@export var title_placeholder: bool = false
@export var embedded_mode: bool = false

@onready var bg_rect: ColorRect = $Background
@onready var level_name_box: Button = get_node_or_null("LevelNameBox")
@onready var carousel_box: Button = get_node_or_null("CarouselBox")
@onready var title_label: RichTextLabel = $TitleLabel
@onready var carousel_node: Control = $Carousel
@onready var left_arrow_btn: Control = $Carousel/LeftArrow
@onready var left_arrow_poly: Polygon2D = $Carousel/LeftArrow/Polygon
@onready var right_arrow_btn: Control = $Carousel/RightArrow
@onready var right_arrow_poly: Polygon2D = $Carousel/RightArrow/Polygon
@onready var number_container: Control = $Carousel/NumberContainer
@onready var number_label: Label = $Carousel/NumberContainer/NumberLabel
@onready var number_label_alt: Label = $Carousel/NumberContainer/NumberLabelAlt
@onready var back_button: Button = $BackButton

var active_label: Label
var incoming_label: Label

var levels: Array[Dictionary] = []
var current_idx: int = 0
var is_active: bool = false
var is_launching: bool = false

var _is_left_hovered: bool = false
var _is_right_hovered: bool = false
var _bases_cached: bool = false
var _left_arrow_base_x: float = 0.0
var _right_arrow_base_x: float = 0.0
var _carousel_base_y: float = 0.0
var _title_base_y: float = 30.0
var _back_base_y: float = 0.0

var _menu_row_height: float = 18.0
var _menu_row_gap: float = 8.0
var _menu_top_offset: float = 0.0

var arrow_left_tween: Tween
var arrow_right_tween: Tween
var number_hover_tween: Tween
var number_tween: Tween
var title_tween: Tween
var menu_tween: Tween
var level_name_box_tween: Tween

var color_bg: Color = Color("#111111")
var color_text: Color = Color("#e2e2dc")
var color_accent: Color = Color("#fae877")
var color_caret: Color = Color("#66d9ef")

const OPEN_DURATION: float = 0.38
const CLOSE_DURATION: float = 0.28

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	modulate.a = 0.0

	active_label = number_label
	incoming_label = number_label_alt

	if is_instance_valid(left_arrow_btn):
		left_arrow_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		left_arrow_btn.resized.connect(func(): left_arrow_btn.pivot_offset = left_arrow_btn.size * 0.5)
		if not left_arrow_btn.gui_input.is_connected(_on_left_arrow_input):
			left_arrow_btn.gui_input.connect(_on_left_arrow_input)
		if not left_arrow_btn.mouse_entered.is_connected(_on_left_arrow_mouse_entered):
			left_arrow_btn.mouse_entered.connect(_on_left_arrow_mouse_entered)
		if not left_arrow_btn.mouse_exited.is_connected(_on_left_arrow_mouse_exited):
			left_arrow_btn.mouse_exited.connect(_on_left_arrow_mouse_exited)

	if is_instance_valid(right_arrow_btn):
		right_arrow_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		right_arrow_btn.resized.connect(func(): right_arrow_btn.pivot_offset = right_arrow_btn.size * 0.5)
		if not right_arrow_btn.gui_input.is_connected(_on_right_arrow_input):
			right_arrow_btn.gui_input.connect(_on_right_arrow_input)
		if not right_arrow_btn.mouse_entered.is_connected(_on_right_arrow_mouse_entered):
			right_arrow_btn.mouse_entered.connect(_on_right_arrow_mouse_entered)
		if not right_arrow_btn.mouse_exited.is_connected(_on_right_arrow_mouse_exited):
			right_arrow_btn.mouse_exited.connect(_on_right_arrow_mouse_exited)

	if is_instance_valid(number_container):
		number_container.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		number_container.resized.connect(func(): number_container.pivot_offset = number_container.size * 0.5)
		if not number_container.gui_input.is_connected(_on_number_input):
			number_container.gui_input.connect(_on_number_input)
		if not number_container.mouse_entered.is_connected(_on_number_mouse_entered):
			number_container.mouse_entered.connect(_on_number_mouse_entered)
		if not number_container.mouse_exited.is_connected(_on_number_mouse_exited):
			number_container.mouse_exited.connect(_on_number_mouse_exited)

	if is_instance_valid(back_button):
		back_button.set_meta("no_selection_caret", true)
		if not back_button.pressed.is_connected(_on_back_clicked):
			back_button.pressed.connect(_on_back_clicked)
		if not back_button.gui_input.is_connected(_on_back_button_gui_input):
			back_button.gui_input.connect(_on_back_button_gui_input)
		if not back_button.mouse_exited.is_connected(_on_back_button_mouse_exited):
			back_button.mouse_exited.connect(_on_back_button_mouse_exited)

	_apply_embedded_layout()

	_setup_theme_colors()
	_connect_theme_signal()
	discover_levels()

	var global_node: Node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if global_node.has_signal("style_changed"):
			global_node.style_changed.connect(_update_style)
		if "current_style" in global_node:
			_update_style(global_node.current_style)

func sync_menu_layout(row_height: float, row_gap: float, top_offset: float = 0.0) -> void:
	if row_height > 0.0:
		_menu_row_height = row_height
	if row_gap >= 0.0:
		_menu_row_gap = row_gap
	_menu_top_offset = top_offset
	_bases_cached = false
	_apply_embedded_layout()
	if is_inside_tree():
		_cache_layout_bases()

func _center_title_label_in_box() -> void:
	if not embedded_mode or not is_instance_valid(title_label) or not is_instance_valid(level_name_box):
		return

	title_label.fit_content = true
	title_label.scroll_active = false

	var box_top: float = level_name_box.offset_top
	var box_height: float = level_name_box.offset_bottom - level_name_box.offset_top

	var shadow_offset_y: float = 0.0
	var sh_l := level_name_box.get_node_or_null("_ShadowLayer")
	if is_instance_valid(sh_l) and sh_l.visible:
		shadow_offset_y = maxf(0.0, sh_l.position.y)

	var visual_height: float = box_height - shadow_offset_y
	var text_height: float = float(title_label.get_content_height())
	if text_height <= 0.0:
		var font: Font = title_label.get_theme_font("normal_font")
		var font_size: int = title_label.get_theme_font_size("normal_font_size")
		text_height = font.get_height(font_size) if font else 12.0

	var centered_top: float = box_top + (visual_height - text_height) * 0.5
	title_label.offset_top = centered_top
	title_label.offset_bottom = centered_top + text_height
	_title_base_y = title_label.position.y

func _apply_embedded_layout() -> void:
	if not embedded_mode:
		if is_instance_valid(level_name_box):
			level_name_box.visible = false
		if is_instance_valid(carousel_box):
			carousel_box.visible = false
		if is_instance_valid(back_button):
			back_button.anchor_left = 0.5
			back_button.anchor_top = 0.5
			back_button.anchor_right = 0.5
			back_button.anchor_bottom = 0.5
			back_button.offset_left = -30.0
			back_button.offset_top = 22.0
			back_button.offset_right = 30.0
			back_button.offset_bottom = 38.0
			back_button.spinning_edges = false
			back_button.enable_slide = false
			var bg_l := back_button.get_node_or_null("_BgLayer")
			if is_instance_valid(bg_l):
				bg_l.visible = false
			var sh_l := back_button.get_node_or_null("_ShadowLayer")
			if is_instance_valid(sh_l):
				sh_l.visible = false
		return

	var y0: float = _menu_top_offset
	var y1: float = y0 + _menu_row_height + _menu_row_gap
	var y2: float = y1 + _menu_row_height + _menu_row_gap

	if is_instance_valid(bg_rect):
		bg_rect.visible = false
	if is_instance_valid(level_name_box):
		level_name_box.visible = true
		level_name_box.anchor_left = 0.5
		level_name_box.anchor_top = 0.0
		level_name_box.anchor_right = 0.5
		level_name_box.anchor_bottom = 0.0
		level_name_box.offset_top = y0
		level_name_box.offset_bottom = y0 + _menu_row_height
	if is_instance_valid(carousel_box):
		carousel_box.visible = true
		carousel_box.anchor_left = 0.5
		carousel_box.anchor_top = 0.0
		carousel_box.anchor_right = 0.5
		carousel_box.anchor_bottom = 0.0
		carousel_box.offset_left = -34.0
		carousel_box.offset_top = y1
		carousel_box.offset_right = 34.0
		carousel_box.offset_bottom = y1 + _menu_row_height
	if is_instance_valid(title_label):
		title_label.anchor_top = 0.0
		title_label.anchor_bottom = 0.0
		title_label.offset_left = -100.0
		title_label.offset_right = 100.0
		_center_title_label_in_box()
	if is_instance_valid(carousel_node):
		carousel_node.anchor_top = 0.0
		carousel_node.anchor_bottom = 0.0
		var carousel_h: float = maxf(16.0, carousel_node.size.y)
		var carousel_y: float = y1 + (_menu_row_height - carousel_h) * 0.5
		carousel_node.offset_top = carousel_y
		carousel_node.offset_bottom = carousel_y + carousel_h
	if is_instance_valid(back_button):
		back_button.anchor_left = 0.5
		back_button.anchor_top = 0.0
		back_button.anchor_right = 0.5
		back_button.anchor_bottom = 0.0
		back_button.offset_left = -30.0
		back_button.offset_top = y2
		back_button.offset_right = 30.0
		back_button.offset_bottom = y2 + _menu_row_height
		back_button.spinning_edges = true
		back_button.enable_slide = true
		var bg_l := back_button.get_node_or_null("_BgLayer")
		if is_instance_valid(bg_l):
			bg_l.visible = true
		var sh_l := back_button.get_node_or_null("_ShadowLayer")
		if is_instance_valid(sh_l):
			sh_l.visible = true
	_update_level_name_box_size(false)

func _update_level_name_box_size(animate: bool = true) -> void:
	if not embedded_mode or not is_instance_valid(level_name_box) or not is_instance_valid(title_label):
		return
	if levels.is_empty():
		return
	var raw_title: String = str(levels[current_idx]["title"]).strip_edges().to_lower()
	if raw_title.is_empty():
		level_name_box.visible = false
		return
	level_name_box.visible = true
	var font: Font = title_label.get_theme_font("normal_font")
	var font_size: int = title_label.get_theme_font_size("normal_font_size")
	var text_w: float = font.get_string_size(raw_title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if font else float(raw_title.length() * 6)
	var target_w: float = clampf(text_w + 18.0, 68.0, 180.0)
	var half_w: float = target_w * 0.5
	if level_name_box_tween and level_name_box_tween.is_valid():
		level_name_box_tween.kill()
	if animate:
		level_name_box_tween = create_tween()
		level_name_box_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		level_name_box_tween.set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		level_name_box_tween.tween_property(level_name_box, "offset_left", -half_w, 0.16)
		level_name_box_tween.tween_property(level_name_box, "offset_right", half_w, 0.16)
	else:
		level_name_box.offset_left = -half_w
		level_name_box.offset_right = half_w

func _cache_layout_bases() -> void:
	if is_instance_valid(left_arrow_btn):
		left_arrow_btn.pivot_offset = left_arrow_btn.size * 0.5
		_left_arrow_base_x = left_arrow_btn.position.x
	if is_instance_valid(right_arrow_btn):
		right_arrow_btn.pivot_offset = right_arrow_btn.size * 0.5
		_right_arrow_base_x = right_arrow_btn.position.x
	if is_instance_valid(number_container):
		number_container.pivot_offset = number_container.size * 0.5
	if is_instance_valid(carousel_node):
		_carousel_base_y = carousel_node.position.y
	if is_instance_valid(title_label):
		_title_base_y = title_label.position.y if not is_zero_approx(title_label.position.y) else 30.0
	if is_instance_valid(back_button):
		_back_base_y = back_button.position.y
	_bases_cached = true

func _update_style(style: String) -> void:
	var is_paper: bool = (style == "paper")
	var target_font: Font = preload("res://Fonts/FirstTimeWriting.ttf") if is_paper else preload("res://Fonts/Desert 6.ttf")
	var target_filter: CanvasItem.TextureFilter = CanvasItem.TEXTURE_FILTER_LINEAR if is_paper else CanvasItem.TEXTURE_FILTER_NEAREST
	var text_mat: Material = preload("res://Assets/Textures/Paper/mat_paper_text.tres") if is_paper else null
	var surf_mat: Material = preload("res://Assets/Textures/Paper/mat_paper_portal.tres") if is_paper else null
	var target_font_size: int = 9 if is_paper else 16
	texture_filter = target_filter
	if is_instance_valid(title_label):
		title_label.material = text_mat
		title_label.texture_filter = target_filter
		title_label.add_theme_font_override("normal_font", target_font)
		title_label.add_theme_font_override("bold_font", target_font)
		title_label.add_theme_font_override("italics_font", target_font)
		title_label.add_theme_font_override("bold_italics_font", target_font)
		title_label.add_theme_font_override("mono_font", target_font)
		title_label.add_theme_font_size_override("normal_font_size", target_font_size)
		title_label.add_theme_font_size_override("bold_font_size", target_font_size)
		title_label.add_theme_font_size_override("italics_font_size", target_font_size)
		title_label.add_theme_font_size_override("bold_italics_font_size", target_font_size)
		title_label.add_theme_font_size_override("mono_font_size", target_font_size)
	if is_instance_valid(number_label):
		number_label.material = text_mat
		number_label.texture_filter = target_filter
		number_label.add_theme_font_override("font", target_font)
		number_label.add_theme_font_size_override("font_size", target_font_size)
	if is_instance_valid(number_label_alt):
		number_label_alt.material = text_mat
		number_label_alt.texture_filter = target_filter
		number_label_alt.add_theme_font_override("font", target_font)
		number_label_alt.add_theme_font_size_override("font_size", target_font_size)
	if is_instance_valid(left_arrow_poly):
		left_arrow_poly.material = surf_mat
	if is_instance_valid(right_arrow_poly):
		right_arrow_poly.material = surf_mat
	if is_instance_valid(bg_rect):
		bg_rect.material = surf_mat
	if is_instance_valid(back_button) and back_button.has_method("_update_style"):
		back_button._update_style(style)
	if is_instance_valid(level_name_box) and level_name_box.has_method("_update_style"):
		level_name_box._update_style(style)
	if is_instance_valid(carousel_box) and carousel_box.has_method("_update_style"):
		carousel_box._update_style(style)

	_apply_colors()
	_update_display(false)

func _setup_theme_colors() -> void:
	if not is_inside_tree():
		return
	var global: Node = get_node_or_null("/root/Global")
	if is_instance_valid(global) and "current_theme_colors" in global:
		var colors: Dictionary = global.current_theme_colors
		if colors.has("bg"):
			color_bg = colors["bg"]
		if colors.has("text"):
			color_text = colors["text"]
		if colors.has("sub"):
			color_accent = colors["sub"]
		if colors.has("caret"):
			color_caret = colors["caret"]

func _connect_theme_signal() -> void:
	if not is_inside_tree():
		return
	var global: Node = get_node_or_null("/root/Global")
	if is_instance_valid(global) and global.has_signal("theme_color_changed"):
		global.theme_color_changed.connect(_on_theme_color_changed)

var _theme_color_dirty: bool = false

func _on_theme_color_changed(key: String, color: Color) -> void:
	if key == "bg":
		color_bg = color
	elif key == "text":
		color_text = color
	elif key == "sub":
		color_accent = color
	elif key == "caret":
		color_caret = color
	else:
		return
	if not visible and not is_active:
		return
	if not _theme_color_dirty:
		_theme_color_dirty = true
		_flush_theme_colors.call_deferred()

func _flush_theme_colors() -> void:
	_theme_color_dirty = false
	if not visible and not is_active:
		return
	_apply_colors()

func _apply_colors() -> void:
	_setup_theme_colors()

	if is_instance_valid(bg_rect):
		bg_rect.color = color_bg
	if is_instance_valid(left_arrow_poly):
		left_arrow_poly.color = color_caret if _is_left_hovered else color_text
	if is_instance_valid(right_arrow_poly):
		right_arrow_poly.color = color_caret if _is_right_hovered else color_text

	for lbl in [active_label, incoming_label]:
		if not is_instance_valid(lbl):
			continue
		lbl.add_theme_color_override("font_color", color_text)
		lbl.remove_theme_color_override("font_outline_color")
		lbl.remove_theme_constant_override("outline_size")
		lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
		lbl.add_theme_constant_override("shadow_offset_x", 0)
		lbl.add_theme_constant_override("shadow_offset_y", 0)
		lbl.add_theme_constant_override("shadow_outline_size", 0)

	if is_instance_valid(title_label):
		title_label.remove_theme_color_override("default_color")
		title_label.remove_theme_color_override("font_outline_color")
		title_label.remove_theme_constant_override("outline_size")
		title_label.remove_theme_color_override("font_shadow_color")
		title_label.remove_theme_constant_override("shadow_offset_x")
		title_label.remove_theme_constant_override("shadow_offset_y")
	_update_title_text()

func discover_levels() -> void:
	levels.clear()
	var known_titles: Dictionary = {
		"res://Scenes/Levels/Level1.tscn": "easy goings",
		"res://Scenes/Levels/Level2.tscn": "two hop",
		"res://Scenes/Levels/Level3.tscn": "bouncy introduction",
		"res://Scenes/Levels/Level4.tscn": "hot complication",
		"res://Scenes/Levels/Level5.tscn": "bouncy boingy",
		"res://Scenes/Levels/Level6.tscn": "dont trip on the lasers",
		"res://Scenes/Levels/Level7.tscn": "teleportation",
		"res://Scenes/Levels/Level8.tscn": "put it all together",
		"res://Scenes/Levels/Level9.tscn": "ball of fire",
		"res://Scenes/Levels/Level10.tscn": "yikes ]:",
		"res://Scenes/Levels/Level11.tscn": "spin spin windmills"
	}
	var all_files: Array[String] = []
	var dir: DirAccess = DirAccess.open(levels_dir)
	var level_regex: RegEx = RegEx.create_from_string("^Level\\d+\\.tscn$")

	if dir:
		dir.list_dir_begin()
		var file_name: String = dir.get_next()

		while file_name != "":
			if not dir.current_is_dir():
				var clean_name: String = file_name

				if clean_name.ends_with(".remap"):
					clean_name = clean_name.trim_suffix(".remap")

				if level_regex.search(clean_name):
					var full_path: String = levels_dir + clean_name

					if not all_files.has(full_path):
						all_files.append(full_path)

			file_name = dir.get_next()

		dir.list_dir_end()

	if all_files.is_empty():
		for n in range(1, 30):
			var candidate: String = levels_dir + "Level" + str(n) + ".tscn"
			if ResourceLoader.exists(candidate) and not all_files.has(candidate):
				all_files.append(candidate)
		var test_scene: String = levels_dir + "Test.tscn"
		if ResourceLoader.exists(test_scene) and not all_files.has(test_scene):
			all_files.append(test_scene)

	var next_map: Dictionary = {}
	var titles_from_file: Dictionary = {}
	var regex_next: RegEx = RegEx.create_from_string('next_level_path\\s*=\\s*"([^"]+)"')
	var regex_title: RegEx = RegEx.create_from_string('level_title\\s*=\\s*"([^"]+)"')

	for path in all_files:
		var f: FileAccess = FileAccess.open(path, FileAccess.READ)
		if f:
			var content: String = f.get_as_text()
			var m_next: RegExMatch = regex_next.search(content)
			if m_next:
				next_map[path] = m_next.get_string(1)
			var m_title: RegExMatch = regex_title.search(content)
			if m_title:
				titles_from_file[path] = m_title.get_string(1)

	for p in all_files:
		if not titles_from_file.has(p) or titles_from_file[p].is_empty():
			if known_titles.has(p):
				titles_from_file[p] = known_titles[p]

	if next_map.is_empty():
		for i in range(1, 15):
			var from_p: String = levels_dir + "Level" + str(i) + ".tscn"
			var to_p: String = levels_dir + "Level" + str(i + 1) + ".tscn"
			if all_files.has(from_p) and all_files.has(to_p):
				next_map[from_p] = to_p

	var pointed_to: Dictionary = {}
	for from_path in next_map.keys():
		var to_path: String = next_map[from_path]
		pointed_to[to_path] = true

	var start_level: String = ""
	if all_files.has("res://Scenes/Levels/Level1.tscn"):
		start_level = "res://Scenes/Levels/Level1.tscn"
	else:
		for path in all_files:
			if not pointed_to.has(path):
				start_level = path
				break

	if start_level.is_empty() and all_files.size() > 0:
		start_level = all_files[0]

	var ordered_paths: Array[String] = []
	var visited: Dictionary = {}
	var curr: String = start_level
	while curr != "" and all_files.has(curr) and not visited.has(curr):
		visited[curr] = true
		ordered_paths.append(curr)
		curr = next_map.get(curr, "")

	var remaining: Array[String] = []
	for p in all_files:
		if not visited.has(p):
			remaining.append(p)
	var regex_num: RegEx = RegEx.create_from_string("Level(\\d+)")
	remaining.sort_custom(func(a: String, b: String) -> bool:
		var ma: RegExMatch = regex_num.search(a)
		var mb: RegExMatch = regex_num.search(b)
		if ma and mb:
			return int(ma.get_string(1)) < int(mb.get_string(1))
		return a < b
	)
	ordered_paths.append_array(remaining)

	var levels_num = clamp(ordered_paths.size(), 0, final_level_index)
		
	for i in levels_num:
		var p: String = ordered_paths[i]
		var lvl_num: int = i + 1
		var title: String = str(titles_from_file.get(p, "")).strip_edges()
		levels.append({
			"number": lvl_num,
			"display_number": "%02d" % lvl_num,
			"title": title,
			"path": p
		})

	if is_inside_tree():
		var global: Node = get_node_or_null("/root/Global")
		if is_instance_valid(global) and "saved_level_path" in global:
			for i in range(levels.size()):
				if levels[i]["path"] == global.saved_level_path:
					current_idx = i
					break

func open() -> void:
	discover_levels()
	is_active = true
	is_launching = false
	_is_left_hovered = false
	_is_right_hovered = false

	if menu_tween and menu_tween.is_valid():
		menu_tween.kill()

	if embedded_mode:
		modulate.a = 1.0
		visible = true
		_apply_colors()
		_update_display(false)
		_apply_embedded_layout()
		_center_title_label_in_box()
		if is_instance_valid(title_label):
			title_label.modulate.a = 1.0
		if is_instance_valid(carousel_node):
			carousel_node.modulate.a = 1.0
		if is_instance_valid(back_button):
			back_button.modulate.a = 1.0
			back_button.call_deferred("grab_focus")
		if not _bases_cached:
			_cache_layout_bases()
		return

	modulate.a = 0.0
	visible = true

	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus_owner):
		focus_owner.release_focus()

	var global_node: Node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_style" in global_node:
		_update_style(global_node.current_style)
	else:
		_apply_colors()
		_update_display(false)

	_apply_embedded_layout()
	if not _bases_cached:
		if is_instance_valid(title_label):
			title_label.modulate.a = 0.0
		if is_instance_valid(carousel_node):
			carousel_node.modulate.a = 0.0
		if is_instance_valid(back_button):
			back_button.modulate.a = 0.0
		await get_tree().process_frame
		if not is_active:
			return
		_cache_layout_bases()

	if is_instance_valid(left_arrow_btn):
		left_arrow_btn.position.x = _left_arrow_base_x
		left_arrow_btn.scale = Vector2.ONE
	if is_instance_valid(right_arrow_btn):
		right_arrow_btn.position.x = _right_arrow_base_x
		right_arrow_btn.scale = Vector2.ONE
	if is_instance_valid(number_container):
		number_container.scale = Vector2.ONE

	menu_tween = create_tween()
	menu_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	menu_tween.set_parallel(true).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	menu_tween.tween_property(self, "modulate:a", 1.0, OPEN_DURATION)

	if is_instance_valid(title_label) and title_label.visible:
		title_label.position.y = _title_base_y - 5.0
		title_label.modulate.a = 0.0
		menu_tween.tween_property(title_label, "position:y", _title_base_y, OPEN_DURATION)
		menu_tween.tween_property(title_label, "modulate:a", 1.0, OPEN_DURATION)

	if is_instance_valid(carousel_node):
		carousel_node.position.y = _carousel_base_y + 5.0
		carousel_node.modulate.a = 0.0
		menu_tween.tween_property(carousel_node, "position:y", _carousel_base_y, OPEN_DURATION)
		menu_tween.tween_property(carousel_node, "modulate:a", 1.0, OPEN_DURATION)

	if is_instance_valid(back_button):
		back_button.position.y = _back_base_y + 4.0
		back_button.modulate.a = 0.0
		menu_tween.tween_property(back_button, "position:y", _back_base_y, OPEN_DURATION)
		menu_tween.tween_property(back_button, "modulate:a", 1.0, OPEN_DURATION)
		back_button.call_deferred("grab_focus")

func close() -> void:
	is_active = false
	_is_left_hovered = false
	_is_right_hovered = false
	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus_owner):
		focus_owner.release_focus()
	if menu_tween and menu_tween.is_valid():
		menu_tween.kill()

	if embedded_mode:
		visible = false
		modulate.a = 1.0
		return

	menu_tween = create_tween()
	menu_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	menu_tween.set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	menu_tween.tween_property(self, "modulate:a", 0.0, CLOSE_DURATION)
	if _bases_cached and is_instance_valid(carousel_node):
		menu_tween.tween_property(carousel_node, "position:y", _carousel_base_y + 4.0, CLOSE_DURATION)
	await menu_tween.finished
	if not is_active:
		visible = false
		if _bases_cached:
			if is_instance_valid(title_label):
				title_label.position.y = _title_base_y
				title_label.modulate.a = 1.0
			if is_instance_valid(carousel_node):
				carousel_node.position.y = _carousel_base_y
				carousel_node.modulate.a = 1.0
			if is_instance_valid(back_button):
				back_button.position.y = _back_base_y
				back_button.modulate.a = 1.0

func _input(event: InputEvent) -> void:
	if not is_active or is_launching:
		return
	if event is InputEventMouseMotion:
		if is_instance_valid(back_button) and back_button.has_focus():
			var local_mouse: Vector2 = back_button.get_local_mouse_position()
			if not Rect2(Vector2.ZERO, back_button.size).has_point(local_mouse):
				back_button.release_focus()

func _unhandled_input(event: InputEvent) -> void:
	if not is_active or is_launching:
		return

	if event.is_action_pressed("ui_left") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_A or event.keycode == KEY_LEFT)):
		_cycle_level(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_D or event.keycode == KEY_RIGHT)):
		_cycle_level(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_down") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_S or event.keycode == KEY_DOWN)):
		if is_instance_valid(back_button):
			back_button.grab_focus()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_up") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_W or event.keycode == KEY_UP)):
		if is_instance_valid(back_button) and back_button.has_focus():
			back_button.release_focus()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_ENTER or event.keycode == KEY_SPACE)):
		_launch_level()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		_on_back_clicked()
		get_viewport().set_input_as_handled()

func _cycle_level(dir: int) -> void:
	if levels.is_empty() or is_launching:
		return
		
	Haptics.play("tick")

	current_idx = (current_idx + dir + levels.size()) % levels.size()

	_play_switch_sound(dir)
	_animate_arrow_punch(dir)
	_animate_number_transition(dir)
	_animate_title_transition()

func _update_display(_animate: bool = true) -> void:
	if levels.is_empty():
		return

	var current_data: Dictionary = levels[current_idx]
	if is_instance_valid(active_label):
		active_label.text = current_data["display_number"]
		active_label.position.x = 0.0
		active_label.modulate.a = 1.0
	if is_instance_valid(incoming_label):
		incoming_label.modulate.a = 0.0
	_update_title_text()

func _update_title_text() -> void:
	if levels.is_empty() or not is_instance_valid(title_label):
		return

	var raw_title: String = str(levels[current_idx]["title"]).strip_edges()
	if raw_title.is_empty():
		title_label.text = ""
		title_label.visible = false
		return

	title_label.visible = true
	var hex_text: String = color_text.to_html(false)
	var hex_accent: String = color_accent.to_html(false)

	if is_instance_valid(title_label):
		if "[" in raw_title and "]" in raw_title:
			title_label.text = "[center]" + raw_title + "[/center]"
		else:
			var words: PackedStringArray = raw_title.split(" ", false)
			if words.size() > 1 or title_placeholder:
				var last_word: String = words[-1]
				var first_words: String = " ".join(words.slice(0, words.size() - 1))
				if title_placeholder:
					last_word = "placeholder"
					first_words = "title"
				title_label.text = "[center][color=#%s]%s[/color] [color=#%s]%s[/color][/center]" % [hex_text, first_words, hex_accent, last_word]
			else:
				title_label.text = "[center][color=#%s]%s[/color][/center]" % [hex_text, raw_title]
	_update_level_name_box_size(visible and is_active)
	_center_title_label_in_box()
	call_deferred("_center_title_label_in_box")

func _animate_arrow_punch(dir: int) -> void:
	var is_right: bool = dir > 0
	var arrow: Control = right_arrow_btn if is_right else left_arrow_btn
	var poly: Polygon2D = right_arrow_poly if is_right else left_arrow_poly
	if not is_instance_valid(arrow) or not is_instance_valid(poly):
		return

	if not _bases_cached:
		_cache_layout_bases()
	arrow.pivot_offset = arrow.size * 0.5

	var base_x: float = _right_arrow_base_x if is_right else _left_arrow_base_x
	var hovered: bool = _is_right_hovered if is_right else _is_left_hovered
	var rest_x: float = base_x + ((2.0 if is_right else -2.0) if hovered else 0.0)
	var rest_scale: Vector2 = Vector2(1.12, 1.12) if hovered else Vector2.ONE
	var rest_color: Color = color_caret if hovered else color_text
	var punch_x: float = base_x + (3.5 if is_right else -3.5)

	if is_right:
		if arrow_right_tween and arrow_right_tween.is_valid():
			arrow_right_tween.kill()
	else:
		if arrow_left_tween and arrow_left_tween.is_valid():
			arrow_left_tween.kill()

	poly.color = color_accent

	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(arrow, "position:x", punch_x, 0.08)
	tw.tween_property(arrow, "scale", Vector2(1.22, 1.22), 0.08)

	tw.chain().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(arrow, "position:x", rest_x, 0.16)
	tw.tween_property(arrow, "scale", rest_scale, 0.16)
	tw.tween_property(poly, "color", rest_color, 0.16)

	if is_right:
		arrow_right_tween = tw
	else:
		arrow_left_tween = tw

func _animate_number_transition(dir: int) -> void:
	if not is_instance_valid(active_label) or not is_instance_valid(incoming_label):
		return

	if number_tween and number_tween.is_valid():
		number_tween.kill()

	incoming_label.text = levels[current_idx]["display_number"]
	var slide_dist: float = 14.0
	incoming_label.position.x = dir * slide_dist
	incoming_label.modulate.a = 0.0

	number_tween = create_tween()
	number_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	number_tween.set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	number_tween.tween_property(active_label, "position:x", -dir * slide_dist, 0.22)
	number_tween.tween_property(active_label, "modulate:a", 0.0, 0.18)

	number_tween.tween_property(incoming_label, "position:x", 0.0, 0.22)
	number_tween.tween_property(incoming_label, "modulate:a", 1.0, 0.20)

	var temp: Label = active_label
	active_label = incoming_label
	incoming_label = temp

func _animate_title_transition() -> void:
	if not is_instance_valid(title_label):
		return

	if title_tween and title_tween.is_valid():
		title_tween.kill()

	_update_title_text()
	if not title_label.visible:
		return

	title_label.modulate.a = 0.2
	title_label.position.y = _title_base_y - 2.0

	title_tween = create_tween()
	title_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	title_tween.set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	title_tween.tween_property(title_label, "modulate:a", 1.0, 0.22)
	title_tween.tween_property(title_label, "position:y", _title_base_y, 0.22)

func _launch_level() -> void:
	if levels.is_empty() or is_launching:
		return

	is_launching = true
	
	Haptics.play("double_click")
	
	var current_data: Dictionary = levels[current_idx]
	var path: String = current_data["path"]

	_play_confirm_sound()

	if is_instance_valid(number_container):
		number_container.pivot_offset = number_container.size * 0.5
		var tw: Tween = create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(number_container, "scale", Vector2(1.2, 1.2), 0.1)
		tw.tween_property(active_label, "modulate", color_accent, 0.1)
		tw.chain().tween_property(number_container, "scale", Vector2.ONE, 0.14)
		tw.tween_property(active_label, "modulate", Color.WHITE, 0.14)

	level_selected.emit(current_data)

	var global: Node = get_node_or_null("/root/Global")
	if is_instance_valid(global):
		global.saved_level_path = path
		if global.has_method("change_scene_smooth"):
			global.change_scene_smooth(path)
			return

	get_tree().change_scene_to_file(path)

func _on_back_clicked() -> void:
	if is_launching:
		return
	back_pressed.emit()

func _on_back_button_mouse_exited() -> void:
	if is_instance_valid(back_button) and back_button.has_focus():
		back_button.release_focus()

func _on_back_button_gui_input(event: InputEvent) -> void:
	if not is_active or is_launching:
		return
	if event.is_action_pressed("ui_up") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_W or event.keycode == KEY_UP)):
		back_button.release_focus()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_left") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_A or event.keycode == KEY_LEFT)):
		back_button.release_focus()
		_cycle_level(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_D or event.keycode == KEY_RIGHT)):
		back_button.release_focus()
		_cycle_level(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_down") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_S or event.keycode == KEY_DOWN)):
		get_viewport().set_input_as_handled()

func _on_left_arrow_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if is_instance_valid(back_button) and back_button.has_focus():
			back_button.release_focus()
		_cycle_level(-1)
		get_viewport().set_input_as_handled()

func _on_right_arrow_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if is_instance_valid(back_button) and back_button.has_focus():
			back_button.release_focus()
		_cycle_level(1)
		get_viewport().set_input_as_handled()

func _on_number_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if is_instance_valid(back_button) and back_button.has_focus():
			back_button.release_focus()
		_launch_level()
		get_viewport().set_input_as_handled()

func _animate_arrow_hover(is_right: bool, hovered: bool) -> void:
	var arrow: Control = right_arrow_btn if is_right else left_arrow_btn
	var poly: Polygon2D = right_arrow_poly if is_right else left_arrow_poly
	if not is_instance_valid(arrow) or not is_instance_valid(poly):
		return

	if not _bases_cached:
		_cache_layout_bases()
	arrow.pivot_offset = arrow.size * 0.5

	var base_x: float = _right_arrow_base_x if is_right else _left_arrow_base_x
	var target_x: float = base_x + ((2.0 if is_right else -2.0) if hovered else 0.0)
	var target_scale: Vector2 = Vector2(1.12, 1.12) if hovered else Vector2.ONE
	var target_color: Color = color_caret if hovered else color_text

	if is_right:
		if arrow_right_tween and arrow_right_tween.is_valid():
			arrow_right_tween.kill()
	else:
		if arrow_left_tween and arrow_left_tween.is_valid():
			arrow_left_tween.kill()

	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(arrow, "position:x", target_x, 0.14)
	tw.tween_property(arrow, "scale", target_scale, 0.14)
	tw.tween_property(poly, "color", target_color, 0.14)

	if is_right:
		arrow_right_tween = tw
	else:
		arrow_left_tween = tw

func _on_left_arrow_mouse_entered() -> void:
	if is_launching:
		return
	_is_left_hovered = true
	_animate_arrow_hover(false, true)

func _on_left_arrow_mouse_exited() -> void:
	_is_left_hovered = false
	_animate_arrow_hover(false, false)

func _on_right_arrow_mouse_entered() -> void:
	if is_launching:
		return
	_is_right_hovered = true
	_animate_arrow_hover(true, true)

func _on_right_arrow_mouse_exited() -> void:
	_is_right_hovered = false
	_animate_arrow_hover(true, false)

func _on_number_mouse_entered() -> void:
	if not is_instance_valid(number_container) or is_launching:
		return
	number_container.pivot_offset = number_container.size * 0.5
	if number_hover_tween and number_hover_tween.is_valid():
		number_hover_tween.kill()
	number_hover_tween = create_tween()
	number_hover_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	number_hover_tween.set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	number_hover_tween.tween_property(number_container, "scale", Vector2(1.08, 1.08), 0.14)
	if is_instance_valid(active_label):
		number_hover_tween.tween_property(active_label, "modulate", Color(1.1, 1.1, 1.1, 1.0), 0.14)

func _on_number_mouse_exited() -> void:
	if not is_instance_valid(number_container):
		return
	if number_hover_tween and number_hover_tween.is_valid():
		number_hover_tween.kill()
	number_hover_tween = create_tween()
	number_hover_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	number_hover_tween.set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	number_hover_tween.tween_property(number_container, "scale", Vector2.ONE, 0.14)
	if is_instance_valid(active_label):
		number_hover_tween.tween_property(active_label, "modulate", Color.WHITE, 0.14)

func _play_switch_sound(dir: int) -> void:
	var audio_stream: AudioStream = load("res://Assets/Sounds/dash.wav") as AudioStream
	if not audio_stream:
		return
	var sound: AudioStreamPlayer = AudioStreamPlayer.new()
	sound.stream = audio_stream
	sound.bus = &"Master"
	sound.volume_db = -16.0
	sound.pitch_scale = randf_range(1.4, 1.5) if dir > 0 else randf_range(1.25, 1.35)
	sound.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(sound)
	sound.play()
	sound.finished.connect(sound.queue_free)

func _play_confirm_sound() -> void:
	var audio_stream: AudioStream = load("res://Assets/Sounds/dash.wav") as AudioStream
	if not audio_stream:
		return
	var sound: AudioStreamPlayer = AudioStreamPlayer.new()
	sound.stream = audio_stream
	sound.bus = &"Master"
	sound.volume_db = -7.0
	sound.pitch_scale = 1.6
	sound.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(sound)
	sound.play()

	var tw: Tween = sound.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(sound, "pitch_scale", 1.3, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	sound.finished.connect(sound.queue_free)
