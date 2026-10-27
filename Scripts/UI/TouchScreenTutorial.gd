extends Control

@onready var left_edges_container: Control = $AreasContainer/LeftArea/EdgesContainer
@onready var right_edges_container: Control = $AreasContainer/RightArea/EdgesContainer
@onready var left_area: Control = $AreasContainer/LeftArea
@onready var right_area: Control = $AreasContainer/RightArea
@onready var left_label_container: HBoxContainer = $AreasContainer/LeftArea/LabelContainer
@onready var right_label_container: HBoxContainer = $AreasContainer/RightArea/LabelContainer
@onready var left_label: Label = $AreasContainer/LeftArea/LabelContainer/VBoxContainer/Label
@onready var right_label: Label = $AreasContainer/RightArea/LabelContainer/VBoxContainer/Label
@onready var rect: Panel = $Rect

var steps: int = 0
var is_animating: bool = false

var tween: Tween = null
var label_tween: Tween = null

func _ready() -> void:
	if not DisplayServer.is_touchscreen_available():
		queue_free()
		return
		
	left_label_container.modulate.a = 0.0
	right_label_container.modulate.a = 0.0
	right_edges_container.scale = Vector2(1.5,1.5)
	left_edges_container.scale = Vector2(1.5,1.5)
	
	await get_tree().process_frame
	
	while Global.is_scene_transitioning == true:
		await get_tree().process_frame
	
	if Global.has_signal("style_changed"):
		Global.style_changed.connect(_on_style_changed)
	if "current_style" in Global:
		_update_style_visuals(Global.current_style)
	
	await get_tree().create_timer(0.05).timeout
	animate(left_area, true)

func _process(_delta: float) -> void:
	if steps == 3:
		Global.tutorial_played = true
		Global.save_tutorial()

func _on_style_changed(new_style: String) -> void:
	_update_style_visuals(new_style)

func _update_style_visuals(style: String) -> void:
	var labels = [left_label, right_label]
	for lbl in labels:
		if not is_instance_valid(lbl):
			continue
		
		if style == "paper":
			lbl.material = preload("res://Assets/Textures/Paper/mat_paper_text.tres")
			lbl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			lbl.add_theme_font_override("font", preload("res://Fonts/FirstTimeWriting.ttf"))
			lbl.add_theme_font_size_override("font_size", 12)
			lbl.remove_theme_color_override("font_shadow_color")
			lbl.remove_theme_constant_override("shadow_offset_x")
			lbl.remove_theme_constant_override("shadow_offset_y")
			lbl.add_theme_constant_override("outline_size", 2)
		else:
			lbl.material = null
			lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			lbl.add_theme_font_override("font", preload("res://Fonts/Desert 6.ttf"))
			lbl.add_theme_font_size_override("font_size", 16)
			lbl.remove_theme_color_override("font_shadow_color")
			lbl.remove_theme_constant_override("shadow_offset_x")
			lbl.remove_theme_constant_override("shadow_offset_y")
			lbl.remove_theme_constant_override("outline_size")
			lbl.remove_theme_color_override("font_outline_color")
			lbl.remove_theme_color_override("font_color")

func animate(area: Control, appear: bool):
	if is_animating: return
	is_animating = true
	steps += 1
	
	var is_left = (area == left_area)
	var edges_container = left_edges_container if is_left else right_edges_container
	var other_edges_container = right_edges_container if is_left else left_edges_container
	var label_container = left_label_container if is_left else right_label_container
	var other_label_container = right_label_container if is_left else left_label_container
	var other_area = right_area if is_left else left_area
	
	if tween and tween.is_valid():
		tween.kill()
		
	var target_alpha = 1.0 if appear else 0.0
	var target_scale = Vector2.ONE if appear else Vector2(1.5, 1.5)
	var duration = 0.25 if appear else 0.15
	
	tween = create_tween()\
		.set_trans(Tween.TRANS_CIRC)\
		.set_ease(Tween.EASE_OUT if appear else Tween.EASE_IN)\
		.set_speed_scale(1.0 / Engine.time_scale)
	
	tween.tween_property(rect, "modulate:a", target_alpha, 0.25)
	tween.parallel().tween_property(rect, "size", other_area.size if appear else Vector2(256, 144), 0.25)
	tween.parallel().tween_property(rect, "global_position", other_area.global_position if appear else Vector2(-256, 0), 0.25)
	
	tween.parallel().tween_property(label_container, "modulate:a", target_alpha, duration)
	tween.parallel().tween_property(edges_container, "scale", target_scale, duration)
	
	tween.set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(other_label_container, "modulate:a", 0.0, 0.15)
	tween.parallel().tween_property(other_edges_container, "scale", Vector2(1.5, 1.5), 0.15)
	
	await tween.finished
	start_blinking()
	is_animating = false

func start_blinking():
	if label_tween and label_tween.is_running():
		label_tween.kill()
		
	label_tween = create_tween()\
	.set_loops(0)\
	.set_speed_scale(1.0 / Engine.time_scale)\
	.set_trans(Tween.TRANS_SINE)\
	.set_ease(Tween.EASE_IN_OUT)
	
	label_tween.tween_property(left_label, "modulate:a", 0.5, 0.5)
	label_tween.parallel().tween_property(right_label, "modulate:a", 0.5, 0.5)
	
	label_tween.tween_property(left_label, "modulate:a", 1.0, 0.5)
	label_tween.parallel().tween_property(right_label, "modulate:a", 1.0, 0.5)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("change_dir"):
		if steps == 1:
			await get_tree().create_timer(0.2).timeout
			animate(right_area, true)
	if event.is_action_pressed("dash"):
		if steps == 2:
			animate(right_area, false)
