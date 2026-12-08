@tool
class_name Teleporter
extends Area2D

@export var main_color_key: String = "caret":
	set(val):
		main_color_key = val
		_apply_theme_colors()
		queue_redraw()

@export var target_teleporter: Area2D = null
@export var spin_speed: float = 2.2
@export var bob_amplitude: float = 1.2
@export var bob_speed: float = 3.0

var initial_pos: Vector2 = Vector2.ZERO
var spin_dir: float = 1.0
var hatch_mat: ShaderMaterial = null

var _rest_poly: PackedVector2Array = PackedVector2Array()
var _shape_variant: int = -1

var _was_used: bool = false
var _is_vanishing: bool = false
var _is_vanished: bool = false
var _player_dying: bool = false
var _vanish_spin_speed: float = 0.0
var _spawn_token: int = 0
var _player_ref: Node2D = null

var _hit_dir: Vector2 = Vector2.DOWN
var _squish_along: float = 1.0
var _squish_perp: float = 1.0
var _has_active_squish: bool = false

var _bob_time: float = 0.0
var _bob_phase: float = 0.0

var _init_poly_pos: Vector2 = Vector2.ZERO
var _init_poly_scale: Vector2 = Vector2.ONE
var _init_shadow_scale: Vector2 = Vector2.ONE
var _init_poly_rotation: float = 0.0

var tween: Tween = null
var _squish_tween: Tween = null

@onready var visuals: Node2D = $TeleporterCanvas/Visuals
@onready var polygon: Polygon2D = $TeleporterCanvas/Visuals/Polygon
@onready var shadow_generator: Node = $ShadowGenerator
@onready var shape: CollisionShape2D = $Shape


func _ready() -> void:
	var center_node := get_node_or_null("TeleporterCanvas/Visuals/Center")
	if is_instance_valid(center_node):
		center_node.visible = false

	if is_instance_valid(polygon):
		_init_poly_pos = polygon.position
		_init_poly_scale = polygon.scale
		_init_poly_rotation = polygon.rotation
	if is_instance_valid(shadow_generator) and shadow_generator is Node2D:
		_init_shadow_scale = shadow_generator.scale

	if Engine.is_editor_hint():
		if is_instance_valid(polygon):
			polygon.visible = false
		queue_redraw()
		return

	_randomize_teleporter_shape()

	initial_pos = global_position
	spin_dir = 1.0 if randf() > 0.5 else -1.0
	_bob_phase = randf() * TAU
	visuals.scale = Vector2.ZERO

	if is_instance_valid(shadow_generator) and is_instance_valid(polygon):
		shadow_generator.set_poly(polygon)

	call_deferred("_cache_player")
	_connect_death_signals(Global)
	if get_tree() and get_tree().current_scene:
		_connect_death_signals(get_tree().current_scene)
	if owner:
		_connect_death_signals(owner)

	spawn_appearance(true)

	Global.theme_color_changed.connect(_on_theme_color_changed)
	if Global.has_signal("hatch_theme_changed"):
		Global.hatch_theme_changed.connect(_on_hatch_theme_changed)
	if Global.has_signal("style_changed"):
		Global.style_changed.connect(_update_style)
	if "current_style" in Global:
		_update_style(Global.current_style)
	_apply_theme_colors()


func _cache_player() -> void:
	if not is_instance_valid(_player_ref) and get_tree():
		var found = get_tree().get_first_node_in_group("player")
		if found is Node2D:
			_player_ref = found
			_connect_death_signals(found)


func _is_player_dead() -> bool:
	_cache_player()
	if _player_dying:
		return true
	if not is_instance_valid(_player_ref):
		return false
	return ("dead" in _player_ref and _player_ref.dead == true) or ("is_dead" in _player_ref and _player_ref.is_dead == true)


func _connect_death_signals(target: Object) -> void:
	if not is_instance_valid(target):
		return
	for sig_name in ["player_died", "died"]:
		if target.has_signal(sig_name) and not target.is_connected(sig_name, _on_player_died):
			target.connect(sig_name, _on_player_died)
	for sig_name in ["respawned", "player_respawned", "level_reset", "reset_level"]:
		if target.has_signal(sig_name) and not target.is_connected(sig_name, _on_player_respawned):
			target.connect(sig_name, _on_player_respawned)


func _on_player_died(_arg1 = null, _arg2 = null) -> void:
	_player_dying = true
	if not _was_used:
		_restore_active_visuals()


func _on_player_respawned(_arg1 = null, _arg2 = null) -> void:
	_player_dying = false
	reset_teleporter()


func _restore_active_visuals() -> void:
	_spawn_token += 1
	if tween and tween.is_valid():
		tween.kill()
	_reset_directional_squish()

	_is_vanishing = false
	_is_vanished = false
	_vanish_spin_speed = 0.0

	shape.set_deferred("disabled", false)
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)

	if is_instance_valid(polygon):
		polygon.visible = true
		polygon.position = _init_poly_pos
		polygon.scale = _init_poly_scale
	if is_instance_valid(visuals):
		visuals.visible = true
		visuals.scale = Vector2.ONE
		visuals.modulate.a = 1.0
	if is_instance_valid(shadow_generator):
		shadow_generator.show_shadow()
		if shadow_generator is Node2D:
			shadow_generator.scale = _init_shadow_scale


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		return

	if _player_dying and not _is_player_dead():
		_player_dying = false

	_bob_time += delta
	var bob_offset := sin(_bob_time * bob_speed + _bob_phase) * bob_amplitude if bob_amplitude != 0.0 else 0.0
	if is_instance_valid(polygon):
		polygon.position.y = _init_poly_pos.y + bob_offset

	if _is_vanishing:
		if is_instance_valid(polygon):
			polygon.rotation += _vanish_spin_speed * spin_dir * delta
	elif not _is_vanished:
		if spin_speed != 0.0 and is_instance_valid(polygon):
			polygon.rotation += spin_speed * spin_dir * delta

	if _has_active_squish and not _is_vanished:
		_apply_directional_squish()


func _build_shape_variant(variant: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	match variant:
		0:
			for i in range(36):
				var a := i * TAU / 36.0
				var r := 4.1 + 0.60 * cos(3.0 * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		1:
			for i in range(40):
				var a := i * TAU / 40.0
				var r := 4.2 + 0.56 * cos(4.0 * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		2:
			for i in range(40):
				var a := i * TAU / 40.0
				var r := 4.25 + 0.52 * cos(5.0 * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		3:
			for i in range(48):
				var a := i * TAU / 48.0
				var r := 4.3 + 0.48 * cos(6.0 * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		4:
			for i in range(40):
				var a := i * TAU / 40.0
				var r := 4.2 + 0.60 * cos(4.0 * a) - 0.12 * cos(8.0 * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		5:
			for i in range(36):
				var a := i * TAU / 36.0
				var r := 4.1 + 0.64 * cos(3.0 * a) - 0.12 * cos(6.0 * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		6:
			for i in range(40):
				var a := i * TAU / 40.0
				var r := 4.2 + 0.56 * sin(4.0 * a + 0.3 * sin(2.0 * a))
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		7:
			for i in range(40):
				var a := i * TAU / 40.0
				var r := 4.25 + 0.48 * sin(5.0 * a + 0.25 * cos(a))
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		8:
			for i in range(40):
				var a := i * TAU / 40.0
				var r := 4.25 + 0.52 * cos(4.0 * a) + 0.18 * cos(2.0 * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		9:
			for i in range(36):
				var a := i * TAU / 36.0
				var r := 4.15 + 0.56 * cos(3.0 * a) + 0.16 * sin(a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
	return pts


func _randomize_teleporter_shape() -> void:
	if not is_instance_valid(polygon):
		return
	var next_variant := randi() % 10
	while next_variant == _shape_variant:
		next_variant = randi() % 10
	_shape_variant = next_variant

	_rest_poly = _build_shape_variant(_shape_variant)
	polygon.polygon = _rest_poly

	if is_instance_valid(shadow_generator):
		shadow_generator.set_poly(polygon)


func _get_or_create_hatch_mat() -> ShaderMaterial:
	if hatch_mat == null:
		hatch_mat = ShaderMaterial.new()
		hatch_mat.shader = preload("res://Shaders/hatch_pattern.gdshader")
		hatch_mat.set_shader_parameter("direction", 3)
		hatch_mat.set_shader_parameter("stripe_interval", 2)
		hatch_mat.set_shader_parameter("transparent_bg", true)
	return hatch_mat


func _on_hatch_theme_changed(_is_hatch: bool) -> void:
	if "current_style" in Global:
		_update_style(Global.current_style)


func _update_style(style: String) -> void:
	var target_mat: Material = null
	if style == "paper":
		target_mat = preload("res://Assets/Textures/Paper/mat_paper_portal.tres")
	elif Global.has_method("is_hatch_theme") and Global.is_hatch_theme():
		target_mat = _get_or_create_hatch_mat()

	if is_instance_valid(polygon):
		polygon.material = target_mat
	if is_instance_valid(shadow_generator) and is_instance_valid(polygon):
		shadow_generator.set_poly(polygon)

	_apply_theme_colors()


func _apply_theme_colors() -> void:
	if not Engine.is_editor_hint() and "current_theme_colors" in Global and not Global.current_theme_colors.is_empty():
		if Global.current_theme_colors.has(main_color_key) and is_instance_valid(polygon):
			polygon.color = Global.current_theme_colors[main_color_key]


func _on_theme_color_changed(key: String, color: Color) -> void:
	if key == main_color_key and is_instance_valid(polygon):
		polygon.color = color


func _apply_directional_squish() -> void:
	if not is_instance_valid(polygon) or _rest_poly.is_empty():
		return

	if not _has_active_squish and is_equal_approx(_squish_along, 1.0) and is_equal_approx(_squish_perp, 1.0):
		polygon.polygon = _rest_poly
		return

	var axis_poly := _hit_dir.rotated(-polygon.rotation).normalized()
	polygon.polygon = _deform_points_along_axis(_rest_poly, axis_poly, _squish_along, _squish_perp)


func _deform_points_along_axis(pts: PackedVector2Array, axis: Vector2, along_scale: float, perp_scale: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(pts.size())
	for i in range(pts.size()):
		var p := pts[i]
		var proj := p.dot(axis)
		var perp := (p - axis * proj) * perp_scale
		out[i] = axis * (proj * along_scale) + perp
	return out


func _reset_directional_squish() -> void:
	if is_instance_valid(_squish_tween):
		_squish_tween.kill()
	_has_active_squish = false
	_squish_along = 1.0
	_squish_perp = 1.0
	_apply_directional_squish()


func squish_pad(hit_direction: Vector2 = Vector2.DOWN) -> void:
	if _is_vanishing or _is_vanished:
		return

	_hit_dir = hit_direction.normalized() if hit_direction.length_squared() > 0.0001 else Vector2.DOWN

	if is_instance_valid(_squish_tween):
		_squish_tween.kill()

	_has_active_squish = true
	_squish_tween = create_tween()

	_squish_tween.set_parallel(true)
	_squish_tween.tween_property(self, "_squish_along", 0.56, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_squish_tween.tween_property(self, "_squish_perp", 1.36, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	_squish_tween.chain().set_parallel(true)
	_squish_tween.tween_property(self, "_squish_along", 1.22, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_squish_tween.tween_property(self, "_squish_perp", 0.86, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_squish_tween.chain().set_parallel(true)
	_squish_tween.tween_property(self, "_squish_along", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_squish_tween.tween_property(self, "_squish_perp", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	_squish_tween.chain().tween_callback(func():
		_has_active_squish = false
		_squish_along = 1.0
		_squish_perp = 1.0
		_apply_directional_squish()
	)


func use_pad(hit_direction: Vector2 = Vector2.DOWN, duration: float = 0.65) -> void:
	_was_used = true
	_start_vanish(duration, hit_direction)


func disappear(duration: float = 0.65, hit_direction: Vector2 = Vector2.DOWN) -> void:
	if _is_player_dead():
		return
	_was_used = true
	_start_vanish(duration, hit_direction)


func _start_vanish(duration: float, hit_direction: Vector2) -> void:
	if _is_vanishing or _is_vanished:
		return

	_spawn_token += 1
	_is_vanishing = true
	_vanish_spin_speed = spin_speed
	_has_active_squish = true
	_hit_dir = hit_direction.normalized() if hit_direction.length_squared() > 0.0001 else Vector2.DOWN

	shape.set_deferred("disabled", true)
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)

	if is_instance_valid(_squish_tween):
		_squish_tween.kill()
	if tween and tween.is_valid():
		tween.kill()

	var t_scale := maxf(duration / 0.65, 0.35)
	var d1 := 0.10 * t_scale
	var d2 := 0.13 * t_scale
	var d3 := 0.13 * t_scale
	var d4 := 0.29 * t_scale

	tween = create_tween()

	tween.set_parallel(true)
	tween.tween_property(self, "_vanish_spin_speed", -4.5, d1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "_squish_along", 0.56, d1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "_squish_perp", 1.38, d1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	tween.chain().set_parallel(true)
	tween.tween_property(self, "_vanish_spin_speed", 9.0, d2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "_squish_along", 1.32, d2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "_squish_perp", 0.80, d2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	tween.chain().set_parallel(true)
	tween.tween_property(self, "_vanish_spin_speed", 18.0, d3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "_squish_along", 1.0, d3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "_squish_perp", 1.0, d3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_instance_valid(polygon):
		tween.tween_property(polygon, "scale", _init_poly_scale * 1.15, d3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_instance_valid(shadow_generator) and shadow_generator is Node2D:
		tween.tween_property(shadow_generator, "scale", _init_shadow_scale * 1.15, d3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	tween.chain().set_parallel(true)
	tween.tween_property(self, "_vanish_spin_speed", 42.0, d4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if is_instance_valid(polygon):
		tween.tween_property(polygon, "scale", Vector2.ZERO, d4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	if is_instance_valid(shadow_generator) and shadow_generator is Node2D:
		tween.tween_property(shadow_generator, "scale", Vector2.ZERO, d4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	if is_instance_valid(visuals):
		tween.tween_property(visuals, "modulate:a", 0.0, d4 * 0.65).set_delay(d4 * 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	tween.chain().tween_callback(func():
		_is_vanishing = false
		_is_vanished = true
		_vanish_spin_speed = 0.0
		_reset_directional_squish()
		if is_instance_valid(visuals):
			visuals.visible = false
		if is_instance_valid(shadow_generator):
			shadow_generator.hide_shadow()
	)


func reset_teleporter() -> void:
	global_position = initial_pos
	scale = Vector2.ONE
	shape.set_deferred("disabled", false)
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)

	if not _was_used and not _is_vanishing and not _is_vanished:
		_restore_active_visuals()
		return

	_was_used = false
	_spawn_token += 1
	if tween and tween.is_valid():
		tween.kill()
	_reset_directional_squish()

	_is_vanishing = false
	_is_vanished = false
	_vanish_spin_speed = 0.0

	_randomize_teleporter_shape()

	if is_instance_valid(polygon):
		polygon.visible = true
		polygon.position = _init_poly_pos
		polygon.scale = _init_poly_scale
		if spin_speed == 0.0:
			polygon.rotation = _init_poly_rotation
	if is_instance_valid(shadow_generator) and shadow_generator is Node2D:
		shadow_generator.scale = _init_shadow_scale
	if is_instance_valid(visuals):
		visuals.scale = Vector2.ZERO
		visuals.modulate.a = 1.0

	spawn_appearance(true)


func spawn_appearance(force: bool = false) -> void:
	if not force and not _was_used and not _is_vanishing and not _is_vanished:
		_restore_active_visuals()
		return

	_was_used = false
	_spawn_token += 1
	var token := _spawn_token

	if tween and tween.is_valid():
		tween.kill()

	visuals.visible = false
	if is_instance_valid(shadow_generator):
		shadow_generator.set_poly(polygon)
		shadow_generator.hide_shadow()

	await get_tree().create_timer(0.5).timeout
	if not is_inside_tree() or token != _spawn_token:
		return

	if is_instance_valid(polygon):
		polygon.visible = true
		polygon.position = _init_poly_pos
		polygon.scale = _init_poly_scale

	visuals.scale = Vector2.ZERO
	visuals.modulate.a = 0.0
	visuals.visible = true
	if is_instance_valid(shadow_generator):
		shadow_generator.show_shadow()
		if shadow_generator is Node2D:
			shadow_generator.scale = Vector2.ZERO

	tween = create_tween().set_parallel(true)
	tween.tween_property(visuals, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(visuals, "modulate:a", 1.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if is_instance_valid(shadow_generator) and shadow_generator is Node2D:
		tween.tween_property(shadow_generator, "scale", _init_shadow_scale, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func get_positions():
	if target_teleporter == null:
		print("target_teleporter not set")
		return null

	return [global_position, target_teleporter.global_position]


func _draw() -> void:
	if not Engine.is_editor_hint():
		return

	var outer_pts := _build_shape_variant(1)
	var outer_color := Color.WHITE

	if has_node("TeleporterCanvas/Visuals/Polygon"):
		var p: Polygon2D = $TeleporterCanvas/Visuals/Polygon
		outer_color = p.color
		draw_set_transform(p.position, p.rotation, p.scale)
		draw_colored_polygon(outer_pts, outer_color)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_colored_polygon(outer_pts, outer_color)
