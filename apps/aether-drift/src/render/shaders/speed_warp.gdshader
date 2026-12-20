shader_type canvas_item;

uniform float speed : hint_range(0.0, 2000.0) = 0.0;
uniform bool reduced_motion = false;
uniform bool reduced_flash = false;
uniform float time_s = 0.0;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;

void fragment() {
	float factor = clamp((speed - 600.0) / 800.0, 0.0, 1.0);
	if (reduced_motion || reduced_flash || factor <= 0.001) {
		COLOR = texture(screen_tex, SCREEN_UV);
	} else {
		vec2 centered = SCREEN_UV - vec2(0.5);
		float r = length(centered);
		vec2 dir = r > 0.0001 ? centered / r : vec2(0.0);

		float ca_offset = factor * r * 0.0065;
		float red = texture(screen_tex, SCREEN_UV + dir * ca_offset).r;
		float green = texture(screen_tex, SCREEN_UV).g;
		float blue = texture(screen_tex, SCREEN_UV - dir * ca_offset).b;
		vec3 col = vec3(red, green, blue);

		float angle = atan(centered.y, centered.x);
		float streak = pow(max(sin(angle * 36.0 + time_s * 18.0), 0.0), 10.0);
		float edge_mask = smoothstep(0.32, 0.68, r);
		col += vec3(0.22, 0.88, 1.0) * streak * edge_mask * factor * 0.45;
		COLOR = vec4(col, 1.0);
	}
}
