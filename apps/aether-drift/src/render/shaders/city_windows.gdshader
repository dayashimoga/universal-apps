shader_type spatial;
render_mode unshaded;

uniform vec4 building_color : source_color = vec4(0.04, 0.07, 0.15, 1.0);
uniform vec4 window_color : source_color = vec4(0.18, 0.78, 0.96, 1.0);
uniform vec4 accent_color : source_color = vec4(0.98, 0.66, 0.18, 1.0);
uniform vec4 fog_color : source_color = vec4(0.035, 0.051, 0.118, 1.0);
uniform float layer_seed = 1.0;
uniform float fog_mix = 0.18;
uniform float lit_density = 0.56;

varying vec3 v_obj_pos;
varying float v_inst_seed;

void vertex() {
	v_obj_pos = VERTEX;
	v_inst_seed = floor(INSTANCE_CUSTOM.r + 0.5) + floor(INSTANCE_CUSTOM.g + 0.5) * 11.0;
}

void fragment() {
	vec2 cell_uv = vec2((v_obj_pos.x + 0.5) * 7.0, (v_obj_pos.y + 0.5) * 9.0);
	vec2 grid = floor(cell_uv + 0.002);
	vec2 f = fract(cell_uv + 0.002);

	float in_win = step(0.22, f.x) * step(f.x, 0.78) * step(0.26, f.y) * step(f.y, 0.76);
	int ix = int(grid.x + 0.5);
	int iy = int(grid.y + 0.5);
	int iid = int(v_inst_seed + 0.5);
	int raw_h = ix * 7 + iy * 13 + iid * 5 + ix * iy * 3;
	int bucket = raw_h - (raw_h / 19) * 19;
	if (bucket < 0) {
		bucket += 19;
	}
	float rand_val = float(bucket) / 19.0;
	float lit = step(1.0 - lit_density, rand_val);
	float is_accent = step(0.84, rand_val);
	vec3 w_col = mix(window_color.rgb, accent_color.rgb, is_accent);

	float h_norm = clamp(v_obj_pos.y + 0.5, 0.0, 1.0);
	float vertical_grad = mix(0.35, 1.0, h_norm);
	float roof_strip = smoothstep(0.47, 0.50, v_obj_pos.y);

	vec3 base = building_color.rgb * vertical_grad;
	vec3 col = mix(base, w_col * (0.72 + 0.45 * h_norm), in_win * lit);
	col = mix(col, window_color.rgb * 1.15, roof_strip * 0.75);
	col = mix(col, fog_color.rgb, fog_mix * (1.0 - h_norm * 0.55));
	ALBEDO = col;
}
