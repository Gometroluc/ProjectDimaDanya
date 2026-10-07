class_name UIButton
extends Button

signal action_triggered

var shift_offset: Vector2 = Vector2(6, 0)
var anim_duration: float = 0.15

var shadow: Polygon2D = null

@onready var polygon: Polygon2D = $Polygon
@onready var shadow_generator: UIShadowGenerator = %UIShadowGenerator

var tween: Tween

func _ready() -> void:
	polygon.position = size * 0.5
	
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)
	mouse_entered.connect(_on_mouse_entered)
	button_down.connect(_on_button_down)
	
	shadow_generator.generate_shadow(self, polygon)

func _on_mouse_entered() -> void:
	grab_focus()

func _on_focus_entered() -> void:
	animate_state(shift_offset)

func _on_focus_exited() -> void:
	animate_state(Vector2.ZERO)

func _on_button_down() -> void:
	action_triggered.emit()

func animate_state(target_offset):
	if tween and tween.is_running():
		tween.kill()
		
	tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "offset_transform_position", target_offset, anim_duration)
