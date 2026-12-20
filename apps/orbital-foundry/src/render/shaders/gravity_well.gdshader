shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform float gravity_strength : hint_range(0.0, 2.0) = 1.0;
uniform float time_sec = 0.0;
uniform vec4 ring_color : source_color = vec4(0.22, 0.74, 0.97, 0.75);

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float outer = smoothstep(1.0, 0.65, r);
	float inner = smoothstep(0.16, 0.28, r);
	float inv_r2 = clamp(0.18 / (r * r + 0.08), 0.0, 1.0);
	float pulse_speed = mix(1.0, 3.2, clamp(gravity_strength * 0.6, 0.0, 1.0));
	float rings = sin((r * 22.0) + time_sec * pulse_speed) * 0.5 + 0.5;
	float sharp = pow(rings, 4.0);
	float lens_halo = exp(-abs(r - 0.52) * 8.0) * 0.35;
	float mask = outer * inner * (sharp * 0.85 * inv_r2 + lens_halo);
	float intensity = mask * (0.45 + gravity_strength * 0.65);
	ALBEDO = ring_color.rgb * intensity;
	ALPHA = clamp(intensity * ring_color.a, 0.0, 0.92);
}
