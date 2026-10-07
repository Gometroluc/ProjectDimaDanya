class_name Selection
extends Control

var offset: Vector2 = Vector2(-34.0, 0.0)
var anim_duration: float = 0.15
var click_punch_x: float = 4.0
var click_duration: float = 0.1

var tween: Tween
var click_tween: Tween
var current_target: Control = null

@onready var polygon: Polygon2D = $Polygon
@onready var shadow_generator: UIShadowGenerator = %UIShadowGenerator

func _ready() -> void:
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	
	shadow_generator.generate_shadow(self, polygon)

func _on_focus_changed(node: Control) -> void:
	if current_target:
		if current_target.action_triggered.is_connected(click):
			current_target.action_triggered.disconnect(click)

	if not node is UIButton:
		current_target = null
		return

	current_target = node
	
	if current_target is UIButton:
		current_target.action_triggered.connect(click)

	move_to(current_target)

func move_to(target: Control) -> void:
	var target_poly = target.polygon
	var target_pos = target_poly.global_position + offset

	if tween and tween.is_running():
		tween.kill()

	tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "global_position", target_pos, anim_duration)
	
func click() -> void:
	if not current_target:
		return
		
	var target_poly = current_target.polygon
	var base_pos = target_poly.global_position + offset
	
	var punched_pos = base_pos + Vector2(click_punch_x, 0)

	if click_tween and click_tween.is_running():
		click_tween.kill()

	click_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	
	click_tween.tween_property(self, "global_position", punched_pos, click_duration)
	click_tween.tween_property(self, "global_position", base_pos, click_duration * 1.2)
