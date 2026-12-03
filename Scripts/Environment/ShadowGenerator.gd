extends Node

@export var shadow_opacity: float = 0.35
@export var shadow_scale_mult: float = 1.0
var shadow: Polygon2D
var poly = null
var orig_polygon: PackedVector2Array = PackedVector2Array()
var height_offset: float = 0.0
var jump_scale: float = 1.0
var shadows_offset: Vector2 = Vector2(3, 3)
var is_active: bool = true

var hatch_mat: ShaderMaterial = null
var cached_lavas: Array[TileMapLayer] = []
var last_checked_pos: Vector2 = Vector2(INF, INF)
var cached_lava_offset: Vector2 = Vector2.ZERO
var _last_sync_pos: Vector2 = Vector2(INF, INF)
var _last_sync_rot: float = INF
var _last_sync_scale: Vector2 = Vector2(INF, INF)
var _last_sync_hatch: int = -1
var _last_sync_poly_size: int = -1

func _update_cached_lavas() -> void:
	cached_lavas.clear()
	var nodes = get_tree().get_nodes_in_group("lava")
	if nodes.is_empty():
		nodes = get_tree().get_nodes_in_group("enemy")
	for n in nodes:
		if n is TileMapLayer and n.name.begins_with("Lava"):
			cached_lavas.append(n)

func _get_or_create_hatch_mat() -> ShaderMaterial:
	if hatch_mat == null:
		hatch_mat = ShaderMaterial.new()
		hatch_mat.shader = preload("res://Shaders/hatch_pattern.gdshader")
		hatch_mat.set_shader_parameter("stripe_interval", 2)
		hatch_mat.set_shader_parameter("transparent_bg", true)
	hatch_mat.set_shader_parameter("direction", 2)
	return hatch_mat

func _update_shadow_style() -> void:
	var global_node = get_node_or_null("/root/Global")
	var is_hatch = is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme()
	if is_instance_valid(shadow):
		if is_hatch:
			shadow.material = _get_or_create_hatch_mat()
			shadow.color = Color.BLACK
			if is_active and is_instance_valid(poly) and poly.visible and poly.is_visible_in_tree() and poly.modulate.a > 0.01:
				shadow.visible = true
				shadow.modulate.a = poly.modulate.a
		else:
			shadow.material = null
			shadow.color = Color.BLACK
			if orig_polygon.size() > 0:
				shadow.polygon = orig_polygon.duplicate()
			for c in shadow.get_children():
				if c is Polygon2D and c.name.begins_with("ExtraHatchBand"):
					c.visible = false
			if is_active and is_instance_valid(poly) and poly.visible and poly.is_visible_in_tree() and poly.modulate.a > 0.01:
				shadow.visible = true
				shadow.modulate.a = shadow_opacity * poly.modulate.a

func _ready():
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if global_node.has_signal("hatch_theme_changed"):
			global_node.hatch_theme_changed.connect(func(_h): _update_shadow_style())
		if global_node.has_signal("style_changed"):
			global_node.style_changed.connect(func(_s): _update_shadow_style())

func set_poly(polygon):
	poly = polygon
	orig_polygon = poly.polygon.duplicate()
	if is_instance_valid(shadow):
		shadow.polygon = orig_polygon.duplicate()
		return
	var canvas = get_tree().get_first_node_in_group("shadow_tilemaps")
	if canvas:
		shadow = Polygon2D.new()
		shadow.polygon = orig_polygon.duplicate()
		shadow.color = Color.BLACK
		shadow.visible = false
		shadow.modulate.a = 0.0
		shadow.global_position = poly.global_position + shadows_offset
		shadow.global_scale = poly.global_scale * shadow_scale_mult
		shadow.global_rotation = poly.global_rotation
		_update_shadow_style()
		shadow.visible = false
		canvas.call_deferred("add_child", shadow)

func hide_shadow() -> void:
	is_active = false
	if is_instance_valid(shadow):
		shadow.visible = false
		shadow.modulate.a = 0.0

func show_shadow() -> void:
	is_active = true
	var global_node = get_node_or_null("/root/Global")
	var is_hatch = is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme()
	if is_instance_valid(shadow):
		shadow.visible = true
		if is_hatch:
			shadow.modulate.a = poly.modulate.a if is_instance_valid(poly) else 1.0
		else:
			shadow.modulate.a = shadow_opacity * (poly.modulate.a if is_instance_valid(poly) else 1.0)

func _apply_clipped_shadow_polygons(bands: Array[PackedVector2Array]) -> void:
	if not is_instance_valid(shadow):
		return
	if bands.is_empty():
		shadow.visible = false
		return
	shadow.visible = true
	shadow.polygon = bands[0]
	var existing_extras: Array[Polygon2D] = []
	for c in shadow.get_children():
		if c is Polygon2D and c.name.begins_with("ExtraHatchBand"):
			existing_extras.append(c)
	var needed = bands.size() - 1
	while existing_extras.size() < needed:
		var extra = Polygon2D.new()
		extra.name = "ExtraHatchBand" + str(existing_extras.size() + 1)
		shadow.add_child(extra)
		existing_extras.append(extra)
	for idx in range(existing_extras.size()):
		var ex = existing_extras[idx]
		var b_idx = idx + 1
		if b_idx < bands.size() and bands[b_idx].size() >= 3:
			ex.polygon = bands[b_idx]
			ex.color = shadow.color
			ex.material = shadow.material
			ex.visible = true
		else:
			ex.visible = false

func _process(delta):
	if poly == null or not is_instance_valid(poly) or not is_instance_valid(shadow):
		return
	var eff_alpha = poly.modulate.a
	var parent_node = poly.get_parent()
	if is_instance_valid(parent_node) and parent_node is CanvasItem:
		eff_alpha *= parent_node.modulate.a
	if not is_active or not poly.visible or not poly.is_visible_in_tree() or eff_alpha <= 0.01 or poly.scale.length_squared() <= 0.0001:
		shadow.visible = false
		return

	var global_node = Global
	var is_hatch = is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme()
	var hatch_int = 1 if is_hatch else 0

	shadow.global_rotation = poly.global_rotation
	if jump_scale > 1.001:
		shadow.global_scale = (poly.global_scale / jump_scale) * shadow_scale_mult
	elif height_offset > 0.0:
		var scale_factor = clampf(1.0 - (height_offset / 100.0) * 0.35, 0.55, 1.0)
		shadow.global_scale = poly.global_scale * scale_factor * shadow_scale_mult
	else:
		shadow.global_scale = poly.global_scale * shadow_scale_mult

	if is_hatch:
		shadow.modulate.a = eff_alpha
	else:
		shadow.modulate.a = shadow_opacity * eff_alpha

	var final_pos = poly.global_position + shadows_offset + Vector2(0, height_offset)
	
	if final_pos != last_checked_pos:
		last_checked_pos = final_pos
		cached_lava_offset = Vector2.ZERO
		if cached_lavas.is_empty() or not is_instance_valid(cached_lavas[0]):
			_update_cached_lavas()
		for lava in cached_lavas:
			if is_instance_valid(lava):
				var local_pos = lava.to_local(final_pos)
				var map_pos = lava.local_to_map(local_pos)
				if lava.get_cell_source_id(map_pos) != -1:
					cached_lava_offset = Vector2(0, 1)
					break
				
	shadow.global_position = final_pos + cached_lava_offset
	shadow.visible = true

	var orig = orig_polygon if orig_polygon.size() > 0 else poly.polygon
	var cur_poly_size = poly.polygon.size()
	if _last_sync_pos == final_pos and _last_sync_rot == shadow.global_rotation and _last_sync_scale == shadow.global_scale and _last_sync_hatch == hatch_int and _last_sync_poly_size == cur_poly_size:
		return
	_last_sync_pos = final_pos
	_last_sync_rot = shadow.global_rotation
	_last_sync_scale = shadow.global_scale
	_last_sync_hatch = hatch_int
	_last_sync_poly_size = cur_poly_size

	if is_hatch:
		var obj_in_shadow = PackedVector2Array()
		for pt in poly.polygon:
			obj_in_shadow.append(shadow.to_local(poly.to_global(pt)))
		var bands = Geometry2D.clip_polygons(orig, obj_in_shadow)
		_apply_clipped_shadow_polygons(bands)
	else:
		shadow.polygon = orig
		for c in shadow.get_children():
			if c is Polygon2D and c.name.begins_with("ExtraHatchBand"):
				c.visible = false

func _exit_tree():
	if is_instance_valid(shadow):
		shadow.queue_free()

func modulate(mod):
	if is_instance_valid(shadow):
		shadow.modulate = mod
	if mod.a <= 0.001:
		hide_shadow()
	else:
		is_active = true
