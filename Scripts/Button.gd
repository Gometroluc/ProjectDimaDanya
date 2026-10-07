extends Control

@onready var buttons: VBoxContainer = $MarginContainer/VBoxContainer/Buttons
@onready var selection: Control = $Selection

var initial_positions: Dictionary = {}
var selection_tween: Tween
var button_tween: Tween

func _ready() -> void:
	button_tween = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	
	pivot_offset = size / 2.0
	
	for button in buttons.get_children():
		button.mouse_entered.connect(_on_mouse_entered.bind(button))
		button.mouse_exited.connect(_on_mouse_exited.bind(button))
		button.button_down.connect(_on_button_down.bind(button))
		button.button_up.connect(_on_button_up.bind(button))
		button.focus_entered.connect(_on_focus_entered.bind(button))
		button.focus_exited.connect(_on_focus_exited.bind(button))
		button.get_child(0).position = button.size * 0.5
		initial_positions[button] = button.position

func _on_mouse_entered(button) -> void:
	button.grab_focus()

func _on_mouse_exited(button) -> void:
	button.release_focus()

func _on_button_down(button) -> void:
	pass

func _on_button_up(button) -> void:
	pass
	
func _on_focus_entered(button) -> void:
	set_selected(button)

func _on_focus_exited(button) -> void:
	set_selected(button, false)

func animate_selection(pos):
	if selection_tween and selection_tween.is_running():
		selection_tween.kill()
	selection_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	selection_tween.tween_property(selection, "global_position", pos, 0.2)

func animate_button(button, pos):
	button_tween.tween_property(button, "position", pos, 0.2)

func set_selected(button: Button, selected: bool = true):
	var target_button_pos = initial_positions[button]
	
	if selected:
		target_button_pos -= button.size * 0.5
	
	animate_button(button, target_button_pos)
	
	if selected:
		var target_selection_pos = target_button_pos - Vector2(6,0)
		animate_selection(target_selection_pos)
	
