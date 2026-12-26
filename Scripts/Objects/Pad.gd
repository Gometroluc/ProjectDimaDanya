@tool
extends Area2D

enum LengthAxis { X, Y }

@export var color_key: String = "caret":
	set(val):
		color_key = val
		queue_redraw()
@export var arrow_color_key: String = "sub":
	set(val):
		arrow_color_key = val
		queue_redraw()

@export var spin_speed: float = 0.0

@export var show_ranges: bool = false

@export_group("Behavior")
@export var vanish_on_use: bool = false
@export_enum("Rotation", "Scale") var vanish_animation: String = "Rotation"

@export_group("Length")
@export var length_axis: LengthAxis = LengthAxis.X:
	set(val):
		length_axis = val
		if is_node_ready() and _base_captured:
			pad_length = _get_extent(_base_poly, _axis_index())
		else:
			_apply_length()
@export_range(0.0, 500.0, 0.5, "or_greater", "suffix:px") var pad_length: float = 0.0:
	set(val):
		pad_length = maxf(val, 0.0)
		_apply_length()
@export var stretch_arrow: bool = false:
	set(val):
		stretch_arrow = val
		_apply_length()
@export var recapture_base: bool = false:
	set(val):
		if val and is_node_ready() and Engine.is_editor_hint():
			_recapture_base()
		recapture_base = false

const PIN_STRENGTH: float = 0.7  

@export_storage var _base_poly: PackedVector2Array = PackedVector2Array()
@export_storage var _base_arrow: PackedVector2Array = PackedVector2Array()
@export_storage var _base_shapes: Dictionary = {}
@export_storage var _base_captured: bool = false

var _runtime_poly: PackedVector2Array = PackedVector2Array()
var _rest_poly: PackedVector2Array = PackedVector2Array()
var _rest_arrow: PackedVector2Array = PackedVector2Array()

var _shape_variant: int = -1
var _is_vanishing: bool = false
var _is_vanished: bool = false
var _waiting_for_respawn: bool = false
var _vanish_spin_speed: float = 0.0
var _active_tween: Tween = null
var _squish_tween: Tween = null
var _player_ref: Node2D = null
var _last_player_pos: Vector2 = Vector2.ZERO
var _has_last_player_pos: bool = false

var _hit_dir: Vector2 = Vector2.DOWN
var _squish_along: float = 1.0
var _squish_perp: float = 1.0
var _has_active_squish: bool = false

var _init_poly_scale: Vector2 = Vector2.ONE
var _init_arrow_scale: Vector2 = Vector2.ONE
var _init_shadow_scale: Vector2 = Vector2.ONE
var _init_poly_rotation: float = 0.0
var _init_arrow_rotation: float = 0.0

@onready var poly = $PadCanvas/Visuals/Polygon
@onready var shadow_generator: Node = $ShadowGenerator
@onready var arrow: Polygon2D = get_node_or_null("PadCanvas/Visuals/ArrowPolygon")


func _ready():
	_capture_base()

	if not Engine.is_editor_hint():
		add_to_group("vanish_pads")
		spin_dir = 1.0 if randf() > 0.5 else -1.0
		if is_in_group("jump_pad"):
			_randomize_jump_pad_shape()
			if is_instance_valid(poly):
				_runtime_poly = poly.polygon
		_apply_length()
		if poly:
			poly.visible = true
			_init_poly_scale = poly.scale
			_init_poly_rotation = poly.rotation
			shadow_generator.set_poly(poly)
		if arrow:
			arrow.visible = true
			_init_arrow_scale = arrow.scale
			_init_arrow_rotation = arrow.rotation
		if is_instance_valid(shadow_generator) and shadow_generator is Node2D:
			_init_shadow_scale = shadow_generator.scale

		call_deferred("_cache_player")

		_connect_death_signals(Global)
		if get_tree() and get_tree().current_scene:
			_connect_death_signals(get_tree().current_scene)
		if owner:
			_connect_death_signals(owner)

		Global.theme_color_changed.connect(_on_theme_color_changed)
		if Global.has_signal("hatch_theme_changed"):
			Global.hatch_theme_changed.connect(_on_hatch_theme_changed)
		if Global.has_signal("style_changed"):
			Global.style_changed.connect(_update_style)
		if "current_style" in Global:
			_update_style(Global.current_style)
		if not Global.current_theme_colors.is_empty():
			for key in Global.current_theme_colors.keys():
				_on_theme_color_changed(key, Global.current_theme_colors[key])
	else:
		_apply_length()
		if poly:
			poly.visible = false
		if arrow:
			arrow.visible = false


func _cache_player() -> void:
	if not is_instance_valid(_player_ref) and get_tree():
		var found = get_tree().get_first_node_in_group("player")
		if found is Node2D:
			_player_ref = found
			_last_player_pos = found.global_position
			_has_last_player_pos = true
			_connect_death_signals(found)


func _is_player_dead() -> bool:
	_cache_player()
	if not is_instance_valid(_player_ref):
		return false
	return ("dead" in _player_ref and _player_ref.dead == true) or ("is_dead" in _player_ref and _player_ref.is_dead == true)


func is_available() -> bool:
	return not _is_vanishing and not _is_vanished and not _waiting_for_respawn and not _is_player_dead()


func _set_colliders_disabled(disabled: bool) -> void:
	for child in get_children():
		if child is CollisionShape2D or child is CollisionPolygon2D:
			child.set_deferred("disabled", disabled)


func _connect_death_signals(target: Object) -> void:
	if not is_instance_valid(target):
		return
	for sig_name in ["player_died", "died", "respawned", "player_respawned", "level_reset", "reset_level"]:
		if target.has_signal(sig_name) and not target.is_connected(sig_name, _on_player_death_or_reset):
			target.connect(sig_name, _on_player_death_or_reset)


func _on_player_death_or_reset(_arg1 = null, _arg2 = null) -> void:
	if _is_player_dead():
		_hold_vanished_until_respawn()
	else:
		reappear()


func _compute_hit_direction(body: Node2D = null) -> Vector2:
	var target_body: Node2D = body if is_instance_valid(body) else _player_ref
	if not is_instance_valid(target_body):
		return Vector2.DOWN

	var to_pad_world: Vector2 = global_position - target_body.global_position
	var world_dir: Vector2 = to_pad_world.normalized() if to_pad_world.length_squared() > 0.0001 else Vector2.DOWN

	if "velocity" in target_body and target_body.velocity is Vector2:
		var vel: Vector2 = target_body.velocity
		if vel.length_squared() > 25.0 and vel.dot(world_dir) > 0.0:
			world_dir = (world_dir * 0.65 + vel.normalized() * 0.35).normalized()

	var local_dir: Vector2 = global_transform.basis_xform_inv(world_dir)
	if local_dir.length_squared() <= 0.0001:
		return Vector2.DOWN
	return local_dir.normalized()


func _apply_directional_squish() -> void:
	if not is_instance_valid(poly) or _rest_poly.is_empty():
		return

	if not _has_active_squish and is_equal_approx(_squish_along, 1.0) and is_equal_approx(_squish_perp, 1.0):
		poly.polygon = _rest_poly
		if is_instance_valid(arrow) and not _rest_arrow.is_empty():
			arrow.polygon = _rest_arrow
		return

	var axis_poly: Vector2 = _hit_dir.rotated(-poly.rotation).normalized()
	poly.polygon = _deform_points_along_axis(_rest_poly, axis_poly, _squish_along, _squish_perp)

	if is_instance_valid(arrow) and not _rest_arrow.is_empty():
		var axis_arrow: Vector2 = _hit_dir.rotated(-arrow.rotation).normalized()
		arrow.polygon = _deform_points_along_axis(_rest_arrow, axis_arrow, _squish_along, _squish_perp)


func _deform_points_along_axis(pts: PackedVector2Array, axis: Vector2, along_scale: float, perp_scale: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(pts.size())

	var pivot: float = 0.0
	if not is_in_group("jump_pad"):
		var far_edge: float = -INF
		for p in pts:
			far_edge = maxf(far_edge, p.dot(axis))
		pivot = far_edge * PIN_STRENGTH

	for i in range(pts.size()):
		var p: Vector2 = pts[i]
		var proj: float = p.dot(axis)
		var perp: Vector2 = (p - axis * proj) * perp_scale
		var new_proj: float = pivot + (proj - pivot) * along_scale
		out[i] = axis * new_proj + perp
	return out


func _reset_directional_squish() -> void:
	if is_instance_valid(_squish_tween):
		_squish_tween.kill()
	_has_active_squish = false
	_squish_along = 1.0
	_squish_perp = 1.0
	_apply_directional_squish()


func activate_pad(player: Player) -> void:
	if not is_available():
		return
		
	_player_ref = player
	_connect_death_signals(_player_ref)
	var dir := _compute_hit_direction(_player_ref)
	if vanish_on_use:
		use_pad(dir)
	else:
		squish_pad(dir)


func squish_pad(hit_direction: Vector2 = Vector2.ZERO) -> void:
	if not is_available():
		return
	_cache_player()
	if hit_direction.length_squared() > 0.0001:
		_hit_dir = hit_direction.normalized()
	else:
		_hit_dir = _compute_hit_direction(_player_ref)

	if is_instance_valid(_squish_tween):
		_squish_tween.kill()

	_has_active_squish = true
	_squish_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)

	_squish_tween.set_parallel(true)
	_squish_tween.tween_property(self, "_squish_along", 0.56, 0.09)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_squish_tween.tween_property(self, "_squish_perp", 1.36, 0.09)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	_squish_tween.chain().set_parallel(true)
	_squish_tween.tween_property(self, "_squish_along", 1.22, 0.12)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_squish_tween.tween_property(self, "_squish_perp", 0.86, 0.12)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_squish_tween.chain().set_parallel(true)
	_squish_tween.tween_property(self, "_squish_along", 1.0, 0.14)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_squish_tween.tween_property(self, "_squish_perp", 1.0, 0.14)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	_squish_tween.chain().tween_callback(func():
		_has_active_squish = false
		_squish_along = 1.0
		_squish_perp = 1.0
		_apply_directional_squish()
	)


func use_pad(hit_direction: Vector2 = Vector2.ZERO) -> void:
	if not is_available():
		return
	_cache_player()

	if hit_direction.length_squared() > 0.0001:
		_hit_dir = hit_direction.normalized()
	else:
		_hit_dir = _compute_hit_direction(_player_ref)

	if not vanish_on_use:
		squish_pad(_hit_dir)
		return

	_is_vanishing = true
	_vanish_spin_speed = spin_speed
	_has_active_squish = true

	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	_set_colliders_disabled(true)

	if is_instance_valid(_squish_tween):
		_squish_tween.kill()
	if is_instance_valid(_active_tween):
		_active_tween.kill()

	_active_tween = create_tween()

	_active_tween.set_parallel(true)
	
	if vanish_animation == "Rotation":
		_active_tween.tween_property(self, "_vanish_spin_speed", -4.5, 0.11)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			
	_active_tween.tween_property(self, "_squish_along", 0.56, 0.11)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(self, "_squish_perp", 1.38, 0.11)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	_active_tween.chain().set_parallel(true)
	
	if vanish_animation == "Rotation":
		_active_tween.tween_property(self, "_vanish_spin_speed", 9.0, 0.14)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		
	_active_tween.tween_property(self, "_squish_along", 1.32, 0.14)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(self, "_squish_perp", 0.80, 0.14)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_active_tween.chain().set_parallel(true)
	
	if vanish_animation == "Rotation":
		_active_tween.tween_property(self, "_vanish_spin_speed", 18.0, 0.14)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			
	_active_tween.tween_property(self, "_squish_along", 1.0, 0.14)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(self, "_squish_perp", 1.0, 0.14)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_instance_valid(poly):
		_active_tween.tween_property(poly, "scale", _init_poly_scale * 1.12, 0.14)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_instance_valid(arrow):
		_active_tween.tween_property(arrow, "scale", _init_arrow_scale * 1.12, 0.14)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_instance_valid(shadow_generator) and shadow_generator is Node2D:
		_active_tween.tween_property(shadow_generator, "scale", _init_shadow_scale * 1.12, 0.14)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_active_tween.chain().set_parallel(true)
	
	if vanish_animation == "Rotation":
		_active_tween.tween_property(self, "_vanish_spin_speed", 42.0, 0.33)\
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		
	if is_instance_valid(poly):
		_active_tween.tween_property(poly, "scale", Vector2.ZERO, 0.33)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	if is_instance_valid(arrow):
		_active_tween.tween_property(arrow, "scale", Vector2.ZERO, 0.33)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	if is_instance_valid(shadow_generator) and shadow_generator is Node2D:
		_active_tween.tween_property(shadow_generator, "scale", Vector2.ZERO, 0.33)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)

	_active_tween.chain().tween_callback(_finish_vanish)


func _finish_vanish() -> void:
	_is_vanishing = false
	_is_vanished = true
	_vanish_spin_speed = 0.0
	_reset_directional_squish()
	if is_instance_valid(poly):
		poly.visible = false
		poly.scale = Vector2.ZERO
	if is_instance_valid(arrow):
		arrow.visible = false
		arrow.scale = Vector2.ZERO
	if is_instance_valid(shadow_generator):
		if shadow_generator is CanvasItem:
			shadow_generator.visible = false
		if shadow_generator is Node2D:
			shadow_generator.scale = Vector2.ZERO


func _hold_vanished_until_respawn() -> void:
	if not _is_vanishing and not _is_vanished and not _waiting_for_respawn:
		return

	if is_instance_valid(_active_tween):
		_active_tween.kill()

	_is_vanishing = false
	_is_vanished = true
	_waiting_for_respawn = true
	_vanish_spin_speed = 0.0
	_reset_directional_squish()

	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	_set_colliders_disabled(true)

	if is_instance_valid(poly):
		poly.visible = false
		poly.scale = Vector2.ZERO
	if is_instance_valid(arrow):
		arrow.visible = false
		arrow.scale = Vector2.ZERO
	if is_instance_valid(shadow_generator):
		if shadow_generator is CanvasItem:
			shadow_generator.visible = false
		if shadow_generator is Node2D:
			shadow_generator.scale = Vector2.ZERO


func reappear() -> void:
	if _is_player_dead():
		_hold_vanished_until_respawn()
		return

	if not _is_vanishing and not _is_vanished and not _waiting_for_respawn:
		return

	if is_instance_valid(_active_tween):
		_active_tween.kill()

	_is_vanishing = false
	_is_vanished = false
	_waiting_for_respawn = false
	_vanish_spin_speed = 0.0
	_reset_directional_squish()

	if is_in_group("jump_pad"):
		_randomize_jump_pad_shape()
		if is_instance_valid(poly):
			_runtime_poly = poly.polygon
		_apply_length()
		if is_instance_valid(shadow_generator) and is_instance_valid(poly):
			shadow_generator.set_poly(poly)

	if is_instance_valid(poly):
		poly.visible = true
		poly.scale = Vector2.ZERO
		if spin_speed == 0.0:
			poly.rotation = _init_poly_rotation
	if is_instance_valid(arrow):
		arrow.visible = true
		arrow.scale = Vector2.ZERO
		arrow.rotation = _init_arrow_rotation
	if is_instance_valid(shadow_generator):
		if shadow_generator is CanvasItem:
			shadow_generator.visible = true
		if shadow_generator is Node2D:
			shadow_generator.scale = Vector2.ZERO

	set_deferred("monitoring", true)
	set_deferred("monitorable", true)
	_set_colliders_disabled(false)

	_active_tween = create_tween()
	_active_tween.set_parallel(true)
	if is_instance_valid(poly):
		_active_tween.tween_property(poly, "scale", _init_poly_scale, 0.28)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_instance_valid(arrow):
		_active_tween.tween_property(arrow, "scale", _init_arrow_scale, 0.28)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_instance_valid(shadow_generator) and shadow_generator is Node2D:
		_active_tween.tween_property(shadow_generator, "scale", _init_shadow_scale, 0.28)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _axis_index() -> int:
	return 0 if length_axis == LengthAxis.X else 1


func _get_extent(pts: PackedVector2Array, ax: int) -> float:
	if pts.is_empty():
		return 0.0
	var lo: float = pts[0][ax]
	var hi: float = pts[0][ax]
	for p in pts:
		lo = minf(lo, p[ax])
		hi = maxf(hi, p[ax])
	return hi - lo


func _get_center(pts: PackedVector2Array, ax: int) -> float:
	if pts.is_empty():
		return 0.0
	var lo: float = pts[0][ax]
	var hi: float = pts[0][ax]
	for p in pts:
		lo = minf(lo, p[ax])
		hi = maxf(hi, p[ax])
	return (lo + hi) * 0.5


func _stretch_points(pts: PackedVector2Array, factor: float, ax: int, center: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(pts.size())
	for i in range(pts.size()):
		var p: Vector2 = pts[i]
		p[ax] = center + (p[ax] - center) * factor
		out[i] = p
	return out


func _capture_base() -> void:
	if _base_captured or not is_instance_valid(poly):
		return
	_base_poly = poly.polygon
	if is_instance_valid(arrow):
		_base_arrow = arrow.polygon
	_base_shapes.clear()
	for child in get_children():
		if child is CollisionShape2D:
			_base_shapes[str(child.name)] = {"scale": child.scale, "position": child.position}
	_base_captured = true
	if pad_length <= 0.0:
		pad_length = _get_extent(_base_poly, _axis_index())


func _restore_base() -> void:
	if not _base_captured:
		return
	if is_instance_valid(poly):
		poly.polygon = _base_poly
	if is_instance_valid(arrow) and not _base_arrow.is_empty():
		arrow.polygon = _base_arrow
	for child in get_children():
		if child is CollisionShape2D and _base_shapes.has(str(child.name)):
			var b: Dictionary = _base_shapes[str(child.name)]
			child.scale = b["scale"]
			child.position = b["position"]


func _recapture_base() -> void:
	_restore_base()
	_base_captured = false
	pad_length = 0.0
	_capture_base()


func _apply_length() -> void:
	if not is_node_ready() or not _base_captured:
		return
	if not is_instance_valid(poly):
		return

	var ax: int = _axis_index()
	var base_extent: float = _get_extent(_base_poly, ax)
	if base_extent <= 0.001:
		return
	var target: float = pad_length if pad_length > 0.0 else base_extent
	var factor: float = maxf(target / base_extent, 0.02)
	var center: float = _get_center(_base_poly, ax)

	var source_poly: PackedVector2Array = _runtime_poly if not _runtime_poly.is_empty() else _base_poly
	_rest_poly = _stretch_points(source_poly, factor, ax, center)
	poly.polygon = _rest_poly

	if is_instance_valid(arrow) and not _base_arrow.is_empty():
		if stretch_arrow:
			_rest_arrow = _stretch_points(_base_arrow, factor, ax, center)
		else:
			_rest_arrow = _base_arrow
		arrow.polygon = _rest_arrow

	for child in get_children():
		if child is CollisionShape2D and _base_shapes.has(str(child.name)):
			var b: Dictionary = _base_shapes[str(child.name)]
			var sc: Vector2 = b["scale"]
			var pos: Vector2 = b["position"]
			sc[ax] = sc[ax] * factor
			pos[ax] = center + (pos[ax] - center) * factor
			child.scale = sc
			child.position = pos

	_apply_directional_squish()
	queue_redraw()


func _randomize_jump_pad_shape() -> void:
	if not is_instance_valid(poly):
		return
	var next_variant = randi() % 10
	while next_variant == _shape_variant:
		next_variant = randi() % 10
	_shape_variant = next_variant

	var pts = PackedVector2Array()
	match _shape_variant:
		0:
			var n = 3
			for i in range(36):
				var a = i * TAU / 36.0
				var r = 11.0 + 1.5 * cos(n * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		1:
			var n = 4
			for i in range(40):
				var a = i * TAU / 40.0
				var r = 11.2 + 1.4 * cos(n * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		2:
			var n = 5
			for i in range(40):
				var a = i * TAU / 40.0
				var r = 11.3 + 1.3 * cos(n * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		3:
			var n = 6
			for i in range(48):
				var a = i * TAU / 48.0
				var r = 11.4 + 1.2 * cos(n * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		4:
			for i in range(40):
				var a = i * TAU / 40.0
				var r = 11.2 + 1.5 * cos(4.0 * a) - 0.25 * cos(8.0 * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		5:
			for i in range(36):
				var a = i * TAU / 36.0
				var r = 11.0 + 1.6 * cos(3.0 * a) - 0.25 * cos(6.0 * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		6:
			for i in range(40):
				var a = i * TAU / 40.0
				var r = 11.2 + 1.4 * sin(4.0 * a + 0.3 * sin(2.0 * a))
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		7:
			for i in range(40):
				var a = i * TAU / 40.0
				var r = 11.3 + 1.2 * sin(5.0 * a + 0.25 * cos(a))
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		8:
			for i in range(40):
				var a = i * TAU / 40.0
				var r = 11.3 + 1.3 * cos(4.0 * a) + 0.4 * cos(2.0 * a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
		9:
			for i in range(36):
				var a = i * TAU / 36.0
				var r = 11.1 + 1.4 * cos(3.0 * a) + 0.35 * sin(a)
				pts.append(Vector2(cos(a) * r, sin(a) * r))
	if not pts.is_empty():
		poly.polygon = pts


var spin_dir: float = 1.0
var hatch_mat: ShaderMaterial = null


func _get_or_create_hatch_mat() -> ShaderMaterial:
	if hatch_mat == null:
		hatch_mat = ShaderMaterial.new()
		hatch_mat.shader = preload("res://Shaders/hatch_pattern.gdshader")
		hatch_mat.set_shader_parameter("direction", 3)
		hatch_mat.set_shader_parameter("stripe_interval", 2)
		hatch_mat.set_shader_parameter("transparent_bg", true)
	return hatch_mat


func _on_hatch_theme_changed(_is_hatch: bool) -> void:
	_update_style(Global.current_style)


func _update_style(style: String) -> void:
	if is_instance_valid(poly):
		if style == "paper":
			poly.material = preload("res://Assets/Textures/Paper/mat_paper_pads.tres")
		else:
			if Global.has_method("is_hatch_theme") and Global.is_hatch_theme():
				poly.material = _get_or_create_hatch_mat()
			else:
				poly.material = null
		if Global.current_theme_colors.has(color_key):
			poly.color = Global.current_theme_colors[color_key]

	if is_instance_valid(arrow):
		if style == "paper":
			arrow.material = preload("res://Assets/Textures/Paper/mat_paper_pads.tres")
		else:
			if Global.has_method("is_hatch_theme") and Global.is_hatch_theme():
				arrow.material = _get_or_create_hatch_mat()
			else:
				arrow.material = null
		if Global.current_theme_colors.has(arrow_color_key):
			arrow.color = Global.current_theme_colors[arrow_color_key]


func _process(delta):
	if Engine.is_editor_hint():
		queue_redraw()
		return

	_cache_player()
	var dead_now := _is_player_dead()
	var teleported := false
	if is_instance_valid(_player_ref):
		if _has_last_player_pos and _player_ref.global_position.distance_squared_to(_last_player_pos) > 1600.0:
			teleported = true
		_last_player_pos = _player_ref.global_position
		_has_last_player_pos = true

	if _waiting_for_respawn:
		if not dead_now:
			reappear()
	elif _is_vanishing or _is_vanished:
		if dead_now:
			_hold_vanished_until_respawn()
		elif teleported:
			reappear()

	if _is_vanishing:
		if is_instance_valid(poly):
			poly.rotation += _vanish_spin_speed * spin_dir * delta
		if is_instance_valid(arrow):
			arrow.rotation += _vanish_spin_speed * spin_dir * delta
	elif not _is_vanished and not _waiting_for_respawn:
		if spin_speed != 0.0 and is_instance_valid(poly):
			poly.rotation += spin_speed * spin_dir * delta

	if _has_active_squish and not _is_vanished and not _waiting_for_respawn:
		_apply_directional_squish()


func _draw():
	if not Engine.is_editor_hint(): return

	if has_node("PadCanvas/Visuals/Polygon"):
		var p = $PadCanvas/Visuals/Polygon
		draw_colored_polygon(p.polygon, p.color)

	if has_node("PadCanvas/Visuals/ArrowPolygon"):
		var a = $PadCanvas/Visuals/ArrowPolygon
		draw_colored_polygon(a.polygon, a.color)
	
	if show_ranges:
		draw_circle(Vector2.ZERO, 60, Color("66d9efc8"), false, 1.0)
		draw_circle(Vector2.ZERO, 63.25, Color("66d9ef64"), false, 5.5)


func _on_theme_color_changed(key: String, color: Color) -> void:
	if key == color_key and is_instance_valid(poly):
		poly.color = color

	if key == arrow_color_key and is_instance_valid(arrow):
		arrow.color = color
