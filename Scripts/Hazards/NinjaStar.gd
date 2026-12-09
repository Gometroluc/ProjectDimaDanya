@tool
class_name NinjaStar
extends Area2D

@export var velocity: Vector2 = Vector2.ZERO
@export var rot_speed: float = 0.0
@export var destroy_on_wall: bool = false
@export var max_lifetime: float = 5.0
@export var play_sfx: bool = true

var fading: bool = false
var lifetime: float = 0.0
var spin_angle: float = 0.0

var collision_shape: CollisionShape2D = null
var star_canvas: CanvasLayer = null
var visuals: Node2D = null
var shadow_poly: Polygon2D = null
var body_poly: Polygon2D = null

var hatch_body_mat: ShaderMaterial = null
var hatch_shadow_mat: ShaderMaterial = null

func _enter_tree() -> void:
	_setup_nodes()

func _ready() -> void:
	add_to_group("hazards")
	add_to_group("enemy")
	add_to_group("ninja_stars")
	collision_layer = 2
	collision_mask = 3
	_setup_nodes()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)
	if Engine.is_editor_hint():
		update_style()
		return
	if rot_speed == 0.0:
		rot_speed = randf_range(5.5, 9.0) * (1.0 if randf() < 0.5 else -1.0)
	var global_node: Node = null
	if is_inside_tree() and is_instance_valid(get_tree()) and is_instance_valid(get_tree().root):
		global_node = get_tree().root.get_node_or_null("Global")
	if is_instance_valid(global_node):
		if global_node.has_signal("style_changed"):
			global_node.style_changed.connect(func(_st): update_style())
		if global_node.has_signal("hatch_theme_changed"):
			global_node.hatch_theme_changed.connect(func(_h): update_style())
		if global_node.has_signal("theme_color_changed"):
			global_node.theme_color_changed.connect(func(k, _c):
				if k == "error" or k == "main" or k == "bg":
					update_style()
			)
	update_style()
	if is_instance_valid(visuals):
		visuals.scale = Vector2.ZERO
		var in_tw = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		in_tw.tween_property(visuals, "scale", Vector2.ONE, 0.18)
	if play_sfx:
		_play_sfx()

func _setup_nodes() -> void:
	if not is_instance_valid(collision_shape):
		collision_shape = get_node_or_null("CollisionShape2D")
		if not is_instance_valid(collision_shape):
			collision_shape = CollisionShape2D.new()
			var circle = CircleShape2D.new()
			circle.radius = 5.5
			collision_shape.shape = circle
			add_child(collision_shape)

	if not is_instance_valid(star_canvas):
		star_canvas = get_node_or_null("StarCanvas")
		if not is_instance_valid(star_canvas):
			star_canvas = CanvasLayer.new()
			star_canvas.layer = 130
			star_canvas.follow_viewport_enabled = true
			add_child(star_canvas)

	if not is_instance_valid(visuals):
		visuals = star_canvas.get_node_or_null("Visuals")
		if not is_instance_valid(visuals):
			visuals = Node2D.new()
			visuals.name = "Visuals"
			star_canvas.add_child(visuals)

	var pts = _build_star_points(8, 6.2, 3.2)

	if not is_instance_valid(shadow_poly):
		shadow_poly = visuals.get_node_or_null("Shadow")
		if not is_instance_valid(shadow_poly):
			shadow_poly = Polygon2D.new()
			shadow_poly.name = "Shadow"
			visuals.add_child(shadow_poly)
		shadow_poly.polygon = pts
		shadow_poly.position = Vector2(3.0, 3.0)

	if not is_instance_valid(body_poly):
		body_poly = visuals.get_node_or_null("Body")
		if not is_instance_valid(body_poly):
			body_poly = Polygon2D.new()
			body_poly.name = "Body"
			visuals.add_child(body_poly)
		body_poly.polygon = pts
		body_poly.position = Vector2.ZERO

func _build_star_points(spikes: int, outer_r: float, inner_r: float) -> PackedVector2Array:
	var pts = PackedVector2Array()
	for i in range(spikes):
		var a = (float(i) / float(spikes)) * TAU
		var r = outer_r if (i % 2 == 0) else inner_r
		pts.append(Vector2(cos(a) * r, sin(a) * r))
	return pts

func _get_or_create_body_hatch_mat() -> ShaderMaterial:
	if hatch_body_mat == null:
		hatch_body_mat = ShaderMaterial.new()
		hatch_body_mat.shader = preload("res://Shaders/hatch_pattern.gdshader")
		hatch_body_mat.set_shader_parameter("direction", 2)
		hatch_body_mat.set_shader_parameter("stripe_interval", 2)
		hatch_body_mat.set_shader_parameter("transparent_bg", true)
	return hatch_body_mat

func _get_or_create_shadow_hatch_mat() -> ShaderMaterial:
	if hatch_shadow_mat == null:
		hatch_shadow_mat = ShaderMaterial.new()
		hatch_shadow_mat.shader = preload("res://Shaders/hatch_pattern.gdshader")
		hatch_shadow_mat.set_shader_parameter("direction", 2)
		hatch_shadow_mat.set_shader_parameter("stripe_interval", 2)
		hatch_shadow_mat.set_shader_parameter("transparent_bg", true)
	return hatch_shadow_mat

func _get_star_color(style: String, colors: Dictionary) -> Color:
	if style == "paper":
		return Color(0.12, 0.45, 0.90, 1.0)
	var bg_col = colors.get("bg", Color(0.1, 0.1, 0.1, 1.0))
	var sub_alt = colors.get("subAlt", bg_col)
	var lava_col = colors.get("errorExtra", colors.get("colorfulErrorExtra", Color(0.9, 0.2, 0.2, 1.0)))
	var lava2_col = colors.get("colorfulErrorExtra", lava_col)
	var avoids: Array[Color] = [bg_col, sub_alt, lava_col, lava2_col]
	var cand_keys = ["caret", "main", "text", "colorfulError", "error", "sub"]
	var best_col: Color = colors.get("error", Color(0.918, 0.2, 0.322, 1.0))
	var best_score: float = -1.0
	for k in cand_keys:
		if not colors.has(k):
			continue
		var c: Color = colors[k]
		var min_d: float = 999.0
		for a in avoids:
			var dr = c.r - a.r
			var dg = c.g - a.g
			var db = c.b - a.b
			var d = sqrt(dr * dr + dg * dg + db * db)
			if d < min_d:
				min_d = d
		var lum_diff = absf(c.get_luminance() - bg_col.get_luminance())
		var score = min_d + lum_diff * 0.25
		if score > best_score:
			best_score = score
			best_col = c
	var cur_min_d: float = 999.0
	for a in avoids:
		var dr = best_col.r - a.r
		var dg = best_col.g - a.g
		var db = best_col.b - a.b
		var d = sqrt(dr * dr + dg * dg + db * db)
		if d < cur_min_d:
			cur_min_d = d
	if cur_min_d < 0.42:
		var fallbacks: Array[Color] = [
			Color(0.15, 0.42, 0.95, 1.0),
			Color(0.2, 0.88, 0.95, 1.0),
			Color(1.0, 0.82, 0.15, 1.0),
			Color(0.95, 0.25, 0.85, 1.0)
		]
		for fb in fallbacks:
			var min_d: float = 999.0
			for a in avoids:
				var dr = fb.r - a.r
				var dg = fb.g - a.g
				var db = fb.b - a.b
				var d = sqrt(dr * dr + dg * dg + db * db)
				if d < min_d:
					min_d = d
			var lum_diff = absf(fb.get_luminance() - bg_col.get_luminance())
			var score = min_d + lum_diff * 0.25
			if score > best_score:
				best_score = score
				best_col = fb
	return best_col

func _get_shadow_color(colors: Dictionary) -> Color:
	return colors.get("shadow", Color(0.0, 0.0, 0.0, 0.28))

func update_style(style: String = "") -> void:
	if not is_instance_valid(body_poly) or not is_instance_valid(shadow_poly):
		_setup_nodes()
	var global_node: Node = null
	if is_inside_tree() and is_instance_valid(get_tree()) and is_instance_valid(get_tree().root):
		global_node = get_tree().root.get_node_or_null("Global")
	var current_st = style
	if current_st.is_empty():
		if is_instance_valid(global_node) and "current_style" in global_node:
			current_st = global_node.current_style
		else:
			current_st = "default"
	var colors = global_node.current_theme_colors if is_instance_valid(global_node) and "current_theme_colors" in global_node else {}
	var is_paper = (current_st == "paper")
	var is_hatch = (current_st == "hatched") if not style.is_empty() else (is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme())
	var star_col = _get_star_color(current_st, colors)
	var shadow_col = _get_shadow_color(colors)
	if is_instance_valid(body_poly):
		if is_paper:
			body_poly.material = preload("res://Assets/Textures/Paper/mat_paper_ball.tres")
			body_poly.color = star_col
		elif is_hatch:
			body_poly.material = _get_or_create_body_hatch_mat()
			body_poly.color = star_col
		else:
			body_poly.material = null
			body_poly.color = star_col
	if is_instance_valid(shadow_poly):
		if is_hatch and not is_paper:
			shadow_poly.material = _get_or_create_shadow_hatch_mat()
		else:
			shadow_poly.material = null
		shadow_poly.color = shadow_col

var _cached_player: Node2D = null
var _cached_cam: Camera2D = null

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if fading or not is_inside_tree():
		return
	global_position += velocity * delta
	spin_angle += rot_speed * delta
	if is_instance_valid(visuals):
		visuals.global_position = global_position
	if is_instance_valid(body_poly):
		body_poly.rotation = spin_angle
	if is_instance_valid(shadow_poly):
		shadow_poly.rotation = spin_angle
		shadow_poly.position = Vector2(3.0, 3.0)
	if not is_instance_valid(_cached_player):
		var tree = get_tree()
		if is_instance_valid(tree):
			_cached_player = tree.get_first_node_in_group("player")
	if is_instance_valid(_cached_player):
		_check_player_proximity(_cached_player)
	lifetime += delta
	if lifetime >= max_lifetime:
		disappear(0.18)
	elif lifetime > 0.6:
		if not is_instance_valid(_cached_cam):
			_cached_cam = get_viewport().get_camera_2d() if is_instance_valid(get_viewport()) else null
		if is_instance_valid(_cached_cam):
			var center = _cached_cam.get_screen_center_position()
			var vp_size = get_viewport_rect().size if is_instance_valid(get_viewport()) else Vector2(256.0, 144.0)
			if _cached_cam.zoom.x > 0.0 and _cached_cam.zoom.y > 0.0:
				vp_size = Vector2(vp_size.x / _cached_cam.zoom.x, vp_size.y / _cached_cam.zoom.y)
			var half_w = vp_size.x * 0.5 + 8.0
			var half_h = vp_size.y * 0.5 + 8.0
			if absf(global_position.x - center.x) > half_w or absf(global_position.y - center.y) > half_h:
				disappear(0.18)
		else:
			if global_position.distance_to(Vector2.ZERO) > 500.0:
				queue_free()

func _check_player_proximity(player: Node2D) -> void:
	if fading:
		return
	if "dead" in player and player.dead:
		return
	if "is_jumping" in player and player.is_jumping:
		return
	if global_position.distance_to(player.global_position) <= 6.8:
		player.kill()
		disappear(0.16)

func _check_hit_player(target: Node) -> void:
	if fading:
		return
	if is_instance_valid(target) and target.has_method("kill"):
		if ("dead" in target and target.dead) or ("is_jumping" in target and target.is_jumping):
			return
		target.kill()
		disappear(0.16)

func _is_screen_boundary_wall(body: Node2D) -> bool:
	if not is_instance_valid(body):
		return false
	if body.name in ["LeftWall", "RightWall", "TopWall", "BottomWall"]:
		return true
	var p = body.get_parent()
	if is_instance_valid(p):
		if p.name in ["LeftContainer", "RightContainer", "TopContainer", "BottomContainer"]:
			return true
		var gp = p.get_parent()
		if is_instance_valid(gp) and gp.name == "Walls":
			return true
	return false

func _on_body_entered(body: Node2D) -> void:
	if fading:
		return
	if body.is_in_group("player") or body.name == "Player":
		_check_hit_player(body)
		return
	if _is_screen_boundary_wall(body):
		return
	if destroy_on_wall and lifetime > 0.08:
		if body.is_in_group("collision_tilemaps") or body is TileMapLayer or (body.collision_layer & 1) != 0:
			disappear(0.14)

func _on_area_entered(area: Area2D) -> void:
	if fading:
		return
	if area.name == "Hitbox" or (area.get_parent() and area.get_parent().is_in_group("player")):
		_check_hit_player(area.get_parent())

func disappear(duration: float = 0.18) -> void:
	if fading:
		return
	fading = true
	velocity = Vector2.ZERO
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	var tw = create_tween().set_parallel(true).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	if is_instance_valid(visuals):
		tw.tween_property(visuals, "scale", Vector2.ZERO, duration)
		tw.tween_property(visuals, "modulate:a", 0.0, duration)
	tw.chain().tween_callback(queue_free)

func _play_sfx() -> void:
	var stream = preload("res://Assets/Sounds/dash.wav")
	if not stream:
		return
	var p = AudioStreamPlayer.new()
	p.stream = stream
	var jitter = randf_range(0.95, 1.05)
	p.pitch_scale = maxf(0.05, 2.75 * jitter)
	p.volume_db = -11.5
	p.tree_entered.connect(func():
		p.play()
		var tw = p.create_tween().set_parallel(true)
		tw.tween_property(p, "pitch_scale", maxf(0.05, 1.25 * jitter), 0.15).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "volume_db", -17.5, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		p.finished.connect(p.queue_free)
	)
	var parent_node = get_parent()
	if not is_instance_valid(parent_node):
		parent_node = self
	parent_node.add_child.call_deferred(p)
