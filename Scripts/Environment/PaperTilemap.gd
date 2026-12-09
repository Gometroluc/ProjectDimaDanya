class_name PaperTilemap
extends TileMapLayer

signal mesh_generated

@export var color_key: String = ""
@export var simplification_epsilon: float = 1.2
@export var generate_shadows: bool = true

const CHUNK_PIXEL_SIZE: int = 512

var island_holes: Array[PackedVector2Array] = []
var boundary_loops: Array[PackedVector2Array] = []

var _chunk_sprites: Array[Sprite2D] = []
var _chunk_anim_textures: Array[Array] = []
var _anim_durations: PackedFloat32Array = PackedFloat32Array()
var _anim_frame: int = 0
var _anim_timer: float = 0.0
var _max_anim_frames: int = 1


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	if _is_lava() and z_index == 0:
		z_index = -5

	var cells: Array[Vector2i] = get_used_cells()
	if not cells.is_empty() and tile_set != null:
		_bake_chunked_sprites(cells)
		_bake_merged_collision(cells)

	enabled = false
	set_process(_max_anim_frames > 1 and not _chunk_sprites.is_empty())
	mesh_generated.emit()


func _process(delta: float) -> void:
	_anim_timer += delta
	var dur: float = _anim_durations[_anim_frame]
	if dur > 0.0 and _anim_timer >= dur:
		_anim_timer = fmod(_anim_timer, dur)
		_anim_frame = (_anim_frame + 1) % _max_anim_frames
		for i in range(_chunk_sprites.size()):
			_chunk_sprites[i].texture = _chunk_anim_textures[i][_anim_frame]


func _is_lava() -> bool:
	return name.begins_with("Lava") or is_in_group("lava")


func get_island_holes() -> Array[PackedVector2Array]:
	return island_holes


func get_boundary_loops() -> Array[PackedVector2Array]:
	return boundary_loops


func _bake_chunked_sprites(cells: Array[Vector2i]) -> void:
	var tile_sz: Vector2i = tile_set.tile_size
	if tile_sz.x <= 0 or tile_sz.y <= 0:
		return

	var is_1px: bool = (tile_sz == Vector2i(1, 1))
	var chunk_tiles_x: int = maxi(1, CHUNK_PIXEL_SIZE / tile_sz.x)
	var chunk_tiles_y: int = maxi(1, CHUNK_PIXEL_SIZE / tile_sz.y)

	var source_images: Dictionary = {}
	var variant_lookup: Dictionary = {}
	var variant_colors: Array[PackedColorArray] = []
	var variant_images: Array[Array] = []

	var chunks: Dictionary = {}
	_max_anim_frames = 1
	_anim_durations = PackedFloat32Array([0.0])

	for cell in cells:
		var sid: int = get_cell_source_id(cell)
		if sid == -1:
			continue
		var coords: Vector2i = get_cell_atlas_coords(cell)
		var alt: int = get_cell_alternative_tile(cell)
		var vkey := Vector4i(sid, coords.x, coords.y, alt)

		var vid: int = variant_lookup.get(vkey, -1)
		if vid == -1:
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

			var src_img: Image = source_images[sid]
			var fcount: int = maxi(1, atlas.get_tile_animation_frames_count(coords))
			if fcount > _max_anim_frames:
				_max_anim_frames = fcount
				_anim_durations.resize(fcount)
				for f in range(fcount):
					_anim_durations[f] = atlas.get_tile_animation_frame_duration(coords, f)

			var tdata: TileData = atlas.get_tile_data(coords, alt)
			var mod_col: Color = tdata.modulate if tdata else Color.WHITE

			if is_1px:
				var cols := PackedColorArray()
				cols.resize(fcount)
				for f in range(fcount):
					var region: Rect2i = atlas.get_tile_animation_frame_texture_region(coords, f) if fcount > 1 else atlas.get_tile_texture_region(coords)
					var px: Color = src_img.get_pixelv(region.position)
					if mod_col != Color.WHITE:
						px *= mod_col
					cols[f] = px
				vid = variant_colors.size()
				variant_colors.append(cols)
			else:
				var flip_h: bool = tdata.flip_h if tdata else false
				var flip_v: bool = tdata.flip_v if tdata else false
				var transpose: bool = tdata.transpose if tdata else false
				var imgs: Array[Image] = []
				for f in range(fcount):
					var region: Rect2i = atlas.get_tile_animation_frame_texture_region(coords, f) if fcount > 1 else atlas.get_tile_texture_region(coords)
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
					imgs.append(tile_img)
				vid = variant_images.size()
				variant_images.append(imgs)

			variant_lookup[vkey] = vid

		var cx: int = floori(float(cell.x) / float(chunk_tiles_x))
		var cy: int = floori(float(cell.y) / float(chunk_tiles_y))
		var ckey := Vector2i(cx, cy)
		var chunk: Dictionary
		if not chunks.has(ckey):
			chunk = {
				"min": cell,
				"max": cell,
				"xs": PackedInt32Array(),
				"ys": PackedInt32Array(),
				"vids": PackedInt32Array(),
			}
			chunks[ckey] = chunk
		else:
			chunk = chunks[ckey]
			if cell.x < chunk["min"].x: chunk["min"].x = cell.x
			if cell.y < chunk["min"].y: chunk["min"].y = cell.y
			if cell.x > chunk["max"].x: chunk["max"].x = cell.x
			if cell.y > chunk["max"].y: chunk["max"].y = cell.y

		chunk["xs"].append(cell.x)
		chunk["ys"].append(cell.y)
		chunk["vids"].append(vid)

	var half_tile := Vector2(tile_sz) * 0.5
	for chunk in chunks.values():
		var c_min: Vector2i = chunk["min"]
		var c_max: Vector2i = chunk["max"]
		var img_w: int = (c_max.x - c_min.x + 1) * tile_sz.x
		var img_h: int = (c_max.y - c_min.y + 1) * tile_sz.y
		var xs: PackedInt32Array = chunk["xs"]
		var ys: PackedInt32Array = chunk["ys"]
		var vids: PackedInt32Array = chunk["vids"]
		var count: int = xs.size()

		var textures: Array[ImageTexture] = []
		textures.resize(_max_anim_frames)

		for f in range(_max_anim_frames):
			var out_img := Image.create(img_w, img_h, false, Image.FORMAT_RGBA8)
			if is_1px:
				for i in range(count):
					var cols: PackedColorArray = variant_colors[vids[i]]
					out_img.set_pixel(xs[i] - c_min.x, ys[i] - c_min.y, cols[f % cols.size()])
			else:
				for i in range(count):
					var imgs: Array = variant_images[vids[i]]
					var t_img: Image = imgs[f % imgs.size()]
					var dst := Vector2i((xs[i] - c_min.x) * tile_sz.x, (ys[i] - c_min.y) * tile_sz.y)
					out_img.blit_rect(t_img, Rect2i(Vector2i.ZERO, tile_sz), dst)
			textures[f] = ImageTexture.create_from_image(out_img)

		var spr := Sprite2D.new()
		spr.centered = false
		spr.position = map_to_local(c_min) - half_tile
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.texture = textures[0]
		if material != null:
			spr.material = material
		add_child(spr)

		_chunk_sprites.append(spr)
		_chunk_anim_textures.append(textures)


func _bake_merged_collision(cells: Array[Vector2i]) -> void:
	var used_rect: Rect2i = get_used_rect()
	if used_rect.size.x <= 0 or used_rect.size.y <= 0:
		return

	var has_physics_layer: bool = tile_set.get_physics_layers_count() > 0
	var gw: int = used_rect.size.x + 2
	var gh: int = used_rect.size.y + 2
	var grid := PackedByteArray()
	grid.resize(gw * gh)

	var ox: int = used_rect.position.x - 1
	var oy: int = used_rect.position.y - 1
	var has_any_solid: bool = false

	for cell in cells:
		if has_physics_layer:
			var tdata: TileData = get_cell_tile_data(cell)
			if tdata != null and tdata.get_collision_polygons_count(0) > 0:
				grid[(cell.y - oy) * gw + (cell.x - ox)] = 1
				has_any_solid = true
		else:
			grid[(cell.y - oy) * gw + (cell.x - ox)] = 1
			has_any_solid = true

	if not has_any_solid:
		return

	var edge_dirs := PackedByteArray()
	edge_dirs.resize((gw + 1) * (gh + 1))
	var stride: int = gw + 1

	for y in range(1, gh - 1):
		var row_off: int = y * gw
		for x in range(1, gw - 1):
			if grid[row_off + x] == 0:
				continue
			if grid[row_off - gw + x] == 0:
				edge_dirs[y * stride + x] |= 1
			if grid[row_off + x + 1] == 0:
				edge_dirs[y * stride + x + 1] |= 2
			if grid[row_off + gw + x] == 0:
				edge_dirs[(y + 1) * stride + x + 1] |= 4
			if grid[row_off + x - 1] == 0:
				edge_dirs[(y + 1) * stride + x] |= 8

	var tile_sz := Vector2(tile_set.tile_size)
	var base_offset: Vector2 = map_to_local(used_rect.position) - tile_sz * 0.5
	var loops: Array[PackedVector2Array] = []

	for sy in range(1, gh):
		for sx in range(1, gw):
			var start_idx: int = sy * stride + sx
			while edge_dirs[start_idx] != 0:
				var poly := PackedVector2Array()
				var cx: int = sx
				var cy: int = sy
				var prev_dir: int = 0

				while true:
					var idx: int = cy * stride + cx
					var mask: int = edge_dirs[idx]
					if mask == 0:
						break

					var dir: int
					if (mask & 1) != 0: dir = 1
					elif (mask & 2) != 0: dir = 2
					elif (mask & 4) != 0: dir = 4
					else: dir = 8

					edge_dirs[idx] &= ~dir

					if dir != prev_dir:
						poly.append(base_offset + Vector2(cx - 1, cy - 1) * tile_sz)
						prev_dir = dir

					if dir == 1: cx += 1
					elif dir == 2: cy += 1
					elif dir == 4: cx -= 1
					else: cy -= 1

					if cx == sx and cy == sy:
						break

				if poly.size() >= 3:
					loops.append(poly)

	boundary_loops = loops
	var outers: Array[PackedVector2Array] = []
	var holes: Array[PackedVector2Array] = []
	for l in loops:
		if Geometry2D.is_polygon_clockwise(l):
			holes.append(l)
		else:
			outers.append(l)
	island_holes = holes

	if not has_physics_layer:
		return

	var solids: Array[PackedVector2Array] = []
	if holes.is_empty():
		solids = outers
	else:
		for outer in outers:
			var pieces: Array[PackedVector2Array] = [outer]
			for h in holes:
				if not Geometry2D.is_point_in_polygon(h[0], outer):
					continue
				var next_pieces: Array[PackedVector2Array] = []
				for p in pieces:
					for d in Geometry2D.clip_polygons(p, h):
						if d.size() >= 3 and not Geometry2D.is_polygon_clockwise(d):
							next_pieces.append(d)
				pieces = next_pieces
			solids.append_array(pieces)

	if solids.is_empty():
		return

	var body := StaticBody2D.new()
	body.collision_layer = tile_set.get_physics_layer_collision_layer(0)
	body.collision_mask = tile_set.get_physics_layer_collision_mask(0)
	var phys_mat := tile_set.get_physics_layer_physics_material(0)
	if phys_mat != null:
		body.physics_material_override = phys_mat
	add_child(body)

	for solid in solids:
		var col := CollisionPolygon2D.new()
		col.polygon = solid
		body.add_child(col)
