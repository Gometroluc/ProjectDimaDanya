extends Node2D

@onready var main_control: Control = find_child("Main", true, false)
@onready var bg: Control = main_control.get_node_or_null("Background") if is_instance_valid(main_control) else null
@onready var title: Label = main_control.find_child("Title", true, false) if is_instance_valid(main_control) else null

@onready var main_buttons_container: VBoxContainer = main_control.find_child("Buttons", true, false) if is_instance_valid(main_control) else null
@onready var btn_play: Button = main_control.find_child("Play", true, false) if is_instance_valid(main_control) else null
@onready var btn_levels: Button = main_control.find_child("Levels", true, false) if is_instance_valid(main_control) else null
@onready var btn_options: Button = main_control.find_child("Options", true, false) if is_instance_valid(main_control) else null

@onready var levels_buttons_container: VBoxContainer = main_control.find_child("LevelsButtons", true, false) if is_instance_valid(main_control) else null
@onready var btn_level1: Button = main_control.find_child("Level1", true, false) if is_instance_valid(main_control) else null
@onready var btn_level2: Button = main_control.find_child("Level2", true, false) if is_instance_valid(main_control) else null
@onready var btn_level3: Button = main_control.find_child("Level3", true, false) if is_instance_valid(main_control) else null
@onready var btn_level4: Button = main_control.find_child("Level4", true, false) if is_instance_valid(main_control) else null
@onready var btn_level5: Button = main_control.find_child("Level5", true, false) if is_instance_valid(main_control) else null
@onready var btn_back_levels: Button = main_control.find_child("BackLevels", true, false) if is_instance_valid(main_control) else null

@onready var options_buttons_container: VBoxContainer = main_control.find_child("OptionsButtons", true, false) if is_instance_valid(main_control) else null
@onready var btn_shape: Button = main_control.find_child("Shape", true, false) if is_instance_valid(main_control) else null
@onready var btn_theme: Button = main_control.find_child("Theme", true, false) if is_instance_valid(main_control) else null
@onready var btn_lock: Button = main_control.find_child("LockTheme", true, false) if is_instance_valid(main_control) else null
@onready var btn_back_options: Button = main_control.find_child("BackOptions", true, false) if is_instance_valid(main_control) else null

var player_preview: Node2D = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	
	if is_instance_valid(bg):
		bg.visible = false
		
	# Use PlayerPreview from scene if present, so position can be adjusted in editor
	player_preview = find_child("PlayerPreview", true, false)
	if not is_instance_valid(player_preview):
		var player_scene = load("res://Scenes/GameObjects/Player.tscn")
		if player_scene:
			player_preview = player_scene.instantiate()
			add_child(player_preview)
			player_preview.position = Vector2(-52, -5)

	if is_instance_valid(player_preview):
		player_preview.is_preview = true
		player_preview.set_physics_process(false)
		
		# Set PlayerCanvas layer to 160 so it renders on top of UI layer (150)
		var player_canvas = player_preview.get_node_or_null("PlayerCanvas")
		if is_instance_valid(player_canvas):
			player_canvas.layer = 160
			
		var visuals = player_preview.get_node_or_null("Visuals")
		if is_instance_valid(visuals):
			visuals.scale = Vector2.ONE
			visuals.modulate.a = 1.0
		
	await get_tree().process_frame
	if is_instance_valid(btn_play):
		btn_play.grab_focus()
		btn_play.pressed.connect(_on_play_pressed)
	if is_instance_valid(btn_levels):
		btn_levels.pressed.connect(_on_levels_pressed)
	if is_instance_valid(btn_options):
		btn_options.pressed.connect(_on_options_pressed)
		
	if is_instance_valid(btn_level1):
		btn_level1.pressed.connect(func(): _load_level("res://Scenes/Levels/Test.tscn"))
	if is_instance_valid(btn_level2):
		btn_level2.pressed.connect(func(): _load_level("res://Scenes/Levels/Level2.tscn"))
	if is_instance_valid(btn_level3):
		btn_level3.pressed.connect(func(): _load_level("res://Scenes/Levels/Level3.tscn"))
	if is_instance_valid(btn_level4):
		btn_level4.pressed.connect(func(): _load_level("res://Scenes/Levels/Level4.tscn"))
	if is_instance_valid(btn_level5):
		btn_level5.pressed.connect(func(): _load_level("res://Scenes/Levels/Level5.tscn"))
	if is_instance_valid(btn_back_levels):
		btn_back_levels.pressed.connect(_on_back_to_main)
		
	if is_instance_valid(btn_shape):
		btn_shape.pressed.connect(_cycle_player_shape)
		_update_shape_button_text()
	if is_instance_valid(btn_theme):
		btn_theme.pressed.connect(_on_theme_pressed)
	if is_instance_valid(btn_lock):
		btn_lock.pressed.connect(_on_lock_pressed)
	if is_instance_valid(btn_back_options):
		btn_back_options.pressed.connect(_on_back_to_main)
		
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if global_node.has_signal("theme_lock_changed"):
			global_node.theme_lock_changed.connect(_on_theme_lock_changed)
		if "theme_locked" in global_node:
			_update_lock_text(global_node.theme_locked)

func _on_theme_lock_changed(is_locked: bool) -> void:
	_update_lock_text(is_locked)

func _update_lock_text(is_locked: bool) -> void:
	if is_instance_valid(btn_lock):
		btn_lock.text = "Lock: ON" if is_locked else "Lock: OFF"

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			_cycle_player_shape()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_2:
			_on_theme_pressed()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if is_instance_valid(player_preview):
			var global_mouse = get_global_mouse_position()
			if global_mouse.distance_to(player_preview.global_position) < 28.0:
				_cycle_player_shape()
				get_viewport().set_input_as_handled()

func _cycle_player_shape() -> void:
	if not is_instance_valid(player_preview):
		return
	
	var shapes: Array = player_preview.shape_names if "shape_names" in player_preview else ["Square", "Circle", "Triangle", "Star"]
	var current_idx = Global.current_shape_index
	var next_idx = (current_idx + 1) % shapes.size()
	
	Global.current_shape_index = next_idx
	
	player_preview.current_shape_index = next_idx
	if player_preview.has_method("set_shape"):
		player_preview.set_shape(shapes[next_idx])
		
	if "dash_sound" in player_preview and is_instance_valid(player_preview.dash_sound):
		var switch_snd = player_preview.dash_sound.duplicate()
		player_preview.add_child(switch_snd)
		switch_snd.pitch_scale = randf_range(1.8, 2.2)
		switch_snd.volume_db = -8.0
		switch_snd.play()
		switch_snd.finished.connect(switch_snd.queue_free)
		
	_update_shape_button_text()

func _update_shape_button_text() -> void:
	if is_instance_valid(btn_shape):
		btn_shape.text = "Shape"

func _on_theme_pressed() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and global_node.has_method("cycle_theme"):
		global_node.cycle_theme()
		
		if is_instance_valid(player_preview) and "dash_sound" in player_preview and is_instance_valid(player_preview.dash_sound):
			var swoosh = player_preview.dash_sound.duplicate()
			player_preview.add_child(swoosh)
			swoosh.pitch_scale = randf_range(0.3, 0.4)
			swoosh.volume_db = 2.0
			swoosh.play()
			swoosh.finished.connect(swoosh.queue_free)

func _on_lock_pressed() -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and global_node.has_method("toggle_theme_lock"):
		var is_locked = global_node.toggle_theme_lock()
		_update_lock_text(is_locked)

func _on_play_pressed() -> void:
	var global_node = get_node_or_null("/root/Global")
	var target_scene = "res://Scenes/Levels/Test.tscn"
	if is_instance_valid(global_node) and "saved_level_path" in global_node and global_node.saved_level_path != "":
		target_scene = global_node.saved_level_path
	_load_level(target_scene)

func _load_level(path: String) -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		global_node.saved_level_path = path
		if global_node.has_method("change_scene_smooth"):
			global_node.change_scene_smooth(path)
			return
	get_tree().change_scene_to_file(path)

func _on_levels_pressed() -> void:
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.hide()
	if is_instance_valid(levels_buttons_container):
		levels_buttons_container.show()
	if is_instance_valid(btn_level1):
		btn_level1.grab_focus()

func _on_options_pressed() -> void:
	if is_instance_valid(main_buttons_container):
		main_buttons_container.hide()
	if is_instance_valid(levels_buttons_container):
		levels_buttons_container.hide()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.show()
	if is_instance_valid(btn_shape):
		btn_shape.grab_focus()

func _on_back_to_main() -> void:
	if is_instance_valid(levels_buttons_container):
		levels_buttons_container.hide()
	if is_instance_valid(options_buttons_container):
		options_buttons_container.hide()
	if is_instance_valid(main_buttons_container):
		main_buttons_container.show()
	if is_instance_valid(btn_play):
		btn_play.grab_focus()
