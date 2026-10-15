class_name Level extends Node2D

@export var level_title: String = ""

var death_marker_scene = preload("res://Scenes/GameObjects/Environment/death_marker.tscn")
@onready var death_markers_container: CanvasLayer = $DeathMarkers

func _ready() -> void:
	_setup_paper_background()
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

func _setup_paper_background() -> void:
	if has_node("PaperBackgroundCanvas"):
		return
	var bg_canvas = CanvasLayer.new()
	bg_canvas.name = "PaperBackgroundCanvas"
	bg_canvas.layer = -120
	var bg_tex = TextureRect.new()
	bg_tex.name = "BackgroundTexture"
	bg_tex.texture = preload("res://Assets/Textures/Paper/paper_crumpled_graph.jpg")
	bg_tex.modulate = Color.WHITE
	bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_canvas.add_child(bg_tex)
	add_child(bg_canvas)
	bg_canvas.visible = (Global.current_style == "paper")
	if Global.has_signal("style_changed"):
		Global.style_changed.connect(_on_style_changed)

func _on_style_changed(style: String) -> void:
	var bg_canvas = get_node_or_null("PaperBackgroundCanvas")
	if is_instance_valid(bg_canvas):
		var bg_tex = bg_canvas.get_node_or_null("BackgroundTexture") as TextureRect
		if is_instance_valid(bg_tex):
			bg_tex.texture = preload("res://Assets/Textures/Paper/paper_crumpled_graph.jpg")
			bg_tex.modulate = Color.WHITE
		bg_canvas.visible = (style == "paper")
