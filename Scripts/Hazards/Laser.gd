@tool
extends Node2D

@export var point_a: Vector2 = Vector2.ZERO:
	set(val):
		point_a = val
		_sync_nodes()
		_update_geometry()

@export var point_b: Vector2 = Vector2(80, 0):
	set(val):
		point_b = val
		_sync_nodes()
		_update_geometry()

@export var beam_width: float = 1.0:
	set(val):
		beam_width = val
		_update_geometry()

@export var max_vibration_amplitude: float = 4.5
@export var vibration_duration: float = 0.4
@export var vibration_frequency: float = 55.0

@onready var marker_a: Marker2D = get_node_or_null("PointA")
@onready var marker_b: Marker2D = get_node_or_null("PointB")
@onready var area: Area2D = get_node_or_null("Area2D")
@onready var collision_shape: CollisionShape2D = get_node_or_null("Area2D/CollisionShape2D")
@onready var shadow_group: CanvasGroup = get_node_or_null("LaserCanvas/Visuals/ShadowGroup")
@onready var beam_shadow: Line2D = get_node_or_null("LaserCanvas/Visuals/ShadowGroup/BeamShadow") if (has_node("LaserCanvas/Visuals/ShadowGroup/BeamShadow")) else get_node_or_null("LaserCanvas/Visuals/BeamShadow")
@onready var emitter_a_shadow: Polygon2D = get_node_or_null("LaserCanvas/Visuals/ShadowGroup/EmitterAShadow")
@onready var emitter_b_shadow: Polygon2D = get_node_or_null("LaserCanvas/Visuals/ShadowGroup/EmitterBShadow")
@onready var beam_outer: Line2D = get_node_or_null("LaserCanvas/Visuals/BeamOuter")
@onready var beam_core: Line2D = get_node_or_null("LaserCanvas/Visuals/BeamCore")
@onready var emitter_a: Node2D = get_node_or_null("LaserCanvas/Visuals/EmitterA")
@onready var emitter_b: Node2D = get_node_or_null("LaserCanvas/Visuals/EmitterB")

var time: float = 0.0
var is_vibrating: bool = false
var vibration_timer: float = 0.0
var vibration_amplitude: float = 0.0
var tracked_player: CharacterBody2D = null
var prev_player_pos: Vector2 = Vector2.ZERO
var has_prev_player_pos: bool = false
var last_trigger_time: float = -10.0

var hatch_mat_beam: ShaderMaterial = null
var hatch_mat_base: ShaderMaterial = null
var hatch_mat_shadow: ShaderMaterial = null

func _create_circle_polygon(radius: float, point_count: int = 12) -> PackedVector2Array:
	var pts = PackedVector2Array()
	for i in range(point_count):
		var angle = (float(i) / float(point_count)) * TAU
		pts.append(Vector2(cos(angle) * radius, sin(angle) * radius))
	return pts

func _update_emitter_shapes() -> void:
	var base_poly = _create_circle_polygon(1.8)
	var core_poly = _create_circle_polygon(0.9)
	var shadow_poly = _create_circle_polygon(1.8)
	for emitter in [emitter_a, emitter_b]:
		if is_instance_valid(emitter):
			var base = emitter.get_node_or_null("Base") as Polygon2D
			var core = emitter.get_node_or_null("Core") as Polygon2D
			if is_instance_valid(base):
				base.polygon = base_poly
			if is_instance_valid(core):
				core.polygon = core_poly
			var old_s = emitter.get_node_or_null("Shadow")
			if is_instance_valid(old_s):
				old_s.visible = false
	if is_instance_valid(emitter_a_shadow):
		emitter_a_shadow.polygon = shadow_poly
	if is_instance_valid(emitter_b_shadow):
		emitter_b_shadow.polygon = shadow_poly

func _ready() -> void:
	add_to_group("hazard")
	add_to_group("laser")
	_sync_nodes()
	_update_emitter_shapes()
	_update_geometry()
	
	if not Engine.is_editor_hint():
		if is_instance_valid(area):
			area.body_entered.connect(_on_body_entered)
			
		var global_node = get_node_or_null("/root/Global")
		if is_instance_valid(global_node):
			if global_node.has_signal("theme_color_changed"):
				global_node.theme_color_changed.connect(_on_theme_color_changed)
			if global_node.has_signal("style_changed"):
				global_node.style_changed.connect(_update_style)
			if global_node.has_signal("hatch_theme_changed"):
				global_node.hatch_theme_changed.connect(_on_hatch_theme_changed)
			if "current_style" in global_node:
				_update_style(global_node.current_style)
			if "current_theme_colors" in global_node and not global_node.current_theme_colors.is_empty():
				_update_theme_colors(global_node.current_theme_colors)

func _sync_nodes() -> void:
	if not is_instance_valid(marker_a):
		marker_a = get_node_or_null("PointA")
	if not is_instance_valid(marker_b):
		marker_b = get_node_or_null("PointB")
	if is_instance_valid(marker_a) and marker_a.position != point_a:
		marker_a.position = point_a
	if is_instance_valid(marker_b) and marker_b.position != point_b:
		marker_b.position = point_b

	var visuals = get_node_or_null("LaserCanvas/Visuals")
	if is_instance_valid(visuals):
		if not is_instance_valid(shadow_group):
			shadow_group = visuals.get_node_or_null("ShadowGroup")
			if not is_instance_valid(shadow_group):
				shadow_group = CanvasGroup.new()
				shadow_group.name = "ShadowGroup"
				visuals.add_child(shadow_group)
				visuals.move_child(shadow_group, 0)
		if not is_instance_valid(beam_shadow):
			beam_shadow = shadow_group.get_node_or_null("BeamShadow")
			if not is_instance_valid(beam_shadow):
				var old_bs = visuals.get_node_or_null("BeamShadow")
				if is_instance_valid(old_bs):
					old_bs.get_parent().remove_child(old_bs)
					shadow_group.add_child(old_bs)
					beam_shadow = old_bs
				else:
					beam_shadow = Line2D.new()
					beam_shadow.name = "BeamShadow"
					beam_shadow.begin_cap_mode = Line2D.LINE_CAP_ROUND
					beam_shadow.end_cap_mode = Line2D.LINE_CAP_ROUND
					shadow_group.add_child(beam_shadow)
		if not is_instance_valid(emitter_a_shadow):
			emitter_a_shadow = shadow_group.get_node_or_null("EmitterAShadow")
			if not is_instance_valid(emitter_a_shadow):
				emitter_a_shadow = Polygon2D.new()
				emitter_a_shadow.name = "EmitterAShadow"
				emitter_a_shadow.color = Color.BLACK
				shadow_group.add_child(emitter_a_shadow)
		if not is_instance_valid(emitter_b_shadow):
			emitter_b_shadow = shadow_group.get_node_or_null("EmitterBShadow")
			if not is_instance_valid(emitter_b_shadow):
				emitter_b_shadow = Polygon2D.new()
				emitter_b_shadow.name = "EmitterBShadow"
				emitter_b_shadow.color = Color.BLACK
				shadow_group.add_child(emitter_b_shadow)

func _update_geometry() -> void:
	if not is_inside_tree():
		return
	if not is_instance_valid(emitter_a):
		emitter_a = get_node_or_null("LaserCanvas/Visuals/EmitterA")
	if not is_instance_valid(emitter_b):
		emitter_b = get_node_or_null("LaserCanvas/Visuals/EmitterB")
	if not is_instance_valid(collision_shape):
		collision_shape = get_node_or_null("Area2D/CollisionShape2D")
		
	if is_instance_valid(emitter_a):
		emitter_a.position = point_a
	if is_instance_valid(emitter_b):
		emitter_b.position = point_b
		
	if is_instance_valid(collision_shape):
		var length = point_a.distance_to(point_b)
		var center = (point_a + point_b) * 0.5
		var angle = (point_b - point_a).angle()
		collision_shape.position = center
		collision_shape.rotation = angle
		var rect = collision_shape.shape as RectangleShape2D
		if rect == null:
			rect = RectangleShape2D.new()
			collision_shape.shape = rect
		rect.size = Vector2(length, maxf(beam_width + 2.0, 3.5))
		
	_update_emitter_shapes()
	_generate_beam_mesh()

func _generate_beam_mesh() -> void:
	if not is_instance_valid(beam_outer):
		beam_outer = get_node_or_null("LaserCanvas/Visuals/BeamOuter")
	if not is_instance_valid(beam_core):
		beam_core = get_node_or_null("LaserCanvas/Visuals/BeamCore")
	if not is_instance_valid(beam_outer) or not is_instance_valid(beam_core):
		return
		
	var segments = 16
	var pts = PackedVector2Array()
	var normal = (point_b - point_a).normalized().orthogonal()
	var decay = 0.0
	if is_vibrating:
		var progress = clampf(vibration_timer / vibration_duration, 0.0, 1.0)
		decay = pow(1.0 - progress, 1.8) * vibration_amplitude
		
	var global_node = get_node_or_null("/root/Global")
	var is_paper = is_instance_valid(global_node) and "current_style" in global_node and global_node.current_style == "paper"
	var is_hatch = is_instance_valid(global_node) and ((global_node.current_style == "hatched") or (global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme()))
	
	for i in range(segments + 1):
		var t = float(i) / float(segments)
		var pt = point_a.lerp(point_b, t)
		var envelope = sin(t * PI)
		var wave = 0.0
		if is_vibrating:
			wave = envelope * sin(vibration_timer * vibration_frequency) * decay
		var idle = 0.0
		if is_paper:
			var sketch_wobble = sin(t * 14.0 + 1.2) * 0.4 + sin(t * 27.0 + 0.5) * 0.25
			var breathe = sin(time * 3.5 + t * PI) * 0.2
			idle = envelope * (sketch_wobble + breathe)
		elif is_hatch:
			var ink_wobble = sin(t * 16.0 + 0.8) * 0.35 + sin(t * 28.0 + 2.1) * 0.2
			var pulse = sin(time * 4.0 + t * PI) * 0.25
			idle = envelope * (ink_wobble + pulse)
		else:
			idle = envelope * sin(t * PI * 2.0 + time * 12.0) * 0.35
		pt += normal * (wave + idle)
		pts.append(pt)
		
	var ep_offset = Vector2(3.0, 3.0).rotated(-rotation)
	if is_instance_valid(emitter_a_shadow):
		emitter_a_shadow.position = point_a + ep_offset
	if is_instance_valid(emitter_b_shadow):
		emitter_b_shadow.position = point_b + ep_offset

	if not is_instance_valid(beam_shadow):
		beam_shadow = get_node_or_null("LaserCanvas/Visuals/ShadowGroup/BeamShadow")
	if is_instance_valid(beam_shadow):
		var unrotated_offset = Vector2(3.0, 3.0).rotated(-rotation)
		var shadow_pts = PackedVector2Array()
		for p in pts:
			shadow_pts.append(p + unrotated_offset)
		beam_shadow.points = shadow_pts

	beam_outer.points = pts
	beam_core.points = pts

func _process(delta: float) -> void:
	time += delta
	if Engine.is_editor_hint():
		if is_instance_valid(marker_a) and marker_a.position != point_a:
			point_a = marker_a.position
			_update_geometry()
		if is_instance_valid(marker_b) and marker_b.position != point_b:
			point_b = marker_b.position
			_update_geometry()
		return
		
	if is_vibrating:
		vibration_timer += delta
		if vibration_timer >= vibration_duration:
			is_vibrating = false
			vibration_timer = 0.0
			vibration_amplitude = 0.0
			
	_generate_beam_mesh()

func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
		
	if not is_instance_valid(tracked_player):
		tracked_player = get_tree().get_first_node_in_group("player") as CharacterBody2D
		if not is_instance_valid(tracked_player):
			return
			
	var curr_pos = tracked_player.global_position
	if not has_prev_player_pos:
		prev_player_pos = curr_pos
		has_prev_player_pos = true
		return
		
	if "dead" in tracked_player and tracked_player.dead:
		prev_player_pos = curr_pos
		has_prev_player_pos = false
		return

	if prev_player_pos.distance_to(curr_pos) > 50.0:
		prev_player_pos = curr_pos
		return

	if prev_player_pos != curr_pos:
		var a_glob = to_global(point_a)
		var b_glob = to_global(point_b)
		var intersect = Geometry2D.segment_intersects_segment(a_glob, b_glob, prev_player_pos, curr_pos)
		if intersect != null:
			_handle_player_collision(tracked_player)
		prev_player_pos = curr_pos

func _on_body_entered(body: Node2D) -> void:
	if "dead" in body and body.dead:
		return
	if body.is_in_group("player") or body.name.begins_with("Player") or body is CharacterBody2D:
		_handle_player_collision(body)

func _handle_player_collision(player: Node2D) -> void:
	if not is_instance_valid(player):
		return
	if "dead" in player and player.dead:
		return
	if "is_preview" in player and player.is_preview:
		return
		
	if time - last_trigger_time < (vibration_duration + 0.3):
		return
	last_trigger_time = time
	
	var is_jumping_over: bool = false
	if "is_jumping" in player and player.is_jumping:
		if "fsm" in player and is_instance_valid(player.fsm) and player.fsm.current_state:
			var state_name = player.fsm.current_state.name.to_lower()
			if state_name == "jumped":
				is_jumping_over = true
		else:
			is_jumping_over = true
			
	if is_jumping_over:
		_play_pass_sound()
	else:
		trigger_vibration()
		has_prev_player_pos = false
		if player.has_method("kill"):
			player.kill()
		elif "fsm" in player and is_instance_valid(player.fsm) and "dead" in player.fsm:
			player.fsm.change_state(player.fsm.dead)

func trigger_vibration() -> void:
	is_vibrating = true
	vibration_timer = 0.0
	vibration_amplitude = max_vibration_amplitude

func _play_pass_sound() -> void:
	var dash_snd = load("res://Assets/Sounds/dash.wav")
	if not dash_snd:
		return
	var snd = AudioStreamPlayer.new()
	snd.stream = dash_snd
	snd.volume_db = -4.0
	snd.pitch_scale = 2.4
	add_child(snd)
	snd.play()
	var tw = snd.create_tween()
	tw.tween_property(snd, "pitch_scale", 3.2, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	snd.finished.connect(snd.queue_free)

func _create_hatch_mat(dir: int) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = preload("res://Shaders/hatch_pattern.gdshader")
	m.set_shader_parameter("direction", dir)
	m.set_shader_parameter("stripe_interval", 2)
	m.set_shader_parameter("transparent_bg", true)
	return m

func _on_theme_color_changed(color_key: String, color: Color) -> void:
	_apply_color(color_key, color)

func _update_theme_colors(colors: Dictionary) -> void:
	for k in colors.keys():
		_apply_color(k, colors[k])

func _apply_color(color_key: String, color: Color) -> void:
	var global_node = get_node_or_null("/root/Global")
	var current_s = global_node.current_style if is_instance_valid(global_node) and "current_style" in global_node else "default"
	if current_s == "paper":
		return
	var is_hatch = (current_s == "hatched") or (is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme())

	if current_s == "default":
		if color_key == "error":
			if is_instance_valid(beam_core):
				beam_core.default_color = color
			if is_instance_valid(beam_outer):
				beam_outer.default_color = color
			for emitter in [emitter_a, emitter_b]:
				if is_instance_valid(emitter):
					if emitter.has_node("Base"):
						emitter.get_node("Base").color = color
					if emitter.has_node("Core"):
						emitter.get_node("Core").color = color
		return

	if color_key == "error":
		if is_instance_valid(beam_outer):
			var a = 0.95 if is_hatch else 0.5
			beam_outer.default_color = Color(color.r, color.g, color.b, a)
		if is_instance_valid(beam_core):
			beam_core.default_color = Color(color.r, color.g, color.b, 0.95)
		if is_instance_valid(emitter_a) and emitter_a.has_node("Core"):
			emitter_a.get_node("Core").color = color
		if is_instance_valid(emitter_b) and emitter_b.has_node("Core"):
			emitter_b.get_node("Core").color = color
	elif color_key == "errorExtra":
		if not is_hatch and is_instance_valid(beam_core):
			beam_core.default_color = Color(color.r, color.g, color.b, 0.95)
	elif color_key == "subAlt":
		if is_instance_valid(emitter_a) and emitter_a.has_node("Base"):
			emitter_a.get_node("Base").color = color
		if is_instance_valid(emitter_b) and emitter_b.has_node("Base"):
			emitter_b.get_node("Base").color = color

func _on_hatch_theme_changed(_is_hatch: bool) -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_style" in global_node:
		_update_style(global_node.current_style)

func _update_style(style: String = "") -> void:
	var global_node = get_node_or_null("/root/Global")
	var current_s = style
	if current_s.is_empty() and is_instance_valid(global_node) and "current_style" in global_node:
		current_s = global_node.current_style
	if current_s.is_empty():
		current_s = "default"

	var is_hatch = (current_s == "hatched") or (is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme())

	if current_s == "paper":
		if is_instance_valid(shadow_group):
			shadow_group.visible = true
			shadow_group.material = null
			shadow_group.modulate = Color(0.18, 0.18, 0.25, 0.35)
		if is_instance_valid(beam_shadow):
			beam_shadow.visible = true
			beam_shadow.material = null
			beam_shadow.width = maxf(beam_width * 1.6, 1.6)
			beam_shadow.default_color = Color.BLACK
		if is_instance_valid(emitter_a_shadow):
			emitter_a_shadow.material = null
			emitter_a_shadow.color = Color.BLACK
		if is_instance_valid(emitter_b_shadow):
			emitter_b_shadow.material = null
			emitter_b_shadow.color = Color.BLACK
		if is_instance_valid(beam_outer):
			beam_outer.visible = true
			beam_outer.material = null
			beam_outer.width = maxf(beam_width * 1.6, 1.6)
			beam_outer.default_color = Color(0.92, 0.25, 0.22, 0.45)
		if is_instance_valid(beam_core):
			beam_core.visible = true
			beam_core.material = null
			beam_core.width = maxf(beam_width * 0.7, 0.7)
			beam_core.default_color = Color(0.85, 0.16, 0.16, 0.95)
			
		var p_base = preload("res://Assets/Textures/Paper/mat_paper_pads.tres")
		var p_core = preload("res://Assets/Textures/Paper/mat_paper_ball.tres")
		for emitter in [emitter_a, emitter_b]:
			if is_instance_valid(emitter):
				var base = emitter.get_node_or_null("Base") as Polygon2D
				var core = emitter.get_node_or_null("Core") as Polygon2D
				var old_s = emitter.get_node_or_null("Shadow")
				if is_instance_valid(base):
					base.material = p_base
					base.color = Color(0.88, 0.85, 0.80, 1.0)
				if is_instance_valid(core):
					core.material = p_core
					core.color = Color(0.85, 0.22, 0.18, 1.0)
				if is_instance_valid(old_s):
					old_s.visible = false
	elif is_hatch:
		if hatch_mat_beam == null:
			hatch_mat_beam = _create_hatch_mat(2)
		if hatch_mat_base == null:
			hatch_mat_base = _create_hatch_mat(1)
		if hatch_mat_shadow == null:
			hatch_mat_shadow = _create_hatch_mat(3)
			
		if is_instance_valid(shadow_group):
			shadow_group.visible = true
			shadow_group.material = hatch_mat_shadow
			shadow_group.modulate = Color(0, 0, 0, 1.0)
		if is_instance_valid(beam_shadow):
			beam_shadow.visible = true
			beam_shadow.material = null
			beam_shadow.width = maxf(beam_width * 1.8, 2.0)
			beam_shadow.default_color = Color.BLACK
		if is_instance_valid(emitter_a_shadow):
			emitter_a_shadow.material = null
			emitter_a_shadow.color = Color.BLACK
		if is_instance_valid(emitter_b_shadow):
			emitter_b_shadow.material = null
			emitter_b_shadow.color = Color.BLACK
		if is_instance_valid(beam_outer):
			beam_outer.visible = true
			beam_outer.material = hatch_mat_beam
			beam_outer.width = maxf(beam_width * 1.8, 2.0)
		if is_instance_valid(beam_core):
			beam_core.visible = false
			beam_core.material = null
			
		for emitter in [emitter_a, emitter_b]:
			if is_instance_valid(emitter):
				var base = emitter.get_node_or_null("Base") as Polygon2D
				var core = emitter.get_node_or_null("Core") as Polygon2D
				var old_s = emitter.get_node_or_null("Shadow")
				if is_instance_valid(base):
					base.material = hatch_mat_base
				if is_instance_valid(core):
					core.material = null
				if is_instance_valid(old_s):
					old_s.visible = false
					
		if is_instance_valid(global_node) and not global_node.current_theme_colors.is_empty():
			_update_theme_colors(global_node.current_theme_colors)
	else:
		if is_instance_valid(shadow_group):
			shadow_group.visible = true
			shadow_group.material = null
			shadow_group.modulate = Color(0, 0, 0, 0.35)
		if is_instance_valid(beam_shadow):
			beam_shadow.visible = true
			beam_shadow.material = null
			beam_shadow.width = maxf(beam_width * 1.5, 1.5)
			beam_shadow.default_color = Color.BLACK
		if is_instance_valid(emitter_a_shadow):
			emitter_a_shadow.material = null
			emitter_a_shadow.color = Color.BLACK
		if is_instance_valid(emitter_b_shadow):
			emitter_b_shadow.material = null
			emitter_b_shadow.color = Color.BLACK
		if is_instance_valid(beam_outer):
			beam_outer.visible = false
			beam_outer.material = null
		if is_instance_valid(beam_core):
			beam_core.visible = true
			beam_core.material = null
			beam_core.width = maxf(beam_width, 1.0)
			
		for emitter in [emitter_a, emitter_b]:
			if is_instance_valid(emitter):
				var base = emitter.get_node_or_null("Base") as Polygon2D
				var core = emitter.get_node_or_null("Core") as Polygon2D
				var old_s = emitter.get_node_or_null("Shadow")
				if is_instance_valid(base):
					base.material = null
				if is_instance_valid(core):
					core.material = null
				if is_instance_valid(old_s):
					old_s.visible = false
					
		if is_instance_valid(global_node) and not global_node.current_theme_colors.is_empty():
			_update_theme_colors(global_node.current_theme_colors)
