shader_type canvas_item;

uniform sampler2D paper_texture : filter_linear_mipmap, repeat_enable;
uniform vec2 uv_scale = vec2(3.0, 1.6875);
uniform float texture_strength : hint_range(0.0, 1.0) = 0.75;
uniform float paper_darkness : hint_range(0.0, 2.0) = 1.0;

void fragment() {
	vec4 paper = texture(paper_texture, SCREEN_UV * uv_scale);
	vec3 paper_rgb = paper.rgb * paper_darkness;
	vec3 blended = COLOR.rgb * mix(vec3(1.0), paper_rgb, texture_strength);
	COLOR = vec4(blended, COLOR.a);
}
