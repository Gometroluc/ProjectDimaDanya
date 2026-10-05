shader_type canvas_item;
uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;

uniform vec4 base_bg : source_color;
uniform vec4 base_main : source_color;
uniform vec4 base_sub : source_color;
uniform vec4 base_subAlt : source_color;
uniform vec4 base_text : source_color;
uniform vec4 base_error : source_color;
uniform vec4 base_errorExtra : source_color;
uniform vec4 base_colorfulError : source_color;
uniform vec4 base_colorfulErrorExtra : source_color;
uniform vec4 base_caret : source_color;

uniform vec4 new_bg : source_color;
uniform vec4 new_main : source_color;
uniform vec4 new_sub : source_color;
uniform vec4 new_subAlt : source_color;
uniform vec4 new_text : source_color;
uniform vec4 new_error : source_color;
uniform vec4 new_errorExtra : source_color;
uniform vec4 new_colorfulError : source_color;
uniform vec4 new_colorfulErrorExtra : source_color;
uniform vec4 new_caret : source_color;

void fragment() {
	vec4 c = texture(screen_texture, SCREEN_UV);
	vec3 color = c.rgb;
	
	float threshold = 0.05;
	
	if (distance(color, base_bg.rgb) < threshold) {
		color = new_bg.rgb;
	} else if (distance(color, base_main.rgb) < threshold) {
		color = new_main.rgb;
	} else if (distance(color, base_sub.rgb) < threshold) {
		color = new_sub.rgb;
	} else if (distance(color, base_subAlt.rgb) < threshold) {
		color = new_subAlt.rgb;
	} else if (distance(color, base_text.rgb) < threshold) {
		color = new_text.rgb;
	} else if (distance(color, base_error.rgb) < threshold) {
		color = new_error.rgb;
	} else if (distance(color, base_errorExtra.rgb) < threshold) {
		color = new_errorExtra.rgb;
	} else if (distance(color, base_colorfulError.rgb) < threshold) {
		color = new_colorfulError.rgb;
	} else if (distance(color, base_colorfulErrorExtra.rgb) < threshold) {
		color = new_colorfulErrorExtra.rgb;
	} else if (distance(color, base_caret.rgb) < threshold) {
		color = new_caret.rgb;
	}
	
	COLOR = vec4(color, c.a);
}
