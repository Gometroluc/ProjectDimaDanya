extends Node2D

@export var shadow_opacity: float = 0.35
@export var force_black: bool = true

@onready var player = get_parent().get_parent()

var hatch_mat: ShaderMaterial = null
var original_polygons: Dictionary = {}
var shadow_canvas: CanvasLayer = null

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
	if bands.is_empty():
		shadow.visible = false
		return
	shadow.visible = true
	shadow.polygon = bands[0]
	for c in shadow.get_children():
		if c.name.begins_with("ExtraHatchBand"):
			shadow.remove_child(c)
			c.queue_free()
	for i in range(1, bands.size()):
		var extra = Polygon2D.new()
		extra.name = "ExtraHatchBand" + str(i)
		extra.polygon = bands[i]
		extra.color = shadow.color
		extra.material = shadow.material
		shadow.add_child(extra)

var cached_lavas: Array[TileMapLayer] = []

func _update_cached_lavas() -> void:
	cached_lavas.clear()
	var nodes = get_tree().get_nodes_in_group("lava")
	if nodes.is_empty():
		nodes = get_tree().get_nodes_in_group("enemy")
	for n in nodes:
		if n is TileMapLayer and n.name.begins_with("Lava"):
			cached_lavas.append(n)

func update_shadows(offset, delta: float) -> void:
	if not is_instance_valid(player) or not player.is_visible_in_tree():
		if is_instance_valid(shadow_canvas):
			shadow_canvas.visible = false
		for shadow in get_children():
			if shadow is CanvasItem:
				shadow.visible = false
		return
	if is_instance_valid(shadow_canvas):
		shadow_canvas.visible = true
	var global_node = get_node_or_null("/root/Global")
	var is_hatch = is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme()
	if cached_lavas.is_empty() or not is_instance_valid(cached_lavas[0]):
		_update_cached_lavas()
	var j_scale = player.jump_scale if ("jump_scale" in player and player.jump_scale > 0.001) else 1.0

	for shadow in get_children():
		if not (shadow is Polygon2D):
			continue
		var shape_name = shadow.name.replace("Shadow", "")
		var shape_node = player.get_node("PlayerCanvas/ForegroundVisuals").get_node_or_null(shape_name)
		if shape_node and shape_node.visible:
			shadow.visible = true
			shadow.global_rotation = shape_node.global_rotation
			if j_scale > 1.001:
				shadow.global_scale = shape_node.global_scale / j_scale
			else:
				shadow.global_scale = shape_node.global_scale
			
			var base_pos = player.to_global(player.visuals.position)
			if shape_name == "DirectionTriangle":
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
			if is_hatch:
				if shadow.material == null:
					shadow.material = _get_or_create_hatch_mat()
				var shape_in_shadow = PackedVector2Array()
				for pt in shape_node.polygon:
					shape_in_shadow.append(shadow.to_local(shape_node.to_global(pt)))
				var bands = Geometry2D.clip_polygons(orig, shape_in_shadow)
				_apply_clipped_shadow_polygons(shadow, bands)
			else:
				if shadow.material != null:
					shadow.material = null
				shadow.polygon = orig
				for c in shadow.get_children():
					if c.name.begins_with("ExtraHatchBand"):
						shadow.remove_child(c)
						c.queue_free()
		else:
			shadow.visible = false

	if is_hatch:
		self.modulate = Color(0, 0, 0, 1.0)
	else:
		if force_black:
			self.modulate = Color(0, 0, 0, shadow_opacity)
		else:
			self.modulate.a = shadow_opacity
