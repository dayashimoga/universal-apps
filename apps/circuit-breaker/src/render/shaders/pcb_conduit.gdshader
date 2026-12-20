shader_type spatial;

uniform vec4 ceramic_color : source_color = vec4(0.055, 0.082, 0.125, 1.0);
uniform vec4 dormant_trace_color : source_color = vec4(0.278, 0.208, 0.133, 1.0); // #473522
uniform vec4 energized_pulse_color : source_color = vec4(0.961, 0.620, 0.043, 1.0); // #F59E0B
uniform vec4 void_abyss_color : source_color = vec4(0.012, 0.027, 0.071, 1.0); // #030712
uniform vec4 void_rim_color : source_color = vec4(0.957, 0.247, 0.369, 1.0); // #F43F5E
uniform bool powered = false;
uniform bool is_reactor = false;
uniform bool is_void = false;
uniform bool is_overclock = false;
uniform bool is_conduit = false;
uniform float time_s = 0.0;

void fragment() {
	if (is_void) {
		float ex = min(UV.x, 1.0 - UV.x);
		float ey = min(UV.y, 1.0 - UV.y);
		float edge = 1.0 - smoothstep(0.0, 0.16, min(ex, ey));
		float pulse = 0.72 + 0.28 * sin(time_s * 3.0);
		ALBEDO = void_abyss_color.rgb;
		METALLIC = 0.0;
		ROUGHNESS = 0.98;
		EMISSION = void_rim_color.rgb * edge * 0.85 * pulse;
	} else {
		float trace_x = abs(fract(UV.x * 2.0) - 0.5);
		float trace_y = abs(fract(UV.y * 2.0) - 0.5);
		float trace_mask = 1.0 - smoothstep(0.055, 0.095, min(trace_x, trace_y));
		float border_d = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
		float bevel = 1.0 - smoothstep(0.0, 0.055, border_d);

		vec3 trace_base = powered ? energized_pulse_color.rgb : dormant_trace_color.rgb;
		ALBEDO = mix(ceramic_color.rgb, trace_base, trace_mask);
		ALBEDO = mix(ALBEDO, ceramic_color.rgb * 1.45, bevel * 0.5);
		METALLIC = mix(0.08, 0.88, trace_mask);
		ROUGHNESS = mix(0.84, 0.24, trace_mask);

		if (is_reactor) {
			float rad = length(UV - vec2(0.5));
			float core = 1.0 - smoothstep(0.08, 0.34, rad);
			float r_pulse = 0.75 + 0.25 * sin(time_s * 4.5);
			EMISSION = mix(energized_pulse_color.rgb, vec3(0.024, 0.714, 0.831), core * 0.65)
				* (trace_mask * 1.2 + core * 2.4) * r_pulse;
		} else if (powered) {
			float wave = pow(max(sin((UV.x + UV.y) * 12.0 - time_s * 5.2), 0.0), 3.0);
			vec3 p_col = is_overclock
				? vec3(0.980, 0.800, 0.082)
				: energized_pulse_color.rgb;
			float boost = is_conduit ? 1.0 : 0.72;
			EMISSION = p_col * trace_mask * (0.55 + wave * 1.85) * boost;
		} else {
			EMISSION = vec3(0.0);
		}
	}
}
