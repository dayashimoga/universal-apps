shader_type spatial;
render_mode cull_back;

uniform float temperature : hint_range(0.0, 1.0) = 1.0;
uniform float pulse_time = 0.0;

void fragment() {
	vec3 cold_iron = vec3(0.23, 0.12, 0.10);
	vec3 molten_orange = vec3(1.0, 0.271, 0.0);
	vec3 incandescent_gold = vec3(1.0, 0.843, 0.0);
	float t = clamp(temperature, 0.0, 1.0);
	vec3 base_col = mix(cold_iron, molten_orange, smoothstep(0.0, 0.55, t));
	base_col = mix(base_col, incandescent_gold, smoothstep(0.45, 1.0, t));
	float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 2.5);
	float shimmer = 0.92 + 0.08 * sin(pulse_time * 9.0 + UV.x * 12.0);
	ALBEDO = base_col * 0.45;
	ROUGHNESS = mix(0.75, 0.22, t);
	METALLIC = mix(0.6, 0.2, t);
	EMISSION = base_col * (0.4 + 2.4 * t + fresnel * 0.9 * t) * shimmer;
}
