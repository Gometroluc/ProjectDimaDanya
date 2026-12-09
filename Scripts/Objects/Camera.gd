extends Camera2D

var shake_decay: float = 15.0
var shake_strength: float = 0.0

func _ready() -> void:
	add_to_group("camera")
	set_process(false)

func _process(delta: float) -> void:
	if shake_strength > 0.0:
		shake_strength = move_toward(shake_strength, 0.0, shake_decay * delta)
		var raw_offset = Vector2(
			randf_range(-shake_strength, shake_strength),
			randf_range(-shake_strength, shake_strength)
		)
		offset = raw_offset.round()
	else:
		offset = Vector2.ZERO
		set_process(false)

func shake(strengh = 2.0, decay = 20.0) -> void:
	shake_strength = strengh
	shake_decay = decay
	set_process(true)
