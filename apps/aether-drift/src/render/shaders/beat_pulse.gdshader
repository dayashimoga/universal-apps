shader_type spatial;
render_mode unshaded, cull_back;

uniform vec4 base_color : source_color = vec4(0.06, 0.10, 0.18, 1.0);
uniform vec4 rim_color : source_color = vec4(0.13, 0.83, 0.93, 1.0);
uniform float beat_phase : hint_range(0.0, 1.0) = 0.0;
uniform float rim_power : hint_range(1.0, 6.0) = 2.6;
uniform float pulse_intensity : hint_range(0.0, 4.0) = 2.2;

void fragment() {
	float fresnel = pow(1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0), rim_power);
	float decay = pow(max(1.0 - clamp(beat_phase, 0.0, 1.0), 0.0), 3.0);
	float emissive = fresnel * (0.35 + decay * pulse_intensity);
	ALBEDO = base_color.rgb + rim_color.rgb * emissive;
}
