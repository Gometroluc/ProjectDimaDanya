@tool
extends CanvasLayer

var is_fullscreen: bool = false
var can_blink: bool = true
var edges_positions: Array = []
var edges_pos_multiplier: float = 1.0
var is_ios_web: bool = false

var tween: Tween = null

@onready var container: Control = $Container
@onready var label: Label = $Container/Label
@onready var edges_container: Control = $Container/EdgesContainer
@onready var icons_container: Control = $Container/Label/IconsContainer
@onready var in_level_menu: Control = get_node_or_null("../PauseUI/InLevel")

func _ready() -> void:
	if Engine.is_editor_hint():
		container.visible = false
		return

	is_ios_web = check_is_ios_web()

	update_mode()

	for edge in edges_container.get_children():
		var line = edge.get_child(0)
		edges_positions.append(line.position)

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return

	update_mode()

	if is_fullscreen:
		edges_pos_multiplier = -0.5
		return

	if can_blink:
		blink()
		
	update_edges()

func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return

	if is_fullscreen: return

	var is_click = event is InputEventMouseButton and event.pressed
	var is_tap = event is InputEventScreenTouch and event.pressed
	var is_key = event is InputEventKey and event.pressed and not event.echo

	if is_click or is_tap or is_key:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			lock_web_landscape()
			get_viewport().set_input_as_handled()

func blink():
	can_blink = false

	if tween and tween.is_valid():
		tween.kill()

	tween = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)

	tween.tween_property(label, "modulate:a", 0.4, 0.5)
	tween.parallel().tween_property(self, "edges_pos_multiplier", 1.1, 0.5)
	tween.tween_property(label, "modulate:a", 1.0, 0.5)
	tween.parallel().tween_property(self, "edges_pos_multiplier", 0.9, 0.5)


	await tween.finished
	can_blink = true

func update_mode():
	var mode = DisplayServer.window_get_mode()
	is_fullscreen = (mode == DisplayServer.WINDOW_MODE_FULLSCREEN) or (mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)

	var viewport_size = get_viewport().get_visible_rect().size
	var is_landscape = viewport_size.x >= viewport_size.y

	if (is_fullscreen and is_landscape) or (is_ios_web and is_landscape):
		container.visible = false
	else:
		container.visible = true
		icons_container.visible = false

		if is_mobile_browser() and not is_landscape:
			label.text = "rotate device to landscape"
			icons_container.visible = true
		elif DisplayServer.is_touchscreen_available():
				label.text = "tap to focus"
		else:
			label.text = "click to focus"
			
		if is_instance_valid(in_level_menu):
			if not get_tree().paused:
				await get_tree().process_frame
				in_level_menu.toggle_pause(true)


func update_edges():
	for edge in edges_container.get_children():
		var line = edge.get_child(0)
		var target_pos = edges_positions[edge.get_index()] * edges_pos_multiplier
		line.position = target_pos

func lock_web_landscape() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""
			if (screen.orientation && screen.orientation.lock) {
				screen.orientation.lock('landscape').catch(function(error) {
					console.log('Orientation lock failed:', error);
				});
			}
		""")

func check_is_ios_web() -> bool:
	if not OS.has_feature("web"):
		return false
	return JavaScriptBridge.eval("""
		/iPhone|iPad|iPod/i.test(navigator.userAgent) ||
		(navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1)
	""")

func is_mobile_browser() -> bool:
	if not OS.has_feature("web"):
		return false
	return is_ios_web or JavaScriptBridge.eval("""
		/Android|webOS|BlackBerry|IEMobile|Opera Mini/i.test(navigator.userAgent)
	""")
