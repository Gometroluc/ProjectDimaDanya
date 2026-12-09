@tool
class_name SweepingLaser extends Node2D

@export var point_a: Vector2 = Vector2(140, -70):
	set(val):
		point_a = val
		_sync_nodes()
		_update_geometry()

@export var point_b: Vector2 = Vector2(140, 70):
	set(val):
		point_b = val
		_sync_nodes()
		_update_geometry()

@export var sweep_speed: float = 1.0
@export var sweep_time_offset: float = 0.0
@export var max_distance: float = 1200.0
@export var beam_width: float = 1.0:
	set(val):
		beam_width = val
		_update_geometry()

@export var collision_mask: int = 17
@export var preview_in_editor: bool = false
@export var color_override: Color = Color(0, 0, 0, 0):
	set(val):
		color_override = val
		var global_node = get_node_or_null("/root/Global")
		if is_instance_valid(global_node) and not global_node.current_theme_colors.is_empty():
			_update_theme_colors(global_node.current_theme_colors)

@export var max_vibration_amplitude: float = 4.5
@export var vibration_duration: float = 0.4
@export var vibration_frequency: float = 55.0

@onready var marker_a: Marker2D = get_node_or_null("PointA")
@onready var marker_b: Marker2D = get_node_or_null("PointB")
@onready var remote_transform: RemoteTransform2D = get_node_or_null("RemoteTransform2D")
@onready var area: Area2D = get_node_or_null("Area2D")
@onready var collision_shape: CollisionShape2D = get_node_or_null("Area2D/CollisionShape2D")
@onready var laser_canvas: CanvasLayer = get_node_or_null("LaserCanvas")
@onready var visuals: Node2D = get_node_or_null("LaserCanvas/Visuals")
@onready var laser_shadow: Polygon2D = get_node_or_null("LaserCanvas/Visuals/LaserShadow")
@onready var hub: Node2D = get_node_or_null("LaserCanvas/Visuals/Hub")
@onready var beam_outer: Line2D = get_node_or_null("LaserCanvas/Visuals/BeamOuter")
@onready var beam_core: Line2D = get_node_or_null("LaserCanvas/Visuals/BeamCore")
@onready var impact_point: Node2D = get_node_or_null("LaserCanvas/Visuals/ImpactPoint")

var time: float = 0.0
var current_angle: float = 0.0
var current_hit_local: Vector2 = Vector2.ZERO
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

func _ready() -> void:
	add_to_group("hazard")
	add_to_group("laser")
	add_to_group("sweeping_laser")

	_ensure_structure()
	_sync_nodes()
	_update_emitter_shapes()
	_update_geometry()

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

func _sync_nodes() -> void:
	if is_instance_valid(marker_a):
		marker_a.position = point_a
	if is_instance_valid(marker_b):
		marker_b.position = point_b

func _ensure_structure() -> void:
	if not is_instance_valid(remote_transform):
		remote_transform = get_node_or_null("RemoteTransform2D")
		if not is_instance_valid(remote_transform):
			remote_transform = RemoteTransform2D.new()
			remote_transform.name = "RemoteTransform2D"
			add_child(remote_transform)

	if not is_instance_valid(marker_a):
		marker_a = get_node_or_null("PointA")
		if not is_instance_valid(marker_a):
			marker_a = Marker2D.new()
			marker_a.name = "PointA"
			marker_a.position = point_a
			add_child(marker_a)

	if not is_instance_valid(marker_b):
		marker_b = get_node_or_null("PointB")
		if not is_instance_valid(marker_b):
			marker_b = Marker2D.new()
			marker_b.name = "PointB"
			marker_b.position = point_b
			add_child(marker_b)

	if not is_instance_valid(area):
		area = get_node_or_null("Area2D")
		if not is_instance_valid(area):
			area = Area2D.new()
			area.name = "Area2D"
			area.collision_layer = 2
			area.collision_mask = 1
			add_child(area)

	if not is_instance_valid(collision_shape):
		collision_shape = area.get_node_or_null("CollisionShape2D")
		if not is_instance_valid(collision_shape):
			collision_shape = CollisionShape2D.new()
			collision_shape.name = "CollisionShape2D"
			var rect = RectangleShape2D.new()
			rect.resource_local_to_scene = true
			rect.size = Vector2(80, 2.0)
			collision_shape.shape = rect
			area.add_child(collision_shape)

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

	if not is_instance_valid(laser_shadow):
		laser_shadow = visuals.get_node_or_null("LaserShadow")
		if not is_instance_valid(laser_shadow):
			laser_shadow = Polygon2D.new()
			laser_shadow.name = "LaserShadow"
			laser_shadow.color = Color.BLACK
			visuals.add_child(laser_shadow)
	visuals.move_child(laser_shadow, 0)

	if not is_instance_valid(beam_outer):
		beam_outer = visuals.get_node_or_null("BeamOuter")
		if not is_instance_valid(beam_outer):
			beam_outer = Line2D.new()
			beam_outer.name = "BeamOuter"
			beam_outer.begin_cap_mode = Line2D.LINE_CAP_ROUND
			beam_outer.end_cap_mode = Line2D.LINE_CAP_ROUND
			beam_outer.width = 1.5
			beam_outer.default_color = Color(0.917647, 0.2, 0.321569, 0.55)
			visuals.add_child(beam_outer)

	if not is_instance_valid(beam_core):
		beam_core = visuals.get_node_or_null("BeamCore")
		if not is_instance_valid(beam_core):
			beam_core = Line2D.new()
			beam_core.name = "BeamCore"
			beam_core.begin_cap_mode = Line2D.LINE_CAP_ROUND
			beam_core.end_cap_mode = Line2D.LINE_CAP_ROUND
			beam_core.width = 1.0
			beam_core.default_color = Color(1, 0.95, 0.95, 0.95)
			visuals.add_child(beam_core)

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

	if not is_instance_valid(impact_point):
		impact_point = visuals.get_node_or_null("ImpactPoint")
		if not is_instance_valid(impact_point):
			impact_point = Node2D.new()
			impact_point.name = "ImpactPoint"
			visuals.add_child(impact_point)

			var base = Polygon2D.new()
			base.name = "Base"
			base.color = Color(0.12549, 0.168627, 0.313726, 1)
			impact_point.add_child(base)

			var core = Polygon2D.new()
			core.name = "Core"
			core.color = Color(0.917647, 0.2, 0.321569, 1)
			impact_point.add_child(core)

func _update_emitter_shapes() -> void:
	var base_poly = _create_circle_polygon(1.8)
	var core_poly = _create_circle_polygon(0.9)
	for emitter in [hub, impact_point]:
		if is_instance_valid(emitter):
			var base = emitter.get_node_or_null("Base") as Polygon2D
			var core = emitter.get_node_or_null("Core") as Polygon2D
			if is_instance_valid(base):
				base.polygon = base_poly
			if is_instance_valid(core):
				core.polygon = core_poly

func _update_geometry() -> void:
	if not is_inside_tree():
		return
	_update_emitter_shapes()
	var sweep_t = 0.0
	if not Engine.is_editor_hint() or preview_in_editor:
		sweep_t = (sin(time * sweep_speed + sweep_time_offset) + 1.0) * 0.5
	_update_beam_trajectory(sweep_t)
	_generate_beam_mesh()

func _update_beam_trajectory(t: float) -> void:
	var angle_a = point_a.angle()
	var angle_b = point_b.angle()
	var diff = angle_b - angle_a
	while diff > PI:
		diff -= TAU
	while diff < -PI:
		diff += TAU
	current_angle = angle_a + diff * t

	var dir_local = Vector2.from_angle(current_angle)
	var dir_global = dir_local.rotated(global_rotation)
	var origin_global = global_position
	var target_global = origin_global + dir_global * max_distance

	var hit_global = target_global
	var has_hit = false
	var result_collider = null
	if is_inside_tree() and get_world_2d():
		var space_state = get_world_2d().direct_space_state
		if space_state:
			var query = PhysicsRayQueryParameters2D.create(origin_global, target_global, collision_mask)
			query.collide_with_areas = false
			query.collide_with_bodies = true
			var exclude_rids: Array[RID] = []
			if is_instance_valid(tracked_player):
				exclude_rids.append(tracked_player.get_rid())
			else:
				var players = get_tree().get_nodes_in_group("player")
				for p in players:
					if p is CollisionObject2D:
						exclude_rids.append(p.get_rid())
			query.exclude = exclude_rids
			var result = space_state.intersect_ray(query)
			if not result.is_empty():
				hit_global = result.position
				has_hit = true
				result_collider = result.collider

	var global_node = get_node_or_null("/root/Global")
	var is_paper_mode = false
	if is_instance_valid(global_node):
		if "current_style" in global_node and global_node.current_style == "paper":
			is_paper_mode = true
		elif "pixelated" in global_node and not global_node.pixelated:
			is_paper_mode = true

	if is_paper_mode and is_inside_tree():
		var col_nodes = get_tree().get_nodes_in_group("collision_tilemaps")
		if col_nodes.is_empty():
			var root_node = get_tree().current_scene if get_tree() else null
			if is_instance_valid(root_node):
				for child in root_node.find_children("*", "TileMapLayer", true, false):
					if child.name.find("Collision") != -1 and child.visible and not child.get("is_invisible"):
						col_nodes.append(child)

		var vector_closest_u = max_distance
		var vector_hit_pos = target_global
		var vector_has_hit = false

		for col in col_nodes:
			if not is_instance_valid(col) or not (col is TileMapLayer) or not col.visible or col.get("is_invisible"):
				continue
			var loops: Array = []
			if col.has_method("get_boundary_loops"):
				loops = col.get_boundary_loops()
			if loops.is_empty() and "generated_polygons" in col:
				for p in col.generated_polygons:
					if is_instance_valid(p) and p.polygon.size() >= 3:
						loops.append(p.polygon)

			for loop_data in loops:
				var loop: PackedVector2Array = loop_data
				var count = loop.size()
				if count < 3:
					continue
				for i in range(count):
					var pt_a = col.to_global(loop[i])
					var pt_b = col.to_global(loop[(i + 1) % count])
					var seg_v = pt_b - pt_a
					var denom = dir_global.x * seg_v.y - dir_global.y * seg_v.x
					if absf(denom) < 0.00001:
						continue
					var diff_w = pt_a - origin_global
					var u = (diff_w.x * seg_v.y - diff_w.y * seg_v.x) / denom
					var v = (diff_w.x * dir_global.y - diff_w.y * dir_global.x) / denom
					if u > 0.001 and v >= 0.0 and v <= 1.0:
						if u < vector_closest_u:
							vector_closest_u = u
							vector_hit_pos = origin_global + dir_global * u
							vector_has_hit = true

		if vector_has_hit:
			var use_vector = false
			if not has_hit:
				use_vector = true
			elif is_instance_valid(result_collider) and (result_collider is TileMapLayer or result_collider.name.find("Collision") != -1):
				use_vector = true
			elif vector_closest_u < origin_global.distance_to(hit_global):
				use_vector = true

			if use_vector:
				hit_global = vector_hit_pos
				has_hit = true

	current_hit_local = to_local(hit_global)
	if is_instance_valid(collision_shape):
		var length = current_hit_local.length()
		collision_shape.position = current_hit_local * 0.5
		collision_shape.rotation = current_hit_local.angle()
		var rect = collision_shape.shape as RectangleShape2D
		if rect:
			rect.size = Vector2(length, maxf(beam_width + 2.0, 3.5))

	if is_instance_valid(impact_point):
		impact_point.position = current_hit_local
		impact_point.visible = has_hit

func _process(delta: float) -> void:
	time += delta
	if Engine.is_editor_hint():
		if is_instance_valid(marker_a) and marker_a.position != point_a:
			point_a = marker_a.position
			_update_geometry()
		if is_instance_valid(marker_b) and marker_b.position != point_b:
			point_b = marker_b.position
			_update_geometry()
		if not preview_in_editor:
			_update_beam_trajectory(0.0)
			_generate_beam_mesh()
			return

	if is_vibrating:
		vibration_timer += delta
		if vibration_timer >= vibration_duration:
			is_vibrating = false
			vibration_timer = 0.0
			vibration_amplitude = 0.0

	var sweep_t = (sin(time * sweep_speed + sweep_time_offset) + 1.0) * 0.5
	_update_beam_trajectory(sweep_t)
	_generate_beam_mesh()

var _cached_ep_circle: PackedVector2Array = PackedVector2Array()

func _generate_beam_mesh() -> void:
	if not is_instance_valid(beam_core) or not is_instance_valid(beam_outer):
		return

	var current_length = current_hit_local.length()
	if current_length < 0.5:
		beam_core.points = PackedVector2Array()
		beam_outer.points = PackedVector2Array()
		if is_instance_valid(laser_shadow):
			laser_shadow.visible = false
		return

	var segments = clampi(int(current_length / 6.0), 10, 60)
	var dir = current_hit_local.normalized()
	var normal = dir.orthogonal()

	var decay = 0.0
	if is_vibrating:
		var progress = clampf(vibration_timer / vibration_duration, 0.0, 1.0)
		decay = pow(1.0 - progress, 1.8) * vibration_amplitude

	var is_paper = is_instance_valid(Global) and Global.current_style == "paper"
	var is_hatch = is_instance_valid(Global) and ((Global.current_style == "hatched") or (Global.has_method("is_hatch_theme") and Global.is_hatch_theme()))

	var pts = PackedVector2Array()
	for s in range(segments + 1):
		var seg_t = float(s) / float(segments)
		var pt = Vector2.ZERO.lerp(current_hit_local, seg_t)
		var envelope = sin(seg_t * PI)
		var wave = 0.0
		if is_vibrating:
			wave = envelope * sin(vibration_timer * vibration_frequency) * decay
		var idle = 0.0
		if is_paper:
			var sketch_wobble = sin(seg_t * 14.0 + 1.2) * 0.4 + sin(seg_t * 27.0 + 0.5) * 0.25
			var breathe = sin(time * 3.5 + seg_t * PI) * 0.2
			idle = envelope * (sketch_wobble + breathe)
		elif is_hatch:
			var ink_wobble = sin(seg_t * 16.0 + 0.8) * 0.35 + sin(seg_t * 28.0 + 2.1) * 0.2
			var pulse = sin(time * 4.0 + seg_t * PI) * 0.25
			idle = envelope * (ink_wobble + pulse)
		else:
			idle = envelope * sin(seg_t * PI * 2.0 + time * 12.0) * 0.35
		pt += normal * (wave + idle)
		pts.append(pt)

	beam_outer.points = pts
	beam_core.points = pts

	if not is_instance_valid(laser_shadow):
		return

	var ep_offset = Vector2(3.0, 3.0).rotated(-global_rotation)
	var s_width = maxf(beam_width * 2.2, 2.2) if is_paper else (maxf(beam_width * 1.8, 2.0) if is_hatch else maxf(beam_width * 1.6, 1.8))
	var half_w = s_width * 0.5

	if _cached_ep_circle.is_empty():
		_cached_ep_circle = _create_circle_polygon(1.8)

	var hub_poly = PackedVector2Array()
	for pt in _cached_ep_circle:
		hub_poly.append(pt + ep_offset)

	var arm_beam = PackedVector2Array()
	for s in range(pts.size()):
		arm_beam.append(pts[s] + ep_offset + normal * half_w)
	for s in range(pts.size() - 1, -1, -1):
		arm_beam.append(pts[s] + ep_offset - normal * half_w)

	var merged: Array[PackedVector2Array] = [hub_poly]
	merged = Geometry2D.merge_polygons(merged[0], arm_beam)

	if is_instance_valid(impact_point) and impact_point.visible:
		var ep_poly = PackedVector2Array()
		for pt in _cached_ep_circle:
			ep_poly.append(pt + current_hit_local + ep_offset)
		if not merged.is_empty():
			merged = Geometry2D.merge_polygons(merged[0], ep_poly)

	_apply_shadow_polygons(merged)

var _extra_shadow_bands: Array[Polygon2D] = []

func _apply_shadow_polygons(polys: Array[PackedVector2Array]) -> void:
	if not is_instance_valid(laser_shadow):
		return
	if polys.is_empty():
		laser_shadow.visible = false
		return
	laser_shadow.visible = true
	laser_shadow.polygon = polys[0]
	var needed = polys.size() - 1
	while _extra_shadow_bands.size() < needed:
		var extra = Polygon2D.new()
		extra.name = "ExtraHatchBand" + str(_extra_shadow_bands.size() + 1)
		laser_shadow.add_child(extra)
		_extra_shadow_bands.append(extra)
	for i in range(_extra_shadow_bands.size()):
		var extra = _extra_shadow_bands[i]
		if not is_instance_valid(extra):
			continue
		var p_idx = i + 1
		if p_idx < polys.size() and polys[p_idx].size() >= 3:
			extra.visible = true
			extra.polygon = polys[p_idx]
			extra.color = laser_shadow.color
			extra.material = laser_shadow.material
			extra.modulate = laser_shadow.modulate
		else:
			extra.visible = false

func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return

	var sweep_t = (sin(time * sweep_speed + sweep_time_offset) + 1.0) * 0.5
	_update_beam_trajectory(sweep_t)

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

	var origin_glob = global_position
	var hit_glob = to_global(current_hit_local)

	if origin_glob.distance_to(curr_pos) <= 4.5:
		_handle_player_collision(tracked_player)
		prev_player_pos = curr_pos
		return

	var intersect = Geometry2D.segment_intersects_segment(origin_glob, hit_glob, prev_player_pos, curr_pos)
	if intersect != null:
		_handle_player_collision(tracked_player)
		prev_player_pos = curr_pos
		return

	var closest = Geometry2D.get_closest_point_to_segment(curr_pos, origin_glob, hit_glob)
	if closest.distance_to(curr_pos) <= (beam_width * 0.5 + 3.5):
		_handle_player_collision(tracked_player)

	prev_player_pos = curr_pos

func _on_body_entered(body: Node2D) -> void:
	if "dead" in body and body.dead:
		return
	if body.is_in_group("player") or body.name.begins_with("Player") or body is CharacterBody2D:
		_handle_player_collision(body)

func _on_area_entered(other_area: Area2D) -> void:
	if other_area.name == "Hitbox" or other_area.is_in_group("player_hitbox"):
		var p = other_area.get_parent()
		if is_instance_valid(p):
			_handle_player_collision(p)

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
			if is_instance_valid(beam_outer):
				beam_outer.default_color = Color(eff_col.r, eff_col.g, eff_col.b, 0.45)
			if is_instance_valid(beam_core):
				beam_core.default_color = Color(eff_col.r, eff_col.g, eff_col.b, 0.98)
			for emitter in [hub, impact_point]:
				if is_instance_valid(emitter) and emitter.has_node("Core"):
					var c = emitter.get_node("Core") as Polygon2D
					if is_instance_valid(c):
						c.color = eff_col
		return

	var is_hatch = (current_s == "hatched") or (is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme())

	if current_s == "default":
		if color_key == "error":
			var eff_col = _get_laser_color(color)
			if is_instance_valid(beam_outer):
				beam_outer.default_color = Color(eff_col.r, eff_col.g, eff_col.b, 0.4)
			if is_instance_valid(beam_core):
				beam_core.default_color = eff_col
			for emitter in [hub, impact_point]:
				if is_instance_valid(emitter) and emitter.has_node("Core"):
					var c = emitter.get_node("Core") as Polygon2D
					if is_instance_valid(c):
						c.color = eff_col
		elif color_key == "subAlt":
			for emitter in [hub, impact_point]:
				if is_instance_valid(emitter) and emitter.has_node("Base"):
					var b = emitter.get_node("Base") as Polygon2D
					if is_instance_valid(b):
						b.color = color
	elif is_hatch:
		if color_key == "error":
			var eff_col = _get_laser_color(color)
			if is_instance_valid(beam_outer):
				beam_outer.default_color = eff_col
			for emitter in [hub, impact_point]:
				if is_instance_valid(emitter) and emitter.has_node("Core"):
					var c = emitter.get_node("Core") as Polygon2D
					if is_instance_valid(c):
						c.color = eff_col
		elif color_key == "subAlt":
			for emitter in [hub, impact_point]:
				if is_instance_valid(emitter) and emitter.has_node("Base"):
					var b = emitter.get_node("Base") as Polygon2D
					if is_instance_valid(b):
						b.color = color

func _on_hatch_theme_changed(_is_hatch: bool) -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_style" in global_node:
		_update_style(global_node.current_style)

func _update_style(new_style: String) -> void:
	var global_node = get_node_or_null("/root/Global")
	var is_pix = true
	if is_instance_valid(global_node) and "pixelated" in global_node:
		is_pix = global_node.pixelated
	var is_hatch = (new_style == "hatched") or (is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme())
	var current_s = new_style

	var all_emitters: Array[Node2D] = []
	if is_instance_valid(hub):
		all_emitters.append(hub)
	if is_instance_valid(impact_point):
		all_emitters.append(impact_point)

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
		for emitter in all_emitters:
			var base = emitter.get_node_or_null("Base") as Polygon2D
			var core = emitter.get_node_or_null("Core") as Polygon2D
			if is_instance_valid(base):
				base.material = p_base
				base.color = Color(0.88, 0.85, 0.80, 1.0)
			if is_instance_valid(core):
				core.material = p_core
				core.color = eff_col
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

		for emitter in all_emitters:
			var base = emitter.get_node_or_null("Base") as Polygon2D
			var core = emitter.get_node_or_null("Core") as Polygon2D
			if is_instance_valid(base):
				base.material = hatch_mat_base
			if is_instance_valid(core):
				core.material = null

		if is_instance_valid(global_node) and not global_node.current_theme_colors.is_empty():
			_update_theme_colors(global_node.current_theme_colors)
	else:
		if is_instance_valid(laser_shadow):
			laser_shadow.visible = true
			laser_shadow.material = null
			laser_shadow.color = Color.BLACK
			laser_shadow.modulate = Color(0, 0, 0, 0.35)
		if is_instance_valid(beam_outer):
			beam_outer.visible = not is_pix
			beam_outer.material = null
			beam_outer.width = maxf(beam_width * 1.5, 1.5)
		if is_instance_valid(beam_core):
			beam_core.visible = true
			beam_core.material = null
			beam_core.width = 1.0 if is_pix else maxf(beam_width * 0.8, 0.6)

		for emitter in all_emitters:
			var base = emitter.get_node_or_null("Base") as Polygon2D
			var core = emitter.get_node_or_null("Core") as Polygon2D
			if is_instance_valid(base):
				base.material = null
			if is_instance_valid(core):
				core.material = null

		if is_instance_valid(global_node) and not global_node.current_theme_colors.is_empty():
			_update_theme_colors(global_node.current_theme_colors)

	_generate_beam_mesh()
