extends CharacterBody2D

@onready var visuals: Node2D = $Visuals
@onready var shadows: Node2D = $Visuals/Shadows
@onready var collider: CollisionShape2D = $Collider
@onready var hitbox: Area2D = $Hitbox
@onready var dash_sound: AudioStreamPlayer = $DashSound
@onready var direction_triangle: Polygon2D = $Visuals/DirectionTriangle
@onready var direction_triangle_shadow: Polygon2D = $Visuals/Shadows/DirectionTriangleShadow
@onready var bounce_pad_detection: Area2D = $BouncePadDetection
@onready var fsm: FiniteStateMachine = $FSM

var current_bounce_pad: Area2D = null
var shadows_offset: Vector2 = Vector2(3,3)
var friction: float = 4.0
var spin_dir: float = 1.0
var direction: Vector2 = Vector2.ZERO
var absolute_direction: Vector2 = Vector2.ZERO
var spin_velocity: float = 0.08
var is_jumping: bool = false
var dead: bool = false

func _ready() -> void:
	Global.start_pos = Vector2(-58, 0)

func _process(delta: float) -> void:
	var dir = sign(velocity)
	if dir != null:
		absolute_direction = dir
	shadows.update_shadows(shadows_offset, delta)
	
	move_and_slide()

func apply_friction(delta):
	velocity = velocity.lerp(Vector2.ZERO, friction * delta)
	
func apply_spinning(delta):
	var new_spin_velocity = lerp(0.0, spin_velocity * spin_dir, 48.0 * delta)
	visuals.rotation += new_spin_velocity
	direction = Vector2.from_angle(visuals.rotation)
	
	if visuals.has_node("Circle"):
		visuals.get_node("Circle").global_rotation = 0.0
	if shadows.has_node("CircleShadow"):
		shadows.get_node("CircleShadow").global_rotation = 0.0

var current_shape_index: int = 0
var shape_names: Array = ["Square", "Circle", "Triangle"]

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			current_shape_index = (current_shape_index + 1) % shape_names.size()
			set_shape(shape_names[current_shape_index])
		elif event.keycode == KEY_2:
			if Global.has_method("cycle_theme"):
				Global.cycle_theme()

func set_shape(shape_name: String) -> void:
	for shape in shape_names:
		var is_active = (shape == shape_name)
		if visuals.has_node(shape):
			visuals.get_node(shape).visible = is_active
		if shadows.has_node(shape + "Shadow"):
			shadows.get_node(shape + "Shadow").visible = is_active

func check_bouce_pad_collisions():
	for i in bounce_pad_detection.get_overlapping_areas():
		current_bounce_pad = i
		fsm.change_state(fsm.bounced)
		break
