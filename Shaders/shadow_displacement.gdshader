shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

uniform vec4 lava_col1 : source_color;
uniform vec4 lava_col2 : source_color;
uniform vec4 lava_col3 : source_color;
uniform vec4 lava_col4 : source_color;
uniform vec4 lava_col5 : source_color;

void fragment() {
	vec4 bg = texture(screen_texture, SCREEN_UV);
	float is_lava = 0.0;
	float threshold = 0.05;
	
	if (distance(bg.rgb, lava_col1.rgb) < threshold ||
		distance(bg.rgb, lava_col2.rgb) < threshold ||
		distance(bg.rgb, lava_col3.rgb) < threshold ||
		distance(bg.rgb, lava_col4.rgb) < threshold ||
		distance(bg.rgb, lava_col5.rgb) < threshold) {
		is_lava = 1.0;
	}
	
	// We want to shift the shadow down by 1 pixel in screen space.
	// Since CanvasGroup TEXTURE is sized to fit its contents, TEXTURE_PIXEL_SIZE might be weird.
	// But SCREEN_PIXEL_SIZE is reliable. We can use SCREEN_PIXEL_SIZE to offset SCREEN_UV?
	// No, CanvasGroup TEXTURE UV is local. 
	// But actually, shifting UV by TEXTURE_PIXEL_SIZE.y * is_lava works.
	// Wait, we need to look UP to draw DOWN. So UV.y - TEXTURE_PIXEL_SIZE.y
	
	vec4 original_color = texture(TEXTURE, UV);
	vec4 shifted_color = texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y * 1.0));
	
	// If this pixel is over lava, we want to draw what the shadow WOULD be 1 pixel above.
	vec4 final_color = mix(original_color, shifted_color, is_lava);
	
	COLOR = final_color;
}
