extends Node

var _last_joypad_id: int = 0
var enabled: bool = true

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_last_joypad_id = event.device

func play(type: String = "click", duration_ms: int = 100) -> void:
	if not enabled:
		return

	if Input.get_connected_joypads().size() > 0:
		_play_gamepad(type, duration_ms)
		return
	
	match type:
		"click":
			Input.vibrate_handheld(18)
		"tick":
			Input.vibrate_handheld(12)
		"double_click":
			Input.vibrate_handheld(15)
			await get_tree().create_timer(0.12).timeout
			Input.vibrate_handheld(15)
		"heavy":
			Input.vibrate_handheld(25)
		"vibrate":
			Input.vibrate_handheld(duration_ms)

func _play_gamepad(type: String, duration_ms: int) -> void:
	match type:
		"click":
			Input.start_joy_vibration(_last_joypad_id, 1.0, 0.0, 0.025)
		"tick":
			Input.start_joy_vibration(_last_joypad_id, 0.6, 0.0, 0.015)
		"double_click":
			Input.start_joy_vibration(_last_joypad_id, 1.0, 0.0, 0.02)
			await get_tree().create_timer(0.12).timeout
			Input.start_joy_vibration(_last_joypad_id, 1.0, 0.0, 0.02)
		"heavy":
			Input.start_joy_vibration(_last_joypad_id, 0.5, 1.0, 0.06)
		"vibrate":
			Input.start_joy_vibration(_last_joypad_id, 0.4, 0.7, duration_ms / 1000.0)
