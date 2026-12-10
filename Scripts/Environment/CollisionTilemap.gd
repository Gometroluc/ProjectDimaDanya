class_name CollisionTilemap
extends PaperTilemap

@export var shadow_offset: Vector2 = Vector2(3, 3)
@export var shadow_opacity: float = 0.35
@export var cast_shadow: bool = true
@export var is_invisible: bool = false


func _ready() -> void:
	set_process(false)


func _on_pixelated_changed(_is_pix: bool) -> void:
	pass


func _on_style_changed(_new_style: String) -> void:
	pass
