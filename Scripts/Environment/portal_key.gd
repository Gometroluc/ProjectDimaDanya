@tool
extends Area2D

@export var target_portal: NodePath
@export var theme_color_key: String = "error":
	set(val):
		theme_color_key = val
		_sync_color()
		queue_redraw()
@export var radius: float = 6.5:
	set(val):
		radius = maxf(val, 2.0)
		_rebuild_shape()
		queue_redraw()
@export var spin_speed: float = 0.9
@export var bob_speed: float = 2.4
@export var bob_height: float = 1.4

@onready var shadow_generator: Node = get_node_or_null("ShadowGenerator")

var _canvas_layer: CanvasLayer = null
var _visual_root: Node2D = null
var _poly: Polygon2D = null

var _portal: Node = null
var _player_ref: Node2D = null
var _base_position: Vector2
var _time: float = 0.0
var _spin_dir: float = 1.0
var _shape_variant: int = 0
var _is_collected: bool = false
var _is_collecting: bool = false
var _pickup_spin_boost: float = 0.0
var _active_tween: Tween = null

var _col: Color = Color("#f92672")
var _hatch_mat: ShaderMaterial = null

func _ready() -> void:
	_base_position = position
	_sync_color()

	if Engine.is_editor_hint():
		_hide_scene_polygons_in_editor()
		queue_redraw()
		return

	_spin_dir = 1.0 if randf() > 0.5 else -1.0
	_shape_variant = randi() % 10
	add_to_group("portal_key")
	body_entered.connect(_on_body_entered)

	_setup_runtime_visuals()
	_rebuild_shape()

	if is_instance_valid(_visual_root):
		_visual_root.global_position = global_position

	if is_instance_valid(_poly):
		_poly.visible = true
		if is_instance_valid(shadow_generator) and shadow_generator.has_method("set_poly"):
			shadow_generator.set_poly(_poly)

	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if global_node.has_signal("theme_color_changed"):
			global_node.theme_color_changed.connect(_on_theme_color_changed)
		if global_node.has_signal("hatch_theme_changed"):
			global_node.hatch_theme_changed.connect(_on_hatch_theme_changed)
		if global_node.has_signal("style_changed"):
			global_node.style_changed.connect(_update_style)
		if "current_style" in global_node:
			_update_style(global_node.current_style)
		else:
			_update_style("default")

	_sync_color()
	call_deferred("_link_portal")

func _hide_scene_polygons_in_editor() -> void:
	for path in ["KeyCanvas/Visuals/Polygon", "PadCanvas/Visuals/Polygon", "PadCanvas/Visuals/ArrowPolygon"]:
		var node = get_node_or_null(path)
		if is_instance_valid(node) and node is CanvasItem:
			node.visible = false

func _sync_color() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if "current_style" in global_node and global_node.current_style == "paper":
			_col = Color(0.85, 0.22, 0.18, 1.0)
		elif "current_theme_colors" in global_node and global_node.current_theme_colors.has(theme_color_key):
			_col = global_node.current_theme_colors[theme_color_key]
		elif "BASE_REFERENCE_COLORS" in global_node and global_node.BASE_REFERENCE_COLORS.has(theme_color_key):
			_col = global_node.BASE_REFERENCE_COLORS[theme_color_key]

	if is_instance_valid(_poly):
		_poly.color = _col

func _setup_runtime_visuals() -> void:
	if has_node("PadCanvas/Visuals/Polygon"):
		_canvas_layer = $PadCanvas
		_visual_root = $PadCanvas/Visuals
		_poly = $PadCanvas/Visuals/Polygon
		var extra_arrow = get_node_or_null("PadCanvas/Visuals/ArrowPolygon")
		if is_instance_valid(extra_arrow) and extra_arrow is CanvasItem:
			extra_arrow.visible = false
	elif has_node("KeyCanvas/Visuals/Polygon"):
		_canvas_layer = $KeyCanvas
		_visual_root = $KeyCanvas/Visuals
		_poly = $KeyCanvas/Visuals/Polygon
	else:
		_canvas_layer = CanvasLayer.new()
		_canvas_layer.name = "KeyCanvas"
		add_child(_canvas_layer)

		_visual_root = Node2D.new()
		_visual_root.name = "Visuals"
		_canvas_layer.add_child(_visual_root)

		_poly = Polygon2D.new()
		_poly.name = "Polygon"
		_visual_root.add_child(_poly)

	if is_instance_valid(_canvas_layer):
		_canvas_layer.follow_viewport_enabled = true
		_canvas_layer.layer = 130

func _link_portal() -> void:
	if not target_portal.is_empty():
		_portal = get_node_or_null(target_portal)
	if not is_instance_valid(_portal) and get_tree():
		_portal = get_tree().get_first_node_in_group("portal")
	if is_instance_valid(_portal) and _portal.has_method("register_key"):
		_portal.register_key()

func _rebuild_shape() -> void:
	if Engine.is_editor_hint() or not is_instance_valid(_poly):
		return

	var scale_ratio = radius / 11.2
	var pts = PackedVector2Array()
	match _shape_variant:
		0:
			var n = 3
			for i in range(36):
				var a = i * TAU / 36.0
				var r = (11.0 + 1.5 * cos(n * a)) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		1:
			var n = 4
			for i in range(40):
				var a = i * TAU / 40.0
				var r = (11.2 + 1.4 * cos(n * a)) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		2:
			var n = 5
			for i in range(40):
				var a = i * TAU / 40.0
				var r = (11.3 + 1.3 * cos(n * a)) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		3:
			var n = 6
			for i in range(48):
				var a = i * TAU / 48.0
				var r = (11.4 + 1.2 * cos(n * a)) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		4:
			for i in range(40):
				var a = i * TAU / 40.0
				var r = (11.2 + 1.5 * cos(4.0 * a) - 0.25 * cos(8.0 * a)) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		5:
			for i in range(36):
				var a = i * TAU / 36.0
				var r = (11.0 + 1.6 * cos(3.0 * a) - 0.25 * cos(6.0 * a)) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		6:
			for i in range(40):
				var a = i * TAU / 40.0
				var r = (11.2 + 1.4 * sin(4.0 * a + 0.3 * sin(2.0 * a))) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		7:
			for i in range(40):
				var a = i * TAU / 40.0
				var r = (11.3 + 1.2 * sin(5.0 * a + 0.25 * cos(a))) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		8:
			for i in range(40):
				var a = i * TAU / 40.0
				var r = (11.3 + 1.3 * cos(4.0 * a) + 0.4 * cos(2.0 * a)) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		9:
			for i in range(36):
				var a = i * TAU / 36.0
				var r = (11.1 + 1.4 * cos(3.0 * a) + 0.35 * sin(a)) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))

	if not pts.is_empty():
		_poly.polygon = pts
	_poly.color = _col

func _get_or_create_hatch_mat() -> ShaderMaterial:
	if _hatch_mat == null:
		_hatch_mat = ShaderMaterial.new()
		_hatch_mat.shader = preload("res://Shaders/hatch_pattern.gdshader")
		_hatch_mat.set_shader_parameter("direction", 3)
		_hatch_mat.set_shader_parameter("stripe_interval", 2)
		_hatch_mat.set_shader_parameter("transparent_bg", true)
	return _hatch_mat

func _on_hatch_theme_changed(_is_hatch: bool) -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_style" in global_node:
		_update_style(global_node.current_style)

func _update_style(style: String) -> void:
	var global_node = get_node_or_null("/root/Global")
	var is_hatch = is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme()
	if is_instance_valid(_poly):
		if style == "paper":
			_poly.material = preload("res://Assets/Textures/Paper/mat_paper_pads.tres")
		elif is_hatch:
			_poly.material = _get_or_create_hatch_mat()
		else:
			_poly.material = null
	_sync_color()
	if Engine.is_editor_hint():
		queue_redraw()

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	draw_circle(Vector2.ZERO, radius, _col)

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		return

	_time += delta

	if _is_collected or _is_collecting:
		if not is_instance_valid(_player_ref) and get_tree():
			var found = get_tree().get_first_node_in_group("player")
			if found is Node2D:
				_player_ref = found
		if is_instance_valid(_player_ref) and (("dead" in _player_ref and _player_ref.dead) or ("is_dead" in _player_ref and _player_ref.is_dead)):
			respawn_key()
			return

	if _is_collected:
		return

	var current_spin = (spin_speed + _pickup_spin_boost) * _spin_dir
	if is_instance_valid(_poly):
		_poly.rotation += current_spin * delta

	if not _is_collecting:
		position = _base_position + Vector2(0.0, sin(_time * bob_speed) * bob_height)

	if is_instance_valid(_visual_root):
		_visual_root.global_position = global_position

func _on_body_entered(body: Node2D) -> void:
	if _is_collected or _is_collecting:
		return
	if "dead" in body and body.dead:
		return
	if body.is_in_group("player") or body.name.begins_with("Player") or body is CharacterBody2D:
		_player_ref = body
		collect()

func collect() -> void:
	if _is_collected or _is_collecting:
		return
	_is_collecting = true
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)

	_play_pickup_sound()

	if is_instance_valid(_portal) and _portal.has_method("collect_key"):
		_portal.collect_key()

	if is_instance_valid(_active_tween):
		_active_tween.kill()

	_pickup_spin_boost = 16.0
	_active_tween = create_tween()

	_active_tween.set_parallel(true)
	_active_tween.tween_property(self, "position", position + Vector2(0.0, -5.0), 0.12)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if is_instance_valid(_poly):
		_active_tween.tween_property(_poly, "scale", Vector2(1.38, 1.38), 0.12)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_active_tween.chain().set_parallel(true)
	_active_tween.tween_property(self, "_pickup_spin_boost", 34.0, 0.24)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if is_instance_valid(_poly):
		_active_tween.tween_property(_poly, "scale", Vector2.ZERO, 0.24)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)

	_active_tween.chain().tween_callback(func():
		_is_collecting = false
		_is_collected = true
		_pickup_spin_boost = 0.0
		if is_instance_valid(_poly):
			_poly.visible = false
		_set_shadow_visible(false)
	)

func respawn_key() -> void:
	if is_instance_valid(_active_tween):
		_active_tween.kill()

	_is_collected = false
	_is_collecting = false
	_pickup_spin_boost = 0.0
	position = _base_position

	if is_instance_valid(_visual_root):
		_visual_root.global_position = global_position

	if is_instance_valid(_portal) and _portal.has_method("relock_portal"):
		_portal.relock_portal()

	_set_shadow_visible(true)

	if is_instance_valid(_poly):
		_poly.visible = true
		_poly.scale = Vector2.ZERO
		_active_tween = create_tween()
		_active_tween.tween_property(_poly, "scale", Vector2.ONE, 0.28)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	set_deferred("monitoring", true)
	set_deferred("monitorable", true)

func _set_shadow_visible(vis: bool) -> void:
	if not is_instance_valid(shadow_generator):
		return
	if "visible" in shadow_generator:
		shadow_generator.visible = vis
	for prop in shadow_generator.get_property_list():
		if prop["type"] == TYPE_OBJECT:
			var val = shadow_generator.get(prop["name"])
			if val is CanvasLayer or val is CanvasItem:
				val.visible = vis
	for child in shadow_generator.get_children():
		if child is CanvasLayer or child is CanvasItem:
			child.visible = vis

func _play_pickup_sound() -> void:
	var audio_stream = load("res://Assets/Sounds/dash.wav")
	if audio_stream:
		var sound = AudioStreamPlayer.new()
		sound.stream = audio_stream
		sound.bus = &"Master"
		sound.volume_db = -3.0
		sound.pitch_scale = 1.45
		sound.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child(sound)
		sound.play()

		var tw = sound.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(sound, "pitch_scale", 2.35, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		sound.finished.connect(sound.queue_free)

func _on_theme_color_changed(key: String, color: Color) -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_style" in global_node and global_node.current_style == "paper":
		return
	if key == theme_color_key:
		_col = color
		if is_instance_valid(_poly):
			_poly.color = color
		if Engine.is_editor_hint():
			queue_redraw()
