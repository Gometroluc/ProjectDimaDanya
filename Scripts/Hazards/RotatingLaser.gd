@tool
extends Node2D

@export var laser_count: int = 4:
	set(val):
		laser_count = clampi(val, 1, 16)
		_rebuild()

@export var laser_length: float = 60.0:
	set(val):
		laser_length = maxf(val, 10.0)
		_rebuild()

@export var rotation_speed: float = 1.0

@export_range(0.0, 360.0, 1.0) var initial_angle_degrees: float = 0.0:
	set(val):
		initial_angle_degrees = val
		if Engine.is_editor_hint():
			rotation = deg_to_rad(initial_angle_degrees)
		_update_geometry()

@export var beam_width: float = 1.0:
	set(val):
		beam_width = val
		_update_geometry()

@export var max_vibration_amplitude: float = 4.5
@export var vibration_duration: float = 0.4
@export var vibration_frequency: float = 55.0
@export var rotate_in_editor: bool = false
@export var color_override: Color = Color(0, 0, 0, 0):
	set(val):
		color_override = val
		var global_node = get_node_or_null("/root/Global")
		if is_instance_valid(global_node) and not global_node.current_theme_colors.is_empty():
			_update_theme_colors(global_node.current_theme_colors)

@onready var remote_transform: RemoteTransform2D = get_node_or_null("RemoteTransform2D")
@onready var area: Area2D = get_node_or_null("Area2D")
@onready var laser_canvas: CanvasLayer = get_node_or_null("LaserCanvas")
@onready var visuals: Node2D = get_node_or_null("LaserCanvas/Visuals")
@onready var laser_shadow: Polygon2D = get_node_or_null("LaserCanvas/Visuals/LaserShadow")
@onready var hub: Node2D = get_node_or_null("LaserCanvas/Visuals/Hub")
@onready var beams_container: Node2D = get_node_or_null("LaserCanvas/Visuals/Beams")
@onready var endpoints_container: Node2D = get_node_or_null("LaserCanvas/Visuals/Endpoints")

var time: float = 0.0
var is_vibrating: bool = false
var vibration_timer: float = 0.0
var vibration_amplitude: float = 0.0
var vibrating_arm_index: int = -1
var tracked_player: CharacterBody2D = null
var prev_player_pos: Vector2 = Vector2.ZERO
var has_prev_player_pos: bool = false
var last_trigger_time: float = -10.0

var hatch_mat_beam: ShaderMaterial = null
var hatch_mat_base: ShaderMaterial = null
var hatch_mat_shadow: ShaderMaterial = null

var outer_beams: Array[Line2D] = []
var core_beams: Array[Line2D] = []
var endpoint_nodes: Array[Node2D] = []

func _create_circle_polygon(radius: float, point_count: int = 12) -> PackedVector2Array:
	var pts = PackedVector2Array()
	for i in range(point_count):
		var angle = (float(i) / float(point_count)) * TAU
		pts.append(Vector2(cos(angle) * radius, sin(angle) * radius))
	return pts

func _ready() -> void:
	add_to_group("hazard")
	add_to_group("laser")
	add_to_group("rotating_laser")

	if not Engine.is_editor_hint():
		rotation = deg_to_rad(initial_angle_degrees)
	else:
		rotation = deg_to_rad(initial_angle_degrees)

	_ensure_structure()
	_rebuild()

	if not Engine.is_editor_hint():
		if is_instance_valid(area):
			if not area.body_entered.is_connected(_on_body_entered):
				area.body_entered.connect(_on_body_entered)
			if not area.area_entered.is_connected(_on_area_entered):
				area.area_entered.connect(_on_area_entered)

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

func _ensure_structure() -> void:
	if not is_instance_valid(remote_transform):
		remote_transform = get_node_or_null("RemoteTransform2D")
		if not is_instance_valid(remote_transform):
			remote_transform = RemoteTransform2D.new()
			remote_transform.name = "RemoteTransform2D"
			add_child(remote_transform)

	if not is_instance_valid(area):
		area = get_node_or_null("Area2D")
		if not is_instance_valid(area):
			area = Area2D.new()
			area.name = "Area2D"
			area.collision_layer = 2
			area.collision_mask = 1
			add_child(area)

	if not is_instance_valid(laser_canvas):
		laser_canvas = get_node_or_null("LaserCanvas")
		if not is_instance_valid(laser_canvas):
			laser_canvas = CanvasLayer.new()
			laser_canvas.name = "LaserCanvas"
			laser_canvas.layer = 130
			laser_canvas.follow_viewport_enabled = true
			add_child(laser_canvas)

	if not is_instance_valid(visuals):
		visuals = laser_canvas.get_node_or_null("Visuals")
		if not is_instance_valid(visuals):
			visuals = Node2D.new()
			visuals.name = "Visuals"
			laser_canvas.add_child(visuals)

	if is_instance_valid(remote_transform) and is_instance_valid(visuals):
		remote_transform.remote_path = remote_transform.get_path_to(visuals)

	var old_sg = visuals.get_node_or_null("ShadowGroup")
	if is_instance_valid(old_sg):
		old_sg.queue_free()
	if not is_instance_valid(laser_shadow):
		laser_shadow = visuals.get_node_or_null("LaserShadow")
		if not is_instance_valid(laser_shadow):
			laser_shadow = Polygon2D.new()
			laser_shadow.name = "LaserShadow"
			laser_shadow.color = Color.BLACK
			visuals.add_child(laser_shadow)
	visuals.move_child(laser_shadow, 0)

	if not is_instance_valid(hub):
		hub = visuals.get_node_or_null("Hub")
		if not is_instance_valid(hub):
			hub = Node2D.new()
			hub.name = "Hub"
			visuals.add_child(hub)

			var base = Polygon2D.new()
			base.name = "Base"
			base.color = Color(0.12549, 0.168627, 0.313726, 1)
			hub.add_child(base)

			var core = Polygon2D.new()
			core.name = "Core"
			core.color = Color(0.917647, 0.2, 0.321569, 1)
			hub.add_child(core)

	if not is_instance_valid(beams_container):
		beams_container = visuals.get_node_or_null("Beams")
		if not is_instance_valid(beams_container):
			beams_container = Node2D.new()
			beams_container.name = "Beams"
			visuals.add_child(beams_container)

	if not is_instance_valid(endpoints_container):
		endpoints_container = visuals.get_node_or_null("Endpoints")
		if not is_instance_valid(endpoints_container):
			endpoints_container = Node2D.new()
			endpoints_container.name = "Endpoints"
			visuals.add_child(endpoints_container)

func _rebuild() -> void:
	if not is_inside_tree():
		return
	_ensure_structure()

	if is_instance_valid(hub):
		var base = hub.get_node_or_null("Base") as Polygon2D
		var core = hub.get_node_or_null("Core") as Polygon2D
		var old_s = hub.get_node_or_null("Shadow")
		if is_instance_valid(base):
			base.polygon = _create_circle_polygon(1.8)
		if is_instance_valid(core):
			core.polygon = _create_circle_polygon(0.9)
		if is_instance_valid(old_s):
			old_s.visible = false

	outer_beams.clear()
	core_beams.clear()
	endpoint_nodes.clear()

	for child in beams_container.get_children():
		child.queue_free()

	for child in endpoints_container.get_children():
		child.queue_free()

	for child in area.get_children():
		child.queue_free()

	var hub_col = CollisionShape2D.new()
	var hub_circle = CircleShape2D.new()
	hub_circle.radius = 1.8
	hub_col.shape = hub_circle
	area.add_child(hub_col)

	var ep_base_poly = _create_circle_polygon(1.8)
	var ep_core_poly = _create_circle_polygon(0.9)

	for i in range(laser_count):
		var arm_angle = (float(i) / float(laser_count)) * TAU
		var dir = Vector2.RIGHT.rotated(arm_angle)
		var tip_pos = dir * laser_length

		var arm_node = Node2D.new()
		arm_node.name = "Arm_" + str(i)
		beams_container.add_child(arm_node)

		var outer = Line2D.new()
		outer.name = "Outer"
		outer.width = maxf(beam_width * 1.5, 1.5)
		outer.default_color = Color(0.917647, 0.2, 0.321569, 0.55)
		outer.begin_cap_mode = Line2D.LINE_CAP_ROUND
		outer.end_cap_mode = Line2D.LINE_CAP_ROUND
		arm_node.add_child(outer)
		outer_beams.append(outer)

		var core = Line2D.new()
		core.name = "Core"
		core.width = 1.0
		core.default_color = Color(1.0, 0.95, 0.95, 0.95)
		core.begin_cap_mode = Line2D.LINE_CAP_ROUND
		core.end_cap_mode = Line2D.LINE_CAP_ROUND
		arm_node.add_child(core)
		core_beams.append(core)

		var ep = Node2D.new()
		ep.name = "Endpoint_" + str(i)
		ep.position = tip_pos
		endpoints_container.add_child(ep)

		var ep_base = Polygon2D.new()
		ep_base.name = "Base"
		ep_base.color = Color(0.12549, 0.168627, 0.313726, 1)
		ep_base.polygon = ep_base_poly
		ep.add_child(ep_base)

		var ep_core = Polygon2D.new()
		ep_core.name = "Core"
		ep_core.color = Color(0.917647, 0.2, 0.321569, 1)
		ep_core.polygon = ep_core_poly
		ep.add_child(ep_core)

		endpoint_nodes.append(ep)

		var col = CollisionShape2D.new()
		col.name = "Col_" + str(i)
		var rect = RectangleShape2D.new()
		rect.size = Vector2(laser_length, maxf(beam_width + 2.0, 3.5) / 3.0)
		col.shape = rect
		col.position = dir * (laser_length * 0.5)
		col.rotation = arm_angle
		area.add_child(col)

	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if "current_style" in global_node:
			_update_style(global_node.current_style)
		if "current_theme_colors" in global_node and not global_node.current_theme_colors.is_empty():
			_update_theme_colors(global_node.current_theme_colors)
	else:
		_update_style("default")

	_generate_beam_mesh()

func _update_geometry() -> void:
	if not is_inside_tree():
		return
	if outer_beams.size() != laser_count or core_beams.size() != laser_count:
		_rebuild()
		return

	for i in range(laser_count):
		var arm_angle = (float(i) / float(laser_count)) * TAU
		var dir = Vector2.RIGHT.rotated(arm_angle)
		var tip_pos = dir * laser_length

		if i < endpoint_nodes.size() and is_instance_valid(endpoint_nodes[i]):
			endpoint_nodes[i].position = tip_pos

		var col = area.get_node_or_null("Col_" + str(i)) as CollisionShape2D
		if is_instance_valid(col):
			col.position = dir * (laser_length * 0.5)
			col.rotation = arm_angle
			var rect = col.shape as RectangleShape2D
			if rect:
				rect.size = Vector2(laser_length, maxf(beam_width + 2.0, 3.5) / 3.0)

	_generate_beam_mesh()

func _generate_beam_mesh() -> void:
	if outer_beams.size() != laser_count or core_beams.size() != laser_count:
		return

	var segments = 16
	var decay = 0.0
	if is_vibrating:
		var progress = clampf(vibration_timer / vibration_duration, 0.0, 1.0)
		decay = pow(1.0 - progress, 1.8) * vibration_amplitude

	var global_node = Global
	var is_paper = is_instance_valid(global_node) and global_node.current_style == "paper"
	var is_hatch = is_instance_valid(global_node) and ((global_node.current_style == "hatched") or (global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme()))

	if _cached_ep_circle.is_empty():
		_cached_ep_circle = _create_circle_polygon(1.8)

	var ep_offset = Vector2(3.0, 3.0).rotated(-rotation)
	var s_width = maxf(beam_width * 2.2, 2.2) if is_paper else (maxf(beam_width * 1.8, 2.0) if is_hatch else maxf(beam_width * 1.6, 1.8))
	var half_w = s_width * 0.5
	var hub_poly = PackedVector2Array()
	for pt in _cached_ep_circle:
		hub_poly.append(pt + ep_offset)

	var ep_circle_base = _cached_ep_circle
	var merged: Array[PackedVector2Array] = [hub_poly]

	for i in range(laser_count):
		var arm_angle = (float(i) / float(laser_count)) * TAU
		var dir = Vector2.RIGHT.rotated(arm_angle)
		var tip = dir * laser_length
		var normal = dir.orthogonal()

		var pts = PackedVector2Array()
		for s in range(segments + 1):
			var t = float(s) / float(segments)
			var pt = Vector2.ZERO.lerp(tip, t)
			var envelope = sin(t * PI)
			var wave = 0.0
			if is_vibrating and (vibrating_arm_index == -1 or vibrating_arm_index == i):
				wave = envelope * sin(vibration_timer * vibration_frequency) * decay
			var idle = 0.0
			if is_paper:
				var sketch_wobble = sin(t * 14.0 + 1.2 + float(i)) * 0.4 + sin(t * 27.0 + 0.5) * 0.25
				var breathe = sin(time * 3.5 + t * PI) * 0.2
				idle = envelope * (sketch_wobble + breathe)
			elif is_hatch:
				var ink_wobble = sin(t * 16.0 + 0.8 + float(i)) * 0.35 + sin(t * 28.0 + 2.1) * 0.2
				var pulse = sin(time * 4.0 + t * PI + float(i)) * 0.25
				idle = envelope * (ink_wobble + pulse)
			else:
				idle = envelope * sin(t * PI * 2.0 + time * 12.0 + float(i)) * 0.35
			pt += normal * (wave + idle)
			pts.append(pt)

		var arm_beam = PackedVector2Array()
		for s in range(pts.size()):
			arm_beam.append(pts[s] + ep_offset + normal * half_w)
		for s in range(pts.size() - 1, -1, -1):
			arm_beam.append(pts[s] + ep_offset - normal * half_w)

		var ep_poly = PackedVector2Array()
		for pt in ep_circle_base:
			ep_poly.append(pt + tip + ep_offset)

		if not merged.is_empty():
			merged = Geometry2D.merge_polygons(merged[0], arm_beam)
			if not merged.is_empty():
				merged = Geometry2D.merge_polygons(merged[0], ep_poly)

		if i < outer_beams.size() and is_instance_valid(outer_beams[i]):
			outer_beams[i].points = pts
		if i < core_beams.size() and is_instance_valid(core_beams[i]):
			core_beams[i].points = pts

	_apply_shadow_polygons(merged)

	if is_instance_valid(hub) and hub.has_node("Shadow"):
		hub.get_node("Shadow").visible = false
	for ep in endpoint_nodes:
		if is_instance_valid(ep) and ep.has_node("Shadow"):
			ep.get_node("Shadow").visible = false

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
		if rotate_in_editor:
			rotation += rotation_speed * delta
		_generate_beam_mesh()
		return

	rotation += rotation_speed * delta

	if is_vibrating:
		vibration_timer += delta
		if vibration_timer >= vibration_duration:
			is_vibrating = false
			vibrating_arm_index = -1
			vibration_timer = 0.0
			vibration_amplitude = 0.0

	_generate_beam_mesh()

var _cached_ep_circle: PackedVector2Array = PackedVector2Array()

func _find_closest_arm(pos: Vector2) -> int:
	var best_idx = 0
	var best_dist = INF
	var center_glob = global_position
	for i in range(laser_count):
		var arm_angle = (float(i) / float(laser_count)) * TAU
		var tip_glob = to_global(Vector2.RIGHT.rotated(arm_angle) * laser_length)
		var closest = Geometry2D.get_closest_point_to_segment(pos, center_glob, tip_glob)
		var d = closest.distance_to(pos)
		if d < best_dist:
			best_dist = d
			best_idx = i
	return best_idx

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

	var center_glob = global_position
	if center_glob.distance_to(curr_pos) <= 4.5:
		_handle_player_collision(tracked_player, _find_closest_arm(curr_pos))
		prev_player_pos = curr_pos
		return

	for i in range(laser_count):
		var arm_angle = (float(i) / float(laser_count)) * TAU
		var local_tip = Vector2.RIGHT.rotated(arm_angle) * laser_length
		var tip_glob = to_global(local_tip)

		var intersect = Geometry2D.segment_intersects_segment(center_glob, tip_glob, prev_player_pos, curr_pos)
		if intersect != null:
			_handle_player_collision(tracked_player, i)
			break

		var closest = Geometry2D.get_closest_point_to_segment(curr_pos, center_glob, tip_glob)
		if closest.distance_to(curr_pos) <= (beam_width * 0.5 + 3.5):
			_handle_player_collision(tracked_player, i)
			break

	prev_player_pos = curr_pos

func _on_body_entered(body: Node2D) -> void:
	if "dead" in body and body.dead:
		return
	if body.is_in_group("player") or body.name.begins_with("Player") or body is CharacterBody2D:
		_handle_player_collision(body, _find_closest_arm(body.global_position))

func _on_area_entered(other_area: Area2D) -> void:
	var parent_body = other_area.get_parent()
	if is_instance_valid(parent_body) and (parent_body.is_in_group("player") or parent_body is CharacterBody2D):
		_handle_player_collision(parent_body, _find_closest_arm(parent_body.global_position))

func _handle_player_collision(player: Node2D, hit_arm: int = -1) -> void:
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
		if hit_arm == -1:
			hit_arm = _find_closest_arm(player.global_position)
		trigger_vibration(hit_arm)
		has_prev_player_pos = false
		if player.has_method("kill"):
			player.kill()
		elif "fsm" in player and is_instance_valid(player.fsm) and "dead" in player.fsm:
			player.fsm.change_state(player.fsm.dead)

func trigger_vibration(arm_idx: int = -1) -> void:
	is_vibrating = true
	vibrating_arm_index = arm_idx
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

func _get_laser_color(base_color: Color) -> Color:
	if color_override.a > 0.001:
		return color_override
	return base_color

func _apply_color(color_key: String, color: Color) -> void:
	var global_node = get_node_or_null("/root/Global")
	var current_s = global_node.current_style if is_instance_valid(global_node) and "current_style" in global_node else "default"
	if current_s == "paper":
		if color_key == "error":
			var eff_col = _get_laser_color(color)
			if eff_col.get_luminance() > 0.72 or (eff_col.s < 0.25 and eff_col.get_luminance() > 0.55):
				eff_col = Color(0.85, 0.16, 0.16, 1.0)
			for outer in outer_beams:
				if is_instance_valid(outer):
					outer.default_color = Color(eff_col.r, eff_col.g, eff_col.b, 0.45)
			for core in core_beams:
				if is_instance_valid(core):
					core.default_color = Color(eff_col.r, eff_col.g, eff_col.b, 0.98)
			for ep in endpoint_nodes:
				if is_instance_valid(ep) and ep.has_node("Core"):
					var c = ep.get_node("Core") as Polygon2D
					if is_instance_valid(c):
						c.color = eff_col
			if is_instance_valid(hub) and hub.has_node("Core"):
				var c = hub.get_node("Core") as Polygon2D
				if is_instance_valid(c):
					c.color = eff_col
		return
	var is_hatch = (current_s == "hatched") or (is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme())

	if current_s == "default":
		if color_key == "error":
			var eff_col = _get_laser_color(color)
			for core in core_beams:
				if is_instance_valid(core):
					core.default_color = eff_col
			for outer in outer_beams:
				if is_instance_valid(outer):
					outer.default_color = eff_col
			if is_instance_valid(hub):
				if hub.has_node("Base"):
					hub.get_node("Base").color = eff_col
				if hub.has_node("Core"):
					hub.get_node("Core").color = eff_col
			for ep in endpoint_nodes:
				if is_instance_valid(ep):
					if ep.has_node("Base"):
						ep.get_node("Base").color = eff_col
					if ep.has_node("Core"):
						ep.get_node("Core").color = eff_col
		return

	if color_key == "error":
		var eff_col = _get_laser_color(color)
		for outer in outer_beams:
			if is_instance_valid(outer):
				var a = 0.95 if is_hatch else 0.5
				outer.default_color = Color(eff_col.r, eff_col.g, eff_col.b, a)
		for core in core_beams:
			if is_instance_valid(core):
				core.default_color = Color(eff_col.r, eff_col.g, eff_col.b, 0.95)
		if is_instance_valid(hub) and hub.has_node("Core"):
			hub.get_node("Core").color = eff_col
		for ep in endpoint_nodes:
			if is_instance_valid(ep) and ep.has_node("Core"):
				ep.get_node("Core").color = eff_col
	elif color_key == "errorExtra":
		if not is_hatch:
			var eff_col = _get_laser_color(color)
			for core in core_beams:
				if is_instance_valid(core):
					core.default_color = Color(eff_col.r, eff_col.g, eff_col.b, 0.95)
	elif color_key == "subAlt":
		if is_instance_valid(hub) and hub.has_node("Base"):
			hub.get_node("Base").color = color
		for ep in endpoint_nodes:
			if is_instance_valid(ep) and ep.has_node("Base"):
				ep.get_node("Base").color = color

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

	var all_emitters: Array[Node2D] = []
	if is_instance_valid(hub):
		all_emitters.append(hub)
	for ep in endpoint_nodes:
		if is_instance_valid(ep):
			all_emitters.append(ep)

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
		for outer in outer_beams:
			if is_instance_valid(outer):
				outer.visible = true
				outer.material = null
				outer.width = maxf(beam_width * 2.2, 2.2)
				outer.default_color = Color(eff_col.r, eff_col.g, eff_col.b, 0.45)
		for core in core_beams:
			if is_instance_valid(core):
				core.visible = true
				core.material = null
				core.width = maxf(beam_width * 1.0, 1.0)
				core.default_color = Color(eff_col.r, eff_col.g, eff_col.b, 0.98)

		var p_base = preload("res://Assets/Textures/Paper/mat_paper_pads.tres")
		var p_core = preload("res://Assets/Textures/Paper/mat_paper_ball.tres")
		for emitter in all_emitters:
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
		for outer in outer_beams:
			if is_instance_valid(outer):
				outer.visible = true
				outer.material = hatch_mat_beam
				outer.width = maxf(beam_width * 1.8, 2.0)
		for core in core_beams:
			if is_instance_valid(core):
				core.visible = false
				core.material = null

		for emitter in all_emitters:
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
		for outer in outer_beams:
			if is_instance_valid(outer):
				outer.visible = false
				outer.material = null
		for core in core_beams:
			if is_instance_valid(core):
				core.visible = true
				core.material = null
				core.width = 1.0

		for emitter in all_emitters:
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
