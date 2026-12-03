class_name NameEntryModal extends CanvasLayer

signal name_confirmed(new_name: String)
signal cancelled

@onready var background: Panel = $Background
@onready var title_label: Label = $CenterContainer/VBoxContainer/TitleLabel
@onready var line_edit: LineEdit = $CenterContainer/VBoxContainer/LineEdit
@onready var btn_confirm: Button = $CenterContainer/VBoxContainer/Buttons/BtnConfirm
@onready var btn_cancel: Button = $CenterContainer/VBoxContainer/Buttons/BtnCancel
@onready var selection_indicator: Control = $Selection
@onready var shadow_generator = %UIShadowGenerator

var is_initial_prompt: bool = false
var _last_prompt_time: int = 0

func _is_mobile_web() -> bool:
	if not OS.has_feature("web"):
		return false
	if JavaScriptBridge.has_method("eval"):
		var is_mobile = JavaScriptBridge.eval("Boolean(/Android|iPhone|iPad|iPod|webOS|BlackBerry|IEMobile|Opera Mini/i.test(navigator.userAgent) || (navigator.maxTouchPoints > 1 && /Macintosh/.test(navigator.userAgent)))")
		if is_mobile != null and bool(is_mobile):
			return true
	return DisplayServer.is_touchscreen_available()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 160
	visible = false

	if is_instance_valid(btn_confirm):
		btn_confirm.pressed.connect(_on_confirm_pressed)
	if is_instance_valid(btn_cancel):
		btn_cancel.pressed.connect(_on_cancel_pressed)
	if is_instance_valid(line_edit):
		line_edit.text_submitted.connect(func(_t): _on_confirm_pressed())
		
		if _is_mobile_web():
			line_edit.focus_mode = Control.FOCUS_NONE
			line_edit.gui_input.connect(_on_line_edit_gui_input)


	var global = get_node_or_null("/root/Global")
	if is_instance_valid(global):
		if global.has_signal("theme_color_changed"):
			global.theme_color_changed.connect(_on_theme_color_changed)
		if global.has_signal("style_changed"):
			global.style_changed.connect(func(_s): _apply_theme_colors())
		if global.has_signal("hatch_theme_changed"):
			global.hatch_theme_changed.connect(func(_h): _apply_theme_colors())

	_apply_theme_colors()

var _theme_color_dirty: bool = false

func _on_theme_color_changed(key: String, _color: Color) -> void:
	if not visible:
		return
	if key != "bg" and key != "caret" and key != "text" and key != "sub" and key != "error":
		return
	if not _theme_color_dirty:
		_theme_color_dirty = true
		_flush_theme_colors.call_deferred()

func _flush_theme_colors() -> void:
	_theme_color_dirty = false
	if visible:
		_apply_theme_colors()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and not is_initial_prompt:
			_on_cancel_pressed()
			get_viewport().set_input_as_handled()
			return
		elif event.keycode == KEY_DOWN or event.keycode == KEY_TAB:
			var cur = get_viewport().gui_get_focus_owner()
			if cur == line_edit:
				if is_instance_valid(btn_confirm) and btn_confirm.visible:
					btn_confirm.grab_focus()
				elif is_instance_valid(btn_cancel) and btn_cancel.visible:
					btn_cancel.grab_focus()
				get_viewport().set_input_as_handled()
			elif cur == btn_confirm and is_instance_valid(btn_cancel) and btn_cancel.visible:
				btn_cancel.grab_focus()
				get_viewport().set_input_as_handled()
		elif event.keycode == KEY_UP:
			var cur = get_viewport().gui_get_focus_owner()
			if cur == btn_cancel:
				if is_instance_valid(btn_confirm) and btn_confirm.visible:
					btn_confirm.grab_focus()
				else:
					line_edit.grab_focus()
				get_viewport().set_input_as_handled()
			elif cur == btn_confirm:
				line_edit.grab_focus()
				get_viewport().set_input_as_handled()

func _apply_theme_colors() -> void:
	var global = get_node_or_null("/root/Global")
	var is_paper = is_instance_valid(global) and "current_style" in global and global.current_style == "paper"
	var is_hatch = is_instance_valid(global) and ((global.current_style == "hatched") or (global.has_method("is_hatch_theme") and global.is_hatch_theme()))

	var target_font = preload("res://Fonts/FirstTimeWriting.ttf") if is_paper else preload("res://Fonts/Desert 6.ttf")
	var target_size = 9 if is_paper else 16
	var target_filter = CanvasItem.TEXTURE_FILTER_LINEAR if is_paper else CanvasItem.TEXTURE_FILTER_NEAREST

	var c_title = Color("#66d9ef")
	var c_accent = Color("#66d9ef")
	var c_text = Color.WHITE
	var c_sub = Color("#151613")
	var c_sub_alt = Color("#222228")

	if is_paper:
		c_title = Color(0.85, 0.22, 0.18, 1.0)
		c_accent = Color(0.18, 0.35, 0.72, 1.0)
		c_text = Color(0.18, 0.16, 0.22, 1.0)
		c_sub = Color(0.88, 0.85, 0.80, 1.0)
		c_sub_alt = Color(0.92, 0.90, 0.84, 1.0)
	else:
		if is_instance_valid(global) and "current_theme_colors" in global:
			c_accent = global.current_theme_colors.get("caret", Color("#66d9ef"))
			c_title = c_accent
			c_text = global.current_theme_colors.get("main", Color.WHITE)
			c_sub = global.current_theme_colors.get("sub", Color(0.15, 0.15, 0.13, 1))
			c_sub_alt = global.current_theme_colors.get("subAlt", Color(0.2, 0.2, 0.25, 1))

	if is_instance_valid(title_label):
		title_label.texture_filter = target_filter
		title_label.add_theme_font_override("font", target_font)
		title_label.add_theme_font_size_override("font_size", target_size)
		title_label.add_theme_color_override("font_color", c_title)
		title_label.remove_theme_color_override("font_shadow_color")
		title_label.remove_theme_constant_override("shadow_offset_x")
		title_label.remove_theme_constant_override("shadow_offset_y")

	if is_instance_valid(line_edit):
		line_edit.texture_filter = target_filter
		line_edit.add_theme_font_override("font", target_font)
		line_edit.add_theme_font_size_override("font_size", target_size)
		line_edit.add_theme_color_override("font_color", c_text)
		line_edit.add_theme_color_override("caret_color", c_accent)
		line_edit.add_theme_color_override("font_placeholder_color", Color(c_text.r, c_text.g, c_text.b, 0.45))
		
		var sb = StyleBoxFlat.new()
		if is_paper:
			sb.bg_color = Color(0.94, 0.92, 0.86, 0.95)
			sb.border_width_left = 1
			sb.border_width_top = 1
			sb.border_width_right = 1
			sb.border_width_bottom = 1
			sb.border_color = Color(c_accent.r, c_accent.g, c_accent.b, 0.6)
		else:
			sb.bg_color = Color(0.08, 0.08, 0.10, 0.92)
			sb.border_width_left = 1
			sb.border_width_top = 1
			sb.border_width_right = 1
			sb.border_width_bottom = 1
			sb.border_color = Color(c_accent.r, c_accent.g, c_accent.b, 0.5)
		line_edit.add_theme_stylebox_override("normal", sb)
		line_edit.add_theme_stylebox_override("focus", sb)

	var p_btn = preload("res://Assets/Textures/Paper/mat_paper_pads.tres") if is_paper else null
	for btn in [btn_confirm, btn_cancel]:
		if is_instance_valid(btn):
			btn.texture_filter = target_filter
			btn.add_theme_font_override("font", target_font)
			btn.add_theme_font_size_override("font_size", target_size)
			btn.add_theme_color_override("font_color", c_text)
			btn.remove_theme_color_override("font_shadow_color")
			btn.remove_theme_constant_override("shadow_offset_x")
			btn.remove_theme_constant_override("shadow_offset_y")
			var poly = btn.get_node_or_null("Polygon") as Polygon2D
			if is_instance_valid(poly):
				if is_paper:
					poly.material = p_btn
					poly.color = c_sub
				elif is_hatch:
					poly.material = null
					poly.color = c_sub
				else:
					poly.material = null
					poly.color = c_sub
			if btn.has_method("_update_shadow_shape"):
				btn._update_shadow_shape()

	if is_instance_valid(selection_indicator):
		var sel_poly = selection_indicator.get_node_or_null("Polygon") as Polygon2D
		if is_instance_valid(sel_poly):
			sel_poly.color = c_accent

func _open_native_browser_prompt() -> void:
	var now = Time.get_ticks_msec()
	if now - _last_prompt_time < 500:
		return
	_last_prompt_time = now
	
	if JavaScriptBridge.has_method("eval"):
		var safe_text = line_edit.text.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '')
		var js_code = 'prompt("Enter your name:", "' + safe_text + '");'
		var user_input = JavaScriptBridge.eval(js_code)
		
		if user_input != null:
			var clean = str(user_input).strip_edges()
			if not clean.is_empty():
				line_edit.text = clean
				_on_confirm_pressed()

func open_prompt(is_mandatory: bool = false) -> void:
	is_initial_prompt = is_mandatory
	visible = true
	_apply_theme_colors()

	if is_instance_valid(btn_cancel):
		btn_cancel.visible = not is_mandatory

	if is_instance_valid(line_edit):
		line_edit.text = LootLockerManager.player_name
		
		if _is_mobile_web():
			call_deferred("_open_native_browser_prompt")
		else:
			line_edit.grab_focus()
			line_edit.select_all()
			if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
				DisplayServer.virtual_keyboard_show(line_edit.text)

func _on_confirm_pressed() -> void:
	if not is_instance_valid(line_edit):
		return
	var clean = line_edit.text.strip_edges()
	if clean.is_empty():
		if _is_mobile_web():
			_open_native_browser_prompt()
		return
		
	if OS.has_feature("web"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
		
	LootLockerManager.set_player_name(clean)
	visible = false
	name_confirmed.emit(clean)

func _on_cancel_pressed() -> void:
	if is_initial_prompt:
		return
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
	visible = false
	cancelled.emit()

func _on_line_edit_gui_input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		_open_native_browser_prompt()
