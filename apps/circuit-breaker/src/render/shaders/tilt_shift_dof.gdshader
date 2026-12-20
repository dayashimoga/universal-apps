shader_type canvas_item;

uniform bool enabled = true;
uniform bool reduced_motion = false;
uniform float blur_strength : hint_range(0.0, 4.0) = 1.6;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;

void fragment() {
	if (!enabled || reduced_motion) {
		COLOR = texture(screen_tex, SCREEN_UV);
	} else {
		float dist = abs(SCREEN_UV.y - 0.5);
		float mask = smoothstep(0.30, 0.50, dist);
		float r = mask * blur_strength * 0.0022;
		vec3 acc = texture(screen_tex, SCREEN_UV).rgb * 0.4;
		acc += texture(screen_tex, SCREEN_UV + vec2(r, 0.0)).rgb * 0.15;
		acc += texture(screen_tex, SCREEN_UV - vec2(r, 0.0)).rgb * 0.15;
		acc += texture(screen_tex, SCREEN_UV + vec2(0.0, r)).rgb * 0.15;
		acc += texture(screen_tex, SCREEN_UV - vec2(0.0, r)).rgb * 0.15;
		COLOR = vec4(acc, 1.0);
	}
}
