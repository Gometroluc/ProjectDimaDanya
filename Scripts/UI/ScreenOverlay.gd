@tool
extends CanvasLayer

var is_fullscreen: bool = false
var can_blink: bool = true
var edges_positions: Array = []
var edges_pos_multiplier: float = 1.0
var is_ios_web: bool = false
var _pause_queued: bool = false

var tween: Tween = null

@onready var container: Control = $Container
@onready var label: Label = $Container/Label
@onready var edges_container: Control = $Container/EdgesContainer
@onready var icons_container: Control = $Container/Label/IconsContainer
@onready var in_level_menu: Control = get_node_or_null("../PauseUI/InLevel")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	if Engine.is_editor_hint():
		container.visible = false
		return

	is_ios_web = check_is_ios_web()

	for edge in edges_container.get_children():
		var line = edge.get_child(0)
		edges_positions.append(line.position)

	var global = get_node_or_null("/root/Global")
	if is_instance_valid(global):
		if global.has_signal("theme_color_changed"):
			global.theme_color_changed.connect(_on_theme_color_changed)
		if global.has_signal("style_changed"):
			global.style_changed.connect(_on_style_changed)

	_apply_theme_colors()
	update_mode()

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return

	update_mode()

	if is_fullscreen:
		edges_pos_multiplier = -0.5
		return

	if can_blink:
		blink()

	update_edges()

func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return

	# Handle ESC in levels: 1st press pauses, 2nd press exits fullscreen
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if is_instance_valid(in_level_menu):
			if not get_tree().paused:
				_pause_queued = true
				in_level_menu.toggle_pause(true)
				get_viewport().set_input_as_handled()
			else:
				_exit_fullscreen()
				get_viewport().set_input_as_handled()
		elif is_fullscreen:
			_exit_fullscreen()
			get_viewport().set_input_as_handled()
		return

	if is_fullscreen:
		return

	var viewport_size = get_viewport().get_visible_rect().size
	var is_landscape = viewport_size.x >= viewport_size.y
	if is_mobile_browser() and not is_landscape:
		return

	var is_click = event is InputEventMouseButton and event.pressed
	var is_tap = event is InputEventScreenTouch and event.pressed
	var is_key = event is InputEventKey and event.pressed and not event.echo and event.keycode != KEY_ESCAPE

	if is_click or is_tap or is_key:
		_enter_fullscreen()
		get_viewport().set_input_as_handled()

func _enter_fullscreen() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	lock_web_landscape()
	lock_web_escape()

func _exit_fullscreen() -> void:
	unlock_web_escape()
	if is_fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

var _theme_color_dirty: bool = false

func _on_theme_color_changed(key: String, _color: Color) -> void:
	if not visible:
		return
	if key != "bg" and key != "caret" and key != "text":
		return
	if not _theme_color_dirty:
		_theme_color_dirty = true
		_flush_theme_colors.call_deferred()

func _flush_theme_colors() -> void:
	_theme_color_dirty = false
	if visible:
		_apply_theme_colors()

func _on_style_changed(_new_style: String) -> void:
	_apply_theme_colors()

func _apply_theme_colors() -> void:
	var global = get_node_or_null("/root/Global")
	var is_paper: bool = is_instance_valid(global) and ("current_style" in global) and global.current_style == "paper"

	var c_bg: Color = Color(0.05, 0.05, 0.07, 0.88)
	var c_accent: Color = Color("#66d9ef")
	var c_text: Color = Color("#e2e2dc")

	if is_paper:
		c_bg = Color(0.93, 0.91, 0.87, 0.90)
		c_accent = Color(0.18, 0.35, 0.72, 1.0)
		c_text = Color(0.18, 0.35, 0.72, 1.0)
	elif is_instance_valid(global) and ("current_theme_colors" in global) and not global.current_theme_colors.is_empty():
		var raw_bg: Color = global.current_theme_colors.get("bg", Color(0.05, 0.05, 0.07, 1.0))
		c_bg = Color(raw_bg.r, raw_bg.g, raw_bg.b, 0.88)
		c_accent = global.current_theme_colors.get("caret", Color("#66d9ef"))
		c_text = global.current_theme_colors.get("text", c_accent)
		if absf(c_text.get_luminance() - c_bg.get_luminance()) < 0.25:
			c_text = c_accent

	var target_font = preload("res://Fonts/FirstTimeWriting.ttf") if is_paper else preload("res://Fonts/Desert 6.ttf")
	var target_filter = CanvasItem.TEXTURE_FILTER_LINEAR if is_paper else CanvasItem.TEXTURE_FILTER_NEAREST

	_apply_background_color(c_bg)

	if is_instance_valid(label):
		label.label_settings = null
		label.material = null
		label.texture_filter = target_filter
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", target_font)
		label.add_theme_color_override("font_color", c_text)
		label.remove_theme_color_override("font_shadow_color")
		label.remove_theme_color_override("font_outline_color")

	if is_instance_valid(icons_container):
		icons_container.modulate = c_accent
		for icon in icons_container.get_children():
			if icon is CanvasItem:
				icon.texture_filter = target_filter

	if is_instance_valid(edges_container):
		for edge in edges_container.get_children():
			if edge.get_child_count() == 0:
				continue
			var line = edge.get_child(0)
			if line is Line2D:
				line.default_color = c_accent
				line.antialiased = is_paper
			elif line is ColorRect or line is Polygon2D:
				line.color = c_accent
			elif line is CanvasItem:
				line.modulate = c_accent

func _apply_background_color(c_bg: Color) -> void:
	if not is_instance_valid(container):
		return

	var bg_node: Control = null
	if container is ColorRect or container is Panel or container is PanelContainer:
		bg_node = container
	else:
		for child in container.get_children():
			if child == edges_container or child == label:
				continue
			if child is ColorRect or child is Panel or child is PanelContainer:
				bg_node = child
				break

	if not is_instance_valid(bg_node):
		var rect := ColorRect.new()
		rect.name = "OverlayBg"
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		container.add_child(rect)
		container.move_child(rect, 0)
		bg_node = rect

	if bg_node is ColorRect:
		bg_node.color = c_bg
	elif bg_node is Panel or bg_node is PanelContainer:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c_bg
		bg_node.add_theme_stylebox_override("panel", sb)

func blink() -> void:
	can_blink = false

	if tween and tween.is_valid():
		tween.kill()

	tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)

	tween.tween_property(label, "modulate:a", 0.4, 0.5)
	tween.parallel().tween_property(self, "edges_pos_multiplier", 1.1, 0.5)
	tween.tween_property(label, "modulate:a", 1.0, 0.5)
	tween.parallel().tween_property(self, "edges_pos_multiplier", 0.9, 0.5)

	await tween.finished
	can_blink = true

func update_mode() -> void:
	var mode = DisplayServer.window_get_mode()
	is_fullscreen = (mode == DisplayServer.WINDOW_MODE_FULLSCREEN) or (mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)

	var viewport_size = get_viewport().get_visible_rect().size
	var is_landscape = viewport_size.x >= viewport_size.y

	if (is_fullscreen and is_landscape) or (is_ios_web and is_landscape):
		container.visible = false
		_pause_queued = false
		container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		container.visible = true
		icons_container.visible = false
		container.mouse_filter = Control.MOUSE_FILTER_STOP

		if is_mobile_browser() and not is_landscape:
			label.text = "rotate device to landscape"
			icons_container.visible = true
		elif DisplayServer.is_touchscreen_available():
			label.text = "tap to focus"
		else:
			label.text = "click to focus"

		if is_instance_valid(in_level_menu):
			if not get_tree().paused and not _pause_queued:
				_pause_queued = true
				await get_tree().process_frame
				if is_inside_tree() and is_instance_valid(in_level_menu) and not get_tree().paused and container.visible:
					in_level_menu.toggle_pause(true)
				_pause_queued = false

func update_edges() -> void:
	for edge in edges_container.get_children():
		var idx = edge.get_index()
		if idx >= edges_positions.size():
			continue
		var line = edge.get_child(0)
		var target_pos = edges_positions[idx] * edges_pos_multiplier
		line.position = target_pos

func lock_web_escape() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""
			if (navigator.keyboard && navigator.keyboard.lock) {
				navigator.keyboard.lock(['Escape']).catch(function(error) {
					console.log('Keyboard lock failed:', error);
				});
			}
		""")

func unlock_web_escape() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""
			if (navigator.keyboard && navigator.keyboard.unlock) {
				navigator.keyboard.unlock();
			}
		""")

func lock_web_landscape() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""
			if (screen.orientation && screen.orientation.lock) {
				screen.orientation.lock('landscape').catch(function(error) {
					console.log('Orientation lock failed:', error);
				});
			}
		""")

func check_is_ios_web() -> bool:
	if not OS.has_feature("web"):
		return false
	return JavaScriptBridge.eval("""
		/iPhone|iPad|iPod/i.test(navigator.userAgent) ||
		(navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1)
	""")

func is_mobile_browser() -> bool:
	if not OS.has_feature("web"):
		return false
	return is_ios_web or JavaScriptBridge.eval("""
		/Android|webOS|BlackBerry|IEMobile|Opera Mini/i.test(navigator.userAgent)
	""")
