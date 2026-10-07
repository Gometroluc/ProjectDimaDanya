extends CanvasLayer

@onready var poly = $CursorPolygon

func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	if get_tree().get_nodes_in_group("custom_cursor").size() > 1:
		queue_free()
		return
	add_to_group("custom_cursor")
	
	var window = get_tree().root
	if window.has_signal("mouse_entered"):
		window.mouse_entered.connect(_on_mouse_entered)
		window.mouse_exited.connect(_on_mouse_exited)

func _on_mouse_entered() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	poly.visible = true

func _on_mouse_exited() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	poly.visible = false

func _process(_delta: float) -> void:
	poly.position = poly.get_viewport().get_mouse_position()

func set_cursor_color(color: Color) -> void:
	if poly:
		poly.color = color
