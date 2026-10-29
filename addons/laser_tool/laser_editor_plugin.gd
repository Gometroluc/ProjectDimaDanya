@tool
extends EditorPlugin

var edited_laser: Node2D = null
var drag_point: int = 0
var drag_start_val: Vector2 = Vector2.ZERO

func _handles(object: Object) -> bool:
	if object is Node2D:
		if object.is_in_group("laser"):
			return true
		var scr = object.get_script()
		if scr and scr.resource_path.ends_with("Laser.gd"):
			return true
	return false

func _edit(object: Object) -> void:
	edited_laser = object as Node2D
	drag_point = 0
	update_overlays()

func _make_visible(visible: bool) -> void:
	if not visible:
		edited_laser = null
		drag_point = 0
	update_overlays()

func _forward_canvas_draw_over_viewport(overlay: Control) -> void:
	if not is_instance_valid(edited_laser) or not edited_laser.is_inside_tree():
		return

	var xform = edited_laser.get_viewport_transform() * edited_laser.global_transform

	if "laser_length" in edited_laser and "laser_count" in edited_laser:
		var center_pos = xform * Vector2.ZERO
		var l_len: float = edited_laser.laser_length
		var l_cnt: int = edited_laser.laser_count
		var tip_local = Vector2.RIGHT * l_len
		var tip_screen = xform * tip_local
		var screen_radius = center_pos.distance_to(tip_screen)

		overlay.draw_arc(center_pos, screen_radius, 0.0, TAU, 36, Color(0.95, 0.2, 0.3, 0.35), 1.5)

		for i in range(l_cnt):
			var a = (float(i) / float(l_cnt)) * TAU
			var t_pos = xform * (Vector2.RIGHT.rotated(a) * l_len)
			overlay.draw_line(center_pos, t_pos, Color(0.95, 0.2, 0.3, 0.6), 1.5)

		var handle_col = Color(1.0, 0.85, 0.2, 1.0) if drag_point == 10 else Color(0.95, 0.2, 0.3, 0.95)
		overlay.draw_circle(tip_screen, 6.0, handle_col)
		overlay.draw_arc(tip_screen, 6.0, 0.0, TAU, 20, Color.WHITE, 1.5)

		var font = overlay.get_theme_default_font()
		if font:
			var info = "L: " + str(roundi(l_len)) + " | N: " + str(l_cnt)
			overlay.draw_string(font, tip_screen + Vector2(10, 4), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
		return

	if not ("point_a" in edited_laser and "point_b" in edited_laser):
		return

	var pos_origin = xform * Vector2.ZERO
	var pos_a = xform * edited_laser.point_a
	var pos_b = xform * edited_laser.point_b

	if "sweep_speed" in edited_laser:
		overlay.draw_line(pos_origin, pos_a, Color(0.95, 0.2, 0.3, 0.45), 1.5)
		overlay.draw_line(pos_origin, pos_b, Color(0.95, 0.2, 0.3, 0.45), 1.5)
		overlay.draw_line(pos_a, pos_b, Color(0.95, 0.2, 0.3, 0.25), 1.0)
	else:
		overlay.draw_line(pos_a, pos_b, Color(0.95, 0.2, 0.3, 0.6), 2.0)

	var color_a = Color(1.0, 0.85, 0.2, 1.0) if drag_point == 1 else Color(0.95, 0.2, 0.3, 0.95)
	var color_b = Color(1.0, 0.85, 0.2, 1.0) if drag_point == 2 else Color(0.95, 0.2, 0.3, 0.95)

	overlay.draw_circle(pos_a, 7.0, color_a)
	overlay.draw_arc(pos_a, 7.0, 0.0, TAU, 24, Color.WHITE, 2.0)

	overlay.draw_circle(pos_b, 7.0, color_b)
	overlay.draw_arc(pos_b, 7.0, 0.0, TAU, 24, Color.WHITE, 2.0)

	var font = overlay.get_theme_default_font()
	if font:
		overlay.draw_string(font, pos_a + Vector2(10, 4), "A", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
		overlay.draw_string(font, pos_b + Vector2(10, 4), "B", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

func _forward_canvas_gui_input(event: InputEvent) -> bool:
	if not is_instance_valid(edited_laser) or not edited_laser.is_inside_tree():
		return false

	var xform = edited_laser.get_viewport_transform() * edited_laser.global_transform

	if "laser_length" in edited_laser and "laser_count" in edited_laser:
		var l_len: float = edited_laser.laser_length
		var tip_local = Vector2.RIGHT * l_len
		var tip_screen = xform * tip_local

		if event is InputEventMouseButton:
			var mb = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					if mb.position.distance_to(tip_screen) <= 14.0:
						drag_point = 10
						drag_start_val = Vector2(edited_laser.laser_length, 0)
						update_overlays()
						return true
				else:
					if drag_point == 10:
						var start_l = drag_start_val.x
						var end_l = edited_laser.laser_length
						drag_point = 0
						update_overlays()
						var ur = get_undo_redo()
						if ur:
							ur.create_action("Resize Rotating Laser Length")
							ur.add_do_property(edited_laser, "laser_length", end_l)
							ur.add_undo_property(edited_laser, "laser_length", start_l)
							ur.commit_action()
						return true
		elif event is InputEventMouseMotion:
			if drag_point == 10:
				var inv_xform = (edited_laser.get_viewport_transform() * edited_laser.global_transform).affine_inverse()
				var local_pos = inv_xform * event.position
				var new_len = maxf(roundf(local_pos.length()), 10.0)
				edited_laser.laser_length = new_len
				update_overlays()
				return true
		return false

	if not ("point_a" in edited_laser and "point_b" in edited_laser):
		return false

	var pos_a = xform * edited_laser.point_a
	var pos_b = xform * edited_laser.point_b

	if event is InputEventMouseButton:
		var mb = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var grab_dist = 14.0
				if mb.position.distance_to(pos_a) <= grab_dist:
					drag_point = 1
					drag_start_val = edited_laser.point_a
					update_overlays()
					return true
				elif mb.position.distance_to(pos_b) <= grab_dist:
					drag_point = 2
					drag_start_val = edited_laser.point_b
					update_overlays()
					return true
			else:
				if drag_point != 0:
					var p_num = drag_point
					var start_v = drag_start_val
					var end_v = edited_laser.point_a if p_num == 1 else edited_laser.point_b
					drag_point = 0
					update_overlays()
					var ur = get_undo_redo()
					if ur:
						ur.create_action("Move Laser Point " + ("A" if p_num == 1 else "B"))
						var prop_name = "point_a" if p_num == 1 else "point_b"
						ur.add_do_property(edited_laser, prop_name, end_v)
						ur.add_undo_property(edited_laser, prop_name, start_v)
						ur.commit_action()
					return true
	elif event is InputEventMouseMotion:
		if drag_point != 0:
			var inv_xform = (edited_laser.get_viewport_transform() * edited_laser.global_transform).affine_inverse()
			var local_pos = inv_xform * event.position
			local_pos = local_pos.snapped(Vector2(1.0, 1.0))
			if drag_point == 1:
				edited_laser.point_a = local_pos
			elif drag_point == 2:
				edited_laser.point_b = local_pos
			update_overlays()
			return true

	return false
