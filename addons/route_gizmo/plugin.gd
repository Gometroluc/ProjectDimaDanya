@tool
extends EditorPlugin

var active_gizmo: Node2D = null

func _handles(object: Object) -> bool:
	return object is Node2D and object.has_method("add_point")

func _edit(object: Object) -> void:
	if active_gizmo:
		active_gizmo.is_selected_in_editor = false
		active_gizmo.queue_redraw()

	active_gizmo = object as Node2D
	if active_gizmo:
		active_gizmo.is_selected_in_editor = true
		active_gizmo.queue_redraw()

func _forward_canvas_gui_input(event: InputEvent) -> bool:
	if not active_gizmo or not active_gizmo.visible:
		return false

	var viewport_transform = active_gizmo.get_viewport().get_global_canvas_transform()
	var world_mouse_pos = viewport_transform.affine_inverse() * event.position

	if event is InputEventMouseMotion:
		active_gizmo.update_hover(world_mouse_pos)
		return false

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			active_gizmo.add_point(world_mouse_pos)
			return true

		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if active_gizmo.remove_point_near(world_mouse_pos):
				return true

	return false
