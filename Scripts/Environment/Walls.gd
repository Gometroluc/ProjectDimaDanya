extends Control

var camera: Camera2D = null

func _ready() -> void:
	recalculate_size()
	modulate.a = 1.0

func _process(delta: float) -> void:
	recalculate_size()

func recalculate_size():
	camera = get_viewport().get_camera_2d()
	
	var window_size = Vector2(get_window().size)
	var screen_transform = get_viewport().get_screen_transform()
	var scale_factor = screen_transform.get_scale()
	var absolute_visible_size = window_size / scale_factor
	
	if camera:
		absolute_visible_size /= camera.zoom
		var center = camera.get_screen_center_position()
		global_position = center - absolute_visible_size * 0.5
	else:
		global_position = Vector2.ZERO
		
	size = absolute_visible_size
