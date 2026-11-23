class_name UIButton
extends Button

signal action_triggered

var shift_offset: Vector2 = Vector2(4, 0)
var anim_duration: float = 0.14

var shadow: Polygon2D = null
var is_active_focus: bool = false

@onready var polygon: Polygon2D = get_node_or_null("Polygon") if has_node("Polygon") else get_node_or_null("../Ground")
@onready var shadow_generator = get_node_or_null("%UIShadowGenerator") if has_node("%UIShadowGenerator") else (get_tree().root.find_child("UIShadowGenerator", true, false) if is_inside_tree() else null)

var tween: Tween

@export var polygon_color_key: String = "bg"
@export var font_color_key: String = "text"
@export var corner_radius: float = 4.0
@export var corner_segments: int = 4
@export var enable_slide: bool = false
@export var spinning_edges: bool = false
@export var wave_amplitude: float = 1.4
@export var wave_length: float = 7.5
@export var wave_speed: float = 3.5

var wave_phase: float = 0.0

var hatch_mat: ShaderMaterial = null

func _get_or_create_hatch_mat() -> ShaderMaterial:
	if hatch_mat == null:
		hatch_mat = ShaderMaterial.new()
		hatch_mat.shader = preload("res://Shaders/hatch_pattern.gdshader")
		hatch_mat.set_shader_parameter("stripe_interval", 2)
		hatch_mat.set_shader_parameter("transparent_bg", true)
	hatch_mat.set_shader_parameter("direction", 2)
	return hatch_mat

func _generate_rounded_rect(hw: float, hh: float, r: float, segs: int) -> PackedVector2Array:
	var pts = PackedVector2Array()
	r = clampf(r, 0.0, minf(hw, hh))
	if r <= 0.5:
		return PackedVector2Array([Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh)])
	var corners = [
		{"center": Vector2(hw - r, -hh + r), "start_angle": -PI * 0.5, "end_angle": 0.0},
		{"center": Vector2(hw - r, hh - r), "start_angle": 0.0, "end_angle": PI * 0.5},
		{"center": Vector2(-hw + r, hh - r), "start_angle": PI * 0.5, "end_angle": PI},
		{"center": Vector2(-hw + r, -hh + r), "start_angle": PI, "end_angle": PI * 1.5}
	]
	for c in corners:
		for i in range(segs + 1):
			var a = lerpf(c.start_angle, c.end_angle, float(i) / float(segs))
			pts.append(c.center + Vector2(cos(a), sin(a)) * r)
	return pts

func _generate_wavy_rect(hw: float, hh: float, r: float, amp: float, wave_len: float, phase: float) -> PackedVector2Array:
	r = clampf(r, 0.0, minf(hw, hh))
	var straight_w = 2.0 * (hw - r)
	var straight_h = 2.0 * (hh - r)
	var corner_arc = 0.5 * PI * r
	var perimeter = 2.0 * straight_w + 2.0 * straight_h + 4.0 * corner_arc
	var num_waves = max(4, roundi(perimeter / wave_len))
	var total_samples = num_waves * 8
	var pts = PackedVector2Array()
	for i in range(total_samples):
		var t = float(i) / float(total_samples)
		var s = t * perimeter
		var wave_val = amp * sin(t * num_waves * TAU + phase)
		var p = Vector2.ZERO
		var n = Vector2.ZERO
		if s < straight_w:
			p = Vector2(-hw + r + s, -hh)
			n = Vector2(0, -1)
		elif s < straight_w + corner_arc:
			var cs = s - straight_w
			var ang = -PI * 0.5 + (cs / corner_arc) * (PI * 0.5)
			n = Vector2(cos(ang), sin(ang))
			p = Vector2(hw - r, -hh + r) + n * r
		elif s < straight_w + corner_arc + straight_h:
			var ss = s - (straight_w + corner_arc)
			p = Vector2(hw, -hh + r + ss)
			n = Vector2(1, 0)
		elif s < straight_w + 2.0 * corner_arc + straight_h:
			var cs = s - (straight_w + corner_arc + straight_h)
			var ang = (cs / corner_arc) * (PI * 0.5)
			n = Vector2(cos(ang), sin(ang))
			p = Vector2(hw - r, hh - r) + n * r
		elif s < 2.0 * straight_w + 2.0 * corner_arc + straight_h:
			var ss = s - (straight_w + 2.0 * corner_arc + straight_h)
			p = Vector2(hw - r - ss, hh)
			n = Vector2(0, 1)
		elif s < 2.0 * straight_w + 3.0 * corner_arc + straight_h:
			var cs = s - (2.0 * straight_w + 2.0 * corner_arc + straight_h)
			var ang = PI * 0.5 + (cs / corner_arc) * (PI * 0.5)
			n = Vector2(cos(ang), sin(ang))
			p = Vector2(-hw + r, hh - r) + n * r
		elif s < 2.0 * straight_w + 3.0 * corner_arc + 2.0 * straight_h:
			var ss = s - (2.0 * straight_w + 3.0 * corner_arc + straight_h)
			p = Vector2(-hw, hh - r - ss)
			n = Vector2(-1, 0)
		else:
			var cs = s - (2.0 * straight_w + 3.0 * corner_arc + 2.0 * straight_h)
			var ang = PI + (cs / corner_arc) * (PI * 0.5)
			n = Vector2(cos(ang), sin(ang))
			p = Vector2(-hw + r, -hh + r) + n * r
		pts.append(p + n * wave_val)
	return pts

func _ready() -> void:
	text = text.to_lower()
	resized.connect(_on_resized)
	
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)
	
	if shadow_generator and is_instance_valid(polygon):
		shadow = shadow_generator.generate_shadow(self, polygon)
		
	_update_polygon_size()
		
		
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if global_node.has_signal("theme_color_changed"):
			global_node.theme_color_changed.connect(_on_theme_color_changed)
		if global_node.has_signal("hatch_theme_changed"):
			global_node.hatch_theme_changed.connect(func(_h):
				_update_shadow_shape()
				_refresh_visual_colors()
			)
		if global_node.has_signal("style_changed"):
			global_node.style_changed.connect(_update_style)
		if "current_style" in global_node:
			_update_style(global_node.current_style)
		if "current_theme_colors" in global_node and not global_node.current_theme_colors.is_empty():
			_update_theme_colors(global_node.current_theme_colors)
			
func _is_paper_mode() -> bool:
	var global_node = get_node_or_null("/root/Global")
	return is_instance_valid(global_node) and "current_style" in global_node and global_node.current_style == "paper"

func _get_computed_surface_color() -> Color:
	var global_node = get_node_or_null("/root/Global")
	if not is_instance_valid(global_node) or global_node.current_theme_colors.is_empty():
		return Color(0.15, 0.15, 0.14, 1.0)
	var colors: Dictionary = global_node.current_theme_colors
	var base: Color = colors.get(polygon_color_key, Color(0.15, 0.15, 0.14, 1.0))
	if is_active_focus and not _is_paper_mode():
		var caret: Color = colors.get("caret", Color.WHITE)
		base = base.lerp(caret, 0.14)
	return base

func _refresh_visual_colors() -> void:
	var global_node = get_node_or_null("/root/Global")
	var surf_col = _get_computed_surface_color()
	if is_instance_valid(polygon):
		polygon.color = surf_col
	if is_instance_valid(global_node) and not global_node.current_theme_colors.is_empty():
		if global_node.current_theme_colors.has(font_color_key):
			_set_font_color(global_node.current_theme_colors[font_color_key])

func _update_style(style: String) -> void:
	if style == "paper":
		var p_mat = preload("res://Assets/Textures/Paper/mat_paper_portal.tres")
		if is_instance_valid(polygon):
			polygon.material = p_mat
		material = preload("res://Assets/Textures/Paper/mat_paper_text.tres")
		add_theme_font_override("font", preload("res://Fonts/FirstTimeWriting.ttf"))
		add_theme_font_size_override("font_size", 9)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	else:
		if is_instance_valid(polygon):
			polygon.material = null
		material = null
		add_theme_font_override("font", preload("res://Fonts/Desert 6.ttf"))
		add_theme_font_size_override("font_size", 16)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		remove_theme_color_override("font_shadow_color")
		remove_theme_constant_override("shadow_offset_x")
		remove_theme_constant_override("shadow_offset_y")
		remove_theme_constant_override("outline_size")
		remove_theme_color_override("font_outline_color")
	_refresh_visual_colors()
	_update_shadow_shape()

func _on_theme_color_changed(color_key: String, _color: Color) -> void:
	if color_key == polygon_color_key or color_key == font_color_key or color_key == "caret" or color_key == "main":
		_refresh_visual_colors()

func _update_theme_colors(_colors: Dictionary) -> void:
	_refresh_visual_colors()
	_update_shadow_shape()

func _set_font_color(color: Color) -> void:
	var global_node = get_node_or_null("/root/Global")
	var hover_col = color
	var press_col = color
	if is_instance_valid(global_node) and not global_node.current_theme_colors.is_empty():
		if not _is_paper_mode():
			hover_col = global_node.current_theme_colors.get("caret", color)
			press_col = global_node.current_theme_colors.get("main", hover_col)
	add_theme_color_override("font_color", hover_col if is_active_focus else color)
	add_theme_color_override("font_hover_color", hover_col)
	add_theme_color_override("font_focus_color", hover_col)
	add_theme_color_override("font_pressed_color", press_col)

func _on_mouse_entered() -> void:
	var global_node = get_node_or_null("/root/Global")
	var is_transitioning = is_instance_valid(global_node) and ("is_scene_transitioning" in global_node) and global_node.is_scene_transitioning
	if is_transitioning:
		return
	grab_focus()

func _on_mouse_exited() -> void:
	if not has_focus():
		is_active_focus = false
		_refresh_visual_colors()
		animate_state(Vector2.ZERO, Vector2.ONE, Color.WHITE)

func _on_focus_entered() -> void:
	is_active_focus = true
	_refresh_visual_colors()
	var off = shift_offset if enable_slide else Vector2.ZERO
	animate_state(off, Vector2.ONE, Color(1.08, 1.08, 1.08, 1.0))
	play_select_sound()

func _on_focus_exited() -> void:
	is_active_focus = false
	_refresh_visual_colors()
	animate_state(Vector2.ZERO, Vector2.ONE, Color.WHITE)

func _on_button_down() -> void:
	var global_node = get_node_or_null("/root/Global")
	var is_transitioning = is_instance_valid(global_node) and ("is_scene_transitioning" in global_node) and global_node.is_scene_transitioning
	if is_transitioning:
		release_focus()
		return
	play_press_sound()
	var off = shift_offset if enable_slide else Vector2.ZERO
	animate_state(off, Vector2(0.95, 0.95), Color(0.92, 0.92, 0.92, 1.0))
	action_triggered.emit()

func _on_button_up() -> void:
	var has_foc = has_focus()
	is_active_focus = has_foc
	_refresh_visual_colors()
	var off = (shift_offset if enable_slide else Vector2.ZERO) if has_foc else Vector2.ZERO
	var sc = Vector2.ONE
	var mod_c = Color(1.08, 1.08, 1.08, 1.0) if has_foc else Color.WHITE
	animate_state(off, sc, mod_c)

func play_select_sound() -> void:
	var audio_stream = load("res://Assets/Sounds/dash.wav")
	if not audio_stream:
		return
	var sound = AudioStreamPlayer.new()
	sound.stream = audio_stream
	sound.bus = &"Master"
	sound.volume_db = -18.0
	sound.pitch_scale = randf_range(1.35, 1.45)
	sound.process_mode = Node.PROCESS_MODE_ALWAYS
	
	var parent_node = get_tree().current_scene
	if not is_instance_valid(parent_node):
		parent_node = get_tree().root
	parent_node.add_child(sound)
	sound.play()
	
	var tw = sound.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(sound, "volume_db", -36.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	sound.finished.connect(sound.queue_free)

func play_press_sound() -> void:
	var audio_stream = load("res://Assets/Sounds/dash.wav")
	if not audio_stream:
		return
	var sound = AudioStreamPlayer.new()
	sound.stream = audio_stream
	sound.bus = &"Master"
	sound.volume_db = -8.0
	sound.pitch_scale = randf_range(1.6, 1.7)
	sound.process_mode = Node.PROCESS_MODE_ALWAYS
	
	get_tree().root.add_child(sound)
	sound.play()
	
	var tw = sound.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(sound, "pitch_scale", randf_range(1.3, 1.4), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	sound.finished.connect(sound.queue_free)

func _process(delta: float) -> void:
	if spinning_edges:
		wave_phase += wave_speed * delta
		if wave_phase > TAU:
			wave_phase -= TAU
		var hw = maxf(size.x, custom_minimum_size.x) * 0.5
		var hh = maxf(size.y, custom_minimum_size.y) * 0.5
		if is_instance_valid(polygon):
			polygon.polygon = _generate_wavy_rect(hw, hh, corner_radius, wave_amplitude, wave_length, wave_phase)
			if is_instance_valid(shadow):
				var global_node = get_node_or_null("/root/Global")
				if is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme():
					var shadow_offset = Vector2(2, 2)
					var obj_in_shadow = PackedVector2Array()
					for pt in polygon.polygon:
						obj_in_shadow.append(pt - shadow_offset)
					var bands = Geometry2D.clip_polygons(polygon.polygon, obj_in_shadow)
					if bands.is_empty():
						shadow.polygon = polygon.polygon
					else:
						shadow.polygon = bands[0]
				else:
					shadow.polygon = polygon.polygon

func animate_state(target_offset: Vector2, target_scale: Vector2 = Vector2.ONE, target_modulate: Color = Color.WHITE) -> void:
	if tween and tween.is_running():
		tween.kill()
		
	tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "offset_transform_position", target_offset, anim_duration)
	tween.tween_property(self, "scale", target_scale, anim_duration)
	if is_instance_valid(polygon):
		tween.tween_property(polygon, "modulate", target_modulate, anim_duration)

func _on_resized() -> void:
	_update_polygon_size()

func _update_shadow_shape() -> void:
	if not is_instance_valid(shadow) or not is_instance_valid(polygon):
		return
	var global_node = get_node_or_null("/root/Global")
	var is_hatch = is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme()

	var shadow_offset = Vector2(2, 2)
	shadow.position = polygon.position + shadow_offset
	if is_hatch:
		shadow.material = _get_or_create_hatch_mat()
		shadow.color = Color.BLACK
		shadow.modulate.a = 1.0
		var obj_in_shadow = PackedVector2Array()
		for pt in polygon.polygon:
			obj_in_shadow.append(pt - shadow_offset)
		var bands = Geometry2D.clip_polygons(polygon.polygon, obj_in_shadow)
		if bands.is_empty():
			shadow.polygon = polygon.polygon
		else:
			shadow.polygon = bands[0]
	else:
		shadow.material = null
		shadow.color = Color.BLACK
		shadow.modulate.a = 0.35
		shadow.polygon = polygon.polygon

func _update_polygon_size() -> void:
	if has_node("Polygon") and is_instance_valid(polygon):
		var hw = maxf(size.x, custom_minimum_size.x) * 0.5
		var hh = maxf(size.y, custom_minimum_size.y) * 0.5
		pivot_offset = Vector2(hw, hh)
		polygon.position = Vector2(hw, hh)
		if spinning_edges:
			polygon.polygon = _generate_wavy_rect(hw, hh, corner_radius, wave_amplitude, wave_length, wave_phase)
		else:
			polygon.polygon = _generate_rounded_rect(hw, hh, corner_radius, corner_segments)
		if shadow and is_instance_valid(shadow):
			_update_shadow_shape()
