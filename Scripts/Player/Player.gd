extends CharacterBody2D

@onready var visuals: Node2D = $Visuals
@onready var shadows: Node2D = $Visuals/Shadows
@onready var collider: CollisionShape2D = $Collider
@onready var hitbox: Area2D = $Hitbox
@onready var dash_sound: AudioStreamPlayer = $DashSound
@onready var direction_triangle: Polygon2D = $Visuals/DirectionTriangle
@onready var direction_triangle_shadow: Polygon2D = $Visuals/Shadows/DirectionTriangleShadow

var shadows_offset: Vector2 = Vector2(3,3)
var friction: float = 4.0
var spin_dir: float = 1.0
var direction: Vector2 = Vector2.ZERO
var spin_velocity: float = 0.08
var is_jumping: bool = false
var dead: bool = false

func _ready() -> void:
	Global.start_pos = Vector2(-58, 0)

func _process(delta: float) -> void:
	shadows.update_shadows(shadows_offset, delta)
	
	move_and_slide()

func apply_friction(delta):
	velocity = velocity.lerp(Vector2.ZERO, friction * delta)
	
func apply_spinning(delta):
	var new_spin_velocity = lerp(0.0, spin_velocity * spin_dir, 48.0 * delta)
	visuals.rotation += new_spin_velocity
	direction = Vector2.from_angle(visuals.rotation)
