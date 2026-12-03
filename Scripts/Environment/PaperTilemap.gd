
class_name PaperTilemap
extends TileMapLayer

signal mesh_generated

@export var color_key: String = ""
@export var simplification_epsilon: float = 1.2
@export var generate_shadows: bool = true

# Lava edge animation settings.
@export_group("Lava Wave")
@export var lava_wave_enabled: bool = true
@export_range(0.0, 1.0, 0.01) var lava_wave_amplitude: float = 0.12
@export_range(1.0, 30.0, 0.5) var lava_wave_length: float = 8.0
@export_range(0.0, 5.0, 0.1) var lava_wave_speed: float = 1.5

var generated_polygons: Array[Polygon2D] = []
var island_holes: Array[PackedVector2Array] = []
var boundary_loops: Array[PackedVector2Array] = []

# Original polygon vertices, kept unchanged so the animation never accumulates
# positional errors.
var _base_polygon_data: Array[PackedVector2Array] = []

# Horizontal, top-facing boundary segments of the lava.
var _lava_top_edges: Array[PackedVector2Array] = []

var _lava_wave_time: float = 0.0
var _is_lava: bool = false


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	_is_lava = name.begins_with("Lava") or is_in_group("lava")

	if _is_lava:
		if z_index == 0:
			z_index = -5

		set_process(lava_wave_enabled)

	var global_node = get_node_or_null("/root/Global")

	if is_instance_valid(global_node):
		if global_node.has_signal("theme_color_changed"):
			global_node.theme_color_changed.connect(_on_theme_color_changed)

		if global_node.has_signal("style_changed"):
			global_node.style_changed.connect(_on_style_changed)

		if global_node.has_signal("pixelated_changed"):
			global_node.pixelated_changed.connect(_on_pixelated_changed)

		_apply_style_state()

		if not global_node.current_theme_colors.is_empty():
			if not color_key.is_empty() and global_node.current_theme_colors.has(color_key):
				_update_poly_colors(global_node.current_theme_colors[color_key])

			elif _is_lava and global_node.current_theme_colors.has("errorExtra"):
				var c = global_node.current_theme_colors["errorExtra"]

				if global_node.current_style == "paper":
					c = _get_paper_lava_color(c)

				_update_poly_colors(c)

			elif global_node.current_theme_colors.has("bg"):
				_update_poly_colors(global_node.current_theme_colors["bg"])
	else:
		self_modulate.a = 1.0


func _process(delta: float) -> void:
	if not _is_lava or not lava_wave_enabled:
		return

	if _lava_top_edges.is_empty() or _base_polygon_data.is_empty():
		return

	_lava_wave_time += delta * lava_wave_speed

	_update_lava_wave()


func _update_lava_wave() -> void:
	for i in range(generated_polygons.size()):
		var poly = generated_polygons[i]

		if not is_instance_valid(poly):
			continue

		if i >= _base_polygon_data.size():
			continue

		var base_points: PackedVector2Array = _base_polygon_data[i]
		var animated_points: PackedVector2Array = base_points.duplicate()

		for j in range(base_points.size()):
			var point: Vector2 = base_points[j]

			if _is_point_on_lava_top_edge(point):
				var phase: float = (
					(point.x / lava_wave_length) * TAU
					- _lava_wave_time
				)

				animated_points[j].y = (
					point.y
					+ sin(phase) * lava_wave_amplitude
				)

		poly.polygon = animated_points


func _is_point_on_lava_top_edge(point: Vector2) -> bool:
	for edge in _lava_top_edges:
		if edge.size() < 2:
			continue

		var a: Vector2 = edge[0]
		var b: Vector2 = edge[1]

		# Only animate horizontal edges that face upward.
		if b.x <= a.x:
			continue

		if absf(a.y - b.y) > 0.001:
			continue

		# Check whether this vertex belongs to the edge.
		if point.x >= a.x - 0.01 and point.x <= b.x + 0.01:
			if absf(point.y - a.y) < 0.01:
				return true

	return false


func _build_lava_top_edges(loops: Array[PackedVector2Array]) -> void:
	_lava_top_edges.clear()

	if not _is_lava:
		return

	for loop in loops:
		if loop.size() < 3:
			continue

		for i in range(loop.size()):
			var a: Vector2 = loop[i]
			var b: Vector2 = loop[(i + 1) % loop.size()]

			# The cell vectorization creates top-facing edges from left to right.
			# Bottom-facing edges run in the opposite direction.
			if b.x > a.x and absf(a.y - b.y) < 0.001:
				var edge := PackedVector2Array([a, b])
				_lava_top_edges.append(edge)


func _on_pixelated_changed(_is_pix: bool) -> void:
	_apply_style_state()


func _on_style_changed(_new_style: String) -> void:
	_apply_style_state()


func _get_paper_lava_color(base_color: Color) -> Color:
	var c = base_color
	c.s = clampf(c.s * 0.65, 0.0, 1.0)
	c = c.lightened(0.25)
	return c


func _apply_style_state(_arg = null) -> void:
	var global_node = get_node_or_null("/root/Global")

	var is_paper = false
	var is_pix = true

	if is_instance_valid(global_node):
		if "current_style" in global_node:
			is_paper = (global_node.current_style == "paper")

		if "pixelated" in global_node:
			is_pix = global_node.pixelated

	var use_vector_mesh = is_paper or (not is_pix)

	if use_vector_mesh:
		self_modulate.a = 0.0

		if generated_polygons.is_empty():
			call_deferred("_generate_vector_mesh")
		else:
			var active_mat = null

			if is_paper:
				if _is_lava:
					active_mat = preload("res://Assets/Textures/Paper/mat_paper_lava.tres")
				else:
					active_mat = preload("res://Assets/Textures/Paper/mat_paper_walls.tres")

			for poly in generated_polygons:
				if is_instance_valid(poly):
					poly.visible = true
					poly.material = active_mat

					if is_paper:
						if _is_lava and is_instance_valid(global_node) and global_node.current_theme_colors.has("errorExtra"):
							poly.color = _get_paper_lava_color(global_node.current_theme_colors["errorExtra"])

					elif not is_paper and is_instance_valid(global_node) and not global_node.current_theme_colors.is_empty():
						if not color_key.is_empty() and global_node.current_theme_colors.has(color_key):
							poly.color = global_node.current_theme_colors[color_key]

						elif _is_lava and global_node.current_theme_colors.has("errorExtra"):
							poly.color = global_node.current_theme_colors["errorExtra"]

						elif global_node.current_theme_colors.has("bg"):
							poly.color = global_node.current_theme_colors["bg"]
	else:
		self_modulate.a = 1.0

		for poly in generated_polygons:
			if is_instance_valid(poly):
				poly.visible = false


func _on_theme_color_changed(key: String, color: Color) -> void:
	var global_node = get_node_or_null("/root/Global")

	if key == color_key:
		_update_poly_colors(color)

	elif color_key.is_empty():
		if _is_lava and key == "errorExtra":
			var c = color

			if is_instance_valid(global_node) and global_node.current_style == "paper":
				c = _get_paper_lava_color(c)

			_update_poly_colors(c)

		elif not _is_lava and key == "bg":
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
		var d: float = Geometry2D.get_closest_point_to_segment(
			points[i],
			p1,
			p2
		).distance_to(points[i])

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

			if not adj_edges.has(p1):
				adj_edges[p1] = []

			adj_edges[p1].append(p2)

		if not cells.has(c + Vector2i(1, 0)):
			var p1 = Vector2(c.x + 1, c.y)
			var p2 = Vector2(c.x + 1, c.y + 1)

			if not adj_edges.has(p1):
				adj_edges[p1] = []

			adj_edges[p1].append(p2)

		if not cells.has(c + Vector2i(0, 1)):
			var p1 = Vector2(c.x + 1, c.y + 1)
			var p2 = Vector2(c.x, c.y + 1)

			if not adj_edges.has(p1):
				adj_edges[p1] = []

			adj_edges[p1].append(p2)

		if not cells.has(c + Vector2i(-1, 0)):
			var p1 = Vector2(c.x, c.y + 1)
			var p2 = Vector2(c.x, c.y)

			if not adj_edges.has(p1):
				adj_edges[p1] = []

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
	var empty_holes: Array[PackedVector2Array] = []

	if loops.is_empty():
		var empty_solids: Array[PackedVector2Array] = []
		return {"solids": empty_solids, "holes": empty_holes}

	if loops.size() == 1:
		return {"solids": loops, "holes": empty_holes}

	var outers: Array[PackedVector2Array] = []
	var holes: Array[PackedVector2Array] = []

	for l in loops:
		if Geometry2D.is_polygon_clockwise(l):
			holes.append(l)
		else:
			outers.append(l)

	if holes.is_empty():
		return {"solids": outers, "holes": empty_holes}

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
			if pt.y < min_y:
				min_y = pt.y

			if pt.y > max_y:
				max_y = pt.y

		min_y -= 10.0
		max_y += 10.0

		var x_cuts: Array[float] = []

		for h in enclosed_holes:
			for pt in h:
				x_cuts.append(pt.x)

		var outer_min_x = INF
		var outer_max_x = -INF

		for pt in outer:
			if pt.x < outer_min_x:
				outer_min_x = pt.x

			if pt.x > outer_max_x:
				outer_max_x = pt.x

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

	WorkerThreadPool.add_task(func():
		var loops = vectorize_cells(cells, simplification_epsilon)

		if loops.is_empty():
			return

		var data = build_solid_polygons(loops)

		call_deferred(
			"_apply_mesh_data",
			data["solids"],
			loops,
			data["holes"]
		)
	)


func _apply_mesh_data(
	solids: Array,
	loops: Array[PackedVector2Array],
	holes: Array[PackedVector2Array]
) -> void:
	boundary_loops = loops

	island_holes.clear()
	island_holes.assign(holes)

	_base_polygon_data.clear()
	_build_lava_top_edges(loops)

	var current_color = Color.WHITE
	var is_paper = false
	var is_pix = true

	if is_instance_valid(Global):
		if "current_style" in Global:
			is_paper = (Global.current_style == "paper")

		if "pixelated" in Global:
			is_pix = Global.pixelated

		if not Global.current_theme_colors.is_empty():
			if not color_key.is_empty() and Global.current_theme_colors.has(color_key):
				current_color = Global.current_theme_colors[color_key]

			elif _is_lava and Global.current_theme_colors.has("errorExtra"):
				var c = Global.current_theme_colors["errorExtra"]

				if is_paper:
					c = _get_paper_lava_color(c)

				current_color = c

			elif Global.current_theme_colors.has("bg"):
				current_color = Global.current_theme_colors["bg"]

	var use_vector_mesh = is_paper or (not is_pix)
	var active_mat = material

	if active_mat == null and is_paper:
		if _is_lava:
			active_mat = preload("res://Assets/Textures/Paper/mat_paper_lava.tres")
		else:
			active_mat = preload("res://Assets/Textures/Paper/mat_paper_walls.tres")

	for poly_data in solids:
		var p: PackedVector2Array = poly_data

		if p.size() < 3:
			continue

		var poly_node = Polygon2D.new()
		poly_node.polygon = p
		poly_node.material = active_mat
		poly_node.color = current_color
		poly_node.z_index = 0
		poly_node.visible = use_vector_mesh

		add_child(poly_node)

		generated_polygons.append(poly_node)
		_base_polygon_data.append(p.duplicate())

	self_modulate.a = 0.0

	# Enable animation only after the mesh and its boundary data are ready.
	set_process(_is_lava and lava_wave_enabled)

	mesh_generated.emit()
