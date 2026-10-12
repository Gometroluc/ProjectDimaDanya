class_name Level extends Node2D

@export var level_title: String = ""

var death_marker_scene = preload("res://Scenes/GameObjects/Environment/death_marker.tscn")
@onready var death_markers_container: CanvasLayer = $DeathMarkers

func _ready() -> void:
	if scene_file_path and not scene_file_path.is_empty():
		Global.saved_level_path = scene_file_path
		Global.level_path = scene_file_path
	
	if Global.has_method("play_level_start_transition"):
		Global.play_level_start_transition()
	
	if not Global.death_markers.has(scene_file_path):
		return
	
	spawn_death_markers()

func spawn_death_markers() -> void:
	for marker_pos in Global.death_markers[scene_file_path]:
		add_death_marker(marker_pos)

func add_death_marker(marker_pos: Vector2) -> void:
	if is_instance_valid(death_markers_container):
		var marker = death_marker_scene.instantiate()
		death_markers_container.add_child(marker)
		marker.global_position = marker_pos
