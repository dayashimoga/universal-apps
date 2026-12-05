shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform float road_scroll_m = 0.0;
uniform float road_half_m = 6.4;
uniform float lane_width_m = 3.2;
uniform float wetness : hint_range(0.0, 1.0) = 0.72;
uniform vec4 asphalt_base : source_color = vec4(0.035, 0.038, 0.065, 1.0);
uniform vec4 lane_color : source_color = vec4(0.88, 0.11, 0.56, 1.0);
uniform vec4 edge_color : source_color = vec4(0.13, 0.83, 0.93, 1.0);

varying vec3 v_local_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	// Track forward coordinate: +world_z is behind, -world_z is ahead along -Z.
	float track_z = -v_local_pos.z + road_scroll_m;
	float x = v_local_pos.x;

	// Fine aggregate asphalt noise + broader wet rain puddle pockets.
	float grain = value_noise(vec2(x * 16.0, track_z * 16.0));
	float macro = value_noise(vec2(x * 0.45, track_z * 0.16));
	float puddle = smoothstep(0.46, 0.76, macro) * wetness;

	// Subtle darker tire-wear tracks along each of the 4 lane centers.
	float lane_phase = abs(fract((x + road_half_m) / lane_width_m) - 0.5) * 2.0;
	float tire_groove = 1.0 - smoothstep(0.18, 0.48, abs(lane_phase - 0.42));

	vec3 base = asphalt_base.rgb * (0.78 + 0.36 * grain);
	base = mix(base, base * 0.62, tire_groove * 0.45);
	base = mix(base, vec3(0.02, 0.025, 0.055), puddle * 0.65);

	// Glowing outer shoulder boundary lines + inner dashed lane dividers (14m cycle, 6.5m dash).
	float edge_dist = abs(abs(x) - (road_half_m - 0.24));
	float edge_line = 1.0 - smoothstep(0.06, 0.14, edge_dist);

	float cycle_z = mod(track_z, 14.0);
	float dash_mask = step(cycle_z, 6.5);
	float d1 = abs(x + lane_width_m);
	float d2 = abs(x);
	float d3 = abs(x - lane_width_m);
	float min_div = min(d1, min(d2, d3));
	float div_line = (1.0 - smoothstep(0.055, 0.115, min_div)) * dash_mask;

	// Soft neon bleed onto adjacent wet puddles.
	float edge_bleed = (1.0 - smoothstep(0.12, 1.35, edge_dist)) * puddle * 0.42;
	float div_bleed = (1.0 - smoothstep(0.10, 0.95, min_div)) * dash_mask * puddle * 0.28;

	vec3 paint = edge_color.rgb * edge_line + lane_color.rgb * div_line;
	vec3 bleed = edge_color.rgb * edge_bleed + lane_color.rgb * div_bleed;

	ALBEDO = clamp(base + paint * 0.92 + bleed * 0.45, vec3(0.0), vec3(1.0));
	METALLIC = mix(0.04, 0.22, puddle);
	ROUGHNESS = clamp(mix(0.84 - grain * 0.14, 0.09, puddle), 0.07, 0.92);
	SPECULAR = mix(0.45, 0.95, puddle);
	EMISSION = edge_color.rgb * (edge_line * 2.1 + edge_bleed * 0.65)
		+ lane_color.rgb * (div_line * 1.85 + div_bleed * 0.55);
}
