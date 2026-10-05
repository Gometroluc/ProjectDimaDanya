extends Node2D

@export var spin_speed: float = 3.0
@export var jump_distance: float = 50.0
@export var jump_duration: float = 0.2

@export var shadow_offset: Vector2 = Vector2(3, 3)
@onready var shadows: Node2D = $Shadows

var current_spin_dir: float = 1.0

func _ready() -> void:
	if shadows:
		shadows.top_level = true

func _process(delta: float) -> void:
	rotation += abs(spin_speed) * current_spin_dir * delta
	if shadows:
		shadows.global_position = global_position + shadow_offset
		shadows.global_rotation = global_rotation
		shadows.global_scale = global_scale

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			var direction = Vector2.RIGHT.rotated(rotation)
			var target_position = position + direction * jump_distance
			
			if has_node("DashSound"):
				$DashSound.pitch_scale = randf_range(0.8, 1.2)
				$DashSound.play()
			
			var tween = create_tween()
			tween.set_trans(Tween.TRANS_QUAD)
			tween.set_ease(Tween.EASE_OUT)
			tween.tween_property(self, "position", target_position, jump_duration)
		elif event.keycode == KEY_LEFT:
			current_spin_dir = -1.0
		elif event.keycode == KEY_RIGHT:
			current_spin_dir = 1.0
