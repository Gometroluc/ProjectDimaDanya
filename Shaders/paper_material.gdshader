shader_type canvas_item;

uniform sampler2D paper_texture : filter_linear_mipmap, repeat_enable;
uniform vec2 uv_scale = vec2(0.04, 0.04);
uniform vec2 uv_offset = vec2(0.0, 0.0);
uniform float texture_strength : hint_range(0.0, 1.0) = 0.85;
uniform bool use_world_uv = true;
uniform float paper_darkness : hint_range(0.0, 2.0) = 1.0;
uniform bool enable_variability = false;
uniform float rotation_amount : hint_range(0.0, 3.14159) = 3.14159;
uniform float size_variability : hint_range(0.0, 0.5) = 0.18;

varying vec2 world_pos;
varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

mat2 get_rot_mat(float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return mat2(vec2(c, -s), vec2(s, c));
}

vec4 hash4(vec2 p) {
	vec4 p4 = fract(vec4(p.xyxy) * vec4(443.897, 441.423, 437.195, 444.129));
	p4 += dot(p4, p4.wzxy + 19.19);
	return fract((p4.xxyz + p4.yzzw) * p4.zywx);
}

vec4 sample_cell(vec2 cell, vec2 pos) {
	vec4 h = hash4(cell);
	float angle = (h.x * 2.0 - 1.0) * rotation_amount;
	float scale = mix(1.0 - size_variability, 1.0 + size_variability, h.w);
	vec2 local_d = pos - cell - vec2(0.5);
	vec2 sample_uv = get_rot_mat(angle) * (local_d * scale) + vec2(0.5) + h.yz;
	return texture(paper_texture, sample_uv);
}

void fragment() {
	vec2 base_pos = use_world_uv ? world_pos : local_pos;
	vec4 paper;
	if (enable_variability) {
		vec2 coord = base_pos * uv_scale + uv_offset;
		vec2 g = floor(coord);
		vec2 f = fract(coord);
		vec2 w = f * f * (3.0 - 2.0 * f);
		
		vec4 p00 = sample_cell(g + vec2(0.0, 0.0), coord);
		vec4 p10 = sample_cell(g + vec2(1.0, 0.0), coord);
		vec4 p01 = sample_cell(g + vec2(0.0, 1.0), coord);
		vec4 p11 = sample_cell(g + vec2(1.0, 1.0), coord);
		
		paper = mix(mix(p00, p10, w.x), mix(p01, p11, w.x), w.y);
	} else {
		vec2 sample_uv = base_pos * uv_scale + uv_offset;
		paper = texture(paper_texture, sample_uv);
	}
	
	vec3 paper_rgb = paper.rgb * paper_darkness;
	vec3 blended = COLOR.rgb * mix(vec3(1.0), paper_rgb, texture_strength);
	COLOR = vec4(blended, COLOR.a * paper.a);
}
