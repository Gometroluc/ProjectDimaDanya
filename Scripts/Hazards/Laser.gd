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

@export var max_vibration_amplitude: float = 5.0
@export var vibration_duration: float = 0.48
@export var vibration_frequency: float = 62.0
@export var color_override: Color = Color(0, 0, 0, 0):
	set(val):
		color_override = val
		var global_node = get_node_or_null("/root/Global")
		if is_instance_valid(global_node) and not global_node.current_theme_colors.is_empty():
			_update_theme_colors(global_node.current_theme_colors)

@onready var marker_a: Marker2D = get_node_or_null("PointA")
@onready var marker_b: Marker2D = get_node_or_null("PointB")
@onready var area: Area2D = get_node_or_null("Area2D")
@onready var collision_shape: CollisionShape2D = get_node_or_null("Area2D/CollisionShape2D")
@onready var laser_shadow: Polygon2D = get_node_or_null("LaserCanvas/Visuals/LaserShadow")
@onready var beam_outer: Line2D = get_node_or_null("LaserCanvas/Visuals/BeamOuter")
@onready var beam_core: Line2D = get_node_or_null("LaserCanvas/Visuals/BeamCore")
@onready var emitter_a: Node2D = get_node_or_null("LaserCanvas/Visuals/EmitterA")
@onready var emitter_b: Node2D = get_node_or_null("LaserCanvas/Visuals/EmitterB")

var time: float = 0.0
var is_vibrating: bool = false
var vibration_timer: float = 0.0
var vibration_amplitude: float = 0.0
var vibration_direction: float = 1.0
var vibration_hit_t: float = 0.5

var tracked_player: CharacterBody2D = null
var prev_player_pos: Vector2 = Vector2.ZERO
var has_prev_player_pos: bool = false
var last_trigger_time: float = -10.0

var hatch_mat_beam: ShaderMaterial = null
var hatch_mat_base: ShaderMaterial = null
var hatch_mat_shadow: ShaderMaterial = null

func _get_style_info() -> Dictionary:
	var global_node = get_node_or_null("/root/Global")
	var style := "default"
	var is_hatch := false
	if is_instance_valid(global_node):
		if "current_style" in global_node and not global_node.current_style.is_empty():
			style = global_node.current_style
		is_hatch = (style == "hatched") or (global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme())
	return {
		"global": global_node,
		"style": style,
		"is_paper": style == "paper",
		"is_hatch": is_hatch
	}

func _create_circle_polygon(radius: float, point_count: int = 12) -> PackedVector2Array:
	var pts = PackedVector2Array()
	for i in range(point_count):
		var angle = (float(i) / float(point_count)) * TAU
		pts.append(Vector2(cos(angle) * radius, sin(angle) * radius))
	return pts

func _update_emitter_shapes() -> void:
	var base_poly = _create_circle_polygon(1.8)
	var core_poly = _create_circle_polygon(0.9)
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
		for legacy_name in ["ShadowGroup", "BeamShadow"]:
			var legacy = visuals.get_node_or_null(legacy_name)
			if is_instance_valid(legacy):
				legacy.queue_free()
		if not is_instance_valid(laser_shadow):
			laser_shadow = visuals.get_node_or_null("LaserShadow")
			if not is_instance_valid(laser_shadow):
				laser_shadow = Polygon2D.new()
				laser_shadow.name = "LaserShadow"
				laser_shadow.color = Color.BLACK
				visuals.add_child(laser_shadow)
		visuals.move_child(laser_shadow, 0)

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
		rect.size = Vector2(length, maxf(beam_width + 2.0, 3.5) / 3.0)

	_update_emitter_shapes()
	_generate_beam_mesh()

func _compute_pluck_envelope(t: float, hit_t: float) -> float:
	if t <= hit_t:
		return sin((t / maxf(hit_t, 0.001)) * (PI * 0.5))
	return sin(((1.0 - t) / maxf(1.0 - hit_t, 0.001)) * (PI * 0.5))

var _cached_ep_circle: PackedVector2Array = PackedVector2Array()

func _generate_beam_mesh() -> void:
	if not is_instance_valid(beam_outer):
		beam_outer = get_node_or_null("LaserCanvas/Visuals/BeamOuter")
	if not is_instance_valid(beam_core):
		beam_core = get_node_or_null("LaserCanvas/Visuals/BeamCore")
	if not is_instance_valid(beam_outer) or not is_instance_valid(beam_core):
		return

	var segments = 24
	var pts = PackedVector2Array()
	var beam_dir = (point_b - point_a).normalized()
	if beam_dir == Vector2.ZERO:
		beam_dir = Vector2.RIGHT
	var normal = beam_dir.orthogonal()

	var style_info = _get_style_info()
	var is_paper: bool = style_info["is_paper"]
	var is_hatch: bool = style_info["is_hatch"]

	var vib_progress := 0.0
	var env_fundamental := 0.0
	var env_harmonic_2 := 0.0
	var env_harmonic_3 := 0.0
	var freq_effective := vibration_frequency

	if is_vibrating:
		vib_progress = clampf(vibration_timer / maxf(vibration_duration, 0.001), 0.0, 1.0)
		# Exponential-style damping: fast initial whip that settles into a taut ring
		env_fundamental = pow(1.0 - vib_progress, 2.1) * vibration_amplitude
		env_harmonic_2 = pow(1.0 - vib_progress, 3.6) * vibration_amplitude * 0.34
		env_harmonic_3 = pow(1.0 - vib_progress, 5.2) * vibration_amplitude * 0.15
		# Slight pitch rise at maximum stretch that relaxes as amplitude decays
		freq_effective = vibration_frequency * (1.0 + 0.16 * (1.0 - vib_progress))

	for i in range(segments + 1):
		var t = float(i) / float(segments)
		var pt = point_a.lerp(point_b, t)
		var envelope = sin(t * PI)
		var wave = 0.0

		if is_vibrating:
			var pluck_env = _compute_pluck_envelope(t, vibration_hit_t)
			var mode_1 = pluck_env * sin(vibration_timer * freq_effective) * env_fundamental
			var mode_2 = sin(t * TAU) * sin(vibration_timer * freq_effective * 2.04) * env_harmonic_2
			var mode_3 = sin(t * PI * 3.0) * sin(vibration_timer * freq_effective * 3.08) * env_harmonic_3
			wave = vibration_direction * (mode_1 + mode_2 + mode_3)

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
			idle = envelope * sin(t * TAU + time * 12.0) * 0.35

		pt += normal * (wave + idle)
		pts.append(pt)

	var ep_offset = Vector2(3.0, 3.0).rotated(-rotation)
	var s_width = maxf(beam_width * 2.2, 2.2) if is_paper else (maxf(beam_width * 1.8, 2.0) if is_hatch else maxf(beam_width * 1.6, 1.8))
	var half_w = s_width * 0.5
	var beam_poly = PackedVector2Array()
	for p in pts:
		beam_poly.append(p + ep_offset + normal * half_w)
	for idx in range(pts.size() - 1, -1, -1):
		beam_poly.append(pts[idx] + ep_offset - normal * half_w)

	if _cached_ep_circle.is_empty():
		_cached_ep_circle = _create_circle_polygon(1.8)

	var circle_a = PackedVector2Array()
	for pt in _cached_ep_circle:
		circle_a.append(pt + point_a + ep_offset)

	var circle_b = PackedVector2Array()
	for pt in _cached_ep_circle:
		circle_b.append(pt + point_b + ep_offset)

	var merged = Geometry2D.merge_polygons(beam_poly, circle_a)
	if not merged.is_empty():
		merged = Geometry2D.merge_polygons(merged[0], circle_b)
	_apply_shadow_polygons(merged)

	beam_outer.points = pts
	beam_core.points = pts

func _apply_shadow_polygons(polys: Array[PackedVector2Array]) -> void:
	if not is_instance_valid(laser_shadow):
		return
	if polys.is_empty():
		laser_shadow.visible = false
		return
	laser_shadow.visible = true
	laser_shadow.polygon = polys[0]
	var existing_extras: Array[Polygon2D] = []
	for c in laser_shadow.get_children():
		if c is Polygon2D and c.name.begins_with("ExtraBand"):
			existing_extras.append(c)
	var needed = polys.size() - 1
	while existing_extras.size() < needed:
		var extra = Polygon2D.new()
		extra.name = "ExtraBand" + str(existing_extras.size() + 1)
		laser_shadow.add_child(extra)
		existing_extras.append(extra)
	for idx in range(existing_extras.size()):
		var ex = existing_extras[idx]
		var p_idx = idx + 1
		if p_idx < polys.size() and polys[p_idx].size() >= 3:
			ex.polygon = polys[p_idx]
			ex.color = laser_shadow.color
			ex.material = laser_shadow.material
			ex.modulate = laser_shadow.modulate
			ex.visible = true
		else:
			ex.visible = false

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
	if "dead" in tracked_player and tracked_player.dead:
		prev_player_pos = curr_pos
		has_prev_player_pos = false
		return

	if not has_prev_player_pos:
		prev_player_pos = curr_pos
		has_prev_player_pos = true
		return

	if prev_player_pos.distance_to(curr_pos) > 50.0:
		prev_player_pos = curr_pos
		return

	if prev_player_pos != curr_pos:
		var a_glob = to_global(point_a)
		var b_glob = to_global(point_b)
		var intersect = Geometry2D.segment_intersects_segment(a_glob, b_glob, prev_player_pos, curr_pos)
		if intersect != null:
			var travel_vec = curr_pos - prev_player_pos
			_handle_player_collision(tracked_player, intersect, travel_vec)
		prev_player_pos = curr_pos

func _on_body_entered(body: Node2D) -> void:
	if "dead" in body and body.dead:
		return
	if body.is_in_group("player") or body.name.begins_with("Player") or body is CharacterBody2D:
		var a_glob = to_global(point_a)
		var b_glob = to_global(point_b)
		var hit_pt = Geometry2D.get_closest_point_to_segment(body.global_position, a_glob, b_glob)
		var travel_vec := Vector2.ZERO
		if body == tracked_player and has_prev_player_pos and prev_player_pos != body.global_position:
			travel_vec = body.global_position - prev_player_pos
		elif "velocity" in body and body.velocity.length_squared() > 1.0:
			travel_vec = body.velocity
		else:
			travel_vec = body.global_position - hit_pt
		_handle_player_collision(body, hit_pt, travel_vec)

func _handle_player_collision(player: Node2D, hit_world_pos: Vector2 = Vector2.INF, travel_vec: Vector2 = Vector2.ZERO) -> void:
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
		var speed_scale := 1.0
		if "velocity" in player:
			speed_scale = clampf(player.velocity.length() / 120.0, 0.78, 1.35)
		trigger_vibration(hit_world_pos, travel_vec, speed_scale)
		has_prev_player_pos = false
		if player.has_method("kill"):
			player.kill()
		elif "fsm" in player and is_instance_valid(player.fsm) and "dead" in player.fsm:
			player.fsm.change_state(player.fsm.dead)

func trigger_vibration(hit_world_pos: Vector2 = Vector2.INF, travel_dir: Vector2 = Vector2.ZERO, intensity_scale: float = 1.0) -> void:
	is_vibrating = true
	vibration_timer = 0.0
	vibration_amplitude = max_vibration_amplitude * intensity_scale

	var ab = point_b - point_a
	var ab_len_sq = ab.length_squared()
	if hit_world_pos != Vector2.INF and ab_len_sq > 0.001:
		var local_hit = to_local(hit_world_pos)
		var raw_t = (local_hit - point_a).dot(ab) / ab_len_sq
		vibration_hit_t = clampf(raw_t, 0.12, 0.88)
	else:
		vibration_hit_t = 0.5

	var normal = ab.normalized().orthogonal()
	if normal == Vector2.ZERO:
		normal = Vector2.DOWN
	if travel_dir.length_squared() > 0.0001:
		var local_dir = to_local(global_position + travel_dir) - to_local(global_position)
		var proj = local_dir.dot(normal)
		vibration_direction = -1.0 if proj < 0.0 else 1.0
	else:
		vibration_direction = 1.0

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

func _get_laser_color(base_color: Color) -> Color:
	if color_override.a > 0.001:
		return color_override
	return base_color

func _apply_color(color_key: String, color: Color) -> void:
	var style_info = _get_style_info()
	var current_s: String = style_info["style"]
	var is_hatch: bool = style_info["is_hatch"]

	if current_s == "paper":
		if color_key == "error":
			var eff_col = _get_laser_color(color)
			if eff_col.get_luminance() > 0.72 or (eff_col.s < 0.25 and eff_col.get_luminance() > 0.55):
				eff_col = Color(0.85, 0.16, 0.16, 1.0)
			if is_instance_valid(beam_outer):
				beam_outer.default_color = Color(eff_col.r, eff_col.g, eff_col.b, 0.45)
			if is_instance_valid(beam_core):
				beam_core.default_color = Color(eff_col.r, eff_col.g, eff_col.b, 0.98)
			for emitter in [emitter_a, emitter_b]:
				if is_instance_valid(emitter) and emitter.has_node("Core"):
					emitter.get_node("Core").color = eff_col
		return

	if current_s == "default":
		if color_key == "error":
			var eff_col = _get_laser_color(color)
			if is_instance_valid(beam_core):
				beam_core.default_color = eff_col
			if is_instance_valid(beam_outer):
				beam_outer.default_color = eff_col
			for emitter in [emitter_a, emitter_b]:
				if is_instance_valid(emitter):
					if emitter.has_node("Base"):
						emitter.get_node("Base").color = eff_col
					if emitter.has_node("Core"):
						emitter.get_node("Core").color = eff_col
		return

	if color_key == "error":
		var eff_col = _get_laser_color(color)
		if is_instance_valid(beam_outer):
			beam_outer.default_color = Color(eff_col.r, eff_col.g, eff_col.b, 0.95 if is_hatch else 0.5)
		if is_instance_valid(beam_core):
			beam_core.default_color = Color(eff_col.r, eff_col.g, eff_col.b, 0.95)
		for emitter in [emitter_a, emitter_b]:
			if is_instance_valid(emitter) and emitter.has_node("Core"):
				emitter.get_node("Core").color = eff_col
	elif color_key == "errorExtra":
		if not is_hatch and is_instance_valid(beam_core):
			var eff_col = _get_laser_color(color)
			beam_core.default_color = Color(eff_col.r, eff_col.g, eff_col.b, 0.95)
	elif color_key == "subAlt":
		for emitter in [emitter_a, emitter_b]:
			if is_instance_valid(emitter) and emitter.has_node("Base"):
				emitter.get_node("Base").color = color

func _on_hatch_theme_changed(_is_hatch: bool) -> void:
	var style_info = _get_style_info()
	_update_style(style_info["style"])

func _update_style(style: String = "") -> void:
	var style_info = _get_style_info()
	var global_node = style_info["global"]
	var current_s: String = style if not style.is_empty() else style_info["style"]
	var is_hatch: bool = (current_s == "hatched") or (is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme())

	if current_s == "paper":
		var base_laser_col = Color(0.85, 0.16, 0.16, 1.0)
		if is_instance_valid(global_node) and global_node.current_theme_colors.has("error"):
			base_laser_col = global_node.current_theme_colors["error"]
		var eff_col = _get_laser_color(base_laser_col)
		if eff_col.get_luminance() > 0.72 or (eff_col.s < 0.25 and eff_col.get_luminance() > 0.55):
			eff_col = Color(0.85, 0.16, 0.16, 1.0)
		if is_instance_valid(laser_shadow):
			laser_shadow.visible = true
			laser_shadow.material = null
			laser_shadow.color = Color.BLACK
			laser_shadow.modulate = Color(0.18, 0.18, 0.25, 0.35)
		if is_instance_valid(beam_outer):
			beam_outer.visible = true
			beam_outer.material = null
			beam_outer.width = maxf(beam_width * 2.2, 2.2)
			beam_outer.default_color = Color(eff_col.r, eff_col.g, eff_col.b, 0.45)
		if is_instance_valid(beam_core):
			beam_core.visible = true
			beam_core.material = null
			beam_core.width = maxf(beam_width * 1.0, 1.0)
			beam_core.default_color = Color(eff_col.r, eff_col.g, eff_col.b, 0.98)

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
					core.color = eff_col
				if is_instance_valid(old_s):
					old_s.visible = false
	elif is_hatch:
		if hatch_mat_beam == null:
			hatch_mat_beam = _create_hatch_mat(2)
		if hatch_mat_base == null:
			hatch_mat_base = _create_hatch_mat(1)
		if hatch_mat_shadow == null:
			hatch_mat_shadow = _create_hatch_mat(3)

		if is_instance_valid(laser_shadow):
			laser_shadow.visible = true
			laser_shadow.material = hatch_mat_shadow
			laser_shadow.color = Color.BLACK
			laser_shadow.modulate = Color(0, 0, 0, 1.0)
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
		if is_instance_valid(laser_shadow):
			laser_shadow.visible = true
			laser_shadow.material = null
			laser_shadow.color = Color.BLACK
			laser_shadow.modulate = Color(0, 0, 0, 0.35)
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
