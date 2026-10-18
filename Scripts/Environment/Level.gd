class_name Level extends Node2D

@export_category("Level Settings")
@export var is_final_level: bool = false
@export var level_title: String = ""

var death_marker_scene = preload("res://Scenes/GameObjects/Environment/death_marker.tscn")
@onready var death_markers_container: CanvasLayer = get_node_or_null("DeathMarkers")

var timer_hud: LevelTimerHUD = null
var complete_ui: LevelCompleteUI = null
var level_time: float = 0.0
var is_timer_running: bool = false
var is_level_completed: bool = false

func _ready() -> void:
	_setup_paper_background()
	_setup_timer_and_ui()

	if scene_file_path and not scene_file_path.is_empty():
		Global.saved_level_path = scene_file_path
		Global.level_path = scene_file_path
	
	if Global.has_method("play_level_start_transition"):
		Global.play_level_start_transition()
	
	if not Global.death_markers.has(scene_file_path):
		return
	
	spawn_death_markers()

func _setup_timer_and_ui() -> void:
	if not timer_hud:
		var timer_scene = preload("res://Scenes/UI/LevelTimerHUD.tscn")
		timer_hud = timer_scene.instantiate()
		add_child(timer_hud)

	if not complete_ui:
		var complete_scene = preload("res://Scenes/UI/LevelCompleteUI.tscn")
		complete_ui = complete_scene.instantiate()
		add_child(complete_ui)

func _process(delta: float) -> void:
	if is_level_completed:
		return

	if not is_timer_running:
		var player = get_tree().get_first_node_in_group("player")
		if is_instance_valid(player) and "velocity" in player:
			if player.velocity.length_squared() > 1.0 or Input.is_action_just_pressed("dash") or Input.is_action_just_pressed("change_dir"):
				is_timer_running = true

	if is_timer_running:
		level_time += delta
		if is_instance_valid(timer_hud):
			timer_hud.set_time(level_time)

func reset_timer() -> void:
	if is_level_completed:
		return
	level_time = 0.0
	is_timer_running = false
	if is_instance_valid(timer_hud):
		timer_hud.set_time(0.0)

func get_leaderboard_key() -> String:
	var path = scene_file_path
	var regex = RegEx.create_from_string("Level(\\d+)")
	var m = regex.search(path)
	if m:
		return "level_" + m.get_string(1)
	return "level_1"

func get_level_display_name() -> String:
	if not level_title.strip_edges().is_empty():
		return level_title
	var path = scene_file_path
	var regex = RegEx.create_from_string("Level(\\d+)")
	var m = regex.search(path)
	if m:
		return "Level " + m.get_string(1)
	return "Level"

func complete_level(next_level_path: String) -> void:
	if is_level_completed:
		return
	is_level_completed = true
	is_timer_running = false
	if is_instance_valid(complete_ui):
		complete_ui.show_complete(get_level_display_name(), level_time, get_leaderboard_key(), next_level_path, is_final_level)

func open_leaderboard_view(on_close_cb: Callable = Callable()) -> void:
	_setup_timer_and_ui()
	if is_instance_valid(complete_ui):
		complete_ui.show_view_only(get_level_display_name(), get_leaderboard_key(), on_close_cb)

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
