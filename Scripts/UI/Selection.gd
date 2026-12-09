class_name Selection
extends Control

var offset: Vector2 = Vector2(-34.0, 0.0)
var anim_duration: float = 0.15
var click_punch_x: float = 4.0
var click_duration: float = 0.1

var tween: Tween
var click_tween: Tween
var current_target: Control = null
var shadow: Polygon2D = null
var pulse_time: float = 0.0

var is_first: bool = true

var is_touch_screen: bool = false

@onready var polygon: Polygon2D = $Polygon
@onready var shadow_generator = %UIShadowGenerator

func _ready() -> void:
	is_touch_screen = DisplayServer.is_touchscreen_available()
	
	visible = false
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	
	if shadow_generator:
		shadow = shadow_generator.generate_shadow(self, polygon)
		
	var global_node = get_node_or_null("/root/Global")
	if global_node:
		if global_node.has_signal("theme_color_changed"):
			global_node.theme_color_changed.connect(_on_theme_color_changed)
		if "current_theme_colors" in global_node and not global_node.current_theme_colors.is_empty():
			if global_node.current_theme_colors.has("caret") and is_instance_valid(polygon):
				polygon.color = global_node.current_theme_colors["caret"]

func _on_theme_color_changed(color_key: String, color: Color) -> void:
	if color_key == "caret" and is_instance_valid(polygon):
		polygon.color = color

func _on_focus_changed(node: Control) -> void:
	if is_touch_screen:
		return
		
	if current_target:
		if current_target.action_triggered.is_connected(click):
			current_target.action_triggered.disconnect(click)

	if not node is UIButton or node.has_meta("no_selection_caret"):
		current_target = null
		visible = false
		return

	await get_tree().process_frame

	if not visible:
		global_position = get_target_caret_pos(node)
	visible = true
	current_target = node
	current_target.action_triggered.connect(click)
	move_to(current_target)

func get_target_caret_pos(target: Control) -> Vector2:
	return Vector2(target.global_position.x - 5.5, target.global_position.y + target.size.y * 0.5)

func move_to(target: Control) -> void:
	var target_pos = get_target_caret_pos(target)
	
	if is_first:
		global_position = target_pos
		is_first = false
		return

	if tween and tween.is_running():
		tween.kill()

	tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "global_position", target_pos, anim_duration)
	
func _process(delta: float) -> void:
	pulse_time += delta
	var pulse_x = sin(pulse_time * 6.5) * 1.15
	if is_instance_valid(polygon):
		polygon.position.x = pulse_x
	if is_instance_valid(shadow):
		shadow.position = Vector2(pulse_x + 2.0, 2.0)
	if is_instance_valid(current_target):
		if not (tween and tween.is_running()) and not (click_tween and click_tween.is_running()):
			var target_pos = get_target_caret_pos(current_target)
			global_position = global_position.lerp(target_pos, 20.0 * delta)

func click() -> void:
	if not current_target:
		return
		
	var base_pos = get_target_caret_pos(current_target)
	var punched_pos = base_pos + Vector2(click_punch_x, 0)

	if click_tween and click_tween.is_running():
		click_tween.kill()

	click_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	
	click_tween.tween_property(self, "global_position", punched_pos, click_duration)
	click_tween.tween_property(self, "global_position", base_pos, click_duration * 1.2)
