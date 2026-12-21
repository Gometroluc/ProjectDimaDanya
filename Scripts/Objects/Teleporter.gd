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
var _bob_offset: float = 0.0

var _init_poly_scale: Vector2 = Vector2.ONE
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
		_init_poly_scale = polygon.scale
		_init_poly_rotation = polygon.rotation

	if Engine.is_editor_hint():
		if is_instance_valid(visuals):
			visuals.visible = true
			visuals.scale = Vector2.ONE
			visuals.modulate.a = 1.0
		if is_instance_valid(polygon):
			polygon.visible = true
			polygon.scale = _init_poly_scale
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
		polygon.scale = _init_poly_scale
	if is_instance_valid(visuals):
		visuals.visible = true
		visuals.scale = Vector2.ONE
		visuals.modulate.a = 1.0
	if is_instance_valid(shadow_generator):
		shadow_generator.show_shadow()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	if _player_dying and not _is_player_dead():
		_player_dying = false

	_bob_time += delta
	_bob_offset = sin(_bob_time * bob_speed + _bob_phase) * bob_amplitude if bob_amplitude != 0.0 else 0.0

	if _is_vanishing:
		if is_instance_valid(polygon):
			polygon.rotation += _vanish_spin_speed * spin_dir * delta
	elif not _is_vanished:
		if spin_speed != 0.0 and is_instance_valid(polygon):
			polygon.rotation += spin_speed * spin_dir * delta

	if not _is_vanished:
		_update_deformed_polygon()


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


func _update_deformed_polygon() -> void:
	if not is_instance_valid(polygon) or _rest_poly.is_empty():
		return

	var has_squish := _has_active_squish or not is_equal_approx(_squish_along, 1.0) or not is_equal_approx(_squish_perp, 1.0)
	var has_bob := not is_zero_approx(_bob_offset)

	if not has_squish and not has_bob:
		polygon.polygon = _rest_poly
		return

	var local_bob := Vector2(0.0, _bob_offset).rotated(-polygon.rotation)
	var axis_poly := _hit_dir.rotated(-polygon.rotation).normalized()
	var out := PackedVector2Array()
	out.resize(_rest_poly.size())

	for i in range(_rest_poly.size()):
		var p := _rest_poly[i]
		if has_squish:
			var proj := p.dot(axis_poly)
			var perp := (p - axis_poly * proj) * _squish_perp
			p = axis_poly * (proj * _squish_along) + perp
		out[i] = p + local_bob

	polygon.polygon = out


func _reset_directional_squish() -> void:
	if is_instance_valid(_squish_tween):
		_squish_tween.kill()
	_has_active_squish = false
	_squish_along = 1.0
	_squish_perp = 1.0
	_update_deformed_polygon()


func squish_pad(hit_direction: Vector2 = Vector2.DOWN) -> void:
	if _is_vanishing or _is_vanished:
		return

	_hit_dir = hit_direction.normalized() if hit_direction.length_squared() > 0.0001 else Vector2.DOWN

	if is_instance_valid(_squish_tween):
		_squish_tween.kill()

	_has_active_squish = true
	_squish_tween = create_tween()

	_squish_tween.set_parallel(true)
	_squish_tween.tween_property(self, "_squish_along", 0.64, 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_squish_tween.tween_property(self, "_squish_perp", 1.28, 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	_squish_tween.chain().set_parallel(true)
	_squish_tween.tween_property(self, "_squish_along", 1.14, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_squish_tween.tween_property(self, "_squish_perp", 0.90, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	_squish_tween.chain().set_parallel(true)
	_squish_tween.tween_property(self, "_squish_along", 1.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_squish_tween.tween_property(self, "_squish_perp", 1.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	_squish_tween.chain().tween_callback(func():
		_has_active_squish = false
		_squish_along = 1.0
		_squish_perp = 1.0
		_update_deformed_polygon()
	)


func use_pad(hit_direction: Vector2 = Vector2.DOWN, duration: float = 0.85) -> void:
	_was_used = true
	_start_vanish(duration, hit_direction)


func disappear(duration: float = 0.85, hit_direction: Vector2 = Vector2.DOWN) -> void:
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

	var t_scale := maxf(duration / 0.85, 0.1)
	var d1 := 0.16 * t_scale
	var d2 := 0.18 * t_scale
	var d3 := 0.51 * t_scale

	tween = create_tween()

	tween.set_parallel(true)
	tween.tween_property(self, "_vanish_spin_speed", spin_speed * 0.5, d1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "_squish_along", 0.72, d1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "_squish_perp", 1.24, d1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	tween.chain().set_parallel(true)
	tween.tween_property(self, "_vanish_spin_speed", 8.5, d2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "_squish_along", 1.08, d2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "_squish_perp", 0.94, d2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if is_instance_valid(polygon):
		tween.tween_property(polygon, "scale", _init_poly_scale * 1.12, d2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	tween.chain().set_parallel(true)
	tween.tween_property(self, "_vanish_spin_speed", 20.0, d3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "_squish_along", 1.0, d3 * 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "_squish_perp", 1.0, d3 * 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if is_instance_valid(polygon):
		tween.tween_property(polygon, "scale", Vector2.ZERO, d3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if is_instance_valid(visuals):
		tween.tween_property(visuals, "modulate:a", 0.0, d3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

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
		polygon.scale = _init_poly_scale
		if spin_speed == 0.0:
			polygon.rotation = _init_poly_rotation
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
		polygon.scale = _init_poly_scale

	visuals.scale = Vector2.ZERO
	visuals.modulate.a = 0.0
	visuals.visible = true
	if is_instance_valid(shadow_generator):
		shadow_generator.show_shadow()

	tween = create_tween().set_parallel(true)
	tween.tween_property(visuals, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(visuals, "modulate:a", 1.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func get_positions_and_dir() -> Array:
	if is_instance_valid(target_teleporter):
		var offset = target_teleporter.global_position - global_position
		var dir = offset.normalized()
		return [global_position, target_teleporter.global_position, dir]
	else:
		print("target_teleporter not set")
		return [null]
