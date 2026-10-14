class_name PaperTilemap
extends TileMapLayer

signal mesh_generated

@export var color_key: String = ""
@export var simplification_epsilon: float = 1.2

var generated_polygons: Array[Polygon2D] = []
var island_holes: Array[PackedVector2Array] = []
var boundary_loops: Array[PackedVector2Array] = []

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if global_node.has_signal("theme_color_changed"):
			global_node.theme_color_changed.connect(_on_theme_color_changed)
		if global_node.has_signal("style_changed"):
			global_node.style_changed.connect(_on_style_changed)
		if "current_style" in global_node:
			_apply_style_state(global_node.current_style)
		else:
			self_modulate.a = 1.0
		if not global_node.current_theme_colors.is_empty():
			if not color_key.is_empty() and global_node.current_theme_colors.has(color_key):
				_update_poly_colors(global_node.current_theme_colors[color_key])
			elif name.begins_with("Lava") and global_node.current_theme_colors.has("caret"):
				_update_poly_colors(global_node.current_theme_colors["caret"])
	else:
		self_modulate.a = 1.0

func _on_style_changed(new_style: String) -> void:
	_apply_style_state(new_style)

func _apply_style_state(style: String) -> void:
	if style == "paper":
		self_modulate.a = 0.0
		if generated_polygons.is_empty():
			call_deferred("_generate_vector_mesh")
		else:
			for poly in generated_polygons:
				if is_instance_valid(poly):
					poly.visible = true
	else:
		self_modulate.a = 1.0
		for poly in generated_polygons:
			if is_instance_valid(poly):
				poly.visible = false

func _on_theme_color_changed(key: String, color: Color) -> void:
	if key == color_key:
		_update_poly_colors(color)
	elif color_key.is_empty() and name.begins_with("Lava") and key == "caret":
		_update_poly_colors(color)

func _update_poly_colors(color: Color) -> void:
	for poly in generated_polygons:
		if is_instance_valid(poly):
			poly.color = color

func get_island_holes() -> Array[PackedVector2Array]:
	return island_holes

func get_boundary_loops() -> Array[PackedVector2Array]:
	return boundary_loops

static func rdp_open(points: PackedVector2Array, epsilon: float) -> PackedVector2Array:
	if points.size() < 3:
		return points
	var dmax: float = 0.0
	var index: int = 0
	var p1: Vector2 = points[0]
	var p2: Vector2 = points[points.size() - 1]
	for i in range(1, points.size() - 1):
		var d: float = Geometry2D.get_closest_point_to_segment(points[i], p1, p2).distance_to(points[i])
		if d > dmax:
			index = i
			dmax = d
	if dmax > epsilon:
		var rec1 = rdp_open(points.slice(0, index + 1), epsilon)
		var rec2 = rdp_open(points.slice(index), epsilon)
		var res = rec1.slice(0, rec1.size() - 1)
		res.append_array(rec2)
		return res
	else:
		return PackedVector2Array([p1, p2])

static func simplify_closed_polygon(poly: PackedVector2Array, epsilon: float) -> PackedVector2Array:
	if poly.size() < 4:
		return poly
	var max_d: float = 0.0
	var split_idx: int = 1
	var p0: Vector2 = poly[0]
	for i in range(1, poly.size()):
		var d: float = p0.distance_to(poly[i])
		if d > max_d:
			max_d = d
			split_idx = i
	var half1 = poly.slice(0, split_idx + 1)
	var half2 = poly.slice(split_idx)
	half2.append(p0)
	var simp1 = rdp_open(half1, epsilon)
	var simp2 = rdp_open(half2, epsilon)
	var res = simp1.slice(0, simp1.size() - 1)
	res.append_array(simp2.slice(0, simp2.size() - 1))
	return res

static func vectorize_cells(cells_array: Array, epsilon: float = 1.2) -> Array[PackedVector2Array]:
	var cells = {}
	for c in cells_array:
		cells[c] = true

	var adj_edges: Dictionary = {}
	for c in cells.keys():
		if not cells.has(c + Vector2i(0, -1)):
			var p1 = Vector2(c.x, c.y)
			var p2 = Vector2(c.x + 1, c.y)
			if not adj_edges.has(p1): adj_edges[p1] = []
			adj_edges[p1].append(p2)
		if not cells.has(c + Vector2i(1, 0)):
			var p1 = Vector2(c.x + 1, c.y)
			var p2 = Vector2(c.x + 1, c.y + 1)
			if not adj_edges.has(p1): adj_edges[p1] = []
			adj_edges[p1].append(p2)
		if not cells.has(c + Vector2i(0, 1)):
			var p1 = Vector2(c.x + 1, c.y + 1)
			var p2 = Vector2(c.x, c.y + 1)
			if not adj_edges.has(p1): adj_edges[p1] = []
			adj_edges[p1].append(p2)
		if not cells.has(c + Vector2i(-1, 0)):
			var p1 = Vector2(c.x, c.y + 1)
			var p2 = Vector2(c.x, c.y)
			if not adj_edges.has(p1): adj_edges[p1] = []
			adj_edges[p1].append(p2)

	var polygons: Array[PackedVector2Array] = []
	while not adj_edges.is_empty():
		var start_p: Vector2 = adj_edges.keys()[0]
		var poly = PackedVector2Array()
		var curr = start_p
		var loop_broken = false
		while true:
			poly.append(curr)
			if not adj_edges.has(curr) or adj_edges[curr].is_empty():
				loop_broken = true
				break
			var next_p = adj_edges[curr].pop_back()
			if adj_edges[curr].is_empty():
				adj_edges.erase(curr)
			curr = next_p
			if curr == start_p:
				break
		if not loop_broken and poly.size() >= 3:
			var simp = simplify_closed_polygon(poly, epsilon)
			if simp.size() >= 3:
				polygons.append(simp)
	return polygons

static func build_solid_polygons(loops: Array[PackedVector2Array]) -> Dictionary:
	if loops.is_empty():
		return {"solids": [], "holes": []}
	if loops.size() == 1:
		return {"solids": loops, "holes": []}

	var outers: Array[PackedVector2Array] = []
	var holes: Array[PackedVector2Array] = []
	for l in loops:
		if Geometry2D.is_polygon_clockwise(l):
			holes.append(l)
		else:
			outers.append(l)

	if holes.is_empty():
		return {"solids": outers, "holes": []}

	var all_solids: Array[PackedVector2Array] = []
	for outer in outers:
		var enclosed_holes: Array[PackedVector2Array] = []
		for h in holes:
			if Geometry2D.is_point_in_polygon(h[0], outer):
				enclosed_holes.append(h)

		if enclosed_holes.is_empty():
			all_solids.append(outer)
			continue

		var min_y = INF
		var max_y = -INF
		for pt in outer:
			if pt.y < min_y: min_y = pt.y
			if pt.y > max_y: max_y = pt.y
		min_y -= 10.0
		max_y += 10.0

		var x_cuts: Array[float] = []
		for h in enclosed_holes:
			for pt in h:
				x_cuts.append(pt.x)

		var outer_min_x = INF
		var outer_max_x = -INF
		for pt in outer:
			if pt.x < outer_min_x: outer_min_x = pt.x
			if pt.x > outer_max_x: outer_max_x = pt.x
		x_cuts.append(outer_min_x - 5.0)
		x_cuts.append(outer_max_x + 5.0)
		x_cuts.sort()

		var unique_x: Array[float] = []
		for x in x_cuts:
			if unique_x.is_empty() or abs(x - unique_x[unique_x.size() - 1]) > 0.5:
				unique_x.append(x)

		for i in range(unique_x.size() - 1):
			var x0 = unique_x[i] - 0.25
			var x1 = unique_x[i + 1] + 0.25
			var strip = PackedVector2Array([
				Vector2(x0, min_y),
				Vector2(x1, min_y),
				Vector2(x1, max_y),
				Vector2(x0, max_y)
			])
			var pieces = Geometry2D.intersect_polygons(outer, strip)
			for h in enclosed_holes:
				var next_pieces: Array[PackedVector2Array] = []
				for p in pieces:
					var diff = Geometry2D.clip_polygons(p, h)
					for d in diff:
						if not Geometry2D.is_polygon_clockwise(d):
							next_pieces.append(d)
				pieces = next_pieces
			for p in pieces:
				if p.size() >= 3 and not Geometry2D.is_polygon_clockwise(p):
					all_solids.append(p)

	return {"solids": all_solids, "holes": holes}

func _generate_vector_mesh() -> void:
	var cells = get_used_cells()
	if cells.is_empty():
		return

	var loops = vectorize_cells(cells, simplification_epsilon)
	if loops.is_empty():
		return

	self_modulate.a = 0.0
	boundary_loops = loops

	var data = build_solid_polygons(loops)
	var solids: Array = data["solids"]
	island_holes = data["holes"]

	var current_color = Color.WHITE
	var is_paper = true
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if "current_style" in global_node:
			is_paper = (global_node.current_style == "paper")
		if not global_node.current_theme_colors.is_empty():
			if not color_key.is_empty() and global_node.current_theme_colors.has(color_key):
				current_color = global_node.current_theme_colors[color_key]
			elif name.begins_with("Lava") and global_node.current_theme_colors.has("caret"):
				current_color = global_node.current_theme_colors["caret"]
			elif global_node.current_theme_colors.has("bg"):
				current_color = global_node.current_theme_colors["bg"]

	var paper_mat = material
	if paper_mat == null:
		if name.begins_with("Lava") or is_in_group("lava"):
			paper_mat = preload("res://Assets/Textures/Paper/mat_paper_lava.tres")
		else:
			paper_mat = preload("res://Assets/Textures/Paper/mat_paper_walls.tres")

	for poly_data in solids:
		var p: PackedVector2Array = poly_data
		if p.size() < 3:
			continue
		var poly_node = Polygon2D.new()
		poly_node.polygon = p
		poly_node.material = paper_mat
		poly_node.color = current_color
		poly_node.z_index = 0
		poly_node.visible = is_paper
		add_child(poly_node)
		generated_polygons.append(poly_node)

	mesh_generated.emit()
