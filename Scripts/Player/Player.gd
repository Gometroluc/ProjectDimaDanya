extends CharacterBody2D

@export var spin_speed: float = 3.0
@export var jump_distance: float = 50.0
@export var jump_duration: float = 0.2
@export var friction: float = 0.05

@onready var visuals: Node2D = $Visuals
@onready var shadows: Node2D = $Visuals/Shadows
@onready var dash_sound: AudioStreamPlayer = $DashSound

var shadows_offset: Vector2 = Vector2(3,3)

var spin_dir: float = 1.0
var direction: Vector2 = Vector2.ZERO

func _process(delta: float) -> void:
	shadows.update_shadows(shadows_offset, delta)
	
	move_and_slide()

func apply_friction():
	velocity = velocity.lerp(Vector2.ZERO, friction)
