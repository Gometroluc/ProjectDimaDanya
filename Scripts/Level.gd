class_name Level extends Node2D

var death_marker_scene = preload("res://Scenes/GameObjects/death_marker.tscn")
@onready var death_markers_container: CanvasLayer = $DeathMarkers

func _ready() -> void:
	Global.level_path = scene_file_path
	
	if not Global.death_markers.has(scene_file_path):
		return
	
	spawn_death_markers()

func spawn_death_markers() -> void:
	for marker_pos in Global.death_markers[scene_file_path]:
		var marker = death_marker_scene.instantiate()
		death_markers_container.add_child(marker)
		marker.global_position = marker_pos
