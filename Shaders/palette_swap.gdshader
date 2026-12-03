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
	float threshold_sq = 0.0025;
	bool do_hatch = hatch_theme || hatch_lava;

	vec3 d_bg_b = color - base_bg.rgb;
	vec3 d_bg_n = color - new_bg.rgb;
	vec3 d_main_b = color - base_main.rgb;
	vec3 d_main_n = color - new_main.rgb;
	vec3 d_sub_b = color - base_sub.rgb;
	vec3 d_sub_n = color - new_sub.rgb;
	vec3 d_sa_b = color - base_subAlt.rgb;
	vec3 d_sa_n = color - new_subAlt.rgb;
	vec3 d_tx_b = color - base_text.rgb;
	vec3 d_tx_n = color - new_text.rgb;
	vec3 d_er_b = color - base_error.rgb;
	vec3 d_er_n = color - new_error.rgb;
	vec3 d_ee_b = color - base_errorExtra.rgb;
	vec3 d_ee_n = color - new_errorExtra.rgb;
	vec3 d_ce_b = color - base_colorfulError.rgb;
	vec3 d_ce_n = color - new_colorfulError.rgb;
	vec3 d_cee_b = color - base_colorfulErrorExtra.rgb;
	vec3 d_cee_n = color - new_colorfulErrorExtra.rgb;
	vec3 d_ca_b = color - base_caret.rgb;
	vec3 d_ca_n = color - new_caret.rgb;

	if (dot(d_bg_b, d_bg_b) < threshold_sq || dot(d_bg_n, d_bg_n) < threshold_sq) {
		color = new_bg.rgb;
	} else if (dot(d_main_b, d_main_b) < threshold_sq || dot(d_main_n, d_main_n) < threshold_sq) {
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
	} else if (dot(d_sub_b, d_sub_b) < threshold_sq || dot(d_sub_n, d_sub_n) < threshold_sq) {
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
	} else if (dot(d_sa_b, d_sa_b) < threshold_sq || dot(d_sa_n, d_sa_n) < threshold_sq) {
		color = new_subAlt.rgb;
	} else if (dot(d_tx_b, d_tx_b) < threshold_sq || dot(d_tx_n, d_tx_n) < threshold_sq) {
		color = new_text.rgb;
	} else if (dot(d_er_b, d_er_b) < threshold_sq || dot(d_er_n, d_er_n) < threshold_sq) {
		if (do_hatch) {
			int val = int(pix.x + pix.y);
			int m = (val % 4 + 4) % 4;
			if (m == 0) {
				color = new_error.rgb;
			} else {
				color = new_bg.rgb;
			}
		} else {
			color = new_error.rgb;
		}
	} else if (dot(d_ee_b, d_ee_b) < threshold_sq || dot(d_ee_n, d_ee_n) < threshold_sq) {
		if (do_hatch) {
			int val = int(pix.x + pix.y);
			int m = (val % 4 + 4) % 4;
			if (m == 0) {
				color = new_errorExtra.rgb;
			} else {
				color = new_bg.rgb;
			}
		} else {
			color = new_errorExtra.rgb;
		}
	} else if (dot(d_ce_b, d_ce_b) < threshold_sq || dot(d_ce_n, d_ce_n) < threshold_sq) {
		if (do_hatch) {
			int val = int(pix.x + pix.y);
			int m = (val % 4 + 4) % 4;
			if (m == 0) {
				color = new_colorfulError.rgb;
			} else {
				color = new_bg.rgb;
			}
		} else {
			color = new_colorfulError.rgb;
		}
	} else if (dot(d_cee_b, d_cee_b) < threshold_sq || dot(d_cee_n, d_cee_n) < threshold_sq) {
		if (do_hatch) {
			int val = int(pix.x + pix.y);
			int m = (val % 4 + 4) % 4;
			if (m == 0) {
				color = new_colorfulErrorExtra.rgb;
			} else {
				color = new_bg.rgb;
			}
		} else {
			color = new_colorfulErrorExtra.rgb;
		}
	} else if (dot(d_ca_b, d_ca_b) < threshold_sq || dot(d_ca_n, d_ca_n) < threshold_sq) {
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
