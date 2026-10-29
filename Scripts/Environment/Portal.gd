extends Area2D

@export_file("*.tscn") var next_level_path: String = "res://Scenes/Levels/Level2.tscn"
@export var rotation_speed_outer: float = 1.2
@export var rotation_speed_inner: float = -1.8
@export var bob_speed: float = 1.5
@export var bob_height: float = 1.2

@onready var outer_ring: Polygon2D = $PortalCanvas/Visuals/OuterRing
@onready var inner_ring: Polygon2D = $PortalCanvas/Visuals/InnerRing
@onready var core_ring: Polygon2D = $PortalCanvas/Visuals/CoreRing
@onready var shadow_generator: Node = $ShadowGenerator

var base_position: Vector2
var time: float = 0.0
var is_triggered: bool = false

func _ready() -> void:
	base_position = position
	body_entered.connect(_on_body_entered)
	add_to_group("portal")
	
	if is_instance_valid(outer_ring) and is_instance_valid(shadow_generator):
		shadow_generator.set_poly(outer_ring)
		
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node):
		if global_node.has_signal("theme_color_changed"):
			global_node.theme_color_changed.connect(_on_theme_color_changed)
		if global_node.has_signal("hatch_theme_changed"):
			global_node.hatch_theme_changed.connect(_on_hatch_theme_changed)
		if global_node.has_signal("style_changed"):
			global_node.style_changed.connect(_update_style)
		if "current_style" in global_node:
			_update_style(global_node.current_style)
		if "current_theme_colors" in global_node and not global_node.current_theme_colors.is_empty():
			_update_theme_colors(global_node.current_theme_colors)

var hatch_mat_outer: ShaderMaterial = null
var hatch_mat_inner: ShaderMaterial = null
var hatch_mat_core: ShaderMaterial = null

func _create_hatch_mat(dir: int) -> ShaderMaterial:
	var mat = ShaderMaterial.new()
	mat.shader = preload("res://Shaders/hatch_pattern.gdshader")
	mat.set_shader_parameter("direction", dir)
	mat.set_shader_parameter("stripe_interval", 2)
	mat.set_shader_parameter("transparent_bg", true)
	return mat

func _on_hatch_theme_changed(_is_hatch: bool) -> void:
	var global_node = get_node_or_null("/root/Global")
	if is_instance_valid(global_node) and "current_style" in global_node:
		_update_style(global_node.current_style)

func _update_style(style: String) -> void:
	var global_node = get_node_or_null("/root/Global")
	var is_hatch = is_instance_valid(global_node) and global_node.has_method("is_hatch_theme") and global_node.is_hatch_theme()
	if style == "paper":
		var mat = preload("res://Assets/Textures/Paper/mat_paper_portal.tres")
		if is_instance_valid(outer_ring): outer_ring.material = mat
		if is_instance_valid(inner_ring): inner_ring.material = mat
		if is_instance_valid(core_ring): core_ring.material = mat
	elif is_hatch:
		var dir_outer = 0
		var dir_inner = 1
		var dir_core = 3
		if hatch_mat_outer == null:
			hatch_mat_outer = _create_hatch_mat(dir_outer)
		else:
			hatch_mat_outer.set_shader_parameter("direction", dir_outer)
		if hatch_mat_inner == null:
			hatch_mat_inner = _create_hatch_mat(dir_inner)
		else:
			hatch_mat_inner.set_shader_parameter("direction", dir_inner)
		if hatch_mat_core == null:
			hatch_mat_core = _create_hatch_mat(dir_core)
		else:
			hatch_mat_core.set_shader_parameter("direction", dir_core)
		if is_instance_valid(outer_ring): outer_ring.material = hatch_mat_outer
		if is_instance_valid(inner_ring): inner_ring.material = hatch_mat_inner
		if is_instance_valid(core_ring): core_ring.material = hatch_mat_core
	else:
		if is_instance_valid(outer_ring): outer_ring.material = null
		if is_instance_valid(inner_ring): inner_ring.material = null
		if is_instance_valid(core_ring): core_ring.material = null

	if is_instance_valid(global_node) and not global_node.current_theme_colors.is_empty():
		_update_theme_colors(global_node.current_theme_colors)

func _process(delta: float) -> void:
	time += delta
	if is_instance_valid(outer_ring):
		outer_ring.rotation += rotation_speed_outer * delta
	if is_instance_valid(inner_ring):
		inner_ring.rotation += rotation_speed_inner * delta
	if is_instance_valid(core_ring):
		core_ring.rotation += rotation_speed_outer * 1.5 * delta
		var pulse = 1.0 + sin(time * 3.0) * 0.08
		core_ring.scale = Vector2(pulse, pulse)
		
	var bob = sin(time * bob_speed) * bob_height
	position = base_position + Vector2(0, bob)

func _on_body_entered(body: Node2D) -> void:
	if is_triggered:
		return
	if "dead" in body and body.dead:
		return
	if body.is_in_group("player") or body.name.begins_with("Player") or body is CharacterBody2D:
		var lvl = get_tree().current_scene
		if is_instance_valid(lvl) and "is_level_completed" in lvl and lvl.is_level_completed:
			return
		is_triggered = true
		play_portal_sound()

		var global_node = get_node_or_null("/root/Global")
		if is_instance_valid(global_node):
			global_node.saved_level_path = next_level_path

		if is_instance_valid(lvl) and "is_timer_running" in lvl:
			lvl.is_timer_running = false

		if body is CharacterBody2D:
			body.velocity = Vector2.ZERO
			body.set_physics_process(false)
			body.set_process(false)
			body.set_process_input(false)
			body.set_process_unhandled_input(false)
			if "fsm" in body and is_instance_valid(body.fsm):
				body.fsm.process_mode = Node.PROCESS_MODE_DISABLED
			if body.has_node("Collider"):
				body.get_node("Collider").set_deferred("disabled", true)
			if body.has_node("Hitbox"):
				body.get_node("Hitbox").set_deferred("monitoring", false)
				body.get_node("Hitbox").set_deferred("monitorable", false)

		var suck_duration = 0.24
		var suck_tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		suck_tw.tween_property(body, "global_position", global_position, suck_duration)
		suck_tw.tween_property(body, "scale", Vector2.ZERO, suck_duration)
		suck_tw.tween_property(body, "rotation", body.rotation + PI * 2.0, suck_duration)
		if "visuals" in body and is_instance_valid(body.visuals):
			suck_tw.tween_property(body.visuals, "scale", Vector2.ZERO, suck_duration)

		var base_offset = body.shadows_offset if ("shadows_offset" in body) else Vector2(3, 3)
		suck_tw.tween_method(func(v: float):
			if is_instance_valid(body) and "shadows" in body and is_instance_valid(body.shadows) and body.shadows.has_method("update_shadows"):
				body.shadows.update_shadows(base_offset.lerp(Vector2.ZERO, v), 0.0)
		, 0.0, 1.0, suck_duration)

		if is_instance_valid(outer_ring):
			var ring_tw = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			ring_tw.tween_property(outer_ring, "scale", Vector2(1.3, 1.3), suck_duration * 0.5)
			ring_tw.tween_property(outer_ring, "scale", Vector2.ONE, suck_duration * 0.5)

		suck_tw.chain().tween_callback(func():
			if is_instance_valid(body) and "shadows" in body and is_instance_valid(body.shadows):
				body.shadows.visible = false
				if "shadow_canvas" in body.shadows and is_instance_valid(body.shadows.shadow_canvas):
					body.shadows.shadow_canvas.visible = false
			if is_instance_valid(lvl) and lvl.has_method("complete_level"):
				lvl.complete_level(next_level_path)
			else:
				if is_instance_valid(global_node) and global_node.has_method("pick_random_theme"):
					global_node.pick_random_theme()
				if is_instance_valid(global_node) and global_node.has_method("change_scene_smooth"):
					global_node.change_scene_smooth(next_level_path)
				else:
					get_tree().change_scene_to_file(next_level_path)
		)

func play_portal_sound() -> void:
	var audio_stream = load("res://Assets/Sounds/dash.wav")
	if audio_stream:
		var sound = AudioStreamPlayer.new()
		sound.stream = audio_stream
		sound.bus = &"Master"
		sound.volume_db = -2.0
		sound.pitch_scale = 0.5
		sound.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child(sound)
		sound.play()
		
		var tw = sound.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(sound, "pitch_scale", 2.2, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		sound.finished.connect(sound.queue_free)

func _on_theme_color_changed(color_key: String, color: Color) -> void:
	_apply_color(color_key, color)

func _update_theme_colors(colors: Dictionary) -> void:
	for key in colors.keys():
		_apply_color(key, colors[key])

func _apply_color(color_key: String, color: Color) -> void:
	if color_key == "caret" and is_instance_valid(outer_ring):
		outer_ring.color = color
	elif color_key == "sub" and is_instance_valid(inner_ring):
		inner_ring.color = color
	elif color_key == "main" and is_instance_valid(core_ring):
		core_ring.color = color
