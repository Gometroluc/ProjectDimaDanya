class_name UIButton
extends Button

signal action_triggered

var shift_offset: Vector2 = Vector2(4, 0)
var anim_duration: float = 0.14

var is_active_focus: bool = false
var tween: Tween

@export var polygon_color_key: String = "bg"
@export var font_color_key: String = "text"
@export var corner_radius: float = 4.0
@export var corner_segments: int = 4
@export var enable_slide: bool = false
@export var spinning_edges: bool = false:
	set(val):
		spinning_edges = val
		if is_inside_tree():
			set_process(spinning_edges)
@export var wave_amplitude: float = 1.4
@export var wave_length: float = 7.5
@export var wave_speed: float = 3.5

var wave_phase: float = 0.0

var _shadow_layer: Control = null
var _bg_layer: Control = null
var _bg_modulate: Color = Color.WHITE
var _cached_points: PackedVector2Array = PackedVector2Array()
var _cached_indices: PackedInt32Array = PackedInt32Array()
var _hatch_mat: ShaderMaterial = null

func _ready() -> void:
	text = text.to_lower()
	flat = true

	var empty_box := StyleBoxEmpty.new()
	add_theme_stylebox_override("normal", empty_box)
	add_theme_stylebox_override("hover", empty_box)
	add_theme_stylebox_override("pressed", empty_box)
	add_theme_stylebox_override("focus", empty_box)
	add_theme_stylebox_override("disabled", empty_box)

	var legacy_poly := get_node_or_null("Polygon")
	if is_instance_valid(legacy_poly):
		legacy_poly.visible = false

	_setup_draw_layers()

	resized.connect(_on_resized)
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)

	_rebuild_geometry()
	set_process(spinning_edges)

	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if global_node.has_signal("theme_color_changed"):
			global_node.theme_color_changed.connect(_on_theme_color_changed)
		if global_node.has_signal("hatch_theme_changed"):
			global_node.hatch_theme_changed.connect(func(_h):
				_refresh_layer_materials()
				_redraw_layers()
			)
		if global_node.has_signal("style_changed"):
			global_node.style_changed.connect(_update_style)
		if "current_style" in global_node:
			_update_style(global_node.current_style)
		if "current_theme_colors" in global_node and not global_node.current_theme_colors.is_empty():
			_update_theme_colors(global_node.current_theme_colors)
	else:
		_refresh_layer_materials()
		_redraw_layers()

func _setup_draw_layers() -> void:
	_shadow_layer = Control.new()
	_shadow_layer.name = "_ShadowLayer"
	_shadow_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shadow_layer.show_behind_parent = true
	_shadow_layer.position = Vector2(2, 2)
	add_child(_shadow_layer)
	_shadow_layer.draw.connect(_on_draw_shadow)

	_bg_layer = Control.new()
	_bg_layer.name = "_BgLayer"
	_bg_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_layer.show_behind_parent = true
	_bg_layer.position = Vector2.ZERO
	add_child(_bg_layer)
	_bg_layer.draw.connect(_on_draw_bg)

func _get_or_create_hatch_mat() -> ShaderMaterial:
	if _hatch_mat == null:
		_hatch_mat = ShaderMaterial.new()
		_hatch_mat.shader = preload("res://Shaders/hatch_pattern.gdshader")
		_hatch_mat.set_shader_parameter("stripe_interval", 2)
		_hatch_mat.set_shader_parameter("transparent_bg", true)
	_hatch_mat.set_shader_parameter("direction", 2)
	return _hatch_mat

func _is_paper_mode() -> bool:
	var global_node = get_node_or_null("/root/Global")
	return is_instance_valid(global_node) and "current_style" in global_node and global_node.current_style == "paper"

func _is_hatch_mode() -> bool:
	var global_node = get_node_or_null("/root/Global")
	return is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme()

func _get_computed_surface_color() -> Color:
	var global_node = get_node_or_null("/root/Global")
	if not is_instance_valid(global_node) or global_node.current_theme_colors.is_empty():
		return Color(0.15, 0.15, 0.14, 1.0)
	var colors: Dictionary = global_node.current_theme_colors
	var base: Color = colors.get(polygon_color_key, Color(0.15, 0.15, 0.14, 1.0))
	if is_active_focus:
		if _is_paper_mode():
			base = base.darkened(0.15)
		else:
			var caret: Color = colors.get("caret", Color.WHITE)
			base = base.lerp(caret, 0.14)
	return base

func _refresh_layer_materials() -> void:
	if is_instance_valid(_bg_layer):
		if _is_paper_mode():
			_bg_layer.material = preload("res://Assets/Textures/Paper/mat_paper_portal.tres")
		else:
			_bg_layer.material = null
	if is_instance_valid(_shadow_layer):
		if _is_hatch_mode():
			_shadow_layer.material = _get_or_create_hatch_mat()
		else:
			_shadow_layer.material = null

func _refresh_visual_colors() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and not global_node.current_theme_colors.is_empty():
		if global_node.current_theme_colors.has(font_color_key):
			_set_font_color(global_node.current_theme_colors[font_color_key])
	_redraw_layers()

func _update_style(style: String) -> void:
	if style == "paper":
		material = preload("res://Assets/Textures/Paper/mat_paper_text.tres")
		add_theme_font_override("font", preload("res://Fonts/FirstTimeWriting.ttf"))
		add_theme_font_size_override("font_size", 9)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	else:
		material = null
		add_theme_font_override("font", preload("res://Fonts/Desert 6.ttf"))
		add_theme_font_size_override("font_size", 16)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		remove_theme_color_override("font_shadow_color")
		remove_theme_constant_override("shadow_offset_x")
		remove_theme_constant_override("shadow_offset_y")
		remove_theme_constant_override("outline_size")
		remove_theme_color_override("font_outline_color")
	_refresh_layer_materials()
	_refresh_visual_colors()

var _theme_dirty: bool = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _theme_dirty and is_visible_in_tree():
		_theme_dirty = false
		_refresh_visual_colors()

func _on_theme_color_changed(color_key: String, _color: Color) -> void:
	if color_key == polygon_color_key or color_key == font_color_key or color_key == "caret" or color_key == "main":
		if not is_visible_in_tree():
			_theme_dirty = true
			return
		_refresh_visual_colors()

func _update_theme_colors(_colors: Dictionary) -> void:
	_refresh_layer_materials()
	_refresh_visual_colors()

func _set_font_color(color: Color) -> void:
	var global_node = get_node_or_null("/root/Global")
	var surf_col := _get_computed_surface_color()
	var normal_col := color
	var surf_lum := surf_col.get_luminance()
	var text_lum := normal_col.get_luminance()
	var contrast_ratio := (maxf(surf_lum, text_lum) + 0.05) / (minf(surf_lum, text_lum) + 0.05)
	if contrast_ratio < 2.8:
		normal_col = Color(0.1, 0.1, 0.12, 1.0) if surf_lum > 0.45 else Color(0.95, 0.95, 0.96, 1.0)

	var hover_col := normal_col
	var press_col := normal_col
	if is_instance_valid(global_node) and not global_node.current_theme_colors.is_empty():
		if _is_paper_mode():
			hover_col = Color(0.85, 0.22, 0.18, 1.0)
			press_col = Color(0.65, 0.15, 0.12, 1.0)
		else:
			hover_col = global_node.current_theme_colors.get("caret", normal_col)
			press_col = global_node.current_theme_colors.get("main", hover_col)

	add_theme_color_override("font_color", hover_col if is_active_focus else normal_col)
	add_theme_color_override("font_hover_color", hover_col)
	add_theme_color_override("font_focus_color", hover_col)
	add_theme_color_override("font_pressed_color", press_col)

func _build_rounded_ring(center: Vector2, hw: float, hh: float, r: float, segs: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	r = clampf(r, 0.0, minf(hw, hh))
	if r <= 0.5:
		return PackedVector2Array([
			center + Vector2(-hw, -hh),
			center + Vector2(hw, -hh),
			center + Vector2(hw, hh),
			center + Vector2(-hw, hh)
		])
	var corners := [
		{"c": Vector2(hw - r, -hh + r), "a0": -PI * 0.5, "a1": 0.0},
		{"c": Vector2(hw - r, hh - r), "a0": 0.0, "a1": PI * 0.5},
		{"c": Vector2(-hw + r, hh - r), "a0": PI * 0.5, "a1": PI},
		{"c": Vector2(-hw + r, -hh + r), "a0": PI, "a1": PI * 1.5}
	]
	for corner in corners:
		for i in range(segs + 1):
			var a: float = lerpf(corner.a0, corner.a1, float(i) / float(segs))
			pts.append(center + corner.c + Vector2(cos(a), sin(a)) * r)
	return pts

func _build_wavy_ring(center: Vector2, hw: float, hh: float, r: float, amp: float, wave_len: float, phase: float) -> PackedVector2Array:
	r = clampf(r, 0.0, minf(hw, hh))
	var safe_amp: float = clampf(amp, 0.0, minf(hw, hh) * 0.35)
	var straight_w: float = maxf(0.0, 2.0 * (hw - r))
	var straight_h: float = maxf(0.0, 2.0 * (hh - r))
	var corner_arc: float = 0.5 * PI * r
	var perimeter: float = 2.0 * straight_w + 2.0 * straight_h + 4.0 * corner_arc
	if perimeter <= 0.001:
		return _build_rounded_ring(center, hw, hh, 0.0, 1)

	var safe_wave_len: float = maxf(wave_len, 4.0)
	var num_waves: int = maxi(4, roundi(perimeter / safe_wave_len))
	var total_samples: int = num_waves * 6
	var pts := PackedVector2Array()
	pts.resize(total_samples)

	# Keep wave displacement within corner curvature so corners stay smooth and never self-intersect
	var corner_amp_scale: float = clampf(r / maxf(safe_amp * 2.5, 0.001), 0.35, 1.0)

	for i in range(total_samples):
		var t: float = float(i) / float(total_samples)
		var s: float = t * perimeter
		var wave_val: float = safe_amp * sin(t * float(num_waves) * TAU + phase)
		var p := Vector2.ZERO
		var n := Vector2.ZERO
		if s < straight_w:
			p = Vector2(-hw + r + s, -hh)
			n = Vector2(0.0, -1.0)
		elif s < straight_w + corner_arc:
			var cs: float = s - straight_w
			var ang: float = -PI * 0.5 + (cs / corner_arc) * (PI * 0.5)
			n = Vector2(cos(ang), sin(ang))
			p = Vector2(hw - r, -hh + r) + n * r
			wave_val *= corner_amp_scale
		elif s < straight_w + corner_arc + straight_h:
			var ss: float = s - (straight_w + corner_arc)
			p = Vector2(hw, -hh + r + ss)
			n = Vector2(1.0, 0.0)
		elif s < straight_w + 2.0 * corner_arc + straight_h:
			var cs: float = s - (straight_w + corner_arc + straight_h)
			var ang: float = (cs / corner_arc) * (PI * 0.5)
			n = Vector2(cos(ang), sin(ang))
			p = Vector2(hw - r, hh - r) + n * r
			wave_val *= corner_amp_scale
		elif s < 2.0 * straight_w + 2.0 * corner_arc + straight_h:
			var ss: float = s - (straight_w + 2.0 * corner_arc + straight_h)
			p = Vector2(hw - r - ss, hh)
			n = Vector2(0.0, 1.0)
		elif s < 2.0 * straight_w + 3.0 * corner_arc + straight_h:
			var cs: float = s - (2.0 * straight_w + 2.0 * corner_arc + straight_h)
			var ang: float = PI * 0.5 + (cs / corner_arc) * (PI * 0.5)
			n = Vector2(cos(ang), sin(ang))
			p = Vector2(-hw + r, hh - r) + n * r
			wave_val *= corner_amp_scale
		elif s < 2.0 * straight_w + 3.0 * corner_arc + 2.0 * straight_h:
			var ss: float = s - (2.0 * straight_w + 3.0 * corner_arc + straight_h)
			p = Vector2(-hw, hh - r - ss)
			n = Vector2(-1.0, 0.0)
		else:
			var cs: float = s - (2.0 * straight_w + 3.0 * corner_arc + 2.0 * straight_h)
			var ang: float = PI + (cs / corner_arc) * (PI * 0.5)
			n = Vector2(cos(ang), sin(ang))
			p = Vector2(-hw + r, -hh + r) + n * r
			wave_val *= corner_amp_scale
		pts[i] = center + p + n * wave_val
	return pts

func _draw_triangulated_poly(canvas_item: RID, pts: PackedVector2Array, indices: PackedInt32Array, col: Color) -> void:
	if pts.size() < 3 or indices.size() < 3:
		return
	var colors := PackedColorArray()
	colors.resize(pts.size())
	colors.fill(col)
	RenderingServer.canvas_item_add_triangle_array(canvas_item, indices, pts, colors)

func _on_draw_shadow() -> void:
	var shadow_col := Color.BLACK if _is_hatch_mode() else Color(0.0, 0.0, 0.0, 0.35)
	_draw_triangulated_poly(_shadow_layer.get_canvas_item(), _cached_points, _cached_indices, shadow_col)

func _on_draw_bg() -> void:
	var fill_col := _get_computed_surface_color() * _bg_modulate
	_draw_triangulated_poly(_bg_layer.get_canvas_item(), _cached_points, _cached_indices, fill_col)
	
func _redraw_layers() -> void:
	if is_instance_valid(_shadow_layer):
		_shadow_layer.queue_redraw()
	if is_instance_valid(_bg_layer):
		_bg_layer.queue_redraw()

func _rebuild_geometry() -> void:
	var hw: float = floorf(maxf(size.x, custom_minimum_size.x) * 0.5)
	var hh: float = floorf(maxf(size.y, custom_minimum_size.y) * 0.5)
	var center := Vector2(hw, hh)
	pivot_offset = center

	var new_pts: PackedVector2Array
	if spinning_edges:
		new_pts = _build_wavy_ring(center, hw, hh, corner_radius, wave_amplitude, wave_length, wave_phase)
	else:
		new_pts = _build_rounded_ring(center, hw, hh, corner_radius, corner_segments)

	var new_indices := Geometry2D.triangulate_polygon(new_pts)
	if new_indices.is_empty() and spinning_edges:
		new_pts = _build_wavy_ring(center, hw, hh, corner_radius, wave_amplitude * 0.5, wave_length, wave_phase)
		new_indices = Geometry2D.triangulate_polygon(new_pts)

	if not new_indices.is_empty():
		_cached_points = new_pts
		_cached_indices = new_indices
	_redraw_layers()

func _process(delta: float) -> void:
	if spinning_edges and is_visible_in_tree():
		wave_phase = fmod(wave_phase + wave_speed * delta, TAU)
		_rebuild_geometry()
	set_process(spinning_edges)

func _on_resized() -> void:
	_rebuild_geometry()
	set_process(spinning_edges)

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
	var off := shift_offset if enable_slide else Vector2.ZERO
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
		
	Haptics.play("tick")
	play_press_sound()
	var off := shift_offset if enable_slide else Vector2.ZERO
	animate_state(off, Vector2(0.95, 0.95), Color(0.92, 0.92, 0.92, 1.0))
	action_triggered.emit()

func _on_button_up() -> void:
	var has_foc := has_focus()
	is_active_focus = has_foc
	_refresh_visual_colors()
	var off := (shift_offset if enable_slide else Vector2.ZERO) if has_foc else Vector2.ZERO
	var mod_c := Color(1.08, 1.08, 1.08, 1.0) if has_foc else Color.WHITE
	animate_state(off, Vector2.ONE, mod_c)

func _set_bg_modulate(val: Color) -> void:
	_bg_modulate = val
	if is_instance_valid(_bg_layer):
		_bg_layer.queue_redraw()

func animate_state(target_offset: Vector2, target_scale: Vector2 = Vector2.ONE, target_modulate: Color = Color.WHITE) -> void:
	if tween and tween.is_running():
		tween.kill()

	tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if "offset_transform_position" in self:
		tween.tween_property(self, "offset_transform_position", target_offset, anim_duration)
	tween.tween_property(self, "scale", target_scale, anim_duration)
	tween.tween_method(_set_bg_modulate, _bg_modulate, target_modulate, anim_duration)

func play_select_sound() -> void:
	var audio_stream = load("res://Assets/Sounds/dash.wav")
	if not audio_stream:
		return
	var sound := AudioStreamPlayer.new()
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

	var tw := sound.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(sound, "volume_db", -36.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	sound.finished.connect(sound.queue_free)

func play_press_sound() -> void:
	var audio_stream = load("res://Assets/Sounds/dash.wav")
	if not audio_stream:
		return
	var sound := AudioStreamPlayer.new()
	sound.stream = audio_stream
	sound.bus = &"Master"
	sound.volume_db = -8.0
	sound.pitch_scale = randf_range(1.6, 1.7)
	sound.process_mode = Node.PROCESS_MODE_ALWAYS

	get_tree().root.add_child(sound)
	sound.play()

	var tw := sound.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(sound, "pitch_scale", randf_range(1.3, 1.4), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	sound.finished.connect(sound.queue_free)
