shader_type canvas_item;

uniform int direction = 0;
uniform int stripe_interval = 3;
uniform bool transparent_bg = true;
uniform vec4 bg_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);

void fragment() {
	vec2 pix = floor(SCREEN_UV / SCREEN_PIXEL_SIZE + 0.001);
	int val = 0;
	if (direction == 0) {
		val = int(pix.x);
	} else if (direction == 1) {
		val = int(pix.y);
	} else if (direction == 2) {
		val = int(pix.x + pix.y);
	} else if (direction == 3) {
		val = int(pix.x - pix.y);
	}
	int m = (val % stripe_interval + stripe_interval) % stripe_interval;
	if (m == 0) {
		COLOR = COLOR;
	} else {
		if (transparent_bg) {
			COLOR = vec4(0.0, 0.0, 0.0, 0.0);
		} else {
			COLOR = vec4(bg_color.rgb, COLOR.a);
		}
	}
}
