extends CanvasLayer

@onready var sprite = $Sprite2D

var cursor_material: ShaderMaterial

func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	if get_tree().get_nodes_in_group("custom_cursor").size() > 0:
		queue_free()
		return
	add_to_group("custom_cursor")
	
	cursor_material = ShaderMaterial.new()
	var shader = Shader.new()
	shader.code = """
shader_type canvas_item;
uniform vec4 target_color : source_color = vec4(1.0);
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(target_color.rgb, c.a);
}
"""
	cursor_material.shader = shader
	sprite.material = cursor_material

func _process(_delta: float) -> void:
	sprite.position = sprite.get_viewport().get_mouse_position()

func set_cursor_color(color: Color) -> void:
	if cursor_material:
		cursor_material.set_shader_parameter("target_color", color)
