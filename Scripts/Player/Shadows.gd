extends Node2D

@export var shadow_opacity: float = 0.35
@export var force_black: bool = true

@onready var player = get_parent().get_parent()

var hatch_mat: ShaderMaterial = null
var original_polygons: Dictionary = {}
var shadow_canvas: CanvasLayer = null
var _shadow_items: Array[Dictionary] = []
var _fg_vis: Node = null

func _get_or_create_hatch_mat() -> ShaderMaterial:
	if hatch_mat == null:
		hatch_mat = ShaderMaterial.new()
		hatch_mat.shader = preload("res://Shaders/hatch_pattern.gdshader")
		hatch_mat.set_shader_parameter("stripe_interval", 2)
		hatch_mat.set_shader_parameter("transparent_bg", true)
	hatch_mat.set_shader_parameter("direction", 2)
	return hatch_mat

func update_shadow_style() -> void:
	var global_node = get_node_or_null("/root/Global")
	var is_hatch = is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme()
	for shadow in get_children():
		if shadow is Polygon2D:
			if is_hatch:
				shadow.material = _get_or_create_hatch_mat()
				shadow.color = Color.BLACK
			else:
				shadow.material = null
				shadow.color = Color.BLACK
				if original_polygons.has(shadow.name):
					shadow.polygon = original_polygons[shadow.name].duplicate()
				for c in shadow.get_children():
					if c.name.begins_with("ExtraHatchBand"):
						shadow.remove_child(c)
						c.queue_free()
	if is_hatch:
		self.modulate = Color(0, 0, 0, 1.0)
	else:
		if force_black:
			self.modulate = Color(0, 0, 0, shadow_opacity)
		else:
			self.modulate.a = shadow_opacity

func _ready():
	for shadow in get_children():
		if shadow is Polygon2D:
			original_polygons[shadow.name] = shadow.polygon.duplicate()
			_shadow_items.append({
				"shadow": shadow,
				"shape_name": shadow.name.replace("Shadow", ""),
				"is_dir_tri": shadow.name == "DirectionTriangleShadow"
			})

	var parent_node = get_parent()
	if parent_node:
		shadow_canvas = CanvasLayer.new()
		shadow_canvas.name = "PlayerShadowCanvas"
		shadow_canvas.layer = 131
		shadow_canvas.follow_viewport_enabled = true
		parent_node.call_deferred("remove_child", self)
		shadow_canvas.call_deferred("add_child", self)
		if is_instance_valid(player):
			player.call_deferred("add_child", shadow_canvas)
		else:
			get_tree().current_scene.call_deferred("add_child", shadow_canvas)

	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if global_node.has_signal("hatch_theme_changed"):
			global_node.hatch_theme_changed.connect(func(_h): update_shadow_style())
		if global_node.has_signal("style_changed"):
			global_node.style_changed.connect(func(_s): update_shadow_style())
	update_shadow_style()

func _apply_clipped_shadow_polygons(shadow: Polygon2D, bands: Array[PackedVector2Array]) -> void:
	var existing_extras: Array[Polygon2D] = []
	for c in shadow.get_children():
		if c is Polygon2D and c.name.begins_with("ExtraHatchBand"):
			existing_extras.append(c)
	if bands.is_empty():
		shadow.visible = false
		for ex in existing_extras:
			ex.visible = false
		return
	shadow.visible = true
	shadow.polygon = bands[0]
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

var cached_lavas: Array[TileMapLayer] = []

func _update_cached_lavas() -> void:
	cached_lavas.clear()
	var nodes = get_tree().get_nodes_in_group("lava")
	if nodes.is_empty():
		nodes = get_tree().get_nodes_in_group("enemy")
	for n in nodes:
		if n is TileMapLayer and n.name.begins_with("Lava"):
			cached_lavas.append(n)

var cached_col_tilemaps: Array[TileMapLayer] = []

func _update_cached_col_tilemaps() -> void:
	cached_col_tilemaps.clear()
	var nodes = get_tree().get_nodes_in_group("collision_tilemaps")
	if nodes.is_empty():
		var root_node = get_tree().current_scene if get_tree() else null
		if is_instance_valid(root_node):
			for child in root_node.find_children("*", "TileMapLayer", true, false):
				if child.name.find("Collision") != -1 and child.visible and not child.get("is_invisible"):
					nodes.append(child)
	for n in nodes:
		if n is TileMapLayer and n.visible and not n.get("is_invisible"):
			cached_col_tilemaps.append(n)

func update_shadows(offset, delta: float) -> void:
	if not is_instance_valid(player) or not player.is_visible_in_tree():
		if is_instance_valid(shadow_canvas) and shadow_canvas.visible:
			shadow_canvas.visible = false
		for item in _shadow_items:
			var s: Polygon2D = item["shadow"]
			if is_instance_valid(s) and s.visible:
				s.visible = false
		return
	if is_instance_valid(shadow_canvas) and not shadow_canvas.visible:
		shadow_canvas.visible = true
	var global_node = Global
	var is_hatch = is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme()
	if cached_lavas.is_empty() or not is_instance_valid(cached_lavas[0]):
		_update_cached_lavas()
	if cached_col_tilemaps.is_empty() or not is_instance_valid(cached_col_tilemaps[0]):
		_update_cached_col_tilemaps()
	var j_scale = player.jump_scale if ("jump_scale" in player and player.jump_scale > 0.001) else 1.0
	if not is_instance_valid(_fg_vis):
		_fg_vis = player.foreground_visuals if ("foreground_visuals" in player and is_instance_valid(player.foreground_visuals)) else player.get_node_or_null("PlayerCanvas/ForegroundVisuals")

	for item in _shadow_items:
		var shadow: Polygon2D = item["shadow"]
		if not is_instance_valid(shadow):
			continue
		var shape_node: Polygon2D = item.get("shape_node")
		if not is_instance_valid(shape_node) and is_instance_valid(_fg_vis):
			shape_node = _fg_vis.get_node_or_null(item["shape_name"])
			item["shape_node"] = shape_node
		if shape_node and shape_node.visible:
			var is_dir_tri: bool = item["is_dir_tri"]
			shadow.visible = true
			shadow.global_rotation = shape_node.global_rotation
			if j_scale > 1.001:
				shadow.global_scale = shape_node.global_scale / j_scale
			else:
				shadow.global_scale = shape_node.global_scale
			
			var base_pos = player.to_global(player.visuals.position)
			if is_dir_tri:
				base_pos += Vector2(40, 0).rotated(player.visuals.global_rotation) * player.global_scale
			
			var final_pos = base_pos + offset
			var lava_offset = Vector2.ZERO
			for lava in cached_lavas:
				if is_instance_valid(lava):
					var local_pos = lava.to_local(final_pos)
					var map_pos = lava.local_to_map(local_pos)
					if lava.get_cell_source_id(map_pos) != -1:
						lava_offset = Vector2(0, 1)
						break
						
			shadow.global_position = final_pos + lava_offset
			
			var orig = original_polygons.get(shadow.name, shape_node.polygon)
			var bands: Array[PackedVector2Array] = []
			if is_hatch:
				if shadow.material == null:
					shadow.material = _get_or_create_hatch_mat()
				var shape_in_shadow = PackedVector2Array()
				for pt in shape_node.polygon:
					shape_in_shadow.append(shadow.to_local(shape_node.to_global(pt)))
				bands = Geometry2D.clip_polygons(orig, shape_in_shadow)
			else:
				if shadow.material != null:
					shadow.material = null
				bands = [orig]

			if not bands.is_empty() and not cached_col_tilemaps.is_empty():
				var s_rect = Rect2(shadow.to_global(orig[0]), Vector2.ZERO)
				for pt in orig:
					s_rect = s_rect.expand(shadow.to_global(pt))
				s_rect = s_rect.grow(2.0)

				var current_s = global_node.current_style if is_instance_valid(global_node) and "current_style" in global_node else "default"
				var is_paper = (current_s == "paper")

				for col in cached_col_tilemaps:
					if not is_instance_valid(col) or not col.visible or col.get("is_invisible"):
						continue
					if is_paper and "generated_polygons" in col and not col.generated_polygons.is_empty():
						for poly_node in col.generated_polygons:
							if not is_instance_valid(poly_node) or not poly_node.visible:
								continue
							var poly = poly_node.polygon
							if poly.size() < 3:
								continue
							var poly_rect = Rect2(col.to_global(poly[0]), Vector2.ZERO)
							for p in poly:
								poly_rect = poly_rect.expand(col.to_global(p))
							if not s_rect.intersects(poly_rect):
								continue
							var wall_in_shadow = PackedVector2Array()
							for p in poly:
								wall_in_shadow.append(shadow.to_local(col.to_global(p)))
							var next_bands: Array[PackedVector2Array] = []
							for b in bands:
								next_bands.append_array(Geometry2D.clip_polygons(b, wall_in_shadow))
							bands = next_bands
							if bands.is_empty():
								break
					else:
						var local_min = col.to_local(s_rect.position)
						var local_max = col.to_local(s_rect.end)
						var min_x = int(floor(minf(local_min.x, local_max.x))) - 1
						var max_x = int(ceil(maxf(local_min.x, local_max.x))) + 1
						var min_y = int(floor(minf(local_min.y, local_max.y))) - 1
						var max_y = int(ceil(maxf(local_min.y, local_max.y))) + 1

						var wall_spans: Array[PackedVector2Array] = []
						for y in range(min_y, max_y + 1):
							var in_span = false
							var span_start = 0
							for x in range(min_x, max_x + 2):
								var is_solid = false
								if x <= max_x:
									var cell = Vector2i(x, y)
									is_solid = (col.get_cell_source_id(cell) != -1)
								if is_solid:
									if not in_span:
										in_span = true
										span_start = x
								else:
									if in_span:
										in_span = false
										var p0 = shadow.to_local(col.to_global(Vector2(span_start, y)))
										var p1 = shadow.to_local(col.to_global(Vector2(x, y)))
										var p2 = shadow.to_local(col.to_global(Vector2(x, y + 1)))
										var p3 = shadow.to_local(col.to_global(Vector2(span_start, y + 1)))
										wall_spans.append(PackedVector2Array([p0, p1, p2, p3]))

						if not wall_spans.is_empty():
							for sp in wall_spans:
								var next_bands: Array[PackedVector2Array] = []
								for b in bands:
									next_bands.append_array(Geometry2D.clip_polygons(b, sp))
								bands = next_bands
								if bands.is_empty():
									break
					if bands.is_empty():
						break

			_apply_clipped_shadow_polygons(shadow, bands)
		else:
			shadow.visible = false

	if is_hatch:
		self.modulate = Color(0, 0, 0, 1.0)
	else:
		if force_black:
			self.modulate = Color(0, 0, 0, shadow_opacity)
		else:
			self.modulate.a = shadow_opacity
