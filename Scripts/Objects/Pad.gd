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

@export_group("Length")
## Which local axis the pad is stretched along.
@export var length_axis: LengthAxis = LengthAxis.X:
	set(val):
		length_axis = val
		if is_node_ready() and _base_captured:
			# Reset to the pad's original size along the new axis
			pad_length = _get_extent(_base_poly, _axis_index())
		else:
			_apply_length()
## Total length of the pad in pixels along the chosen axis. Changes the visual and the collision.
@export_range(0.0, 500.0, 0.5, "or_greater", "suffix:px") var pad_length: float = 0.0:
	set(val):
		pad_length = maxf(val, 0.0)
		_apply_length()
## If true, the arrow is stretched along with the pad. If false it keeps its original size and stays centered.
@export var stretch_arrow: bool = false:
	set(val):
		stretch_arrow = val
		_apply_length()
## Tick this in the editor if you changed the pad's polygon or collision by hand and want the new
## shape to become the "original" that pad_length stretches from.
@export var recapture_base: bool = false:
	set(val):
		if val and is_node_ready() and Engine.is_editor_hint():
			_recapture_base()
		recapture_base = false

# Original (unstretched) geometry, saved with the scene so stretching is always
# calculated from the original shape and never compounds.
@export_storage var _base_poly: PackedVector2Array = PackedVector2Array()
@export_storage var _base_arrow: PackedVector2Array = PackedVector2Array()
@export_storage var _base_shapes: Dictionary = {}
@export_storage var _base_captured: bool = false

# Runtime-only: the polygon that actually gets stretched (differs from _base_poly
# for jump pads, whose shape is randomized when the level starts).
var _runtime_poly: PackedVector2Array = PackedVector2Array()

@onready var poly = $PadCanvas/Visuals/Polygon
@onready var shadow_generator: Node = $ShadowGenerator
@onready var arrow: Polygon2D = get_node_or_null("PadCanvas/Visuals/ArrowPolygon")

func _ready():
	_capture_base()

	if not Engine.is_editor_hint():
		spin_dir = 1.0 if randf() > 0.5 else -1.0
		if is_in_group("jump_pad"):
			_randomize_jump_pad_shape()
			if is_instance_valid(poly):
				_runtime_poly = poly.polygon
		_apply_length()
		if poly:
			poly.visible = true
			shadow_generator.set_poly(poly)
		if arrow:
			arrow.visible = true
			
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

# ---------------------------------------------------------------------------
# Length handling
# ---------------------------------------------------------------------------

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
		# Show the pad's real current length in the inspector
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

	# Visual
	var source_poly: PackedVector2Array = _runtime_poly if not _runtime_poly.is_empty() else _base_poly
	poly.polygon = _stretch_points(source_poly, factor, ax, center)

	if is_instance_valid(arrow) and not _base_arrow.is_empty():
		if stretch_arrow:
			arrow.polygon = _stretch_points(_base_arrow, factor, ax, center)
		else:
			arrow.polygon = _base_arrow

	# Collision (scaled along the same axis so any shape type works)
	for child in get_children():
		if child is CollisionShape2D and _base_shapes.has(str(child.name)):
			var b: Dictionary = _base_shapes[str(child.name)]
			var sc: Vector2 = b["scale"]
			var pos: Vector2 = b["position"]
			sc[ax] = sc[ax] * factor
			pos[ax] = center + (pos[ax] - center) * factor
			child.scale = sc
			child.position = pos

	queue_redraw()

# ---------------------------------------------------------------------------

func _randomize_jump_pad_shape() -> void:
	if not is_instance_valid(poly):
		return
	var shape_variant = randi() % 10
	var pts = PackedVector2Array()
	match shape_variant:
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
	else:
		if spin_speed != 0.0 and is_instance_valid(poly):
			poly.rotation += spin_speed * spin_dir * delta

func _draw():
	if not Engine.is_editor_hint(): return
	
	if has_node("PadCanvas/Visuals/Polygon"):
		var p = $PadCanvas/Visuals/Polygon
		draw_colored_polygon(p.polygon, p.color)
	
	if has_node("PadCanvas/Visuals/ArrowPolygon"):
		var a = $PadCanvas/Visuals/ArrowPolygon
		draw_colored_polygon(a.polygon, a.color)

func _on_theme_color_changed(key: String, color: Color) -> void:
	if key == color_key and is_instance_valid(poly):
		poly.color = color
	
	if key == arrow_color_key and is_instance_valid(arrow):
		arrow.color = color
