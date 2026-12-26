class_name InfiniteLevel
extends Node2D

@export var spawn_pads: bool = false

var death_marker_scene: PackedScene = preload("res://Scenes/GameObjects/Environment/death_marker.tscn")
var laser_scene: PackedScene = preload("res://Scenes/GameObjects/Hazards/Laser.tscn")
var rotating_laser_scene: PackedScene = preload("res://Scenes/GameObjects/Hazards/RotatingLaser.tscn")
var exploding_ball_scene: PackedScene = preload("res://Scenes/GameObjects/Hazards/exploding_ball.tscn")
var jump_pad_scene: PackedScene = preload("res://Scenes/GameObjects/Pads/JumpPad.tscn")
var bounce_pad_scene: PackedScene = preload("res://Scenes/GameObjects/Pads/BouncePad.tscn")
var paper_lava_mat = preload("res://Assets/Textures/Paper/mat_paper_lava.tres")
var paper_enemy_mat = preload("res://Assets/Textures/Paper/mat_paper_ball.tres")
var paper_player_mat = preload("res://Assets/Textures/Paper/mat_paper_player.tres")
var hatch_shader = preload("res://Shaders/hatch_pattern.gdshader")
var laser_sfx_stream = preload("res://Assets/Sounds/dash.wav")

var touch_manager_path: PackedScene = preload("res://Scenes/UI/TouchManager.tscn")

@onready var death_markers_container: CanvasLayer = get_node_or_null("DeathMarkers")
@onready var pause_ui: CanvasLayer = $PauseUI

var timer_hud: LevelTimerHUD = null
var complete_ui: LevelCompleteUI = null
var arena_canvas: CanvasLayer = null
var projectiles_canvas: CanvasLayer = null
var popup_canvas: CanvasLayer = null
var pits_root: Node2D = null
var pit_shadow_root: Node2D = null
var telegraphs_root: Node2D = null
var projectiles_root: Node2D = null
var popup_root: Node2D = null
var border_line: Line2D = null
var border_shadow_line: Line2D = null
var hazards_container: Node2D = null

var telegraph_layer_roots: Dictionary = {}
var scene_layer_cache: Dictionary = {}

var survival_time: float = 0.0
var has_started: bool = false
var is_game_over: bool = false
var is_level_completed: bool = false
var _last_milestone_pts: int = 0
var _last_palette_pts: int = 0

var start_prompt_canvas: CanvasLayer = null
var start_prompt_container: Control = null
var start_prompt_label: Label = null
var start_prompt_tween: Tween = null
var _death_audio_tween: Tween = null
var static_jump_pads: Array[Dictionary] = []
var _static_pads_tween: Tween = null

var floor_event_timer: float = 2.4
var ball_event_timer: float = 5.2
var laser_event_timer: float = 9.0
var shard_event_timer: float = 15.5
var pad_event_timer: float = 2.2
var mega_laser_event_timer: float = 30.0
var mega_laser_hazard_quiet_timer: float = 0.0
var bonus_key_event_timer: float = 6.0

var _next_sweep_laser_id: int = 0

var active_pits: Array = []
var active_telegraphs: Array = []
var active_lasers: Array = []
var active_rotating_lasers: Array = []
var active_shards: Array = []
var active_pads: Array = []
var active_ball_previews: Array = []
var active_bonus_keys: Array = []

var lava_hatch_mat: ShaderMaterial = null
var shadow_hatch_mat: ShaderMaterial = null
var shard_hatch_mat: ShaderMaterial = null
var death_shard_hatch_mat: ShaderMaterial = null
var preview_fill_hatch_mat: ShaderMaterial = null
var preview_line_hatch_mat: ShaderMaterial = null
var bonus_key_hatch_mat: ShaderMaterial = null

const ARENA_HALF_W: float = 123.0
const ARENA_HALF_H: float = 67.0
const SHADOW_OPACITY: float = 0.35
const BONUS_KEY_RADIUS: float = 4.4
const BONUS_KEY_POINTS: int = 6
const BONUS_KEY_LIFETIME: float = 8.5
const BIG_BONUS_KEY_RADIUS: float = 6.2
const BIG_BONUS_KEY_POINTS: int = 10
const BIG_BONUS_KEY_CHANCE: float = 0.2
const MUSIC_UNMUFFLE_DURATION: float = 1.0
const MEGA_LASER_WARN_DURATION: float = 2.45
const MEGA_LASER_HAZARD_QUIET_BEFORE: float = 1.5
const MEGA_LASER_HAZARD_QUIET_AFTER_FIRE: float = 1.5

func _ready() -> void:
	_setup_paper_background()
	_setup_arena_layers()
	_collect_static_jump_pads()
	_hide_static_jump_pads()
	_setup_boundary_walls()
	_setup_timer_and_ui()
	_show_start_prompt()
	
	load_touch_manager()

	if scene_file_path and not scene_file_path.is_empty():
		Global.level_path = scene_file_path

	if Global.has_method("play_level_start_transition"):
		Global.play_level_start_transition()

	if Global.has_signal("theme_color_changed"):
		Global.theme_color_changed.connect(_on_theme_color_changed)
	if Global.has_signal("hatch_theme_changed"):
		Global.hatch_theme_changed.connect(_on_hatch_theme_changed)
	if Global.has_signal("style_changed"):
		Global.style_changed.connect(_on_style_changed)

	_refresh_all_visual_styles()
	
	Global.last_game_mode = "infinite"
	Global.save_last_game_mode()

	if Global.death_markers.has(scene_file_path):
		spawn_death_markers()

func _setup_arena_layers() -> void:
	arena_canvas = CanvasLayer.new()
	arena_canvas.name = "ArenaCanvas"
	arena_canvas.layer = 129
	arena_canvas.follow_viewport_enabled = true
	add_child(arena_canvas)
	move_child(arena_canvas, 0)

	border_shadow_line = Line2D.new()
	border_shadow_line.width = 1.5
	border_shadow_line.closed = true
	border_shadow_line.points = PackedVector2Array([
		Vector2(-ARENA_HALF_W + 2.0, -ARENA_HALF_H + 2.0),
		Vector2(ARENA_HALF_W + 2.0, -ARENA_HALF_H + 2.0),
		Vector2(ARENA_HALF_W + 2.0, ARENA_HALF_H + 2.0),
		Vector2(-ARENA_HALF_W + 2.0, ARENA_HALF_H + 2.0)
	])
	border_shadow_line.modulate.a = 0.0
	arena_canvas.add_child(border_shadow_line)

	border_line = Line2D.new()
	border_line.width = 1.5
	border_line.closed = true
	border_line.points = PackedVector2Array([
		Vector2(-ARENA_HALF_W, -ARENA_HALF_H),
		Vector2(ARENA_HALF_W, -ARENA_HALF_H),
		Vector2(ARENA_HALF_W, ARENA_HALF_H),
		Vector2(-ARENA_HALF_W, ARENA_HALF_H)
	])
	border_line.modulate.a = 0.0
	arena_canvas.add_child(border_line)

	pits_root = Node2D.new()
	pits_root.name = "PitsRoot"
	arena_canvas.add_child(pits_root)

	pit_shadow_root = Node2D.new()
	pit_shadow_root.name = "PitShadow"
	pits_root.add_child(pit_shadow_root)

	telegraphs_root = Node2D.new()
	telegraphs_root.name = "TelegraphsRoot"
	arena_canvas.add_child(telegraphs_root)
	telegraph_layer_roots[129] = telegraphs_root

	projectiles_canvas = CanvasLayer.new()
	projectiles_canvas.name = "ProjectilesCanvas"
	projectiles_canvas.layer = 131
	projectiles_canvas.follow_viewport_enabled = true
	add_child(projectiles_canvas)

	projectiles_root = Node2D.new()
	projectiles_root.name = "ProjectilesRoot"
	projectiles_canvas.add_child(projectiles_root)

	popup_canvas = CanvasLayer.new()
	popup_canvas.name = "PopupCanvas"
	popup_canvas.layer = 136
	popup_canvas.follow_viewport_enabled = true
	add_child(popup_canvas)

	popup_root = Node2D.new()
	popup_root.name = "PopupRoot"
	popup_canvas.add_child(popup_root)

	hazards_container = Node2D.new()
	hazards_container.name = "HazardsContainer"
	add_child(hazards_container)

func _get_scene_canvas_layer(packed_scene: PackedScene, fallback_layer: int = 131) -> int:
	if packed_scene == null:
		return fallback_layer
	if scene_layer_cache.has(packed_scene):
		return scene_layer_cache[packed_scene]

	var detected_layer: int = fallback_layer
	var state: SceneState = packed_scene.get_state()
	for node_idx in range(state.get_node_count()):
		var node_type: String = String(state.get_node_type(node_idx))
		if node_type == "CanvasLayer":
			var found_layer: int = 1
			for prop_idx in range(state.get_node_property_count(node_idx)):
				if String(state.get_node_property_name(node_idx, prop_idx)) == "layer":
					found_layer = int(state.get_node_property_value(node_idx, prop_idx))
					break
			detected_layer = found_layer
			break

	scene_layer_cache[packed_scene] = detected_layer
	return detected_layer

func _get_telegraph_root_for_layer(target_layer: int) -> Node2D:
	if telegraph_layer_roots.has(target_layer):
		var existing = telegraph_layer_roots[target_layer]
		if is_instance_valid(existing):
			return existing

	var cl: CanvasLayer = CanvasLayer.new()
	cl.name = "TelegraphsCanvas_%d" % target_layer
	cl.layer = target_layer
	cl.follow_viewport_enabled = true
	add_child(cl)

	var root: Node2D = Node2D.new()
	root.name = "TelegraphsRoot_%d" % target_layer
	cl.add_child(root)

	telegraph_layer_roots[target_layer] = root
	return root

func _setup_boundary_walls() -> void:
	var walls_root = StaticBody2D.new()
	walls_root.name = "ArenaBoundaryWalls"
	walls_root.collision_layer = 17
	walls_root.collision_mask = 0
	add_child(walls_root)

	var thickness: float = 24.0
	var wall_defs = [
		{"pos": Vector2(0.0, -ARENA_HALF_H - thickness * 0.5), "size": Vector2(ARENA_HALF_W * 2.0 + thickness * 2.0, thickness)},
		{"pos": Vector2(0.0, ARENA_HALF_H + thickness * 0.5), "size": Vector2(ARENA_HALF_W * 2.0 + thickness * 2.0, thickness)},
		{"pos": Vector2(-ARENA_HALF_W - thickness * 0.5, 0.0), "size": Vector2(thickness, ARENA_HALF_H * 2.0 + thickness * 2.0)},
		{"pos": Vector2(ARENA_HALF_W + thickness * 0.5, 0.0), "size": Vector2(thickness, ARENA_HALF_H * 2.0 + thickness * 2.0)}
	]
	for wd in wall_defs:
		var col = CollisionShape2D.new()
		var rect = RectangleShape2D.new()
		rect.size = wd["size"]
		col.shape = rect
		col.position = wd["pos"]
		walls_root.add_child(col)

func _setup_timer_and_ui() -> void:
	if not timer_hud:
		var timer_scene: PackedScene = preload("res://Scenes/UI/LevelTimerHUD.tscn")
		timer_hud = timer_scene.instantiate()
		add_child(timer_hud)
		timer_hud.set_points(0)

	if not complete_ui:
		var complete_scene: PackedScene = preload("res://Scenes/UI/LevelCompleteUI.tscn")
		complete_ui = complete_scene.instantiate()
		add_child(complete_ui)

func _get_lava_hatch_mat() -> ShaderMaterial:
	if lava_hatch_mat == null:
		lava_hatch_mat = ShaderMaterial.new()
		lava_hatch_mat.shader = hatch_shader
		lava_hatch_mat.set_shader_parameter("direction", 2)
		lava_hatch_mat.set_shader_parameter("stripe_interval", 4)
		lava_hatch_mat.set_shader_parameter("transparent_bg", true)
	return lava_hatch_mat

func _get_shadow_hatch_mat() -> ShaderMaterial:
	if shadow_hatch_mat == null:
		shadow_hatch_mat = ShaderMaterial.new()
		shadow_hatch_mat.shader = hatch_shader
		shadow_hatch_mat.set_shader_parameter("direction", 2)
		shadow_hatch_mat.set_shader_parameter("stripe_interval", 2)
		shadow_hatch_mat.set_shader_parameter("transparent_bg", true)
	return shadow_hatch_mat

func _get_shard_hatch_mat() -> ShaderMaterial:
	if shard_hatch_mat == null:
		shard_hatch_mat = ShaderMaterial.new()
		shard_hatch_mat.shader = hatch_shader
		shard_hatch_mat.set_shader_parameter("direction", 2)
		shard_hatch_mat.set_shader_parameter("stripe_interval", 2)
		shard_hatch_mat.set_shader_parameter("transparent_bg", true)
	return shard_hatch_mat

func _get_death_shard_hatch_mat() -> ShaderMaterial:
	if death_shard_hatch_mat == null:
		death_shard_hatch_mat = ShaderMaterial.new()
		death_shard_hatch_mat.shader = hatch_shader
		death_shard_hatch_mat.set_shader_parameter("direction", 1)
		death_shard_hatch_mat.set_shader_parameter("stripe_interval", 2)
		death_shard_hatch_mat.set_shader_parameter("transparent_bg", true)
	return death_shard_hatch_mat

func _get_preview_fill_hatch_mat() -> ShaderMaterial:
	if preview_fill_hatch_mat == null:
		preview_fill_hatch_mat = ShaderMaterial.new()
		preview_fill_hatch_mat.shader = hatch_shader
		preview_fill_hatch_mat.set_shader_parameter("direction", 3)
		preview_fill_hatch_mat.set_shader_parameter("stripe_interval", 5)
		preview_fill_hatch_mat.set_shader_parameter("transparent_bg", true)
	return preview_fill_hatch_mat

func _get_preview_line_hatch_mat() -> ShaderMaterial:
	if preview_line_hatch_mat == null:
		preview_line_hatch_mat = ShaderMaterial.new()
		preview_line_hatch_mat.shader = hatch_shader
		preview_line_hatch_mat.set_shader_parameter("direction", 2)
		preview_line_hatch_mat.set_shader_parameter("stripe_interval", 2)
		preview_line_hatch_mat.set_shader_parameter("transparent_bg", true)
	return preview_line_hatch_mat

func _get_bonus_key_hatch_mat() -> ShaderMaterial:
	if bonus_key_hatch_mat == null:
		bonus_key_hatch_mat = ShaderMaterial.new()
		bonus_key_hatch_mat.shader = hatch_shader
		bonus_key_hatch_mat.set_shader_parameter("direction", 3)
		bonus_key_hatch_mat.set_shader_parameter("stripe_interval", 2)
		bonus_key_hatch_mat.set_shader_parameter("transparent_bg", true)
	return bonus_key_hatch_mat

func _is_paper_style() -> bool:
	return "current_style" in Global and Global.current_style == "paper"

func _is_hatch_style() -> bool:
	return ("current_style" in Global and Global.current_style == "hatched") or (Global.has_method("is_hatch_theme") and Global.is_hatch_theme())

func _get_paper_lava_color(base_color: Color) -> Color:
	var c = base_color
	c.s = clampf(c.s * 0.65, 0.0, 1.0)
	c = c.lightened(0.25)
	return c

func _get_hazard_color() -> Color:
	if _is_paper_style():
		return Color(0.85, 0.22, 0.18, 1.0)
	return Global.current_theme_colors.get("error", Color("#f92672"))

func _get_lava_color() -> Color:
	var base_err = Global.current_theme_colors.get("errorExtra", Color("#ea3352"))
	if _is_paper_style():
		return _get_paper_lava_color(base_err)
	return base_err

func _get_shadow_color() -> Color:
	if _is_hatch_style() and not _is_paper_style():
		return Color.BLACK
	return Color(0.0, 0.0, 0.0, SHADOW_OPACITY)

func _get_sub_color() -> Color:
	if _is_paper_style():
		return Color(0.25, 0.23, 0.30, 0.55)
	return Global.current_theme_colors.get("sub", Color("#666666"))

func _get_player_color() -> Color:
	var player: Node = get_tree().get_first_node_in_group("player") if get_tree() else null
	if is_instance_valid(player):
		if "player_color" in player and player.get("player_color") is Color:
			return player.get("player_color")
		if not _is_paper_style() and "visuals" in player and is_instance_valid(player.get("visuals")):
			var vis_node: Node = player.get("visuals")
			for child in vis_node.get_children():
				if child is Polygon2D and child.visible:
					return child.color
	return Global.current_theme_colors.get("main", Color.WHITE)

func _is_point_in_or_near_pit(pt: Vector2, extra_margin: float = 16.0) -> bool:
	for p in active_pits:
		var phase: String = p["phase"]
		if phase == "closing" and p["open_ratio"] < 0.25:
			continue
		var center: Vector2 = p["center"]
		var r_est: float = p.get("bound_radius", 32.0) + extra_margin
		if pt.distance_to(center) <= r_est:
			return true
		var full_pts: PackedVector2Array = p.get("full_pts", PackedVector2Array())
		if full_pts.size() >= 3:
			var local_pt = pt - center
			var expanded = Geometry2D.offset_polygon(full_pts, extra_margin)
			if not expanded.is_empty() and Geometry2D.is_point_in_polygon(local_pt, expanded[0]):
				return true
			if Geometry2D.is_point_in_polygon(local_pt, full_pts):
				return true
	return false

func _has_trench_pit() -> bool:
	for p in active_pits:
		var sp: Dictionary = p.get("shape_params", {})
		if sp.get("kind", "") == "trench":
			return true
	return false

func _is_screen_sweep_active() -> bool:
	for tg in active_telegraphs:
		if tg.get("is_screen_sweep", false):
			return true
	for l in active_lasers:
		if l.get("is_screen_sweep", false):
			return true
	return false

func _is_near_static_jump_pad(pt: Vector2, min_dist: float = 30.0) -> bool:
	if not is_instance_valid(jump_pad_scene):
		return false

	var scene_root = get_tree().current_scene
	if not is_instance_valid(scene_root):
		return false

	var static_pads = scene_root.find_children("*", "Node2D", true, false)

	for pad in static_pads:
		if not is_instance_valid(pad):
			continue

		# Only consider instances of the regular jump pad scene.
		if pad.scene_file_path != jump_pad_scene.resource_path:
			continue

		# Ignore dynamically spawned pads.
		if is_instance_valid(hazards_container):
			if pad == hazards_container or hazards_container.is_ancestor_of(pad):
				continue

		var pad_pos = to_local(pad.global_position)

		if pt.distance_to(pad_pos) < min_dist:
			return true

	return false

func _collect_static_jump_pads() -> void:
	static_jump_pads.clear()
	if not is_instance_valid(jump_pad_scene):
		return

	var pad_scene_path: String = jump_pad_scene.resource_path
	# Search from self rather than get_tree().current_scene so this works safely during _ready()
	for node in find_children("*", "Node2D", true, false):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		if node.scene_file_path != pad_scene_path:
			continue
		if is_instance_valid(hazards_container) and (node == hazards_container or hazards_container.is_ancestor_of(node)):
			continue

		var pad := node as Node2D
		var visual_entries: Array[Dictionary] = []
		for child in pad.get_children():
			if child is CanvasItem and not (child is CollisionShape2D) and not (child is CollisionPolygon2D):
				visual_entries.append({"node": child, "base_alpha": child.modulate.a})
			elif child is CanvasLayer:
				for layer_child in child.get_children():
					if layer_child is CanvasItem:
						visual_entries.append({"node": layer_child, "base_alpha": layer_child.modulate.a})

		var area_entries: Array[Dictionary] = []
		if pad is Area2D:
			var a := pad as Area2D
			area_entries.append({
				"node": a,
				"base_monitoring": a.monitoring,
				"base_monitorable": a.monitorable
			})
		for child in pad.find_children("*", "Area2D", true, false):
			if child is Area2D:
				var a := child as Area2D
				area_entries.append({
					"node": a,
					"base_monitoring": a.monitoring,
					"base_monitorable": a.monitorable
				})

		static_jump_pads.append({
			"node": pad,
			"visuals": visual_entries,
			"areas": area_entries
		})

func _hide_static_jump_pads() -> void:
	if _static_pads_tween and _static_pads_tween.is_valid():
		_static_pads_tween.kill()

	for entry in static_jump_pads:
		if not is_instance_valid(entry["node"]):
			continue
		for v_entry in entry["visuals"]:
			var v = v_entry["node"]
			if is_instance_valid(v):
				v.modulate.a = 0.0
		for a_entry in entry["areas"]:
			var a = a_entry["node"]
			if is_instance_valid(a):
				a.set_deferred("monitoring", false)
				a.set_deferred("monitorable", false)

func _reveal_static_jump_pads() -> void:
	if _static_pads_tween and _static_pads_tween.is_valid():
		_static_pads_tween.kill()
	_static_pads_tween = null

	for entry in static_jump_pads:
		if not is_instance_valid(entry["node"]):
			continue
		for a_entry in entry["areas"]:
			var a = a_entry["node"]
			if is_instance_valid(a):
				a.set_deferred("monitoring", bool(a_entry["base_monitoring"]))
				a.set_deferred("monitorable", bool(a_entry["base_monitorable"]))
		for v_entry in entry["visuals"]:
			var v = v_entry["node"]
			if is_instance_valid(v):
				if _static_pads_tween == null:
					_static_pads_tween = create_tween().set_parallel(true)
				_static_pads_tween.tween_property(v, "modulate:a", float(v_entry["base_alpha"]), 0.45) \
					.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _is_position_crowded(pt: Vector2, min_pit_dist: float = 18.0, min_ball_dist: float = 34.0, min_laser_dist: float = 18.0, min_pad_dist: float = 20.0) -> bool:
	if min_pit_dist > 0.0 and _is_point_in_or_near_pit(pt, min_pit_dist):
		return true

	for tg in active_telegraphs:
		var t_type: String = tg["type"]
		if t_type == "ball_preview" and min_ball_dist > 0.0:
			if pt.distance_to(tg["dest"]) < min_ball_dist:
				return true
		elif (t_type == "snap_laser" or t_type == "sweep_laser") and min_laser_dist > 0.0:
			var closest = Geometry2D.get_closest_point_to_segment(pt, tg["pa"], tg["pb"])
			if pt.distance_to(closest) < min_laser_dist:
				return true
		elif t_type == "rot_laser" and min_laser_dist > 0.0:
			if pt.distance_to(tg["pos"]) < (tg["arm_len"] + min_laser_dist * 0.5):
				return true
		elif t_type == "pad_preview" and min_pad_dist > 0.0:
			if pt.distance_to(tg["pos"]) < min_pad_dist:
				return true

	if min_ball_dist > 0.0:
		for b in get_tree().get_nodes_in_group("exploding_ball"):
			if is_instance_valid(b) and not ("is_exploded" in b and b.is_exploded):
				if pt.distance_to(b.global_position) < min_ball_dist:
					return true

	if min_laser_dist > 0.0:
		for l in active_lasers:
			var closest = Geometry2D.get_closest_point_to_segment(pt, l["pa"], l["pb"])
			if pt.distance_to(closest) < min_laser_dist:
				return true
		for rl in active_rotating_lasers:
			var node = rl["node"]
			if is_instance_valid(node):
				if pt.distance_to(node.global_position) < (node.laser_length + min_laser_dist * 0.5):
					return true

	if min_pad_dist > 0.0:
		for p in active_pads:
			var node = p["node"]
			if is_instance_valid(node):
				if pt.distance_to(node.global_position) < min_pad_dist:
					return true

	for bk in active_bonus_keys:
		var bk_root = bk.get("root", null)
		if is_instance_valid(bk_root) and pt.distance_to(bk_root.position) < 18.0:
			return true

	return false

func _process(delta: float) -> void:
	if is_game_over or is_level_completed:
		return

	var player = get_tree().get_first_node_in_group("player")

	if not has_started:
		if is_instance_valid(player) and "velocity" in player:
			if player.velocity.length_squared() > 1.0 or Input.is_action_just_pressed("dash") or Input.is_action_just_pressed("change_dir"):
				_begin_infinite_run()
		return

	survival_time += delta
	var pts: int = int(floor(survival_time))
	if is_instance_valid(timer_hud):
		timer_hud.set_points(pts)
	if pts >= _last_milestone_pts + 10:
		_last_milestone_pts = (pts / 10) * 10
		_play_sfx_sweep(2.55, 2.85, 0.06, -20.5, Tween.TRANS_QUAD, Tween.EASE_OUT)

	var ramp: float = 1.0 - exp(-survival_time / 105.0)
	var diff: float = 1.0 + 2.8 * (1.0 - exp(-survival_time / 100.0))
	
	if pts >= _last_palette_pts + 20:
		_last_palette_pts = (pts / 20) * 20
		Global.pick_random_theme(false, Global.INFINITE_THEME_TRANSITION_DURATION)

	if mega_laser_hazard_quiet_timer > 0.0:
		mega_laser_hazard_quiet_timer = maxf(0.0, mega_laser_hazard_quiet_timer - delta)

	mega_laser_event_timer -= delta
	if mega_laser_event_timer <= 0.0:
		if _has_trench_pit():
			mega_laser_event_timer = 1.0
		else:
			_spawn_screen_sweep_laser_event(ramp, player)
			mega_laser_event_timer = randf_range(28.0, 34.0)

	var block_other_hazards: bool = (
		mega_laser_hazard_quiet_timer > 0.0
		or mega_laser_event_timer <= MEGA_LASER_HAZARD_QUIET_BEFORE
		or _is_screen_sweep_active()
)
	floor_event_timer -= delta
	if floor_event_timer <= 0.0:
		if block_other_hazards:
			floor_event_timer = randf_range(0.35, 0.85)
		else:
			_spawn_floor_opening(diff, ramp, player)
			var base_cd = lerpf(6.0, 1.85, ramp)
			floor_event_timer = base_cd * randf_range(0.88, 1.15)

	ball_event_timer -= delta
	if ball_event_timer <= 0.0:
		if block_other_hazards:
			ball_event_timer = randf_range(0.55, 1.10)
		else:
			_spawn_exploding_ball_wave(diff, ramp, player)
			var base_cd = lerpf(6.6, 1.95, ramp)
			ball_event_timer = base_cd * randf_range(0.86, 1.16)

	laser_event_timer -= delta
	if laser_event_timer <= 0.0:
		if block_other_hazards:
			laser_event_timer = randf_range(0.75, 1.35)
		else:
			_spawn_laser_hazard(diff, ramp, player)
			var base_cd = lerpf(6.4, 1.75, ramp)
			laser_event_timer = base_cd * randf_range(0.86, 1.18)

	shard_event_timer -= delta
	if shard_event_timer <= 0.0:
		if block_other_hazards:
			shard_event_timer = randf_range(0.45, 1.05)
		else:
			_spawn_incoming_shard_wave(diff, ramp, player)
			var base_cd = lerpf(6.2, 1.70, ramp)
			shard_event_timer = base_cd * randf_range(0.86, 1.18)

	if spawn_pads:
		pad_event_timer -= delta
		if pad_event_timer <= 0.0:
			_spawn_helpful_pad()
			pad_event_timer = randf_range(2.8, 4.3)

	bonus_key_event_timer -= delta
	if bonus_key_event_timer <= 0.0:
		_spawn_bonus_key(player)
		bonus_key_event_timer = randf_range(7.0, 11.0)

	_update_pits(delta, player)
	_update_telegraphs(delta)
	_update_active_lasers(delta)
	_update_active_rotating_lasers(delta)
	_update_active_shards(delta, player)
	_update_active_pads(delta)
	_update_active_bonus_keys(delta, player)

func _unhandled_input(event: InputEvent) -> void:
	if not has_started and not is_game_over and not is_level_completed:
		if get_tree().paused:
			return
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and (event.keycode == KEY_ESCAPE or event.keycode == KEY_P)):
			return
		if (event is InputEventKey and event.pressed and not event.echo) \
			or (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventJoypadButton and event.pressed):
			_begin_infinite_run()
			get_viewport().set_input_as_handled()

func _begin_infinite_run() -> void:
	if has_started:
		return
	has_started = true
	_fade_out_start_prompt()
	_play_run_start_sfx()
	if spawn_pads:
		_spawn_helpful_pad()
	if is_instance_valid(border_line) and is_instance_valid(border_shadow_line):
		var tw = create_tween().set_parallel(true)
		tw.tween_property(border_line, "modulate:a", 0.55, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(border_shadow_line, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_reveal_static_jump_pads()

func _spawn_floor_opening(diff: float, ramp: float, player: Node2D) -> void:
	var max_pits = 1 if survival_time < 16.0 else (2 if survival_time < 42.0 else (3 if survival_time < 80.0 else 4))
	if active_pits.size() >= max_pits:
		return

	var roll = randf()
	var kind = "poly"
	if survival_time > 32.0 and roll < 0.20 and not _is_screen_sweep_active():
		kind = "trench"
	elif roll < 0.68:
		kind = "poly"
	else:
		kind = "quad"

	var size_scale = lerpf(0.76, 1.08, ramp) * 1.18
	var half_size = Vector2(randf_range(21.0, 32.0), randf_range(16.0, 25.0)) * size_scale
	var radius = randf_range(20.0, 30.0) * size_scale
	var split_vertical = randf() < 0.5
	var bound_radius = radius if kind == "poly" else half_size.length()

	var center = Vector2.ZERO
	var found_spot = false
	for attempt in range(14):
		var cand = Vector2(randf_range(-78.0, 78.0), randf_range(-38.0, 38.0))
		if attempt < 4 and is_instance_valid(player) and randf() < lerpf(0.20, 0.44, ramp):
			cand = player.global_position + Vector2(randf_range(-32.0, 32.0), randf_range(-24.0, 24.0))
			cand.x = clampf(cand.x, -82.0, 82.0)
			cand.y = clampf(cand.y, -40.0, 40.0)
		if not _is_position_crowded(cand, bound_radius + 14.0, 32.0, 14.0, 22.0):
			center = cand
			found_spot = true
			break
	if not found_spot:
		center = Vector2(randf_range(-78.0, 78.0), randf_range(-38.0, 38.0))

	var base_vertices = PackedVector2Array()
	if kind == "poly":
		var sides = [4, 5, 6, 7][randi() % 4]
		var rot_offset = randf_range(0.0, TAU)
		var aspect = Vector2(randf_range(0.88, 1.22), randf_range(0.86, 1.16))
		var angles: Array[float] = []
		for i in range(sides):
			var base_a = rot_offset + (float(i) / float(sides)) * TAU
			var jitter_a = base_a + randf_range(-0.14, 0.14) * (TAU / float(sides))
			angles.append(jitter_a)
		angles.sort()
		for a in angles:
			var r_mult = randf_range(0.86, 1.14)
			var pt = Vector2(cos(a) * radius * r_mult * aspect.x, sin(a) * radius * r_mult * aspect.y)
			base_vertices.append(pt)
	elif kind == "quad":
		var hx = half_size.x
		var hy = half_size.y
		var skew_x = randf_range(-6.0, 6.0)
		var skew_y = randf_range(-5.0, 5.0)
		base_vertices = PackedVector2Array([
			Vector2(-hx + skew_x, -hy),
			Vector2(hx + skew_x, -hy + skew_y),
			Vector2(hx - skew_x, hy),
			Vector2(-hx - skew_x, hy - skew_y)
		])
	elif kind == "trench":
		if split_vertical:
			center = Vector2(clampf(center.x, -74.0, 74.0), 0.0)
			half_size = Vector2(randf_range(14.0, 19.0) * 1.18, ARENA_HALF_H - 3.0)
		else:
			center = Vector2(0.0, clampf(center.y, -38.0, 38.0))
			half_size = Vector2(ARENA_HALF_W - 3.0, randf_range(13.0, 17.0) * 1.18)
		var hx = half_size.x
		var hy = half_size.y
		base_vertices = PackedVector2Array([
			Vector2(-hx, -hy),
			Vector2(hx, -hy),
			Vector2(hx, hy),
			Vector2(-hx, hy)
		])
		bound_radius = minf(hx, hy) + 10.0

	var hull = Geometry2D.convex_hull(base_vertices)
	if hull.size() >= 4:
		hull.remove_at(hull.size() - 1)
		base_vertices = hull

	var warn_dur = clampf(2.15 - (diff - 1.0) * 0.16, 1.20, 2.15)
	var open_dur = 0.28
	var hold_dur = clampf(3.0 + (diff - 1.0) * 0.40, 3.0, 4.8)
	var close_dur = 0.42

	var root = Node2D.new()
	root.position = center
	pits_root.add_child(root)

	var shape_params = {
		"kind": kind,
		"base_vertices": base_vertices,
		"half_size": half_size,
		"split_vertical": split_vertical
	}

	var warn_poly = Polygon2D.new()
	var full_pts = _build_pit_polygon(shape_params, 1.0)
	warn_poly.polygon = full_pts
	root.add_child(warn_poly)

	var warn_outline = Line2D.new()
	warn_outline.width = 1.0
	warn_outline.closed = true
	warn_outline.points = full_pts
	root.add_child(warn_outline)

	var lava_poly = Polygon2D.new()
	lava_poly.visible = false
	root.add_child(lava_poly)

	var rim_poly = Polygon2D.new()
	rim_poly.visible = false
	root.add_child(rim_poly)

	var pit_data = {
		"root": root,
		"shape_params": shape_params,
		"center": center,
		"bound_radius": bound_radius,
		"full_pts": full_pts,
		"phase": "warn",
		"timer": 0.0,
		"warn_dur": warn_dur,
		"open_dur": open_dur,
		"hold_dur": hold_dur,
		"close_dur": close_dur,
		"open_ratio": 0.0,
		"current_pts": PackedVector2Array(),
		"warn_poly": warn_poly,
		"warn_outline": warn_outline,
		"lava_poly": lava_poly,
		"rim_poly": rim_poly,
		"kill_poly": PackedVector2Array()
	}
	_style_pit_nodes(pit_data)
	active_pits.append(pit_data)
	_play_sfx_sweep(0.46, 0.28, 0.20, -16.5)

func _build_pit_polygon(sp: Dictionary, ratio: float) -> PackedVector2Array:
	var r = clampf(ratio, 0.02, 1.0)
	var kind: String = sp["kind"]
	var base_verts: PackedVector2Array = sp["base_vertices"]
	var pts = PackedVector2Array()
	if kind == "poly":
		for v in base_verts:
			pts.append(v * r)
		return pts
	else:
		var split_vertical: bool = sp["split_vertical"]
		var sx = r if split_vertical else 1.0
		var sy = 1.0 if split_vertical else r
		for v in base_verts:
			pts.append(Vector2(v.x * sx, v.y * sy))
		return pts

func _style_pit_nodes(p: Dictionary) -> void:
	var haz_col = _get_hazard_color()
	var is_paper = _is_paper_style()
	var is_hatch = _is_hatch_style() and not is_paper
	var pit_warn_col = _get_lava_color() if is_paper else haz_col
	var pit_line_col = haz_col.lerp(pit_warn_col, 0.35) if is_paper else haz_col
	var warn_poly = p["warn_poly"]
	var warn_outline = p["warn_outline"]
	var lava_poly = p["lava_poly"]
	var rim_poly = p["rim_poly"]

	if is_instance_valid(warn_poly):
		if is_paper:
			warn_poly.material = null
			warn_poly.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			warn_poly.color = Color(pit_warn_col.r, pit_warn_col.g, pit_warn_col.b, 0.44)
		elif is_hatch:
			warn_poly.material = _get_preview_fill_hatch_mat()
			warn_poly.color = Color(haz_col.r, haz_col.g, haz_col.b, 0.42)
		else:
			warn_poly.material = null
			warn_poly.color = Color(haz_col.r, haz_col.g, haz_col.b, 0.14)
	if is_instance_valid(warn_outline):
		warn_outline.width = 1.0
		if is_paper:
			warn_outline.material = null
			warn_outline.joint_mode = Line2D.LINE_JOINT_SHARP
			warn_outline.sharp_limit = 3.0
			warn_outline.begin_cap_mode = Line2D.LINE_CAP_NONE
			warn_outline.end_cap_mode = Line2D.LINE_CAP_NONE
			warn_outline.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			warn_outline.default_color = Color(pit_line_col.r, pit_line_col.g, pit_line_col.b, 0.95)
		elif is_hatch:
			warn_outline.material = _get_preview_line_hatch_mat()
			warn_outline.joint_mode = Line2D.LINE_JOINT_ROUND
			warn_outline.default_color = Color(haz_col.r, haz_col.g, haz_col.b, 0.90)
		else:
			warn_outline.material = null
			warn_outline.joint_mode = Line2D.LINE_JOINT_ROUND
			warn_outline.default_color = Color(haz_col.r, haz_col.g, haz_col.b, 0.78)

	if is_instance_valid(lava_poly):
		if is_paper:
			lava_poly.material = paper_lava_mat
			lava_poly.color = _get_lava_color()
		elif _is_hatch_style():
			lava_poly.material = _get_lava_hatch_mat()
			lava_poly.color = _get_lava_color()
		else:
			lava_poly.material = null
			lava_poly.color = _get_lava_color()

	if is_instance_valid(rim_poly):
		var sh_mat = _get_shadow_hatch_mat() if is_hatch else null
		var sh_col = _get_shadow_color()
		rim_poly.material = sh_mat
		rim_poly.color = sh_col
		for c in rim_poly.get_children():
			if c is Polygon2D:
				c.material = sh_mat
				c.color = sh_col

func _style_telegraph_node(node: Node) -> void:
	if not is_instance_valid(node):
		return
	var is_pad = node.has_meta("is_pad_preview")
	var is_paper = _is_paper_style()
	var is_hatch = _is_hatch_style() and not is_paper
	var fill_mat = null if (is_paper or is_pad) else (_get_preview_fill_hatch_mat() if is_hatch else null)
	var line_mat = null if (is_paper or is_pad) else (_get_preview_line_hatch_mat() if is_hatch else null)
	if not is_pad and is_paper:
		fill_mat = paper_lava_mat
		line_mat = paper_enemy_mat
	for child in node.get_children():
		if child is Line2D:
			child.width = float(child.get_meta("base_width")) if child.has_meta("base_width") else 1.0
			child.material = line_mat
			if is_paper or is_pad:
				child.joint_mode = Line2D.LINE_JOINT_SHARP
				child.sharp_limit = 3.0
				child.begin_cap_mode = Line2D.LINE_CAP_NONE
				child.end_cap_mode = Line2D.LINE_CAP_NONE
				child.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			else:
				child.joint_mode = Line2D.LINE_JOINT_ROUND
				child.begin_cap_mode = Line2D.LINE_CAP_ROUND
				child.end_cap_mode = Line2D.LINE_CAP_ROUND
		elif child is Polygon2D:
			if child.name == "PreviewFill":
				child.material = fill_mat
			else:
				child.material = line_mat

func _build_sketched_segment(pa: Vector2, pb: Vector2, phase: float = 0.0) -> PackedVector2Array:
	if not _is_paper_style():
		return PackedVector2Array([pa, pb])
	var pts = PackedVector2Array()
	var segs = 12
	var normal = (pb - pa).normalized().orthogonal()
	for i in range(segs + 1):
		var u = float(i) / float(segs)
		var pt = pa.lerp(pb, u)
		var env = sin(u * PI)
		var wobble = sin(u * 14.0 + 1.2 + phase) * 0.42 + sin(u * 27.0 + 0.5 - phase * 0.7) * 0.24
		pts.append(pt + normal * (env * wobble))
	return pts
	
func is_point_in_lava(world_pos: Vector2) -> bool:
	if is_game_over or is_level_completed:
		return false
	for p in active_pits:
		if float(p.get("open_ratio", 0.0)) <= 0.42:
			continue
		var kill_poly: PackedVector2Array = p.get("kill_poly", PackedVector2Array())
		if kill_poly.size() >= 3:
			var local_pt: Vector2 = world_pos - p["center"]
			if Geometry2D.is_point_in_polygon(local_pt, kill_poly):
				return true
	return false

func _update_pits(delta: float, player: Node2D) -> void:
	var is_paper = _is_paper_style()
	var is_hatch = _is_hatch_style() and not is_paper

	for i in range(active_pits.size() - 1, -1, -1):
		var p = active_pits[i]
		p["timer"] += delta
		var phase: String = p["phase"]
		var t: float = p["timer"]

		if phase == "warn":
			var progress = clampf(t / p["warn_dur"], 0.0, 1.0)
			var opp = lerpf(0.18, 1.0, pow(progress, 1.6))
			var pulse = 0.5 + (0.2 + 0.3 * progress) * sin(t * (7.0 + progress * 22.0))
			var haz_col = _get_hazard_color()
			var fill_col = _get_lava_color() if is_paper else haz_col
			var line_col = haz_col.lerp(fill_col, 0.35) if is_paper else haz_col
			var fill_a = (lerpf(0.28, 0.64, pulse) if is_paper else (lerpf(0.24, 0.65, pulse) if is_hatch else lerpf(0.08, 0.26, pulse))) * opp
			var out_a = (lerpf(0.52, 0.98, pulse) if is_paper else (lerpf(0.48, 1.0, pulse) if is_hatch else lerpf(0.35, 0.95, pulse))) * opp
			p["warn_poly"].color = Color(fill_col.r, fill_col.g, fill_col.b, fill_a)
			p["warn_outline"].default_color = Color(line_col.r, line_col.g, line_col.b, out_a)
			if t >= p["warn_dur"]:
				p["phase"] = "opening"
				p["timer"] = 0.0
				p["warn_poly"].visible = false
				p["warn_outline"].visible = false
				p["lava_poly"].visible = true
				p["rim_poly"].visible = true
				p["lava_poly"].modulate.a = 1.0
				p["rim_poly"].modulate.a = 1.0
				_play_sfx_sweep(0.56, 0.24, 0.26, -10.5)
				_play_sfx_sweep(0.95, 0.48, 0.20, -14.5)
		elif phase == "opening":
			var progress = clampf(t / p["open_dur"], 0.0, 1.0)
			p["open_ratio"] = 1.0 - pow(1.0 - progress, 3.0)
			_refresh_pit_open_geometry(p)
			if t >= p["open_dur"]:
				p["phase"] = "open"
				p["timer"] = 0.0
				p["open_ratio"] = 1.0
				_refresh_pit_open_geometry(p)
		elif phase == "open":
			p["open_ratio"] = 1.0
			if t >= p["hold_dur"]:
				p["phase"] = "closing"
				p["timer"] = 0.0
				_play_sfx_sweep(0.32, 0.52, 0.22, -17.5)
		elif phase == "closing":
			var progress = clampf(t / p["close_dur"], 0.0, 1.0)
			var smooth_close = 1.0 - (progress * progress * (3.0 - 2.0 * progress))
			p["open_ratio"] = smooth_close
			var fade_a = clampf(smooth_close / 0.35, 0.0, 1.0)
			if is_instance_valid(p["lava_poly"]):
				p["lava_poly"].modulate.a = fade_a
			if is_instance_valid(p["rim_poly"]):
				p["rim_poly"].modulate.a = fade_a
			_refresh_pit_open_geometry(p)
			if t >= p["close_dur"]:
				if is_instance_valid(p["root"]):
					p["root"].queue_free()
				active_pits.remove_at(i)
				continue

		if is_instance_valid(player) and not player.dead and not player.is_jumping and not player.is_dashing:
				if is_point_in_lava(player.global_position):
					player.kill()

	_refresh_all_pit_shadows()

func _refresh_pit_open_geometry(p: Dictionary) -> void:
	var pts = _build_pit_polygon(p["shape_params"], p["open_ratio"])
	p["current_pts"] = pts
	if pts.size() >= 3:
		var shrunk: Array[PackedVector2Array] = Geometry2D.offset_polygon(pts, -4.5)
		p["kill_poly"] = shrunk[0] if not shrunk.is_empty() else pts
	else:
		p["kill_poly"] = PackedVector2Array()
	var lava_poly = p["lava_poly"]
	var rim_poly = p["rim_poly"]

	if is_instance_valid(lava_poly):
		lava_poly.polygon = pts
	if is_instance_valid(rim_poly):
		rim_poly.visible = false
		for c in rim_poly.get_children():
			if c is Polygon2D:
				c.visible = false

func _refresh_all_pit_shadows() -> void:
	var worlds: Array[PackedVector2Array] = []
	for p in active_pits:
		worlds.append(_pit_world_polygon(p))
	var union_parts := _union_polygons(worlds)
	_apply_pit_shadow({}, PackedVector2Array(), union_parts)

func _pit_world_polygon(p: Dictionary) -> PackedVector2Array:
	var pts: PackedVector2Array = p.get("current_pts", PackedVector2Array())
	if str(p.get("phase", "")) == "warn" or pts.size() < 3:
		return PackedVector2Array()
	var center: Vector2 = p.get("center", Vector2.ZERO)
	var world := PackedVector2Array()
	world.resize(pts.size())
	for i in pts.size():
		world[i] = pts[i] + center
	return world

func _union_polygons(polys: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var parts: Array[PackedVector2Array] = []
	for poly in polys:
		if poly.size() < 3:
			continue
		parts = _absorb_polygon(parts, poly)
	return parts

func _absorb_polygon(parts: Array[PackedVector2Array], poly: PackedVector2Array) -> Array[PackedVector2Array]:
	var cluster: Array[PackedVector2Array] = [poly]
	var rest: Array[PackedVector2Array] = []
	for part in parts:
		var merged_idx := -1
		for i in cluster.size():
			var result := Geometry2D.merge_polygons(cluster[i], part)
			if result.size() == 1 and result[0].size() >= 3:
				cluster[i] = result[0]
				merged_idx = i
				break
		if merged_idx == -1:
			rest.append(part)
			continue
		var i := 0
		while i < cluster.size():
			if i == merged_idx:
				i += 1
				continue
			var result := Geometry2D.merge_polygons(cluster[merged_idx], cluster[i])
			if result.size() == 1 and result[0].size() >= 3:
				cluster[merged_idx] = result[0]
				cluster.remove_at(i)
				if i < merged_idx:
					merged_idx -= 1
			else:
				i += 1
	rest.append_array(cluster)
	return rest

func _pit_shadow_bands(poly: PackedVector2Array) -> Array[PackedVector2Array]:
	var bands: Array[PackedVector2Array] = []
	if poly.size() < 3:
		return bands
	var shifted := PackedVector2Array()
	shifted.resize(poly.size())
	for i in poly.size():
		shifted[i] = poly[i] + Vector2(3.0, 3.0)
	for band in Geometry2D.clip_polygons(poly, shifted):
		if band.size() >= 3:
			bands.append(band)
	return bands

func _apply_pit_shadow(_p: Dictionary, _own_world: PackedVector2Array, union_parts: Array[PackedVector2Array]) -> void:
	if not is_instance_valid(pit_shadow_root):
		return
	var bands: Array[PackedVector2Array] = []
	for part in union_parts:
		bands.append_array(_pit_shadow_bands(part))

	var is_hatch := _is_hatch_style() and not _is_paper_style()
	var sh_mat: Material = _get_shadow_hatch_mat() if is_hatch else null
	var sh_col := _get_shadow_color()
	var existing: Array[Polygon2D] = []
	for c in pit_shadow_root.get_children():
		if c is Polygon2D:
			existing.append(c)
	while existing.size() < bands.size():
		var extra := Polygon2D.new()
		pit_shadow_root.add_child(extra)
		existing.append(extra)
	for idx in range(existing.size()):
		var poly := existing[idx]
		if idx < bands.size():
			poly.polygon = bands[idx]
			poly.color = sh_col
			poly.material = sh_mat
			poly.visible = true
		else:
			poly.visible = false
	if pit_shadow_root.get_parent() == pits_root:
		pits_root.move_child(pit_shadow_root, -1)

func _spawn_laser_hazard(diff: float, ramp: float, player: Node2D) -> void:
	var roll = randf()
	if survival_time > 36.0 and roll < 0.24 and active_rotating_lasers.size() < 2:
		_spawn_rotating_laser_telegraph(diff, ramp)
	elif survival_time > 22.0 and roll < 0.52:
		_spawn_sweeping_laser_telegraph(diff, ramp)
	else:
		var count = 2 if (survival_time > 58.0 and randf() < 0.32) else 1
		for _c in range(count):
			_spawn_snap_laser_telegraph(diff, ramp, player)

func _spawn_snap_laser_telegraph(diff: float, ramp: float, player: Node2D) -> void:
	var edge_margin: float = 22.0
	var max_x: float = ARENA_HALF_W - edge_margin
	var max_y: float = ARENA_HALF_H - edge_margin

	var angle = randf_range(0.0, TAU)
	var dir = Vector2.from_angle(angle)
	var half_len = randf_range(30.0, 48.0)

	var cx_limit = maxf(6.0, max_x - abs(dir.x) * half_len)
	var cy_limit = maxf(4.0, max_y - abs(dir.y) * half_len)

	var target = Vector2(randf_range(-cx_limit, cx_limit), randf_range(-cy_limit, cy_limit))
	for attempt in range(10):
		var cand = Vector2(randf_range(-cx_limit, cx_limit), randf_range(-cy_limit, cy_limit))
		if attempt < 3 and is_instance_valid(player) and randf() < lerpf(0.22, 0.46, ramp):
			cand = player.global_position + Vector2(randf_range(-20.0, 20.0), randf_range(-16.0, 16.0))
			cand.x = clampf(cand.x, -cx_limit, cx_limit)
			cand.y = clampf(cand.y, -cy_limit, cy_limit)
		if not _is_position_crowded(cand, 12.0, 24.0, 22.0, 16.0):
			target = cand
			break

	var pa = target - dir * half_len
	var pb = target + dir * half_len

	var warn_dur = clampf(1.90 - (diff - 1.0) * 0.14, 1.05, 1.90)
	var active_dur = randf_range(2.6, 3.5)

	var target_layer: int = _get_scene_canvas_layer(laser_scene, 132)
	var node = Node2D.new()
	_get_telegraph_root_for_layer(target_layer).add_child(node)

	var line = Line2D.new()
	line.width = 1.0
	line.points = _build_sketched_segment(pa, pb)
	node.add_child(line)

	for pt in [pa, pb]:
		var dot = Polygon2D.new()
		dot.polygon = _make_circle_poly(2.4, 10)
		dot.position = pt
		node.add_child(dot)

	_style_telegraph_node(node)
	_play_sfx_sweep(0.82, 1.95, 0.24, -15.5, Tween.TRANS_SINE, Tween.EASE_IN)

	active_telegraphs.append({
		"type": "snap_laser",
		"node": node,
		"line": line,
		"pa": pa,
		"pb": pb,
		"vel": Vector2.ZERO,
		"timer": 0.0,
		"duration": warn_dur,
		"active_dur": active_dur,
		"is_screen_sweep": false
	})

func _spawn_sweeping_laser_telegraph(diff: float, ramp: float) -> void:
	var edge_margin: float = 22.0
	var max_x: float = ARENA_HALF_W - edge_margin
	var max_y: float = ARENA_HALF_H - edge_margin

	var angle = randf_range(0.0, TAU)
	var beam_dir = Vector2.from_angle(angle)
	var sweep_dir = Vector2(-beam_dir.y, beam_dir.x) * (1.0 if randf() < 0.5 else -1.0)
	var half_len = randf_range(26.0, 42.0)
	var sweep_speed = lerpf(16.0, 38.0, ramp)

	var cx_limit = maxf(6.0, max_x - abs(beam_dir.x) * half_len - 14.0)
	var cy_limit = maxf(4.0, max_y - abs(beam_dir.y) * half_len - 10.0)
	var center = -sweep_dir * 16.0 + Vector2(randf_range(-18.0, 18.0), randf_range(-10.0, 10.0))
	center.x = clampf(center.x, -cx_limit, cx_limit)
	center.y = clampf(center.y, -cy_limit, cy_limit)

	var pa = center - beam_dir * half_len
	var pb = center + beam_dir * half_len
	var vel = sweep_dir * sweep_speed

	var warn_dur = clampf(1.85 - (diff - 1.0) * 0.13, 1.05, 1.85)
	var target_layer: int = _get_scene_canvas_layer(laser_scene, 132)
	var node = Node2D.new()
	_get_telegraph_root_for_layer(target_layer).add_child(node)

	var line = Line2D.new()
	line.width = 1.0
	line.points = _build_sketched_segment(pa, pb)
	node.add_child(line)

	var mid = (pa + pb) * 0.5
	var dir_n = sweep_dir
	var perp = beam_dir
	var arrow = Line2D.new()
	arrow.width = 1.0
	arrow.points = PackedVector2Array([
		mid + dir_n * 3.0 + perp * 3.5,
		mid + dir_n * 8.0,
		mid + dir_n * 3.0 - perp * 3.5
	])
	node.add_child(arrow)

	_style_telegraph_node(node)
	_play_sfx_sweep(0.88, 2.05, 0.24, -15.5, Tween.TRANS_SINE, Tween.EASE_IN)

	active_telegraphs.append({
		"type": "sweep_laser",
		"node": node,
		"line": line,
		"arrow": arrow,
		"pa": pa,
		"pb": pb,
		"vel": vel,
		"timer": 0.0,
		"duration": warn_dur,
		"active_dur": 2.9,
		"is_screen_sweep": false
	})

func _is_in_sweep_half_area(pt: Vector2, split_mode: String, player_side: int) -> bool:
	if split_mode == "vertical_halves":
		return pt.x < 0.0 if player_side < 0 else pt.x >= 0.0
	else:
		return pt.y < 0.0 if player_side < 0 else pt.y >= 0.0

func _find_safe_pad_spot_in_rect(preferred: Vector2, min_b: Vector2, max_b: Vector2, min_pad_spacing: float = 24.0) -> Vector2:
	var clamped: Vector2 = Vector2(clampf(preferred.x, min_b.x, max_b.x), clampf(preferred.y, min_b.y, max_b.y))
	if not _is_position_crowded(clamped, 16.0, 22.0, 12.0, min_pad_spacing):
		return clamped

	var radii: Array[float] = [12.0, 22.0, 32.0, 44.0, 56.0]
	for r: float in radii:
		for step in range(16):
			var a: float = (float(step) / 16.0) * TAU
			var cand: Vector2 = Vector2(
				clampf(clamped.x + cos(a) * r, min_b.x, max_b.x),
				clampf(clamped.y + sin(a) * r, min_b.y, max_b.y)
			)
			if not _is_position_crowded(cand, 16.0, 22.0, 12.0, min_pad_spacing):
				return cand

	for _attempt in range(20):
		var rand_cand: Vector2 = Vector2(randf_range(min_b.x, max_b.x), randf_range(min_b.y, max_b.y))
		if not _is_point_in_or_near_pit(rand_cand, 14.0):
			return rand_cand

	return clamped

func _add_pad_laser_lock(entry: Dictionary, sweep_id: int) -> void:
	if sweep_id <= 0:
		return
	var locks: Array = entry.get("laser_lock_ids", [])
	if not locks.has(sweep_id):
		locks.append(sweep_id)
	entry["laser_lock_ids"] = locks

func _is_sweep_laser_id_active(sweep_id: int) -> bool:
	if sweep_id <= 0:
		return false
	for tg in active_telegraphs:
		if int(tg.get("sweep_laser_id", 0)) == sweep_id:
			return true
	for l in active_lasers:
		if int(l.get("sweep_laser_id", 0)) == sweep_id:
			return true
	return false

func _is_pad_locked_by_laser(pad_data: Dictionary) -> bool:
	var locks: Array = pad_data.get("laser_lock_ids", [])
	if locks.is_empty():
		return false
	var still_active: Array = []
	for raw_id in locks:
		var lid: int = int(raw_id)
		if _is_sweep_laser_id_active(lid):
			still_active.append(lid)
	pad_data["laser_lock_ids"] = still_active
	return not still_active.is_empty()

func _spawn_screen_sweep_laser_event(ramp: float, player: Node2D) -> void:
	_next_sweep_laser_id += 1
	var sweep_id: int = _next_sweep_laser_id

	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")

	var p_pos: Vector2 = Vector2.ZERO
	if is_instance_valid(player):
		p_pos = hazards_container.to_local(player.global_position) if is_instance_valid(hazards_container) else player.global_position
	var p_vel: Vector2 = Vector2.ZERO
	if is_instance_valid(player) and "velocity" in player:
		p_vel = player.get("velocity")

	var norm_x: float = absf(p_pos.x) / ARENA_HALF_W
	var norm_y: float = absf(p_pos.y) / ARENA_HALF_H

	var spawn_vertical_sweep: bool = false
	if absf(p_pos.x) < 12.0 and absf(p_pos.y) < 12.0:
		spawn_vertical_sweep = randf() < 0.5
	else:
		spawn_vertical_sweep = norm_y > norm_x

	var pa: Vector2 = Vector2.ZERO
	var pb: Vector2 = Vector2.ZERO
	var sweep_dir: Vector2 = Vector2.LEFT
	var beam_dir: Vector2 = Vector2.DOWN
	var sweep_speed: float = 62.0
	var travel_dist: float = (ARENA_HALF_W + 2.0) * 2.0

	var split_mode: String = "vertical_halves"
	var player_side: int = -1
	var area_min: Vector2 = Vector2.ZERO
	var area_max: Vector2 = Vector2.ZERO

	if spawn_vertical_sweep:
		var overhang_x: float = ARENA_HALF_W + 4.0
		var edge_y: float = ARENA_HALF_H + 2.0
		var spawn_bottom: bool
		if absf(p_pos.y) > 0.5:
			spawn_bottom = p_pos.y < 0.0
		elif absf(p_vel.y) > 0.5:
			spawn_bottom = p_vel.y < 0.0
		else:
			spawn_bottom = randf() < 0.5

		if spawn_bottom:
			pa = Vector2(-overhang_x, edge_y)
			pb = Vector2(overhang_x, edge_y)
			sweep_dir = Vector2.UP
		else:
			pa = Vector2(-overhang_x, -edge_y)
			pb = Vector2(overhang_x, -edge_y)
			sweep_dir = Vector2.DOWN
		beam_dir = Vector2.RIGHT
		sweep_speed = lerpf(38.0, 50.0, ramp)
		travel_dist = edge_y * 2.0

		split_mode = "vertical_halves"
		player_side = -1 if p_pos.x < 0.0 else 1
		if player_side < 0:
			area_min = Vector2(-ARENA_HALF_W + 18.0, -ARENA_HALF_H + 16.0)
			area_max = Vector2(-10.0, ARENA_HALF_H - 16.0)
		else:
			area_min = Vector2(10.0, -ARENA_HALF_H + 16.0)
			area_max = Vector2(ARENA_HALF_W - 18.0, ARENA_HALF_H - 16.0)
	else:
		var overhang_y: float = ARENA_HALF_H + 4.0
		var edge_x: float = ARENA_HALF_W + 2.0
		var spawn_right: bool
		if absf(p_pos.x) > 0.5:
			spawn_right = p_pos.x < 0.0
		elif absf(p_vel.x) > 0.5:
			spawn_right = p_vel.x < 0.0
		else:
			spawn_right = randf() < 0.5

		if spawn_right:
			pa = Vector2(edge_x, -overhang_y)
			pb = Vector2(edge_x, overhang_y)
			sweep_dir = Vector2.LEFT
		else:
			pa = Vector2(-edge_x, -overhang_y)
			pb = Vector2(-edge_x, overhang_y)
			sweep_dir = Vector2.RIGHT
		beam_dir = Vector2.DOWN
		sweep_speed = lerpf(58.0, 76.0, ramp)
		travel_dist = edge_x * 2.0

		split_mode = "horizontal_halves"
		player_side = -1 if p_pos.y < 0.0 else 1
		if player_side < 0:
			area_min = Vector2(-ARENA_HALF_W + 18.0, -ARENA_HALF_H + 16.0)
			area_max = Vector2(ARENA_HALF_W - 18.0, -10.0)
		else:
			area_min = Vector2(-ARENA_HALF_W + 18.0, 10.0)
			area_max = Vector2(ARENA_HALF_W - 18.0, ARENA_HALF_H - 16.0)

	if spawn_pads:
		var existing_jump_pads: int = 0
		for p in active_pads:
			if p.get("is_jump", false) and not p.get("closing", false):
				var p_node = p.get("node", null)
				if is_instance_valid(p_node):
					var pad_local_pos: Vector2 = hazards_container.to_local(p_node.global_position) if is_instance_valid(hazards_container) else p_node.global_position
					if _is_in_sweep_half_area(pad_local_pos, split_mode, player_side):
						_add_pad_laser_lock(p, sweep_id)
						existing_jump_pads += 1

		for tg in active_telegraphs:
			if tg.get("type", "") == "pad_preview" and tg.get("is_jump", false):
				if _is_in_sweep_half_area(tg["pos"], split_mode, player_side):
					_add_pad_laser_lock(tg, sweep_id)
					existing_jump_pads += 1

		var needed_pads: int = maxi(0, 2 - existing_jump_pads)
		for pad_idx in range(needed_pads):
			var preferred_pad: Vector2 = Vector2.ZERO
			if pad_idx == 0:
				preferred_pad = p_pos + p_vel * 0.18 - sweep_dir * 22.0
			else:
				var area_center: Vector2 = (area_min + area_max) * 0.5
				var opposite_offset: Vector2 = area_center - p_pos
				preferred_pad = area_center + opposite_offset * 0.45
			var pad_pos: Vector2 = _find_safe_pad_spot_in_rect(preferred_pad, area_min, area_max, 26.0)
			_spawn_pad_preview(pad_pos, true, 0.0, true, sweep_id)

	var warn_dur: float = MEGA_LASER_WARN_DURATION
	var active_dur: float = (travel_dist / sweep_speed) + 0.35

	mega_laser_hazard_quiet_timer = warn_dur + active_dur + 0.5
	
	var target_layer: int = _get_scene_canvas_layer(laser_scene, 132)
	var node: Node2D = Node2D.new()
	_get_telegraph_root_for_layer(target_layer).add_child(node)

	var band_poly: Polygon2D = Polygon2D.new()
	band_poly.name = "PreviewFill"
	band_poly.polygon = PackedVector2Array([
		pa,
		pb,
		pb + sweep_dir * 10.0,
		pa + sweep_dir * 10.0
	])
	node.add_child(band_poly)

	var line: Line2D = Line2D.new()
	line.width = 2.4
	line.set_meta("base_width", 2.4)
	line.points = _build_sketched_segment(pa, pb)
	node.add_child(line)

	var fractions: Array[float] = [0.22, 0.50, 0.78]
	for frac: float in fractions:
		var anchor: Vector2 = pa.lerp(pb, frac)
		var arrow: Line2D = Line2D.new()
		arrow.width = 1.4
		arrow.set_meta("base_width", 1.4)
		arrow.points = PackedVector2Array([
			anchor + sweep_dir * 3.5 + beam_dir * 4.5,
			anchor + sweep_dir * 10.5,
			anchor + sweep_dir * 3.5 - beam_dir * 4.5
		])
		node.add_child(arrow)

	_style_telegraph_node(node)
	_play_sfx_sweep(0.62, 1.65, 0.34, -12.5, Tween.TRANS_SINE, Tween.EASE_IN)

	active_telegraphs.append({
		"type": "sweep_laser",
		"node": node,
		"line": line,
		"pa": pa,
		"pb": pb,
		"vel": sweep_dir * sweep_speed,
		"timer": 0.0,
		"duration": warn_dur,
		"active_dur": active_dur,
		"is_screen_sweep": true,
		"sweep_laser_id": sweep_id
	})

func _spawn_rotating_laser_telegraph(diff: float, ramp: float) -> void:
	var arms = 1 if (survival_time < 52.0 and randf() < 0.50) else (2 if randf() < 0.76 else 3)
	var arm_len = randf_range(28.0, 42.0)
	var max_x = maxf(12.0, ARENA_HALF_W - arm_len - 20.0)
	var max_y = maxf(6.0, ARENA_HALF_H - arm_len - 18.0)

	var pos = Vector2(randf_range(-max_x, max_x), randf_range(-max_y, max_y))
	for _attempt in range(10):
		var cand = Vector2(randf_range(-max_x, max_x), randf_range(-max_y, max_y))
		if not _is_position_crowded(cand, 20.0, 28.0, 28.0, 20.0):
			pos = cand
			break

	var rot_spd = lerpf(0.50, 1.15, ramp) * (1.0 if randf() < 0.5 else -1.0)
	var init_deg = randf_range(0.0, 360.0)
	var warn_dur = clampf(1.90 - (diff - 1.0) * 0.12, 1.10, 1.90)

	var target_layer: int = _get_scene_canvas_layer(rotating_laser_scene, 132)
	var node = Node2D.new()
	node.position = pos
	_get_telegraph_root_for_layer(target_layer).add_child(node)

	var hub_dot = Polygon2D.new()
	hub_dot.polygon = _make_circle_poly(3.2, 12)
	node.add_child(hub_dot)

	var arm_lines: Array = []
	for i in range(arms):
		var a = deg_to_rad(init_deg) + (float(i) / float(arms)) * TAU
		var l = Line2D.new()
		l.width = 1.0
		l.points = _build_sketched_segment(Vector2.ZERO, Vector2.from_angle(a) * arm_len, float(i) * 1.3)
		node.add_child(l)
		arm_lines.append(l)

	_style_telegraph_node(node)
	_play_sfx_sweep(0.75, 1.80, 0.26, -15.0, Tween.TRANS_SINE, Tween.EASE_IN)

	active_telegraphs.append({
		"type": "rot_laser",
		"node": node,
		"hub_dot": hub_dot,
		"arm_lines": arm_lines,
		"pos": pos,
		"arms": arms,
		"arm_len": arm_len,
		"rot_spd": rot_spd,
		"init_deg": init_deg,
		"timer": 0.0,
		"duration": warn_dur,
		"active_dur": randf_range(5.8, 7.6)
	})

func _update_telegraphs(delta: float) -> void:
	var haz_col = _get_hazard_color()
	var pad_col = _get_pad_color()
	var is_paper = _is_paper_style()
	var is_hatch = _is_hatch_style() and not is_paper
	for i in range(active_telegraphs.size() - 1, -1, -1):
		var tg = active_telegraphs[i]
		tg["timer"] += delta
		var t: float = tg["timer"]
		var dur: float = tg["duration"]
		var progress = clampf(t / dur, 0.0, 1.0)
		var opp = lerpf(0.20, 1.0, pow(progress, 1.6))
		var pulse = 0.5 + (0.2 + 0.3 * progress) * sin(t * (7.0 + progress * 24.0))
		var is_pad = (tg.get("type", "") == "pad_preview")
		var target_col = pad_col if is_pad else haz_col
		var fill_base_col = pad_col if is_pad else (_get_lava_color() if is_paper else haz_col)
		var line_a = (lerpf(0.48, 0.98, pulse) if is_paper else (lerpf(0.45, 1.0, pulse) if is_hatch else lerpf(0.24, 0.94, pulse))) * opp
		var fill_a = (lerpf(0.22, 0.52, pulse) if is_paper else (lerpf(0.22, 0.58, pulse) if is_hatch else lerpf(0.06, 0.18, pulse))) * opp
		if is_pad:
			fill_a = lerpf(0.18, 0.46, pulse) * opp
			line_a = lerpf(0.55, 1.0, pulse) * opp
		var col = Color(target_col.r, target_col.g, target_col.b, line_a)

		if is_instance_valid(tg["node"]):
			if is_paper:
				var t_type_line: String = tg["type"]
				if (t_type_line == "snap_laser" or t_type_line == "sweep_laser") and is_instance_valid(tg.get("line", null)):
					tg["line"].points = _build_sketched_segment(tg["pa"], tg["pb"], t * 3.2)
			for child in tg["node"].get_children():
				if child is Line2D:
					child.default_color = col
				elif child is Polygon2D:
					if child.name == "PreviewFill":
						child.color = Color(fill_base_col.r, fill_base_col.g, fill_base_col.b, fill_a)
					else:
						child.color = col

		if t >= dur:
			var t_type: String = tg["type"]
			if t_type == "snap_laser" or t_type == "sweep_laser":
				_activate_laser_from_telegraph(tg)
			elif t_type == "rot_laser":
				_activate_rotating_laser_from_telegraph(tg)
			elif t_type == "shard":
				_activate_shard_from_telegraph(tg)
			elif t_type == "ball_preview":
				_activate_ball_from_telegraph(tg)
				active_telegraphs.remove_at(i)
				continue
			elif t_type == "pad_preview":
				_activate_pad_from_telegraph(tg)
				if is_instance_valid(tg["node"]):
					tg["node"].queue_free()
				active_telegraphs.remove_at(i)
				continue

			if is_instance_valid(tg["node"]):
				tg["node"].queue_free()
			active_telegraphs.remove_at(i)

func _activate_laser_from_telegraph(tg: Dictionary) -> void:
	var is_screen_sweep: bool = tg.get("is_screen_sweep", false)
	var sweep_id: int = int(tg.get("sweep_laser_id", 0))
	var laser = laser_scene.instantiate()
	laser.position = Vector2.ZERO
	laser.point_a = tg["pa"]
	laser.point_b = tg["pb"]
	if is_screen_sweep:
		var width_props: Array[String] = ["width", "laser_width", "thickness"]
		for prop: String in width_props:
			if prop in laser:
				laser.set(prop, float(laser.get(prop)) * 2.8)
	hazards_container.add_child(laser)
	_play_laser_fire_sfx(is_screen_sweep)
	_shake_camera(0.16 if is_screen_sweep else 0.10, 1.8 if is_screen_sweep else 1.1)

	active_lasers.append({
		"node": laser,
		"pa": tg["pa"],
		"pb": tg["pb"],
		"vel": tg["vel"],
		"timer": 0.0,
		"duration": tg["active_dur"],
		"closing": false,
		"is_screen_sweep": is_screen_sweep,
		"sweep_laser_id": sweep_id
	})

func _activate_rotating_laser_from_telegraph(tg: Dictionary) -> void:
	var rl = rotating_laser_scene.instantiate()
	rl.position = tg["pos"]
	rl.laser_count = tg["arms"]
	rl.laser_length = tg["arm_len"]
	rl.rotation_speed = tg["rot_spd"]
	rl.initial_angle_degrees = tg["init_deg"]
	hazards_container.add_child(rl)
	_play_laser_fire_sfx(true)
	_shake_camera(0.12, 1.3)

	active_rotating_lasers.append({
		"node": rl,
		"timer": 0.0,
		"duration": tg["active_dur"],
		"closing": false
	})

func _update_active_lasers(delta: float) -> void:
	for i in range(active_lasers.size() - 1, -1, -1):
		var l = active_lasers[i]
		l["timer"] += delta
		var node = l["node"]
		if not is_instance_valid(node):
			active_lasers.remove_at(i)
			continue

		var is_screen_sweep: bool = l.get("is_screen_sweep", false)
		if is_screen_sweep:
			var visuals_node = node.get_node_or_null("LaserCanvas/Visuals")
			if is_instance_valid(visuals_node):
				for child in visuals_node.get_children():
					if child is Line2D:
						if not child.has_meta("base_w"):
							child.set_meta("base_w", child.width)
						child.width = float(child.get_meta("base_w")) * 2.8
			var area = node.get_node_or_null("Area2D")
			if is_instance_valid(area):
				for child in area.get_children():
					if child is CollisionShape2D and child.shape is RectangleShape2D:
						child.shape.size.y = maxf(child.shape.size.y, 9.0)

		var remaining: float = l["duration"] - l["timer"]
		if remaining <= 0.35 and remaining > 0.0:
			if not l["closing"]:
				l["closing"] = true
				l["vel"] = Vector2.ZERO
				_play_sfx_sweep(1.25, 0.42, 0.18, -19.5, Tween.TRANS_QUAD, Tween.EASE_OUT)
				var area = node.get_node_or_null("Area2D") as Area2D
				if is_instance_valid(area):
					area.monitoring = false
					area.monitorable = false
				node.set_physics_process(false)
			var ratio = clampf(remaining / 0.35, 0.0, 1.0)
			var mid: Vector2 = (l["pa"] + l["pb"]) * 0.5
			node.point_a = mid.lerp(l["pa"], ratio)
			node.point_b = mid.lerp(l["pb"], ratio)
			var visuals = node.get_node_or_null("LaserCanvas/Visuals") as CanvasItem
			if is_instance_valid(visuals):
				visuals.modulate.a = ratio
		else:
			var vel: Vector2 = l["vel"]
			if vel != Vector2.ZERO:
				var next_pa: Vector2 = l["pa"] + vel * delta
				var next_pb: Vector2 = l["pb"] + vel * delta
				if is_screen_sweep:
					l["pa"] = next_pa
					l["pb"] = next_pb
					node.point_a = l["pa"]
					node.point_b = l["pb"]
				else:
					var max_x = ARENA_HALF_W - 20.0
					var max_y = ARENA_HALF_H - 20.0
					if abs(next_pa.x) > max_x or abs(next_pb.x) > max_x or abs(next_pa.y) > max_y or abs(next_pb.y) > max_y:
						l["vel"] = Vector2.ZERO
					else:
						l["pa"] = next_pa
						l["pb"] = next_pb
						node.point_a = l["pa"]
						node.point_b = l["pb"]

		if l["timer"] >= l["duration"]:
			node.queue_free()
			active_lasers.remove_at(i)

func _update_active_rotating_lasers(delta: float) -> void:
	for i in range(active_rotating_lasers.size() - 1, -1, -1):
		var rl = active_rotating_lasers[i]
		rl["timer"] += delta
		var node = rl["node"]
		if not is_instance_valid(node):
			active_rotating_lasers.remove_at(i)
			continue

		var remaining: float = rl["duration"] - rl["timer"]
		if remaining <= 0.40 and remaining > 0.0:
			if not rl["closing"]:
				rl["closing"] = true
				_play_sfx_sweep(1.15, 0.38, 0.20, -19.5, Tween.TRANS_QUAD, Tween.EASE_OUT)
				var area = node.get_node_or_null("Area2D") as Area2D
				if is_instance_valid(area):
					area.monitoring = false
					area.monitorable = false
				node.set_physics_process(false)
			var ratio = clampf(remaining / 0.40, 0.0, 1.0)
			node.laser_length = maxf(10.0, node.laser_length - 95.0 * delta)
			var visuals = node.get_node_or_null("LaserCanvas/Visuals") as CanvasItem
			if is_instance_valid(visuals):
				visuals.modulate.a = ratio

		if rl["timer"] >= rl["duration"]:
			node.queue_free()
			active_rotating_lasers.remove_at(i)

func _spawn_exploding_ball_wave(diff: float, ramp: float, player: Node2D) -> void:
	var count = 1
	if survival_time > 45.0 and randf() < 0.35:
		count = 2
	if survival_time > 90.0 and randf() < 0.28:
		count = 3

	var spawn_offsets = [
		Vector2(0.0, -140.0),
		Vector2(0.0, 140.0),
		Vector2(-160.0, 0.0),
		Vector2(160.0, 0.0),
		Vector2(-150.0, -120.0),
		Vector2(150.0, -120.0),
		Vector2(-150.0, 120.0),
		Vector2(150.0, 120.0)
	]

	var ball_layer: int = _get_scene_canvas_layer(exploding_ball_scene, 130)

	for i in range(count):
		var dest = Vector2(randf_range(-88.0, 88.0), randf_range(-42.0, 42.0))
		var found_spot = false
		for attempt in range(18):
			var cand = Vector2(randf_range(-88.0, 88.0), randf_range(-42.0, 42.0))
			if attempt < 5 and is_instance_valid(player) and randf() < lerpf(0.22, 0.46, ramp):
				cand = player.global_position + Vector2(randf_range(-34.0, 34.0), randf_range(-24.0, 24.0))
				cand.x = clampf(cand.x, -90.0, 90.0)
				cand.y = clampf(cand.y, -44.0, 44.0)
			if not _is_position_crowded(cand, 24.0, 38.0, 20.0, 20.0):
				dest = cand
				found_spot = true
				break
		if not found_spot:
			for _fallback in range(10):
				var cand = Vector2(randf_range(-90.0, 90.0), randf_range(-44.0, 44.0))
				if not _is_point_in_or_near_pit(cand, 18.0):
					dest = cand
					found_spot = true
					break
		if not found_spot:
			continue

		var preview_dur = clampf(1.35 - (diff - 1.0) * 0.08, 0.82, 1.35)
		var bounce_dur = clampf(1.40 - (diff - 1.0) * 0.07, 1.02, 1.40)
		var offset: Vector2 = spawn_offsets[(randi() + i * 3) % spawn_offsets.size()]
		var start_pos = dest + offset

		var node = Node2D.new()
		node.position = dest
		_get_telegraph_root_for_layer(ball_layer).add_child(node)

		var circle_pts = _make_circle_poly(26.0, 24)
		var fill = Polygon2D.new()
		fill.name = "PreviewFill"
		fill.polygon = circle_pts
		node.add_child(fill)

		var ring = Line2D.new()
		ring.width = 1.0
		ring.closed = true
		ring.points = circle_pts
		node.add_child(ring)

		var center_dot = Polygon2D.new()
		center_dot.polygon = _make_circle_poly(3.2, 12)
		node.add_child(center_dot)

		_style_telegraph_node(node)
		_play_sfx_sweep(1.55, 2.25, 0.12, -16.0)

		active_telegraphs.append({
			"type": "ball_preview",
			"node": node,
			"dest": dest,
			"start_pos": start_pos,
			"bounce_dur": bounce_dur,
			"timer": 0.0,
			"duration": preview_dur
		})

func _activate_ball_from_telegraph(tg: Dictionary) -> void:
	var preview_node = tg["node"]
	var dest: Vector2 = tg["dest"]
	var start_pos: Vector2 = tg["start_pos"]
	var bounce_dur: float = tg["bounce_dur"]

	if is_instance_valid(preview_node):
		active_ball_previews.append(preview_node)
		_style_telegraph_node(preview_node)
		var haz_col = _get_hazard_color()
		var is_paper = _is_paper_style()
		var is_hatch = _is_hatch_style() and not is_paper
		var fill_col = _get_lava_color() if is_paper else haz_col
		for child in preview_node.get_children():
			if child is Line2D:
				child.width = 1.0
				child.default_color = Color(haz_col.r, haz_col.g, haz_col.b, 0.78 if is_paper else (0.80 if is_hatch else 0.55))
			elif child is Polygon2D:
				if child.name == "PreviewFill":
					child.color = Color(fill_col.r, fill_col.g, fill_col.b, 0.34 if is_paper else (0.35 if is_hatch else 0.08))
				else:
					child.color = Color(haz_col.r, haz_col.g, haz_col.b, 0.82 if is_paper else (0.85 if is_hatch else 0.65))

	var ball: ExplodingBall = exploding_ball_scene.instantiate()
	ball.auto_spawn_appearance = false
	ball.bounce_in_on_start = false
	ball.max_jump_scale = 5.0
	ball.position = dest
	hazards_container.add_child(ball)

	ball.bounce_in(dest, start_pos, bounce_dur, 2, 5.0, 1.0, true, 0.0)

	ball.exploded.connect(func():
		active_ball_previews.erase(preview_node)
		_play_sfx_sweep(0.52, 0.16, 0.22, -13.5, Tween.TRANS_EXPO, Tween.EASE_OUT)
		if is_instance_valid(preview_node):
			var p_tw = create_tween().set_parallel(true)
			p_tw.tween_property(preview_node, "modulate:a", 0.0, 0.22)
			p_tw.tween_property(preview_node, "scale", Vector2(1.12, 1.12), 0.22)
			p_tw.chain().tween_callback(func():
				if is_instance_valid(preview_node):
					preview_node.queue_free()
			)
		if is_instance_valid(ball) and "shadow_generator" in ball and is_instance_valid(ball.shadow_generator):
			if ball.shadow_generator.has_method("hide_shadow"):
				ball.shadow_generator.hide_shadow()
		var cleanup_tw = create_tween()
		cleanup_tw.tween_interval(0.5)
		cleanup_tw.tween_callback(func():
			if is_instance_valid(ball):
				ball.queue_free()
		)
	)

func _spawn_incoming_shard_wave(diff: float, ramp: float, player: Node2D) -> void:
	var count = 1
	if survival_time > 48.0 and randf() < 0.38:
		count = 2
	if survival_time > 92.0 and randf() < 0.28:
		count = 3

	var shard_layer: int = projectiles_canvas.layer if is_instance_valid(projectiles_canvas) else 131

	for _i in range(count):
		var edge = randi() % 4
		var spawn_pos = Vector2.ZERO
		if edge == 0:
			spawn_pos = Vector2(randf_range(-104.0, 104.0), -ARENA_HALF_H + 3.0)
		elif edge == 1:
			spawn_pos = Vector2(randf_range(-104.0, 104.0), ARENA_HALF_H - 3.0)
		elif edge == 2:
			spawn_pos = Vector2(-ARENA_HALF_W + 3.0, randf_range(-52.0, 52.0))
		else:
			spawn_pos = Vector2(ARENA_HALF_W - 3.0, randf_range(-52.0, 52.0))

		var target = Vector2(randf_range(-60.0, 60.0), randf_range(-34.0, 34.0))
		if is_instance_valid(player) and randf() < lerpf(0.28, 0.54, ramp):
			target = player.global_position + Vector2(randf_range(-22.0, 22.0), randf_range(-16.0, 16.0))

		var dir = (target - spawn_pos).normalized()
		if dir.length_squared() < 0.01:
			dir = Vector2.RIGHT

		var spd = lerpf(54.0, 128.0, ramp)
		var warn_dur = clampf(1.65 - (diff - 1.0) * 0.12, 0.92, 1.65)

		var node = Node2D.new()
		node.position = spawn_pos
		_get_telegraph_root_for_layer(shard_layer).add_child(node)

		var perp = Vector2(-dir.y, dir.x)
		var chevron = Line2D.new()
		chevron.width = 1.0
		chevron.points = PackedVector2Array([
			dir * 2.0 + perp * 4.5,
			dir * 8.5,
			dir * 2.0 - perp * 4.5
		])
		node.add_child(chevron)

		var guide = Line2D.new()
		guide.width = 1.0
		guide.points = _build_sketched_segment(dir * 9.0, dir * 28.0)
		node.add_child(guide)

		_style_telegraph_node(node)
		_play_sfx_sweep(2.45, 3.25, 0.09, -16.5)

		active_telegraphs.append({
			"type": "shard",
			"node": node,
			"spawn_pos": spawn_pos,
			"vel": dir * spd,
			"timer": 0.0,
			"duration": warn_dur,
			"active_dur": 4.7
		})

func _activate_shard_from_telegraph(tg: Dictionary) -> void:
	var root = Node2D.new()
	root.position = tg["spawn_pos"]
	projectiles_root.add_child(root)

	var pts = PackedVector2Array()
	var spikes = 8
	for i in range(spikes):
		var a = (float(i) / float(spikes)) * TAU
		var r = 6.2 if (i % 2 == 0) else 3.2
		pts.append(Vector2(cos(a) * r, sin(a) * r))

	var shadow = Polygon2D.new()
	shadow.polygon = pts
	shadow.position = Vector2(3.0, 3.0)
	root.add_child(shadow)

	var body = Polygon2D.new()
	body.polygon = pts
	root.add_child(body)

	root.scale = Vector2.ZERO
	var in_tw = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	in_tw.tween_property(root, "scale", Vector2.ONE, 0.18)

	var shard_data = {
		"root": root,
		"body": body,
		"shadow": shadow,
		"vel": tg["vel"],
		"rot_speed": randf_range(5.5, 9.0) * (1.0 if randf() < 0.5 else -1.0),
		"timer": 0.0,
		"fading": false
	}
	_style_shard_nodes(shard_data)
	active_shards.append(shard_data)
	_play_sfx_sweep(2.75, 1.25, 0.15, -11.5, Tween.TRANS_EXPO, Tween.EASE_OUT)

func _style_shard_nodes(s: Dictionary) -> void:
	var body = s["body"]
	var shadow = s["shadow"]
	var star_col = _get_hazard_color()
	if is_instance_valid(body):
		if _is_paper_style():
			body.material = paper_enemy_mat
			body.color = star_col
		elif _is_hatch_style():
			body.material = _get_shard_hatch_mat()
			body.color = star_col
		else:
			body.material = null
			body.color = star_col
	if is_instance_valid(shadow):
		if _is_hatch_style() and not _is_paper_style():
			shadow.material = _get_shadow_hatch_mat()
		else:
			shadow.material = null
		shadow.color = _get_shadow_color()

func _update_active_shards(delta: float, player: Node2D) -> void:
	for i in range(active_shards.size() - 1, -1, -1):
		var s = active_shards[i]
		var root = s["root"]
		if not is_instance_valid(root):
			active_shards.remove_at(i)
			continue

		s["timer"] += delta
		root.position += s["vel"] * delta
		var rot = s["body"].rotation + s["rot_speed"] * delta
		s["body"].rotation = rot
		s["shadow"].rotation = rot

		if not s["fading"] and is_instance_valid(player) and not player.dead and not player.is_jumping:
			if root.position.distance_to(player.global_position) <= 6.8:
				player.kill()

		var near_out = abs(root.position.x) > ARENA_HALF_W + 4.0 or abs(root.position.y) > ARENA_HALF_H + 4.0 or s["timer"] > 3.8
		if near_out and not s["fading"]:
			s["fading"] = true
			var out_tw = create_tween().set_parallel(true).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			out_tw.tween_property(root, "scale", Vector2.ZERO, 0.22)
			out_tw.tween_property(root, "modulate:a", 0.0, 0.22)

		if abs(root.position.x) > ARENA_HALF_W + 30.0 or abs(root.position.y) > ARENA_HALF_H + 30.0 or s["timer"] > 4.05:
			root.queue_free()
			active_shards.remove_at(i)

func _build_bonus_key_polygon(variant: int, key_radius: float) -> PackedVector2Array:
	var scale_ratio: float = key_radius / 11.2
	var pts: PackedVector2Array = PackedVector2Array()
	match variant:
		0:
			var n: float = 3.0
			for i in range(36):
				var a: float = float(i) * TAU / 36.0
				var r: float = (11.0 + 1.5 * cos(n * a)) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		1:
			var n: float = 4.0
			for i in range(40):
				var a: float = float(i) * TAU / 40.0
				var r: float = (11.2 + 1.4 * cos(n * a)) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		2:
			var n: float = 5.0
			for i in range(40):
				var a: float = float(i) * TAU / 40.0
				var r: float = (11.3 + 1.3 * cos(n * a)) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		3:
			var n: float = 6.0
			for i in range(48):
				var a: float = float(i) * TAU / 48.0
				var r: float = (11.4 + 1.2 * cos(n * a)) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		4:
			for i in range(40):
				var a: float = float(i) * TAU / 40.0
				var r: float = (11.2 + 1.5 * cos(4.0 * a) - 0.25 * cos(8.0 * a)) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		5:
			for i in range(36):
				var a: float = float(i) * TAU / 36.0
				var r: float = (11.0 + 1.6 * cos(3.0 * a) - 0.25 * cos(6.0 * a)) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		6:
			for i in range(40):
				var a: float = float(i) * TAU / 40.0
				var r: float = (11.2 + 1.4 * sin(4.0 * a + 0.3 * sin(2.0 * a))) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		7:
			for i in range(40):
				var a: float = float(i) * TAU / 40.0
				var r: float = (11.3 + 1.2 * sin(5.0 * a + 0.25 * cos(a))) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		8:
			for i in range(40):
				var a: float = float(i) * TAU / 40.0
				var r: float = (11.3 + 1.3 * cos(4.0 * a) + 0.4 * cos(2.0 * a)) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		_:
			for i in range(36):
				var a: float = float(i) * TAU / 36.0
				var r: float = (11.1 + 1.4 * cos(3.0 * a) + 0.35 * sin(a)) * scale_ratio
				pts.append(Vector2(cos(a) * r, sin(a) * r))
	return pts

func _spawn_bonus_key(player: Node2D) -> void:
	if active_bonus_keys.size() >= 2:
		return

	var pos: Vector2 = Vector2(randf_range(-88.0, 88.0), randf_range(-42.0, 42.0))
	var found_spot: bool = false
	for _attempt in range(20):
		var cand: Vector2 = Vector2(
			randf_range(-ARENA_HALF_W + 20.0, ARENA_HALF_W - 20.0),
			randf_range(-ARENA_HALF_H + 16.0, ARENA_HALF_H - 16.0)
		)
		var far_from_player: bool = (not is_instance_valid(player)) or (cand.distance_to(player.global_position) >= 28.0)
		if far_from_player and not _is_position_crowded(cand, 22.0, 28.0, 18.0, 18.0):
			pos = cand
			found_spot = true
			break
	if not found_spot:
		for _fallback in range(10):
			var cand: Vector2 = Vector2(
				randf_range(-ARENA_HALF_W + 20.0, ARENA_HALF_W - 20.0),
				randf_range(-ARENA_HALF_H + 16.0, ARENA_HALF_H - 16.0)
			)
			if not _is_point_in_or_near_pit(cand, 18.0):
				pos = cand
				break

	var variant: int = randi() % 10
	var is_big: bool = randf() < BIG_BONUS_KEY_CHANCE
	var key_radius: float = BIG_BONUS_KEY_RADIUS if is_big else BONUS_KEY_RADIUS
	var pts: PackedVector2Array = _build_bonus_key_polygon(variant, key_radius)

	var root: Node2D = Node2D.new()
	root.position = pos
	projectiles_root.add_child(root)

	var shadow: Polygon2D = Polygon2D.new()
	shadow.polygon = pts
	shadow.position = Vector2(3.0, 3.0)
	root.add_child(shadow)

	var body: Polygon2D = Polygon2D.new()
	body.polygon = pts
	root.add_child(body)

	root.scale = Vector2.ZERO
	var in_tw: Tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	in_tw.tween_property(root, "scale", Vector2.ONE, 0.28)

	var key_data: Dictionary = {
		"root": root,
		"body": body,
		"shadow": shadow,
		"base_pos": pos,
		"time": 0.0,
		"duration": BONUS_KEY_LIFETIME,
		"spin_speed": 1.15,
		"spin_dir": 1.0 if randf() > 0.5 else -1.0,
		"pickup_spin_boost": 0.0,
		"collecting": false,
		"points": BIG_BONUS_KEY_POINTS if is_big else BONUS_KEY_POINTS,
		"pickup_radius": 10.5 + (key_radius - BONUS_KEY_RADIUS),
		"is_big": is_big
	}
	_style_bonus_key_nodes(key_data)
	active_bonus_keys.append(key_data)
	_play_bonus_key_spawn_sfx()

func _style_bonus_key_nodes(bk: Dictionary) -> void:
	var body = bk.get("body", null)
	var shadow = bk.get("shadow", null)
	var p_col: Color = _get_player_color()
	if is_instance_valid(body):
		if _is_paper_style():
			body.material = paper_player_mat
			body.color = p_col
		elif _is_hatch_style():
			body.material = _get_bonus_key_hatch_mat()
			body.color = p_col
		else:
			body.material = null
			body.color = p_col
	if is_instance_valid(shadow):
		if _is_hatch_style() and not _is_paper_style():
			shadow.material = _get_shadow_hatch_mat()
		else:
			shadow.material = null
		shadow.color = _get_shadow_color()

func _update_active_bonus_keys(delta: float, player: Node2D) -> void:
	for i in range(active_bonus_keys.size() - 1, -1, -1):
		var bk: Dictionary = active_bonus_keys[i]
		var root = bk.get("root", null)
		if not is_instance_valid(root):
			active_bonus_keys.remove_at(i)
			continue

		bk["time"] = float(bk["time"]) + delta
		var t: float = float(bk["time"])
		var current_spin: float = (float(bk["spin_speed"]) + float(bk["pickup_spin_boost"])) * float(bk["spin_dir"])

		var body = bk.get("body", null)
		var shadow = bk.get("shadow", null)
		if is_instance_valid(body):
			body.rotation += current_spin * delta
		if is_instance_valid(shadow):
			shadow.rotation += current_spin * delta

		if not bk.get("collecting", false):
			var base_pos: Vector2 = bk["base_pos"]
			root.position = base_pos + Vector2(0.0, sin(t * 2.6) * 1.3)

			if is_instance_valid(player) and not player.dead:
				if root.position.distance_to(player.global_position) <= float(bk.get("pickup_radius", 10.5)):
					_collect_bonus_key(bk)
					continue

			var remaining: float = float(bk["duration"]) - t
			if remaining <= 1.8 and remaining > 0.0:
				root.modulate.a = 0.72 + 0.28 * sin(t * 18.0)
			elif remaining <= 0.0:
				bk["collecting"] = true
				_play_sfx_sweep(1.30, 0.68, 0.16, -21.5)
				var expire_tw: Tween = create_tween().set_parallel(true).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
				expire_tw.tween_property(root, "scale", Vector2.ZERO, 0.22)
				expire_tw.tween_property(root, "modulate:a", 0.0, 0.22)
				expire_tw.chain().tween_callback(func() -> void:
					active_bonus_keys.erase(bk)
					if is_instance_valid(root):
						root.queue_free()
				)

func _collect_bonus_key(bk: Dictionary) -> void:
	if bk.get("collecting", false):
		return
	bk["collecting"] = true
	
	Haptics.play("double_click")

	var root = bk.get("root", null)
	var body = bk.get("body", null)
	var shadow = bk.get("shadow", null)
	var collect_pos: Vector2 = root.position if is_instance_valid(root) else Vector2.ZERO

	var award: int = int(bk.get("points", BONUS_KEY_POINTS))
	survival_time += float(award)
	if is_instance_valid(timer_hud):
		timer_hud.set_points(int(floor(survival_time)))

	_spawn_bonus_popup(collect_pos, "+%d" % award)
	_play_bonus_key_pickup_sound()

	bk["pickup_spin_boost"] = 16.0
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	if is_instance_valid(root):
		tw.tween_property(root, "position", collect_pos + Vector2(0.0, -5.0), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if is_instance_valid(body):
		tw.tween_property(body, "scale", Vector2(1.38, 1.38), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_instance_valid(shadow):
		tw.tween_property(shadow, "scale", Vector2(1.38, 1.38), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	tw.chain().set_parallel(true)
	tw.tween_method(func(val: float) -> void: bk["pickup_spin_boost"] = val, 16.0, 34.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if is_instance_valid(body):
		tw.tween_property(body, "scale", Vector2.ZERO, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	if is_instance_valid(shadow):
		tw.tween_property(shadow, "scale", Vector2.ZERO, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)

	tw.chain().tween_callback(func() -> void:
		active_bonus_keys.erase(bk)
		if is_instance_valid(root):
			root.queue_free()
	)

func _spawn_bonus_popup(world_pos: Vector2, text_str: String) -> void:
	if not is_instance_valid(popup_root):
		return

	var holder: Node2D = Node2D.new()
	holder.position = (world_pos + Vector2(0.0, -8.0)).round()
	popup_root.add_child(holder)

	var is_paper: bool = _is_paper_style()
	var font: Font = preload("res://Fonts/FirstTimeWriting.ttf") if is_paper else preload("res://Fonts/Desert 6.ttf")
	var font_sz: int = 10 if is_paper else 16
	var main_col: Color = Color("#222f3e") if is_paper else _get_player_color()

	var lbl: Label = Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.position = Vector2(-36.0, -12.0)
	lbl.size = Vector2(72.0, 24.0)
	lbl.text = text_str
	lbl.texture_filter = Control.TEXTURE_FILTER_LINEAR if is_paper else Control.TEXTURE_FILTER_NEAREST
	lbl.add_theme_font_override("font", font)
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", main_col)
	if is_paper:
		lbl.material = preload("res://Assets/Textures/Paper/mat_paper_text.tres")
	holder.add_child(lbl)

	holder.scale = Vector2(0.85, 0.85)
	var scale_tw: Tween = holder.create_tween()
	scale_tw.tween_property(holder, "scale", Vector2(1.08, 1.08), 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	scale_tw.tween_property(holder, "scale", Vector2.ONE, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var move_tw: Tween = holder.create_tween()
	move_tw.tween_property(holder, "position", holder.position + Vector2(0.0, -14.0), 0.82).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var fade_tw: Tween = holder.create_tween()
	fade_tw.tween_interval(0.45)
	fade_tw.tween_property(holder, "modulate:a", 0.0, 0.37).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fade_tw.tween_callback(holder.queue_free)
	
func _play_run_start_sfx() -> void:
	_play_sfx_sweep(0.95, 1.85, 0.16, -14.0, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_play_sfx_sweep(1.90, 2.65, 0.14, -18.5, Tween.TRANS_QUAD, Tween.EASE_OUT)

func _play_bonus_key_spawn_sfx() -> void:
	if not laser_sfx_stream:
		return
	_play_sfx_sweep(1.65, 2.15, 0.10, -18.5, Tween.TRANS_QUAD, Tween.EASE_OUT)
	var tw: Tween = create_tween()
	tw.tween_interval(0.07)
	tw.tween_callback(func() -> void:
		_play_sfx_sweep(2.20, 2.85, 0.12, -18.5, Tween.TRANS_QUAD, Tween.EASE_OUT)
	)

func _play_bonus_key_pickup_sound() -> void:
	if not laser_sfx_stream:
		return
	var p1: AudioStreamPlayer = AudioStreamPlayer.new()
	p1.stream = laser_sfx_stream
	p1.bus = &"Master"
	p1.volume_db = -6.5
	p1.pitch_scale = 1.55
	p1.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p1)
	p1.play()

	var tw1: Tween = p1.create_tween()
	tw1.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw1.tween_property(p1, "pitch_scale", 2.10, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	p1.finished.connect(p1.queue_free)

	var delay_tw: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	delay_tw.tween_interval(0.065)
	delay_tw.tween_callback(func() -> void:
		if not laser_sfx_stream:
			return
		var p2: AudioStreamPlayer = AudioStreamPlayer.new()
		p2.stream = laser_sfx_stream
		p2.bus = &"Master"
		p2.volume_db = -5.5
		p2.pitch_scale = 2.15
		p2.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p2)
		p2.play()

		var tw2: Tween = p2.create_tween()
		tw2.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw2.tween_property(p2, "pitch_scale", 2.95, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		p2.finished.connect(p2.queue_free)
	)

func _count_pad_previews() -> int:
	var count = 0
	for tg in active_telegraphs:
		if tg.get("type", "") == "pad_preview":
			count += 1
	return count

func _get_pad_color() -> Color:
	if _is_paper_style():
		return Color(0.18, 0.52, 0.88, 1.0)
	var pad_col = Global.current_theme_colors.get("caret", Color(0.35, 0.75, 0.95))
	var haz_col = _get_hazard_color()
	var diff = absf(pad_col.r - haz_col.r) + absf(pad_col.g - haz_col.g) + absf(pad_col.b - haz_col.b)
	if diff < 0.35:
		return Global.current_theme_colors.get("main", Color(0.35, 0.75, 0.95))
	return pad_col

func _spawn_helpful_pad() -> void:
	if not spawn_pads:
		return
	if active_pads.size() + _count_pad_previews() >= 5:
		return

	var pos = Vector2(randf_range(-88.0, 88.0), randf_range(-40.0, 40.0))
	for _attempt in range(14):
		var cand = Vector2(randf_range(-88.0, 88.0), randf_range(-40.0, 40.0))
		if not _is_position_crowded(cand, 20.0, 26.0, 16.0, 28.0):
			pos = cand
			break

	var is_jump = randf() < 0.68
	var rot = 0.0 if is_jump else randf_range(0.0, TAU)
	_spawn_pad_preview(pos, is_jump, rot)

func _spawn_pad_preview(pos: Vector2, is_jump: bool, rot: float, bypass_cap: bool = false, sweep_lock_id: int = 0) -> void:
	if not spawn_pads:
		return
	var pad_scene: PackedScene = jump_pad_scene if is_jump else bounce_pad_scene
	var target_layer: int = _get_scene_canvas_layer(pad_scene, 129)

	var node = Node2D.new()
	node.position = pos
	node.rotation = rot
	node.set_meta("is_pad_preview", true)
	_get_telegraph_root_for_layer(target_layer).add_child(node)

	var pad_col = _get_pad_color()
	var is_paper = _is_paper_style()
	var is_hatch = _is_hatch_style() and not is_paper

	var fill_poly = Polygon2D.new()
	fill_poly.name = "PreviewFill"
	var outline = Line2D.new()
	outline.name = "PreviewOutline"
	outline.closed = true
	outline.width = 1.0

	if is_jump:
		var pts = PackedVector2Array()
		var segs = 16
		var r = 12.0
		for i in range(segs):
			var a = (float(i) / float(segs)) * TAU
			pts.append(Vector2(cos(a) * r, sin(a) * r))
		fill_poly.polygon = pts
		outline.points = pts
	else:
		var hw = 16.0
		var hh = 1.5
		var pts = PackedVector2Array([
			Vector2(-hw, -hh),
			Vector2(hw, -hh),
			Vector2(hw, hh),
			Vector2(-hw, hh)
		])
		fill_poly.polygon = pts
		outline.points = pts

	fill_poly.color = Color(pad_col.r, pad_col.g, pad_col.b, 0.28)
	outline.default_color = Color(pad_col.r, pad_col.g, pad_col.b, 0.90)

	if is_paper:
		fill_poly.material = null
		fill_poly.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		outline.material = null
		outline.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		outline.joint_mode = Line2D.LINE_JOINT_SHARP
	elif is_hatch:
		fill_poly.material = _get_preview_fill_hatch_mat()
		outline.material = _get_preview_line_hatch_mat()
	else:
		fill_poly.material = null
		outline.material = null

	node.add_child(fill_poly)
	node.add_child(outline)

	_play_sfx_sweep(0.75, 1.25, 0.12, -22.0)

	var locks: Array = []
	if sweep_lock_id > 0:
		locks.append(sweep_lock_id)

	active_telegraphs.append({
		"type": "pad_preview",
		"duration": 0.65 if sweep_lock_id > 0 else 1.05,
		"timer": 0.0,
		"node": node,
		"pos": pos,
		"is_jump": is_jump,
		"rot": rot,
		"bypass_cap": bypass_cap,
		"laser_lock_ids": locks
	})

func _get_pad_visual_nodes(pad_node: Node2D) -> Array[CanvasItem]:
	var visuals: Array[CanvasItem] = []
	var pad_canvas = pad_node.get_node_or_null("PadCanvas")
	if is_instance_valid(pad_canvas):
		for child in pad_canvas.get_children():
			if child is CanvasItem:
				visuals.append(child)
	for child in pad_node.get_children():
		if child is CanvasItem:
			visuals.append(child)
	return visuals

func _activate_pad_from_telegraph(tg: Dictionary) -> void:
	if not spawn_pads:
		return
	if not tg.get("bypass_cap", false) and active_pads.size() >= 5:
		return
	var is_jump: bool = tg["is_jump"]
	var pad: Node2D = (jump_pad_scene if is_jump else bounce_pad_scene).instantiate()
	pad.position = tg["pos"]
	if not is_jump:
		pad.rotation = tg["rot"]
	if is_jump and "vanish_on_use" in pad:
		pad.set("vanish_on_use", false)
	hazards_container.add_child(pad)
	_play_sfx_sweep(0.92, 1.58, 0.16, -15.0, Tween.TRANS_BACK, Tween.EASE_OUT)

	var visuals: Array[CanvasItem] = _get_pad_visual_nodes(pad)
	if not visuals.is_empty():
		var tw = pad.create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		for v in visuals:
			if v is Node2D:
				v.scale = Vector2.ZERO
				tw.tween_property(v, "scale", Vector2.ONE, 0.34)
			v.modulate.a = 0.0
			tw.tween_property(v, "modulate:a", 1.0, 0.26)

	var inherited_locks: Array = tg.get("laser_lock_ids", []).duplicate()
	var pad_data: Dictionary = {
		"node": pad,
		"is_jump": is_jump,
		"timer": 0.0,
		"duration": randf_range(11.0, 16.0),
		"closing": false,
		"used": false,
		"laser_lock_ids": inherited_locks
	}

	if is_jump:
		var on_body_entered: Callable = func(body: Node) -> void:
			if is_instance_valid(body) and (body.is_in_group("player") or body is Player):
				if not ("dead" in body and body.get("dead")):
					_on_jump_pad_used(pad_data)
		if pad.has_signal("body_entered"):
			pad.connect("body_entered", on_body_entered)
		for child in pad.get_children():
			if child is Area2D and child.has_signal("body_entered"):
				child.connect("body_entered", on_body_entered)
		var sig_names: Array[String] = ["pad_used", "used", "jumped", "activated"]
		for sig_name: String in sig_names:
			if pad.has_signal(sig_name):
				pad.connect(sig_name, func() -> void:
					_on_jump_pad_used(pad_data)
				)

	active_pads.append(pad_data)

func _on_jump_pad_used(pad_data: Dictionary) -> void:
	if _is_pad_locked_by_laser(pad_data):
		return
	if pad_data.get("used", false) or pad_data.get("closing", false):
		return
	pad_data["used"] = true
	var post_jump_delay: float = 0.45
	var close_anim_dur: float = 0.45
	pad_data["duration"] = minf(pad_data["duration"], pad_data["timer"] + post_jump_delay + close_anim_dur)

func _update_active_pads(delta: float) -> void:
	var player = get_tree().get_first_node_in_group("player")
	for i in range(active_pads.size() - 1, -1, -1):
		var p = active_pads[i]
		var node = p["node"]
		if not is_instance_valid(node):
			active_pads.remove_at(i)
			continue

		var had_locks: bool = not p.get("laser_lock_ids", []).is_empty()
		var still_locked: bool = _is_pad_locked_by_laser(p)
		if had_locks and not still_locked:
			p["duration"] = minf(p["duration"], p["timer"] + 0.45)

		if not still_locked and p.get("is_jump", false) and not p.get("used", false) and not p.get("closing", false):
			if is_instance_valid(player) and not player.dead and player.is_jumping:
				if (node is Area2D and node.overlaps_body(player)) or node.global_position.distance_to(player.global_position) <= 16.0:
					_on_jump_pad_used(p)

		p["timer"] += delta
		if still_locked:
			continue

		var remaining: float = float(p["duration"]) - float(p["timer"])
		if remaining <= 0.45 and not p["closing"]:
			p["closing"] = true
			_play_sfx_sweep(1.10, 0.58, 0.15, -21.0)
			if "monitoring" in node:
				node.set("monitoring", false)
			if "monitorable" in node:
				node.set("monitorable", false)
			var visuals = _get_pad_visual_nodes(node)
			if not visuals.is_empty():
				var tw = node.create_tween().set_parallel(true).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
				for v in visuals:
					if v is Node2D:
						tw.tween_property(v, "scale", Vector2.ZERO, 0.40)
					tw.tween_property(v, "modulate:a", 0.0, 0.36)

		if float(p["timer"]) >= float(p["duration"]):
			node.queue_free()
			active_pads.remove_at(i)

func _is_player_on_active_pad(player_node: Node2D) -> bool:
	if not is_instance_valid(player_node):
		return false
	for p in active_pads:
		var node = p.get("node", null)
		if is_instance_valid(node):
			if player_node.global_position.distance_to(node.global_position) <= 16.0:
				return true
	return false

func _make_circle_poly(radius: float, count: int = 12) -> PackedVector2Array:
	var pts = PackedVector2Array()
	for i in range(count):
		var a = (float(i) / float(count)) * TAU
		pts.append(Vector2(cos(a) * radius, sin(a) * radius))
	return pts

func _play_sfx(pitch: float, vol_db: float) -> void:
	var p = AudioStreamPlayer.new()
	p.stream = laser_sfx_stream
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	p.volume_db = vol_db
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)

func _play_sfx_sweep(start_pitch: float, end_pitch: float, duration: float, vol_db: float, trans: int = Tween.TRANS_QUAD, ease_type: int = Tween.EASE_OUT) -> void:
	var p = AudioStreamPlayer.new()
	p.stream = laser_sfx_stream
	var jitter = randf_range(0.95, 1.05)
	p.pitch_scale = maxf(0.05, start_pitch * jitter)
	p.volume_db = vol_db
	add_child(p)
	p.play()
	var tw = p.create_tween().set_parallel(true)
	tw.tween_property(p, "pitch_scale", maxf(0.05, end_pitch * jitter), duration).set_trans(trans).set_ease(ease_type)
	tw.tween_property(p, "volume_db", vol_db - 6.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	p.finished.connect(p.queue_free)

func _play_laser_fire_sfx(is_rotating: bool = false) -> void:
	var zap = AudioStreamPlayer.new()
	zap.stream = laser_sfx_stream
	zap.pitch_scale = randf_range(2.6, 2.9) if is_rotating else randf_range(3.05, 3.45)
	zap.volume_db = -8.5
	add_child(zap)
	zap.play()
	var z_tw = zap.create_tween()
	var z_target = 0.52 if is_rotating else 0.64
	var z_dur = 0.22 if is_rotating else 0.17
	z_tw.tween_property(zap, "pitch_scale", z_target, z_dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	zap.finished.connect(zap.queue_free)

	var hum = AudioStreamPlayer.new()
	hum.stream = laser_sfx_stream
	var base_h = 1.18 if is_rotating else 1.42
	hum.pitch_scale = base_h
	hum.volume_db = -10.5
	add_child(hum)
	hum.play()
	var h_tw = hum.create_tween()
	h_tw.tween_property(hum, "pitch_scale", base_h * 1.42, 0.045).set_trans(Tween.TRANS_SINE)
	h_tw.tween_property(hum, "pitch_scale", base_h * 0.78, 0.05).set_trans(Tween.TRANS_SINE)
	h_tw.tween_property(hum, "pitch_scale", base_h * 1.25, 0.055).set_trans(Tween.TRANS_SINE)
	h_tw.tween_property(hum, "pitch_scale", base_h * 0.62, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var h_vol_tw = hum.create_tween()
	h_vol_tw.tween_property(hum, "volume_db", -22.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	hum.finished.connect(hum.queue_free)

	var sub = AudioStreamPlayer.new()
	sub.stream = laser_sfx_stream
	sub.pitch_scale = randf_range(0.36, 0.44)
	sub.volume_db = -11.5
	add_child(sub)
	sub.play()
	var s_tw = sub.create_tween()
	s_tw.tween_property(sub, "pitch_scale", 0.18, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	sub.finished.connect(sub.queue_free)

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	_reset_death_music_effect()
	var cam = get_node_or_null("Camera")
	if is_instance_valid(cam):
		cam.zoom = Vector2.ONE

func _shake_camera(duration: float, magnitude: float) -> void:
	var cam = get_node_or_null("Camera")
	if is_instance_valid(cam) and cam.has_method("shake"):
		cam.shake(magnitude, 12.0)

func on_player_died() -> void:
	if not is_game_over:
		is_game_over = true
		_play_death_music_effect()

func start_custom_player_death(dead_player: Player) -> bool:
	if is_game_over:
		return true
	if is_instance_valid(dead_player) and is_point_in_lava(dead_player.global_position):
		return false
	is_game_over = true

	var death_pos = dead_player.global_position if is_instance_valid(dead_player) else Vector2.ZERO
	var cam = get_node_or_null("Camera")
	var orig_zoom = cam.zoom if is_instance_valid(cam) else Vector2.ONE
	var orig_cam_pos = cam.position if is_instance_valid(cam) else Vector2.ZERO

	if is_instance_valid(dead_player):
		if is_instance_valid(dead_player.visuals):
			var death_tw = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			var tilt_dir = -1.0 if dead_player.velocity.x < 0.0 else 1.0
			death_tw.tween_property(dead_player.visuals, "scale", Vector2(1.16, 0.84), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			death_tw.parallel().tween_property(dead_player.visuals, "rotation", dead_player.visuals.rotation + tilt_dir * 0.28, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			death_tw.tween_property(dead_player.visuals, "scale", Vector2.ZERO, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			death_tw.parallel().tween_property(dead_player.visuals, "modulate:a", 0.0, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if is_instance_valid(dead_player.foreground_visuals):
			dead_player.foreground_visuals.visible = false

	var death_canvas = CanvasLayer.new()
	death_canvas.layer = 180
	death_canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(death_canvas)

	var pulse_rect = ColorRect.new()
	pulse_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pulse_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	pulse_rect.color = Global.current_theme_colors.get("main", Color.WHITE)
	pulse_rect.modulate.a = 0.16
	death_canvas.add_child(pulse_rect)

	var p_tw = pulse_rect.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	p_tw.tween_property(pulse_rect, "modulate:a", 0.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	p_tw.chain().tween_callback(death_canvas.queue_free)

	if is_instance_valid(cam):
		if cam.has_method("shake"):
			cam.shake(3.5, 12.0)
		var cam_tw = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		cam_tw.tween_property(cam, "zoom", Vector2(1.06, 1.06), 0.50)
		cam_tw.tween_property(cam, "position", (death_pos * 0.20).round(), 0.50)

	_play_dramatic_death_sfx(dead_player)
	_play_death_music_effect()
	_spawn_death_shards(death_pos)

	Engine.time_scale = 0.22
	var ts_tw = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	ts_tw.tween_method(func(val: float): Engine.time_scale = val, 0.22, 1.0, 1.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

	var seq_tw = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	seq_tw.tween_interval(1.10)
	seq_tw.tween_callback(func():
		Engine.time_scale = 1.0
		if is_instance_valid(cam):
			var reset_cam_tw = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			reset_cam_tw.tween_property(cam, "zoom", orig_zoom, 0.35)
			reset_cam_tw.tween_property(cam, "position", orig_cam_pos, 0.35)
		on_player_death_finished()
	)

	return true

func _clear_all_active_hazards() -> void:
	for p in active_pits:
		if is_instance_valid(p.get("root", null)):
			p["root"].queue_free()
	active_pits.clear()

	for tg in active_telegraphs:
		if is_instance_valid(tg.get("node", null)):
			tg["node"].queue_free()
	active_telegraphs.clear()

	for l in active_lasers:
		if is_instance_valid(l.get("node", null)):
			l["node"].queue_free()
	active_lasers.clear()

	for rl in active_rotating_lasers:
		if is_instance_valid(rl.get("node", null)):
			rl["node"].queue_free()
	active_rotating_lasers.clear()

	for s in active_shards:
		if is_instance_valid(s.get("root", null)):
			s["root"].queue_free()
	active_shards.clear()

	for bk in active_bonus_keys:
		if is_instance_valid(bk.get("root", null)):
			bk["root"].queue_free()
	active_bonus_keys.clear()

	for b in get_tree().get_nodes_in_group("exploding_ball"):
		if is_instance_valid(b):
			b.queue_free()

func _play_dramatic_death_sfx(dead_player: Player = null) -> void:
	var death_snd = null
	if is_instance_valid(dead_player) and "dash_sound" in dead_player and is_instance_valid(dead_player.dash_sound):
		death_snd = dead_player.dash_sound.duplicate()
		dead_player.add_child(death_snd)
	elif laser_sfx_stream:
		death_snd = AudioStreamPlayer.new()
		death_snd.stream = laser_sfx_stream
		add_child(death_snd)

	if not death_snd:
		return

	death_snd.process_mode = Node.PROCESS_MODE_ALWAYS
	death_snd.pitch_scale = 0.26
	death_snd.volume_db = -1.5
	death_snd.play()

	var s_tw = death_snd.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	s_tw.tween_property(death_snd, "pitch_scale", 0.12, 1.80).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	s_tw.parallel().tween_property(death_snd, "volume_db", -14.0, 1.80).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	death_snd.finished.connect(death_snd.queue_free)

	var sub_snd = AudioStreamPlayer.new()
	sub_snd.stream = laser_sfx_stream if laser_sfx_stream else (dead_player.dash_sound.stream if is_instance_valid(dead_player) and "dash_sound" in dead_player and is_instance_valid(dead_player.dash_sound) else null)
	if sub_snd.stream:
		sub_snd.process_mode = Node.PROCESS_MODE_ALWAYS
		sub_snd.pitch_scale = 0.14
		sub_snd.volume_db = -3.0
		add_child(sub_snd)
		sub_snd.play()

		var sub_tw = sub_snd.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		sub_tw.tween_property(sub_snd, "pitch_scale", 0.10, 1.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		sub_tw.parallel().tween_property(sub_snd, "volume_db", -20.0, 1.85)
		sub_snd.finished.connect(sub_snd.queue_free)

func _play_death_music_effect() -> void:
	if not ("music_player" in Global) or not is_instance_valid(Global.music_player):
		return

	if _death_audio_tween and _death_audio_tween.is_valid():
		_death_audio_tween.kill()
	if "music_tween" in Global and Global.music_tween and Global.music_tween.is_running():
		Global.music_tween.kill()

	var lp: AudioEffectLowPassFilter = Global.music_lowpass_filter if ("music_lowpass_filter" in Global and is_instance_valid(Global.music_lowpass_filter)) else null
	var lb_cutoff: float = Global.MUSIC_CUTOFF_LEADERBOARD_HZ if "MUSIC_CUTOFF_LEADERBOARD_HZ" in Global else 2200.0
	var lb_db: float = Global.MUSIC_LEADERBOARD_VOLUME_DB if "MUSIC_LEADERBOARD_VOLUME_DB" in Global else -13.5

	_death_audio_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

	_death_audio_tween.set_parallel(true)
	_death_audio_tween.tween_property(Global.music_player, "pitch_scale", 0.42, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_death_audio_tween.tween_property(Global.music_player, "volume_db", -17.5, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if lp:
		_death_audio_tween.tween_property(lp, "cutoff_hz", 320.0, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		_death_audio_tween.tween_property(lp, "resonance", 0.78, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	_death_audio_tween.chain().set_parallel(true)
	_death_audio_tween.tween_property(Global.music_player, "pitch_scale", 1.0, 0.87).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_death_audio_tween.tween_property(Global.music_player, "volume_db", lb_db, 0.87).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if lp:
		_death_audio_tween.tween_property(lp, "cutoff_hz", lb_cutoff, 0.87).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		_death_audio_tween.tween_property(lp, "resonance", 0.52, 0.87).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _reset_death_music_effect(animate: bool = false) -> void:
	if _death_audio_tween and _death_audio_tween.is_valid():
		_death_audio_tween.kill()

	var has_player: bool = "music_player" in Global and is_instance_valid(Global.music_player)
	var lp: AudioEffectLowPassFilter = Global.music_lowpass_filter if ("music_lowpass_filter" in Global and is_instance_valid(Global.music_lowpass_filter)) else null
	var target_db: float = Global.MUSIC_VOLUME_DB if "MUSIC_VOLUME_DB" in Global else -12.0
	var target_cutoff: float = Global.MUSIC_CUTOFF_NORMAL_HZ if "MUSIC_CUTOFF_NORMAL_HZ" in Global else 20500.0

	if not animate:
		if has_player:
			Global.music_player.pitch_scale = 1.0
			Global.music_player.volume_db = target_db
		if lp:
			lp.cutoff_hz = target_cutoff
			lp.resonance = 0.5
		return

	if not has_player and not lp:
		return
	if "music_tween" in Global and Global.music_tween and Global.music_tween.is_running():
		Global.music_tween.kill()

	_death_audio_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_death_audio_tween.set_parallel(true)

	if has_player:
		_death_audio_tween.tween_property(Global.music_player, "pitch_scale", 1.0, MUSIC_UNMUFFLE_DURATION)\
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_death_audio_tween.tween_property(Global.music_player, "volume_db", target_db, MUSIC_UNMUFFLE_DURATION)\
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if lp:
		var from_log: float = log(maxf(lp.cutoff_hz, 20.0))
		var to_log: float = log(target_cutoff)
		_death_audio_tween.tween_method(func(v: float) -> void:
			lp.cutoff_hz = exp(lerpf(from_log, to_log, v))
		, 0.0, 1.0, MUSIC_UNMUFFLE_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_death_audio_tween.tween_property(lp, "resonance", 0.5, MUSIC_UNMUFFLE_DURATION)\
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _spawn_death_shards(center: Vector2) -> void:
	var shard_canvas = CanvasLayer.new()
	shard_canvas.layer = 135
	shard_canvas.follow_viewport_enabled = true
	shard_canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(shard_canvas)

	var shadow_container = Node2D.new()
	shadow_container.process_mode = Node.PROCESS_MODE_ALWAYS
	shard_canvas.add_child(shadow_container)

	var shard_container = Node2D.new()
	shard_container.process_mode = Node.PROCESS_MODE_ALWAYS
	shard_canvas.add_child(shard_container)

	var main_col: Color = Global.current_theme_colors.get("main", Color.WHITE)
	var sub_col: Color = Global.current_theme_colors.get("sub", Color("#fae877"))
	var err_col: Color = Global.current_theme_colors.get("error", Color("#f92672"))

	var is_paper = _is_paper_style()
	var is_hatch = _is_hatch_style()
	var hatch_mat = _get_death_shard_hatch_mat() if is_hatch else null
	var shadow_mat = _get_shadow_hatch_mat() if (is_hatch and not is_paper) else null
	var shadow_col = _get_shadow_color()

	for i in range(12):
		var s_size = randf_range(1.5, 2.8)
		var p1 = Vector2(-s_size, -s_size)
		var p2 = Vector2(s_size, -s_size)
		var p3 = Vector2(s_size, s_size)
		var p4 = Vector2(-s_size, s_size)
		var poly = PackedVector2Array([p1, p2, p3, p4])

		var spawn_pos = center + Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0))

		var shadow = Polygon2D.new()
		shadow.process_mode = Node.PROCESS_MODE_ALWAYS
		shadow.polygon = poly
		shadow.position = spawn_pos + Vector2(3.0, 3.0)
		shadow.color = shadow_col
		if shadow_mat != null:
			shadow.material = shadow_mat
		shadow_container.add_child(shadow)

		var shard = Polygon2D.new()
		shard.process_mode = Node.PROCESS_MODE_ALWAYS
		shard.polygon = poly
		shard.position = spawn_pos
		if is_paper:
			shard.material = paper_player_mat
		elif is_hatch:
			shard.material = hatch_mat
		else:
			shard.material = null

		if i % 3 == 0:
			shard.color = err_col
		elif i % 3 == 1:
			shard.color = sub_col
		else:
			shard.color = main_col
		shard_container.add_child(shard)

		var angle = randf() * TAU
		var spd = randf_range(45.0, 95.0)
		var vel = Vector2(cos(angle), sin(angle)) * spd
		var end_pos = spawn_pos + vel * 0.9 + Vector2(0.0, randf_range(8.0, 20.0))
		var rot_amount = randf_range(-4.0, 4.0)

		var s_tw = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
		s_tw.tween_property(shard, "position", end_pos, 1.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		s_tw.tween_property(shadow, "position", end_pos + Vector2(3.0, 3.0), 1.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		s_tw.tween_property(shard, "rotation", rot_amount, 1.45)
		s_tw.tween_property(shadow, "rotation", rot_amount, 1.45)
		s_tw.tween_property(shard, "scale", Vector2.ZERO, 1.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		s_tw.tween_property(shadow, "scale", Vector2.ZERO, 1.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		s_tw.tween_property(shard, "modulate:a", 0.0, 1.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		s_tw.tween_property(shadow, "modulate:a", 0.0, 1.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	var clean_tw = shard_canvas.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	clean_tw.tween_interval(1.6)
	clean_tw.tween_callback(shard_canvas.queue_free)

func on_player_death_finished() -> bool:
	is_level_completed = true
	var pts: int = int(floor(survival_time))
	if is_instance_valid(complete_ui):
		complete_ui.show_infinite_complete(pts)
		return true
	return false

func _cycle_palette_on_retry() -> void:
	if Global.has_method("pick_random_theme"):
		Global.pick_random_theme(false, Global.INFINITE_THEME_TRANSITION_DURATION)

func reset_timer() -> void:
	Engine.time_scale = 1.0
	_reset_death_music_effect(true)
	var cam = get_node_or_null("Camera")
	if is_instance_valid(cam):
		cam.zoom = Vector2.ONE
	if is_level_completed:
		return
	survival_time = 0.0
	_last_milestone_pts = 0
	_last_palette_pts = 0
	has_started = false
	is_game_over = false
	mega_laser_event_timer = 30.0
	mega_laser_hazard_quiet_timer = 0.0
	bonus_key_event_timer = 6.0
	_clear_all_active_hazards()
	_hide_static_jump_pads()
	_cycle_palette_on_retry()
	_refresh_all_visual_styles()
	if is_instance_valid(timer_hud):
		timer_hud.set_points(0)
	_show_start_prompt()

func open_leaderboard_view(on_close_cb: Callable = Callable()) -> void:
	_setup_timer_and_ui()
	if is_instance_valid(complete_ui):
		complete_ui.show_view_only("Infinite", "infinite", on_close_cb)

func spawn_death_markers() -> void:
	for marker_pos in Global.death_markers[scene_file_path]:
		add_death_marker(marker_pos)

func add_death_marker(marker_pos: Vector2) -> void:
	if is_instance_valid(death_markers_container):
		var marker = death_marker_scene.instantiate()
		death_markers_container.add_child(marker)
		marker.global_position = marker_pos

func _setup_paper_background() -> void:
	if has_node("PaperBackgroundCanvas"):
		return
	var bg_canvas = CanvasLayer.new()
	bg_canvas.name = "PaperBackgroundCanvas"
	bg_canvas.layer = -120
	var bg_tex = TextureRect.new()
	bg_tex.name = "BackgroundTexture"
	bg_tex.texture = preload("res://Assets/Textures/Paper/paper_crumpled_graph.jpg")
	bg_tex.modulate = Color.WHITE
	bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_canvas.add_child(bg_tex)
	add_child(bg_canvas)
	bg_canvas.visible = _is_paper_style()

func _on_theme_color_changed(_key: String, _color: Color) -> void:
	_refresh_all_visual_styles()

func _on_hatch_theme_changed(_is_hatch: bool) -> void:
	_refresh_all_visual_styles()

func _on_style_changed(style: String) -> void:
	var bg_canvas = get_node_or_null("PaperBackgroundCanvas")
	if is_instance_valid(bg_canvas):
		var bg_tex = bg_canvas.get_node_or_null("BackgroundTexture") as TextureRect
		if is_instance_valid(bg_tex):
			bg_tex.texture = preload("res://Assets/Textures/Paper/paper_crumpled_graph.jpg")
			bg_tex.modulate = Color.WHITE
		bg_canvas.visible = (style == "paper")
	_refresh_all_visual_styles()

func _refresh_all_visual_styles() -> void:
	var is_hatch = _is_hatch_style() and not _is_paper_style()
	if is_instance_valid(border_line):
		var sc = _get_sub_color()
		border_line.material = _get_preview_line_hatch_mat() if is_hatch else null
		border_line.default_color = Color(sc.r, sc.g, sc.b, 0.92 if is_hatch else 0.85)
	if is_instance_valid(border_shadow_line):
		border_shadow_line.material = _get_shadow_hatch_mat() if is_hatch else null
		border_shadow_line.default_color = _get_shadow_color()

	for p in active_pits:
		_style_pit_nodes(p)
	_refresh_all_pit_shadows()
	for tg in active_telegraphs:
		var node = tg["node"]
		_style_telegraph_node(node)
	for bp in active_ball_previews:
		if is_instance_valid(bp):
			_style_telegraph_node(bp)
	for s in active_shards:
		_style_shard_nodes(s)
	for bk in active_bonus_keys:
		_style_bonus_key_nodes(bk)
	_update_start_prompt_style()

func _setup_start_prompt_ui() -> void:
	if is_instance_valid(start_prompt_container):
		return
	start_prompt_canvas = CanvasLayer.new()
	start_prompt_canvas.name = "StartPromptCanvas"
	start_prompt_canvas.layer = 145
	add_child(start_prompt_canvas)

	start_prompt_container = Control.new()
	start_prompt_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_prompt_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	start_prompt_canvas.add_child(start_prompt_container)

	start_prompt_label = Label.new()
	start_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	start_prompt_label.anchors_preset = Control.PRESET_CENTER_BOTTOM
	start_prompt_label.anchor_left = 0.5
	start_prompt_label.anchor_right = 0.5
	start_prompt_label.anchor_top = 1.0
	start_prompt_label.anchor_bottom = 1.0
	start_prompt_label.offset_left = -120.0
	start_prompt_label.offset_right = 120.0
	start_prompt_label.offset_top = -28.0
	start_prompt_label.offset_bottom = -12.0
	start_prompt_label.text = "press any button to start"
	start_prompt_container.add_child(start_prompt_label)
	_update_start_prompt_style()

func _update_start_prompt_style() -> void:
	if not is_instance_valid(start_prompt_label):
		return
	var is_paper = (Global.current_style == "paper")
	var font = preload("res://Fonts/FirstTimeWriting.ttf") if is_paper else preload("res://Fonts/Desert 6.ttf")
	start_prompt_label.texture_filter = Control.TEXTURE_FILTER_LINEAR if is_paper else Control.TEXTURE_FILTER_NEAREST
	start_prompt_label.add_theme_font_override("font", font)
	start_prompt_label.add_theme_font_size_override("font_size", 10 if is_paper else 16)
	var col = Global.current_theme_colors.get("sub", Color("#fae877"))
	if is_paper:
		col = Color("#222f3e")
		start_prompt_label.material = preload("res://Assets/Textures/Paper/mat_paper_text.tres")
	else:
		start_prompt_label.material = null
	start_prompt_label.add_theme_color_override("font_color", col)

func _show_start_prompt() -> void:
	if not is_instance_valid(start_prompt_container):
		_setup_start_prompt_ui()
	if not is_instance_valid(start_prompt_container):
		return
	start_prompt_container.visible = true
	start_prompt_container.modulate.a = 0.0
	_update_start_prompt_style()
	if start_prompt_tween and start_prompt_tween.is_valid():
		start_prompt_tween.kill()
	var col = Global.current_theme_colors.get("sub", Color("#fae877"))
	var is_paper = (Global.current_style == "paper")
	if is_paper:
		col = Color("#222f3e")
	var target_col = col.lerp(Global.current_theme_colors.get("caret", col), 0.35) if not is_paper else col.lerp(Color("#718093"), 0.5)
	start_prompt_tween = create_tween().set_loops().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	start_prompt_tween.tween_property(start_prompt_label, "theme_override_colors/font_color", target_col, 1.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	start_prompt_tween.parallel().tween_property(start_prompt_container, "modulate:a", 0.40, 1.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	start_prompt_tween.tween_property(start_prompt_label, "theme_override_colors/font_color", col, 1.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	start_prompt_tween.parallel().tween_property(start_prompt_container, "modulate:a", 1.0, 1.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _fade_out_start_prompt() -> void:
	if start_prompt_tween and start_prompt_tween.is_valid():
		start_prompt_tween.kill()
	if is_instance_valid(start_prompt_container):
		var tw = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(start_prompt_container, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func():
			if is_instance_valid(start_prompt_container):
				start_prompt_container.visible = false
		)

func load_touch_manager():
	var touch_manager = touch_manager_path.instantiate()
	pause_ui.add_child(touch_manager)
