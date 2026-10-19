class_name LevelSelect
extends Control

signal back_pressed
signal level_selected(level_data: Dictionary)

@export var levels_dir: String = "res://Scenes/Levels/"

@onready var bg_rect: ColorRect = $Background
@onready var title_label: RichTextLabel = $TitleLabel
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

var arrow_left_tween: Tween
var arrow_right_tween: Tween
var number_tween: Tween
var title_tween: Tween
var menu_tween: Tween

var color_bg: Color = Color("#111111")
var color_text: Color = Color("#e2e2dc")
var color_accent: Color = Color("#fae877")
var color_caret: Color = Color("#66d9ef")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	modulate.a = 0.0

	active_label = number_label
	incoming_label = number_label_alt

	if is_instance_valid(left_arrow_btn):
		if not left_arrow_btn.gui_input.is_connected(_on_left_arrow_input):
			left_arrow_btn.gui_input.connect(_on_left_arrow_input)
		if not left_arrow_btn.mouse_entered.is_connected(_on_left_arrow_mouse_entered):
			left_arrow_btn.mouse_entered.connect(_on_left_arrow_mouse_entered)
		if not left_arrow_btn.mouse_exited.is_connected(_on_left_arrow_mouse_exited):
			left_arrow_btn.mouse_exited.connect(_on_left_arrow_mouse_exited)

	if is_instance_valid(right_arrow_btn):
		if not right_arrow_btn.gui_input.is_connected(_on_right_arrow_input):
			right_arrow_btn.gui_input.connect(_on_right_arrow_input)
		if not right_arrow_btn.mouse_entered.is_connected(_on_right_arrow_mouse_entered):
			right_arrow_btn.mouse_entered.connect(_on_right_arrow_mouse_entered)
		if not right_arrow_btn.mouse_exited.is_connected(_on_right_arrow_mouse_exited):
			right_arrow_btn.mouse_exited.connect(_on_right_arrow_mouse_exited)

	if is_instance_valid(number_container):
		if not number_container.gui_input.is_connected(_on_number_input):
			number_container.gui_input.connect(_on_number_input)
		if not number_container.mouse_entered.is_connected(_on_number_mouse_entered):
			number_container.mouse_entered.connect(_on_number_mouse_entered)
		if not number_container.mouse_exited.is_connected(_on_number_mouse_exited):
			number_container.mouse_exited.connect(_on_number_mouse_exited)

	if is_instance_valid(back_button):
		if not back_button.pressed.is_connected(_on_back_clicked):
			back_button.pressed.connect(_on_back_clicked)
		if not back_button.gui_input.is_connected(_on_back_button_gui_input):
			back_button.gui_input.connect(_on_back_button_gui_input)

	_setup_theme_colors()
	_connect_theme_signal()
	discover_levels()

	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if global_node.has_signal("style_changed"):
			global_node.style_changed.connect(_update_style)
		if "current_style" in global_node:
			_update_style(global_node.current_style)

func _update_style(style: String) -> void:
	var is_paper = (style == "paper")
	var target_font = preload("res://Fonts/FirstTimeWriting.ttf") if is_paper else preload("res://Fonts/Desert 6.ttf")
	var target_filter = CanvasItem.TEXTURE_FILTER_LINEAR if is_paper else CanvasItem.TEXTURE_FILTER_NEAREST
	var text_mat = preload("res://Assets/Textures/Paper/mat_paper_text.tres") if is_paper else null
	var surf_mat = preload("res://Assets/Textures/Paper/mat_paper_portal.tres") if is_paper else null
	var target_font_size = 9 if is_paper else 16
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

	_apply_colors()
	_update_display(false)

func _setup_theme_colors() -> void:
	if not is_inside_tree():
		return
	var global = get_node_or_null("/root/Global")
	if is_instance_valid(global) and "current_theme_colors" in global:
		var colors = global.current_theme_colors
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
	var global = get_node_or_null("/root/Global")
	if is_instance_valid(global) and global.has_signal("theme_color_changed"):
		global.theme_color_changed.connect(_on_theme_color_changed)

func _on_theme_color_changed(key: String, color: Color) -> void:
	if key == "bg":
		color_bg = color
	elif key == "text":
		color_text = color
	elif key == "sub":
		color_accent = color
	elif key == "caret":
		color_caret = color
	_apply_colors()

func _apply_colors() -> void:
	_setup_theme_colors()
	if is_instance_valid(bg_rect):
		bg_rect.color = color_bg
	if is_instance_valid(left_arrow_poly):
		left_arrow_poly.color = color_text
	if is_instance_valid(right_arrow_poly):
		right_arrow_poly.color = color_text
	if is_instance_valid(active_label):
		active_label.add_theme_color_override("font_color", color_text)
		active_label.remove_theme_color_override("font_outline_color")
		active_label.remove_theme_constant_override("outline_size")
		active_label.remove_theme_color_override("font_shadow_color")
		active_label.remove_theme_constant_override("shadow_offset_x")
		active_label.remove_theme_constant_override("shadow_offset_y")
	if is_instance_valid(incoming_label):
		incoming_label.add_theme_color_override("font_color", color_text)
		incoming_label.remove_theme_color_override("font_outline_color")
		incoming_label.remove_theme_constant_override("outline_size")
		incoming_label.remove_theme_color_override("font_shadow_color")
		incoming_label.remove_theme_constant_override("shadow_offset_x")
		incoming_label.remove_theme_constant_override("shadow_offset_y")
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
	var known_titles = {
		"res://Scenes/Levels/Level1.tscn": "easy goings",
		"res://Scenes/Levels/Level2.tscn": "two hop",
		"res://Scenes/Levels/Level3.tscn": "bouncy introduction",
		"res://Scenes/Levels/Level4.tscn": "hot complication",
		"res://Scenes/Levels/Level5.tscn": "bouncy boingy",
		"res://Scenes/Levels/Level6.tscn": "dont trip on the lasers",
		"res://Scenes/Levels/Level7.tscn": "teleportation",
		"res://Scenes/Levels/Level8.tscn": "put it all together",
		"res://Scenes/Levels/Level9.tscn": "ball of fire",
		"res://Scenes/Levels/Level10.tscn": "spin spin windmills",
		"res://Scenes/Levels/Level11.tscn": "yikes ]:",
		"res://Scenes/Levels/Level12.tscn": "",
		"res://Scenes/Levels/Level13.tscn": "",
		"res://Scenes/Levels/Level14.tscn": "",
		"res://Scenes/Levels/Level15.tscn": "",
		"res://Scenes/Levels/Test.tscn": "tough level"
	}
	var all_files: Array[String] = []
	var dir = DirAccess.open(levels_dir)
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		while file_name != "":
			if not dir.current_is_dir():
				var clean_name = file_name
				if clean_name.ends_with(".remap"):
					clean_name = clean_name.trim_suffix(".remap")
				if clean_name.ends_with(".tscn"):
					var full_path = levels_dir + clean_name
					if not all_files.has(full_path):
						all_files.append(full_path)
			file_name = dir.get_next()
		dir.list_dir_end()

	if all_files.is_empty():
		for n in range(1, 30):
			var candidate = levels_dir + "Level" + str(n) + ".tscn"
			if ResourceLoader.exists(candidate) and not all_files.has(candidate):
				all_files.append(candidate)
		var test_scene = levels_dir + "Test.tscn"
		if ResourceLoader.exists(test_scene) and not all_files.has(test_scene):
			all_files.append(test_scene)

	var next_map = {}
	var titles_from_file = {}
	var regex_next = RegEx.create_from_string('next_level_path\\s*=\\s*"([^"]+)"')
	var regex_title = RegEx.create_from_string('level_title\\s*=\\s*"([^"]+)"')

	for path in all_files:
		var f = FileAccess.open(path, FileAccess.READ)
		if f:
			var content = f.get_as_text()
			var m_next = regex_next.search(content)
			if m_next:
				next_map[path] = m_next.get_string(1)
			var m_title = regex_title.search(content)
			if m_title:
				titles_from_file[path] = m_title.get_string(1)

	for p in all_files:
		if not titles_from_file.has(p) or titles_from_file[p].is_empty():
			if known_titles.has(p):
				titles_from_file[p] = known_titles[p]

	if next_map.is_empty():
		for i in range(1, 15):
			var from_p = levels_dir + "Level" + str(i) + ".tscn"
			var to_p = levels_dir + "Level" + str(i + 1) + ".tscn"
			if all_files.has(from_p) and all_files.has(to_p):
				next_map[from_p] = to_p

	var pointed_to = {}
	for from_path in next_map.keys():
		var to_path = next_map[from_path]
		pointed_to[to_path] = true

	var start_level = ""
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
	var visited = {}
	var curr = start_level
	while curr != "" and all_files.has(curr) and not visited.has(curr):
		visited[curr] = true
		ordered_paths.append(curr)
		curr = next_map.get(curr, "")

	var remaining: Array[String] = []
	for p in all_files:
		if not visited.has(p):
			remaining.append(p)
	var regex_num = RegEx.create_from_string("Level(\\d+)")
	remaining.sort_custom(func(a: String, b: String) -> bool:
		var ma = regex_num.search(a)
		var mb = regex_num.search(b)
		if ma and mb:
			return int(ma.get_string(1)) < int(mb.get_string(1))
		return a < b
	)
	ordered_paths.append_array(remaining)

	for i in range(ordered_paths.size()):
		var p = ordered_paths[i]
		var lvl_num = i + 1
		var title = titles_from_file.get(p, "").strip_edges()
		levels.append({
			"number": lvl_num,
			"display_number": "%02d" % lvl_num,
			"title": title,
			"path": p
		})

	if is_inside_tree():
		var global = get_node_or_null("/root/Global")
		if is_instance_valid(global) and "saved_level_path" in global:
			for i in range(levels.size()):
				if levels[i]["path"] == global.saved_level_path:
					current_idx = i
					break

func open() -> void:
	discover_levels()
	is_active = true
	is_launching = false
	visible = true

	var focus_owner = get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus_owner):
		focus_owner.release_focus()

	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_style" in global_node:
		_update_style(global_node.current_style)
	else:
		_apply_colors()
		_update_display(false)

	if menu_tween and menu_tween.is_valid():
		menu_tween.kill()

	modulate.a = 0.0

	menu_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	menu_tween.tween_property(self, "modulate:a", 1.0, 0.22)

	if is_instance_valid(title_label) and title_label.visible:
		title_label.position.y = 26.0
		var tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(title_label, "position:y", 30.0, 0.22)

func close() -> void:
	is_active = false
	var focus_owner = get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus_owner):
		focus_owner.release_focus()
	if menu_tween and menu_tween.is_valid():
		menu_tween.kill()

	menu_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	menu_tween.tween_property(self, "modulate:a", 0.0, 0.16)
	await menu_tween.finished
	visible = false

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

	current_idx = (current_idx + dir + levels.size()) % levels.size()

	_play_switch_sound(dir)
	_animate_arrow_punch(dir)
	_animate_number_transition(dir)
	_animate_title_transition()

func _update_display(animate: bool = true) -> void:
	if levels.is_empty():
		return

	var current_data = levels[current_idx]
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

	var raw_title: String = levels[current_idx]["title"].strip_edges()
	if raw_title.is_empty():
		title_label.text = ""
		title_label.visible = false
		return

	title_label.visible = true
	var hex_text = color_text.to_html(false)
	var hex_accent = color_accent.to_html(false)

	if "[" in raw_title and "]" in raw_title:
		title_label.text = "[center]" + raw_title + "[/center]"
		return

	var words = raw_title.split(" ", false)
	if words.size() <= 1:
		title_label.text = "[center][color=#%s]%s[/color][/center]" % [hex_text, raw_title]
	else:
		var last_word = words[-1]
		var first_words = " ".join(words.slice(0, words.size() - 1))
		title_label.text = "[center][color=#%s]%s[/color] [color=#%s]%s[/color][/center]" % [hex_text, first_words, hex_accent, last_word]

func _animate_arrow_punch(dir: int) -> void:
	var arrow = right_arrow_btn if dir > 0 else left_arrow_btn
	var poly = right_arrow_poly if dir > 0 else left_arrow_poly
	if not is_instance_valid(arrow) or not is_instance_valid(poly):
		return

	var shift_x = 2.0 if dir > 0 else -2.0
	poly.color = color_accent

	var tw = arrow.create_tween()
	tw.set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(arrow, "position:x", arrow.position.x + shift_x, 0.08)

	tw.chain().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(arrow, "position:x", arrow.position.x, 0.14)
	tw.tween_property(poly, "color", color_text, 0.14)

func _animate_number_transition(dir: int) -> void:
	if not is_instance_valid(active_label) or not is_instance_valid(incoming_label):
		return

	if number_tween and number_tween.is_valid():
		number_tween.kill()

	incoming_label.text = levels[current_idx]["display_number"]
	var slide_dist = 14.0
	incoming_label.position.x = dir * slide_dist
	incoming_label.modulate.a = 0.0

	number_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	
	number_tween.tween_property(active_label, "position:x", -dir * slide_dist, 0.20)
	number_tween.tween_property(active_label, "modulate:a", 0.0, 0.16)

	number_tween.tween_property(incoming_label, "position:x", 0.0, 0.20)
	number_tween.tween_property(incoming_label, "modulate:a", 1.0, 0.18)

	var temp = active_label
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
	title_label.position.y = 28.0

	title_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	title_tween.tween_property(title_label, "modulate:a", 1.0, 0.20)
	title_tween.tween_property(title_label, "position:y", 30.0, 0.20)

func _launch_level() -> void:
	if levels.is_empty() or is_launching:
		return

	is_launching = true
	var current_data = levels[current_idx]
	var path: String = current_data["path"]

	_play_confirm_sound()

	if is_instance_valid(number_container):
		var tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(number_container, "scale", Vector2(1.2, 1.2), 0.1)
		tw.tween_property(active_label, "modulate", color_accent, 0.1)
		tw.chain().tween_property(number_container, "scale", Vector2.ONE, 0.14)
		tw.tween_property(active_label, "modulate", Color.WHITE, 0.14)

	level_selected.emit(current_data)

	var global = get_node_or_null("/root/Global")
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

func _on_left_arrow_mouse_entered() -> void:
	if not is_instance_valid(left_arrow_btn) or is_launching:
		return
	var tw = left_arrow_btn.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(left_arrow_btn, "scale", Vector2.ONE, 0.12)
	if is_instance_valid(left_arrow_poly):
		left_arrow_poly.color = color_accent

func _on_left_arrow_mouse_exited() -> void:
	if not is_instance_valid(left_arrow_btn):
		return
	var tw = left_arrow_btn.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(left_arrow_btn, "scale", Vector2.ONE, 0.12)
	if is_instance_valid(left_arrow_poly):
		left_arrow_poly.color = color_text

func _on_right_arrow_mouse_entered() -> void:
	if not is_instance_valid(right_arrow_btn) or is_launching:
		return
	var tw = right_arrow_btn.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(right_arrow_btn, "scale", Vector2.ONE, 0.12)
	if is_instance_valid(right_arrow_poly):
		right_arrow_poly.color = color_accent

func _on_right_arrow_mouse_exited() -> void:
	if not is_instance_valid(right_arrow_btn):
		return
	var tw = right_arrow_btn.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(right_arrow_btn, "scale", Vector2.ONE, 0.12)
	if is_instance_valid(right_arrow_poly):
		right_arrow_poly.color = color_text

func _on_number_mouse_entered() -> void:
	if not is_instance_valid(number_container) or is_launching:
		return
	var tw = number_container.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(number_container, "scale", Vector2.ONE, 0.12)

func _on_number_mouse_exited() -> void:
	if not is_instance_valid(number_container):
		return
	var tw = number_container.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(number_container, "scale", Vector2.ONE, 0.12)

func _play_switch_sound(dir: int) -> void:
	var audio_stream = load("res://Assets/Sounds/dash.wav")
	if not audio_stream:
		return
	var sound = AudioStreamPlayer.new()
	sound.stream = audio_stream
	sound.bus = &"Master"
	sound.volume_db = -16.0
	sound.pitch_scale = randf_range(1.4, 1.5) if dir > 0 else randf_range(1.25, 1.35)
	sound.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(sound)
	sound.play()
	sound.finished.connect(sound.queue_free)

func _play_confirm_sound() -> void:
	var audio_stream = load("res://Assets/Sounds/dash.wav")
	if not audio_stream:
		return
	var sound = AudioStreamPlayer.new()
	sound.stream = audio_stream
	sound.bus = &"Master"
	sound.volume_db = -7.0
	sound.pitch_scale = 1.6
	sound.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(sound)
	sound.play()

	var tw = sound.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(sound, "pitch_scale", 1.3, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	sound.finished.connect(sound.queue_free)
