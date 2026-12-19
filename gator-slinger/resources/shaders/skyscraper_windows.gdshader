shader_type spatial;

uniform vec4 facade_color : source_color = vec4(0.18, 0.25, 0.34, 1.0);
uniform vec4 glass_color : source_color = vec4(0.32, 0.56, 0.76, 1.0);
uniform vec4 roof_color : source_color = vec4(0.35, 0.37, 0.40, 1.0);
uniform vec4 emission_color : source_color = vec4(1.0, 0.88, 0.62, 1.0);
uniform float emission_strength : hint_range(0.0, 4.0) = 1.15;
uniform float floor_height : hint_range(1.5, 8.0) = 3.2;
uniform float window_width : hint_range(1.0, 6.0) = 2.2;
uniform float lit_ratio : hint_range(0.0, 1.0) = 0.42;
uniform float seed_offset = 1.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (abs(v_world_normal.y) > 0.65) {
		ALBEDO = roof_color.rgb;
		ROUGHNESS = 0.85;
		METALLIC = 0.1;
		EMISSION = vec3(0.0);
	} else {
		float horiz = abs(v_world_normal.x) > 0.5 ? v_world_pos.z : v_world_pos.x;
		float u = horiz / window_width;
		float v = v_world_pos.y / floor_height;

		vec2 cell = floor(vec2(u, v));
		vec2 cell_uv = fract(vec2(u, v));

		bool in_window = cell_uv.x > 0.14 && cell_uv.x < 0.86 && cell_uv.y > 0.2 && cell_uv.y < 0.84 && v_world_pos.y > 2.6;
		if (in_window) {
			float h = hash21(cell + vec2(seed_offset * 13.7, seed_offset * 7.3));
			bool is_lit = h > (1.0 - lit_ratio);
			ALBEDO = mix(glass_color.rgb, emission_color.rgb, is_lit ? 0.35 : 0.0);
			ROUGHNESS = 0.18;
			METALLIC = 0.55;
			EMISSION = is_lit ? emission_color.rgb * emission_strength : glass_color.rgb * 0.08;
		} else {
			ALBEDO = facade_color.rgb;
			ROUGHNESS = 0.65;
			METALLIC = 0.35;
			EMISSION = vec3(0.0);
		}
	}
}
