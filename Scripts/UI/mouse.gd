extends CanvasLayer

@onready var poly = $CursorPolygon

func _ready() -> void:
	layer = 1024
	process_mode = Node.PROCESS_MODE_ALWAYS
	if poly:
		poly.z_index = 4096
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	if get_tree().get_nodes_in_group("custom_cursor").size() > 1:
		queue_free()
		return
	add_to_group("custom_cursor")
	
	var window = get_tree().root
	if window.has_signal("mouse_entered"):
		window.mouse_entered.connect(_on_mouse_entered)
		window.mouse_exited.connect(_on_mouse_exited)
		
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if global_node.has_signal("style_changed"):
			global_node.style_changed.connect(_update_cursor_style)
		if "current_style" in global_node:
			_update_cursor_style(global_node.current_style)

func _update_cursor_style(style: String) -> void:
	if is_instance_valid(poly):
		if style == "paper":
			poly.material = preload("res://Assets/Textures/Paper/mat_paper_portal.tres")
		else:
			poly.material = null
			var global_node = get_node_or_null("/root/Global")
			if is_instance_valid(global_node) and "current_mouse_color" in global_node:
				poly.color = global_node.current_mouse_color

func _on_mouse_entered() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	if is_instance_valid(poly):
		poly.visible = true

func _on_mouse_exited() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if is_instance_valid(poly):
		poly.visible = false

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and is_instance_valid(poly):
		poly.position = poly.get_viewport().get_mouse_position()

func _process(_delta: float) -> void:
	if is_instance_valid(poly) and poly.visible:
		if Input.mouse_mode != Input.MOUSE_MODE_HIDDEN:
			Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
		var mouse_pos = poly.get_viewport().get_mouse_position()
		if mouse_pos != Vector2.ZERO:
			poly.position = mouse_pos

func set_cursor_color(color: Color) -> void:
	if is_instance_valid(poly):
		poly.color = color
