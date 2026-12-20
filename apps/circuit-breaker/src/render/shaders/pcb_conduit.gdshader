shader_type spatial;

uniform vec4 ceramic_color : source_color = vec4(0.06, 0.14, 0.12, 1.0);
uniform vec4 copper_color : source_color = vec4(0.86, 0.56, 0.22, 1.0);
uniform vec4 pulse_color : source_color = vec4(0.13, 0.92, 0.85, 1.0);
uniform bool powered = false;
uniform float time_s = 0.0;

void fragment() {
	float trace_x = abs(fract(UV.x * 3.0) - 0.5);
	float trace_y = abs(fract(UV.y * 3.0) - 0.5);
	float trace_mask = 1.0 - smoothstep(0.04, 0.08, min(trace_x, trace_y));
	ALBEDO = mix(ceramic_color.rgb, copper_color.rgb, trace_mask);
	METALLIC = mix(0.05, 0.88, trace_mask);
	ROUGHNESS = mix(0.82, 0.28, trace_mask);
	if (powered) {
		float wave = pow(max(sin((UV.x + UV.y) * 14.0 - time_s * 5.2), 0.0), 4.0);
		EMISSION = pulse_color.rgb * trace_mask * (0.45 + wave * 1.65);
	} else {
		EMISSION = vec3(0.0);
	}
}
