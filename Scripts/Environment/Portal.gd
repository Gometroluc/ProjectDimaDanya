extends Area2D

var next_level_path: String = ""
@export var rotation_speed_outer: float = 1.2
@export var rotation_speed_inner: float = -1.8
@export var bob_speed: float = 1.5
@export var bob_height: float = 1.2
@export var starts_locked: bool = false
@export var two_player_open_radius: float = 28.0

@onready var outer_ring: Polygon2D = $PortalCanvas/Visuals/OuterRing
@onready var inner_ring: Polygon2D = $PortalCanvas/Visuals/InnerRing
@onready var core_ring: Polygon2D = $PortalCanvas/Visuals/CoreRing
@onready var shadow_generator: Node = $ShadowGenerator

var base_position: Vector2
var time: float = 0.0
var is_triggered: bool = false

var _is_locked: bool = false
var _is_unlocking: bool = false
var _external_unlocked: bool = false
var _required_keys: int = 0
var _collected_keys: int = 0
var _unlock_spin_boost: float = 0.0
var _lock_bump_cooldown: float = 0.0

var _col_caret: Color = Color.WHITE
var _col_sub: Color = Color(0.55, 0.55, 0.6, 1.0)
var _col_main: Color = Color.WHITE

var hatch_mat_outer: ShaderMaterial = null
var hatch_mat_inner: ShaderMaterial = null
var hatch_mat_core: ShaderMaterial = null

const CLOSED_OUTER_SCALE := Vector2(0.86, 0.86)
const CLOSED_INNER_SCALE := Vector2(0.62, 0.62)
const CLOSED_CORE_SCALE := Vector2(0.25, 0.25)

func _ready() -> void:
	base_position = position
	body_entered.connect(_on_body_entered)
	add_to_group("portal")
	_auto_detect_next_level()

	if is_instance_valid(outer_ring) and is_instance_valid(shadow_generator):
		shadow_generator.set_poly(outer_ring)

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
		if "current_theme_colors" in global_node and not global_node.current_theme_colors.is_empty():
			_update_theme_colors(global_node.current_theme_colors)

	if starts_locked or _required_keys > 0:
		_set_locked_state(true, false)
	else:
		_set_locked_state(false, false)

	call_deferred("_update_two_player_lock", false)

func _get_level_scene_root() -> Node:
	var current_scene := get_tree().current_scene
	if is_instance_valid(current_scene):
		return current_scene
	if is_instance_valid(owner) and not owner.scene_file_path.is_empty():
		return owner
	var node := get_parent()
	while is_instance_valid(node):
		if not node.scene_file_path.is_empty():
			return node
		node = node.get_parent()
	return null

func _auto_detect_next_level() -> void:
	var current_scene := _get_level_scene_root()
	if not is_instance_valid(current_scene):
		return

	var scene_path := current_scene.scene_file_path
	var regex := RegEx.new()
	regex.compile("^Level(\\d+)\\.tscn$")
	var match_res := regex.search(scene_path.get_file())

	if match_res:
		var next_num := int(match_res.get_string(1)) + 1
		var next_path := scene_path.get_base_dir().path_join("Level%d.tscn" % next_num)
		if ResourceLoader.exists(next_path):
			next_level_path = next_path
			if "is_final_level" in current_scene:
				current_scene.is_final_level = false
			return

	next_level_path = ""
	if "is_final_level" in current_scene:
		current_scene.is_final_level = true

func register_key() -> void:
	_required_keys += 1
	if not is_triggered:
		_set_locked_state(true, false)

func collect_key() -> void:
	_collected_keys += 1
	if _is_locked and _collected_keys >= maxi(_required_keys, 1):
		unlock_portal()

func unlock_portal() -> void:
	_external_unlocked = true
	if _is_two_player_mode() and not _are_all_players_near():
		return
	if not _is_locked:
		return
	_set_locked_state(false, true)

func relock_portal() -> void:
	_collected_keys = 0
	_external_unlocked = false
	if starts_locked or _required_keys > 0 or _is_two_player_mode():
		_set_locked_state(true, true)

func _get_active_players() -> Array[Node]:
	var tree := get_tree()
	if not tree:
		return []
	var result: Array[Node] = []
	for p in tree.get_nodes_in_group("player"):
		if is_instance_valid(p) and not p.is_queued_for_deletion() and not ("is_preview" in p and p.is_preview):
			result.append(p)
	return result

func _is_two_player_mode() -> bool:
	return _get_active_players().size() >= 2

func _are_all_players_near() -> bool:
	var players := _get_active_players()
	if players.size() < 2:
		return false
	for p in players:
		if "dead" in p and p.dead:
			return false
		if p is Node2D and p.global_position.distance_to(global_position) > two_player_open_radius:
			return false
	return true

func _can_open_by_keys() -> bool:
	var keys_ok := (_required_keys == 0 or _collected_keys >= _required_keys)
	var start_ok := (not starts_locked or _external_unlocked)
	return keys_ok and start_ok

func _update_two_player_lock(animate: bool = true) -> void:
	if is_triggered or not _is_two_player_mode():
		return
	var should_be_open := _can_open_by_keys() and _are_all_players_near()
	if should_be_open and _is_locked:
		_set_locked_state(false, animate)
		for overlapping in get_overlapping_bodies():
			if overlapping is Node2D and (overlapping.is_in_group("player") or overlapping.name.begins_with("Player") or overlapping is CharacterBody2D):
				_on_body_entered(overlapping)
				break
	elif not should_be_open and not _is_locked:
		_set_locked_state(true, animate)

func _set_locked_state(locked: bool, animate: bool) -> void:
	_is_locked = locked

	if locked:
		_is_unlocking = false
		if animate:
			_play_close_animation()
		else:
			if is_instance_valid(outer_ring):
				outer_ring.scale = CLOSED_OUTER_SCALE
			if is_instance_valid(inner_ring):
				inner_ring.scale = CLOSED_INNER_SCALE
			if is_instance_valid(core_ring):
				core_ring.scale = CLOSED_CORE_SCALE
			_refresh_ring_colors()
	else:
		if animate:
			_play_unlock_animation()
		else:
			if is_instance_valid(outer_ring):
				outer_ring.scale = Vector2.ONE
			if is_instance_valid(inner_ring):
				inner_ring.scale = Vector2.ONE
			if is_instance_valid(core_ring):
				core_ring.scale = Vector2.ONE
			_refresh_ring_colors()

func _play_close_animation() -> void:
	_refresh_ring_colors()
	var tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if is_instance_valid(outer_ring):
		tw.tween_property(outer_ring, "scale", CLOSED_OUTER_SCALE, 0.25)
	if is_instance_valid(inner_ring):
		tw.tween_property(inner_ring, "scale", CLOSED_INNER_SCALE, 0.25)
	if is_instance_valid(core_ring):
		tw.tween_property(core_ring, "scale", CLOSED_CORE_SCALE, 0.25)

func _play_unlock_animation() -> void:
	_is_unlocking = true
	_play_unlock_sound()
	_unlock_spin_boost = 16.0

	var boost_tw = create_tween()
	boost_tw.tween_property(self, "_unlock_spin_boost", 0.0, 0.85)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	var color_tw = create_tween().set_parallel(true)
	if is_instance_valid(outer_ring):
		color_tw.tween_property(outer_ring, "color", _col_caret, 0.22)
	if is_instance_valid(inner_ring):
		color_tw.tween_property(inner_ring, "color", _col_sub, 0.22)
	if is_instance_valid(core_ring):
		color_tw.tween_property(core_ring, "color", _col_main, 0.22)

	if is_instance_valid(outer_ring):
		var out_tw = create_tween()
		out_tw.tween_property(outer_ring, "scale", Vector2(0.74, 0.74), 0.07)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		out_tw.tween_property(outer_ring, "scale", Vector2(1.34, 1.34), 0.16)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		out_tw.tween_property(outer_ring, "scale", Vector2.ONE, 0.28)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if is_instance_valid(inner_ring):
		var in_tw = create_tween()
		in_tw.tween_property(inner_ring, "scale", Vector2(0.50, 0.50), 0.07)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		in_tw.tween_property(inner_ring, "scale", Vector2(1.40, 1.40), 0.18)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		in_tw.tween_property(inner_ring, "scale", Vector2.ONE, 0.28)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if is_instance_valid(core_ring):
		var core_tw = create_tween()
		core_tw.tween_interval(0.06)
		core_tw.tween_property(core_ring, "scale", Vector2(1.50, 1.50), 0.20)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		core_tw.tween_property(core_ring, "scale", Vector2.ONE, 0.22)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		core_tw.tween_callback(func():
			_is_unlocking = false
		)

func _play_closed_bump() -> void:
	if _lock_bump_cooldown > 0.0:
		return
	_lock_bump_cooldown = 0.4

	if is_instance_valid(outer_ring):
		var out_tw = create_tween()
		out_tw.tween_property(outer_ring, "scale", CLOSED_OUTER_SCALE * 0.88, 0.06)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		out_tw.tween_property(outer_ring, "scale", CLOSED_OUTER_SCALE, 0.16)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if is_instance_valid(inner_ring):
		var in_tw = create_tween()
		in_tw.tween_property(inner_ring, "scale", CLOSED_INNER_SCALE * 0.84, 0.06)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		in_tw.tween_property(inner_ring, "scale", CLOSED_INNER_SCALE, 0.16)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _create_hatch_mat(dir: int) -> ShaderMaterial:
	var mat = ShaderMaterial.new()
	mat.shader = preload("res://Shaders/hatch_pattern.gdshader")
	mat.set_shader_parameter("direction", dir)
	mat.set_shader_parameter("stripe_interval", 2)
	mat.set_shader_parameter("transparent_bg", true)
	return mat

func _on_hatch_theme_changed(_is_hatch: bool) -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_style" in global_node:
		_update_style(global_node.current_style)

func _update_style(style: String) -> void:
	var global_node = get_node_or_null("/root/Global")
	var is_hatch = is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme()
	if style == "paper":
		var mat = preload("res://Assets/Textures/Paper/mat_paper_portal.tres")
		if is_instance_valid(outer_ring): outer_ring.material = mat
		if is_instance_valid(inner_ring): inner_ring.material = mat
		if is_instance_valid(core_ring): core_ring.material = mat
	elif is_hatch:
		var dir_outer = 0
		var dir_inner = 1
		var dir_core = 3
		if hatch_mat_outer == null:
			hatch_mat_outer = _create_hatch_mat(dir_outer)
		else:
			hatch_mat_outer.set_shader_parameter("direction", dir_outer)
		if hatch_mat_inner == null:
			hatch_mat_inner = _create_hatch_mat(dir_inner)
		else:
			hatch_mat_inner.set_shader_parameter("direction", dir_inner)
		if hatch_mat_core == null:
			hatch_mat_core = _create_hatch_mat(dir_core)
		else:
			hatch_mat_core.set_shader_parameter("direction", dir_core)
		if is_instance_valid(outer_ring): outer_ring.material = hatch_mat_outer
		if is_instance_valid(inner_ring): inner_ring.material = hatch_mat_inner
		if is_instance_valid(core_ring): core_ring.material = hatch_mat_core
	else:
		if is_instance_valid(outer_ring): outer_ring.material = null
		if is_instance_valid(inner_ring): inner_ring.material = null
		if is_instance_valid(core_ring): core_ring.material = null

	if is_instance_valid(global_node) and not global_node.current_theme_colors.is_empty():
		_update_theme_colors(global_node.current_theme_colors)

func _process(delta: float) -> void:
	time += delta
	if _lock_bump_cooldown > 0.0:
		_lock_bump_cooldown = maxf(_lock_bump_cooldown - delta, 0.0)

	_update_two_player_lock(true)

	if _is_locked:
		if is_instance_valid(outer_ring):
			outer_ring.rotation += rotation_speed_outer * 0.18 * delta
		if is_instance_valid(inner_ring):
			inner_ring.rotation += rotation_speed_inner * 0.18 * delta
		if is_instance_valid(core_ring):
			core_ring.rotation += rotation_speed_outer * 0.25 * delta
		var closed_bob = sin(time * bob_speed * 0.5) * (bob_height * 0.35)
		position = base_position + Vector2(0, closed_bob)
		return

	var total_outer_speed = rotation_speed_outer + _unlock_spin_boost
	var total_inner_speed = rotation_speed_inner - _unlock_spin_boost * 1.2

	if is_instance_valid(outer_ring):
		outer_ring.rotation += total_outer_speed * delta
	if is_instance_valid(inner_ring):
		inner_ring.rotation += total_inner_speed * delta
	if is_instance_valid(core_ring):
		core_ring.rotation += total_outer_speed * 1.5 * delta
		if not _is_unlocking:
			var pulse = 1.0 + sin(time * 3.0) * 0.08
			core_ring.scale = Vector2(pulse, pulse)

	var bob = sin(time * bob_speed) * bob_height
	position = base_position + Vector2(0, bob)

func _on_body_entered(body: Node2D) -> void:
	if is_triggered:
		return
	if "dead" in body and body.dead:
		return
	if body.is_in_group("player") or body.name.begins_with("Player") or body is CharacterBody2D:
		if _is_locked:
			_play_closed_bump()
			return
		
		Haptics.play("double_click")

		var lvl = get_tree().current_scene
		if is_instance_valid(lvl) and "is_level_completed" in lvl and lvl.is_level_completed:
			return
		is_triggered = true
		play_portal_sound()

		var global_node = get_node_or_null("/root/Global")
		if is_instance_valid(global_node):
			global_node.saved_level_path = next_level_path

		if is_instance_valid(lvl) and "is_timer_running" in lvl:
			lvl.is_timer_running = false

		var bodies_to_suck: Array[Node2D] = []
		if _is_two_player_mode():
			for p in _get_active_players():
				if p is Node2D:
					bodies_to_suck.append(p)
		elif body is Node2D:
			bodies_to_suck.append(body)

		var suck_duration = 0.24
		var suck_tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		for b in bodies_to_suck:
			if b is CharacterBody2D:
				b.velocity = Vector2.ZERO
				b.set_physics_process(false)
				b.set_process(false)
				b.set_process_input(false)
				b.set_process_unhandled_input(false)
				if "fsm" in b and is_instance_valid(b.fsm):
					b.fsm.process_mode = Node.PROCESS_MODE_DISABLED
				if b.has_node("Collider"):
					b.get_node("Collider").set_deferred("disabled", true)
				if b.has_node("Hitbox"):
					b.get_node("Hitbox").set_deferred("monitoring", false)
					b.get_node("Hitbox").set_deferred("monitorable", false)

			suck_tw.tween_property(b, "global_position", global_position, suck_duration)
			suck_tw.tween_property(b, "scale", Vector2.ZERO, suck_duration)
			suck_tw.tween_property(b, "rotation", b.rotation + PI * 2.0, suck_duration)
			if "visuals" in b and is_instance_valid(b.visuals):
				suck_tw.tween_property(b.visuals, "scale", Vector2.ZERO, suck_duration)

			var base_offset = b.shadows_offset if ("shadows_offset" in b) else Vector2(3, 3)
			suck_tw.tween_method(func(v: float):
				if is_instance_valid(b) and "shadows" in b and is_instance_valid(b.shadows) and b.shadows.has_method("update_shadows"):
					b.shadows.update_shadows(base_offset.lerp(Vector2.ZERO, v), 0.0)
			, 0.0, 1.0, suck_duration)

		if is_instance_valid(outer_ring):
			var ring_tw = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			ring_tw.tween_property(outer_ring, "scale", Vector2(1.3, 1.3), suck_duration * 0.5)
			ring_tw.tween_property(outer_ring, "scale", Vector2.ONE, suck_duration * 0.5)

		suck_tw.chain().tween_callback(func():
			for b in bodies_to_suck:
				if is_instance_valid(b) and "shadows" in b and is_instance_valid(b.shadows):
					b.shadows.visible = false
					if "shadow_canvas" in b.shadows and is_instance_valid(b.shadows.shadow_canvas):
						b.shadows.shadow_canvas.visible = false
			if is_instance_valid(lvl) and lvl.has_method("complete_level"):
				lvl.complete_level(next_level_path)
			else:
				if is_instance_valid(global_node) and global_node.has_method("change_scene_smooth"):
					global_node.change_scene_smooth(next_level_path)
				else:
					get_tree().change_scene_to_file(next_level_path)
		)

func play_portal_sound() -> void:
	var audio_stream = load("res://Assets/Sounds/dash.wav")
	if audio_stream:
		var sound = AudioStreamPlayer.new()
		sound.stream = audio_stream
		sound.bus = &"Master"
		sound.volume_db = -2.0
		sound.pitch_scale = 0.5
		sound.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child(sound)
		sound.play()

		var tw = sound.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(sound, "pitch_scale", 2.2, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		sound.finished.connect(sound.queue_free)

func _play_unlock_sound() -> void:
	var audio_stream = load("res://Assets/Sounds/dash.wav")
	if audio_stream:
		var sound = AudioStreamPlayer.new()
		sound.stream = audio_stream
		sound.bus = &"Master"
		sound.volume_db = -3.0
		sound.pitch_scale = 1.15
		sound.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child(sound)
		sound.play()

		var tw = sound.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(sound, "pitch_scale", 1.85, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		sound.finished.connect(sound.queue_free)

func _on_theme_color_changed(color_key: String, color: Color) -> void:
	_apply_color(color_key, color)

func _update_theme_colors(colors: Dictionary) -> void:
	for key in colors.keys():
		_apply_color(key, colors[key])

func _apply_color(color_key: String, color: Color) -> void:
	if color_key == "caret":
		_col_caret = color
	elif color_key == "sub":
		_col_sub = color
	elif color_key == "main":
		_col_main = color
	_refresh_ring_colors()

func _refresh_ring_colors() -> void:
	if _is_locked:
		var flat_col = _col_sub
		flat_col.a = 1.0
		if is_instance_valid(outer_ring):
			outer_ring.color = flat_col
		if is_instance_valid(inner_ring):
			inner_ring.color = flat_col
		if is_instance_valid(core_ring):
			core_ring.color = flat_col
	else:
		if is_instance_valid(outer_ring):
			outer_ring.color = _col_caret
		if is_instance_valid(inner_ring):
			inner_ring.color = _col_sub
		if is_instance_valid(core_ring):
			core_ring.color = _col_main
