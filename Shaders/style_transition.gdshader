shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 wipe_color : source_color = vec4(0.12, 0.12, 0.12, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float edge_pixels = 6.0;

void fragment() {
	vec2 pix = SCREEN_UV / SCREEN_PIXEL_SIZE;
	float total = (1.0 / SCREEN_PIXEL_SIZE.x) + (1.0 / SCREEN_PIXEL_SIZE.y);
	float d = (pix.x + pix.y) / total;
	float edge_w = edge_pixels / total;
	float aa = 2.0 / total;
	float span = 1.0 + edge_w * 2.0 + aa * 4.0;

	if (progress <= 0.5) {
		float p = progress * 2.0;
		float cur = p * span - edge_w - aa * 2.0;
		if (d > cur + aa) {
			discard;
		}
		float alpha = clamp((cur + aa - d) / (aa * 2.0), 0.0, 1.0);
		float edge_t = clamp((d - (cur - edge_w)) / edge_w, 0.0, 1.0);
		vec4 col = mix(wipe_color, edge_color, smoothstep(0.0, 1.0, edge_t));
		col.a *= alpha;
		COLOR = col;
	} else {
		float p = (progress - 0.5) * 2.0;
		float cur = p * span - edge_w - aa * 2.0;
		if (d < cur - aa) {
			discard;
		}
		float alpha = clamp((d - (cur - aa)) / (aa * 2.0), 0.0, 1.0);
		float edge_t = clamp(((cur + edge_w) - d) / edge_w, 0.0, 1.0);
		vec4 col = mix(wipe_color, edge_color, smoothstep(0.0, 1.0, edge_t));
		col.a *= alpha;
		COLOR = col;
	}
}
