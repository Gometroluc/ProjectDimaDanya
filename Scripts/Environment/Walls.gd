extends Control

var camera: Camera2D = null
var _last_win_size: Vector2 = Vector2(-1, -1)
var _last_scale_factor: Vector2 = Vector2(-1, -1)
var _last_cam_center: Vector2 = Vector2(INF, INF)
var _last_cam_zoom: Vector2 = Vector2(-1, -1)

func _ready() -> void:
	recalculate_size()
	modulate.a = 1.0

func _process(_delta: float) -> void:
	recalculate_size()

func recalculate_size():
	camera = get_viewport().get_camera_2d()
	var window_size = Vector2(get_window().size)
	var scale_factor = get_viewport().get_screen_transform().get_scale()
	var cam_center = camera.get_screen_center_position() if is_instance_valid(camera) else Vector2.ZERO
	var cam_zoom = camera.zoom if is_instance_valid(camera) else Vector2.ONE
	if window_size == _last_win_size and scale_factor == _last_scale_factor and cam_center == _last_cam_center and cam_zoom == _last_cam_zoom:
		return
	_last_win_size = window_size
	_last_scale_factor = scale_factor
	_last_cam_center = cam_center
	_last_cam_zoom = cam_zoom

	var absolute_visible_size = window_size / scale_factor
	if is_instance_valid(camera):
		absolute_visible_size /= cam_zoom
		global_position = cam_center - absolute_visible_size * 0.5
	else:
		global_position = Vector2.ZERO

	size = absolute_visible_size
