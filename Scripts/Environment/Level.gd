class_name Level extends Node2D

@export_category("Level Settings")
@export var is_final_level: bool = false
@export var level_title: String = ""

@export_group("Star Time Thresholds (sec)")
@export var star_3_time: float = 5.0
@export var star_2_time: float = 10.0
@export var star_1_time: float = 15.0

var death_marker_scene = preload("res://Scenes/GameObjects/Environment/death_marker.tscn")
var touch_manager_path = preload("res://Scenes/UI/TouchManager.tscn")
var tutorial_path = preload("res://Scenes/UI/TouchScreenTutorial.tscn")
@onready var death_markers_container: CanvasLayer = get_node_or_null("DeathMarkers")
@onready var pause_ui: CanvasLayer = $PauseUI

var timer_hud: LevelTimerHUD = null
var complete_ui: LevelCompleteUI = null
var level_time: float = 0.0
var is_timer_running: bool = false
var is_level_completed: bool = false

func _ready() -> void:
	_setup_paper_background()
	_setup_timer_and_ui()

	if scene_file_path and not scene_file_path.is_empty():
		Global.level_path = scene_file_path
		Global.last_played_level_path = scene_file_path
		Global.save_last_played_level()
	
	if Global.has_method("play_level_start_transition"):
		Global.play_level_start_transition()
	
	Global.last_game_mode = "levels"
	Global.save_last_game_mode()
	
	_show_level_intro_title()
	load_touch_manager()
	
	if not Global.tutorial_played:
		load_tutorial()

	if not Global.death_markers.has(scene_file_path):
		return
	
	spawn_death_markers()

func _show_level_intro_title() -> void:
	if not scene_file_path or scene_file_path.is_empty():
		return
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and global_node.is_scene_transitioning:
		return
	var info = Global.get_level_info(scene_file_path) if Global.has_method("get_level_info") else {}
	var lvl_num = info.get("number", "")
	var lvl_title = level_title.strip_edges() if not level_title.strip_edges().is_empty() else info.get("title", "")
	if lvl_num.is_empty() and lvl_title.is_empty():
		return

	var canvas = CanvasLayer.new()
	canvas.layer = 215
	canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(canvas)

	var is_paper = (Global.current_style == "paper")
	var font = preload("res://Fonts/FirstTimeWriting.ttf") if is_paper else preload("res://Fonts/Desert 6.ttf")
	var text_color = Global.current_theme_colors.get("text", Color("#e2e2dc"))
	var sub_color = Global.current_theme_colors.get("sub", Color("#fae877"))
	if is_paper:
		text_color = Color("#222f3e")
		sub_color = Color("#b33939")

	var container = VBoxContainer.new()
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.alignment = BoxContainer.ALIGNMENT_CENTER
	container.add_theme_constant_override("separation", 1 if is_paper else 0)
	container.anchors_preset = Control.PRESET_CENTER_TOP
	container.anchor_left = 0.5
	container.anchor_right = 0.5
	container.offset_left = -110.0
	container.offset_right = 110.0
	var base_y = 38.0
	container.offset_top = base_y
	container.offset_bottom = base_y + 42.0
	container.modulate.a = 0.0

	if not lvl_num.is_empty():
		var num_lbl = Label.new()
		num_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num_lbl.texture_filter = Control.TEXTURE_FILTER_LINEAR if is_paper else Control.TEXTURE_FILTER_NEAREST
		num_lbl.add_theme_font_override("font", font)
		num_lbl.add_theme_font_size_override("font_size", 10 if is_paper else 16)
		num_lbl.add_theme_color_override("font_color", text_color)
		if is_paper:
			num_lbl.material = preload("res://Assets/Textures/Paper/mat_paper_text.tres")
		num_lbl.text = lvl_num.to_lower()
		container.add_child(num_lbl)

	if not lvl_title.is_empty():
		var title_lbl = RichTextLabel.new()
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_lbl.bbcode_enabled = true
		title_lbl.fit_content = true
		title_lbl.scroll_active = false
		title_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		title_lbl.texture_filter = Control.TEXTURE_FILTER_LINEAR if is_paper else Control.TEXTURE_FILTER_NEAREST
		title_lbl.add_theme_font_override("normal_font", font)
		title_lbl.add_theme_font_size_override("normal_font_size", 13 if is_paper else 16)
		if is_paper:
			title_lbl.material = preload("res://Assets/Textures/Paper/mat_paper_text.tres")
		var hex_text = text_color.to_html(false)
		var hex_sub = sub_color.to_html(false)
		var raw_title = lvl_title.strip_edges().to_lower()
		var words = raw_title.split(" ", false)
		if words.size() <= 1:
			title_lbl.text = "[center][color=#%s]%s[/color][/center]" % [hex_text, raw_title]
		else:
			var last_word = words[-1]
			var first_words = " ".join(words.slice(0, words.size() - 1))
			title_lbl.text = "[center][color=#%s]%s[/color] [color=#%s]%s[/color][/center]" % [hex_text, first_words, hex_sub, last_word]
		container.add_child(title_lbl)

	canvas.add_child(container)

	var audio_stream = load("res://Assets/Sounds/dash.wav")
	if audio_stream:
		var snd = AudioStreamPlayer.new()
		snd.stream = audio_stream
		snd.pitch_scale = randf_range(2.35, 2.55)
		snd.volume_db = -18.5
		canvas.add_child(snd)
		snd.play()
		snd.finished.connect(snd.queue_free)

	container.position.y = base_y - 4.0
	var tw_in = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_in.set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_in.tween_property(container, "modulate:a", 1.0, 0.15)
	tw_in.tween_property(container, "position:y", base_y, 0.15)
	await tw_in.finished

	await get_tree().create_timer(1.35, true, false, true).timeout

	if is_instance_valid(container):
		var tw_out = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw_out.set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw_out.tween_property(container, "modulate:a", 0.0, 0.15)
		tw_out.tween_property(container, "position:y", base_y + 4.0, 0.15)
		await tw_out.finished

	if is_instance_valid(canvas):
		canvas.queue_free()

func _setup_timer_and_ui() -> void:
	if not timer_hud:
		var timer_scene = preload("res://Scenes/UI/LevelTimerHUD.tscn")
		timer_hud = timer_scene.instantiate()
		add_child(timer_hud)

	if not complete_ui:
		var complete_scene = preload("res://Scenes/UI/LevelCompleteUI.tscn")
		complete_ui = complete_scene.instantiate()
		add_child(complete_ui)

var _cached_player: Node = null

func _process(delta: float) -> void:
	if is_level_completed:
		return

	if not is_timer_running:
		if not is_instance_valid(_cached_player):
			_cached_player = get_tree().get_first_node_in_group("player")
		if is_instance_valid(_cached_player) and "velocity" in _cached_player:
			if _cached_player.velocity.length_squared() > 1.0 or Input.is_action_just_pressed("dash") or Input.is_action_just_pressed("change_dir"):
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

func calculate_stars(time_sec: float) -> int:
	if time_sec <= 0.0:
		return 0
	if star_3_time > 0.0 and time_sec <= star_3_time:
		return 3
	if star_2_time > 0.0 and time_sec <= star_2_time:
		return 2
	if star_1_time > 0.0 and time_sec <= star_1_time:
		return 1
	return 0

func get_leaderboard_key() -> String:
	var path = scene_file_path
	var regex = RegEx.create_from_string("Level(\\d+)")
	var m = regex.search(path)
	if m:
		return "level_" + m.get_string(1)
	return "level_1"

func get_level_display_name() -> String:
	var path = scene_file_path
	var regex = RegEx.create_from_string("Level(\\d+)")
	var m = regex.search(path)
	if m:
		return "level " + m.get_string(1)
	if not level_title.strip_edges().is_empty():
		return level_title
	return "level"

func complete_level(next_level_path: String) -> void:
	if is_level_completed:
		return
	is_level_completed = true
	is_timer_running = false
	if is_instance_valid(complete_ui):
		var earned_stars: int = calculate_stars(level_time)
		var star_targets: Array[float] = [star_3_time, star_2_time, star_1_time]
		complete_ui.show_complete(get_level_display_name(), level_time, get_leaderboard_key(), next_level_path, is_final_level, level_title, earned_stars, star_targets)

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

func load_touch_manager():
	var touch_manager = touch_manager_path.instantiate()
	pause_ui.add_child(touch_manager)

func load_tutorial():
	var tutorial = tutorial_path.instantiate()
	pause_ui.add_child(tutorial)
