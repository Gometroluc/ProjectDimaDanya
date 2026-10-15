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

uniform bool hatch_theme = false;
uniform bool hatch_lava = false;

void fragment() {
	vec4 c = texture(screen_texture, SCREEN_UV);
	vec3 color = c.rgb;
	vec2 pix = floor(SCREEN_UV / SCREEN_PIXEL_SIZE + 0.001);
	float threshold = 0.05;
	bool do_hatch = hatch_theme || hatch_lava;

	if (distance(color, base_bg.rgb) < threshold || distance(color, new_bg.rgb) < threshold) {
		color = new_bg.rgb;
	} else if (distance(color, base_main.rgb) < threshold || distance(color, new_main.rgb) < threshold) {
		if (do_hatch) {
			int val = int(pix.x);
			int m = (val % 2 + 2) % 2;
			if (m == 0) {
				color = new_main.rgb;
			} else {
				color = new_bg.rgb;
			}
		} else {
			color = new_main.rgb;
		}
	} else if (distance(color, base_sub.rgb) < threshold || distance(color, new_sub.rgb) < threshold) {
		if (do_hatch) {
			int val = int(pix.x);
			int m = (val % 4 + 4) % 4;
			if (m == 0) {
				color = new_sub.rgb;
			} else {
				color = new_bg.rgb;
			}
		} else {
			color = new_sub.rgb;
		}
	} else if (distance(color, base_subAlt.rgb) < threshold || distance(color, new_subAlt.rgb) < threshold) {
		color = new_subAlt.rgb;
	} else if (distance(color, base_text.rgb) < threshold || distance(color, new_text.rgb) < threshold) {
		color = new_text.rgb;
	} else if (distance(color, base_error.rgb) < threshold || distance(color, new_error.rgb) < threshold) {
		if (do_hatch) {
			int val = int(pix.x + pix.y);
			int m = (val % 4 + 4) % 4;
			if (m == 0) {
				color = new_error.rgb;
			} else {
				color = new_subAlt.rgb;
			}
		} else {
			color = new_error.rgb;
		}
	} else if (distance(color, base_errorExtra.rgb) < threshold || distance(color, new_errorExtra.rgb) < threshold) {
		if (do_hatch) {
			int val = int(pix.x + pix.y);
			int m = (val % 4 + 4) % 4;
			if (m == 0) {
				color = new_errorExtra.rgb;
			} else {
				color = new_subAlt.rgb;
			}
		} else {
			color = new_errorExtra.rgb;
		}
	} else if (distance(color, base_colorfulError.rgb) < threshold || distance(color, new_colorfulError.rgb) < threshold) {
		if (do_hatch) {
			int val = int(pix.x + pix.y);
			int m = (val % 4 + 4) % 4;
			if (m == 0) {
				color = new_colorfulError.rgb;
			} else {
				color = new_subAlt.rgb;
			}
		} else {
			color = new_colorfulError.rgb;
		}
	} else if (distance(color, base_colorfulErrorExtra.rgb) < threshold || distance(color, new_colorfulErrorExtra.rgb) < threshold) {
		if (do_hatch) {
			int val = int(pix.x + pix.y);
			int m = (val % 4 + 4) % 4;
			if (m == 0) {
				color = new_colorfulErrorExtra.rgb;
			} else {
				color = new_subAlt.rgb;
			}
		} else {
			color = new_colorfulErrorExtra.rgb;
		}
	} else if (distance(color, base_caret.rgb) < 0.28 || distance(color, new_caret.rgb) < 0.28) {
		if (do_hatch) {
			int m = (int(pix.x - pix.y) % 2 + 2) % 2;
			if (m == 0) {
				color = new_caret.rgb;
			} else {
				color = new_bg.rgb;
			}
		} else {
			color = new_caret.rgb;
		}
	}

	COLOR = vec4(color, c.a);
}
