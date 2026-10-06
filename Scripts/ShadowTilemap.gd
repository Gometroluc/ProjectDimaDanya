extends CanvasLayer

@onready var tilemap = $ShadowTilemap

func _ready() -> void:
	if Global.has_method("register_shadow_tilemap"):
		Global.register_shadow_tilemap(self)

func set_shader_parameter(param_name: String, value: Variant) -> void:
	if tilemap and tilemap.material:
		tilemap.material.set_shader_parameter(param_name, value)
