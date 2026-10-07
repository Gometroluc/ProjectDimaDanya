extends CanvasLayer
#
#enum MenuState { NONE, MAIN, IN_LEVEL, LEVEL_MAP, OPTIONS, ABOUT }
#
#@export var initial_state: MenuState = MenuState.MAIN
#
#@onready var menus = {
	#MenuState.MAIN: $Main,
	#MenuState.IN_LEVEL: $InLevel,
	#MenuState.LEVEL_MAP: $LevelMap,
	#MenuState.OPTIONS: $Options,
	#MenuState.ABOUT: $About
#}
#
#var current_state: MenuState = MenuState.NONE
#var is_transitioning: bool = false
#
#func _ready() -> void:
	## Скрываем все меню на старте
	#for menu in menus.values():
		#menu.visible = false
		#menu.modulate.a = 0.0
		#menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	#
	#switch_to(initial_state)
#
#func switch_to(target_state: MenuState) -> void:
	#if current_state == target_state or is_transitioning:
		#return
	#
	#is_transitioning = true
	#var tween = create_tween().set_parallel(true)
	#
	## Анимация исчезновения текущего меню
	#if current_state != MenuState.NONE and menus.has(current_state):
		#var old_menu = menus[current_state]
		#old_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
		#tween.tween_property(old_menu, "modulate:a", 0.0, 0.25)
		#tween.tween_callback(func(): old_menu.visible = false).set_delay(0.25)
#
	## Анимация появления нового меню
	#if menus.has(target_state):
		#var new_menu = menus[target_state]
		#new_menu.visible = true
		#tween.tween_property(new_menu, "modulate:a", 1.0, 0.25)
		#tween.tween_callback(func(): 
			#new_menu.mouse_filter = Control.MOUSE_FILTER_STOP
			#is_transitioning = false
		#).set_delay(0.25)
	#else:
		#is_transitioning = false
#
	#current_state = target_state
