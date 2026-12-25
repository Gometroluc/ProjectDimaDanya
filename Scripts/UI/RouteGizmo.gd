@tool
extends Node2D

const LINE_ALPHA: float = 0.5
const DOT_ALPHA: float = 1.0

const PLAYER_WIDTH: float = 9.0
const MAX_CHAIN_HOPS: int = 16
const DOT_RADIUS: float = 5.8
const LINE_WIDTH: float = 1.0

const LINE_COLOR: Color = Color("66d9ef")
const JUMP_PAD_COLOR: Color = Color("a6e22e")
const BOUNCE_PAD_COLOR: Color = Color("fd971f")
const TELEPORTER_COLOR: Color = Color("ae81ff")
const PORTAL_COLOR: Color = Color("50fa7b")
const PORTAL_KEY_COLOR: Color = Color("f1fa8c")
const LAVA_BLOCK_COLOR: Color = Color("ff5555")

const SCALED_DOT_RADIUS: float = 4.524
const TRAJECTORY_LINE_WIDTH: float = 9.0
const UI_STROKE_WIDTH: float = 0.78
const FONT_SIZE: int = 5
const HALF_PLAYER_WIDTH: float = 4.5
const LABEL_OFFSET: Vector2 = Vector2(4.68, -4.68)

@export var show_in_game: bool = false
@export var dash_radius: float = 40.16
@export var jump_pad_distance: float = 79.0
@export var bounce_pad_distance: float = 42.5
@export var teleporter_exit_jump: float = 42.8
@export var points: Array[Vector2] = []
@export var special_indices: Array[int] = []
@export var special_types: Array[String] = []

var hover_pos: Vector2 = Vector2.ZERO
var hovered_point_idx: int = -1
var is_selected_in_editor: bool = false
var invalid_flash_timer: float = 0.0
var _last_player_local_pos: Variant = null
var _last_safe_angle: float = 0.0
var _has_last_safe_angle: bool = false
var _line_layer: Node2D = null
var _frame_cache: Dictionary = {}

func _invalidate_cache() -> void:
	_frame_cache.clear()

func _get_scene_cache() -> Dictionary:
	if not _frame_cache.is_empty():
		return _frame_cache
	var root = get_tree().edited_scene_root if Engine.is_editor_hint() else get_tree().current_scene
	var player_node = _find_player_node_uncached(root) if root else null
	var pad_entries: Array[Dictionary] = []
	var lava_layers: Array[TileMapLayer] = []
	var laser_areas: Array[Area2D] = []
	var key_areas: Array[Area2D] = []
	var portal_areas: Array[Area2D] = []

	if root:
		_collect_pad_colliders(root, "", null, player_node, pad_entries)
		_collect_lava_layers_recursive(root, lava_layers)
		var l2_lasers: Array[Area2D] = []
		var fb_lasers: Array[Area2D] = []
		_collect_laser_areas_recursive(root, false, l2_lasers, fb_lasers)
		laser_areas = l2_lasers if not l2_lasers.is_empty() else fb_lasers
		_collect_areas_by_role(root, false, "portal_key", key_areas)
		_collect_areas_by_role(root, false, "portal", portal_areas)

	_frame_cache = {
		"root": root,
		"player": player_node,
		"pads": pad_entries,
		"lava": lava_layers,
		"lasers": laser_areas,
		"keys": key_areas,
		"portals": portal_areas,
	}
	return _frame_cache

func _pad_vanishes_on_use(pad_node: Node, pad_type: String) -> bool:
	if pad_node == null or not is_instance_valid(pad_node):
		return false
	if pad_type != "JumpPad" and pad_type != "BouncePad":
		return false
	var val = pad_node.get("vanish_on_use")
	return val is bool and val

func _is_pad_consumed(pad_node: Node, pad_type: String, used_pads: Dictionary) -> bool:
	if pad_node == null or not is_instance_valid(pad_node):
		return false
	if not used_pads.has(pad_node.get_instance_id()):
		return false
	if pad_type == "Teleporter":
		return true
	return _pad_vanishes_on_use(pad_node, pad_type)

func _find_pad_owner_near_local(local_pt: Vector2, filter_type: String = "") -> Node:
	var entries: Array[Dictionary] = _get_scene_cache()["pads"]
	if entries.is_empty():
		return null
	var world_pt = to_global(local_pt)
	var best_node: Node = null
	var best_dist: float = 24.0 + HALF_PLAYER_WIDTH
	for entry in entries:
		if filter_type != "" and entry["type"] != filter_type:
			continue
		if entry["pad_node"] != null:
			var col: Node = entry["node"]
			if col is Node2D:
				var d = (col as Node2D).global_position.distance_to(world_pt)
				if d <= best_dist:
					best_dist = d
					best_node = entry["pad_node"]
	return best_node

func _collect_used_pad_keys() -> Dictionary:
	var used: Dictionary = {}
	for idx in range(special_indices.size()):
		var pt_idx = special_indices[idx]
		var s_type = special_types[idx]
		if pt_idx < 0 or pt_idx >= points.size():
			continue
		if s_type == "TeleporterIn" or s_type == "TeleporterOut":
			var tp_node = _find_pad_owner_near_local(points[pt_idx], "Teleporter")
			if tp_node:
				used[tp_node.get_instance_id()] = true
		elif s_type == "JumpPad" or s_type == "BouncePad":
			var pad_node = _find_pad_owner_near_local(points[pt_idx], s_type)
			if pad_node and _pad_vanishes_on_use(pad_node, s_type):
				used[pad_node.get_instance_id()] = true
	return used

func _sync_visibility() -> void:
	if Engine.is_editor_hint():
		visible = true
	else:
		visible = show_in_game
	if _line_layer:
		_line_layer.visible = visible

func _ensure_line_layer() -> void:
	if _line_layer and is_instance_valid(_line_layer):
		_line_layer.z_index = -4
		return
	var existing = get_node_or_null("_LineLayer")
	if existing is Node2D:
		_line_layer = existing
	else:
		_line_layer = Node2D.new()
		_line_layer.name = "_LineLayer"
		add_child(_line_layer)
	_line_layer.z_index = -4
	if not _line_layer.draw.is_connected(_draw_lines):
		_line_layer.draw.connect(_draw_lines)

func _request_redraw_all() -> void:
	_invalidate_cache()
	queue_redraw()
	if _line_layer and is_instance_valid(_line_layer):
		_line_layer.queue_redraw()

func _ready() -> void:
	_ensure_line_layer()
	_sync_visibility()
	if Engine.is_editor_hint():
		z_index = 100
		var player = _find_player_node()
		if player:
			_last_player_local_pos = to_local(player.global_position)
	_request_redraw_all()

func _process(delta: float) -> void:
	if not Engine.is_editor_hint():
		return

	if invalid_flash_timer > 0.0:
		invalid_flash_timer = maxf(0.0, invalid_flash_timer - delta)
		_request_redraw_all()

	var player = _find_player_node()
	if not player:
		_last_player_local_pos = null
		return

	var current_player_local = to_local(player.global_position)
	if _last_player_local_pos == null:
		_last_player_local_pos = current_player_local
		return

	var move_delta: Vector2 = current_player_local - _last_player_local_pos
	if not move_delta.is_zero_approx():
		if points.size() > 0:
			for i in range(points.size()):
				points[i] += move_delta
		_last_player_local_pos = current_player_local
		_request_redraw_all()

func _get_type_color(s_type: String) -> Color:
	match s_type:
		"JumpPad": return JUMP_PAD_COLOR
		"BouncePad": return BOUNCE_PAD_COLOR
		"TeleporterIn", "TeleporterOut": return TELEPORTER_COLOR
		"Portal": return PORTAL_COLOR
		"PortalKey": return PORTAL_KEY_COLOR
		_: return LINE_COLOR

func _draw_rounded_line_on(canvas: CanvasItem, a: Vector2, b: Vector2, col: Color, width: float, antialiased: bool = false) -> void:
	canvas.draw_line(a, b, col, width, antialiased)
	if width > 1.0:
		var r = width * 0.5
		canvas.draw_circle(a, r, col)
		canvas.draw_circle(b, r, col)

func _route_ended_at_portal() -> bool:
	return special_types.has("Portal")

func _draw_lines() -> void:
	if _line_layer == null:
		return
	var in_editor = Engine.is_editor_hint()
	if not in_editor and not show_in_game:
		return

	for i in range(1, points.size()):
		var prev_s_idx = special_indices.find(i - 1)
		var prev_type = special_types[prev_s_idx] if prev_s_idx != -1 else ""
		var seg_color = Color(_get_type_color(prev_type), LINE_ALPHA)
		if prev_type == "TeleporterIn":
			_line_layer.draw_dashed_line(points[i - 1], points[i], seg_color, TRAJECTORY_LINE_WIDTH, 2.73, false)
		else:
			_draw_rounded_line_on(_line_layer, points[i - 1], points[i], seg_color, TRAJECTORY_LINE_WIDTH, false)

	if not in_editor or not is_selected_in_editor or _route_ended_at_portal():
		return

	if points.size() > 0:
		var last_pt = points[-1]
		var step = _compute_safe_dash_step(last_pt, hover_pos)
		var raw_snapped = _get_raw_snapped_pos(last_pt, hover_pos)

		if not step["valid"]:
			var aim_dir = last_pt.direction_to(hover_pos)
			if aim_dir == Vector2.ZERO:
				aim_dir = Vector2.RIGHT
			var direct_eval = _evaluate_angle(last_pt, aim_dir.angle(), _collect_used_pad_keys())
			var fail_nodes: Array = direct_eval.get("nodes", [])
			if fail_nodes.size() >= 2:
				_draw_chain_lines(last_pt, fail_nodes, true)
				return

			_draw_rounded_line_on(_line_layer, last_pt, raw_snapped, Color(LAVA_BLOCK_COLOR, 0.8 * LINE_ALPHA), TRAJECTORY_LINE_WIDTH, false)
			return

		var chain_nodes: Array = step.get("nodes", [])
		if chain_nodes.size() >= 2:
			_draw_chain_lines(last_pt, chain_nodes, false)
		else:
			var end_local: Vector2 = step["end_pos"]
			_draw_rounded_line_on(_line_layer, last_pt, end_local, Color(LINE_COLOR, 0.8 * LINE_ALPHA), TRAJECTORY_LINE_WIDTH, false)

func _draw_chain_lines(origin: Vector2, nodes: Array, is_invalid: bool) -> void:
	var prev_pt: Vector2 = origin
	for n_entry in nodes:
		var pt: Vector2 = n_entry["pos"]
		var kind: String = n_entry.get("kind", "")
		var col: Color = Color(LAVA_BLOCK_COLOR, 0.85 * LINE_ALPHA) if is_invalid else Color(_get_type_color(kind), 0.85 * LINE_ALPHA)
		if kind == "TeleporterOut":
			_line_layer.draw_dashed_line(prev_pt, pt, col, TRAJECTORY_LINE_WIDTH, 2.73, false)
		else:
			_draw_rounded_line_on(_line_layer, prev_pt, pt, col, TRAJECTORY_LINE_WIDTH, false)
		prev_pt = pt

func _draw() -> void:
	var in_editor = Engine.is_editor_hint()
	if not in_editor and not show_in_game:
		return

	var font = ThemeDB.fallback_font

	for i in range(points.size()):
		var pt = points[i]
		var is_last = (i == points.size() - 1)
		var is_hovered = (i == hovered_point_idx)
		var s_idx = special_indices.find(i)
		var s_type = special_types[s_idx] if s_idx != -1 else ""

		if in_editor and is_last and is_selected_in_editor and s_type != "Portal":
			var ring_col = Color(LAVA_BLOCK_COLOR, 0.65 * LINE_ALPHA) if invalid_flash_timer > 0.0 else Color(LINE_COLOR, 0.35 * LINE_ALPHA)
			draw_circle(pt, dash_radius, ring_col, false, UI_STROKE_WIDTH)

		var base_pt_col = _get_type_color(s_type)
		draw_circle(pt, SCALED_DOT_RADIUS, Color(base_pt_col, DOT_ALPHA))
		if s_type != "":
			draw_circle(pt, SCALED_DOT_RADIUS + 1.17, Color(base_pt_col, 0.45 * DOT_ALPHA), false, UI_STROKE_WIDTH)

		if in_editor and is_hovered and is_selected_in_editor:
			draw_circle(pt, SCALED_DOT_RADIUS + 1.716, Color(1.0, 1.0, 1.0, DOT_ALPHA), false, UI_STROKE_WIDTH)

	if not in_editor:
		return

	if is_selected_in_editor:
		if _route_ended_at_portal():
			return

		if points.size() == 0:
			var player_node = _find_player_node()
			var start_local = to_local(player_node.global_position) if player_node else hover_pos
			draw_circle(start_local, SCALED_DOT_RADIUS, Color(LINE_COLOR, DOT_ALPHA))
			draw_circle(start_local, dash_radius, Color(LINE_COLOR, 0.3 * LINE_ALPHA), false, UI_STROKE_WIDTH)
			if player_node:
				draw_string(font, start_local + LABEL_OFFSET, "Click to start", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(LINE_COLOR, DOT_ALPHA))
		else:
			var last_pt = points[-1]
			var step = _compute_safe_dash_step(last_pt, hover_pos)
			var raw_snapped = _get_raw_snapped_pos(last_pt, hover_pos)

			if not step["valid"]:
				var aim_dir = last_pt.direction_to(hover_pos)
				if aim_dir == Vector2.ZERO:
					aim_dir = Vector2.RIGHT
				var direct_eval = _evaluate_angle(last_pt, aim_dir.angle(), _collect_used_pad_keys())
				var fail_nodes: Array = direct_eval.get("nodes", [])
				if fail_nodes.size() >= 2:
					_draw_chain_preview(fail_nodes, font, true)
					return

				draw_circle(raw_snapped, SCALED_DOT_RADIUS, Color(LAVA_BLOCK_COLOR, DOT_ALPHA))
				draw_string(font, raw_snapped + LABEL_OFFSET, "No safe landing", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(LAVA_BLOCK_COLOR, DOT_ALPHA))
				return

			var chain_nodes: Array = step.get("nodes", [])
			if chain_nodes.size() >= 2:
				_draw_chain_preview(chain_nodes, font, false)
			else:
				var end_local: Vector2 = step["end_pos"]
				draw_circle(end_local, SCALED_DOT_RADIUS, Color(LINE_COLOR, DOT_ALPHA))

func _draw_chain_preview(
	nodes: Array,
	font: Font,
	is_invalid: bool
) -> void:
	var prev_pt: Vector2 = Vector2.ZERO
	var summary_parts: PackedStringArray = PackedStringArray()
	var ended_at_portal: bool = false

	for n_entry in nodes:
		var pt: Vector2 = n_entry["pos"]
		var kind: String = n_entry.get("kind", "")

		var dot_col = Color(LAVA_BLOCK_COLOR, DOT_ALPHA) if is_invalid else Color(_get_type_color(kind), DOT_ALPHA)
		draw_circle(pt, SCALED_DOT_RADIUS, dot_col)

		if kind == "BouncePad":
			summary_parts.append("Bounce")
		elif kind == "JumpPad":
			summary_parts.append("Jump")
		elif kind == "TeleporterIn":
			summary_parts.append("TP")
		elif kind == "PortalKey":
			summary_parts.append("Key")
		elif kind == "Portal":
			summary_parts.append("Portal")
			ended_at_portal = true

		prev_pt = pt

	var chain_label = " -> ".join(summary_parts) if summary_parts.size() > 0 else "Chain"
	if is_invalid:
		chain_label += " -> Hazard landing!"
	elif teleporter_exit_jump > 0.0 and chain_label.ends_with("TP"):
		chain_label += " +%.0fpx" % teleporter_exit_jump

	var text_col = Color(LAVA_BLOCK_COLOR, DOT_ALPHA) if is_invalid else (Color(PORTAL_COLOR, DOT_ALPHA) if ended_at_portal else Color(TELEPORTER_COLOR, DOT_ALPHA))
	draw_string(font, prev_pt + LABEL_OFFSET, chain_label, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, text_col)

func _get_raw_snapped_pos(origin: Vector2, target: Vector2) -> Vector2:
	var dir = origin.direction_to(target)
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	return origin + dir * dash_radius

func _collect_claimed_key_ids() -> Dictionary:
	var claimed: Dictionary = {}
	var key_areas = _get_portal_key_areas()
	if key_areas.is_empty():
		return claimed

	for idx in range(special_indices.size()):
		var pt_idx = special_indices[idx]
		var s_type = special_types[idx]
		if s_type == "PortalKey" and pt_idx >= 0 and pt_idx < points.size():
			var world_pt = to_global(points[pt_idx])
			var best_area: Area2D = null
			var best_dist: float = 28.0 + PLAYER_WIDTH
			for area in key_areas:
				var d = area.global_position.distance_to(world_pt)
				if d <= best_dist:
					best_dist = d
					best_area = area
			if best_area != null:
				claimed[best_area.get_instance_id()] = true
	return claimed

func _is_unsafe_point(local_pt: Vector2, move_dir: Vector2 = Vector2.RIGHT) -> bool:
	return _point_in_lava(local_pt) or _point_in_laser(local_pt, move_dir)

func _width_offsets_for_dir(dir: Vector2) -> Array[Vector2]:
	var norm_dir = dir.normalized() if not dir.is_zero_approx() else Vector2.RIGHT
	var perp = Vector2(-norm_dir.y, norm_dir.x)
	var offsets: Array[Vector2] = [Vector2.ZERO]
	if HALF_PLAYER_WIDTH > 0.0:
		var steps = maxi(1, ceili(HALF_PLAYER_WIDTH / 1.0))
		for s in range(1, steps + 1):
			var dist = HALF_PLAYER_WIDTH * (float(s) / float(steps))
			offsets.append(perp * dist)
			offsets.append(-perp * dist)
	return offsets

func _get_portal_key_areas() -> Array[Area2D]:
	return _get_scene_cache()["keys"]

func _get_portal_areas() -> Array[Area2D]:
	return _get_scene_cache()["portals"]

func _is_portal_key_node(node: Node) -> bool:
	return node.is_in_group("portal_key") or node.name == "Portal_Key" or node.name.begins_with("Portal_Key")

func _is_portal_node(node: Node) -> bool:
	if _is_portal_key_node(node):
		return false
	return node.is_in_group("portal") or node.name == "Portal" or node.name.begins_with("Portal")

func _collect_areas_by_role(node: Node, under_matching_root: bool, role: String, out_areas: Array[Area2D]) -> void:
	var matches_here = _is_portal_key_node(node) if role == "portal_key" else _is_portal_node(node)
	var active_under = under_matching_root or matches_here

	if active_under and node is Area2D:
		out_areas.append(node as Area2D)

	for child in node.get_children():
		_collect_areas_by_role(child, active_under, role, out_areas)

func _find_area_at_point(local_pt: Vector2, areas: Array[Area2D]) -> Variant:
	if areas.is_empty():
		return null

	var world_pt = to_global(local_pt)
	var sample_pts: Array[Vector2] = [
		world_pt,
		world_pt + Vector2(HALF_PLAYER_WIDTH, 0.0),
		world_pt - Vector2(HALF_PLAYER_WIDTH, 0.0),
		world_pt + Vector2(0.0, HALF_PLAYER_WIDTH),
		world_pt - Vector2(0.0, HALF_PLAYER_WIDTH)
	]

	for area in areas:
		for child in area.get_children():
			var is_shape = child is CollisionShape2D and not child.disabled and child.shape
			var is_poly = child is CollisionPolygon2D and not child.disabled and child.polygon.size() >= 3
			if not (is_shape or is_poly):
				continue

			var inv_c: Transform2D = child.global_transform.affine_inverse()
			for s_world in sample_pts:
				if _point_in_collider(child, inv_c * s_world):
					return {
						"pos": local_pt,
						"area": area
					}
	return null

func _check_open_portal_before_lava(
	seg_from: Vector2,
	seg_to: Vector2,
	landing_pt: Vector2,
	portal_areas: Array[Area2D],
	all_keys_done: bool
) -> Variant:
	if not all_keys_done or portal_areas.is_empty():
		return null

	var seg_hit = _find_first_area_hit(seg_from, seg_to, portal_areas)
	if seg_hit != null:
		return seg_hit["pos"]

	var land_hit = _find_area_at_point(landing_pt, portal_areas)
	if land_hit != null:
		return land_hit["pos"]

	return null

func _find_first_area_hit(local_from: Vector2, local_to: Vector2, areas: Array[Area2D], exclude_ids: Dictionary = {}) -> Variant:
	if areas.is_empty():
		return null

	var global_from = to_global(local_from)
	var global_to = to_global(local_to)
	var seg_vec = global_to - global_from
	if seg_vec.is_zero_approx():
		return null

	var offsets: Array[Vector2] = [Vector2.ZERO]
	if HALF_PLAYER_WIDTH > 0.0:
		var perp = Vector2(-seg_vec.normalized().y, seg_vec.normalized().x)
		offsets.append(perp * HALF_PLAYER_WIDTH)
		offsets.append(-perp * HALF_PLAYER_WIDTH)

	var best_t: float = 2.0
	var best_area: Area2D = null

	for area in areas:
		if exclude_ids.has(area.get_instance_id()):
			continue
		for child in area.get_children():
			var is_shape = child is CollisionShape2D and not child.disabled and child.shape
			var is_poly = child is CollisionPolygon2D and not child.disabled and child.polygon.size() >= 3
			if not (is_shape or is_poly):
				continue

			var inv_c: Transform2D = child.global_transform.affine_inverse()
			for off in offsets:
				var p0: Vector2 = inv_c * (global_from + off)
				var p1: Vector2 = inv_c * (global_to + off)
				var t_hit: float = 2.0
				if is_shape:
					if child.shape is RectangleShape2D:
						var ext: Vector2 = child.shape.size * 0.5
						var rect_poly := PackedVector2Array([
							Vector2(-ext.x, -ext.y), Vector2(ext.x, -ext.y),
							Vector2(ext.x, ext.y), Vector2(-ext.x, ext.y)
						])
						t_hit = _segment_vs_polygon_info(p0, p1, rect_poly)["t"]
					elif child.shape is CircleShape2D:
						t_hit = _segment_vs_circle_info(p0, p1, child.shape.radius)["t"]
					elif child.shape is ConvexPolygonShape2D:
						t_hit = _segment_vs_polygon_info(p0, p1, child.shape.points)["t"]
					elif child.shape is CapsuleShape2D:
						var cap_poly := _build_capsule_polygon(child.shape.radius, child.shape.height)
						t_hit = _segment_vs_polygon_info(p0, p1, cap_poly)["t"]
				else:
					t_hit = _segment_vs_polygon_info(p0, p1, child.polygon)["t"]

				if t_hit >= 0.0 and t_hit <= 1.0 and t_hit < best_t:
					best_t = t_hit
					best_area = area

				if _point_in_collider(child, p0) and 0.0 < best_t:
					best_t = 0.0
					best_area = area
				elif _point_in_collider(child, p1) and 1.0 < best_t:
					best_t = 1.0
					best_area = area

	if best_t <= 1.0 and best_area != null:
		var exact_world = global_from + seg_vec * best_t
		return {
			"pos": to_local(exact_world),
			"area": best_area,
			"t": best_t
		}
	return null

func _collect_keys_along_segment(local_from: Vector2, local_to: Vector2, key_areas: Array[Area2D], collected_keys: Dictionary, out_events: Array) -> void:
	if key_areas.is_empty():
		return

	while true:
		var hit = _find_first_area_hit(local_from, local_to, key_areas, collected_keys)
		if hit == null:
			break
		var area_obj: Area2D = hit["area"]
		var aid = area_obj.get_instance_id()
		collected_keys[aid] = true
		out_events.append({
			"pos": hit["pos"],
			"kind": "PortalKey",
			"special": "PortalKey"
		})

func _resolve_pad_chain(origin: Vector2, initial_end: Vector2, initial_dir: Vector2, used_pads: Dictionary) -> Dictionary:
	var cur_pos: Vector2 = origin
	var cur_target: Vector2 = initial_end
	var cur_dir: Vector2 = initial_dir.normalized()
	var can_collide_mid_flight: bool = true
	var chain_nodes: Array = []
	var session_used_pads: Dictionary = used_pads.duplicate()
	var key_areas = _get_portal_key_areas()
	var collected_keys: Dictionary = _collect_claimed_key_ids()
	var portal_areas = _get_portal_areas()
	var total_keys: int = key_areas.size()

	for _hop in range(MAX_CHAIN_HOPS):
		var seg_start: Vector2 = cur_pos
		var seg_end: Vector2 = cur_target
		var pad_hit: Variant = null

		if can_collide_mid_flight:
			if _segment_hits_laser(seg_start, seg_end):
				chain_nodes.append({"pos": seg_end, "kind": "End", "special": ""})
				return {
					"valid": false,
					"invalid_reason": "laser",
					"end_pos": seg_end,
					"nodes": chain_nodes
				}
			pad_hit = _find_first_pad_hit(seg_start, seg_end, session_used_pads)
			if pad_hit != null:
				seg_end = pad_hit["pos"]
		else:
			if _is_unsafe_point(seg_end, cur_dir):
				var open_portal_pt = _check_open_portal_before_lava(
					seg_start,
					seg_end,
					seg_end,
					portal_areas,
					(total_keys == 0) or (collected_keys.size() >= total_keys)
				)
				if open_portal_pt != null:
					chain_nodes.append({"pos": open_portal_pt, "kind": "Portal", "special": "Portal"})
					return {
						"valid": true,
						"end_pos": open_portal_pt,
						"nodes": chain_nodes,
						"ended_at_portal": true
					}
				chain_nodes.append({"pos": seg_end, "kind": "End", "special": ""})
				return {
					"valid": false,
					"invalid_reason": "lava",
					"end_pos": seg_end,
					"nodes": chain_nodes
				}

		var key_events: Array = []
		_collect_keys_along_segment(seg_start, seg_end, key_areas, collected_keys, key_events)
		for ke in key_events:
			chain_nodes.append(ke)

		var all_keys_done: bool = (total_keys == 0) or (collected_keys.size() >= total_keys)

		var portal_hit = _find_first_area_hit(seg_start, seg_end, portal_areas)
		if portal_hit == null and not can_collide_mid_flight:
			portal_hit = _find_area_at_point(cur_target, portal_areas)
		if portal_hit != null:
			if all_keys_done:
				var portal_pt: Vector2 = portal_hit["pos"]
				chain_nodes.append({"pos": portal_pt, "kind": "Portal", "special": "Portal"})
				return {
					"valid": true,
					"end_pos": portal_pt,
					"nodes": chain_nodes,
					"ended_at_portal": true
				}

		if not can_collide_mid_flight and pad_hit == null:
			pad_hit = _find_pad_at_point(cur_target, session_used_pads)

		if pad_hit == null:
			if _is_unsafe_point(cur_target, cur_dir):
				var open_portal_pt = _check_open_portal_before_lava(seg_start, seg_end, cur_target, portal_areas, all_keys_done)
				if open_portal_pt != null:
					chain_nodes.append({"pos": open_portal_pt, "kind": "Portal", "special": "Portal"})
					return {
						"valid": true,
						"end_pos": open_portal_pt,
						"nodes": chain_nodes,
						"ended_at_portal": true
					}
				chain_nodes.append({"pos": cur_target, "kind": "End", "special": ""})
				return {
					"valid": false,
					"invalid_reason": "lava",
					"end_pos": cur_target,
					"nodes": chain_nodes
				}
			chain_nodes.append({"pos": cur_target, "kind": "End", "special": ""})
			return {
				"valid": true,
				"end_pos": cur_target,
				"nodes": chain_nodes
			}

		var hit_local: Vector2 = pad_hit["pos"]
		var hit_normal: Vector2 = pad_hit["normal"]
		var pad_type: String = pad_hit["type"]
		var pad_node: Node = pad_hit["pad_node"]

		if pad_type == "Teleporter":
			if pad_node:
				session_used_pads[pad_node.get_instance_id()] = true

			if not (pad_node and pad_node.has_method("get_positions_and_dir")):
				chain_nodes.append({"pos": hit_local, "kind": "TeleporterIn", "special": "TeleporterIn"})
				return {
					"valid": false,
					"invalid_reason": "missing_target",
					"end_pos": hit_local,
					"nodes": chain_nodes
				}

			var tp_data: Array = pad_node.get_positions_and_dir()
			if tp_data.size() < 3:
				chain_nodes.append({"pos": hit_local, "kind": "TeleporterIn", "special": "TeleporterIn"})
				return {
					"valid": false,
					"invalid_reason": "missing_target",
					"end_pos": hit_local,
					"nodes": chain_nodes
				}

			var target_global: Vector2 = tp_data[1]
			var tp_dir: Vector2 = (tp_data[2] as Vector2).normalized()
			if tp_dir.is_zero_approx():
				tp_dir = cur_dir
			var tp_out_local: Vector2 = to_local(target_global)
			var exit_pos: Vector2 = tp_out_local + tp_dir * teleporter_exit_jump

			chain_nodes.append({"pos": hit_local, "kind": "TeleporterIn", "special": "TeleporterIn"})
			chain_nodes.append({"pos": tp_out_local, "kind": "TeleporterOut", "special": "TeleporterOut"})

			cur_pos = tp_out_local
			cur_target = exit_pos
			cur_dir = tp_dir
			can_collide_mid_flight = false

		elif pad_type == "BouncePad":
			if pad_node and _pad_vanishes_on_use(pad_node, pad_type):
				session_used_pads[pad_node.get_instance_id()] = true
			var reflect_dir = cur_dir.bounce(hit_normal).normalized()
			if reflect_dir.is_zero_approx():
				reflect_dir = -cur_dir
			var bounce_end = hit_local + reflect_dir * bounce_pad_distance

			chain_nodes.append({"pos": hit_local, "kind": "BouncePad", "special": "BouncePad"})

			cur_pos = hit_local
			cur_target = bounce_end
			cur_dir = reflect_dir
			can_collide_mid_flight = true

		elif pad_type == "JumpPad":
			if pad_node and _pad_vanishes_on_use(pad_node, pad_type):
				session_used_pads[pad_node.get_instance_id()] = true
			var jump_end = hit_local + cur_dir * jump_pad_distance

			chain_nodes.append({"pos": hit_local, "kind": "JumpPad", "special": "JumpPad"})

			cur_pos = hit_local
			cur_target = jump_end
			can_collide_mid_flight = false

		else:
			if _is_unsafe_point(cur_target, cur_dir):
				var open_portal_pt = _check_open_portal_before_lava(seg_start, seg_end, cur_target, portal_areas, all_keys_done)
				if open_portal_pt != null:
					chain_nodes.append({"pos": open_portal_pt, "kind": "Portal", "special": "Portal"})
					return {
						"valid": true,
						"end_pos": open_portal_pt,
						"nodes": chain_nodes,
						"ended_at_portal": true
					}
				chain_nodes.append({"pos": cur_target, "kind": "End", "special": ""})
				return {
					"valid": false,
					"invalid_reason": "lava",
					"end_pos": cur_target,
					"nodes": chain_nodes
				}
			chain_nodes.append({"pos": cur_target, "kind": "End", "special": ""})
			return {
				"valid": true,
				"end_pos": cur_target,
				"nodes": chain_nodes
			}

	var final_keys_done: bool = (total_keys == 0) or (collected_keys.size() >= total_keys)
	if _is_unsafe_point(cur_target, cur_dir):
		var open_portal_pt = _check_open_portal_before_lava(cur_pos, cur_target, cur_target, portal_areas, final_keys_done)
		if open_portal_pt != null:
			chain_nodes.append({"pos": open_portal_pt, "kind": "Portal", "special": "Portal"})
			return {"valid": true, "end_pos": open_portal_pt, "nodes": chain_nodes, "ended_at_portal": true}
		chain_nodes.append({"pos": cur_target, "kind": "End", "special": ""})
		return {"valid": false, "invalid_reason": "lava", "end_pos": cur_target, "nodes": chain_nodes}
	chain_nodes.append({"pos": cur_target, "kind": "End", "special": ""})
	return {"valid": true, "end_pos": cur_target, "nodes": chain_nodes}

func _segment_hits_laser(local_from: Vector2, local_to: Vector2) -> bool:
	var areas = _get_laser_areas()
	if areas.is_empty():
		return false

	var global_from = to_global(local_from)
	var global_to = to_global(local_to)
	var seg_vec = global_to - global_from
	if seg_vec.is_zero_approx():
		return _point_in_laser(local_to, Vector2.RIGHT)

	var offsets = _width_offsets_for_dir(seg_vec)
	var seg_len = seg_vec.length()
	var time_samples: Array[float] = [0.0, 0.25, 0.5, 0.75, 1.0]
	if seg_len > 2.0:
		var extra_steps = mini(16, ceili(seg_len / 2.0))
		for k in range(1, extra_steps):
			time_samples.append(float(k) / float(extra_steps))

	for area in areas:
		for child in area.get_children():
			if child is CollisionShape2D and not child.disabled and child.shape:
				var inv_c: Transform2D = child.global_transform.affine_inverse()
				for off in offsets:
					var p0: Vector2 = inv_c * (global_from + off)
					var p1: Vector2 = inv_c * (global_to + off)
					if _segment_hits_shape(p0, p1, child.shape):
						return true
					for t_val in time_samples:
						if _point_in_shape(p0.lerp(p1, t_val), child.shape):
							return true
			elif child is CollisionPolygon2D and not child.disabled and child.polygon.size() >= 3:
				var inv_c: Transform2D = child.global_transform.affine_inverse()
				for off in offsets:
					var p0: Vector2 = inv_c * (global_from + off)
					var p1: Vector2 = inv_c * (global_to + off)
					if _segment_vs_polygon_info(p0, p1, child.polygon)["t"] <= 1.0:
						return true
					for t_val in time_samples:
						if Geometry2D.is_point_in_polygon(p0.lerp(p1, t_val), child.polygon):
							return true
	return false

func _segment_hits_shape(p0: Vector2, p1: Vector2, shape: Shape2D) -> bool:
	if shape is RectangleShape2D:
		var ext: Vector2 = shape.size * 0.5
		var rect_poly := PackedVector2Array([
			Vector2(-ext.x, -ext.y), Vector2(ext.x, -ext.y),
			Vector2(ext.x, ext.y), Vector2(-ext.x, ext.y)
		])
		return _segment_vs_polygon_info(p0, p1, rect_poly)["t"] <= 1.0
	elif shape is CircleShape2D:
		return _segment_vs_circle_info(p0, p1, shape.radius)["t"] <= 1.0
	elif shape is ConvexPolygonShape2D:
		return _segment_vs_polygon_info(p0, p1, shape.points)["t"] <= 1.0
	elif shape is CapsuleShape2D:
		var cap_poly := _build_capsule_polygon(shape.radius, shape.height)
		return _segment_vs_polygon_info(p0, p1, cap_poly)["t"] <= 1.0
	return false

func _point_in_shape(local_pt: Vector2, shape: Shape2D) -> bool:
	if shape is RectangleShape2D:
		var ext: Vector2 = shape.size * 0.5
		return absf(local_pt.x) <= ext.x and absf(local_pt.y) <= ext.y
	elif shape is CircleShape2D:
		return local_pt.length() <= shape.radius
	elif shape is ConvexPolygonShape2D:
		return Geometry2D.is_point_in_polygon(local_pt, shape.points)
	elif shape is CapsuleShape2D:
		var cap_poly := _build_capsule_polygon(shape.radius, shape.height)
		return Geometry2D.is_point_in_polygon(local_pt, cap_poly)
	return false

func _find_pad_at_point(local_pt: Vector2, used_pads: Dictionary = {}) -> Variant:
	var entries: Array[Dictionary] = _get_scene_cache()["pads"]
	if entries.is_empty():
		return null

	var world_pt = to_global(local_pt)
	var sample_pts: Array[Vector2] = [
		world_pt,
		world_pt + Vector2(HALF_PLAYER_WIDTH, 0.0),
		world_pt - Vector2(HALF_PLAYER_WIDTH, 0.0),
		world_pt + Vector2(0.0, HALF_PLAYER_WIDTH),
		world_pt - Vector2(0.0, HALF_PLAYER_WIDTH)
	]

	for entry in entries:
		var col: Node = entry["node"]
		var p_type: String = entry["type"]
		var p_owner: Node = entry["pad_node"]
		if col.disabled:
			continue

		if _is_pad_consumed(p_owner, p_type, used_pads):
			continue

		var inv_xform: Transform2D = col.global_transform.affine_inverse()
		for s_world in sample_pts:
			var lp: Vector2 = inv_xform * s_world
			if _point_in_collider(col, lp):
				var local_n = (local_pt - to_local(col.global_transform.origin)).normalized()
				if local_n.is_zero_approx():
					local_n = Vector2.UP
				return {
					"pos": local_pt,
					"normal": local_n,
					"type": p_type,
					"pad_node": p_owner
				}
	return null

func _point_in_collider(col: Node, local_pt: Vector2) -> bool:
	if col is CollisionShape2D and col.shape:
		return _point_in_shape(local_pt, col.shape)
	elif col is CollisionPolygon2D and col.polygon.size() >= 3:
		return Geometry2D.is_point_in_polygon(local_pt, col.polygon)
	return false

func _evaluate_angle(origin: Vector2, angle: float, used_pads: Dictionary = {}) -> Dictionary:
	var dir = Vector2.from_angle(angle)
	var snapped_pos = origin + dir * dash_radius
	var resolved = _resolve_pad_chain(origin, snapped_pos, dir, used_pads)
	resolved["angle"] = angle
	return resolved

func _compute_safe_dash_step(origin: Vector2, target: Vector2) -> Dictionary:
	_get_scene_cache()
	var dir = origin.direction_to(target)
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var base_angle = dir.angle()
	var used_pads = _collect_used_pad_keys()

	var direct = _evaluate_angle(origin, base_angle, used_pads)
	if direct["valid"]:
		direct["nudged"] = false
		_last_safe_angle = base_angle
		_has_last_safe_angle = true
		return direct

	var best_result: Dictionary = {"valid": false}
	var best_diff: float = INF

	for step in range(1, 181):
		var offset = deg_to_rad(float(step))
		for sign_dir in [1.0, -1.0]:
			var safe_ang = base_angle + offset * sign_dir
			var candidate = _evaluate_angle(origin, safe_ang, used_pads)
			if candidate["valid"]:
				var unsafe_ang = base_angle + deg_to_rad(float(step - 1)) * sign_dir
				var lo = unsafe_ang
				var hi = safe_ang
				var refined = candidate
				for _b in range(7):
					var mid = (lo + hi) * 0.5
					var mid_eval = _evaluate_angle(origin, mid, used_pads)
					if mid_eval["valid"]:
						hi = mid
						refined = mid_eval
					else:
						lo = mid

				var diff = absf(angle_difference(base_angle, refined["angle"]))
				if _has_last_safe_angle and absf(angle_difference(_last_safe_angle, refined["angle"])) < 0.05:
					diff -= 0.02

				if diff < best_diff:
					best_diff = diff
					best_result = refined

		if best_result["valid"]:
			break

	if best_result["valid"]:
		best_result["nudged"] = true
		_last_safe_angle = best_result["angle"]
		_has_last_safe_angle = true
		return best_result

	return {"valid": false, "nodes": direct.get("nodes", [])}

func add_point(world_pos: Vector2) -> bool:
	if _route_ended_at_portal():
		return false

	var local_pos = to_local(world_pos)
	_has_last_safe_angle = false

	if points.size() == 0:
		var player_node = _find_player_node()
		if player_node:
			var p_local = to_local(player_node.global_position)
			_last_player_local_pos = p_local
			points.append(p_local)
		else:
			points.append(local_pos)
	else:
		var last_pt = points[-1]
		var step = _compute_safe_dash_step(last_pt, local_pos)

		if not step["valid"]:
			invalid_flash_timer = 0.25
			_request_redraw_all()
			return false

		var chain_nodes: Array = step.get("nodes", [])
		if chain_nodes.size() > 0:
			for n_entry in chain_nodes:
				var pt: Vector2 = n_entry["pos"]
				var sp: String = n_entry.get("special", "")
				points.append(pt)
				if sp != "":
					special_indices.append(points.size() - 1)
					special_types.append(sp)
				if sp == "Portal":
					break
		else:
			points.append(step["end_pos"])

	_update_hovered_index()
	_request_redraw_all()
	return true

func remove_point_near(world_pos: Vector2) -> bool:
	var local_pos = to_local(world_pos)
	var hit_radius = SCALED_DOT_RADIUS + 3.9
	_has_last_safe_angle = false
	for i in range(points.size() - 1, -1, -1):
		if points[i].distance_to(local_pos) <= hit_radius:
			_truncate_from_index(i)
			_update_hovered_index()
			_request_redraw_all()
			return true
	return false

func _truncate_from_index(from_idx: int) -> void:
	if from_idx < 0 or from_idx >= points.size():
		return

	points.resize(from_idx)

	var new_indices: Array[int] = []
	var new_types: Array[String] = []
	for j in range(special_indices.size()):
		var old_idx = special_indices[j]
		if old_idx < from_idx:
			new_indices.append(old_idx)
			new_types.append(special_types[j])
	special_indices = new_indices
	special_types = new_types

func update_hover(world_pos: Vector2) -> void:
	hover_pos = to_local(world_pos)
	_update_hovered_index()
	_request_redraw_all()

func _update_hovered_index() -> void:
	hovered_point_idx = -1
	var hit_radius = SCALED_DOT_RADIUS + 3.9
	for i in range(points.size() - 1, -1, -1):
		if points[i].distance_to(hover_pos) <= hit_radius:
			hovered_point_idx = i
			break

func _get_lava_layers() -> Array[TileMapLayer]:
	return _get_scene_cache()["lava"]

func _collect_lava_layers_recursive(node: Node, out_list: Array[TileMapLayer]) -> void:
	if node.is_in_group("teleporter") or node.name.begins_with("Teleporter"):
		return

	if node is TileMapLayer:
		if node.is_in_group("lava") or node.is_in_group("enemy") or node.name.begins_with("Lava"):
			out_list.append(node)

	for child in node.get_children():
		_collect_lava_layers_recursive(child, out_list)

func _point_in_lava(local_pt: Vector2) -> bool:
	var lava_layers = _get_lava_layers()
	if lava_layers.is_empty():
		return false
	var world_pt = to_global(local_pt)
	for lava in lava_layers:
		var map_pos := lava.local_to_map(lava.to_local(world_pt))
		if lava.get_cell_source_id(map_pos) != -1:
			return true
	return false

func _get_laser_areas() -> Array[Area2D]:
	return _get_scene_cache()["lasers"]

func _collect_laser_areas_recursive(
	node: Node,
	under_laser_node: bool,
	layer2_areas: Array[Area2D],
	fallback_areas: Array[Area2D]
) -> void:
	var is_laser_root = under_laser_node or node.is_in_group("laser") or node.name == "Laser" or node.name.begins_with("Laser")

	if is_laser_root and node is Area2D:
		var area := node as Area2D
		fallback_areas.append(area)
		if area.get_collision_layer_value(2):
			layer2_areas.append(area)

	for child in node.get_children():
		_collect_laser_areas_recursive(child, is_laser_root, layer2_areas, fallback_areas)

func _point_in_laser(local_pt: Vector2, move_dir: Vector2 = Vector2.RIGHT) -> bool:
	var areas = _get_laser_areas()
	if areas.is_empty():
		return false

	var world_pt = to_global(local_pt)
	var sample_pts: Array[Vector2] = [world_pt]
	for off in _width_offsets_for_dir(move_dir):
		sample_pts.append(world_pt + off)
	sample_pts.append(world_pt + Vector2(HALF_PLAYER_WIDTH, 0.0))
	sample_pts.append(world_pt - Vector2(HALF_PLAYER_WIDTH, 0.0))
	sample_pts.append(world_pt + Vector2(0.0, HALF_PLAYER_WIDTH))
	sample_pts.append(world_pt - Vector2(0.0, HALF_PLAYER_WIDTH))

	for area in areas:
		for child in area.get_children():
			if child is CollisionShape2D and not child.disabled and child.shape:
				var inv_c: Transform2D = child.global_transform.affine_inverse()
				for s_world in sample_pts:
					if _point_in_shape(inv_c * s_world, child.shape):
						return true
			elif child is CollisionPolygon2D and not child.disabled and child.polygon.size() >= 3:
				var inv_c: Transform2D = child.global_transform.affine_inverse()
				for s_world in sample_pts:
					if Geometry2D.is_point_in_polygon(inv_c * s_world, child.polygon):
						return true
	return false

func _find_player_node() -> Node2D:
	if not _frame_cache.is_empty():
		return _frame_cache.get("player")
	var root = get_tree().edited_scene_root if Engine.is_editor_hint() else get_tree().current_scene
	if not root:
		return null
	return _find_player_node_uncached(root)

func _find_player_node_uncached(root: Node) -> Node2D:
	return _search_player_recursive(root)

func _search_player_recursive(node: Node) -> Node2D:
	if node is Node2D:
		var matches_name = (node.name == "Player")
		var matches_script = (node.get_script() is Script and node.get_script().get_global_name() == &"Player")
		if matches_name or matches_script:
			return node
	for child in node.get_children():
		var found = _search_player_recursive(child)
		if found:
			return found
	return null

func _find_first_pad_hit(local_from: Vector2, local_to: Vector2, used_pads: Dictionary = {}) -> Variant:
	var entries: Array[Dictionary] = _get_scene_cache()["pads"]
	if entries.is_empty():
		return null

	var global_from = to_global(local_from)
	var global_to = to_global(local_to)
	var seg_vec = global_to - global_from
	if seg_vec.is_zero_approx():
		return null

	var dash_dir = seg_vec.normalized()
	var perp_dir = Vector2(-dash_dir.y, dash_dir.x)
	var lateral_offsets: Array[Vector2] = [
		Vector2.ZERO,
		perp_dir * HALF_PLAYER_WIDTH,
		-perp_dir * HALF_PLAYER_WIDTH
	]

	var best_t: float = 2.0
	var best_world_normal: Vector2 = Vector2.UP
	var best_type: String = ""
	var best_pad_node: Node = null

	for entry in entries:
		var col: Node = entry["node"]
		var p_type: String = entry["type"]
		var p_owner: Node = entry["pad_node"]
		if col.disabled:
			continue

		if _is_pad_consumed(p_owner, p_type, used_pads):
			continue

		var inv_xform: Transform2D = col.global_transform.affine_inverse()

		for offset in lateral_offsets:
			var p0: Vector2 = inv_xform * (global_from + offset)
			var p1: Vector2 = inv_xform * (global_to + offset)
			var local_seg = p1 - p0
			if local_seg.is_zero_approx():
				continue

			var hit_info: Dictionary = {"t": 2.0, "normal": Vector2.UP}

			if col is CollisionShape2D and col.shape:
				if col.shape is RectangleShape2D:
					var ext: Vector2 = col.shape.size * 0.5
					var rect_poly := PackedVector2Array([
						Vector2(-ext.x, -ext.y), Vector2(ext.x, -ext.y),
						Vector2(ext.x, ext.y), Vector2(-ext.x, ext.y)
					])
					hit_info = _segment_vs_polygon_info(p0, p1, rect_poly)
				elif col.shape is CircleShape2D:
					hit_info = _segment_vs_circle_info(p0, p1, col.shape.radius)
				elif col.shape is ConvexPolygonShape2D:
					hit_info = _segment_vs_polygon_info(p0, p1, col.shape.points)
				elif col.shape is CapsuleShape2D:
					var cap_poly := _build_capsule_polygon(col.shape.radius, col.shape.height)
					hit_info = _segment_vs_polygon_info(p0, p1, cap_poly)
			elif col is CollisionPolygon2D and col.polygon.size() >= 3:
				hit_info = _segment_vs_polygon_info(p0, p1, col.polygon)

			if hit_info["t"] > 0.001 and hit_info["t"] <= 1.0 and hit_info["t"] < best_t:
				best_t = hit_info["t"]
				best_type = p_type
				best_pad_node = p_owner
				var local_n: Vector2 = hit_info["normal"]
				best_world_normal = (col.global_transform.basis_xform(local_n)).normalized()
				if best_world_normal.dot(seg_vec) > 0.0:
					best_world_normal = -best_world_normal

	if best_t <= 1.0:
		var exact_world_hit = global_from + seg_vec * best_t
		var local_normal = (global_transform.affine_inverse().basis_xform(best_world_normal)).normalized()
		return {
			"pos": to_local(exact_world_hit),
			"normal": local_normal,
			"type": best_type,
			"pad_node": best_pad_node
		}
	return null

func _segment_vs_polygon_info(p0: Vector2, p1: Vector2, poly: PackedVector2Array) -> Dictionary:
	var best_t: float = 2.0
	var best_normal: Vector2 = Vector2.UP
	var seg = p1 - p0
	var seg_len_sq = seg.length_squared()
	var count = poly.size()

	for i in range(count):
		var a = poly[i]
		var b = poly[(i + 1) % count]
		var hit = Geometry2D.segment_intersects_segment(p0, p1, a, b)
		if hit != null:
			var t = (hit - p0).dot(seg) / seg_len_sq
			if t >= 0.0 and t <= 1.0 and t < best_t:
				best_t = t
				var edge = (b - a).normalized()
				var n = Vector2(-edge.y, edge.x)
				if n.dot(seg) > 0.0:
					n = -n
				best_normal = n
	return {"t": best_t, "normal": best_normal}

func _segment_vs_circle_info(p0: Vector2, p1: Vector2, radius: float) -> Dictionary:
	var d = p1 - p0
	var a = d.dot(d)
	var b = 2.0 * p0.dot(d)
	var c = p0.dot(p0) - radius * radius
	var disc = b * b - 4.0 * a * c
	if disc < 0.0 or is_zero_approx(a):
		return {"t": 2.0, "normal": Vector2.UP}

	var sqrt_disc = sqrt(disc)
	var t1 = (-b - sqrt_disc) / (2.0 * a)
	var t2 = (-b + sqrt_disc) / (2.0 * a)
	var t = 2.0
	if t1 >= 0.0 and t1 <= 1.0:
		t = t1
	elif t2 >= 0.0 and t2 <= 1.0:
		t = t2

	if t <= 1.0:
		var hit_pt = p0 + d * t
		var n = hit_pt.normalized()
		if n.dot(d) > 0.0:
			n = -n
		return {"t": t, "normal": n}
	return {"t": 2.0, "normal": Vector2.UP}

func _build_capsule_polygon(radius: float, height: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var half_cyl = maxf(0.0, (height * 0.5) - radius)
	var steps = 12
	for i in range(steps + 1):
		var ang = PI + (PI * float(i) / float(steps))
		pts.append(Vector2(cos(ang) * radius, sin(ang) * radius - half_cyl))
	for i in range(steps + 1):
		var ang = 0.0 + (PI * float(i) / float(steps))
		pts.append(Vector2(cos(ang) * radius, sin(ang) * radius + half_cyl))
	return pts

func _collect_pad_colliders(node: Node, current_type: String, pad_owner: Node, player_node: Node, out_list: Array[Dictionary]) -> void:
	if player_node and node == player_node:
		return

	var pad_type = current_type
	var owner_node = pad_owner
	if pad_type == "":
		if node.is_in_group("teleporter") or node.name.begins_with("Teleporter") or node.has_method("get_positions_and_dir"):
			pad_type = "Teleporter"
			owner_node = node
		elif node.name.begins_with("JumpPad"):
			pad_type = "JumpPad"
			owner_node = node
		elif node.name.begins_with("BouncePad"):
			pad_type = "BouncePad"
			owner_node = node

	if pad_type != "" and (node is CollisionShape2D or node is CollisionPolygon2D):
		out_list.append({"node": node, "type": pad_type, "pad_node": owner_node})

	for child in node.get_children():
		_collect_pad_colliders(child, pad_type, owner_node, player_node, out_list)
