class_name PaperTilemap
extends TileMapLayer

signal mesh_generated

@export var color_key: String = ""
@export var simplification_epsilon: float = 1.2
@export var generate_shadows: bool = true

const MAT_PAPER_LAVA = preload("res://Assets/Textures/Paper/mat_paper_lava.tres")
const MAT_PAPER_WALLS = preload("res://Assets/Textures/Paper/mat_paper_walls.tres")

static var _mesh_cache: Dictionary = {}

var generated_polygons: Array[Polygon2D] = []
var island_holes: Array[PackedVector2Array] = []
var boundary_loops: Array[PackedVector2Array] = []

var _baked_sprite: Sprite2D
var _baked_anim_textures: Array[ImageTexture] = []
var _baked_anim_durations: PackedFloat32Array = PackedFloat32Array()
var _baked_anim_frame: int = 0
var _baked_anim_timer: float = 0.0
var _has_baked_pixel_sprite: bool = false
var _vector_mesh_requested: bool = false


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	rendering_quadrant_size = 128
	physics_quadrant_size = 64

	if _is_lava() and z_index == 0:
		z_index = -5

	_bake_pixel_sprite()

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
			elif _is_lava() and global_node.current_theme_colors.has("errorExtra"):
				var c = global_node.current_theme_colors["errorExtra"]
				if global_node.current_style == "paper":
					c = _get_paper_lava_color(c)
				_update_poly_colors(c)
			elif global_node.current_theme_colors.has("bg"):
				_update_poly_colors(global_node.current_theme_colors["bg"])
	else:
		_set_pixel_visual_visible(true)


func _process(delta: float) -> void:
	if _baked_anim_textures.size() <= 1 or not is_instance_valid(_baked_sprite) or not _baked_sprite.visible:
		return
	_baked_anim_timer += delta
	var dur: float = _baked_anim_durations[_baked_anim_frame]
	if dur > 0.0 and _baked_anim_timer >= dur:
		_baked_anim_timer = fmod(_baked_anim_timer, dur)
		_baked_anim_frame = (_baked_anim_frame + 1) % _baked_anim_textures.size()
		_baked_sprite.texture = _baked_anim_textures[_baked_anim_frame]


func _is_lava() -> bool:
	return name.begins_with("Lava") or is_in_group("lava")


func _set_pixel_visual_visible(show_pixel: bool) -> void:
	if _has_baked_pixel_sprite and is_instance_valid(_baked_sprite):
		_baked_sprite.visible = show_pixel
		self_modulate.a = 0.0
	else:
		self_modulate.a = 1.0 if show_pixel else 0.0


func _bake_pixel_sprite() -> void:
	if tile_set == null:
		return
	var used_rect: Rect2i = get_used_rect()
	if used_rect.size.x <= 0 or used_rect.size.y <= 0:
		return

	var tile_sz: Vector2i = tile_set.tile_size
	var img_w: int = used_rect.size.x * tile_sz.x
	var img_h: int = used_rect.size.y * tile_sz.y
	if img_w <= 0 or img_h <= 0 or img_w > 8192 or img_h > 8192:
		return

	var cells: Array[Vector2i] = get_used_cells()
	if cells.is_empty():
		return

	var source_images: Dictionary = {}
	var max_anim_frames: int = 1
	var anim_durations: PackedFloat32Array = PackedFloat32Array()

	for cell in cells:
		var sid: int = get_cell_source_id(cell)
		if sid == -1:
			continue
		var atlas := tile_set.get_source(sid) as TileSetAtlasSource
		if atlas == null or atlas.texture == null:
			continue
		if not source_images.has(sid):
			var img: Image = atlas.texture.get_image()
			if img == null or img.is_empty():
				continue
			if img.is_compressed():
				img.decompress()
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			source_images[sid] = img
		var coords: Vector2i = get_cell_atlas_coords(cell)
		var fcount: int = atlas.get_tile_animation_frames_count(coords)
		if fcount > max_anim_frames:
			max_anim_frames = fcount
			anim_durations.resize(fcount)
			for f in range(fcount):
				anim_durations[f] = atlas.get_tile_animation_frame_duration(coords, f)

	if source_images.is_empty():
		return

	_baked_anim_textures.clear()
	_baked_anim_durations = anim_durations

	var is_1px: bool = (tile_sz == Vector2i(1, 1))
	var origin: Vector2i = used_rect.position

	for frame_idx in range(max_anim_frames):
		var out_img := Image.create(img_w, img_h, false, Image.FORMAT_RGBA8)
		for cell in cells:
			var sid: int = get_cell_source_id(cell)
			var src_img: Image = source_images.get(sid)
			if src_img == null:
				continue
			var atlas := tile_set.get_source(sid) as TileSetAtlasSource
			var coords: Vector2i = get_cell_atlas_coords(cell)
			var alt: int = get_cell_alternative_tile(cell)
			var fcount: int = atlas.get_tile_animation_frames_count(coords)
			var region: Rect2i = atlas.get_tile_animation_frame_texture_region(coords, frame_idx % fcount) if fcount > 1 else atlas.get_tile_texture_region(coords)
			var tdata: TileData = atlas.get_tile_data(coords, alt)
			var mod_col: Color = tdata.modulate if tdata else Color.WHITE

			var dst_pos: Vector2i = (cell - origin) * tile_sz
			if is_1px:
				var px: Color = src_img.get_pixelv(region.position)
				if mod_col != Color.WHITE:
					px *= mod_col
				out_img.set_pixelv(dst_pos, px)
			else:
				var flip_h: bool = tdata.flip_h if tdata else false
				var flip_v: bool = tdata.flip_v if tdata else false
				var transpose: bool = tdata.transpose if tdata else false
				if not flip_h and not flip_v and not transpose and mod_col == Color.WHITE:
					out_img.blit_rect(src_img, region, dst_pos)
				else:
					var tile_img: Image = src_img.get_region(region)
					if transpose:
						tile_img.rotate_90(CLOCKWISE)
						tile_img.flip_x()
					if flip_h:
						tile_img.flip_x()
					if flip_v:
						tile_img.flip_y()
					if mod_col != Color.WHITE:
						for py in range(tile_img.get_height()):
							for px_x in range(tile_img.get_width()):
								tile_img.set_pixel(px_x, py, tile_img.get_pixel(px_x, py) * mod_col)
					out_img.blit_rect(tile_img, Rect2i(Vector2i.ZERO, tile_img.get_size()), dst_pos)

		_baked_anim_textures.append(ImageTexture.create_from_image(out_img))

	_baked_sprite = Sprite2D.new()
	_baked_sprite.name = "BakedPixelSprite"
	_baked_sprite.centered = false
	_baked_sprite.position = map_to_local(origin) - Vector2(tile_sz) * 0.5
	_baked_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_baked_sprite.texture = _baked_anim_textures[0]
	_baked_sprite.z_index = 0
	if material != null:
		_baked_sprite.material = material
	add_child(_baked_sprite)
	_has_baked_pixel_sprite = true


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
		_set_pixel_visual_visible(false)
		if generated_polygons.is_empty():
			if not _vector_mesh_requested:
				_vector_mesh_requested = true
				call_deferred("_generate_vector_mesh")
		else:
			var active_mat = MAT_PAPER_LAVA if (is_paper and _is_lava()) else (MAT_PAPER_WALLS if is_paper else null)
			for poly in generated_polygons:
				if is_instance_valid(poly):
					poly.visible = true
					poly.material = active_mat
					if is_paper:
						if _is_lava() and is_instance_valid(global_node) and global_node.current_theme_colors.has("errorExtra"):
							poly.color = _get_paper_lava_color(global_node.current_theme_colors["errorExtra"])
					elif is_instance_valid(global_node) and not global_node.current_theme_colors.is_empty():
						if not color_key.is_empty() and global_node.current_theme_colors.has(color_key):
							poly.color = global_node.current_theme_colors[color_key]
						elif _is_lava() and global_node.current_theme_colors.has("errorExtra"):
							poly.color = global_node.current_theme_colors["errorExtra"]
						elif global_node.current_theme_colors.has("bg"):
							poly.color = global_node.current_theme_colors["bg"]
	else:
		_set_pixel_visual_visible(true)
		for poly in generated_polygons:
			if is_instance_valid(poly):
				poly.visible = false


func _on_theme_color_changed(key: String, color: Color) -> void:
	var global_node = get_node_or_null("/root/Global")
	if key == color_key:
		_update_poly_colors(color)
	elif color_key.is_empty():
		if _is_lava() and key == "errorExtra":
			var c = color
			if is_instance_valid(global_node) and global_node.current_style == "paper":
				c = _get_paper_lava_color(c)
			_update_poly_colors(c)
		elif not _is_lava() and key == "bg":
			_update_poly_colors(color)


func _update_poly_colors(color: Color) -> void:
	for poly in generated_polygons:
		if is_instance_valid(poly):
			poly.color = color


func get_island_holes() -> Array[PackedVector2Array]:
	return island_holes


func get_boundary_loops() -> Array[PackedVector2Array]:
	return boundary_loops


static func _pack_xy(x: int, y: int) -> int:
	return ((x & 0xFFFFFFFF) << 32) | (y & 0xFFFFFFFF)


static func _unpack_vec2(key: int) -> Vector2:
	var ix: int = (key >> 32) & 0xFFFFFFFF
	if ix >= 0x80000000:
		ix -= 0x100000000
	var iy: int = key & 0xFFFFFFFF
	if iy >= 0x80000000:
		iy -= 0x100000000
	return Vector2(ix, iy)


static func rdp_open(points: PackedVector2Array, epsilon: float) -> PackedVector2Array:
	var n: int = points.size()
	if n < 3:
		return points
	var eps_sq: float = epsilon * epsilon
	var dmax_sq: float = 0.0
	var index: int = 0
	var p1: Vector2 = points[0]
	var p2: Vector2 = points[n - 1]
	var seg: Vector2 = p2 - p1
	var seg_len_sq: float = seg.length_squared()

	for i in range(1, n - 1):
		var pt: Vector2 = points[i]
		var d_sq: float
		if seg_len_sq <= 0.000001:
			d_sq = pt.distance_squared_to(p1)
		else:
			var t: float = clampf((pt - p1).dot(seg) / seg_len_sq, 0.0, 1.0)
			var proj: Vector2 = p1 + seg * t
			d_sq = pt.distance_squared_to(proj)
		if d_sq > dmax_sq:
			index = i
			dmax_sq = d_sq

	if dmax_sq > eps_sq:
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
	var max_d_sq: float = 0.0
	var split_idx: int = 1
	var p0: Vector2 = poly[0]
	for i in range(1, poly.size()):
		var d_sq: float = p0.distance_squared_to(poly[i])
		if d_sq > max_d_sq:
			max_d_sq = d_sq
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
	var cells: Dictionary = {}
	for c in cells_array:
		cells[_pack_xy(c.x, c.y)] = true

	var adj_edges: Dictionary = {}
	for c in cells_array:
		var cx: int = c.x
		var cy: int = c.y
		if not cells.has(_pack_xy(cx, cy - 1)):
			var k1: int = _pack_xy(cx, cy)
			var k2: int = _pack_xy(cx + 1, cy)
			if not adj_edges.has(k1): adj_edges[k1] = []
			adj_edges[k1].append(k2)
		if not cells.has(_pack_xy(cx + 1, cy)):
			var k1: int = _pack_xy(cx + 1, cy)
			var k2: int = _pack_xy(cx + 1, cy + 1)
			if not adj_edges.has(k1): adj_edges[k1] = []
			adj_edges[k1].append(k2)
		if not cells.has(_pack_xy(cx, cy + 1)):
			var k1: int = _pack_xy(cx + 1, cy + 1)
			var k2: int = _pack_xy(cx, cy + 1)
			if not adj_edges.has(k1): adj_edges[k1] = []
			adj_edges[k1].append(k2)
		if not cells.has(_pack_xy(cx - 1, cy)):
			var k1: int = _pack_xy(cx, cy + 1)
			var k2: int = _pack_xy(cx, cy)
			if not adj_edges.has(k1): adj_edges[k1] = []
			adj_edges[k1].append(k2)

	var polygons: Array[PackedVector2Array] = []
	while not adj_edges.is_empty():
		var start_k: int = adj_edges.keys()[0]
		var poly := PackedVector2Array()
		var curr_k: int = start_k
		var loop_broken: bool = false
		while true:
			var curr_v: Vector2 = _unpack_vec2(curr_k)
			var sz: int = poly.size()
			if sz >= 2:
				var p_a: Vector2 = poly[sz - 2]
				var p_b: Vector2 = poly[sz - 1]
				if is_zero_approx((p_b.x - p_a.x) * (curr_v.y - p_b.y) - (p_b.y - p_a.y) * (curr_v.x - p_b.x)):
					poly[sz - 1] = curr_v
				else:
					poly.append(curr_v)
			else:
				poly.append(curr_v)

			if not adj_edges.has(curr_k) or adj_edges[curr_k].is_empty():
				loop_broken = true
				break
			var next_k: int = adj_edges[curr_k].pop_back()
			if adj_edges[curr_k].is_empty():
				adj_edges.erase(curr_k)
			curr_k = next_k
			if curr_k == start_k:
				break

		if not loop_broken and poly.size() >= 3:
			var end_sz: int = poly.size()
			var p_prev2: Vector2 = poly[end_sz - 2]
			var p_prev1: Vector2 = poly[end_sz - 1]
			var p_first: Vector2 = poly[0]
			if is_zero_approx((p_prev1.x - p_prev2.x) * (p_first.y - p_prev1.y) - (p_prev1.y - p_prev2.y) * (p_first.x - p_prev1.x)):
				poly.remove_at(end_sz - 1)

			if poly.size() >= 3:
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
		var pieces: Array[PackedVector2Array] = [outer]
		for h in holes:
			if not Geometry2D.is_point_in_polygon(h[0], outer):
				continue
			var next_pieces: Array[PackedVector2Array] = []
			for p in pieces:
				var diff = Geometry2D.clip_polygons(p, h)
				for d in diff:
					if d.size() >= 3 and not Geometry2D.is_polygon_clockwise(d):
						next_pieces.append(d)
			pieces = next_pieces
		all_solids.append_array(pieces)

	return {"solids": all_solids, "holes": holes}


func _get_mesh_cache_key() -> String:
	var scene_path: String = ""
	if is_inside_tree() and is_instance_valid(get_tree().current_scene):
		scene_path = get_tree().current_scene.scene_file_path
	if scene_path.is_empty():
		return ""
	return "%s|%s|%.3f" % [scene_path, String(get_path()), simplification_epsilon]


func _generate_vector_mesh() -> void:
	var cache_key: String = _get_mesh_cache_key()
	if not cache_key.is_empty() and _mesh_cache.has(cache_key):
		var cached: Dictionary = _mesh_cache[cache_key]
		_apply_mesh_data(cached["solids"], cached["loops"], cached["holes"])
		return

	var cells = get_used_cells()
	if cells.is_empty():
		return

	var eps: float = simplification_epsilon
	WorkerThreadPool.add_task(func():
		var loops = vectorize_cells(cells, eps)
		if loops.is_empty():
			return
		var data = build_solid_polygons(loops)
		call_deferred("_on_mesh_built", cache_key, data["solids"], loops, data["holes"])
	)


func _on_mesh_built(cache_key: String, solids: Array, loops: Array[PackedVector2Array], holes: Array[PackedVector2Array]) -> void:
	if not cache_key.is_empty():
		_mesh_cache[cache_key] = {
			"solids": solids,
			"loops": loops,
			"holes": holes
		}
	_apply_mesh_data(solids, loops, holes)


func _apply_mesh_data(solids: Array, loops: Array[PackedVector2Array], holes: Array[PackedVector2Array]) -> void:
	if not is_inside_tree():
		return

	boundary_loops = loops
	island_holes.clear()
	island_holes.assign(holes)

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
			elif _is_lava() and Global.current_theme_colors.has("errorExtra"):
				var c = Global.current_theme_colors["errorExtra"]
				if is_paper:
					c = _get_paper_lava_color(c)
				current_color = c
			elif Global.current_theme_colors.has("bg"):
				current_color = Global.current_theme_colors["bg"]

	var use_vector_mesh = is_paper or (not is_pix)
	var active_mat = material
	if active_mat == null and is_paper:
		active_mat = MAT_PAPER_LAVA if _is_lava() else MAT_PAPER_WALLS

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

	_set_pixel_visual_visible(not use_vector_mesh)
	mesh_generated.emit()
