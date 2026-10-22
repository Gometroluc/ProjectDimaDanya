class_name FiniteStateMachine extends Node

@onready var idle: State = $Idle
@onready var dash: State = $Dash
@onready var bounced: State = $Bounced
@onready var dead: State = $Dead
@onready var jumped: State = $Jumped
@onready var teleporting: State = $Teleporting

@onready var initial_state: State = $Idle
var current_state: State = null

@onready var player: CharacterBody2D = $".."

func _ready() -> void:
	await owner.ready
	
	for child in get_children():
		child.player = player
		child.fsm = self
		
	current_state = initial_state
	initial_state.enter()

func _physics_process(delta: float) -> void:
	if current_state:
		current_state.update_process(delta)

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(player) and player.is_preview:
		return
	if current_state:
		current_state.handle_input(event)

func change_state(new_state):
	if current_state == dead and new_state != idle:
		return
	if current_state:
		current_state.exit()
	
	current_state = new_state
	if current_state:
		current_state.enter()
